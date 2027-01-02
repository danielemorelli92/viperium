local _, addon = ...
-- What a quest asks for, one thing at a time, from QuestDetailData and
-- QuestNotesData: the creature with its levels, the item with who leaves it and
-- how often, what to use, what is dangerous there. The data are strings, and a line
-- is read only when somebody asks for that quest.
local Details = {}
addon.QuestDetails = Details

local KINDS = { m = "monster", t = "monster", o = "object", i = "item", e = "event" }
local read = {}

local function line(data, id)
    local _, last = data:find("\n" .. id .. "|", 1, true)
    return last and data:match("[^\n]*", last + 1) or nil
end

local function fieldsOf(part)
    local fields = {}
    for field in (part .. ";"):gmatch("([^;]*);") do
        fields[#fields + 1] = field ~= "" and field
    end
    return fields
end

-- { npc, level, elite, name } from three fields.
local function creature(fields, at)
    local level = fields[at + 1] or nil
    return {
        npc = tonumber(fields[at] or nil),
        level = level and level:match("^[%d-]+") or nil,
        elite = level ~= nil and level:find("+", 1, true) ~= nil,
        name = fields[at + 2] or nil,
    }
end

local make = {}

function make.m(fields)
    return { from = creature(fields, 2) }
end

-- A friend to talk to: the journal counts it with the creatures.
function make.t(fields)
    return { from = creature(fields, 2), talk = true }
end

function make.o(fields)
    return { object = tonumber(fields[2] or nil), name = fields[3] or nil }
end

function make.i(fields)
    local part = {
        item = tonumber(fields[2] or nil),
        name = fields[3] or nil,
        goods = fields[4] == "g",
    }
    local how = fields[5]
    if how == "v" then
        part.sold = true
    elseif how == "o" then
        part.lies = fields[8] or part.name
    elseif fields[6] then
        part.chance, part.from = tonumber(how or nil), creature(fields, 6)
        part.leaves = { [part.from.npc] = true }
        for other in (fields[9] or ""):gmatch("%d+") do
            part.leaves[tonumber(other)] = true
        end
    end
    return part
end

function make.e()
    return {}
end

--- { giver?, taker? (numbers of characters), parts = { { kind, talk?, from?, item?, name?,
--- goods, chance?, leaves?, lies?, sold?, object? } }, uses = { { item, name } },
--- danger = { npc, level, elite, name }?, steps = { text }, warnings = { text } }.
function Details.read(id)
    if read[id] then
        return read[id]
    end
    local result = { parts = {}, uses = {}, steps = {}, warnings = {} }
    for part in (line(addon.QuestDetailData, id) or ""):gmatch("[^|]+") do
        local fields = fieldsOf(part)
        local letter = fields[1]
        if letter == "S" then
            result.giver = tonumber(fields[2] or nil)
            result.taker = result.taker or result.giver
        elseif letter == "E" then
            result.taker = tonumber(fields[2] or nil)
        elseif letter == "u" then
            table.insert(result.uses, { item = tonumber(fields[2] or nil), name = fields[3] or nil })
        elseif letter == "w" then
            result.danger = creature(fields, 2)
        elseif make[letter] then
            local entry = make[letter](fields)
            entry.kind = KINDS[letter]
            table.insert(result.parts, entry)
        end
    end
    for step in (line(addon.QuestNotesData, id) or ""):gmatch("[^|]+") do
        local danger = step:match("^!(.+)")
        table.insert(danger and result.warnings or result.steps, danger or step)
    end
    read[id] = result
    return result
end

--- The parts of a quest with what the client says of each: { part, objective? }.
--- The client lists the objectives of a kind in the order of the data. `index` is one
--- of QuestPlaces, which may stand for all of them; without it, all.
function Details.asked(id, objectives, index)
    local details, seen, rows = Details.read(id), {}, {}
    local byKind = {}
    for _, objective in ipairs(objectives or {}) do
        local kind = objective.type or ""
        byKind[kind] = byKind[kind] or {}
        table.insert(byKind[kind], objective)
    end
    local places = addon.QuestPlaces.all(id)
    local one = index and places and #places.work == #details.parts
    for number, part in ipairs(details.parts) do
        seen[part.kind] = (seen[part.kind] or 0) + 1
        local objective = byKind[part.kind] and byKind[part.kind][seen[part.kind]]
        if not one or number == index then
            rows[#rows + 1] = { part = part, objective = objective }
        end
    end
    return rows
end
