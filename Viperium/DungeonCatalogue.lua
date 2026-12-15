local _, addon = ...
local Data = addon.DungeonData
local Catalogue = {}
addon.DungeonCatalogue = Catalogue

local questsByDungeon, chainSteps = {}, {}
for id, quest in pairs(Data.quests) do
    for _, key in ipairs(quest.dungeons) do
        local ids = questsByDungeon[key] or {}
        questsByDungeon[key] = ids
        ids[#ids + 1] = id
        local steps = chainSteps[key] or {}
        chainSteps[key] = steps
        for _, prerequisites in ipairs({ quest.all or {}, quest.any or {} }) do
            for _, prerequisite in ipairs(prerequisites) do
                local nextSteps = steps[prerequisite] or {}
                steps[prerequisite] = nextSteps
                nextSteps[#nextSteps + 1] = id
            end
        end
    end
end
for _, steps in pairs(chainSteps) do
    for _, ids in pairs(steps) do
        table.sort(ids)
    end
end

function Catalogue.nextQuests(key, id)
    return chainSteps[key] and chainSteps[key][id] or {}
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
function Catalogue.lootGroups(key)
    if not key or not Data.instances[key] then
        return nil
    end
    if not dropLists[key] then
        local entry, groups, sources = Data.instances[key], {}, {}
        local function collect(kind, list, names)
            local ordered = {}
            for id, items in pairs(list or {}) do
                ordered[#ordered + 1] = { id = id, kind = kind, items = items, name = names and names[id] }
            end
            table.sort(ordered, function(a, b)
                return (a.name or "") == (b.name or "") and a.id < b.id or (a.name or "") < (b.name or "")
            end)
            for _, group in ipairs(ordered) do
                groups[#groups + 1] = group
                for _, item in ipairs(group.items) do
                    local itemSources = sources[item] or {}
                    itemSources[#itemSources + 1] = group
                    sources[item] = itemSources
                end
            end
        end
        collect("boss", entry.bosses, Data.bossNames)
        collect("container", entry.containers, Data.containerNames)
        collect("zone", entry.zoneDrops and { [1] = entry.zoneDrops })
        local items = {}
        for id in pairs(sources) do
            items[#items + 1] = id
        end
        table.sort(items)
        dropLists[key] = { groups = groups, sources = sources, items = items }
    end
    return dropLists[key]
end

function Catalogue.drops(key)
    local journal = Catalogue.lootGroups(key)
    return journal and journal.items
end

function Catalogue.sources(key, id)
    local journal = Catalogue.lootGroups(key)
    return journal and journal.sources[id] or {}
end

function Catalogue.sourceName(group)
    return group.name or addon.L.activityLootSources[group.kind]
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
