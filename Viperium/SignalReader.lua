local _, addon = ...
local Catalog, Model = addon.NameCatalog, addon.SignalModel
local Reader = {}
addon.SignalReader = Reader

local dungeonCategory = 2

function Reader.context(platform, limit)
    local api, quests = platform.api, {}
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
    zone = addon.Profile.id(zone) and zone or 0
    local active, nearby, names = Catalog.quests(platform), false, {}
    if active then
        local name = Catalog.zoneName(platform, zone)
        for _, quest in ipairs(active) do
            if not names[quest.id] then
                quests[#quests + 1] = quest.id
                names[quest.id] = quest.name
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
            local database = api.LibQuestieDB
            local quests = type(database) == "table" and database.Quest
            local required = type(quests) == "table" and platform:read(quests.requiredLevel, id)
            if addon.isInteger(required, 0, 100) then
                return quest.name, math.max(1, required)
            end
            local level = quest.difficultyLevel
            if not Model.level(level) then
                level = platform:read(api.C_QuestLog.GetQuestDifficultyLevel, id)
            end
            if not Model.level(level) then
                level = quest.level
            end
            -- The journal supplies a difficulty level. The author already has
            -- the quest, so the estimate can never exceed their current level.
            return quest.name, Model.level(level) and math.min(level, playerLevel) or 0
        end
    end
end

function Reader.activity(platform, id)
    local native = platform.api.C_LFGList
    local info = native and platform:read(native.GetActivityInfoTable, id)
    if type(info) ~= "table" then
        return
    end
    local name = platform:plain(info.shortName)
    if not addon.Profile.validText(name, 70) then
        name = platform:plain(info.fullName)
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
    return { id = id, name = name, kind = "dungeon", minimum = minimum, low = low, high = high }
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

function Reader.pvpActivities()
    local rows = {}
    for key, id in pairs(Model.pvp) do
        rows[#rows + 1] = {
            id = id,
            name = addon.L.signalPvpActivities[id],
            detail = addon.L.signalPvpAliases[key],
            kind = "pvp",
        }
    end
    return rows
end

function Reader.pvpActivity(id)
    local name = addon.L.signalPvpActivities[id]
    return name and { id = id, name = name, kind = "pvp" } or nil
end
