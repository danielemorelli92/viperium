local _, addon = ...
local Loot = {}
addon.CompetitionLoot = Loot

local maxZones, maxItems = 48, 48
local orgrimmar = { 6289, 6308, 6291, 6309, 6310, 6311, 6645, 3385, 858, 8350, 13757, 13759, 13760, 13889 }
local mulgore = { 6291, 6289, 6292, 6294, 6295, 6643, 118, 2455 }
local zoneItems = { Orgrimmar = orgrimmar, Mulgore = mulgore }
local materials = {
    2770,
    2771,
    2772,
    2775,
    2776,
    3858,
    7911,
    10620,
    11370,
    765,
    2447,
    2449,
    785,
    2450,
    2453,
    3355,
    3356,
    3357,
    3358,
    3820,
    3821,
    3818,
    3819,
    4625,
    8831,
    8836,
    8838,
    8839,
    8845,
    8846,
    13463,
    13464,
    13465,
    13466,
    13467,
    13468,
    2934,
    2318,
    2319,
    4234,
    4304,
    8170,
    783,
    4232,
    4235,
    8169,
    8171,
}
local sets = { [1] = { orgrimmar, mulgore }, [2] = { materials } }
local storage = { [1] = "fishingLoot", [2] = "gatheringLoot" }
local boarDrops = { 769, 2886 }

local function findZone(zones, zone)
    if not addon.Profile.id(zone) or type(zones) ~= "table" or #zones > maxZones then
        return nil
    end
    for _, row in ipairs(zones) do
        if
            type(row) == "table"
            and row.zone == zone
            and type(row.items) == "table"
            and #row.items <= maxItems
        then
            return row.items
        end
    end
end

function Loot.observe(settings, kind, zone, id)
    local key = storage[kind]
    if not settings or not key or not addon.Profile.id(zone) or not addon.Profile.id(id) then
        return
    end
    local zones = settings[key]
    local items = findZone(zones, zone)
    if not items then
        if type(zones) ~= "table" or #zones > maxZones then
            zones = {}
            settings[key] = zones
        end
        if #zones == maxZones then
            table.remove(zones, 1)
        end
        items = {}
        zones[#zones + 1] = { zone = zone, items = items }
    end
    for _, known in ipairs(items) do
        if known == id then
            return
        end
    end
    if #items == maxItems then
        table.remove(items, 1)
    end
    items[#items + 1] = id
end

function Loot.candidates(settings, kind, zone, name, rules, creatureDrops)
    local entries, seen = {}, {}
    local function add(id, localLoot)
        if addon.Profile.id(id) and not seen[id] then
            entries[#entries + 1] = { id = id, localLoot = localLoot }
            seen[id] = true
        end
    end
    for _, id in ipairs(findZone(settings and settings[storage[kind]], zone) or {}) do
        add(id, true)
    end
    for _, id in ipairs((kind == 1 and zoneItems[name]) or {}) do
        add(id, true)
    end
    for _, rule in ipairs(rules) do
        add(rule.id, false)
    end
    if kind == 2 and creatureDrops then
        for _, id in ipairs(boarDrops) do
            add(id, false)
        end
    end
    for _, list in ipairs(sets[kind] or {}) do
        for _, id in ipairs(list) do
            add(id, false)
        end
    end
    return entries
end
