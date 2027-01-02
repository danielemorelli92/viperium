local _, addon = ...
-- How an event, an answer, a choice of the lineup and what is reserved of the
-- loot of a raid travel (VIPERIUMC1). A version that does not know one of the
-- last three ignores it.
local Event, Records = addon.CalendarEvent, addon.RecordWire
local Codec = { prefix = "VIPERIUMC1" }
Codec.appliedEvent = "calendar_sync_applied"
addon.CalendarWire = Codec

local max = 4294967295

local number, escape, unescape = Records.number, Records.escape, Records.unescape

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
    if #body > Records.partSize * Records.maxParts then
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

-- An edit makes a new event, so the packets of one hold for everybody who logs
-- in: their digest is the most expensive part of an answer.
local written = setmetatable({}, { __mode = "k" })

function Codec.fragments(event)
    local packets = written[event]
    if not packets then
        packets = Records.frames(Codec.pack(event))
        written[event] = packets
    end
    return packets
end

function Codec.action(lead, event, action)
    local head = ("%s|%s|%s|%d|%d|"):format(lead, event.owner, event.id, action.revision, action.at)
    if lead == "R" then
        return head .. action.status .. "|" .. action.role
    elseif lead == "L" then
        return head .. addon.RaidReserves.pack(action)
    end
    return head .. action.target .. "|" .. action.choice .. "|" .. action.response
end

function Codec.decodeAction(message, now)
    local lead, owner, id, revision, at, detail = message:match("^([RPL])|([^|]+)|([^|]+)|(%d+)|(%d+)|(.+)$")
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
    elseif lead == "L" then
        return addon.RaidReserves.unpack(action, detail) and lead or nil, action
    end
    local target, choice, response = detail:match("^([^|]+)|([PWA])|(%d+)$")
    response = number(response)
    if addon.isGUID(target) and addon.isInteger(response, 1, max) then
        action.target, action.choice, action.response = target, choice, response
        return lead, action
    end
end
