local _, addon = ...
-- The delivery of an order: the mail prepared, what was seen of a trade or of a mail
-- offered as evidence, and the answer to it.
local Order, Codec = addon.Order, addon.OrderWire
local Crafting = addon.Crafting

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

--- Whether the bags hold the item of an order. True when they can not be read.
function Crafting:inBags(order)
    local platform, api = self.core.platform, self.core.platform.api
    local count = platform:read(api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, order.item)
    return type(count) ~= "number" or count > 0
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
