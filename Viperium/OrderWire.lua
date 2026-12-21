local _, addon = ...
local Order, Wire = addon.Order, addon.Wire
local Codec = { prefix = "VIPERIUMO1", partLength = 158, maxParts = 8 }
addon.OrderWire = Codec

local statuses =
    { open = true, assigned = true, materials = true, working = true, completed = true, cancelled = true }

local function fields(text, separator)
    local values = {}
    for value in (text .. separator):gmatch("([^" .. separator .. "]*)" .. separator) do
        values[#values + 1] = value
    end
    return values
end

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
        return text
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
    -- A service adds a 22nd field. Clients before services accept only 20 or
    -- 21 fields and an item ID of at least 1, so they drop the snapshot.
    if order.service then
        return packed .. "|" .. (order.reservedAt or "") .. "|s"
    end
    return order.reservedAt and (packed .. "|" .. order.reservedAt) or packed
end

function Codec.unpack(body, id, revision, owner, now)
    if #body > Codec.partLength * Codec.maxParts then
        return nil
    end
    local f = fields(body, "|")
    if #f ~= 20 and #f ~= 21 and not (#f == 22 and f[22] == "s") then
        return nil
    end
    local service = #f == 22
    if service and f[21] == "" then
        f[21] = nil
    end
    local target, assignee = f[1], f[2]
    if target == "-" then
        target = nil
    end
    if assignee == "-" then
        assignee = nil
    end
    if
        (target and (target == owner or not addon.isGUID(target)))
        or (assignee and (assignee == owner or not addon.isGUID(assignee) or (target and assignee ~= target)))
    then
        return nil
    end
    local profession, recipe, item =
        number(f[3], 0, maximum), number(f[4], 0, maximum), number(f[5], service and 0 or 1, maximum)
    local variant = f[6] ~= "" and f[6] or nil
    local quantity, method = number(f[7], 1, Order.maxQuantity), number(f[8], 0, 2)
    local created, expires, changed =
        number(f[9], 1, maximum), number(f[10], 1, maximum), number(f[11], 1, maximum)
    local status, generation = f[12], number(f[13], 0, revision)
    local sent, received = number(f[14], 0, Order.maxQuantity), number(f[15], 0, Order.maxQuantity)
    local reason, notes = unescape(f[16], 60), unescape(f[17], 100)
    local action = f[19] ~= "-" and f[19] or nil
    local materialHolder = f[20] ~= "-" and f[20] or nil
    local reservedAt = f[21] and number(f[21], created or 1, changed or 0)
    if
        not profession
        or not recipe
        or not item
        or (service and (item ~= 0 or variant or recipe == 0 or method ~= 1 or profession ~= Order.serviceProfession))
        or (variant and (Order.item(variant) ~= item or not variant:match("^item:")))
        or not quantity
        or not method
        or not generation
        or not sent
        or sent > quantity
        or not received
        or received > quantity
        or not statuses[status]
        or (status == "open" and assignee)
        or ((status == "assigned" or status == "working" or status == "materials" or status == "completed") and not assignee)
        or ((sent > 0 or received > 0) and not assignee)
        or (received == quantity) ~= (status == "completed")
        or not created
        or not changed
        or not expires
        or changed < created
        or changed > now + 30
        or expires <= created
        or expires > changed + Order.durations[#Order.durations]
        or (f[21] and (not reservedAt or not assignee or reservedAt >= expires))
        or not reason
        or not notes
        or (action and not Order.actions[action])
        or (
            materialHolder
            and (
                not addon.isGUID(materialHolder)
                or materialHolder == owner
                or (target and target ~= materialHolder)
            )
        )
    then
        return nil
    end
    local materials, seen = {}, {}
    if f[18] ~= "" then
        for _, packed in ipairs(fields(f[18], ",")) do
            local row = fields(packed, ":")
            if #row ~= 5 or #materials == Order.maxMaterials then
                return nil
            end
            local material = number(row[1], 1, maximum)
            local needed, promised =
                number(row[2], 1, Order.maxQuantity), number(row[3], 0, Order.maxQuantity)
            local credited, returned =
                number(row[4], 0, Order.maxQuantity), number(row[5], 0, Order.maxQuantity)
            if
                not material
                or seen[material]
                or not needed
                or not promised
                or promised > needed
                or not credited
                or not returned
                or returned > credited
                or credited - returned > needed
                or (credited > returned and not materialHolder)
            then
                return nil
            end
            seen[material] = true
            materials[#materials + 1] = {
                item = material,
                needed = needed,
                promised = promised,
                received = credited,
                returned = returned,
            }
        end
    end
    return {
        id = id,
        owner = owner,
        revision = revision,
        target = target,
        assignee = assignee,
        profession = profession,
        recipe = recipe,
        item = item,
        variant = variant,
        quantity = quantity,
        method = method,
        created = created,
        expires = expires,
        changed = changed,
        status = status,
        generation = generation,
        sent = sent,
        received = received,
        reason = reason,
        notes = notes,
        materials = materials,
        lastAction = action,
        materialHolder = materialHolder,
        reservedAt = reservedAt,
        service = service or nil,
    }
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
