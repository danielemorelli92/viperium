local _, addon = ...
local Order, Codec = addon.Order, addon.OrderWire
local Crafting = {}
Crafting.__index = Crafting
addon.Crafting = Crafting

local integer = addon.isInteger
local maxID = 4294967295
local day = 86400
local claimWindow = 8
local maxActive = 16
local moderationActions = { moderate = true, extend = true, method = true }
local deliverySignals = {
    confirm = "order_reserved",
    release = "order_released",
    sent = "order_sent",
    receive = "order_received",
    cancel = "order_closed",
    moderate = "order_closed",
}

function Crafting.new(core)
    return setmetatable({
        core = core,
        pending = {},
        claims = {},
        publicClaims = {},
        replies = {},
        served = {},
        queries = {},
        retries = {},
        outcomes = {},
        catalogueRevision = 0,
        deliveries = addon.DeliveryObservations.new(core),
    }, Crafting)
end

function Crafting:reset()
    self.transport, self.pingAt, self.registerAt, self.maintenanceAt = nil, nil, nil, nil
    self.pending, self.claims, self.replies, self.queries, self.retries = {}, {}, {}, {}, {}
    self.outcomes, self.nextCompaction, self.reconcileAt = {}, nil, nil
    self.publicClaims, self.served = {}, {}
    self.audit, self.auditReplies = nil, nil
    self.preparedBags, self.preparedCounts = nil, nil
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

function Crafting:closedOrders(data, personal, create)
    if not personal then
        if create then
            data.closed = data.closed or {}
        end
        return data.closed
    end
    local guid = self.core.character
    if create then
        data.closedPersonal = data.closedPersonal or {}
        data.closedPersonal[guid] = data.closedPersonal[guid] or {}
    end
    return data.closedPersonal and data.closedPersonal[guid]
end

function Crafting:compact(data, storage, personal, at)
    for key, order in pairs(storage or {}) do
        if not self.pending[key] and Order.canArchive(order, at) then
            addon.Finalizations.order(self.core, order)
            self:closedOrders(data, personal, true)[key] = {
                owner = order.owner,
                artisan = order.assignee,
                at = order.changed,
                state = Order.state(order, at),
                history = order.owner == self.core.character and order.history or nil,
                auditHistory = order.owner == self.core.character and order.auditHistory or nil,
            }
            storage[key] = nil
            self.listCache = nil
        end
    end
end

function Crafting:get(owner, id)
    local data = self:data(false)
    local key = Order.key(owner, id)
    local personal = data and self:personal(data, false)
    return data and (data.shared[key] or (personal and personal[key]))
end

function Crafting:save(order)
    local data = self:data(true)
    local key = Order.key(order.owner, order.id)
    local personal = self:personal(data, order.target ~= nil)
    local storage = order.target and personal or data.shared
    local closed = self:closedOrders(data, true, false)
    local closedPublic = self:closedOrders(data, false, false)
    if (closed and closed[key]) or (closedPublic and closedPublic[key]) then
        return false
    end
    if not storage[key] then
        local total = 0
        for _ in pairs(storage) do
            total = total + 1
        end
        if total >= 1024 then
            local at = self.core.platform:serverTime()
            if at then
                self:compact(data, storage, order.target ~= nil, at)
                total = 0
                for _ in pairs(storage) do
                    total = total + 1
                end
            end
            if total >= 1024 then
                return false
            end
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
    local key = not recipient and order.id or nil
    if order.target then
        recipient = order.target
    end
    if self.transport then
        return self.transport:enqueue(Codec.fragments(order), recipient, key)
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

function Crafting:invalidateCatalogue()
    self.catalogueRevision = self.catalogueRevision + 1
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
        self:invalidateCatalogue()
        self.core.upgrades:dirty()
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
        self.transport:enqueue(
            { table.concat({ "R", profession, revision, active and 1 or 0 }, "|") },
            nil,
            "R/" .. profession
        )
    end
    return "craftSaved"
end

function Crafting:eligible(guid, order, profile)
    local data = self:data(false)
    if not (data and data.artisans[guid]) then
        return false
    end
    profile = profile or self.core.profiles:memberProfile(guid)
    local recipes = profile and profile.recipes
    for _, skill in ipairs((profile and profile.professions and profile.professions.values) or {}) do
        local profession = skill.id
        if
            (order.profession == 0 or order.profession == profession)
            and self:registered(guid, profession)
            and Order.offerMatches(recipes and recipes[profession], order.recipe, order.item)
        then
            return true
        end
    end
    return false
end

function Crafting:hasSupplier(order)
    local core, data = self.core, self:data(false)
    for guid in pairs(data and data.artisans or {}) do
        if guid ~= core.character and core.roster.members[guid] and self:eligible(guid, order) then
            return true
        end
    end
    return false
end

function Crafting:create(input)
    local core = self.core
    local now = core.platform:serverTime()
    if not now or not core:verified() then
        return nil, "unavailable"
    end
    local profession, recipe = input.profession or 0, input.recipe or 0
    local quantity, method = input.quantity, input.method
    local duration = Order.durations[input.duration]
    local item, variant = Order.item(input.item)
    local reason, notes = input.reason, input.notes
    local materials = Order.materials(input.materials or "")
    if
        not integer(profession, 0, maxID)
        or not integer(recipe, 0, maxID)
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
    if not self.transport then
        return nil, "unavailable"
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
    if not target and not self:hasSupplier({ profession = profession, recipe = recipe, item = item }) then
        return nil, "craftIneligible"
    end
    for _, existing in ipairs(self:list()) do
        if existing.owner == core.character and now - existing.created < 10 then
            return nil, "craftCreateCooldown"
        end
    end
    if self:activeCount(now) >= maxActive then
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
    if not self.transport.outbox:canEnqueue() then
        return nil, "syncQueueFull"
    end
    if not Codec.fragments(order) or not self:save(order) then
        return nil, "craftLimit"
    end
    self:publish(order)
    if addon.DebugLog then
        addon.DebugLog.event("order_created")
    end
    return order, "craftSaved"
end

function Crafting:activeCount(now)
    local active = 0
    for _, existing in ipairs(self:list()) do
        if existing.owner == self.core.character and Order.open(existing, now) then
            active = active + 1
        end
    end
    return active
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
            return Order.key(a.owner, a.id) < Order.key(b.owner, b.id)
        end
        return a.created > b.created
    end)
    self.listCache, self.listRoster, self.listData = orders, self.core.roster, data
    return orders
end

local servedWindow = 600

function Crafting:reply(sender, now)
    if now < (self.replies[sender] or 0) then
        return
    end
    -- A peer that stayed online since our last full answer received every later
    -- change live. Answer it again only after it went offline or after a while.
    local since = self.core.sync and self.core.sync:presentSince(sender)
    local served = self.served[sender]
    if served and served.since == since and now < served.at + servedWindow then
        return
    end
    self.served[sender] = since and { since = since, at = now } or nil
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
    local live, closed = {}, {}
    local server = self.core.platform:serverTime()
    for _, order in ipairs(self:list()) do
        if order.owner == guid and (not order.target or order.target == sender) then
            local group = Order.open(order, server) and live or closed
            group[#group + 1] = order
        end
    end
    local count = 0
    for _, group in ipairs({ live, closed }) do
        for _, order in ipairs(group) do
            if not self:publish(order, sender) then
                return
            end
            count = count + 1
            if count >= 16 then
                return
            end
        end
    end
end

function Crafting:request(order)
    if self.transport and order.owner ~= self.core.character then
        local key, now = Order.key(order.owner, order.id), self.core.platform:time()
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
    local key = Order.key(sender, id)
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
        addon.Finalizations.order(self.core, order)
        if addon.DebugLog then
            addon.DebugLog.event("order_sync_applied")
        end
        local key = Order.key(order.owner, order.id)
        self.publicClaims[key] = nil
        if not (self.pending[key] and self.pending[key].evidence) then
            self.pending[key], self.retries[key] = nil, nil
        end
        if order.target or order.assignee == self.core.character then
            self.core:notify("noticeOrder", false, nil, key, "crafting", key, order.changed)
        elseif
            not current
            and order.owner ~= self.core.character
            and Order.state(order, self.core.platform:serverTime()) == "open"
            and self:eligible(self.core.character, order)
        then
            self.core:notify("noticeCompatibleOrder", false, nil, key, "crafting")
        end
    end
end

function Crafting:candidate(order)
    local claim = self.claims[order.id]
    local at = self.core.platform:serverTime()
    if
        claim
        and at
        and claim.at + day > at
        and claim.revision == order.revision
        and self.core.roster.members[claim.guid]
        and self:eligible(claim.guid, order)
    then
        return claim.guid
    end
end

function Crafting:publicClaim(order, now)
    local claim = not order.target and self.publicClaims[Order.key(order.owner, order.id)]
    if
        now
        and claim
        and claim.revision == order.revision
        and claim.at + day > now
        and self.core.roster.members[claim.guid]
    then
        return claim
    end
end

function Crafting:observeClaim(owner, id, revision, actor, at, now)
    local order = self:get(owner, id)
    if
        not order
        or order.target
        or actor == owner
        or not self.core.roster.members[actor]
        or order.status ~= "open"
        or order.revision ~= revision
        or at < math.max(order.created, now - day)
        or at > now + 30
        or at >= order.expires
        or not Order.open(order, now)
    then
        return
    end
    local previous = self:publicClaim(order, now)
    if not previous or at < previous.at or (at == previous.at and actor < previous.guid) then
        self.publicClaims[Order.key(owner, id)] = { guid = actor, at = at, revision = revision }
    end
    if owner == self.core.character then
        self:acceptAction(actor, id, revision, "claim", { quantity = 0, row = 0 }, at, now)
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
        if
            actor == order.owner
            or order.status ~= "open"
            or at >= order.expires
            or now - at >= day
            or not Order.open(order, now)
        then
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
            self.claims[id] = {
                guid = actor,
                revision = revision,
                at = at,
                decideAt = claim and claim.revision == revision and claim.decideAt
                    or now + (order.target and 0 or claimWindow),
            }
            self.reconcileAt = nil
            core:notify("noticeOrderClaim")
        end
        if order.target then
            self:acceptAction(core.character, id, revision, "confirm", { quantity = 0, row = 0 }, now, now)
        end
        return true
    end
    if action == "confirm" then
        argument.candidate = self:candidate(order)
    end
    local moderate = moderationActions[action] and not order.target and self:canModerate(actor)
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
    if not self.transport.outbox:canEnqueue(1, order.id, action ~= "public" and order.target or nil) then
        return false, "syncQueueFull"
    end
    local before = Order.state(order, now)
    if Order.apply(order, actor, action, argument, now, moderate, at) then
        Order.recordDelivery(order, actor, action, argument, at)
        self:noticeShipment(order, before, now)
        addon.Finalizations.order(self.core, order)
        if addon.DebugLog and deliverySignals[action] then
            addon.DebugLog.event(deliverySignals[action])
        end
        if action == "confirm" then
            order.reservedAt = now
        elseif action == "release" then
            order.reservedAt = nil
        end
        self.claims[id] = nil
        self.publicClaims[Order.key(order.owner, order.id)] = nil
        if action == "public" then
            self:save(order)
        end
        self:publish(order)
        return true
    end
    return false
end

-- Shipment completes an order, so the requester is told once to collect the mail.
-- The local marker is never published and survives replays and relogs.
function Crafting:noticeShipment(order, before, now)
    if
        order.owner == self.core.character
        and order.lastAction == "sent"
        and before ~= "completed"
        and Order.state(order, now) == "completed"
        and not order.shipmentNoticed
    then
        order.shipmentNoticed = now
        local key = Order.key(order.owner, order.id)
        self.core:notify("noticeOrderShipped", false, nil, key, "crafting", key, now)
    end
end

function Crafting:act(order, action, quantity, row, evidence)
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
    local argument = { quantity = quantity, row = row }
    if evidence then
        argument.source, argument.token = evidence.source, evidence.token
    end
    local guid = core.character
    if order.owner == guid then
        if action == "extend" and Order.revivable(order, now) and self:activeCount(now) >= maxActive then
            return "craftLimit"
        end
        local saved, status = self:acceptAction(guid, order.id, order.revision, action, argument, now, now)
        return saved and "craftSaved" or status or "craftInvalidAction"
    end
    if action == "claim" then
        if not self:eligible(guid, order) then
            return "craftIneligible"
        end
        if order.status ~= "open" or not Order.open(order, now) then
            return "craftInvalidAction"
        end
    elseif moderationActions[action] then
        if order.target or not self:canModerate(guid) then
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
        action ~= "claim"
        and not Order.canApply(order, guid, action, argument, now, moderationActions[action])
    then
        return "craftInvalidAction"
    end
    local key = Order.key(order.owner, order.id)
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
    self.outcomes[key] = nil
    self.pending[key] = {
        id = order.id,
        owner = order.owner,
        packet = Codec.action(order.id, order.revision, action, argument, now),
        evidence = argument.token,
        at = now,
        action = action,
        revision = order.revision,
    }
    if action == "claim" and not order.target then
        self:observeClaim(order.owner, order.id, order.revision, guid, now, now)
    end
    return "craftAwaiting"
end

function Crafting:canModerate(actor)
    local core, policy = self.core, self.core.policy
    if not core:verified() or core.rosterStaleAt then
        return false
    end
    local role = addon.Permissions.roleFor(core.roster, policy.master, actor)
    return role == 1
        or role == 2
        or addon.Permissions.can(core.roster, policy.master, policy.deputy, actor, "moderatePublic")
end

function Crafting:pendingFor(order)
    return self.pending[Order.key(order.owner, order.id)]
end

local function mailCandidate(core, order, at)
    return order
        and order.assignee == core.character
        and order.method ~= 1
        and Order.open(order, at)
        and order.sent < order.quantity
        and core.roster.members[order.owner]
end

function Crafting:canDraft(order)
    local core = self.core
    local at = core.platform:serverTime()
    return at and core:verified() and mailCandidate(core, order, at)
end

function Crafting:singleMailOrder()
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:verified() then
        return nil
    end
    local order
    for _, row in ipairs(self:list()) do
        if mailCandidate(core, row, at) then
            if order then
                return nil
            end
            order = row
        end
    end
    return order
end

function Crafting:draftMail(order)
    local member = self:canDraft(order)
    if not member or not member.target then
        return "craftInvalidAction"
    end
    local status = addon.DeliveryReader.draft(self.core, member.target, order)
    if
        status == "craftMailDrafted"
        or status == "craftMailDraftAttachments"
        or status == "craftMailDraftReview"
    then
        if addon.DebugLog then
            addon.DebugLog.event("order_mail_draft_prepared")
        end
    end
    return status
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
    self.deliveries:advanceMaterials(server)
    if now >= (self.reconcileAt or 0) then
        self.reconcileAt = now + (next(self.claims) and 2 or 15)
        addon.OrderLifecycle.reconcile(self, server)
        addon.OrderReadiness.check(self, server)
    end
    if now >= (self.nextCompaction or 0) then
        self.nextCompaction = now + 600
        local data = self:data(false)
        if data then
            self:compact(data, data.shared, false, server)
            self:compact(data, self:personal(data, false), true, server)
        end
    end
    for key, entry in pairs(self.outcomes) do
        if now >= entry.expires then
            self.outcomes[key] = nil
        end
    end
    for key, job in pairs(self.pending) do
        local order = self:get(job.owner, job.id)
        if
            not order
            or not self.core.roster.members[job.owner]
            or (job.evidence and server - job.at > 7 * day)
            or (job.action == "claim" and server - job.at >= day)
            or (
                not job.evidence
                and (
                    job.revision ~= order.revision
                    or (not Order.open(order, server) and job.action ~= "returned" and job.action ~= "sent")
                    or (job.action == "sent" and server - job.at > 7 * 86400)
                )
            )
        then
            self.pending[key], self.retries[key] = nil, nil
        elseif now >= (self.retries[key] or 0) then
            self.retries[key] = now + 12
            local member = self.core.roster.members[job.owner]
            if member.presence ~= "memberStatusOffline" then
                self.transport:enqueue({ job.packet }, job.owner)
            end
            if job.action == "claim" and not order.target and server >= (job.nextPublicAt or 0) then
                if self.transport:enqueue({ "T|" .. job.owner .. "|" .. job.packet }) then
                    job.nextPublicAt = server + (member.presence == "memberStatusOffline" and 120 or 60)
                end
            end
        end
    end
end

function Crafting:tick(now, canSend)
    self:maintain(now)
    return self.transport and self.transport:tick(now, canSend)
end

function Crafting:observe(event, first, second)
    self.deliveries:observe(event, first, second)
end

function Crafting:deliverySuggestions(order)
    if self.core:verified() then
        return self.deliveries:suggestions(order)
    end
    return {}
end

function Crafting:confirmDelivery(order, option)
    if not self.core:verified() or self:get(order.owner, order.id) ~= order then
        return "unavailable"
    end
    if self:pendingFor(order) then
        return "craftAwaiting"
    end
    for _, current in ipairs(self:deliverySuggestions(order)) do
        if
            current.token == option.token
            and current.action == option.action
            and current.quantity == option.quantity
            and current.row == option.row
        then
            local result = self:act(order, current.action, current.quantity, current.row, current)
            if result == "craftSaved" or result == "craftAwaiting" then
                self.deliveries.consume(current)
            end
            return result
        end
    end
    return "craftEvidenceUnavailable"
end

function Crafting:acceptEvidence(actor, id, revision, action, argument, at, now)
    local order = self:get(self.core.character, id)
    if not order or (order.target and order.target ~= actor) then
        return
    end
    local previous = Order.findEvidence(order, actor, argument.token)
    local status = "r"
    if previous then
        if
            previous.revision == revision + 1
            and previous.action == action
            and previous.row == argument.row
            and previous.source == argument.source
            and previous.quantity == argument.quantity
        then
            status = "a"
        end
    elseif actor == order.assignee then
        if revision ~= order.revision then
            status = "c"
        else
            local applied, reason = self:acceptAction(actor, id, revision, action, argument, at, now)
            if reason == "syncQueueFull" then
                return
            end
            if applied then
                status = "a"
            end
        end
    end
    local transport = self.transport
    if transport then
        transport:enqueue({ Codec.evidenceResult(id, argument.token, status) }, actor)
        if revision < order.revision then
            self:replyToOrder(actor, id, self.core.platform:time())
        end
    end
end

function Crafting:evidenceResult(owner, id, token, status, now)
    local key = Order.key(owner, id)
    local pending = self.pending[key]
    if pending and pending.evidence == token then
        self.pending[key], self.retries[key] = nil, nil
        if status ~= "a" then
            self.deliveries:release(token)
        end
        self.outcomes[key] = { status = status, expires = now + 180 }
        local order = self:get(owner, id)
        if order and order.revision <= pending.revision then
            self:request(order)
        end
    end
end

function Crafting:deliveryOutcome(order)
    local result = self.outcomes[Order.key(order.owner, order.id)]
    if result then
        return result.status
    end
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
            and not self:publicClaim(order, now)
            and self:eligible(self.core.character, order, profile)
        then
            count = count + 1
        end
    end
    return count
end

Crafting.catalog = addon.CraftCatalog.search

function Crafting:isArtisan(guid)
    local data = self:data(false)
    for _, registration in pairs((data and data.artisans[guid]) or {}) do
        if registration.active then
            return true
        end
    end
    return false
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
