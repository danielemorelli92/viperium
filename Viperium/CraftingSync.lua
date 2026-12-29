-- Order snapshot exchange: full answers to peers, per-order queries and
-- validation of incoming snapshots. Mixed into the Crafting service.
local _, addon = ...
local Order, Codec = addon.Order, addon.OrderWire
local Crafting = addon.Crafting

local servedWindow, answerLimit, waveSize, busyQueue = 600, 16, 3, 3

--- The own registrations as packets, the withdrawn ones too.
function Crafting:registrationPackets()
    local packets, data = {}, self:data(false)
    for profession, value in pairs(data and data.artisans[self.core.character] or {}) do
        packets[#packets + 1] =
            table.concat({ "R", profession, value.revision, value.active and 1 or 0 }, "|")
    end
    return packets
end

-- The own orders for `sender`, the open ones first; without the public ones
-- for who has them already.
function Crafting:answerOrders(sender, heard)
    local live, closed = {}, {}
    local server = self.core.platform:serverTime()
    for _, order in ipairs(self:list()) do
        if
            order.owner == self.core.character
            and (not order.target and not heard or order.target == sender)
        then
            local group = Order.open(order, server) and live or closed
            group[#group + 1] = order
        end
    end
    for _, order in ipairs(closed) do
        live[#live + 1] = order
    end
    return live
end

--- Answers who asks with the own registrations and orders. Returns `false`
--- when the answer has to wait, and is asked again later: one answer leaves
--- before the next is made, so the queue keeps room for claims and
--- confirmations. When several members wait, what is public goes to the
--- whole guild once and each of them gets only the orders addressed to it.
function Crafting:reply(sender, now, at, since)
    -- A peer that stayed online since our last full answer received every later
    -- change live. Answer it again only after it went offline or after a while.
    local present = self.core.sync and self.core.sync:presentSince(sender)
    local served = self.served[sender]
    if served and served.since == present and now < served.at + servedWindow then
        return
    end
    local transport = self.transport
    if now < (self.replies[sender] or 0) or #transport.queue >= busyQueue then
        return false
    end
    local heard = since ~= nil and self.sharedAt ~= nil and since <= self.sharedAt
    local wave = not heard and addon.count(transport.turns.waiting) >= waveSize
    local registrations = heard and {} or self:registrationPackets()
    local orders = self:answerOrders(sender, heard)
    if #registrations > 0 and not transport:enqueue(registrations, not wave and sender or nil) then
        return false
    end
    for index = 1, math.min(#orders, answerLimit) do
        local order = orders[index]
        transport:enqueue(Codec.fragments(order), (order.target or not wave) and sender or nil)
    end
    if wave then
        self.sharedAt = at
    end
    if heard or #registrations + #orders > 0 then
        self.served[sender] = present and { since = present, at = now } or nil
        self.replies[sender] = now + 55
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

--- Forgets the provisional copies of `actor`: they were present long enough
--- to confirm them and did not.
function Crafting:forgetCopies(actor)
    local data = self:data(false)
    for key, order in pairs(data and data.shared or {}) do
        if order.copied and order.owner == actor then
            data.shared[key], self.listCache = order.base, nil
        end
    end
end

-- `copied` marks a provisional copy handed over by a third member while the
-- requester is offline.
function Crafting:acceptSnapshot(order, copied)
    local held = self:get(order.owner, order.id)
    local current = held
    if held and held.copied and not copied then
        if order.revision == held.revision and order.changed == held.changed then
            -- The copy was right: a waiting claim stays as it is.
            self:save(order)
            return true
        end
        current = held.base
    end
    if current then
        if
            order.revision <= current.revision
            or order.created ~= current.created
            or order.item ~= current.item
            or order.service ~= current.service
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
    if copied then
        order.copied, order.base =
            true, held and (held.copied and held.base or not held.copied and held) or nil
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
            not held
            and order.owner ~= self.core.character
            and Order.state(order, self.core.platform:serverTime()) == "open"
            and self:eligible(self.core.character, order)
        then
            self.core:notify("noticeCompatibleOrder", false, nil, key, "crafting")
        end
        return true
    end
end
