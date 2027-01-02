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
    -- Quests in a journal, when the client does not say it.
    places = 40,
    -- At this share or less a quest gives too little.
    poor = 0.2001,
    -- Zones shown.
    zones = 6,
    -- Levels above the character of a quest to take, and when nothing else is left.
    above = 3,
    beyond = 5,
    -- The zone where one is, one on another continent and the same below level 20:
    -- a round that gives a little more does not pay a journey.
    here = 1.5,
    away = 0.7,
    afoot = 0.5,
    young = 20,
    -- From here on there is no experience to gain, and no round.
    last = 60,
}
addon.QuestTourPlan = Plan

local SKINNING = 393
-- Zephras Isle, a paid pack: proposed only to who is there.
local ISLAND = 2521
-- Where each race begins. The starting zones of the others ask for a journey and
-- give the same.
local homes = { [2] = 1411, [5] = 1420, [6] = 1412, [8] = 1411 }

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

-- Whether an item can be compared without asking the client for it, or it is worth
-- asking (`scan.asks`).
local function ready(scan, item)
    local items = scan.api.C_Item
    return scan.asks or scan.platform:read(items and items.IsItemDataCachedByID, item) == true
end

local function bestPiece(scan, id, more)
    local best, gain
    for _, items in ipairs({ questPieces(scan.step)[id] or {}, more or {} }) do
        for _, item in ipairs(items) do
            local comparison, name, problem
            if ready(scan, item) then
                comparison, name, problem = scan:measure(item)
                scan.loading = scan.loading or problem == "upgradeLoading"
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

Plan.indoors = indoors

-- The zone where there is something to do for a quest of the journal, and
-- whether that is inside a dungeon. One that is done in more zones stays in
-- `followed`, where its round is, as long as something is left there.
local function home(platform, mission, followed)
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
        for _, place in ipairs(left) do
            if place.map == followed then
                return followed
            end
        end
        if left[1] then
            return left[1].map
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

-- The quests of the reputations that are followed.
local function followedQuests(core)
    local found, guides = {}, addon.Guides and addon.Guides.of(core)
    for _, id in ipairs(guides and guides:ids() or {}) do
        local kind, key = addon.Guides.split(id)
        local journey = kind == "reputation" and addon.ReputationJourneyData.journeys[key]
        for _, quest in ipairs(journey and journey.quests or {}) do
            for _, one in pairs(quest.versions or { quest.id }) do
                found[one] = true
            end
        end
    end
    return found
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

-- Whether the client has still to say what a quest gives.
local function unsure(scan, found, items)
    local cached = scan.api.C_Item and scan.api.C_Item.IsItemDataCachedByID
    local unknown = found.loaded == false
    for _, item in ipairs(type(cached) == "function" and items or {}) do
        unknown = unknown or scan.platform:read(cached, item) ~= true
    end
    return unknown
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
    mission.gift = found.reward and found.reward.name
    mission.serves = Facts.serves(quest.id, scan.level) or scan.wished[quest.id] or unsure(scan, found, items)
    local under = scan.under
    local followed = under and under.quests[quest.id] and under.zone or nil
    mission.zone, mission.indoors = home(scan.platform, mission, followed)
    mission.indoors = mission.indoors or found.dungeon ~= nil and not found.ready or nil
    return mission
end

-- The quests to take ---------------------------------------------------------

-- Whether all of a quest is in a zone, where it is done and who takes it back; else
-- the other zone, and whether part of it is inside a dungeon.
local function stays(id, zone)
    local record = Places.all(id)
    local finish = record and Plan.person(id, "finish", zone)
    if not finish then
        return false
    end
    local places = { finish, unpack(record.work) }
    for _, place in ipairs(places) do
        if indoors(id, place) then
            return false, place.map, true
        end
    end
    for _, place in ipairs(places) do
        if place.map and place.map ~= zone then
            return false, place.map
        end
    end
    return finish.map == zone
end

-- Why a quest is better left to who gives it, nil when it is worth taking:
-- "elite", "escort", "poor", "nothing", "level" or "away" with the zone.
local function against(scan, mission, zone)
    local whole, elsewhere, inside = stays(mission.id, zone)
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
    elseif mission.escort and not scan.wide then
        return "escort"
    elseif (mission.level or 0) > scan.level + scan.above then
        return "level"
    elseif not whole and (inside or not scan.wide or not elsewhere or elsewhere == ISLAND) then
        return "away", elsewhere
    elseif piece() or mission.followed then
        return nil
    elseif mission.share <= Plan.poor then
        return "poor"
    elseif not mission.xp or mission.xp < 100 then
        return "nothing"
    end
end

-- The quests done out of the zone of who gives them, by that zone: ZoneQuestData
-- keeps each under the one where it is done.
local outside
local function doneOutside(scan, zone)
    if not outside then
        local found = {}
        for work, facts in pairs(addon.ZoneQuestData) do
            for _, fact in ipairs(facts) do
                if fact.start ~= work then
                    found[fact.start] = found[fact.start] or {}
                    table.insert(found[fact.start], fact)
                end
            end
            scan.step()
        end
        for _, facts in pairs(found) do
            table.sort(facts, function(a, b)
                return a.id < b.id
            end)
        end
        outside = found
    end
    return outside[zone] or {}
end

-- What is given in a zone: `facts`, and `opens` with what each quest opens there,
-- by its ID. Kept while somebody uses it.
local books = setmetatable({}, { __mode = "v" })
local function bookOf(scan, zone)
    local book = books[zone]
    if book then
        return book
    end
    book = { facts = {}, opens = {} }
    for _, facts in ipairs({ addon.ZoneQuestData[zone] or {}, doneOutside(scan, zone) }) do
        for _, fact in ipairs(facts) do
            if fact.start == zone then
                book.facts[#book.facts + 1] = fact
                for _, list in ipairs({ fact.any or {}, fact.all or {} }) do
                    for _, id in ipairs(list) do
                        local rows = book.opens[id] or {}
                        book.opens[id] = rows
                        if rows[#rows] ~= fact then
                            rows[#rows + 1] = fact
                        end
                    end
                end
            end
            scan.step()
        end
    end
    books[zone] = book
    return book
end

local function questName(scan, id)
    local name = addon.NameCatalog.questName(scan.platform, id)
    if name then
        return name
    end
    scan:requestQuest(id)
    scan.loading = true
    local known = addon.ItemSources.quest(id)
    return known and addon.GameNames.quest(id, known.name) or nil
end

local function offerMission(scan, fact)
    local known = scan.offered[fact.id]
    if known == nil then
        known = newMission(scan, fact.id, questName(scan, fact.id), fact.level)
        known.offered, known.fact = true, fact
        known.elite = known.elite or fact.elite == true
        known.dungeon, known.followed = dungeonOf(scan, fact.id)
        scan.offered[fact.id] = known
    end
    return known
end

--- Whether the character can take a quest, `fact` of ZoneQuestData. The quests of
--- `expected` count as handed in: they come before it in the round. `scan` is
--- { platform, member, level, faction, guided? }.
function Plan.possible(scan, fact, expected)
    return not (scan.guided and scan.guided[fact.id])
        and not addon.DungeonCatalogue.quest(fact.id)
        and addon.QuestNeeds.met(scan.platform, fact.id)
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

-- The work on the offers of a zone: what each quest opens, and what was already
-- found of it. A chain is asked for over and over.
local Desk = {}
Desk.__index = Desk

-- Why a quest is not worth taking in this zone, if it is not (against).
function Desk:against(mission)
    local known = self.reasons[mission.id]
    if not known then
        known = { against(self.scan, mission, self.zone) }
        self.reasons[mission.id] = known
    end
    return known[1], known[2]
end

-- How much a quest is wanted, also for what comes after it in the zone: a
-- useful piece, a dungeon that is followed, then its experience.
function Desk:wanted(mission, depth)
    local key = mission.id * 4 + depth
    local known = self.worth[key]
    if known then
        return known[1], known[2]
    end
    local scan = self.scan
    local merit = (mission.piece and 1 or 0) + (mission.followed and 1 or 0)
    local xp = mission.xp or 0
    for _, fact in ipairs(depth > 0 and self.opens[mission.id] or {}) do
        if scan.level >= fact.minimum and Plan.possible(scan, fact, everything) then
            local other = offerMission(scan, fact)
            if not self:against(other) then
                local more, gives = self:wanted(other, depth - 1)
                merit, xp = math.max(merit, more * 0.9), math.max(xp, gives * 0.9)
            end
        end
        scan.step()
    end
    self.worth[key] = { merit, xp }
    return merit, xp
end

-- What each quest opens, in every zone.
local opened
local function following(scan)
    if not opened then
        local found = {}
        for _, facts in pairs(addon.ZoneQuestData) do
            for _, fact in ipairs(facts) do
                for _, list in ipairs({ fact.any or {}, fact.all or {} }) do
                    for _, id in ipairs(list) do
                        found[id] = found[id] or {}
                        table.insert(found[id], fact)
                    end
                end
            end
            scan.step()
        end
        opened = found
    end
    return opened
end

-- The most that what follows a quest gives, three quests on, and the one that comes
-- after it.
local function ahead(scan, id, depth)
    local most, after = 0, nil
    for _, fact in ipairs(depth > 0 and following(scan)[id] or {}) do
        if Plan.possible(scan, fact, everything) then
            local xp = (Facts.worth(fact.id, scan.level, fact.level) or 0) + ahead(scan, fact.id, depth - 1)
            if xp > most then
                most, after = xp, fact.id
            end
        end
    end
    return most, after
end

-- What a quest waits for among those of the round: every one of `all` and one of
-- `any`, which is empty when one of them was already done.
local function waitsFor(scan, fact, expected)
    local before, one = { any = {}, all = {} }, false
    for _, id in ipairs(fact.any or {}) do
        one = one or scan.platform:read(scan.platform.api.C_QuestLog.IsQuestFlaggedCompleted, id) == true
    end
    for kind, list in pairs({ any = not one and fact.any or {}, all = fact.all or {} }) do
        for _, id in ipairs(list) do
            if expected[id] and id ~= fact.id then
                table.insert(before[kind], id)
            end
        end
    end
    return before
end

-- Adds to a zone the quests to take, the best first, as long as there is room.
local function addOffers(scan, row, room)
    local expected, waiting, open, chosen = {}, {}, {}, {}
    row.missions, row.refused = { unpack(row.own) }, {}
    for _, mission in ipairs(row.own) do
        -- What is handed in elsewhere opens nothing during the round.
        local taker = Plan.person(mission.id, "finish", row.id)
        expected[mission.id] = taker ~= nil and taker.map == row.id or nil
    end
    local kept = row.kept or {}
    room = math.min(room, Plan.offers, Plan.quests - row.work)
    local book = bookOf(scan, row.id)
    local desk =
        setmetatable({ scan = scan, zone = row.id, opens = book.opens, reasons = {}, worth = {} }, Desk)
    local function consider(fact)
        local mission = offerMission(scan, fact)
        local reason, zone = desk:against(mission)
        -- The round under way keeps what it asks for, also when that was proposed
        -- only because nothing else was left. Who leaves the group cannot do its elites.
        if reason and (reason == "elite" or not kept[fact.id]) then
            row.refused[#row.refused + 1] =
                { id = fact.id, name = mission.name, reason = reason, zone = zone }
        elseif mission.name and (room > 0 or kept[fact.id]) then
            local merit, xp = desk:wanted(mission, 2)
            -- Those of the round under way come first, and stay in it.
            merit = merit + (kept[fact.id] and 10 or 0)
            open[#open + 1] = { fact = fact, mission = mission, merit = merit, xp = xp }
        end
    end
    for _, fact in ipairs(book.facts) do
        if fact.level >= scan.level - 9 and scan.level >= fact.minimum then
            if Plan.possible(scan, fact, expected) then
                consider(fact)
            else
                waiting[fact.id] = true
            end
        end
        scan.step()
    end
    while open[1] do
        local best, place
        for index, entry in ipairs(open) do
            if not best or entry.merit > best.merit or entry.merit == best.merit and entry.xp > best.xp then
                best, place = entry, index
            end
        end
        table.remove(open, place)
        local fact, out = best.fact, room <= 0 and not kept[best.fact.id]
        -- Another one was chosen instead of it.
        for _, id in ipairs(fact.excluded or {}) do
            out = out or expected[id] == true
        end
        if not out then
            chosen[#chosen + 1], expected[fact.id], room = best, true, room - 1
            row.missions[#row.missions + 1] = best.mission
            for _, other in ipairs(desk.opens[fact.id] or {}) do
                if waiting[other.id] and Plan.possible(scan, other, expected) then
                    waiting[other.id] = nil
                    consider(other)
                end
            end
        end
        scan.step()
    end
    for _, entry in ipairs(chosen) do
        entry.mission.before = waitsFor(scan, entry.fact, expected)
    end
end

-- Zones -----------------------------------------------------------------------

-- The continent of a zone.
local function landOf(platform, map)
    local maps = platform.api.C_Map
    local info = maps and map and platform:read(maps.GetMapInfo, map)
    return type(info) == "table" and platform:plain(info.parentMapID) or nil
end

local function skinner(scan)
    local character = addon.GatheringAdvisor.character(scan.core)
    return character.ranks[SKINNING] ~= nil
end

-- The beasts of a zone that can be skinned.
local beasts = {}
local function herds(zone)
    local names = beasts[zone]
    if not names then
        names = {}
        local spots = addon.GatheringSpots.zones[zone]
        for _, skin in ipairs(spots and spots.skins or {}) do
            names[skin[1]] = true
        end
        beasts[zone] = names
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
    row.handIn = 0
    for _, mission in ipairs(row.missions) do
        row.handIn = row.handIn + (mission.ready and 1 or 0)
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

-- What a zone is worth: what is handed in there, a quarter of what is still to be
-- taken, half of what is only done there. Nil when no quest has a place to go to:
-- its round would be over before it begins.
local function value(scan, row)
    local stages = {}
    for _, mission in ipairs(row.missions) do
        stages[mission.id] = mission.ready and "ready" or not mission.offered and "active" or nil
    end
    local tasks = addon.QuestTourStops.tasks(scan.platform, row.id, row.missions, stages, {})
    if not tasks[1] then
        return nil
    end
    local part = {}
    for _, task in ipairs(tasks) do
        part[task.quest] = math.max(part[task.quest] or 0, task.kind == "hand" and 1 or 0.5)
    end
    local worth = 0
    for _, mission in ipairs(row.missions) do
        local xp = (mission.xp or 0) * (part[mission.id] or 0)
        worth = worth + (mission.offered and xp / 4 or xp)
    end
    if row.id == scan.zoneID then
        return worth * Plan.here
    end
    local land = landOf(scan.platform, scan.zoneID)
    local journey = land ~= nil and landOf(scan.platform, row.id) ~= land
    return journey and worth * (scan.level < Plan.young and Plan.afoot or Plan.away) or worth
end

local function first(a, b)
    return a.value > b.value or a.value == b.value and a.id < b.id
end

-- The best three by experience, and of those the ones that also serve what is
-- followed before: on average it costs little. The others after them. The zone
-- of the round under way is always there, or its quests would leave it.
local function arrange(rows, under)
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
    local followed
    for index = #top, Plan.zones + 1, -1 do
        followed = top[index].id == under and top[index] or followed
        top[index] = nil
    end
    top[#top + 1] = followed
    return top
end

local function addZone(scan, rows, byID, id)
    local row = id and byID[id]
    if row == nil and id then
        local name = addon.NameCatalog.zoneName(scan.platform, id)
        row = name and { id = id, name = name, own = {}, work = 0, missions = {} } or false
        byID[id] = row
        if row then
            rows[#rows + 1] = row
        end
    end
    return row or nil
end

-- Whether a zone is proposed to who has nothing to do there yet: those of their
-- level, or all when nothing else is left (`wide`). Few zones of another level
-- have a quest for them, but those few join one level to the next.
local function proposed(scan, range, wide)
    local id, low, high = unpack(range)
    if not wide and (scan.level < low or scan.level > high) then
        return false
    elseif id == scan.zoneID then
        return true
    end
    local own = homes[scan.member.raceID]
    return id ~= ISLAND and (low > 1 or wide or not own or id == own)
end

-- What is ready to hand in only takes the walk, and is always in the round, as what
-- was in it before. Of the others as many as a round holds, those that serve
-- something first.
local function trim(row)
    local own, rest, work = {}, {}, 0
    for _, mission in ipairs(row.own) do
        local kept = row.kept and row.kept[mission.id]
        work = work + (kept and not mission.ready and 1 or 0)
        table.insert((mission.ready or kept) and own or rest, mission)
    end
    local most = math.max(0, Plan.quests - work)
    if #rest > most then
        local function merit(mission)
            return ((mission.piece or mission.followed) and 1000000 or 0) + (mission.xp or 0)
        end
        table.sort(rest, function(a, b)
            local one, other = merit(a), merit(b)
            return one > other or one == other and a.id < b.id
        end)
        for index = #rest, most + 1, -1 do
            rest[index] = nil
        end
        row.own = own
        for _, mission in ipairs(rest) do
            own[#own + 1] = mission
        end
    end
    row.work = work + #rest
end

-- The zones with something to do, each with the quests to take there.
local function survey(scan, rows, byID, room, wide)
    local found, horde = {}, scan.faction == "Horde"
    scan.wide, scan.above = wide, wide and Plan.beyond or Plan.above
    for _, range in ipairs(horde and addon.QuestZonesData.ranges or {}) do
        if proposed(scan, range, wide) then
            addZone(scan, rows, byID, range[1])
        end
    end
    for _, row in ipairs(rows) do
        scan.asks = scan.looked or row.kept ~= nil
        if horde then
            addOffers(scan, row, room)
        else
            row.missions = row.own
        end
        row.value = value(scan, row)
        if row.value then
            signals(scan, row)
            found[#found + 1] = row
        end
        scan.step()
    end
    return found
end

-- Whether a quest may ever be proposed to be left: not to be handed in, with a worth
-- that is known, and of no use for anything but experience.
local function spare(mission)
    return not (
        mission.ready
        or not mission.full
        or mission.piece
        or mission.dungeon
        or mission.chain
        or mission.unlock
        or mission.class
        or mission.indoors
        or mission.serves
    )
end

--- How much of a quest is done, from 0 to 1.
function Plan.part(platform, mission)
    local done, total = 0, 0
    for _, objective in ipairs(Reader.objectives(platform, mission.id) or {}) do
        local need = objective.need or 1
        total = total + 1
        done = done + math.min(1, (objective.done and need or objective.have or 0) / math.max(1, need))
    end
    return total > 0 and done / total or 0
end

-- Too little to keep: it gives a fifth or less and serves nothing else.
local function poor(platform, mission)
    if mission.share > Plan.poor or not spare(mission) then
        return false
    end
    mission.part = Plan.part(platform, mission)
    return mission.part <= 0.5
end

--- What a plan is made for, as text: the quests of the journal, the level and
--- whether the character is in a group. Another text asks for another plan.
function Plan.sign(platform, journal, level)
    local ids = {}
    for index, quest in ipairs(journal or {}) do
        ids[index] = quest.id
    end
    table.sort(ids)
    local grouped = platform:read(platform.api.IsInGroup) == true
    return ("%s/%s/%s"):format(table.concat(ids, " "), tostring(level), grouped and "group" or "alone")
end

--- { zones = { { id, name, missions, refused, value, piece?, dungeon?, skins?,
--- gather?, handIn } }, the best first, group = { missions }, leave = { missions },
--- space = { missions that may be left to make room },
--- sign, loading? }. `scan.judged` are the quests of the journal with what was
--- found; `loading` tells that the client still had to load something.
function Plan.read(scan)
    local platform, tours = scan.platform, scan.core.tours
    local under = tours and tours:under()
    local sign = Plan.sign(platform, scan.journal, scan.level)
    scan.offered, scan.followed, scan.loading = {}, followedDungeons(scan.core), false
    scan.wished = followedQuests(scan.core)
    scan.grouped, scan.under = platform:read(platform.api.IsInGroup) == true, under
    -- Until somebody looks at the page the client is asked only for the rewards of
    -- the round under way: at login it has others to load.
    scan.looked = tours ~= nil and tours.looked == true
    scan.asks = scan.looked or under ~= nil
    scan.skinner, scan.gathering = skinner(scan), gathering(scan)
    local guides = addon.Guides and addon.Guides.of(scan.core)
    scan.followsSkins = scan.skinner
        and guides ~= nil
        and (guides:follows("profession:393") or guides:follows("profession:165") or guides:follows(
            "profession:combined"
        ))
        and true
    local result = { zones = {}, group = {}, leave = {}, space = {}, sign = sign }
    local rows, byID = {}, {}
    for _, entry in ipairs(scan.judged) do
        local mission = journalMission(scan, entry[1], entry[2])
        if mission.indoors or mission.elite and not mission.ready then
            result.group[#result.group + 1] = mission
        end
        if spare(mission) then
            mission.ahead, mission.after = ahead(scan, mission.id, 3)
            result.space[#result.space + 1] = mission
        end
        -- A level gained on the way does not take out what the round asked to take.
        if not (under and under.quests[mission.id]) and poor(platform, mission) then
            result.leave[#result.leave + 1] = mission
        elseif not mission.indoors and (mission.ready or not mission.elite or scan.grouped) then
            local row = addZone(scan, rows, byID, mission.zone)
            if row then
                row.own[#row.own + 1] = mission
            end
        end
        scan.step()
    end
    local followed = under and addZone(scan, rows, byID, under.zone)
    if followed then
        followed.kept = under.quests
    end
    for _, row in ipairs(rows) do
        trim(row)
    end
    local log = platform.api.C_QuestLog
    local limit = log and platform:read(log.GetMaxNumQuestsCanAccept)
    limit = addon.isInteger(limit, 10, 200) and limit or Plan.places
    local room = math.max(0, limit - #(scan.journal or {}) - Plan.spare)
    local found = survey(scan, rows, byID, room)
    if not found[1] then
        -- Nothing near one's level: harder quests, those that end in another zone,
        -- and every other zone.
        found = survey(scan, rows, byID, room, true)
    end
    result.zones = arrange(found, under and under.zone)
    for _, row in ipairs(rows) do
        row.own, row.work, row.kept = nil, nil, nil
    end
    result.loading = scan.loading or nil
    return result
end
