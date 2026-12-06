local _, addon = ...
local Loot = {}
addon.DungeonLoot = Loot

-- AreaTable IDs index NPC and item IDs reviewed against two Forever sources.
-- See REFERENCES.md for the source versions and inclusion criteria.
local areas = {
    [718] = {
        [3653] = { 6447, 13245, 273084 },
        [3654] = { 6461, 6463, 6627 },
        [3669] = { 6460, 6465, 10410 },
        [3670] = { 6472, 6473, 273089 },
        [3671] = { 5404, 10412, 273088 },
        [3673] = { 5970, 6459, 6469, 10411 },
        [3674] = { 6448, 6449, 273137 },
        [5775] = { 6629, 6630, 6631 },
        [5912] = { 5243, 6632 },
    },
    [16550] = {
        [258905] = { 274598, 274599, 274600 },
        [258924] = { 274601, 274602, 274613 },
        [260042] = { 274603, 274604, 274605 },
        [260202] = { 274606, 274607, 274614 },
        [260243] = { 274608, 274609, 274610 },
        [260468] = { 286650, 286651 },
        [263886] = { 274611, 274612, 274615 },
        [264172] = { 286658, 286662 },
        [264177] = { 286646, 286649 },
    },
}

function Loot.forActivities(platform, activities)
    local key = addon.NameCatalog.key
    local byName, byActivity = { ["the drowned city"] = areas[16550] }, {}
    local map = platform.api.C_Map
    for area, bosses in pairs(areas) do
        local name = platform:read(map and map.GetAreaInfo, area)
        if addon.Profile.validText(name, 160) then
            local normalized = key(name)
            local prior = byName[normalized]
            byName[normalized] = (prior == nil or prior == bosses) and bosses or false
        end
    end
    for _, activity in ipairs(activities) do
        byActivity[activity.id] = (activity.mapID == 43 and areas[718])
            or byName[key(activity.name)]
            or byName[key(activity.fullName)]
            or nil
    end
    return byActivity
end

local function better(a, b)
    return a.delta > b.delta or (a.delta == b.delta and a.id < b.id)
end

function Loot.evaluate(bosses, measure, step)
    if not bosses then
        return
    end
    local best, seen = {}, {}
    local result = { upgrades = {} }
    for _, items in pairs(bosses) do
        for _, id in ipairs(items) do
            if not seen[id] then
                seen[id] = true
                local comparison, name, problem = measure(id)
                local slot = comparison and comparison.slot
                if slot and name and comparison.delta > 0 then
                    local choice = {
                        id = id,
                        name = name,
                        delta = comparison.delta,
                        partial = comparison.partial,
                        previous = comparison.previous,
                        slot = slot,
                    }
                    if not best[slot] or better(choice, best[slot]) then
                        best[slot] = choice
                    end
                elseif problem == "upgradeLoading" then
                    result.pending = true
                elseif problem == "upgradeNoEquipment" then
                    result.noEquipment = true
                end
                step()
            end
        end
    end
    for _, choice in pairs(best) do
        result.upgrades[#result.upgrades + 1] = choice
    end
    table.sort(result.upgrades, better)
    return result
end
