local _, addon = ...
local Model, Reader = addon.RecipeExchangeModel, addon.RecipeItemReader
local waveSize, busyQueue = 3, 3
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
    self.boardItems = {}
    self.findCache = {}
    self.metadataCount = 0
    self.checklist = addon.RecipeChecklist.new(self)
    self.queue, self.queued, self.matched = {}, {}, {}
    self.learnedThisSession, self.pendingFinds = {}, {}
    self.baseline, self.reconciled = nil, nil
    self.demandBags, self.demandBank, self.nextDemandCleanup, self.demandRecovery = nil, nil, nil, nil
    self.nextSend, self.nextHello, self.nextReply, self.scanAt = 0, 0, 0, 0
    self.hello, self.startedGuild, self.sharedAt = false, nil, nil
    self.archiveCursor = {}
    self.turns = addon.ReplyTurns.new(self.core, function(...)
        return self:answer(...)
    end)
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

-- The parsed recipe of an item: from this session, else from the reads saved
-- across logins (ReadCache), else read from the client. The fourth value is
-- true when the client was asked (a read that may have to wait for the
-- server); callers that read many items bound those.
function Exchange:metadataFor(item)
    local cached = self.metadata[item]
    local fresh = false
    if not cached then
        if self.metadataCount >= 4096 then
            self.metadata, self.metadataCount = {}, 0
            self.boardItems, self.findCache = {}, {}
        end
        self.metadataCount = self.metadataCount + 1
        local cache = addon.ReadCache
        local recipe = cache.recipe(self.core, item)
        if recipe then
            cached = { recipe, nil, recipe.profession }
        else
            local reason, profession
            recipe, reason, profession = Reader.read(self.platform, item)
            cached = { recipe, reason, profession }
            fresh = true
            -- Only a complete read is kept: the name and the bind are in.
            if recipe and recipe.name and recipe.transferable ~= nil then
                cache.rememberRecipe(self.core, item, recipe)
            end
        end
        self.metadata[item] = cached
    end
    return cached[1], cached[2], cached[3], fresh
end

function Exchange:itemChanged(item)
    if item then
        if not self.metadata[item] then
            return
        end
        self.metadata[item] = nil
        self.metadataCount = self.metadataCount - 1
        local inventoryItem
        for _, inventory in pairs(self.inventoryCache) do
            if inventory.items[item] then
                inventoryItem = true
                break
            end
        end
        if not inventoryItem and not self.boardItems[item] then
            return
        end
    else
        -- The profession data changed: the checklist rechecks what it holds,
        -- in place, without reading the catalogue again.
        self.checklist:relearn()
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

-- "bags", "bank" or "mailbox": the last read of each. The bank and the
-- inbox are read only while open, so theirs is the one of the last visit.
function Exchange:inventory(category)
    local private = self.core.private
    local record = private:record()
    local snapshot = record and record[category]
    if category == "mailbox" then
        local farm = record and type(record.farmInventory) == "table" and record.farmInventory
        snapshot = farm and farm.mailbox
    end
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
    -- The inbox read is one list of attachments, complete when it was made.
    local containers = type(snapshot) == "table"
        and (
            snapshot.containers
            or category == "mailbox"
                and type(snapshot.slots) == "table"
                and {
                    { slots = snapshot.slots },
                }
        )
    if type(containers) ~= "table" then
        return inventory
    end
    inventory.at = addon.isInteger(snapshot.observedAt, 1, 4294967295) and snapshot.observedAt or nil
    inventory.complete = (snapshot.complete == true or category == "mailbox") and inventory.at ~= nil
    for _, bag in pairs(containers) do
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
            if
                inventory.available[item]
                and recipe.transferable ~= false
                and (not transferable or item < transferable.item)
            then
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

-- The learned recipes of one profession saved by the last read of its
-- window (MemberProfiles, RecipeReader.scan), or nil when it was never read.
function Exchange:savedLearned(profession)
    local profile = self.core.profiles:localProfile(self.core.character)
    local recipes = profile and profile.recipes
    local group = type(recipes) == "table" and recipes[profession]
    return type(group) == "table" and type(group.values) == "table" and group.values or nil
end

-- Whether the character knows the recipe: true, false, or nil (unknown).
-- The client answers only while the profession window is open; otherwise
-- the saved set of the last open decides, so the checklist is complete at
-- login. Without a saved set the answer stays unknown.
function Exchange:learning(recipe)
    local saved = self:savedLearned(recipe.profession)
    if self.learnedThisSession[recipe.spell] or (saved and saved[recipe.spell] ~= nil) then
        return true
    end
    local live = Reader.learned(self.platform, recipe.spell)
    if live ~= nil then
        return live
    end
    if saved then
        return false
    end
end

function Exchange:recordLearning(spell)
    if self.core.state == "authorized" and addon.Profile.id(spell) then
        self.learnedThisSession[spell] = true
        self.checklist:relearn()
    end
end

-- The saved learned recipes changed (a read of the profession window):
-- the checklist updates in place, and a window this page opened to read
-- them closes again.
function Exchange:learnedChanged()
    self.checklist:relearn()
    local opening = self.opening
    if opening and self:savedLearned(opening.skill) then
        self:closeOpened("read")
    end
end

--- Opens the profession window of `skill` for a read of its recipes, from
--- the player's click (C_TradeSkillUI.OpenTradeSkill needs a hardware
--- event). The window closes again once the read is saved, or after
--- `openLimit` seconds. Never in combat or over a profession window the
--- player has open.
Exchange.openLimit = 6
function Exchange:openProfession(skill)
    local platform = self.platform
    local trades = platform.api.C_TradeSkillUI
    local open = type(trades) == "table" and trades.OpenTradeSkill
    if not addon.isInteger(skill, 1, 100000) or type(open) ~= "function" or platform:inCombat() then
        self.openState = "refused"
        return false
    end
    if self.core.profiles.recipePaneOpen then
        self.openState = "already"
        return true
    end
    local clock = platform:time() or 0
    local ok, opened = pcall(open, skill)
    if not ok or opened == false then
        self.openState = "failed"
        return false
    end
    self.opening, self.openState = { skill = skill, at = clock }, "opening"
    return true
end

function Exchange:closeOpened(state)
    self.opening, self.openState = nil, state
    local trades = self.platform.api.C_TradeSkillUI
    if type(trades) == "table" and type(trades.CloseTradeSkill) == "function" then
        pcall(trades.CloseTradeSkill)
    end
end

-- The player closed the window, or it never opened: nothing left to close.
function Exchange:settleOpening(clock, closed)
    local opening = self.opening
    if opening and (closed or (clock and clock - opening.at >= Exchange.openLimit)) then
        if closed then
            self.opening, self.openState = nil, "closed"
        else
            self:closeOpened("timeout")
        end
    end
end

--- Forgets the provisional copies of `owner`: they were present long enough
--- to confirm them and did not.
function Exchange:forgetCopies(owner)
    local rows = self:rows(owner) or {}
    for key, row in pairs(rows) do
        if row.copied then
            rows[key] = row.base
            self.reconciled, self.findCache = nil, {}
        end
    end
end

-- `copied` marks a provisional copy handed over by a third member while the
-- owner is offline.
function Exchange:store(owner, row, copied)
    local rows = self:rows(owner, true)
    local key = Model.key(row.kind, row.spell)
    local previous = self:row(owner, key)
    local base = previous and previous.copied and previous.base
        or not (previous and previous.copied) and previous
        or nil
    if copied then
        row.copied, row.base = true, base
    else
        previous = base
    end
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
    self.boardItems[row.item] = true
    local old = self:rows(owner, false, true)
    if old then
        old[key] = nil
    end
    self.reconciled = nil
    self.findCache = {}
    return true
end

--- A change for the whole guild: the outbox keeps it until it has left.
function Exchange:enqueue(row)
    if self.outbox then
        return self.outbox:enqueue({ Model.encode(row) }, nil, Model.key(row.kind, row.spell))
    end
    self:reply(row)
end

-- A row of an answer, for `recipient` or for the whole guild.
function Exchange:reply(row, recipient)
    local key = (recipient or "") .. Model.key(row.kind, row.spell)
    if self.queued[key] then
        self.queued[key].row = row
    else
        local packet = { key = key, row = row, recipient = recipient }
        self.queue[#self.queue + 1], self.queued[key] = packet, packet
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
        if recipe.transferable == false then
            return "recipePersonalOnly"
        end
        if self:learning(recipe) then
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
    local found, resolved = {}, {}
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
            resolved[recipe.spell] = recipe
            self.pendingFinds[item] = nil
        end
    end
    local named, interesting = nil, 0
    for spell, stamped in pairs(found) do
        self.recent[spell] = stamped
        self.findCache.bags = nil
        local entry = bags.recipes[spell]
        local recipe = entry and entry.recipe or resolved[spell]
        if recipe and self:interested(recipe) then
            interesting = interesting + 1
            named = addon.GameNames.item(recipe.name)
        end
    end
    -- Only worth a notice when another member could use the recipe: someone
    -- else with that profession who does not know it yet, or who asked for it.
    -- One the finder can learn too is worth it only when somebody asked.
    if interesting == 1 then
        self.core:notify("noticeRecipeFound", true, named)
    elseif interesting > 1 then
        self.core:notify("noticeRecipeFound", true, addon.L.noticeRecipeFoundCount:format(interesting))
    end
end

--- True when the recipe is of use to this character: the profession is one of
--- theirs, at any skill, and the recipe is not known to be learned. One for
--- another specialization than their own is not.
function Exchange:usable(recipe)
    if self:learning(recipe) then
        return false
    end
    if recipe.specialization then
        local profile = self.core.profiles:memberProfile(self.core.character)
        local specs = profile and profile.combat and profile.combat.professionSpecs
        for spell in pairs(specs and not specs[recipe.specialization] and specs or {}) do
            if addon.Profile.professionSpecializations[spell] == recipe.profession then
                return false
            end
        end
    end
    local professions = addon.ProfileReader.professions(self.platform, self.platform:serverTime())
    for _, row in ipairs(professions and professions.values or {}) do
        if row.id == recipe.profession then
            return true
        end
    end
    return false
end

--- True when another guild member asked for the recipe or, unless this
--- character can use it, has its profession and does not know it yet. Professions come from the members' shared
--- addon profiles, so members without Viperium are not counted.
function Exchange:interested(recipe)
    local usable = self:usable(recipe)
    for _, candidate in ipairs(self:candidates(recipe)) do
        -- Ranked candidates are never excluded; tier 1 asked for the recipe.
        if candidate.tier == 1 or (not usable and candidate.rank ~= nil) then
            return true
        end
    end
    return false
end

function Exchange:checkLocal(at)
    local bags, bank = self:inventory("bags"), self:inventory("bank")
    self:trackDiscoveries(bags, at)
    local rows = self:rows(self.core.character)
    for _, row in pairs(rows or {}) do
        if Model.active(row, at) then
            local state
            if row.kind == "W" then
                if self:learning(row) then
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
    return bags, bank
end

function Exchange:validated(row)
    self.boardItems[row.item] = true
    local recipe = self:metadataFor(row.item)
    return recipe and recipe.spell == row.spell and recipe.profession == row.profession and recipe or nil
end

function Exchange:checkMatches(at)
    local own = self:rows(self.core.character)
    local marked = {}
    for _, entry in ipairs(own and self:find("O") or {}) do
        local offer = entry.row
        local wish = own[Model.key("W", offer.spell)]
        if entry.active and entry.owner ~= self.core.character and Model.active(wish, at) then
            local key = entry.owner .. ":" .. wish.spell
            local revision = tostring(wish.revision) .. ":" .. tostring(offer.revision)
            marked[key] = revision
            if self.matched[key] ~= revision then
                local subject = addon.GameNames.item(entry.recipe.name)
                -- The revisions tell a new offer from the one of the last login.
                self.core:notify("noticeRecipeAvailable", false, subject, key .. ":" .. revision, nil, key)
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
        local active = false
        if rows and at then
            for _, row in pairs(rows) do
                if Model.active(row, at) then
                    self:enqueue(row)
                    active = true
                end
            end
        end
        self.hello = true
        if not active then
            local now = self.platform:time() or 0
            self.nextHello = math.max(self.nextHello, now + self.platform:probeDelay())
        end
    end
end

--- Stores a listing of `owner` when it names a real recipe.
function Exchange:acceptListing(owner, row, copied)
    local recipe, reason, profession = self:metadataFor(row.item)
    if
        reason == "other"
        or (recipe and not self:validated(row))
        or (profession and profession ~= row.profession)
    then
        return false
    end
    return self:store(owner, row, copied)
end

--- The own listings for who asks, first the ones still active. Returns `false`
--- when the answer has to wait, and is asked again later: one answer leaves
--- before the next is made. When several members wait, one goes to the whole
--- guild.
function Exchange:answer(recipient, now, at, since)
    if self.sharedAt and since <= self.sharedAt then
        return
    end
    if now < self.nextReply or #self.queue >= busyQueue then
        return false
    end
    self.nextReply = now + 10
    if addon.count(self.turns.waiting) >= waveSize then
        self.sharedAt, recipient = at, nil
    end
    local rows = self:rows(self.core.character) or {}
    for _, active in ipairs({ true, false }) do
        for _, row in pairs(rows) do
            if Model.active(row, at) == active then
                self:reply(row, recipient)
            end
        end
    end
    self:recoverArchive(recipient)
end

function Exchange:receive(message, channel, sender, now)
    if message == "H" and channel == "GUILD" then
        local at = self.platform:serverTime()
        if at then
            self.turns:ask(sender, now, at)
        end
        return
    end
    local at = self.platform:serverTime()
    local row = at and Model.decode(message, at)
    if row then
        local accepted = self:acceptListing(sender, row)
        if accepted and addon.DebugLog then
            addon.DebugLog.event("recipe_sync_applied")
        end
    end
end

-- Sixteen of the old closed listings at each answer, from where the one before
-- to the same recipient ended.
function Exchange:recoverArchive(recipient)
    local rows = self:rows(self.core.character, false, true)
    if not rows then
        return
    end
    local reader, keys = recipient or "", {}
    for key in pairs(rows) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    local first = math.min(self.archiveCursor[reader] or 1, math.max(1, #keys))
    for index = first, math.min(first + 15, #keys) do
        self:reply(rows[keys[index]], recipient)
    end
    self.archiveCursor[reader] = first + 16 <= #keys and first + 16 or nil
end

function Exchange:tick(now, canSend)
    if not self.registered then
        return false
    end
    if now >= self.scanAt then
        self.scanAt = now + 2
        local at = self.platform:serverTime()
        if at and self.core:verified() then
            local bags, bank = self:checkLocal(at)
            if
                not self.reconciled
                or now >= self.reconciled
                or bags ~= self.demandBags
                or bank ~= self.demandBank
            then
                self:checkMatches(at)
                addon.RecipeDemand.check(self, bags, bank, at)
                self.demandBags, self.demandBank = bags, bank
                self.reconciled = now + 30
            end
        end
    end
    self.turns:tick(now)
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
    local result = self.core:sendAddon(text, packet and packet.recipient, Exchange.prefix)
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
    -- "bags" lists every copy the character owns: bags, bank and inbox.
    local bags = kind == "bags" and self:inventory("bags")
    local bank = bags and self:inventory("bank")
    local mailbox = bags and self:inventory("mailbox")
    local roster = self.core.roster
    local cached = self.findCache[kind]
    if
        cached
        and cached.roster == roster
        and cached.bags == bags
        and cached.bank == bank
        and cached.mailbox == mailbox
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
        local bySpell = {}
        for _, source in ipairs({ { "bags", bags }, { "bank", bank }, { "mailbox", mailbox } }) do
            local place, inventory = source[1], source[2]
            for spell, entry in pairs(inventory.recipes) do
                local row = bySpell[spell]
                if not row then
                    local acquired = place == "bags" and self.recent[spell]
                    local recent = acquired and acquired > at - Model.day and acquired or nil
                    expire(recent and recent + Model.day)
                    row = { recipe = entry.recipe, acquired = recent, places = {} }
                    bySpell[spell] = row
                    result[#result + 1] = row
                end
                row.places[#row.places + 1] = { place = place, count = entry.count, at = inventory.at }
            end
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
    self.findCache[kind] =
        { rows = result, roster = roster, bags = bags, bank = bank, mailbox = mailbox, expires = expires }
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
