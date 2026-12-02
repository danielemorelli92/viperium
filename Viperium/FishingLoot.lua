local _, addon = ...
local Loot = {}
addon.FishingLoot = Loot

local maxZones, maxItems = 48, 48
local orgrimmar = { 6289, 6308, 6291, 6309, 6310, 6311, 6645, 3385, 858, 8350, 13757, 13759, 13760, 13889 }
local mulgore = { 6291, 6289, 6292, 6294, 6295, 6643, 118, 2455 }
local zoneItems = { Orgrimmar = orgrimmar, Mulgore = mulgore }

local function findZone(settings, zone)
    local zones = settings and settings.fishingLoot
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

function Loot.observe(settings, zone, id)
    if not settings or not addon.Profile.id(zone) or not addon.Profile.id(id) then
        return
    end
    local items = findZone(settings, zone)
    if not items then
        local zones = settings.fishingLoot
        if type(zones) ~= "table" or #zones > maxZones then
            zones = {}
            settings.fishingLoot = zones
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

function Loot.candidates(settings, zone, name, rules)
    local entries, seen = {}, {}
    local function add(id, localLoot)
        if addon.Profile.id(id) and not seen[id] then
            entries[#entries + 1] = { id = id, localLoot = localLoot }
            seen[id] = true
        end
    end
    for _, id in ipairs(findZone(settings, zone) or {}) do
        add(id, true)
    end
    for _, id in ipairs(zoneItems[name] or {}) do
        add(id, true)
    end
    for _, rule in ipairs(rules) do
        add(rule.id, false)
    end
    for _, list in ipairs({ orgrimmar, mulgore }) do
        for _, id in ipairs(list) do
            add(id, false)
        end
    end
    return entries
end
