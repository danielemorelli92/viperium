local _, addon = ...
-- What the searches read from the client: zone, journal, activities of the
-- group finder and the level that a quest asks.
local Catalog, Model = addon.NameCatalog, addon.SignalModel
local DungeonCatalogue = addon.DungeonCatalogue
local Reader = {}
addon.SignalReader = Reader

local dungeonCategory = 2

function Reader.zone(platform)
    local api = platform.api
    local map = api.C_Map
    local zone = map and platform:read(map.GetBestMapForUnit, "player")
    local zoneType = api.Enum and api.Enum.UIMapType and api.Enum.UIMapType.Zone
    for _ = 1, 6 do
        local info = addon.Profile.id(zone) and platform:read(map.GetMapInfo, zone)
        if type(info) ~= "table" or not zoneType then
            break
        end
        local parent = platform:plain(info.parentMapID)
        local mapType = platform:plain(info.mapType)
        if
            type(mapType) ~= "number"
            or mapType <= zoneType
            or not addon.Profile.id(parent)
            or zone == parent
        then
            break
        end
        zone = parent
    end
    return addon.Profile.id(zone) and zone or 0
end

function Reader.context(platform, limit)
    local api, quests = platform.api, {}
    local zone = Reader.zone(platform)
    local active, nearby, names = Catalog.quests(platform), false, {}
    if active then
        local name = Catalog.zoneName(platform, zone)
        for _, quest in ipairs(active) do
            if not names[quest.id] then
                quests[#quests + 1] = quest.id
                names[quest.id] = quest.original or quest.name
            end
            if name and quest.detail == name then
                nearby = true
            end
        end
    end
    local log = api.C_QuestLog
    if not nearby and zone > 0 and log then
        local pins = platform:read(log.GetQuestsOnMap, zone)
        for index = 1, math.min(type(pins) == "table" and #pins or 0, 128) do
            local pin = platform:plain(pins[index])
            local id = type(pin) == "table" and platform:plain(pin.questID)
            if addon.Profile.id(id) and platform:read(log.IsOnQuest, id) == true then
                nearby = true
                break
            end
        end
    end
    local set = {}
    for _, id in ipairs(quests) do
        set[id] = true
    end
    table.sort(quests)
    if limit then
        quests = { unpack(quests, 1, math.min(limit, #quests)) }
    end
    return {
        names = names,
        zone = zone,
        quests = set,
        ids = quests,
        questing = nearby,
        available = active ~= nil,
    }
end

function Reader.helpQuest(platform, id, playerLevel)
    if not addon.Profile.id(id) then
        return
    end
    for _, quest in ipairs(Catalog.quests(platform) or {}) do
        if quest.id == id then
            local api = platform.api
            -- Published to the guild: the original name.
            local name = quest.original or quest.name
            local known = DungeonCatalogue.quest(id)
            if known then
                return name, known.minimum
            end
            local database = api.LibQuestieDB
            local quests = type(database) == "table" and database.Quest
            local required = type(quests) == "table" and platform:read(quests.requiredLevel, id)
            if addon.isInteger(required, 0, 100) then
                return name, math.max(1, required)
            end
            local level = quest.difficultyLevel
            if not Model.level(level) then
                level = platform:read(api.C_QuestLog and api.C_QuestLog.GetQuestDifficultyLevel, id)
            end
            if not Model.level(level) then
                level = quest.level
            end
            -- The journal supplies a difficulty level. The author already has
            -- the quest, so the estimate can never exceed their current level.
            return name, Model.level(level) and math.min(level, playerLevel) or 0
        end
    end
end

function Reader.activity(platform, id)
    local native = platform.api.C_LFGList
    local info = native and platform:read(native.GetActivityInfoTable, id)
    if type(info) ~= "table" then
        return
    end
    local name, fullName = platform:plain(info.shortName), platform:plain(info.fullName)
    if not addon.Profile.validText(name, 70) then
        name = fullName
    end
    local category = platform:plain(info.categoryID)
    if not addon.Profile.validText(name, 70) or category ~= dungeonCategory then
        return
    end
    local minimum, low, high =
        platform:plain(info.minLevel),
        platform:plain(info.minLevelSuggestion),
        platform:plain(info.maxLevelSuggestion)
    minimum = Model.level(minimum) and minimum or Model.level(low) and low or 0
    low = Model.level(low) and math.max(low, minimum) or minimum
    high = Model.level(high) and math.max(high, low) or 100
    return {
        id = id,
        name = name,
        fullName = addon.Profile.validText(fullName, 160) and fullName or nil,
        mapID = platform:plain(info.mapID),
        kind = "dungeon",
        minimum = minimum,
        low = low,
        high = high,
    }
end

local function dungeonOnMap(platform, id, names)
    local map = platform.api.C_Map
    local mapType = platform.api.Enum and platform.api.Enum.UIMapType
    if not map or not mapType or not mapType.Dungeon then
        return false
    end
    for _ = 1, 4 do
        local info = platform:read(map.GetMapInfo, id)
        if type(info) ~= "table" then
            break
        end
        local kind, name = platform:plain(info.mapType), platform:plain(info.name)
        local activity = kind == mapType.Dungeon and type(name) == "string" and names[Catalog.key(name)]
        if activity then
            return activity
        end
        local parent = platform:plain(info.parentMapID)
        -- Dungeon floors can point to their parent map. Stop at outdoor maps.
        local inside = kind == mapType.Dungeon or (mapType.Micro and kind == mapType.Micro)
        if not inside or not addon.Profile.id(parent) or parent == id then
            break
        end
        id = parent
    end
    return false
end

function Reader.dungeonMatcher(platform, activities, byKey)
    if #activities == 0 then
        return function() end
    end
    local names, maps = {}, {}
    if not byKey then
        local _, known = DungeonCatalogue.forActivities(platform, activities)
        byKey = known
    end
    local function add(name, activity)
        local key = Catalog.key(name)
        if names[key] == nil then
            names[key] = activity
        elseif names[key] ~= activity then
            names[key] = false
        end
    end
    for _, activity in ipairs(activities) do
        add(activity.name, activity)
        if activity.fullName then
            add(activity.fullName, activity)
        end
    end
    -- The journal may name the dungeon in another way ("The Temple of
    -- Atal'Hakkar"): the known names of the instance count too, unless two
    -- activities share them.
    local aliases = {}
    for key, activity in pairs(byKey) do
        for _, name in ipairs(DungeonCatalogue.names(key)) do
            local alias = Catalog.key(name)
            if aliases[alias] == nil then
                aliases[alias] = activity
            elseif aliases[alias] ~= activity then
                aliases[alias] = false
            end
        end
    end
    return function(id, section)
        local configured = DungeonCatalogue.quest(id)
        if configured then
            return configured.objective and DungeonCatalogue.destination(configured, byKey) or nil
        end
        local title = Catalog.key(section)
        local activity = names[title]
        if activity == nil then
            activity = aliases[title]
        end
        if activity then
            return activity
        end
        local map = platform:read(platform.api.GetQuestUiMapID, id, true)
        if addon.Profile.id(map) then
            if maps[map] == nil then
                maps[map] = dungeonOnMap(platform, map, names) or false
            end
            return maps[map] or nil
        end
    end
end

function Reader.dungeonQuests(platform, activity)
    local ids, selected = {}, {}
    local journal = Catalog.quests(platform)
    if not journal then
        return ids, selected
    end
    local match = Reader.dungeonMatcher(platform, { activity })
    for _, quest in ipairs(journal) do
        if
            not selected[quest.id]
            and match(quest.id, quest.detail)
            and platform:read(
                    platform.api.C_QuestLog and platform.api.C_QuestLog.ReadyForTurnIn,
                    quest.id
                )
                ~= true
        then
            ids[#ids + 1], selected[quest.id] = quest.id, quest.name
            if #ids == Model.maxSelected then
                break
            end
        end
    end
    return ids, selected
end

function Reader.dungeons(platform, playerLevel, showAll)
    local native = platform.api.C_LFGList
    if not native or not native.GetAvailableActivities or not native.GetActivityInfoTable then
        return nil
    end
    local limit = 256
    local rows, seen, unreadable, total = {}, {}, false, 0
    local function collect(group)
        local ids = platform:read(native.GetAvailableActivities, dungeonCategory, group)
        if type(ids) ~= "table" then
            unreadable = true
            return
        end
        for index = 1, math.min(#ids, limit) do
            local id = platform:plain(ids[index])
            if addon.Profile.id(id) and not seen[id] then
                seen[id] = true
                local activity = Reader.activity(platform, id)
                if activity then
                    total = total + 1
                    local hasRange = activity.low > 0 or activity.high < 100
                    activity.recommended = Model.level(playerLevel)
                        and hasRange
                        and playerLevel >= activity.low
                        and playerLevel <= activity.high
                    if showAll or activity.recommended then
                        rows[#rows + 1] = activity
                    end
                    if total == limit then
                        return
                    end
                else
                    unreadable = true
                end
            end
        end
    end
    collect(0)
    local groups = platform:read(native.GetAvailableActivityGroups, dungeonCategory)
    if type(groups) == "table" then
        for index = 1, math.min(#groups, 64) do
            local group = platform:plain(groups[index])
            if addon.Profile.id(group) and total < limit then
                collect(group)
            end
        end
    end
    if total == 0 and (unreadable or type(groups) ~= "table") then
        return nil
    end
    table.sort(rows, function(a, b)
        if a.recommended ~= b.recommended then
            return a.recommended == true
        end
        local first, second = Catalog.key(a.name), Catalog.key(b.name)
        return first < second or (first == second and a.id < b.id)
    end)
    return rows
end

function Reader.pvpActivity(id)
    local name = addon.L.signalPvpActivities[id]
    return name and { id = id, name = name, kind = "pvp" } or nil
end
