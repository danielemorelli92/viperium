local _, addon = ...
local Model = {
    kinds = {
        dungeon = true,
        quest = true,
        pvp = true,
        leveling = true,
        farming = true,
        help = true,
        other = true,
    },
    kindOrder = { "dungeon", "quest", "pvp", "leveling", "farming", "help", "other" },
    durations = { 900, 1800, 3600, 7200, 14400 },
    helpDurations = { 43200, 86400, 259200, 604800 },
    maxEntries = 240,
    maxApplications = 50,
    retention = 86400,
}
addon.GroupModel = Model

function Model.duration(kind, value)
    for _, seconds in ipairs(kind == "help" and Model.helpDurations or Model.durations) do
        if seconds == value then
            return true
        end
    end
    return false
end

function Model.key(record)
    return record.owner .. ":" .. record.id
end

function Model.state(record, at)
    local row, moderated = record.current, record.moderated
    if moderated and (row.state == "O" or moderated.at <= row.changed) then
        return "X"
    elseif row.state == "O" and at >= row.expires then
        return "E"
    end
    return row.state
end

function Model.active(record, at)
    return Model.state(record, at) == "O"
end

local listingFields = {
    "title",
    "description",
    "start",
    "minimum",
    "maximum",
    "capacity",
    "zone",
    "roles",
    "auto",
}

function Model.sameListing(first, second)
    for _, field in ipairs(listingFields) do
        if first[field] ~= second[field] then
            return false
        end
    end
    if #first.quests ~= #second.quests then
        return false
    end
    for index, id in ipairs(first.quests) do
        if id ~= second.quests[index] then
            return false
        end
    end
    return true
end

function Model.raidText(text)
    for word in addon.asciiLower(text):gmatch("[%w]+") do
        if word == "raid" or word == "raids" or word == "incursione" or word == "incursioni" then
            return true
        end
    end
    return false
end

function Model.capacity(kind)
    return (kind == "pvp" or kind == "other") and 40 or 5
end

function Model.valid(row, at)
    local valid = addon.isInteger
    local text = addon.CalendarEvent.validText
    if
        not addon.isGUID(row.owner)
        or not addon.isHex(row.id, 16)
        or not Model.kinds[row.kind]
        or not valid(row.revision, 1, 4294967295)
        or not valid(row.created, 1, 4294967295)
        or not valid(row.changed, row.created, at + 120)
        or not valid(row.expires, row.created + 1, 4294967295)
        or not Model.duration(row.kind, row.expires - row.created)
        or row.expires < at - Model.retention
        or row.changed > row.expires
        or not valid(row.start, row.created, 4294967295)
        or not text(row.title, 1, 70)
        or not text(row.description, 0, 210)
        or not valid(row.minimum, 0, 255)
        or not valid(row.maximum, 0, 255)
        or (row.maximum > 0 and row.maximum < row.minimum)
        or not valid(row.capacity, 1, Model.capacity(row.kind))
        or not valid(row.size, 0, 40)
        or not valid(row.reserved, 0, Model.maxApplications)
        or not valid(row.zone, 0, 4294967295)
        or (row.zone > 0 and row.kind ~= "help")
        or type(row.roles) ~= "string"
        or row.roles == ""
        or not row.roles:match("^T?H?D?$")
        or type(row.auto) ~= "boolean"
        or type(row.quests) ~= "table"
        or #row.quests > 3
        or (row.state ~= "O" and row.state ~= "X" and row.state ~= "F")
    then
        return false
    end
    local prior = 0
    for _, id in ipairs(row.quests) do
        if not valid(id, prior + 1, 4294967295) then
            return false
        end
        prior = id
    end
    return true
end

function Model.eligible(row, member, role)
    return member
        and type(role) == "string"
        and #role == 1
        and row.roles:find(role, 1, true) ~= nil
        and addon.CalendarEvent.eligible(row, member.level)
end

function Model.status(record, actor, member)
    local app = record.applications[actor]
    if not app then
        return nil
    end
    if app.status == "W" then
        return "W"
    end
    if member and not Model.eligible(record.current, member, app.role) then
        return "I"
    end
    local decision = record.decisions[actor]
    return decision and decision.application == app.revision and decision.status or "P"
end
