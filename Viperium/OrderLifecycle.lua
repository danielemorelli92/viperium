local _, addon = ...
local Order, day = addon.Order, 86400
local Lifecycle = {}
addon.OrderLifecycle = Lifecycle

function Lifecycle.reconcile(self, at)
    local core = self.core
    for _, order in ipairs(self:list()) do
        if order.owner == core.character and Order.open(order, at) then
            local claim = self.claims[order.id]
            if claim and at >= claim.decideAt and self:candidate(order) then
                self:acceptAction(
                    core.character,
                    order.id,
                    order.revision,
                    "confirm",
                    { quantity = 0, row = 0 },
                    at,
                    at
                )
            elseif
                order.assignee
                and order.reservedAt
                and at >= order.reservedAt + day
                and at < order.expires
                and order.sent == 0
                and order.received == 0
                and Order.materialBalance(order) == 0
                and self.transport.outbox:canEnqueue(1, order.id, order.target)
            then
                if Order.apply(order, order.assignee, "release", { quantity = 0, row = 0 }, at) then
                    order.reservedAt = nil
                    self:publish(order)
                    core:notify("noticeOrderReservationEnded", true, nil, order.id)
                end
            end
        end
        if order.owner == core.character then
            Lifecycle.remind(self, order, at)
        end
    end
end

function Lifecycle.remind(self, order, at)
    local state = Order.state(order, at)
    if state == "completed" or state == "cancelled" or order.sent > order.received then
        return
    end
    local phase, notice
    if state == "expired" then
        phase, notice = 4, "noticeOrderExpired"
    elseif not order.assignee then
        if order.expires - at <= 3 * day and order.expires - order.created > 3 * day then
            phase, notice = 3, "noticeOrderExpiring"
        elseif at - order.created >= 14 * day then
            phase, notice = 2, "noticeOrderUnassigned"
        elseif at - order.created >= 7 * day then
            phase, notice = 1, "noticeOrderUnassigned"
        end
    end
    if phase and (order.reminderDeadline ~= order.expires or phase > (order.reminderPhase or 0)) then
        order.reminderDeadline, order.reminderPhase = order.expires, phase
        local eventTimes = {
            order.created + 7 * day,
            order.created + 14 * day,
            order.expires - 3 * day,
            addon.Order.workUntil(order),
        }
        local id = addon.Order.key(order.owner, order.id)
        self.core:notify(notice, phase == 4, nil, id, "crafting", id, eventTimes[phase])
    end
end
