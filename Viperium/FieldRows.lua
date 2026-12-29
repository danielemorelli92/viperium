local _, addon = ...
-- The rows of what the guild sees while playing (FieldData): the kinds, what each
-- value can be, how a row travels and where it is kept among those of its author.
local Records = addon.RecordWire

-- A gathering place nobody listed is a material row whose creature number is
-- SPOT plus its cell on a grid of 128 by 128 over the map. Clients before 3.9
-- take it for an unnamed creature and leave it out, so they still get the rest.
local SPOT, GRID = 90000000, 128
local MAX = 4000000000
local NEUTRAL, WORST = 4, 8
local memberSpots = 300 -- new gathering places one member tells the guild

-- By kind: how many of the values are the key, their ranges, whether a text
-- follows, and the most rows of one author. `price` rows carry copper, the
-- merchant's reaction (4 neutral to 8 exalted), the day and the NPC.
local coins = { 1, 100000000 }
local id, count, reaction, day, npc =
    { 1, MAX }, { 1, 100000 }, { NEUTRAL, WORST }, { 1, 100000 }, { 0, 100000000 }
local kinds = {
    P = { keys = 1, limit = 500, id, coins, reaction, day, npc }, -- item at a merchant
    R = { keys = 1, limit = 200, id, coins, reaction, day, npc }, -- recipe pattern at a merchant
    T = { keys = 1, limit = 500, id, coins, reaction, day, npc }, -- recipe at a trainer
    -- An NPC: map and position in thousandths, 0 when unknown, then its name.
    N = { keys = 1, limit = 300, text = true, id, { 0, 1000000 }, { 0, 1000 }, { 0, 1000 } },
    F = { keys = 2, limit = 1500, id, id, count }, -- zone, fish, catches
    -- Material, map, creature (0 = node, SPOT and up = a place), loots, levels,
    -- 1 when skinned.
    M = { keys = 3, limit = 600, id, id, npc, count, { 0, 255 }, { 0, 255 }, { 0, 1 } },
}
-- The places have room of their own beside the creatures, counted as "S".
local limits = { S = memberSpots }
for kind, spec in pairs(kinds) do
    limits[kind] = spec.limit
end

local digits = "0123456789abcdefghijklmnopqrstuvwxyz"
local function pack(value)
    local result = ""
    repeat
        local digit = value % 36
        result = digits:sub(digit + 1, digit + 1) .. result
        value = (value - digit) / 36
    until value == 0
    return result
end

local function unpackNumber(text)
    return text and #text <= 7 and text:match("^[0-9a-z]+$") and tonumber(text, 36) or nil
end

local function escape(text)
    return (
        Records.escape(text):gsub("[%.;]", function(byte)
            return ("%%%02X"):format(byte:byte())
        end)
    )
end

local function validName(text)
    -- Without a bar no colour, picture or link of the client can hide in it.
    return addon.Profile.validText(text, 60) and not text:find("|", 1, true) and #escape(text) <= 120
end

-- { kind, value, ... } checked against the kind, or nil.
local function valid(kind, values)
    local spec = kinds[kind]
    if not spec or #values ~= #spec + (spec.text and 1 or 0) then
        return false
    end
    for index, range in ipairs(spec) do
        if not addon.isInteger(values[index], range[1], range[2]) then
            return false
        end
    end
    -- The lowest and the highest level of a creature are known together.
    if kind == "M" and (values[5] > values[6] or values[5] == 0 and values[6] > 0) then
        return false
    end
    return not spec.text or validName(values[#spec + 1])
end

local function encode(kind, values)
    local spec, parts = kinds[kind], {}
    for index = 1, #spec do
        parts[index] = pack(values[index])
    end
    if spec.text then
        parts[#parts + 1] = escape(values[#spec + 1])
    end
    return kind .. table.concat(parts, ".")
end

local function decode(text)
    local kind = text:sub(1, 1)
    local spec = kinds[kind]
    if not spec then
        return nil
    end
    local values = {}
    for index, part in ipairs(addon.fields(text:sub(2), ".")) do
        values[index] = index <= #spec and unpackNumber(part) or spec.text and Records.unescape(part) or nil
        if values[index] == nil then
            return nil
        end
    end
    if valid(kind, values) then
        return kind, values
    end
end

-- Rows are kept as rows[kind][first key][other keys] = values.
local function secondKey(kind, values)
    local keys = kinds[kind].keys
    return keys == 1 and 0 or keys == 2 and values[2] or values[2] .. "." .. values[3]
end

local function find(author, kind, values)
    local group = author.rows[kind] and author.rows[kind][values[1]]
    return group and group[secondKey(kind, values)]
end

local function put(author, kind, values)
    local rows, sizes = author.rows, author.sizes
    if not find(author, kind, values) then
        local slot = kind == "M" and values[3] >= SPOT and "S" or kind
        if (sizes[slot] or 0) >= limits[slot] then
            return false
        end
        sizes[slot] = (sizes[slot] or 0) + 1
    end
    rows[kind] = rows[kind] or {}
    rows[kind][values[1]] = rows[kind][values[1]] or {}
    rows[kind][values[1]][secondKey(kind, values)] = values
    return true
end

-- Whether what was saved of an author can be read.
local function sound(author)
    return type(author) == "table"
        and type(author.rows) == "table"
        and type(author.sizes) == "table"
        and addon.isInteger(author.epoch, 1, MAX)
        and addon.isInteger(author.seq, 0, MAX)
end

addon.FieldRows = {
    SPOT = SPOT,
    GRID = GRID,
    MAX = MAX,
    NEUTRAL = NEUTRAL,
    WORST = WORST,
    memberSpots = memberSpots,
    maxCount = count[2],
    pack = pack,
    unpackNumber = unpackNumber,
    validName = validName,
    valid = valid,
    encode = encode,
    decode = decode,
    find = find,
    put = put,
    sound = sound,
    --- Whether the rows of a kind are prices, which carry the day they were seen.
    priced = function(kind)
        return kinds[kind][4] == day
    end,
}
