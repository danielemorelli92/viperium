local _, addon = ...
local Experience = {}
addon.RewardExperience = Experience

-- The facts are in ViperiumDB/RewardExperienceData.lua.
local Data = addon.RewardExperienceData
local allianceStarters = Data.allianceStarters

local zoneLimit, questLimit, journalLimit = 3, 8, 64

local function zoneAt(snapshot, index)
    local zone = snapshot and snapshot.zones and snapshot.zones[index]
    if
        type(zone) == "table"
        and zone.kind == "zone"
        and zone.goal == "level"
        and addon.Profile.id(zone.id)
        and addon.Profile.validText(zone.name, 160)
    then
        return zone
    end
end

local function journalCandidate(quest)
    return quest.kind == "quest"
        and quest.goal == "level"
        and not quest.source
        and not quest.dungeon
        and addon.Profile.id(quest.id)
        and not addon.DungeonCatalogue.quest(quest.id)
        and addon.Profile.validText(quest.name, 160)
end

local function allianceStarter(platform, map, zoneType, level)
    local route
    for _, candidate in ipairs(allianceStarters) do
        if level >= candidate.low and level <= candidate.high then
            route = candidate
            break
        end
    end
    if not route then
        return nil
    end
    local id = route.id
    local info = platform:read(map.GetMapInfo, id)
    if
        type(info) ~= "table"
        or platform:plain(info.mapID) ~= id
        or platform:plain(info.mapType) ~= zoneType
    then
        return nil
    end
    local name = platform:plain(info.name)
    if not addon.Profile.validText(name, 160) then
        return nil
    end
    return {
        zones = {
            {
                id = id,
                name = name,
                kind = "zone",
                goal = "level",
                source = "catalogue",
                low = route.low,
                high = route.high,
                examples = { { name = route.contact } },
            },
        },
    }
end

-- What a reading of the journal has found so far. `quests` and `maps` are how
-- many of them it may still ask the client for.
local function newReading(platform, map, types)
    return {
        platform = platform,
        map = map,
        types = types,
        quests = 16,
        maps = 16,
        zones = {},
        groups = {},
        details = {},
        names = {},
        dungeons = {},
        unlocated = {},
        unlocatedReady = 0,
    }
end

local function starter(reading, level)
    if reading.maps > 0 then
        reading.maps = reading.maps - 1
        return allianceStarter(reading.platform, reading.map, reading.types.Zone, level)
    end
end

-- The name of an outdoor zone, false for another map. Each map is read once.
local function outdoorName(reading, id)
    local names, platform, types = reading.names, reading.platform, reading.types
    if names[id] == nil then
        reading.maps = reading.maps - 1
        local info = platform:read(reading.map.GetMapInfo, id)
        local exact = type(info) == "table" and platform:plain(info.mapID) == id
        local mapType = exact and platform:plain(info.mapType)
        local name = mapType == types.Zone and platform:plain(info.name)
        reading.dungeons[id] = type(types.Dungeon) == "number" and mapType == types.Dungeon
        names[id] = addon.Profile.validText(name, 160) and name or false
    end
    return names[id]
end

-- Counts a quest in its zone and lists it there, the ready ones first.
local function addToZone(reading, id, name, quest)
    local group = reading.groups[id]
    if not group then
        group = {
            id = id,
            name = name,
            kind = "zone",
            goal = "level",
            source = "journal",
            active = 0,
            readyCount = 0,
        }
        reading.groups[id], reading.details[id] = group, {}
        reading.zones[#reading.zones + 1] = group
    end
    local ready = quest.ready == true
    local count = ready and "readyCount" or "active"
    group[count] = group[count] + 1
    local rows = reading.details[id]
    local position = ready and group.readyCount or (#rows + 1)
    if position <= questLimit then
        if #rows == questLimit then
            table.remove(rows, questLimit)
        end
        table.insert(rows, position, {
            id = quest.id,
            name = quest.name,
            evidence = ready and "turnIn" or "active",
            xp = ready and addon.isInteger(quest.xp, 1, 10000000) and quest.xp or nil,
        })
    end
end

-- A missing outdoor map does not invalidate a positive journal observation.
-- Keep a bounded fallback, ready entries first.
local function addUnlocated(reading, quest)
    local rows = reading.unlocated
    if quest.ready == true and reading.unlocatedReady < questLimit then
        reading.unlocatedReady = reading.unlocatedReady + 1
        table.insert(rows, reading.unlocatedReady, { name = quest.name, evidence = "turnIn" })
        rows[questLimit + 1] = nil
    elseif quest.ready ~= true and #rows < questLimit then
        rows[#rows + 1] = { name = quest.name, evidence = "active" }
    end
end

-- Puts a quest the client still has in its zone. False for one of a dungeon.
local function placeQuest(reading, quest)
    local platform = reading.platform
    local api = platform.api
    if platform:read(api.C_QuestLog.IsOnQuest, quest.id) ~= true then
        return true
    end
    local id = platform:read(api.GetQuestUiMapID, quest.id, true)
    local name = addon.Profile.id(id) and outdoorName(reading, id)
    if name then
        addToZone(reading, id, name, quest)
    elseif reading.dungeons[id] then
        return false
    else
        addUnlocated(reading, quest)
    end
    return true
end

-- A quest of the journal that is not done for levels.
local function otherGoal(quest)
    return type(quest) == "table"
        and quest.kind == "quest"
        and addon.Profile.id(quest.id)
        and (
            quest.dungeon
            or addon.DungeonCatalogue.quest(quest.id)
            or quest.goal == "gear"
            or quest.goal == "profession"
            or quest.goal == "unlock"
        )
end

-- Reads the journal into `reading`; true when nothing in it is for levels.
local function readJournal(reading, journal)
    local seen, onlyOthers = {}, #journal <= journalLimit
    for i = 1, math.min(journalLimit, #journal) do
        local quest = journal[i]
        local candidate = type(quest) == "table" and journalCandidate(quest)
        if candidate and not seen[quest.id] then
            reading.quests = reading.quests - 1
            seen[quest.id] = true
            if placeQuest(reading, quest) then
                onlyOthers = false
            end
            if reading.quests == 0 then
                break
            end
        elseif not candidate and not otherGoal(quest) then
            onlyOthers = false
        end
    end
    return onlyOthers
end

-- The zones with quests to hand in, then those with more under way.
local function byJournal(a, b)
    if a.readyCount ~= b.readyCount then
        return a.readyCount > b.readyCount
    elseif a.active ~= b.active then
        return a.active > b.active
    end
    return a.id < b.id
end

-- Project at most sixteen published candidates onto positively identified
-- outdoor zone maps. The same sixteen map reads include the starter.
-- The caller caches this local-only reading per snapshot.
function Experience.withObservedAlliance(snapshot, platform)
    if not snapshot or snapshot.hasJournal ~= true or (snapshot.zones and #snapshot.zones > 0) then
        return snapshot
    end
    local api = platform.api
    if platform:read(api.UnitFactionGroup, "player") ~= "Alliance" then
        return snapshot
    end
    local level = platform:read(api.UnitLevel, "player")
    if not addon.SignalModel.level(level) or level >= 60 then
        return snapshot
    end
    local map, types = api.C_Map, api.Enum and api.Enum.UIMapType
    if not api.C_QuestLog or not map or type(types and types.Zone) ~= "number" then
        return snapshot
    end
    local journal = snapshot.quests
    if type(journal) ~= "table" then
        return snapshot
    end
    local reading = newReading(platform, map, types)
    if #journal == 0 then
        return starter(reading, level) or snapshot
    end
    local onlyOthers = readJournal(reading, journal)
    local unlocated = #reading.unlocated > 0 and reading.unlocated or nil
    if #reading.zones == 0 then
        local fallback
        if onlyOthers and reading.quests > 0 and reading.maps > 0 then
            fallback = starter(reading, level)
        end
        if unlocated then
            fallback = fallback or {}
            fallback.unlocatedQuests = unlocated
        end
        return fallback or snapshot
    end
    table.sort(reading.zones, byJournal)
    return { zones = reading.zones, journalDetails = reading.details, unlocatedQuests = unlocated }
end

local function journalPriority(group)
    if addon.isInteger(group.readyCount, 1, journalLimit) then
        return 2
    end
    return addon.isInteger(group.active, 1, journalLimit) and 1 or 0
end

-- Keep upstream order within each evidence tier. A quest already in the
-- journal is more actionable than unverified sources; XP is not a tiebreaker.
function Experience.overview(snapshot)
    local groups = {}
    for i = 1, zoneLimit do
        local zone = zoneAt(snapshot, i)
        if zone then
            local group = {
                id = zone.id,
                name = zone.name,
                source = zone.source,
                active = zone.active,
                available = zone.available,
                readyCount = zone.readyCount,
                potential = zone.potential,
            }
            -- These are the existing catalogue's suggested ranges, not gates.
            if
                addon.SignalModel.level(zone.low)
                and addon.SignalModel.level(zone.high)
                and zone.low <= zone.high
            then
                group.low, group.high = zone.low, zone.high
            end
            local priority, position = journalPriority(group), #groups + 1
            while position > 1 and priority > journalPriority(groups[position - 1]) do
                groups[position] = groups[position - 1]
                position = position - 1
            end
            groups[position] = group
        end
    end
    local first = groups[1]
    return groups, first and journalPriority(first) > 0 and first or nil
end

function Experience.details(snapshot, id)
    local zone
    for i = 1, zoneLimit do
        local candidate = zoneAt(snapshot, i)
        if candidate and candidate.id == id then
            zone = candidate
            break
        end
    end
    if not zone then
        return nil
    end
    if snapshot.journalDetails then
        return snapshot.journalDetails[id]
    end
    local rows, byID = {}, {}
    local function add(name, evidence, questID, start, xp, elite)
        if #rows == questLimit or not addon.Profile.validText(name, 160) or (questID and byID[questID]) then
            return
        end
        rows[#rows + 1] =
            { name = name, evidence = evidence, id = questID, start = start, xp = xp, elite = elite }
        if questID then
            byID[questID] = true
        end
    end
    -- Zone examples omit turn-ins. Use the journal area or the planner's
    -- observed map assignment, never a catalogued pickup location.
    local area = addon.NameCatalog.key(zone.name)
    local journal = snapshot.quests or {}
    for i = 1, math.min(journalLimit, #journal) do
        local quest = journal[i]
        if
            quest.kind == "quest"
            and quest.goal == "level"
            and quest.ready == true
            and not quest.source
            and not quest.dungeon
            and addon.Profile.id(quest.id)
            and (
                (zone.turnIns and zone.turnIns[quest.id])
                or (addon.Profile.validText(quest.area, 160) and area == addon.NameCatalog.key(quest.area))
            )
        then
            local xp = addon.isInteger(quest.xp, 1, 10000000) and quest.xp or nil
            add(quest.name, "turnIn", quest.id, nil, xp)
        end
    end
    local examples = zone.examples or {}
    for i = 1, math.min(questLimit, #examples) do
        local example = examples[i]
        local questID = addon.Profile.id(example.id) and example.id or nil
        local offered = example.catalogued or example.offered
        local ready = questID and not offered and example.ready == true
        local evidence = ready and "turnIn"
            or example.catalogued and "catalogued"
            or questID and not offered and "active"
            or "suggested"
        local start = addon.Profile.id(example.start) and example.start or nil
        local xp = ready and addon.isInteger(example.xp, 1, 10000000) and example.xp or nil
        add(example.name, evidence, questID, start, xp, example.elite)
    end
    return rows
end
