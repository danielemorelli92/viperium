local _, addon = ...
-- One scan of the advice: the quests of the journal and those on offer, the
-- expeditions of the level, the zones, the professions and the special rewards.
-- It runs in a coroutine of Activities and stops every 2.5 ms.
local Catalog, Reader, Signals = addon.NameCatalog, addon.ActivityReader, addon.SignalReader
local Loot, DungeonCatalogue = addon.DungeonLoot, addon.DungeonCatalogue
local Service = addon.Activities
-- What the steps of a scan share, from the character to the lists that they fill.
local Scan = {}
Scan.__index = Scan

-- Lets the game draw after 80 steps or 2.5 ms, the first of the two.
local function stepper(platform)
    local remaining = 80
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    return function()
        remaining = remaining - 1
        local elapsed = started and platform:read(timer)
        if remaining == 0 or (elapsed and elapsed - started >= 2.5) then
            coroutine.yield()
            remaining, started = 80, platform:read(timer)
        end
    end
end

function Scan.new(service, member, level, now)
    local core = service.core
    local platform, upgrades = core.platform, core.upgrades
    local self = setmetatable({
        service = service,
        core = core,
        platform = platform,
        api = platform.api,
        log = platform.api.C_QuestLog,
        member = member,
        level = level,
        now = now,
        -- What the advice is worked out from (Scan:current).
        upgrades = upgrades,
        chosenProfile = upgrades.chosenProfile,
        revision = upgrades.personalRevision or 0,
        bagRevision = upgrades:wornBagRevision(),
        owner = core.character,
        recommendationRevision = service.recommendationRevision or 0,
        -- The items compared so far, and those the client is still loading.
        comparisons = {},
        paired = {},
        items = {},
        -- The quests to look at, and those of each expedition by its ID.
        candidates = {},
        seen = {},
        requests = {},
        byDungeon = {},
        preparation = {},
        turnIns = {},
        zoneQuests = {},
        -- The quests of the journal with what was found, for the rounds.
        judged = {},
        mapNames = {},
    }, Scan)
    service.items = self.items
    self.faction = platform:read(self.api.UnitFactionGroup, "player")
    self.journal = Catalog.quests(platform)
    -- rewardQuests: every candidate quest with item rewards, whatever the
    -- automatic build makes of them; a Per me profile chosen by hand scores
    -- them for itself.
    self.result = {
        quests = {},
        dungeons = {},
        offers = {},
        class = {},
        rewardQuests = {},
        readyXP = 0, -- of every quest to hand in, wherever that is
        hasJournal = self.journal ~= nil,
    }
    self.step = stepper(platform)
    return self
end

-- Whether the character still is as at the start: another equipment, profile or
-- bag needs another scan.
function Scan:current()
    local upgrades = self.upgrades
    return upgrades == self.core.upgrades
        and self.revision == (upgrades.personalRevision or 0)
        and (not self.usesBag or self.bagRevision == upgrades:wornBagRevision())
        and self.owner == self.core.character
end

function Scan:publish(result)
    local service = self.service
    if self:current() then
        -- The rounds are made after the rest (planTours): those of before stay
        -- meanwhile. At the last level there are none.
        local before = self.level < addon.QuestTourPlan.last and service.result
        result.tours = before and before.tours or nil
        service:publish(result)
        service.publishedRevision = self.revision
        service.publishedProfile = self.chosenProfile
        service.publishedBagRevision = self.usesBag and self.bagRevision or nil
        -- A scan that yielded before an invalidation may still publish
        -- rows, but those rows must not authorize a source shortcut.
        service.publishedRecommendationRevision = self.recommendationRevision
    end
end

-- What an item is worth --------------------------------------------------------

-- The comparison of an item with the equipment, its name and what stopped it.
function Scan:measure(item)
    local known = self.comparisons[item]
    if not known then
        if self.loadout == nil then
            self.loadout = self.upgrades:loadoutOwned(self.member) or false
        end
        local comparison, problem, candidate = self.upgrades:measure(item, self.loadout)
        if
            (comparison and comparison.comparisonMetric == "capacity")
            or (candidate and candidate.bagKind)
        then
            self.usesBag = true
        end
        known = { comparison, candidate and candidate.name, problem }
        self.comparisons[item] = known
        if problem == "upgradeLoading" then
            self.items[item] = true
        end
    end
    return known[1], known[2], known[3]
end

-- A quest reward counts for the active build or for the second one.
function Scan:measureReward(item)
    local comparison, name, problem = self:measure(item)
    local loadout, paired = self.loadout, self.paired
    if not loadout or problem == "upgradeLoading" or problem == "upgradeIneligible" then
        return comparison, name, problem
    end
    if loadout.pairRead == nil then
        loadout.pairRead = true
        loadout.second, loadout.activeLabel = Loot.second(self.upgrades, self.member, loadout)
    end
    if not loadout.second then
        return comparison, name, problem
    end
    if paired[item] == nil then
        paired[item] = self.upgrades:pairBuilds(item, comparison, loadout) or false
    end
    return paired[item] or nil, name, problem
end

-- Whether the number of a comparison comes from what the client says, in full.
local function observed(comparison)
    return comparison.contractVersion
        and comparison.dataConfidence == "observed"
        and comparison.comparisonMetric == "score"
        and not comparison.partial
end

-- The best of the rewards of a quest, all of them by kind, the second one of
-- Tome of Twilight and those that surely improve the character.
function Scan:bestReward(quest, staticOnly)
    local best, rewards, alternate = nil, {}, nil
    local positiveRewards, seen = {}, {}
    for _, kind in ipairs({ "reward", "choice" }) do
        local items = Reader.rewards(self.platform, quest, kind, staticOnly)
        if #items > 0 then
            rewards[kind] = items
        end
        for _, item in ipairs(items) do
            local comparison, name = self:measureReward(item)
            local preserve = quest == 94972 and item == 279859 and kind == "choice" and not staticOnly
            if comparison and addon.Upgrade.isRecommendation(comparison) and name then
                local reward = {
                    id = item,
                    name = name,
                    comparisonResult = comparison.contractVersion and comparison or nil,
                    delta = comparison.delta,
                    slot = comparison.slot,
                    choice = kind == "choice",
                    partial = comparison.partial,
                    metric = comparison.metric,
                    previous = comparison.previous,
                }
                if
                    not staticOnly
                    and observed(comparison)
                    and comparison.contractVersion == 1
                    and comparison.item
                    and comparison.item.id == item
                    and not comparison.deltaPartial
                    and not comparison.simulation
                    and not seen[item]
                then
                    seen[item] = true
                    positiveRewards[#positiveRewards + 1] = reward
                end
                if not best or reward.delta > best.delta then
                    best = reward
                end
                -- Tome of Twilight's observed alternate may be useful to the
                -- equipment view even when another choice wins the shortlist.
                if preserve and observed(comparison) then
                    alternate = reward
                end
            end
            self.step()
        end
    end
    return best, rewards, alternate ~= best and alternate or nil, positiveRewards
end

-- What there is to look at -----------------------------------------------------

function Scan:readProfessions()
    local service, result = self.service, self.result
    service.carried = service:countCarried()
    result.professions, result.hasProfessions = addon.ProfessionAdvice.plan(
        self.platform,
        service:professionCaptures(),
        self.level,
        self.faction,
        self.step
    )
    -- The quests of a profession are in its own advice.
    self.guided = addon.ProfessionAdvice.guidedQuests(result.professions)
end

-- The expeditions the client lists for this level, kept for five minutes.
function Scan:readDungeons()
    local service, platform = self.service, self.platform
    local known = service.dungeons
    if not known or known.level ~= self.level or self.now >= known.expires then
        local activities = Signals.dungeons(platform, self.level, false)
        local keys, byKey = DungeonCatalogue.forActivities(platform, activities or {})
        known = {
            level = self.level,
            rows = activities,
            keys = keys,
            byKey = byKey,
            questIDs = DungeonCatalogue.questIDs(byKey),
            expires = self.now + (activities and 300 or 15),
        }
        service.dungeons = known
    end
    self.dungeons = known
    self.result.hasDungeons = known.rows ~= nil
    self.match = Signals.dungeonMatcher(platform, known.rows or {}, known.byKey)
end

function Scan:readZone()
    local platform = self.platform
    self.zoneID = Signals.zone(platform)
    local zone = self.zoneID > 0 and Catalog.zoneName(platform, self.zoneID)
    self.zoneKey = zone and Catalog.key(zone)
    self.xpMax = platform:read(self.api.UnitXPMax, "player")
end

-- Asks the client for a quest it has not loaded, at most once a minute.
function Scan:requestQuest(id)
    local asked, now = self.service.questRequests, self.now
    local previous = asked[id]
    if not previous or previous <= now - 60 then
        previous, asked[id] = now, now
        self.platform:read(self.log and self.log.RequestLoadQuestByID, id)
    end
    self.requests[id] = previous
end

-- Whether an offer is one that the character can take and nothing else shows. What
-- the client offers itself asks for nothing more.
function Scan:suggests(offer)
    return not self.guided[offer.id]
        and not self.seen[offer.id]
        and (offer.source ~= "catalogue" or addon.QuestNeeds.met(self.platform, offer.id))
        and Reader.canSuggest(self.platform, offer, self.member, self.level, self.faction)
end

function Scan:addCandidate(quest)
    self.candidates[#self.candidates + 1], self.seen[quest.id] = quest, true
end

-- The quests of the journal, those offered here (who is near, the map, the one
-- after the last handed in) and those of the catalogue.
function Scan:readCandidates()
    local service, now = self.service, self.now
    for _, quest in ipairs(self.journal or {}) do
        if not self.guided[quest.id] then
            self:addCandidate(quest)
        end
    end
    local mapOffers = service:mapOffers(self.zoneID, now)
    local npc = service.npc
    local recent = npc and npc.zone == self.zoneID and now < npc.expires and npc.rows
    local followUp = service.followUp
    local continuation = followUp and now < followUp.expires and followUp.quest
    for _, rows in ipairs({ recent or {}, mapOffers or {}, continuation and { continuation } or {} }) do
        for _, offer in ipairs(rows) do
            if self:suggests(offer) then
                self:addCandidate(offer)
            end
            self.step()
        end
    end
    if self.log and self.log.IsOnQuest and self.log.IsQuestFlaggedCompleted then
        self:readCatalogue()
    end
end

function Scan:readCatalogue()
    local general, class = Reader.directLists(self.member.classID)
    for _, ids in ipairs({ self.dungeons.questIDs, general, class or {} }) do
        for _, id in ipairs(ids) do
            if not self.guided[id] and not self.seen[id] then
                local offer, checked =
                    Reader.catalogueOffer(self.platform, id, self.member, self.level, self.faction)
                if offer then
                    self:addCandidate(offer)
                end
                if checked then
                    self.step()
                end
            end
        end
    end
end

-- A quest ----------------------------------------------------------------------

-- What it gives: experience, rewards, a spell.
function Scan:readRewards(quest, found)
    local platform, api, id = self.platform, self.api, quest.id
    local configured = found.configured
    local loaded = platform:read(api.HaveQuestRewardData, id) ~= false
    found.loaded = loaded
    if not loaded then
        if not found.offered then
            self:requestQuest(id)
        end
    else
        local xp = self.xpMax ~= 0 and platform:read(api.GetQuestLogRewardXP, id) or nil
        found.xp = addon.isInteger(xp, 1, 10000000) and xp or nil
        found.unlock, found.known = Reader.unlock(platform, id)
    end
    if not found.unlock and configured and configured.spells then
        local known
        found.unlock, known = Reader.staticUnlock(platform, configured.spells)
        found.known = found.known or known
    end
    if loaded or configured then
        found.reward, found.rewards, found.alternateReward, found.positiveRewards =
            self:bestReward(id, not loaded)
    end
end

-- Where it leads: the expedition it is done in, or the one, or the spell, at the
-- end of its chain.
function Scan:readGoal(quest, found)
    local platform, id = self.platform, quest.id
    local entry, configured, ready = found.entry, found.configured, found.ready
    found.class = Reader.isClassQuest(platform, id, self.member.classID)
    found.dungeon = not ready and self.match(id, quest.detail or Reader.area(platform, id)) or nil
    if entry and not entry.objective and not ready then
        found.chain = DungeonCatalogue.destination(entry, self.dungeons.byKey)
    elseif configured and configured.goal and not found.unlock then
        found.futureUnlock = Reader.staticUnlock(platform, configured.goal)
    elseif not entry and not found.dungeon and not found.unlock then
        found.chain, found.futureUnlock =
            Reader.chainTarget(platform, id, self.match, self.member, self.level)
    end
end

local function trackQuest(entries, destination, quest)
    if destination then
        local rows = entries[destination.id] or {}
        entries[destination.id] = rows
        rows[#rows + 1] = quest
    end
end

-- Adds a quest to all the expeditions that the catalogue gives it, or to the one
-- found for it.
function Scan:trackAll(entries, found, destination, quest)
    if found.entry then
        for _, key in ipairs(found.entry.dungeons) do
            trackQuest(entries, self.dungeons.byKey[key], quest)
        end
    else
        trackQuest(entries, destination, quest)
    end
end

-- The quests of the expeditions: to hand in, to do inside, to do before.
function Scan:addToDungeons(quest, found)
    local platform, id, entry = self.platform, quest.id, found.entry
    if found.ready then
        -- Done in the expedition, still to hand in: listed apart.
        local done = { name = quest.name, id = id, xp = found.xp, reward = found.reward }
        local place = not entry and self.match(id, quest.detail or Reader.area(platform, id)) or nil
        self:trackAll(self.turnIns, found, place, done)
        if entry then
            -- Who takes it back is inside: a reason to go there all the same.
            local back = addon.DungeonQuests.place({ id = id, stage = "ready" })
            trackQuest(self.byDungeon, back and self.dungeons.byKey[back.inside], done)
        end
    elseif found.dungeon or found.chain then
        local entries = found.dungeon and not found.offered and self.byDungeon or self.preparation
        self:trackAll(entries, found, found.dungeon or found.chain, {
            name = quest.name,
            id = id,
            npc = quest.npc or (entry and entry.npc),
            map = quest.map or (entry and entry.map),
            source = quest.source,
            chain = found.chain ~= nil,
            objectives = not found.offered and Reader.objectives(platform, id) or nil,
            reward = found.dungeon and found.reward or nil,
        })
    end
end

-- The zone where a quest is, by its name.
function Scan:area(quest, found)
    if not found.offered or not quest.map then
        return quest.detail
    end
    local names = self.mapNames
    if names[quest.map] == nil then
        names[quest.map] = Catalog.zoneName(self.platform, quest.map) or false
    end
    return names[quest.map] or nil
end

function Scan:addToZones(quest, found)
    if found.entry or found.dungeon then
        return
    end
    self.zoneQuests[#self.zoneQuests + 1] = {
        id = quest.id,
        name = quest.name,
        source = quest.source,
        map = quest.map,
        area = found.area,
        ready = found.ready,
        xp = found.xp,
        level = quest.level or (found.configured and found.configured.level),
        trivial = quest.trivial,
        daily = quest.daily,
        meta = quest.meta,
    }
end

-- How much a quest matters: what it gives first, then what is near and quick.
function Scan:priority(quest, found)
    local unlock, futureUnlock, class = found.unlock, found.futureUnlock, found.class
    local xp, reward, xpMax = found.xp, found.reward, self.xpMax
    local nearby = self.zoneKey ~= nil and Catalog.key(found.area) == self.zoneKey
    local priority = (
        unlock and 88
        or futureUnlock and 78
        or found.ready and 58
        or reward and 44
        or found.chain and 38
        or class and 34
        or found.dungeon and 24
        or 10
    )
    priority = priority + (nearby and 6 or 0) + (reward and math.min(8, reward.delta) or 0)
    if xp and addon.isInteger(xpMax, 1, 10000000) then
        priority = priority + math.min(12, 100 * xp / xpMax)
    end
    if quest.source == "map" or quest.source == "chain" or quest.source == "catalogue" then
        priority = priority - 4
    elseif quest.trivial and not (unlock or futureUnlock or class) then
        priority = priority - 8
    end
    return priority
end

-- The row of the advice; a quest with nothing to say only counts for the
-- rewards.
function Scan:addRow(quest, found)
    local result, rewards = self.result, found.rewards
    local rewarded = rewards and next(rewards)
    local unlock, futureUnlock, class = found.unlock, found.futureUnlock, found.class
    if
        not (
            (found.offered and not quest.progression)
            or found.ready
            or found.xp
            or found.reward
            or unlock
            or futureUnlock
            or found.chain
            or (class and not found.known)
            or found.dungeon
        )
    then
        if rewarded then
            result.rewardQuests[#result.rewardQuests + 1] = {
                id = quest.id,
                name = quest.name,
                kind = "quest",
                area = found.area,
                source = quest.source,
                map = quest.map,
                npc = quest.npc,
                ready = found.ready,
                rewards = rewards,
                goal = "gear",
            }
        end
        return
    end
    local row = {
        id = quest.id,
        name = quest.name,
        kind = "quest",
        area = found.area,
        source = quest.source,
        map = quest.map,
        npc = quest.npc,
        ready = found.ready,
        xp = found.xp,
        class = class,
        reward = found.reward,
        rewards = rewards,
        alternateReward = found.ready and found.alternateReward or nil,
        positiveRewards = not found.offered and found.loaded and found.positiveRewards or nil,
        unlock = unlock,
        futureUnlock = futureUnlock,
        dungeon = found.dungeon or found.chain,
        chain = found.chain ~= nil and not found.dungeon,
        priority = self:priority(quest, found),
        goal = (class or unlock or futureUnlock) and "unlock" or found.reward and "gear" or "level",
    }
    result.quests[#result.quests + 1] = row
    if class then
        result.class[#result.class + 1] = row
    end
    if found.offered then
        result.offers[#result.offers + 1] = row
    end
    if rewarded then
        result.rewardQuests[#result.rewardQuests + 1] = row
    end
end

function Scan:judge(quest)
    local offered = quest.source ~= nil
    local found = {
        configured = Reader.configured(quest.id),
        -- Its row in the catalogue of the dungeons.
        entry = DungeonCatalogue.quest(quest.id),
        offered = offered,
        ready = not offered and addon.Navigation.questStage(self.platform, quest.id) == "ready",
    }
    self:readRewards(quest, found)
    if found.ready and found.xp then
        self.result.readyXP = self.result.readyXP + found.xp
    end
    self:readGoal(quest, found)
    self:addToDungeons(quest, found)
    found.area = self:area(quest, found)
    self:addToZones(quest, found)
    if not offered then
        self.judged[#self.judged + 1] = { quest, found }
    end
    self:addRow(quest, found)
    self.step()
end

-- The expeditions, the zones and the rest --------------------------------------

-- The quest whose reward is worth most, among those of an expedition.
local function bestRewarded(...)
    local best
    for _, rows in ipairs({ ... }) do
        for _, quest in ipairs(rows) do
            if quest.reward and (not best or quest.reward.delta > best.reward.delta) then
                best = quest
            end
        end
    end
    return best
end

function Scan:planDungeons()
    local platform, level, known = self.platform, self.level, self.dungeons
    local character = addon.DungeonPlan.character(platform, self.member, level, self.faction)
    for _, activity in ipairs(known.rows or {}) do
        local dungeonKey = known.keys[activity.id]
        local plan = dungeonKey and addon.DungeonPlan.build(platform, dungeonKey, character)
        local quests = self.byDungeon[activity.id] or {}
        local prepare = addon.DungeonPlan.offers(plan, self.preparation[activity.id] or {})
        local count, best = #quests, bestRewarded(quests, prepare)
        local dungeon = {
            id = activity.id,
            name = activity.name,
            kind = "dungeon",
            activity = activity,
            quests = quests,
            preparation = prepare,
            turnIn = self.turnIns[activity.id] or {},
            reward = best and best.reward,
            rewardQuest = best and best.name,
            lootReading = DungeonCatalogue.equipment(dungeonKey) ~= nil,
            dungeonKey = dungeonKey,
            priority = (count > 0 and 28 + math.min(32, count * 8) or 4)
                + math.min(9, #prepare * 3)
                + (best and math.min(10, best.reward.delta) or 0)
                - math.abs(level - (activity.low + activity.high) / 2) / 10,
            goal = "level",
        }
        dungeon.plan = addon.DungeonPlan.with(plan, dungeon)
        self.result.dungeons[#self.result.dungeons + 1] = dungeon
        self.step()
    end
end

-- The zones and the special rewards; both name quests the client may still have
-- to load.
function Scan:planZones()
    local platform, level, faction, member = self.platform, self.level, self.faction, self.member
    local result = self.result
    local function title(id)
        local name = Catalog.questName(platform, id)
        if not name then
            self:requestQuest(id)
        end
        return name
    end
    local function offersOf(map)
        local offers = {}
        if map ~= self.zoneID then
            for index, offer in ipairs(self.service:mapOffers(map, self.now) or {}) do
                if self:suggests(offer) then
                    offers[#offers + 1] = offer
                end
                if index % 8 == 0 then
                    self.step()
                end
            end
        end
        return offers
    end
    local function possible(fact)
        return not self.guided[fact.id]
            and not DungeonCatalogue.quest(fact.id)
            and addon.QuestNeeds.met(platform, fact.id)
            and Reader.canSuggest(
                platform,
                { id = fact.id, source = "zone", zoneFact = fact },
                member,
                level,
                faction
            )
    end
    result.zones = addon.QuestZones.plan(
        platform,
        level,
        self.zoneID,
        faction,
        self.zoneQuests,
        offersOf,
        possible,
        title,
        self.step
    )
    local comparesBags
    result.collection, result.extras, comparesBags =
        addon.SpecialQuests.list(platform, member, level, faction, title)
    self.usesBag = self.usesBag or comparesBags
    self.step()
end

-- Asks the client for the names of the materials of the professions.
function Scan:requestMaterials()
    local platform, api, asked = self.platform, self.api, self.service.reagentRequests
    local function request(id)
        self.items[id] = true
        local last = asked[id]
        if api.C_Item and (not last or last <= self.now - 60) and not Catalog.itemName(platform, id) then
            asked[id] = self.now
            platform:read(api.C_Item.RequestLoadItemDataByID, id)
        end
    end
    for _, row in ipairs(self.result.professions) do
        for _, option in ipairs(row.options or {}) do
            for _, material in ipairs(option.materials) do
                request(material.id)
            end
        end
        for _, material in ipairs(row.source and row.source.materials or {}) do
            request(material[1])
        end
        if row.source and row.source.item then
            request(row.source.item)
        end
        self.step()
    end
end

-- The loot of an expedition for the character, with the priority that it gives.
function Scan:addLoot(row)
    local upgrades, member = self.upgrades, self.member
    local equipment = DungeonCatalogue.equipment(row.dungeonKey)
    local function measure(item)
        return self:measure(item)
    end
    local completed = addon.copy(row)
    completed.loot = Loot.evaluate(equipment, measure, self.step, true)
    completed.lootReading = nil
    local loot = completed.loot
    if loot and not loot.noEquipment then
        self.builds = self.builds or Loot.builds(upgrades, member)
        local builds = self.builds
        local useful, pending = Loot.useful(equipment, upgrades, builds, measure, self.step)
        loot.useful, loot.pending = useful, loot.pending or pending or nil
        loot.build = Loot.caption(builds)
        loot.dual = builds.second and true or nil
    end
    local best, count = loot and loot.upgrades[1], loot and #loot.upgrades or 0
    if loot and loot.dual then
        -- Sure gains of either build make the expedition worthwhile.
        local sure, slots = 0, {}
        for _, item in ipairs(loot.useful) do
            if item.kind == "gain" then
                best = best or item
                sure, slots[item.slot] = sure + (slots[item.slot] and 0 or 1), true
            end
        end
        count = math.max(count, sure)
    end
    if best then
        completed.goal = "gear"
        completed.priority = completed.priority + math.min(12, best.delta) + math.min(8, count * 2)
    end
    return completed
end

-- The rounds come last, out of the scan: they look at many quests, and the rest of
-- the advice must not wait for them.
function Scan:planTours()
    local service, slices = self.service, self.core.slices
    if self.level >= addon.QuestTourPlan.last then
        return
    end
    local function keep(tours)
        if self:current() then
            service:keepTours(tours)
        else
            service:invalidate()
        end
    end
    if not slices then
        keep(addon.QuestTourPlan.read(self))
        return
    end
    slices:run("tours", function()
        self.step = addon.breathe
        return addon.QuestTourPlan.read(self)
    end, keep, true)
end

-- The loot of the expeditions takes the longest: a list already on screen is
-- replaced by the complete one.
function Scan:compareLoot()
    local result, withLoot = self.result, nil
    for index, row in ipairs(result.dungeons) do
        if row.lootReading then
            withLoot = withLoot or { unpack(result.dungeons) }
            withLoot[index] = self:addLoot(row)
        end
    end
    if withLoot then
        local completed = addon.copy(result)
        completed.dungeons = withLoot
        self:publish(completed)
    elseif self.service.result ~= result then
        self:publish(result)
    end
end

function Service:scan(member, level, now)
    local scan = Scan.new(self, member, level, now)
    scan:readProfessions()
    scan:readDungeons()
    scan:readZone()
    scan:readCandidates()
    for _, quest in ipairs(scan.candidates) do
        scan:judge(quest)
    end
    scan:planDungeons()
    scan:planZones()
    self.questRequests = scan.requests
    scan:requestMaterials()
    if not self.result then
        scan:publish(scan.result)
    end
    if not scan.result.hasJournal or not scan.result.hasDungeons then
        self.nextRead = math.min(self.nextRead or now + 15, now + 15)
    end
    scan:compareLoot()
    scan:planTours()
    -- Finish the existing cooperative job, including pending data requests.
    -- Never publish across revisions; schedule one ordinary deferred rescan.
    if not scan:current() then
        self:invalidate()
    end
end
