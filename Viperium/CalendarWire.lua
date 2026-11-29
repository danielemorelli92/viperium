local _, addon = ...
local Event, Wire = addon.CalendarEvent, addon.Wire
local Codec = { prefix = "VIPERIUMC1", partSize = 180, maxParts = 8 }
addon.CalendarWire = Codec

local max = 4294967295

local function number(text)
    return text and #text <= 10 and text:match("^%d+$") and tonumber(text) or nil
end

local function escape(text)
    return (text:gsub("[%%|\127-\255]", function(byte)
        return ("%%%02X"):format(byte:byte())
    end))
end

local function unescape(text)
    if text:gsub("%%%x%x", ""):find("%%") then
        return nil
    end
    return (text:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

function Codec.pack(event)
    return table.concat({
        event.owner,
        event.id,
        event.revision,
        event.kind,
        event.created,
        event.changed,
        event.start,
        event.duration,
        event.cutoff,
        event.minimum,
        event.maximum,
        event.capacity,
        event.tanks,
        event.healers,
        event.damage,
        event.assistant or "-",
        event.series or "-",
        event.cancelled and "1" or "0",
        escape(event.title),
        escape(event.description),
        escape(event.location),
    }, "|")
end

function Codec.unpack(body, at)
    if #body > Codec.partSize * Codec.maxParts then
        return nil
    end
    local f = {}
    for value in (body .. "|"):gmatch("([^|]*)|") do
        f[#f + 1] = value
    end
    if #f ~= 21 or (f[18] ~= "1" and f[18] ~= "0") then
        return nil
    end
    local event = {
        owner = f[1],
        id = f[2],
        revision = number(f[3]),
        kind = f[4],
        created = number(f[5]),
        changed = number(f[6]),
        start = number(f[7]),
        duration = number(f[8]),
        cutoff = number(f[9]),
        minimum = number(f[10]),
        maximum = number(f[11]),
        capacity = number(f[12]),
        tanks = number(f[13]),
        healers = number(f[14]),
        damage = number(f[15]),
        assistant = f[16] ~= "-" and f[16] or nil,
        series = f[17] ~= "-" and f[17] or nil,
        cancelled = f[18] == "1",
        title = unescape(f[19]),
        description = unescape(f[20]),
        location = unescape(f[21]),
    }
    return Event.valid(event, at) and event or nil
end

function Codec.fragments(event)
    local body = Codec.pack(event)
    local total = math.ceil(#body / Codec.partSize)
    if total > Codec.maxParts then
        return nil
    end
    local digest = addon.sha256(body):sub(1, 16)
    local result = {}
    for index = 1, total do
        result[index] = ("D|%s|%d|%d|%s"):format(
            digest,
            index,
            total,
            body:sub((index - 1) * Codec.partSize + 1, index * Codec.partSize)
        )
    end
    return result
end

function Codec.packet(message)
    return type(message) == "string" and #message <= Wire.maxBytes and not message:find("[^ -~]")
end

function Codec.fragment(message)
    local digest, index, total, part = message:match("^D|([0-9a-f]+)|(%d)|(%d)|(.+)$")
    index, total = tonumber(index), tonumber(total)
    if
        addon.isHex(digest, 16)
        and addon.isInteger(total, 1, Codec.maxParts)
        and addon.isInteger(index, 1, total)
        and #part <= Codec.partSize
    then
        return digest, index, total, part
    end
end

function Codec.action(lead, event, action)
    local head = ("%s|%s|%s|%d|%d|"):format(lead, event.owner, event.id, action.revision, action.at)
    if lead == "R" then
        return head .. action.status .. "|" .. action.role
    end
    return head .. action.target .. "|" .. action.choice .. "|" .. action.response
end

function Codec.decodeAction(message, now)
    local lead, owner, id, revision, at, detail = message:match("^([RP])|([^|]+)|([^|]+)|(%d+)|(%d+)|(.+)$")
    revision, at = number(revision), number(at)
    if
        not addon.isGUID(owner)
        or not addon.isHex(id, 16)
        or not addon.isInteger(revision, 1, max)
        or not addon.isInteger(at, 1, now + 120)
    then
        return nil
    end
    local action = { owner = owner, id = id, at = at, revision = revision }
    if lead == "R" then
        action.status, action.role = detail:match("^([CURN])|([THD])$")
        return action.status and lead or nil, action
    end
    local target, choice, response = detail:match("^([^|]+)|([PWA])|(%d+)$")
    response = number(response)
    if addon.isGUID(target) and addon.isInteger(response, 1, max) then
        action.target, action.choice, action.response = target, choice, response
        return lead, action
    end
end
