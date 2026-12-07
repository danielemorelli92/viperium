local _, addon = ...
local Data = addon.DungeonData
local Catalogue = {}
addon.DungeonCatalogue = Catalogue

local questsByDungeon = {}
for id, quest in pairs(Data.quests) do
    for _, key in ipairs(quest.dungeons) do
        local ids = questsByDungeon[key] or {}
        questsByDungeon[key] = ids
        ids[#ids + 1] = id
    end
end

function Catalogue.quest(id)
    return Data.quests[id]
end

function Catalogue.bosses(key)
    return key and Data.instances[key].bosses or nil
end

function Catalogue.equipment(key)
    return key and Data.instances[key].equipment or nil
end

local dropLists = {}
function Catalogue.drops(key)
    if not key then
        return nil
    end
    if not dropLists[key] then
        local entry, items, seen = Data.instances[key], {}, {}
        local function collect(ids)
            for _, id in ipairs(ids) do
                if not seen[id] then
                    items[#items + 1], seen[id] = id, true
                end
            end
        end
        for _, maps in ipairs({ entry.bosses, entry.containers or {} }) do
            for _, ids in pairs(maps) do
                collect(ids)
            end
        end
        collect(entry.zoneDrops or {})
        table.sort(items)
        dropLists[key] = items
    end
    return dropLists[key]
end

function Catalogue.questIDs(byKey)
    local ids, seen = {}, {}
    for key in pairs(byKey) do
        for _, id in ipairs(questsByDungeon[key] or {}) do
            if not seen[id] then
                ids[#ids + 1], seen[id] = id, true
            end
        end
    end
    table.sort(ids)
    return ids
end

function Catalogue.forActivities(platform, activities)
    local names, maps, byActivity, byKey = {}, {}, {}, {}
    if #activities == 0 then
        return byActivity, byKey
    end
    local normalize = addon.NameCatalog.key
    local map = platform.api.C_Map
    local function add(name, key)
        if addon.Profile.validText(name, 160) then
            name = normalize(name)
            local previous = names[name]
            names[name] = (previous == nil or previous == key) and key or false
        end
    end
    for key, entry in pairs(Data.instances) do
        if entry.map then
            maps[entry.map] = key
        end
        if entry.area and map then
            add(platform:read(map.GetAreaInfo, entry.area), key)
        end
        for _, name in ipairs(entry.names) do
            add(name, key)
        end
    end
    for _, activity in ipairs(activities) do
        local key = maps[activity.mapID]
            or names[normalize(activity.name)]
            or names[normalize(activity.fullName)]
        if key then
            byActivity[activity.id] = key
            byKey[key] = byKey[key] or activity
        end
    end
    return byActivity, byKey
end

function Catalogue.destination(quest, byKey)
    for _, key in ipairs(quest.dungeons) do
        if byKey[key] then
            return byKey[key]
        end
    end
end
