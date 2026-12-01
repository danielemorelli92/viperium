local _, addon = ...
local Model, Reader = addon.RecipeExchangeModel, addon.RecipeItemReader
local Exchange = { prefix = "VIPERIUMR1" }
Exchange.__index = Exchange
addon.RecipeExchange = Exchange

function Exchange.new(core)
    local self = setmetatable({ core = core, platform = core.platform }, Exchange)
    self:reset()
    return self
end

function Exchange:reset()
    self.outbox = nil
    self.metadata, self.inventoryCache, self.recent = {}, {}, {}
    self.findCache = {}
    self.metadataCount = 0
    self.queue, self.queued, self.matched = {}, {}, {}
    self.tips, self.learnedThisSession, self.pendingFinds = {}, {}, {}
    self.baseline, self.reconciled = nil, nil
    self.nextSend, self.nextHello, self.nextReply, self.scanAt = 0, 0, 0, 0
    self.hello, self.startedGuild = false, nil
    self.archiveCursor = {}
end

function Exchange:rows(owner, create, archived)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    local key = archived and "recipeArchive" or "recipeExchange"
    local records = guild[key]
    if type(records) ~= "table" then
        if not create then
            return nil
        end
        records = {}
        guild[key] = records
    end
    if type(records[owner]) ~= "table" then
        if not create then
            return nil
        end
        records[owner] = {}
    end
    return records[owner]
end

function Exchange:row(owner, key)
    local rows, old = self:rows(owner), self:rows(owner, false, true)
    return (rows and rows[key]) or (old and old[key])
end

function Exchange:compact(owner, rows, at)
    local old = self:rows(owner, true, true)
    local total = 0
    for _ in pairs(old) do
        total = total + 1
    end
    for key, row in pairs(rows) do
        if total < 1024 and not Model.active(row, at) and row.changed <= at - 30 * Model.day then
            old[key], rows[key] = row, nil
            total = total + 1
        end
    end
end

function Exchange:metadataFor(item)
    local cached = self.metadata[item]
    if not cached then
        if self.metadataCount >= 4096 then
            self.metadata, self.metadataCount = {}, 0
        end
        self.metadataCount = self.metadataCount + 1
        local recipe, reason, profession = Reader.read(self.platform, item)
        cached = { recipe, reason, profession }
        self.metadata[item] = cached
    end
    return cached[1], cached[2], cached[3]
end

function Exchange:itemChanged(item)
    if item then
        if not self.metadata[item] then
            return
        end
        self.metadata[item] = nil
        self.metadataCount = self.metadataCount - 1
    else
        for id, value in pairs(self.metadata) do
            if value[2] == "unresolved" then
                self.metadata[id] = nil
                self.metadataCount = self.metadataCount - 1
            end
        end
    end
    self.inventoryCache, self.reconciled = {}, nil
    self.findCache = {}
end

function Exchange:inventory(category)
    local private = self.core.private
    local record = private:record()
    local snapshot = record and record[category]
    local cache = self.inventoryCache[category]
    if cache and cache.source == snapshot then
        return cache
    end
    local inventory = {
        source = snapshot,
        items = {},
        recipes = {},
        available = {},
        transferable = {},
        missing = {},
    }
    self.inventoryCache[category] = inventory
    if type(snapshot) ~= "table" or type(snapshot.containers) ~= "table" then
        return inventory
    end
    inventory.at = addon.isInteger(snapshot.observedAt, 1, 4294967295) and snapshot.observedAt or nil
    inventory.complete = snapshot.complete == true and inventory.at ~= nil
    for _, bag in pairs(snapshot.containers) do
        if type(bag) == "table" and type(bag.slots) == "table" then
            for _, slot in pairs(bag.slots) do
                if
                    type(slot) == "table"
                    and addon.Profile.id(slot.id)
                    and addon.isInteger(slot.count, 1, 4294967295)
                then
                    inventory.items[slot.id] = (inventory.items[slot.id] or 0) + slot.count
                    if slot.bound == false then
                        inventory.available[slot.id] = true
                    end
                else
                    inventory.complete = false
                end
            end
        else
            inventory.complete = false
        end
    end
    for item, count in pairs(inventory.items) do
        local recipe, reason, profession = self:metadataFor(item)
        if recipe then
            local transferable = inventory.transferable[recipe.spell]
            if inventory.available[item] and (not transferable or item < transferable.item) then
                inventory.transferable[recipe.spell] = recipe
            end
            local entry = inventory.recipes[recipe.spell]
            if not entry then
                entry = { count = 0, recipe = recipe }
                inventory.recipes[recipe.spell] = entry
            end
            if item < entry.recipe.item then
                entry.recipe = recipe
            end
            entry.count = entry.count + count
        elseif reason == "unresolved" then
            inventory.missing[profession or 0] = true
        end
    end
    return inventory
end

function Exchange:bankStatus()
    local bank = self:inventory("bank")
    if not bank.complete then
        return "recipeBankMissing"
    end
    local at = self.platform:serverTime()
    if not at or bank.at > at then
        return "recipeBankMissing"
    end
    return at - bank.at >= Model.day and "recipeBankOld" or "recipeBankScanned", bank.at
end

local function knows(profile, recipe)
    local recipes = profile and profile.recipes
    local group = type(recipes) == "table" and recipes[recipe.profession]
    return type(group) == "table" and type(group.values) == "table" and group.values[recipe.spell] ~= nil
end

function Exchange:learned(recipe)
    return self.learnedThisSession[recipe.spell]
        or Reader.learned(self.platform, recipe.spell)
        or knows(self.core.profiles:localProfile(self.core.character), recipe)
end

function Exchange:recordLearning(spell)
    if self.core.state == "authorized" and addon.Profile.id(spell) then
        self.learnedThisSession[spell] = true
    end
end

function Exchange:shareFinds()
    local record = self.core.private:record()
    return record and record.shareRecipeFinds == true
end

function Exchange:toggleFinds()
    if self.core:verified() then
        local record = self.core.private:record()
        if record then
            record.shareRecipeFinds = not record.shareRecipeFinds
        end
    end
end

function Exchange:hintRequest(recipe, at, owner)
    local rows = self:rows(owner)
    local row = rows and rows[Model.key("W", recipe.spell)]
    return row and Model.active(row, at) and self:validated(row) ~= nil
end

function Exchange:hint(recipe, at)
    for owner in pairs(self.core.guild.recipeExchange or {}) do
        if
            owner ~= self.core.character
            and self.core.roster.members[owner]
            and self:hintRequest(recipe, at, owner)
        then
            self:enqueue({
                kind = "F",
                item = recipe.item,
                spell = recipe.spell,
                profession = recipe.profession,
                changed = at,
            }, owner)
        end
    end
end

function Exchange:hintAuthor(spell, at)
    local rows = self.tips[spell]
    local name, recent
    for owner, stamp in pairs(rows or {}) do
        local member = self.core.roster.members[owner]
        if
            member
            and member.target
            and stamp >= at - Model.hintLifetime
            and (not recent or stamp > recent or (stamp == recent and member.target < name))
        then
            name, recent = member.target, stamp
        end
    end
    return name
end

function Exchange:store(owner, row)
    local rows = self:rows(owner, true)
    local key = Model.key(row.kind, row.spell)
    local previous = self:row(owner, key)
    if previous and (row.revision <= previous.revision or row.changed < previous.changed) then
        return false
    end
    if not rows[key] then
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        if count >= Model.limit then
            local at = self.platform:serverTime()
            if not at then
                return false
            end
            self:compact(owner, rows, at)
            count = 0
            for _ in pairs(rows) do
                count = count + 1
            end
            if count >= Model.limit then
                return false
            end
        end
    end
    rows[key] = row
    local old = self:rows(owner, false, true)
    if old then
        old[key] = nil
    end
    self.reconciled = nil
    self.findCache = {}
    return true
end

function Exchange:enqueue(row, recipient)
    local key = (recipient or "") .. Model.key(row.kind, row.spell)
    if not recipient and self.outbox then
        return self.outbox:enqueue({ Model.encode(row) }, nil, key)
    end
    if self.queued[key] then
        self.queued[key].row = row
    elseif #self.queue < Model.limit * 2 then
        local packet = { key = key, row = row, recipient = recipient }
        if recipient then
            self.queue[#self.queue + 1] = packet
        else
            table.insert(self.queue, 1, packet)
        end
        self.queued[key] = packet
    else
        self.hello = true
    end
end

function Exchange:change(kind, recipe, state, at, expires)
    local owner = self.core.character
    local key = Model.key(kind, recipe.spell)
    if self.outbox and not self.outbox:canEnqueue(1, key) then
        return "syncQueueFull"
    end
    local previous = self:row(owner, key)
    local row = {
        kind = kind,
        state = state,
        item = recipe.item,
        spell = recipe.spell,
        profession = recipe.profession,
        revision = previous and previous.revision + 1 or 1,
        changed = at,
        expires = expires,
    }
    if row.revision > 4294967295 or not self:store(owner, row) then
        return "recipeLimit"
    end
    self:enqueue(row)
    if addon.DebugLog then
        addon.DebugLog.event("recipe_listing_changed")
    end
    return "recipeSaved"
end

function Exchange:publish(kind, item, days)
    if not self.registered or not self.core:transportReady() then
        return "unavailable"
    end
    local at = self.platform:serverTime()
    if not at or (kind ~= "W" and kind ~= "O") or not Model.duration(days) or (kind == "O" and days == 0) then
        return "unavailable"
    end
    if not addon.Profile.id(item) then
        return "recipeEnterItem"
    end
    local recipe, reason = self:metadataFor(item)
    if not recipe then
        return reason == "other" and "recipeNotRecipe" or "recipeUnknown"
    end
    local rows = self:rows(self.core.character)
    if rows and Model.active(rows[Model.key(kind, recipe.spell)], at) then
        return "recipeDuplicate"
    end
    local bags = self:inventory("bags")
    if kind == "W" then
        if self:learned(recipe) then
            return "recipeAlreadyLearned"
        end
        local professions = addon.ProfileReader.professions(self.platform, at)
        local known
        for _, row in ipairs(professions and professions.values or {}) do
            known = known or row.id == recipe.profession
        end
        if not known then
            return "recipeWrongProfession"
        end
        local bank = self:inventory("bank")
        if
            bags.items[item]
            or bags.recipes[recipe.spell]
            or bank.items[item]
            or bank.recipes[recipe.spell]
        then
            return "recipeAlreadyOwned"
        end
        if
            not bags.complete
            or self.core.private.due.bags
            or bags.missing[0]
            or bags.missing[recipe.profession]
        then
            return "recipeBagsMissing"
        end
        if
            self:bankStatus() == "recipeBankMissing"
            or self.core.private.due.bank
            or bank.missing[0]
            or bank.missing[recipe.profession]
        then
            return "recipeBankMissing"
        end
    elseif not bags.complete or self.core.private.due.bags or not bags.items[item] then
        return "recipeOfferMissing"
    elseif not bags.available[item] then
        return "recipeOfferBound"
    end
    return self:change(kind, recipe, "open", at, days == 0 and 0 or at + days * Model.day)
end

function Exchange:cancel(row)
    if not self.registered or not self.core:transportReady() then
        return "unavailable"
    end
    local at = self.platform:serverTime()
    local own = self:rows(self.core.character)
    if row and own and at and own[Model.key(row.kind, row.spell)] == row and Model.active(row, at) then
        return self:change(row.kind, row, "cancelled", at, row.expires)
    end
    return "unavailable"
end

function Exchange:trackDiscoveries(bags, at)
    local previous = self.baseline
    if not bags.complete or previous == bags or self.core.private.due.bags then
        return
    end
    self.baseline = bags
    if not previous then
        return
    end
    local found = {}
    for spell, entry in pairs(bags.recipes) do
        local before = previous.recipes[spell]
        if
            not previous.missing[0]
            and not previous.missing[entry.recipe.profession]
            and entry.count > (before and before.count or 0)
        then
            found[spell] = at
        end
    end
    if previous.source ~= bags.source then
        for item, count in pairs(bags.items) do
            local _, reason = self:metadataFor(item)
            if reason == "unresolved" and count > (previous.items[item] or 0) then
                self.pendingFinds[item] = at
            end
        end
    end
    for item, stamped in pairs(self.pendingFinds) do
        local recipe, reason = self:metadataFor(item)
        if not bags.items[item] or stamped < at - Model.hintLifetime or reason == "other" then
            self.pendingFinds[item] = nil
        elseif recipe then
            found[recipe.spell] = math.max(found[recipe.spell] or 0, stamped)
            self.pendingFinds[item] = nil
        end
    end
    for spell, stamped in pairs(found) do
        self.recent[spell] = stamped
        self.findCache.bags = nil
        if bags.transferable[spell] and self:shareFinds() then
            self:hint(bags.transferable[spell], stamped)
        end
    end
    if next(found) then
        self.core:notify("noticeRecipeFound", true)
    end
end

function Exchange:checkLocal(at)
    local bags, bank = self:inventory("bags"), self:inventory("bank")
    self:trackDiscoveries(bags, at)
    local rows = self:rows(self.core.character)
    for _, row in pairs(rows or {}) do
        if Model.active(row, at) then
            local state
            if row.kind == "W" then
                if self:learned(row) then
                    state = "learned"
                elseif
                    (bags.complete and bags.at >= row.changed and bags.recipes[row.spell])
                    or (bank.complete and bank.at >= row.changed and bank.recipes[row.spell])
                then
                    state = "acquired"
                end
            elseif
                bags.complete
                and not self.core.private.due.bags
                and bags.at >= row.changed
                and not bags.available[row.item]
            then
                state = "cancelled"
            end
            if state then
                self:change(row.kind, row, state, at, row.expires)
            end
        end
    end
end

function Exchange:validated(row)
    local recipe = self:metadataFor(row.item)
    return recipe and recipe.spell == row.spell and recipe.profession == row.profession and recipe or nil
end

function Exchange:checkMatches(at)
    local own = self:rows(self.core.character)
    local records = self.core.guild.recipeExchange
    local marked = {}
    for _, wish in pairs(own or {}) do
        if wish.kind == "W" and Model.active(wish, at) then
            for owner, rows in pairs(records) do
                if owner ~= self.core.character and self.core.roster.members[owner] then
                    local offer = rows[Model.key("O", wish.spell)]
                    if Model.active(offer, at) and self:validated(offer) then
                        local key = owner .. ":" .. wish.spell
                        local revision = tostring(wish.revision) .. ":" .. tostring(offer.revision)
                        marked[key] = revision
                        if self.matched[key] ~= revision then
                            self.core:notify("noticeRecipeAvailable")
                        end
                    end
                end
            end
        end
    end
    self.matched = marked
end

function Exchange:touch()
    if self.registered and self.core:ready() then
        self.hello = true
    end
end

function Exchange:start()
    if not self.registered then
        self.registered = self.platform:register(Exchange.prefix)
    end
    if self.registered and self.core.guild ~= self.startedGuild then
        self.startedGuild = self.core.guild
        self.outbox = addon.Outbox.new(self.core, Exchange.prefix)
        local rows = self:rows(self.core.character)
        local at = self.platform:serverTime()
        if rows and at then
            for _, row in pairs(rows) do
                if Model.active(row, at) then
                    self:enqueue(row)
                    self:touch()
                end
            end
        end
    end
end

function Exchange:receive(message, channel, sender, now)
    if message == "H" and channel == "GUILD" then
        if now >= self.nextReply then
            self.nextReply = now + 10
            local at = self.platform:serverTime()
            if at then
                for _, row in pairs(self:rows(self.core.character) or {}) do
                    if Model.active(row, at) then
                        self:enqueue(row, sender)
                    end
                end
                for _, row in pairs(self:rows(self.core.character) or {}) do
                    if not Model.active(row, at) then
                        self:enqueue(row, sender)
                    end
                end
                self:recoverArchive(sender)
            end
        end
        return
    end
    local at = self.platform:serverTime()
    local hint = channel == "WHISPER" and at and Model.decodeHint(message, at)
    if hint then
        if self:hintRequest(hint, at, self.core.character) and self:validated(hint) then
            local tips = self.tips[hint.spell] or {}
            self.tips[hint.spell] = tips
            if not tips[sender] or hint.changed > tips[sender] then
                tips[sender] = hint.changed
                self.core:notify("noticeRecipeHint")
            end
        end
        return
    end
    local row = at and Model.decode(message, at)
    if row then
        local recipe, reason, profession = self:metadataFor(row.item)
        if
            reason == "other"
            or (recipe and not self:validated(row))
            or (profession and profession ~= row.profession)
        then
            return
        end
        local accepted = self:store(sender, row)
        if accepted and addon.DebugLog then
            addon.DebugLog.event("recipe_sync_applied")
        end
    end
end

function Exchange:recoverArchive(recipient)
    local rows = self:rows(self.core.character, false, true)
    if not rows or #self.queue >= Model.limit * 2 - 16 then
        return
    end
    local keys = {}
    for key in pairs(rows) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    local first = math.min(self.archiveCursor[recipient] or 1, math.max(1, #keys))
    for index = first, math.min(first + 15, #keys) do
        self:enqueue(rows[keys[index]], recipient)
    end
    self.archiveCursor[recipient] = first + 16 <= #keys and first + 16 or nil
end

function Exchange:tick(now, canSend)
    if not self.registered then
        return false
    end
    if now >= self.scanAt then
        self.scanAt = now + 2
        local at = self.platform:serverTime()
        if at and self.core:verified() then
            self:checkLocal(at)
            if not self.reconciled or now >= self.reconciled then
                self:checkMatches(at)
                self.reconciled = now + 30
            end
        end
    end
    if not canSend or now < self.nextSend then
        return false
    end
    if self.outbox and self.outbox:tick(now) then
        return true
    end
    local packet = self.queue[1]
    if not packet and (not self.hello or now < self.nextHello) then
        return false
    end
    local text = packet and Model.encode(packet.row) or "H"
    local result = "dropped"
    local hint = packet and packet.row.kind == "F" and packet.row
    if not hint then
        result = self.core:sendAddon(text, packet and packet.recipient, Exchange.prefix)
    else
        local at = self.platform:serverTime()
        if
            at
            and hint.changed >= at - Model.hintLifetime
            and self:shareFinds()
            and self:hintRequest(hint, at, packet.recipient)
            and self:inventory("bags").available[hint.item]
            and not self.core.private.due.bags
        then
            result = self.core:sendAddon(text, packet.recipient, Exchange.prefix)
        end
    end
    local retry = result == "throttled"
    if packet and not packet.recipient and result == "failed" then
        packet.failures = (packet.failures or 0) + 1
        retry = packet.failures <= 3
    end
    self.nextSend = now + (retry and 2 or 0.5)
    if not retry then
        if packet then
            table.remove(self.queue, 1)
            self.queued[packet.key] = nil
        else
            self.hello, self.nextHello = false, now + 45
        end
    end
    return true
end

function Exchange:find(kind)
    local result = {}
    local at = self.platform:serverTime()
    if not kind or not at or not self.core:verified() then
        return result
    end
    local bags = kind == "bags" and self:inventory("bags")
    local roster = self.core.roster
    local cached = self.findCache[kind]
    if
        cached
        and cached.roster == roster
        and cached.bags == bags
        and (not cached.expires or at < cached.expires)
    then
        return cached.rows
    end
    local expires
    local function expire(timestamp)
        if timestamp and (not expires or timestamp < expires) then
            expires = timestamp
        end
    end
    if bags then
        for spell, entry in pairs(bags.recipes) do
            local acquired = self.recent[spell]
            local recent = acquired and acquired > at - Model.day and acquired or nil
            expire(recent and recent + Model.day)
            result[#result + 1] = {
                recipe = entry.recipe,
                acquired = recent,
            }
        end
    else
        for guid, rows in pairs(self.core.guild.recipeExchange or {}) do
            local member = self.core.roster.members[guid]
            if member then
                for _, row in pairs(rows) do
                    local active = Model.active(row, at)
                    if row.kind == kind and (active or guid == self.core.character) then
                        local recipe = self:validated(row)
                        if recipe then
                            expire(active and row.expires > 0 and row.expires or nil)
                            result[#result + 1] = {
                                recipe = recipe,
                                row = row,
                                owner = guid,
                                name = member.target,
                                active = active,
                            }
                        end
                    end
                end
            end
        end
    end
    table.sort(result, function(a, b)
        if a.acquired ~= b.acquired then
            return (a.acquired or 0) > (b.acquired or 0)
        end
        if a.active ~= b.active then
            return a.active
        end
        if a.recipe.item ~= b.recipe.item then
            return a.recipe.item < b.recipe.item
        end
        return (a.owner or "") < (b.owner or "")
    end)
    self.findCache[kind] = { rows = result, roster = roster, bags = bags, expires = expires }
    return result
end

function Exchange:candidates(recipe)
    local candidates = {}
    local at = self.platform:serverTime()
    local members = self.core:visibleMembers()
    if not at or not members then
        return candidates
    end
    for _, member in ipairs(members) do
        local guid = member.guid
        if guid ~= self.core.character then
            local profile = self.core.profiles:memberProfile(guid)
            local reference = at
            if member.presence == "memberStatusOffline" then
                reference = profile and profile.lastLogoutAt
                if not addon.isInteger(reference, 1, at) then
                    reference = nil
                end
            end
            local profession, primary = nil, {}
            for _, row in ipairs(addon.MemberDirectory.professionRows(profile)) do
                if row.id == recipe.profession then
                    profession = row
                elseif
                    row.slot
                    and row.slot <= 2
                    and reference
                    and addon.isInteger(row.observedAt, reference - Model.maxAge, reference)
                then
                    primary[row.slot] = true
                end
            end
            local wish = self:row(guid, Model.key("W", recipe.spell))
            local requested = Model.active(wish, at) and self:validated(wish) ~= nil
            local wrongProfession = not profession
                and primary[1]
                and primary[2]
                and Reader.primaryProfession(recipe.profession)
            local belowLevel = recipe.level and member.level and member.level < recipe.level
            local combat = profile and profile.combat
            local matchesSpec = recipe.specialization
                and combat
                and combat.professionSpecs
                and combat.professionSpecs[recipe.specialization] == true
                and reference
                and addon.isInteger(combat.observedAt, reference - Model.maxAge, reference)
            local excluded = (wrongProfession and not requested)
                or belowLevel
                or knows(profile, recipe)
                or (wish and self:validated(wish) and (wish.state == "learned" or wish.state == "acquired"))
            candidates[#candidates + 1] = {
                guid = guid,
                name = member.target,
                rank = profession and profession.rank,
                fresh = profession
                    and reference
                    and addon.isInteger(profession.observedAt, reference - Model.maxAge, reference),
                artisan = self.core.crafting:registered(guid, recipe.profession),
                requested = requested,
                specialization = matchesSpec,
                excluded = excluded,
                missing = not profession or not reference,
            }
        end
    end
    return Model.rank(recipe, candidates)
end
