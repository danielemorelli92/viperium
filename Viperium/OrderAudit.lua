local _, addon = ...
-- The record of the actions on a public order: an officer asks for it, who made the
-- order sends it in packets.
local Order, Wire = addon.Order, addon.OrderWire
local Audit = {}
addon.OrderAudit = Audit

local limit, timeout = 16, 180
local function number(text, low, high)
    return Wire.number(text, low, high or 4294967295)
end

function Audit.request(service, order)
    if order.target or not service:canModerate(service.core.character) or not service.transport then
        return "unavailable"
    end
    local platform, member = service.core.platform, service.core.roster.members[order.owner]
    local now = platform:time()
    if not now or not member or member.presence == "memberStatusOffline" then
        return "craftAuditOffline"
    end
    local key = Order.key(order.owner, order.id)
    local previous = service.audit
    if
        previous
        and previous.key == key
        and previous.revision == order.revision
        and now < previous.untilAt
    then
        return "craftAuditRequested"
    end
    if not service.transport:enqueue({ "L|" .. order.id .. "|" .. order.revision }, order.owner) then
        return "syncQueueFull"
    end
    service.audit = { key = key, revision = order.revision, untilAt = now + timeout, parts = {}, count = 0 }
    return "craftAuditRequested"
end

function Audit.reply(service, message, sender, now)
    local id, revision = message:match("^L|([0-9a-f]+)|(%d+)$")
    if not (addon.isHex(id, 16) and service:canModerate(sender)) then
        return
    end
    local order = service:get(service.core.character, id)
    if not order or order.target or number(revision, 1) ~= order.revision then
        return
    end
    service.auditReplies = service.auditReplies or {}
    if now < (service.auditReplies[sender] or 0) then
        return
    end
    local packets, history = {}, {}
    for _, row in ipairs(Order.auditRows(order)) do
        if row.shared == true then
            history[#history + 1] = row
        end
    end
    local total = math.min(#history, limit)
    for index = 1, total do
        local row = history[#history - total + index]
        packets[index] = table.concat({
            "J",
            id,
            revision,
            index,
            total,
            row.revision,
            row.actor,
            row.action,
            row.row,
            row.quantity,
            row.source,
            row.at,
        }, "|")
    end
    if total == 0 then
        packets[1] = "J|" .. id .. "|" .. revision .. "|0|0|"
    end
    if service.transport:enqueue(packets, sender) then
        service.auditReplies[sender] = now + 10
    end
end

function Audit.receive(service, message, sender, now, at)
    local audit = service.audit
    if
        not audit
        or audit.entries
        or now >= audit.untilAt
        or not service:canModerate(service.core.character)
    then
        return
    end
    local id, version, position, size, details = message:match("^J|([0-9a-f]+)|(%d+)|(%d+)|(%d+)|(.*)$")
    local index, total = number(position, 0, limit), number(size, 0, limit)
    if
        not (
            addon.isHex(id, 16)
            and index
            and total
            and index <= total
            and audit.key == Order.key(sender, id)
        )
    then
        return
    end
    local order = service:get(sender, id)
    if
        not order
        or order.target
        or order.revision ~= audit.revision
        or number(version, 1) ~= audit.revision
    then
        return
    end
    if total == 0 and details == "" then
        audit.entries = {}
        return
    end
    if index == 0 or audit.parts[index] or (audit.total and audit.total ~= total) then
        return
    end
    local revision, actor, action, row, quantity, source, stamp =
        details:match("^(%d+)|([^|]+)|([a-z]+)|(%d+)|(%d+)|([a-z]+)|(%d+)$")
    revision, row, quantity, stamp =
        number(revision, 2, order.revision),
        number(row, 0, Order.maxMaterials),
        number(quantity, 0, Order.maxQuantity),
        number(stamp, order.created, math.min(at + 30, order.changed))
    if
        not (
            revision
            and addon.isGUID(actor)
            and row
            and quantity
            and stamp
            and Order.acceptsHistory(action, source)
        )
    then
        return
    end
    audit.total, audit.count = total, audit.count + 1
    audit.parts[index] = {
        revision = revision,
        actor = actor,
        action = action,
        row = row,
        quantity = quantity,
        source = source,
        at = stamp,
    }
    if audit.count == total then
        audit.entries = audit.parts
        if addon.DebugLog then
            addon.DebugLog.event("order_audit_received")
        end
    end
end

function Audit.entries(service, order)
    if order.owner == service.core.character then
        return Order.auditRows(order)
    end
    if order.target or not service:canModerate(service.core.character) then
        return nil, "unavailable"
    end
    local audit = service.audit
    if audit and audit.key == Order.key(order.owner, order.id) and audit.revision == order.revision then
        if audit.entries then
            return audit.entries
        end
        local now = service.core.platform:time()
        if now and now < audit.untilAt then
            return nil, "craftAuditRequested"
        end
    end
    return nil, "craftAuditRetry"
end
