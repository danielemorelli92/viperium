local _, addon = ...
-- What a round of a zone can be made of: the quests of the journal by the zone
-- where they are done, those worth taking there, those better left to who gives
-- them, the ones for a group and the ones that give too little by now. Read at
-- the end of a scan of the advice (ActivitiesScan), which has already judged
-- the journal; QuestTours makes the stops.
local Facts, Places, Reader = addon.QuestFacts, addon.QuestPlaces, addon.ActivityReader
local Plan = {
    -- Quests to take in a round, quests in a round and places of the journal
    -- to leave free.
    offers = 6,
    quests = 12,
    spare = 2,
    -- What a piece must add to the one it takes the place of.
    gain = 0.2,
    -- Under this level a useful piece never decides the zone: almost any would.
    settled = 40,
    -- At this share or less a quest gives too little.
    poor = 0.2001,
    -- Zones shown.
    zones = 6,
    -- Levels above the character of a quest to take.
    above = 3,
}
addon.QuestTourPlan = Plan

local SKINNING = 393

-- Useful pieces -------------------------------------------------------------

local rewardsOf

-- The pieces that quests give, by quest: the same of Equipaggiamento.
local function questPieces(step)
    if not rewardsOf then
        local found = {}
        for _, text in pairs(addon.WorldGearData.items) do
            for item, sources in text:gmatch("(%d+);%d+;%d+;%x*;[^;\n]*;x?;([^\n]+)") do
                for quest in sources:gmatch("q(%d+)") do
                    quest = tonumber(quest)
                    found[quest] = found[quest] or {}
                    table.insert(found[quest], tonumber(item))
                end
            end
            step()
        end
        rewardsOf = found
    end
    return rewardsOf
end

--- Whether a piece is worth a quest: an empty place, or a fifth more than what is
--- there. Any small gain would make every reward of the low levels useful.
function Plan.useful(comparison)
    if not addon.Upgrade.isRecommendation(comparison) or comparison.comparisonMetric == "capacity" then
        return false
    end
    local baseline = comparison.baseline
    return type(baseline) == "number" and (baseline <= 0 or comparison.delta >= baseline * Plan.gain)
end

-- Whether an item can be compared without asking the client for it, or the
-- rounds are looked at and it is worth asking.
local function ready(scan, item)
    local items = scan.api.C_Item
    return scan.core.tours ~= nil and scan.core.tours.looked == true
        or scan.platform:read(items and items.IsItemDataCachedByID, item) == true
end

local function bestPiece(scan, id, more)
    local best, gain
    for _, items in ipairs({ questPieces(scan.step)[id] or {}, more or {} }) do
        for _, item in ipairs(items) do
            local comparison, name
            if ready(scan, item) then
                comparison, name = scan:measure(item)
            end
            if Plan.useful(comparison) and name and (not gain or comparison.delta > gain) then
                best, gain = { id = item, name = name, slot = comparison.slot }, comparison.delta
            end
            scan.step()
        end
    end
    return best
end

-- Quests --------------------------------------------------------------------

local function placed(list)
    for _, place in ipairs(list) do
        if place.map then
            return place.map
        end
    end
end

--- Who gives a quest or takes it back in a zone, else anywhere.
function Plan.person(id, role, zone)
    local people = Places.ends(id, role)
    for _, place in ipairs(people) do
        if place.map == zone then
            return place
        end
    end
    return people[1]
end

local function indoors(id, place)
    return place ~= nil and addon.DungeonQuests ~= nil and addon.DungeonQuests.inside(id, place) ~= nil
end

-- The zone where there is something to do for a quest of the journal, and
-- whether that is inside a dungeon.
local function home(platform, mission)
    local id = mission.id
    local record = Places.all(id)
    if not record then
        local place = addon.Navigation.questPlace(platform, id)
        return place and place.map, place and place.inside ~= nil
    end
    if not mission.ready then
        local left = {}
        for _, row in ipairs(Places.left(id, addon.Navigation.objectives(platform, id))) do
            if row.place.map then
                if indoors(id, row.place) then
                    return row.place.map, true
                end
                left[#left + 1] = row.place
            end
        end
        if left[1] then
            return placed(left)
        end
        -- Nothing says where its objectives are.
        if #addon.Navigation.objectives(platform, id) > 0 and #record.work > 0 then
            return nil
        end
    end
    return record.finish and record.finish.map, indoors(id, record.finish)
end

local function followedDungeons(core)
    local keys, guides = {}, addon.Guides and addon.Guides.of(core)
    for _, id in ipairs(guides and guides:ids() or {}) do
        local kind, key = addon.Guides.split(id)
        if kind == "dungeon" or kind == "raid" then
            keys[key] = true
        elseif kind == "access" and addon.Guides.accessInstances[key] then
            keys[addon.Guides.accessInstances[key]] = true
        end
    end
    return keys
end

-- The dungeon a quest prepares: a followed one first.
local function dungeonOf(scan, id, chain)
    local entry = addon.DungeonCatalogue.quest(id)
    for _, key in ipairs(entry and entry.dungeons or {}) do
        if scan.followed[key] then
            return key, true
        end
    end
    local key = chain and scan.dungeons.keys[chain.id] or entry and entry.dungeons[1]
    return key, key ~= nil and scan.followed[key] == true
end

local function newMission(scan, id, name, level, told)
    local facts = Facts.read(id)
    local xp, share = Facts.worth(id, scan.level, level, told)
    return {
        id = id,
        name = name,
        level = level or facts and facts.level,
        xp = xp,
        full = facts and facts.xp or told,
        share = share,
        elite = facts ~= nil and facts.elite,
        escort = facts ~= nil and facts.escort,
    }
end

-- A quest of the journal, as the scan judged it.
local function journalMission(scan, quest, found)
    local mission = newMission(scan, quest.id, quest.name, quest.level, found.xp)
    mission.ready, mission.class = found.ready, found.class or nil
    mission.elite = mission.elite or (quest.group or 0) > 1
    mission.unlock = (found.unlock or found.futureUnlock) and true or nil
    mission.dungeon, mission.followed = dungeonOf(scan, quest.id, found.dungeon or found.chain)
    mission.chain = found.chain ~= nil or nil
    local items = {}
    for _, kind in ipairs({ "reward", "choice" }) do
        for _, item in ipairs(found.rewards and found.rewards[kind] or {}) do
            items[#items + 1] = item
        end
    end
    mission.piece = bestPiece(scan, quest.id, items)
    mission.zone, mission.indoors = home(scan.platform, mission)
    mission.indoors = mission.indoors or found.dungeon ~= nil and not found.ready or nil
    return mission
end

-- The quests to take ---------------------------------------------------------

-- Whether all of a quest is in a zone: where it is done and who takes it back.
local function stays(id, zone)
    local record = Places.all(id)
    local finish = record and Plan.person(id, "finish", zone)
    if not finish or finish.map ~= zone then
        return false, finish and finish.map
    end
    for _, place in ipairs(record.work) do
        if place.map and (place.map ~= zone or indoors(id, place)) then
            return false, place.map
        end
    end
    return not indoors(id, finish)
end

-- Why a quest is better left to who gives it, nil when it is worth taking:
-- "elite", "escort", "poor", "nothing", "level" or "away" with the zone.
local function against(scan, mission, zone)
    local inside, elsewhere = stays(mission.id, zone)
    -- Only for who may be taken: each reward is asked to the client.
    local function piece()
        if mission.offered and mission.measured == nil then
            mission.measured = true
            mission.piece = bestPiece(scan, mission.id)
        end
        return mission.piece
    end
    if mission.elite and not scan.grouped then
        return "elite"
    elseif mission.escort then
        return "escort"
    elseif (mission.level or 0) > scan.level + Plan.above then
        return "level"
    elseif not inside then
        return "away", elsewhere
    elseif piece() or mission.followed then
        return nil
    elseif mission.share <= Plan.poor then
        return "poor"
    elseif not mission.xp or mission.xp < 100 then
        return "nothing"
    end
end

-- What a quest opens in the same zone.
local function following(facts, id)
    local rows = {}
    for _, fact in ipairs(facts) do
        if addon.contains(fact.any or {}, id) or addon.contains(fact.all or {}, id) then
            rows[#rows + 1] = fact
        end
    end
    return rows
end

local function questName(scan, id)
    local name = addon.NameCatalog.questName(scan.platform, id)
    if name then
        return name
    end
    scan:requestQuest(id)
    local known = addon.ItemSources.quest(id)
    return known and addon.GameNames.quest(id, known.name) or nil
end

local function offerMission(scan, fact)
    local known = scan.offered[fact.id]
    if known == nil then
        known = newMission(scan, fact.id, questName(scan, fact.id), fact.level)
        known.offered = true
        known.elite = known.elite or fact.elite == true
        known.dungeon, known.followed = dungeonOf(scan, fact.id)
        scan.offered[fact.id] = known
    end
    return known
end

-- How much a quest is wanted, also for what comes after it in the zone: a
-- useful piece, a dungeon that is followed, then its experience.
local function wanted(scan, zone, facts, mission, depth)
    local merit = (mission.piece and 1 or 0) + (mission.followed and 1 or 0)
    local xp = mission.xp or 0
    for _, fact in ipairs(depth > 0 and following(facts, mission.id) or {}) do
        local other = offerMission(scan, fact)
        if not against(scan, other, zone) then
            local more, gives = wanted(scan, zone, facts, other, depth - 1)
            merit, xp = math.max(merit, more * 0.9), math.max(xp, gives * 0.9)
        end
    end
    return merit, xp
end

local function possible(scan, fact, expected)
    return not scan.guided[fact.id]
        and not addon.DungeonCatalogue.quest(fact.id)
        and Reader.canSuggest(
            scan.platform,
            { id = fact.id, source = "zone", zoneFact = fact },
            scan.member,
            scan.level,
            scan.faction,
            expected
        )
end

-- As if every quest had been handed in: what is left are the requirements that
-- no round changes.
local everything = setmetatable({}, {
    __index = function()
        return true
    end,
})

-- Adds to a zone the quests to take, the best first, as long as there is room.
local function addOffers(scan, row, room)
    local facts, expected, chosen = addon.ZoneQuestData[row.id] or {}, {}, {}
    for _, mission in ipairs(row.missions) do
        expected[mission.id] = true
    end
    room = math.min(room, Plan.offers, Plan.quests - #row.missions)
    row.refused = {}
    local refused, starting = {}, {}
    for _, fact in ipairs(facts) do
        if fact.start == row.id and fact.level >= scan.level - 9 and possible(scan, fact, everything) then
            starting[#starting + 1] = fact
        end
        scan.step()
    end
    while true do
        local best, merit, xp
        for index, fact in ipairs(starting) do
            if not chosen[fact.id] and not refused[fact.id] and possible(scan, fact, expected) then
                local mission = offerMission(scan, fact)
                local reason, zone = against(scan, mission, row.id)
                if reason then
                    refused[fact.id] = true
                    row.refused[#row.refused + 1] =
                        { id = fact.id, name = mission.name, reason = reason, zone = zone }
                elseif mission.name and room > 0 then
                    local first, second = wanted(scan, row.id, facts, mission, 2)
                    if not best or first > merit or first == merit and second > xp then
                        best, merit, xp = mission, first, second
                    end
                end
            end
            if index % 10 == 0 then
                scan.step()
            end
        end
        if not best then
            break
        end
        chosen[best.id], expected[best.id], room = true, true, room - 1
        best.before = {}
        row.missions[#row.missions + 1] = best
        scan.step()
    end
    -- What each of them waits for, among the quests of this round.
    for _, fact in ipairs(facts) do
        if chosen[fact.id] then
            local before = scan.offered[fact.id].before
            for _, list in ipairs({ fact.any or {}, fact.all or {} }) do
                for _, id in ipairs(list) do
                    if expected[id] and id ~= fact.id then
                        before[#before + 1] = id
                    end
                end
            end
        end
    end
end

-- Zones -----------------------------------------------------------------------

-- The zone a map belongs to and its continent.
local function placeOf(platform, map)
    local maps = platform.api.C_Map
    local info = maps and map and platform:read(maps.GetMapInfo, map)
    return type(info) == "table" and platform:plain(info.parentMapID) or nil
end

local function skinner(scan)
    local character = addon.GatheringAdvisor.character(scan.core)
    return character.ranks[SKINNING] ~= nil
end

-- The beasts of a zone that can be skinned.
local function herds(zone)
    local names = {}
    local spots = addon.GatheringSpots.zones[zone]
    for _, skin in ipairs(spots and spots.skins or {}) do
        names[skin[1]] = true
    end
    return names
end

--- Whether a quest is done on beasts that can be skinned.
function Plan.skins(id, zone)
    local facts, names = Facts.read(id), herds(zone)
    for _, name in ipairs(facts and facts.names or {}) do
        if names[name] then
            return true
        end
    end
    return false
end

-- The zone where a followed profession gathers now, by map: the name of the
-- profession.
local function gathering(scan)
    local zones, core = {}, scan.core
    local guides = addon.Guides and addon.Guides.of(core)
    for _, id in ipairs(guides and guides:ids() or {}) do
        local kind, key = addon.Guides.split(id)
        local kept = kind == "profession" and guides.steps[key]
        local step = kept and kept.step
        if step and step.kind == "gather" and step.map then
            zones[step.map] = key
        end
    end
    return zones
end

-- What speaks for a zone besides the experience.
local function signals(scan, row)
    local pieces
    for _, mission in ipairs(row.missions) do
        row.handIn = (row.handIn or 0) + (mission.ready and 1 or 0)
        if mission.followed then
            row.dungeon = row.dungeon or mission.dungeon
        end
        if mission.piece then
            pieces = pieces or mission.piece
        end
        if scan.skinner and not mission.ready and Plan.skins(mission.id, row.id) then
            row.skins = true
        end
    end
    row.piece = pieces
    row.gather = scan.gathering[row.id]
    row.served = row.dungeon ~= nil
        or row.gather ~= nil
        or pieces ~= nil and scan.level >= Plan.settled
        or row.skins == true and scan.followsSkins
end

local function value(scan, row)
    local own, offers = 0, 0
    for _, mission in ipairs(row.missions) do
        if mission.offered then
            offers = offers + (mission.xp or 0)
        else
            own = own + (mission.xp or 0)
        end
    end
    row.xp = own + offers
    local worth = own + offers / 4
    if row.id == scan.zoneID then
        return worth * 1.15
    end
    local here = placeOf(scan.platform, scan.zoneID)
    return here and placeOf(scan.platform, row.id) ~= here and worth * 0.85 or worth
end

local function first(a, b)
    return a.value > b.value or a.value == b.value and a.id < b.id
end

-- The best three by experience, and of those the ones that also serve what is
-- followed before: on average it costs little. The others after them.
local function arrange(rows)
    table.sort(rows, first)
    local top, rest = {}, {}
    for index, row in ipairs(rows) do
        if index <= 3 and row.served and row.value * 2 >= rows[1].value then
            table.insert(top, row)
        else
            rest[#rest + 1] = row
        end
    end
    for _, row in ipairs(rest) do
        top[#top + 1] = row
    end
    for index = #top, Plan.zones + 1, -1 do
        top[index] = nil
    end
    return top
end

local function addZone(scan, rows, byID, id)
    local row = id and byID[id]
    if not row and id then
        local name = addon.NameCatalog.zoneName(scan.platform, id)
        row = name and { id = id, name = name, missions = {} } or false
        byID[id] = row
        if row then
            rows[#rows + 1] = row
        end
    end
    return row or nil
end

-- Too little to keep: it gives a fifth or less and serves nothing else.
local function poor(platform, mission)
    if
        mission.ready
        or mission.share > Plan.poor
        or not mission.full
        or mission.piece
        or mission.dungeon
        or mission.chain
        or mission.unlock
        or mission.class
    then
        return false
    end
    local done, total = 0, 0
    for _, objective in ipairs(Reader.objectives(platform, mission.id) or {}) do
        local need = objective.need or 1
        total = total + 1
        done = done + math.min(1, (objective.done and need or objective.have or 0) / math.max(1, need))
    end
    mission.part = total > 0 and done / total or 0
    return mission.part <= 0.5
end

--- { zones = { { id, name, missions, refused, xp, piece?, dungeon?, skins?,
--- gather?, handIn } }, the best first, group = { missions }, leave = { missions },
--- level }. `scan.judged` are the quests of the journal with what was found.
function Plan.read(scan)
    local platform = scan.platform
    scan.offered, scan.followed = {}, followedDungeons(scan.core)
    scan.grouped = platform:read(platform.api.IsInGroup) == true
    scan.skinner, scan.gathering = skinner(scan), gathering(scan)
    local guides = addon.Guides and addon.Guides.of(scan.core)
    scan.followsSkins = scan.skinner
        and guides ~= nil
        and (guides:follows("profession:393") or guides:follows("profession:165") or guides:follows(
            "profession:combined"
        ))
        and true
    local result = { zones = {}, group = {}, leave = {}, level = scan.level }
    local byID = {}
    for _, entry in ipairs(scan.judged) do
        local mission = journalMission(scan, entry[1], entry[2])
        if mission.indoors or mission.elite and not mission.ready then
            result.group[#result.group + 1] = mission
        end
        if not mission.indoors and (mission.ready or not mission.elite or scan.grouped) then
            local row = addZone(scan, result.zones, byID, mission.zone)
            if poor(platform, mission) then
                result.leave[#result.leave + 1] = mission
            elseif row and #row.missions < Plan.quests then
                row.missions[#row.missions + 1] = mission
            end
        elseif poor(platform, mission) then
            result.leave[#result.leave + 1] = mission
        end
        scan.step()
    end
    if scan.level < 60 and scan.faction == "Horde" then
        for _, range in ipairs(addon.QuestZonesData.ranges) do
            if scan.level >= range[2] and scan.level <= range[3] then
                addZone(scan, result.zones, byID, range[1])
            end
        end
        local log = platform.api.C_QuestLog
        local limit = log and platform:read(log.GetMaxNumQuestsCanAccept)
        limit = addon.isInteger(limit, 10, 200) and limit or 40
        local room = math.max(0, limit - #(scan.journal or {}) - Plan.spare)
        for _, row in ipairs(result.zones) do
            addOffers(scan, row, room)
        end
    end
    local rows = {}
    for _, row in ipairs(result.zones) do
        if #row.missions > 0 then
            signals(scan, row)
            row.value = value(scan, row)
            rows[#rows + 1] = row
        end
        scan.step()
    end
    result.zones = arrange(rows)
    return result
end
