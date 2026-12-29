local _, addon = ...
-- What happens to the orders without a click: claims confirmed or forgotten,
-- reservations that end, the notices to who made them.
local Order, day = addon.Order, 86400
local Lifecycle = {}
addon.OrderLifecycle = Lifecycle

-- Drops the claims that cannot be confirmed any more: the order is closed, a day
-- has passed, who asked is gone. While one waits the orders are checked every two
-- seconds; an artisan still there repeats its claim by itself.
local function forgetClaims(self, at)
    for id, claim in pairs(self.claims) do
        local order = self:get(self.core.character, id)
        if at >= claim.decideAt and not (order and Order.open(order, at) and self:candidate(order)) then
            self.claims[id] = nil
        end
    end
end

function Lifecycle.reconcile(self, at)
    local core = self.core
    if core:verified() then
        forgetClaims(self, at)
    end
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
                    Order.recordDelivery(
                        order,
                        core.character,
                        "release",
                        { quantity = 0, row = 0, source = "expiry" },
                        at
                    )
                    order.reservedAt = nil
                    self:publish(order)
                    core:notify("noticeOrderReservationEnded", false, nil, order.id)
                end
            end
        end
        if order.owner == core.character then
            Lifecycle.remind(self, order, at)
        end
    end
end

-- The weeks without an artisan count from the day of the order: a new deadline
-- repeats only what depends on it. Versions before 3.44 kept one phase for both.
local function untold(order, phase, deadline)
    local last = order.reminderPhase or 0
    if phase < 3 then
        local weeks = order.reminderWeeks or last < 3 and last or 0
        order.reminderWeeks = math.max(weeks, phase)
        return phase > weeks
    elseif order.reminderDeadline == deadline and phase <= last then
        return false
    end
    order.reminderDeadline, order.reminderPhase = deadline, phase
    return true
end

function Lifecycle.remind(self, order, at)
    local state = Order.state(order, at)
    if state == "completed" or state == "cancelled" or order.sent > order.received then
        return
    end
    local phase, notice
    local deadline = Order.workUntil(order)
    if state == "expired" then
        phase, notice = 4, "noticeOrderExpired"
    elseif deadline - at <= 3 * day and deadline - order.created > 3 * day then
        phase, notice = 3, "noticeOrderExpiring"
    elseif not order.assignee then
        if at - order.created >= 14 * day then
            phase, notice = 2, "noticeOrderUnassigned"
        elseif at - order.created >= 7 * day then
            phase, notice = 1, "noticeOrderUnassigned"
        end
    end
    if phase and untold(order, phase, deadline) then
        local eventTimes = {
            order.created + 7 * day,
            order.created + 14 * day,
            deadline - 3 * day,
            deadline,
        }
        local id = addon.Order.key(order.owner, order.id)
        self.core:notify(notice, phase == 4, nil, id, "crafting", id, eventTimes[phase])
    end
end
