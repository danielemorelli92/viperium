local _, addon = ...
local Catalog, Model = addon.NameCatalog, addon.SignalModel
local Reader = {}
addon.SignalReader = Reader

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

function Reader.activity(platform, id)
    local native = platform.api.C_LFGList
    local info = native and platform:read(native.GetActivityInfoTable, id)
    if type(info) ~= "table" then
        return
    end
    local name = platform:plain(info.fullName)
    local category = platform:plain(info.categoryID)
    if not addon.Profile.validText(name, 70) or category ~= 2 then
        return
    end
    local minimum, low, high =
        platform:plain(info.minLevel),
        platform:plain(info.minLevelSuggestion),
        platform:plain(info.maxLevelSuggestion)
    return {
        id = id,
        name = name,
        kind = "dungeon",
        minimum = Model.level(minimum) and minimum or nil,
        low = Model.level(low) and low or nil,
        high = Model.level(high) and high or nil,
    }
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
