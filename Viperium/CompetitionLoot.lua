local _, addon = ...
local Loot = {}
addon.CompetitionLoot = Loot

-- The facts are in ViperiumDB/CompetitionLootData.lua.
local Data = addon.CompetitionLootData
local materials = Data.materials

local maxZones, maxItems = 48, 48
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

--- Items the character looted in `zone` for this kind of competition.
function Loot.observed(settings, kind, zone)
    return findZone(settings and settings[storage[kind]], zone) or {}
end

--- Gathering suggestions; fishing has its own data (FishingLoot).
function Loot.candidates(settings, zone, rules, creatureDrops)
    local entries, seen = {}, {}
    local function add(id, localLoot)
        if addon.Profile.id(id) and not seen[id] then
            entries[#entries + 1] = { id = id, localLoot = localLoot }
            seen[id] = true
        end
    end
    for _, id in ipairs(Loot.observed(settings, 2, zone)) do
        add(id, true)
    end
    for _, rule in ipairs(rules) do
        add(rule.id, false)
    end
    for _, id in ipairs(creatureDrops and boarDrops or {}) do
        add(id, false)
    end
    for _, id in ipairs(materials) do
        add(id, false)
    end
    return entries
end
