local _, addon = ...
local Experience = {}
addon.RewardExperience = Experience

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

-- Forever 1.60.1.71346 map references and quest contacts:
-- https://foreverdb.net/maps/1436-westfall · https://bindonforever.com/quest/12
-- https://foreverdb.net/maps/1433-redridge-mountains · https://bindonforever.com/quest/118
-- https://foreverdb.net/maps/1437-wetlands · https://bindonforever.com/quest/98282
-- https://foreverdb.net/maps/1443-desolace · https://foreverdb.net/quest/1387-centaur-bounty
-- https://foreverdb.net/maps/2548-riverglades · https://bindonforever.com/quest/95295
-- https://foreverdb.net/maps/1444-feralas · https://foreverdb.net/quest/2866-the-ruins-of-solarsal
-- https://everlookdb.com/zone/1422/western-plaguelands · https://guide.wow4ever.se/en/quests/5092
-- https://everlookdb.com/zone/1452/winterspring · https://everlookdb.com/quest/3783/are-we-there-yeti
-- The ranges are recommendations, not eligibility. Prefer the earlier route
-- where ranges overlap, and resolve only the selected map.
local allianceStarters = {
    { id = 1436, low = 10, high = 17, contact = "Gryan Stoutmantle (Sentinel Hill)" },
    { id = 1433, low = 15, high = 24, contact = "Verner Osgood (Lakeshire)" },
    { id = 1437, low = 25, high = 30, contact = "Caitlin Grassman (Menethil Harbor)" },
    { id = 1443, low = 31, high = 39, contact = "Corporal Melkins (Nijel’s Point)" },
    { id = 2548, low = 40, high = 42, contact = "Friz Frazzlespark (Powderfuse Port)" },
    { id = 1444, low = 43, high = 50, contact = "Shandris Feathermoon (Feathermoon Stronghold)" },
    { id = 1422, low = 51, high = 58, contact = "Commander Ashlam Valorfist (Chillwind Camp)" },
    { id = 1452, low = 59, high = 59, contact = "Umi Rumplesnicker (Everlook)" },
}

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
    local log, map = api.C_QuestLog, api.C_Map
    local types = api.Enum and api.Enum.UIMapType
    local zoneType = types and types.Zone
    if not log or not map or type(zoneType) ~= "number" then
        return snapshot
    end

    if type(snapshot.quests) ~= "table" then
        return snapshot
    end
    local journal, zones, groups, names, details, seen = snapshot.quests, {}, {}, {}, {}, {}
    local dungeonMaps = {}
    local budget, mapBudget, unresolvedReady = 16, 16, 0
    local function starter()
        if mapBudget > 0 then
            mapBudget = mapBudget - 1
            return allianceStarter(platform, map, zoneType, level)
        end
    end
    if #journal == 0 then
        return starter() or snapshot
    end
    local allExcluded = #journal <= journalLimit
    local unresolved = {}
    for i = 1, math.min(journalLimit, #journal) do
        local quest = journal[i]
        local candidate = type(quest) == "table" and journalCandidate(quest)
        if candidate and not seen[quest.id] then
            budget = budget - 1
            seen[quest.id] = true
            if platform:read(log.IsOnQuest, quest.id) == true then
                local id = platform:read(api.GetQuestUiMapID, quest.id, true)
                local located = false
                if addon.Profile.id(id) then
                    if names[id] == nil then
                        mapBudget = mapBudget - 1
                        local info = platform:read(map.GetMapInfo, id)
                        local exact = type(info) == "table" and platform:plain(info.mapID) == id
                        local mapType = exact and platform:plain(info.mapType)
                        local name = mapType == zoneType and platform:plain(info.name)
                        dungeonMaps[id] = type(types.Dungeon) == "number" and mapType == types.Dungeon
                        names[id] = addon.Profile.validText(name, 160) and name or false
                    end
                    local name = names[id]
                    if name then
                        located = true
                        local group = groups[id]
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
                            groups[id], details[id] = group, {}
                            zones[#zones + 1] = group
                        end
                        local ready = quest.ready == true
                        local count = ready and "readyCount" or "active"
                        group[count] = group[count] + 1
                        local rows = details[id]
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
                end
                -- A missing outdoor map does not invalidate a positive journal
                -- observation. Keep a bounded fallback, ready entries first.
                if located or not dungeonMaps[id] then
                    allExcluded = false
                end
                if not located and not dungeonMaps[id] then
                    if quest.ready == true and unresolvedReady < questLimit then
                        unresolvedReady = unresolvedReady + 1
                        table.insert(unresolved, unresolvedReady, { name = quest.name, evidence = "turnIn" })
                        unresolved[questLimit + 1] = nil
                    elseif quest.ready ~= true and #unresolved < questLimit then
                        unresolved[#unresolved + 1] = { name = quest.name, evidence = "active" }
                    end
                end
            else
                allExcluded = false
            end
            if budget == 0 then
                break
            end
        elseif not candidate then
            local excluded = type(quest) == "table"
                and quest.kind == "quest"
                and addon.Profile.id(quest.id)
                and (
                    quest.dungeon
                    or addon.DungeonCatalogue.quest(quest.id)
                    or quest.goal == "gear"
                    or quest.goal == "profession"
                    or quest.goal == "unlock"
                )
            if not excluded then
                allExcluded = false
            end
        end
    end
    if #zones == 0 then
        local fallback
        if allExcluded and budget > 0 and mapBudget > 0 then
            fallback = starter()
        end
        if #unresolved > 0 then
            fallback = fallback or {}
            fallback.unlocatedQuests = unresolved
        end
        return fallback or snapshot
    end
    table.sort(zones, function(a, b)
        if a.readyCount ~= b.readyCount then
            return a.readyCount > b.readyCount
        elseif a.active ~= b.active then
            return a.active > b.active
        end
        return a.id < b.id
    end)
    return {
        zones = zones,
        journalDetails = details,
        unlocatedQuests = #unresolved > 0 and unresolved or nil,
    }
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
