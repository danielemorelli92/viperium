local _, addon = ...
local Order, Codec = addon.Order, addon.OrderWire
local Crafting = {}
Crafting.__index = Crafting
addon.Crafting = Crafting

local integer = addon.isInteger
local maxID = 4294967295
local function orderKey(owner, id)
    return owner .. "/" .. id
end

function Crafting.new(core)
    return setmetatable({
        core = core,
        pending = {},
        claims = {},
        replies = {},
        queries = {},
        retries = {},
        deliveries = addon.DeliveryObservations.new(core),
    }, Crafting)
end

function Crafting:reset()
    self.transport, self.pingAt, self.registerAt, self.maintenanceAt = nil, nil, nil, nil
    self.pending, self.claims, self.replies, self.queries, self.retries = {}, {}, {}, {}, {}
    self.deliveries = addon.DeliveryObservations.new(self.core)
end

function Crafting:start(now)
    if not self.transport and now >= (self.registerAt or 0) then
        if self.core.platform:register(Codec.prefix) then
            self.transport = addon.OrderTransport.new(self.core, self)
            local data = self:data(false)
            if data then
                data.intents = data.intents or {}
                self.pending = data.intents[self.core.character] or {}
                self:touch()
            end
        else
            self.registerAt = now + 30
        end
    end
end

-- Shared records and locally addressed personal copies have distinct keys.
-- Switching characters on an installation never changes personal visibility.
function Crafting:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.crafting) ~= "table" and create then
        guild.crafting = { shared = {}, personal = {}, artisans = {}, intents = {} }
    end
    return guild.crafting
end

function Crafting:personal(data, create)
    local guid = self.core.character
    if not data.personal[guid] and create then
        data.personal[guid] = {}
    end
    return data.personal[guid]
end

function Crafting:get(owner, id)
    local data = self:data(false)
    local key = orderKey(owner, id)
    local personal = data and self:personal(data, false)
    return data and (data.shared[key] or (personal and personal[key]))
end

function Crafting:save(order)
    local data = self:data(true)
    local key = orderKey(order.owner, order.id)
    local personal = self:personal(data, order.target ~= nil)
    local storage = order.target and personal or data.shared
    if not storage[key] then
        local total = 0
        for _ in pairs(storage) do
            total = total + 1
        end
        if total >= 1024 then
            return false
        end
    end
    storage[key] = order
    self.listCache = nil
    if not order.target and personal then
        personal[key] = nil
    end
    return true
end

function Crafting:publish(order, recipient)
    if order.target then
        recipient = order.target
    end
    if self.transport then
        return self.transport:enqueue(Codec.fragments(order), recipient)
    end
end

function Crafting:touch()
    local now = self.core.platform:time()
    if now and self.transport and now >= (self.pingAt or 0) and self.transport:enqueue({ "H" }) then
        self.pingAt = now + 60
    end
end

function Crafting:registered(guid, profession)
    local data = self:data(false)
    local rows = data and data.artisans[guid]
    return rows and rows[profession] and rows[profession].active or false
end

function Crafting:acceptRegistration(guid, profession, revision, active)
    local data = self:data(true)
    local rows = data.artisans[guid]
    if not rows then
        rows = {}
        data.artisans[guid] = rows
    end
    local previous = rows[profession]
    if not previous then
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        if count >= 32 then
            return
        end
    end
    if not previous or revision > previous.revision then
        rows[profession] = { revision = revision, active = active }
    end
end

function Crafting:setRegistration(profession, active)
    local core = self.core
    if not integer(profession, 1, maxID) or not core:verified() then
        return "unavailable"
    end
    local profile = core.profiles:localProfile(core.character)
    local found = false
    for _, row in ipairs((profile and profile.professions and profile.professions.values) or {}) do
        if row.id == profession then
            found = true
            break
        end
    end
    if active and not found then
        return "craftNoProfession"
    end
    local data = self:data(true)
    local rows = data.artisans[core.character]
    local previous = rows and rows[profession]
    if previous and previous.active == active then
        return "craftSaved"
    end
    local revision = (previous and previous.revision or 0) + 1
    self:acceptRegistration(core.character, profession, revision, active)
    if self.transport then
        self.transport:enqueue({ table.concat({ "R", profession, revision, active and 1 or 0 }, "|") })
    end
    return "craftSaved"
end

function Crafting:eligible(guid, order, profile)
    if not self:registered(guid, order.profession) then
        return false
    end
    local core = self.core
    profile = profile or core.profiles:memberProfile(guid)
    return Order.offerMatches(profile, order.profession, order.recipe, order.item)
end

function Crafting:create(input)
    local core = self.core
    local now = core.platform:serverTime()
    if not now or not core:verified() then
        return nil, "unavailable"
    end
    local profession, recipe, quantity, method = input.profession, input.recipe, input.quantity, input.method
    local duration = Order.durations[input.duration]
    local item, variant = Order.item(input.item)
    local reason, notes = input.reason, input.notes
    local materials = Order.materials(input.materials or "")
    if
        not integer(profession, 1, maxID)
        or not integer(recipe, 1, maxID)
        or not item
        or not integer(quantity, 1, Order.maxQuantity)
        or not integer(method, 0, 2)
        or not duration
        or type(reason) ~= "string"
        or #reason > 60
        or reason:find("%c")
        or type(notes) ~= "string"
        or #notes > 100
        or notes:find("%c")
        or not materials
    then
        return nil, "craftInvalid"
    end
    local target = input.target
    if
        target
        and (
            target == core.character
            or not core.roster.members[target]
            or not self:eligible(target, { profession = profession, recipe = recipe, item = item })
        )
    then
        return nil, "craftIneligible"
    end
    if not addon.DeliveryReader.transferable(core.platform, variant or item) then
        return nil, "craftTransferUnknown"
    end
    local active = 0
    for _, existing in ipairs(self:list()) do
        if existing.owner == core.character and Order.open(existing, now) then
            active = active + 1
        end
    end
    if active >= 16 then
        return nil, "craftLimit"
    end
    local id = core.platform:nonce(core.character .. ":order")
    if self:get(core.character, id) then
        return nil, "craftRetry"
    end
    local order = {
        owner = core.character,
        id = id,
        revision = 1,
        generation = 0,
        status = "open",
        profession = profession,
        recipe = recipe,
        item = item,
        variant = variant,
        quantity = quantity,
        method = method,
        created = now,
        expires = now + duration,
        changed = now,
        sent = 0,
        received = 0,
        target = target,
        reason = reason,
        notes = notes,
        materials = materials,
    }
    if not Codec.fragments(order) or not self:save(order) then
        return nil, "craftLimit"
    end
    self:publish(order)
    return order, "craftSaved"
end

function Crafting:list()
    local data = self.core:verified() and self:data(false)
    if data and self.listCache and self.listRoster == self.core.roster and self.listData == data then
        return self.listCache
    end
    local orders = {}
    if data then
        for _, storage in ipairs({ data.shared, self:personal(data, false) or {} }) do
            for _, order in pairs(storage) do
                if self.core.roster.members[order.owner] then
                    orders[#orders + 1] = order
                end
            end
        end
    end
    table.sort(orders, function(a, b)
        if a.created == b.created then
            return orderKey(a.owner, a.id) < orderKey(b.owner, b.id)
        end
        return a.created > b.created
    end)
    self.listCache, self.listRoster, self.listData = orders, self.core.roster, data
    return orders
end

function Crafting:reply(sender, now)
    if now < (self.replies[sender] or 0) then
        return
    end
    self.replies[sender] = now + 55
    local data, guid = self:data(false), self.core.character
    if not data then
        return
    end
    local registered = data.artisans[guid]
    for profession, value in pairs(registered or {}) do
        self.transport:enqueue(
            { table.concat({ "R", profession, value.revision, value.active and 1 or 0 }, "|") },
            sender
        )
    end
    local count = 0
    for _, order in ipairs(self:list()) do
        if order.owner == guid and (not order.target or order.target == sender) then
            self:publish(order, sender)
            count = count + 1
            if count >= 16 then
                break
            end
        end
    end
end

function Crafting:request(order)
    if self.transport and order.owner ~= self.core.character then
        local key, now = orderKey(order.owner, order.id), self.core.platform:time()
        if
            now
            and now >= (self.queries[key] or 0)
            and self.transport:enqueue({ "Q|" .. order.id }, order.owner)
        then
            self.queries[key] = now + 15
        end
    end
end

function Crafting:replyToOrder(sender, id, now)
    local order = self:get(self.core.character, id)
    local key = orderKey(sender, id)
    if
        order
        and (not order.target or order.target == sender)
        and now >= (self.queries[key] or 0)
        and self:publish(order, sender)
    then
        self.queries[key] = now + 15
    end
end

function Crafting:acceptSnapshot(order)
    local current = self:get(order.owner, order.id)
    if current then
        if
            order.revision <= current.revision
            or order.created ~= current.created
            or order.item ~= current.item
            or order.recipe ~= current.recipe
            or order.profession ~= current.profession
            or order.variant ~= current.variant
            or order.quantity ~= current.quantity
            or (current.target ~= order.target and order.target)
            or order.changed < current.changed
            or (
                (current.status == "completed" or current.status == "cancelled")
                and current.status ~= order.status
            )
        then
            return
        end
    end
    if self:save(order) then
        local key = orderKey(order.owner, order.id)
        self.pending[key], self.retries[key] = nil, nil
        if order.target or order.assignee == self.core.character then
            self.core:notify("noticeOrder")
        end
    end
end

function Crafting:candidate(order)
    local claim = self.claims[order.id]
    if
        claim
        and claim.revision == order.revision
        and self.core.roster.members[claim.guid]
        and self:eligible(claim.guid, order)
    then
        return claim.guid
    end
end

function Crafting:acceptAction(actor, id, revision, action, argument, at, now)
    local core = self.core
    local order = self:get(core.character, id)
    if not order or at < order.created or at > now + 30 then
        return false
    end
    if order.target and actor ~= order.target and actor ~= order.owner then
        return false
    end
    if order.revision ~= revision then
        if order.revision > revision and actor ~= order.owner then
            self:replyToOrder(actor, id, core.platform:time())
        end
        return false
    end
    if action == "claim" then
        if actor == order.owner or order.status ~= "open" or not Order.open(order, now) then
            return false
        end
        if not self:eligible(actor, order) then
            core.profiles:requestMemberProfile(actor, true)
            return false
        end
        local claim = self.claims[id]
        if
            not claim
            or claim.revision ~= revision
            or not self:eligible(claim.guid, order)
            or at < claim.at
            or (at == claim.at and actor < claim.guid)
        then
            self.claims[id] = { guid = actor, revision = revision, at = at }
            core:notify("noticeOrderClaim")
        end
        return true
    end
    if action == "confirm" then
        argument.candidate = self:candidate(order)
    end
    local policy = core.policy
    local moderate = action == "moderate"
        and addon.Permissions.can(core.roster, policy.master, policy.deputy, actor, "moderatePublic")
    if action == "public" then
        local public = self:data(false).shared
        local total = 0
        for _ in pairs(public) do
            total = total + 1
        end
        if total >= 1024 then
            return false
        end
    end
    if Order.apply(order, actor, action, argument, now, moderate) then
        self.claims[id] = nil
        if action == "public" then
            self:save(order)
        end
        self:publish(order)
        return true
    end
    return false
end

function Crafting:act(order, action, quantity, row)
    local core = self.core
    local now = core.platform:serverTime()
    if
        not now
        or not core:verified()
        or not Order.actions[action]
        or self:get(order.owner, order.id) ~= order
    then
        return "unavailable"
    end
    quantity, row = quantity or 0, row or 0
    if not integer(quantity, 0, Order.maxQuantity) or not integer(row, 0, Order.maxMaterials) then
        return "craftInvalid"
    end
    local guid = core.character
    if order.owner == guid then
        return self:acceptAction(
            guid,
            order.id,
            order.revision,
            action,
            { quantity = quantity, row = row },
            now,
            now
        ) and "craftSaved" or "craftInvalidAction"
    end
    if action == "claim" then
        if not self:eligible(guid, order) then
            return "craftIneligible"
        end
        if order.status ~= "open" or not Order.open(order, now) then
            return "craftInvalidAction"
        end
    elseif action == "moderate" then
        if order.target or not core.policy:can("moderatePublic") then
            return "craftInvalidAction"
        end
    elseif
        order.assignee ~= guid
        or (
            action ~= "release"
            and action ~= "wait"
            and action ~= "work"
            and action ~= "sent"
            and action ~= "material"
            and action ~= "returned"
        )
    then
        return "craftInvalidAction"
    end
    if
        action ~= "claim" and not Order.canApply(order, guid, action, { quantity = quantity, row = row }, now)
    then
        return "craftInvalidAction"
    end
    local key = orderKey(order.owner, order.id)
    local pending = self.pending[key]
    if pending then
        return "craftAwaiting"
    end
    local count = 0
    for _ in pairs(self.pending) do
        count = count + 1
    end
    if count >= 16 then
        return "craftLimit"
    end
    local data = self:data(true)
    data.intents = data.intents or {}
    data.intents[guid] = self.pending
    self.pending[key] = {
        id = order.id,
        owner = order.owner,
        packet = Codec.action(order.id, order.revision, action, quantity, row, now),
        at = now,
        action = action,
        revision = order.revision,
    }
    return "craftAwaiting"
end

function Crafting:pendingFor(order)
    return self.pending[orderKey(order.owner, order.id)]
end

function Crafting:maintain(now)
    if not self.transport or now < (self.maintenanceAt or 0) then
        return
    end
    self.maintenanceAt = now + 2
    local server = self.core.platform:serverTime()
    if not server then
        return
    end
    for key, job in pairs(self.pending) do
        local order = self:get(job.owner, job.id)
        if
            not order
            or not self.core.roster.members[job.owner]
            or job.revision ~= order.revision
            or (not Order.open(order, server) and job.action ~= "returned")
        then
            self.pending[key], self.retries[key] = nil, nil
        elseif now >= (self.retries[key] or 0) and self.transport:enqueue({ job.packet }, job.owner) then
            self.retries[key] = now + 12
        end
    end
end

function Crafting:observe(event, first, second)
    self.deliveries:observe(event, first, second)
end

function Crafting:deliveryObservation(order)
    return self.deliveries:deliveryObservation(order)
end

function Crafting:availableCount()
    local now, count = self.core.platform:serverTime(), 0
    local profile = self.core.profiles:localProfile(self.core.character)
    if not profile then
        return 0
    end
    for _, order in ipairs(self:list()) do
        if
            order.owner ~= self.core.character
            and Order.state(order, now) == "open"
            and self:eligible(self.core.character, order, profile)
        then
            count = count + 1
        end
    end
    return count
end

function Crafting:catalog(query, guid)
    local core = self.core
    query = addon.trim(query)
    if query == "" and not guid then
        return {}
    end
    local item = Order.item(query)
    query = addon.asciiLower(query)
    local rows, pending = {}, 0
    for _, member in ipairs(core:visibleMembers() or {}) do
        local profile = core.profiles:memberProfile(member.guid)
        if (not guid or guid == member.guid) and profile and profile.recipes then
            for profession, group in pairs(profile.recipes) do
                for recipe, entry in pairs(group.values) do
                    local output = entry.output and entry.output.item
                    if
                        (item and (item == recipe or item == output or item == profession))
                        or (
                            not item
                            and (
                                addon.asciiLower(entry.name):find(query, 1, true)
                                or addon.asciiLower(group.name):find(query, 1, true)
                            )
                        )
                    then
                        rows[#rows + 1] = {
                            guid = member.guid,
                            member = member.target,
                            profession = profession,
                            professionName = group.name,
                            recipe = recipe,
                            item = output,
                            name = entry.name,
                            observedAt = entry.observedAt,
                            registered = self:registered(member.guid, profession),
                        }
                    end
                end
            end
        elseif
            pending < 5
            and member.guid ~= core.character
            and core.sync
            and core.sync.peers[member.guid]
        then
            pending = pending + 1
            core.profiles:requestMemberProfile(member.guid)
        end
    end
    table.sort(rows, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        if a.member ~= b.member then
            return a.member < b.member
        end
        return a.recipe < b.recipe
    end)
    return rows, pending
end

function Crafting:hasArtisanRecipes(guid)
    local profile = self.core.profiles:memberProfile(guid)
    for profession, group in pairs((profile and profile.recipes) or {}) do
        if self:registered(guid, profession) then
            for _, recipe in pairs(group.values) do
                if recipe.output and recipe.output.item then
                    return true
                end
            end
        end
    end
    return false
end
