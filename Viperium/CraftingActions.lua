local _, addon = ...
-- The actions on an order: those of this character, those that arrive for its own
-- orders, the claims and who gets the order, the officers.
local Order, Codec = addon.Order, addon.OrderWire
local Crafting = addon.Crafting

local integer = addon.isInteger
local day = 86400
local claimWindow = 8
local maxActive = Crafting.maxActive
local moderationActions = { moderate = true, extend = true, method = true }
local deliverySignals = {
    confirm = "order_reserved",
    release = "order_released",
    sent = "order_sent",
    receive = "order_received",
    cancel = "order_closed",
    moderate = "order_closed",
}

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

-- The claims of a public order wait for each other a moment: the first one made has
-- the order. A personal one is confirmed at once.
local function acceptClaim(self, order, actor, at, now)
    local core, id, revision = self.core, order.id, order.revision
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
        -- Who claims is registered. Versions before 3.43 tell it only to
        -- who asks.
        if not self:registered(actor, order.profession) then
            self:touch()
        end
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

-- What follows an action: the reservation, the claims, the version for the others.
local function settle(self, order, action, now)
    local id = order.id
    if action == "confirm" then
        order.reservedAt = now
    elseif action == "release" then
        order.reservedAt = nil
    end
    local claim = self.claims[id]
    if claim and action == "refund" then
        -- The materials of the artisan before are back: who waits for the
        -- order is confirmed now.
        claim.revision = order.revision
    else
        self.claims[id] = nil
    end
    self.publicClaims[Order.key(order.owner, id)] = nil
    if action == "public" then
        self:save(order)
    end
    self:publish(order)
end

--- An action of a member on an order of this character, who alone changes it.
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
        return acceptClaim(self, order, actor, at, now)
    elseif action == "confirm" then
        argument.candidate = self:candidate(order)
    elseif action == "public" and addon.count(self:data(false).shared) >= 1024 then
        return false
    end
    if not self.transport.outbox:canEnqueue(1, order.id, action ~= "public" and order.target or nil) then
        return false, "syncQueueFull"
    end
    local moderate = moderationActions[action] and not order.target and self:canModerate(actor)
    local before = Order.state(order, now)
    if not Order.apply(order, actor, action, argument, now, moderate, at) then
        return false
    end
    Order.recordDelivery(order, actor, action, argument, at)
    self:noticeShipment(order, before, now)
    addon.Finalizations.order(core, order)
    if addon.DebugLog and deliverySignals[action] then
        addon.DebugLog.event(deliverySignals[action])
    end
    settle(self, order, action, now)
    return true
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
    local role = addon.Permissions.roleFor(core.roster, policy.record, actor)
    return role == 1
        or role == 2
        or addon.Permissions.can(core.roster, policy.record, actor, "moderatePublic")
end

function Crafting:pendingFor(order)
    return self.pending[Order.key(order.owner, order.id)]
end
