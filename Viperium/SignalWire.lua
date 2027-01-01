local _, addon = ...
-- How a search, an answer to it and its moderation travel (VIPERIUMG2).
local Framing, Model = addon.RecordWire, addon.SignalModel
local Codec = { prefix = "VIPERIUMG2", maxParts = 24 }
Codec.appliedEvent = "group_sync_applied"
addon.SignalWire = Codec

function Codec.interest(owner, id, revision, active)
    return table.concat({ "J", owner, id, revision, active and "1" or "0" }, "|")
end

function Codec.decodeInterest(packet)
    local owner, id, revision, active = packet:match("^J|([^|]+)|([0-9a-f]+)|(%d+)|([01])$")
    local number = owner and Framing.number(revision)
    if addon.isGUID(owner) and addon.isHex(id, 16) and number and number > 0 then
        return owner .. ":" .. id, number, active == "1"
    end
end

-- The roles an interested member can play, sent right after the interest
-- with the same revision. Older versions ignore the packet, and their members
-- simply show no role.
function Codec.interestRoles(owner, id, revision, roles)
    return table.concat({ "R", owner, id, revision, roles }, "|")
end

function Codec.decodeInterestRoles(packet)
    local owner, id, revision, roles = packet:match("^R|([^|]+)|([0-9a-f]+)|(%d+)|([0-7])$")
    local number = owner and Framing.number(revision)
    if addon.isGUID(owner) and addon.isHex(id, 16) and number and number > 0 then
        return owner .. ":" .. id, number, tonumber(roles)
    end
end

-- The places of a dungeon group held by people outside the guild, by role. Only
-- numbers: outsiders are never named to the guild. Older versions ignore it.
function Codec.outsiders(owner, id, revision, seats)
    return table.concat({ "X", owner, id, revision, seats.T, seats.H, seats.D }, "|")
end

function Codec.decodeOutsiders(packet)
    local owner, id, revision, tank, healer, damage =
        packet:match("^X|([^|]+)|([0-9a-f]+)|(%d+)|([01])|([01])|([0-3])$")
    local number = owner and Framing.number(revision)
    if addon.isGUID(owner) and addon.isHex(id, 16) and number and number > 0 then
        return owner .. ":" .. id, number, { T = tonumber(tank), H = tonumber(healer), D = tonumber(damage) }
    end
end

-- The guild members in the party of the author, with or without the addon, and
-- the role mask of each. An empty list says that the party is over. Older
-- versions ignore it.
function Codec.party(owner, id, revision, list)
    return table.concat({ "P", owner, id, revision, list }, "|")
end

--- A party as one text, always in the same order: { [guid] = roles }.
function Codec.partyList(members)
    local parts = {}
    for guid, roles in pairs(members) do
        parts[#parts + 1] = guid .. "=" .. roles
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

function Codec.decodeParty(packet)
    local owner, id, revision, list = packet:match("^P|([^|]+)|([0-9a-f]+)|(%d+)|([^|]*)$")
    local number = owner and Framing.number(revision)
    if not (addon.isGUID(owner) and addon.isHex(id, 16) and number and number > 0) then
        return
    end
    local members, count = {}, 0
    for entry in list:gmatch("[^,]+") do
        local guid, roles = entry:match("^([^=]+)=([1-7])$")
        count = count + 1
        if not guid or not addon.isGUID(guid) or guid == owner or members[guid] or count > 4 then
            return
        end
        members[guid] = tonumber(roles)
    end
    if Codec.partyList(members) ~= list then
        return
    end
    return owner .. ":" .. id, number, members
end

-- A moderator (the addon administrator, Signore or Vicario) withdraws someone
-- else's signal. The sender is the moderator; receivers check the authority.
function Codec.moderation(owner, id, at)
    return table.concat({ "M", owner, id, at }, "|")
end

function Codec.decodeModeration(packet)
    local owner, id, at = packet:match("^M|([^|]+)|([0-9a-f]+)|(%d+)$")
    local number = owner and Framing.number(at)
    if addon.isGUID(owner) and addon.isHex(id, 16) and number and number > 0 then
        return owner .. ":" .. id, number
    end
end

local numbers = {
    "revision",
    "created",
    "changed",
    "start",
    "level",
    "activity",
    "zone",
    "minimum",
    "low",
    "high",
    "roles",
}

local function bit(value)
    return value and "1" or "0"
end

function Codec.fragments(row)
    local fields = { row.owner, row.id, row.kind }
    for _, key in ipairs(numbers) do
        fields[#fields + 1] = row[key]
    end
    fields[#fields + 1] = bit(row.closed) .. bit(row.xp) .. bit(row.loot)
    fields[#fields + 1] = table.concat(row.quests, ",")
    fields[#fields + 1] = Framing.escape(row.activityName)
    for _, name in ipairs(row.questNames) do
        fields[#fields + 1] = Framing.escape(name)
    end
    return Framing.frames(table.concat(fields, "|"), Codec.maxParts)
end

function Codec.unpack(body, at)
    local fields = {}
    for value in (body .. "|"):gmatch("([^|]*)|") do
        fields[#fields + 1] = value
    end
    if #fields < 17 or #fields > 17 + Model.maxSelected or not fields[15]:match("^[01][01][01]$") then
        return
    end
    local flags, raw = fields[15], fields[16]
    local row = {
        owner = fields[1],
        id = fields[2],
        kind = fields[3],
        closed = flags:sub(1, 1) == "1",
        xp = flags:sub(2, 2) == "1",
        loot = flags:sub(3) == "1",
        activityName = Framing.clean(Framing.unescape(fields[17])),
        quests = {},
        questNames = {},
    }
    for index, key in ipairs(numbers) do
        row[key] = Framing.number(fields[index + 3])
    end
    if raw ~= "" then
        for part in (raw .. ","):gmatch("([^,]*),") do
            local id = Framing.number(part)
            if not id or #row.quests == Model.maxQuests then
                return
            end
            row.quests[#row.quests + 1] = id
        end
    end
    for index = 18, #fields do
        local name = Framing.clean(Framing.unescape(fields[index]))
        if not name then
            return
        end
        row.questNames[#row.questNames + 1] = name
    end
    return Model.valid(row, at) and row or nil
end
