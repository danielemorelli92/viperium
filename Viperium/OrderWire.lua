local _, addon = ...
-- The orders on their way: a snapshot cut in packets and put together again, the
-- actions on an order and the evidence for them.
local Order, Wire = addon.Order, addon.Wire
local Codec = { prefix = "VIPERIUMO1", partLength = 158, maxParts = 8 }
addon.OrderWire = Codec

local statuses =
    { open = true, assigned = true, materials = true, working = true, completed = true, cancelled = true }

local fields = addon.fields

function Codec.number(text, low, high)
    local value = type(text) == "string" and #text <= 10 and text:match("^%d+$") and tonumber(text)
    if addon.isInteger(value, low, high) then
        return value
    end
end

local number = Codec.number
local maximum = 4294967295

local function escape(value)
    return (
        value:gsub("[%%|\127-\255]", function(byte)
            return ("%%%02X"):format(byte:byte())
        end)
    )
end

local function unescape(value, limit)
    if value:gsub("%%%x%x", ""):find("%%") then
        return nil
    end
    local text = value:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
    if #text <= limit and not text:find("%c") then
        return addon.RecordWire.clean(text)
    end
end

function Codec.pack(order)
    local materials = {}
    for index, row in ipairs(order.materials) do
        materials[index] =
            table.concat({ row.item, row.needed, row.promised, row.received, row.returned }, ":")
    end
    local packed = table.concat({
        order.target or "-",
        order.assignee or "-",
        order.profession,
        order.recipe,
        order.item,
        order.variant or "",
        order.quantity,
        order.method,
        order.created,
        order.expires,
        order.changed,
        order.status,
        order.generation,
        order.sent,
        order.received,
        escape(order.reason),
        escape(order.notes),
        table.concat(materials, ","),
        order.lastAction or "-",
        order.materialHolder or "-",
    }, "|")
    -- A service order carries item 0; every item order names an item of at least 1.
    return order.reservedAt and (packed .. "|" .. order.reservedAt) or packed
end

local function given(text, nothing)
    return text ~= nothing and text or nil
end

-- The fields of a snapshot as an order: a number out of its range is nil.
local function readOrder(f, id, revision, owner)
    local item = number(f[5], 0, maximum)
    local created, changed = number(f[9], 1, maximum), number(f[11], 1, maximum)
    return {
        id = id,
        owner = owner,
        revision = revision,
        target = given(f[1], "-"),
        assignee = given(f[2], "-"),
        profession = number(f[3], 0, maximum),
        recipe = number(f[4], 0, maximum),
        item = item,
        service = item == 0 or nil,
        variant = given(f[6], ""),
        quantity = number(f[7], 1, Order.maxQuantity),
        method = number(f[8], 0, 2),
        created = created,
        expires = number(f[10], 1, maximum),
        changed = changed,
        status = f[12],
        generation = number(f[13], 0, revision),
        sent = number(f[14], 0, Order.maxQuantity),
        received = number(f[15], 0, Order.maxQuantity),
        reason = unescape(f[16], 60),
        notes = unescape(f[17], 100),
        lastAction = given(f[19], "-"),
        materialHolder = given(f[20], "-"),
        reservedAt = f[21] and number(f[21], created or 1, changed or 0),
    }
end

-- Whoever else takes part is not who asked for it; in a personal order it is the
-- member it names.
local function validMember(order, guid)
    return not guid
        or (addon.isGUID(guid) and guid ~= order.owner and (not order.target or guid == order.target))
end

-- An item, maybe a variant of it, or a service, which is done in a trade.
local function validRequest(order)
    local variant = order.variant
    if
        not order.profession
        or not order.recipe
        or not order.item
        or not order.quantity
        or not order.method
        or not order.reason
        or not order.notes
    then
        return false
    elseif order.service then
        return not variant
            and order.recipe ~= 0
            and order.method == 1
            and order.profession == Order.serviceProfession
    end
    return not variant or (Order.item(variant) == order.item and variant:match("^item:") ~= nil)
end

-- Only an open order has no artisan, a cancelled one may have it or not.
local function validProgress(order)
    local status, sent, received = order.status, order.sent, order.received
    return statuses[status]
        and order.generation
        and sent
        and received
        and sent <= order.quantity
        and received <= order.quantity
        and (status == "cancelled" or (order.assignee == nil) == (status == "open"))
        and (order.assignee or (sent == 0 and received == 0))
        and (received == order.quantity) == (status == "completed")
        and (not order.lastAction or Order.actions[order.lastAction])
end

local function validDates(order, now)
    local created, changed, expires = order.created, order.changed, order.expires
    return created
        and changed
        and expires
        and changed >= created
        and changed <= now + 30
        and expires > created
        and expires <= changed + Order.durations[#Order.durations]
        and (not order.reservedAt or (order.assignee and order.reservedAt < expires))
end

local function readMaterial(text)
    local row = fields(text, ":")
    local item = number(row[1], 1, maximum)
    local needed, promised = number(row[2], 1, Order.maxQuantity), number(row[3], 0, Order.maxQuantity)
    local received, returned = number(row[4], 0, Order.maxQuantity), number(row[5], 0, Order.maxQuantity)
    if
        #row == 5
        and item
        and needed
        and promised
        and received
        and returned
        and promised <= needed
        and returned <= received
        and received - returned <= needed
    then
        return { item = item, needed = needed, promised = promised, received = received, returned = returned }
    end
end

-- Each material once. What was received and not given back is held by someone.
local function readMaterials(text, holder)
    local materials, seen = {}, {}
    for _, packed in ipairs(text ~= "" and fields(text, ",") or {}) do
        local material = #materials < Order.maxMaterials and readMaterial(packed)
        if not material or seen[material.item] or (Order.held(material) > 0 and not holder) then
            return nil
        end
        seen[material.item] = true
        materials[#materials + 1] = material
    end
    return materials
end

function Codec.unpack(body, id, revision, owner, now)
    if #body > Codec.partLength * Codec.maxParts then
        return nil
    end
    local f = fields(body, "|")
    if #f ~= 20 and #f ~= 21 then
        return nil
    end
    local order = readOrder(f, id, revision, owner)
    if
        not validMember(order, order.target)
        or not validMember(order, order.assignee)
        or not validMember(order, order.materialHolder)
        or not validRequest(order)
        or not validProgress(order)
        or not validDates(order, now)
        or (f[21] and not order.reservedAt)
    then
        return nil
    end
    order.materials = readMaterials(f[18], order.materialHolder)
    return order.materials and order
end

function Codec.fragments(order)
    local body = Codec.pack(order)
    local total = math.ceil(#body / Codec.partLength)
    if total > Codec.maxParts then
        return nil
    end
    local key = addon.sha256(body):sub(1, 16)
    local packets = {}
    for index = 1, total do
        packets[index] = table.concat({
            order.target and "P" or "S",
            order.id,
            order.revision,
            index,
            total,
            key,
            body:sub((index - 1) * Codec.partLength + 1, index * Codec.partLength),
        }, "|")
    end
    return packets
end

function Codec.decode(message)
    if type(message) ~= "string" or #message > Wire.maxBytes or message:find("[^ -~]") then
        return nil
    end
    local kind, id, r, i, t, key, part = message:match("^([SP])|([^|]+)|(%d+)|(%d+)|(%d+)|([^|]+)|(.+)$")
    local revision, index, total =
        number(r, 1, maximum), number(i, 1, Codec.maxParts), number(t, 1, Codec.maxParts)
    if
        revision
        and index
        and total
        and index <= total
        and addon.isHex(id, 16)
        and addon.isHex(key, 16)
        and #part <= Codec.partLength
        and (index == total or #part == Codec.partLength)
    then
        return kind, id, revision, index, total, key, part
    end
end

function Codec.action(id, revision, action, argument, at)
    local kind = argument.token and "E" or "A"
    local packet = table.concat({ kind, id, revision, action, argument.quantity, argument.row, at }, "|")
    if kind == "E" then
        return packet .. "|" .. argument.source .. "|" .. argument.token
    end
    return packet
end

function Codec.readAction(message)
    local kind, id, rev, action, qty, slot, at, suffix =
        message:match("^([AE])|([^|]+)|(%d+)|([a-z]+)|(%d+)|(%d+)|(%d+)(.*)$")
    local revision, quantity, row, time =
        number(rev, 1, maximum),
        number(qty, 0, Order.maxQuantity),
        number(slot, 0, Order.maxMaterials),
        number(at, 1, maximum)
    if not (addon.isHex(id, 16) and revision and Order.actions[action] and quantity and row and time) then
        return nil
    end
    local argument = { quantity = quantity, row = row }
    if kind == "E" then
        local source, token = suffix:match("^|([a-z]+)|([0-9a-f]+)$")
        local validRow = (action == "material" or action == "refund") == (row > 0)
        if
            not (
                Order.acceptsEvidence(action, source)
                and addon.isHex(token, 16)
                and quantity > 0
                and validRow
            )
        then
            return nil
        end
        argument.source, argument.token = source, token
    elseif suffix ~= "" then
        return nil
    end
    return id, revision, action, argument, time
end

function Codec.evidenceResult(id, token, status)
    return table.concat({ "K", id, token, status }, "|")
end

function Codec.readEvidenceResult(packet)
    local id, token, status = packet:match("^K|([0-9a-f]+)|([0-9a-f]+)|([acr])$")
    if addon.isHex(id, 16) and addon.isHex(token, 16) then
        return id, token, status
    end
end
