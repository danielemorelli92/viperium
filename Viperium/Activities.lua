local _, addon = ...
local Catalog, Reader, Signals = addon.NameCatalog, addon.ActivityReader, addon.SignalReader
local Loot, DungeonCatalogue = addon.DungeonLoot, addon.DungeonCatalogue
local Service = {}
Service.__index = Service
addon.Activities = Service

function Service.new(core)
    return setmetatable({ core = core }, Service)
end

function Service:reset()
    self.result, self.job, self.nextRead, self.dungeons = nil, nil, nil, nil
    self.lastStep = nil
    self.carried, self.bagsMoved = nil, nil
    self.publishedRevision, self.publishedBagRevision = nil, nil
    self.publishedRecommendationRevision = nil
    self.questRequests, self.items, self.npc, self.mapRequests = {}, nil, nil, {}
    self.reagentRequests = {}
    self.followUp = nil
end

-- The profession reads of the current character: this session's, or the
-- ones saved by Private at the last open of each profession window.
function Service:professionCaptures()
    local core = self.core
    if core.character == nil then
        return nil
    end
    if self.professionOwner ~= core.character or type(self.professionRecipes) ~= "table" then
        self.professionOwner, self.professionRecipes = core.character, {}
        local private = core.private
        if private and type(private.professionCaptures) == "function" then
            self.professionRecipes = private:professionCaptures() or {}
        end
    end
    return self.professionRecipes
end

function Service:observeProfession(skill, rows)
    local captures = self:professionCaptures() or {}
    local capture = addon.ProfessionAdvice.capture(self.core.platform, skill, rows)
    captures[skill] = capture
    self.professionRecipes = captures
    local private = self.core.private
    if capture and private and type(private.rememberProfessionCapture) == "function" then
        private:rememberProfessionCapture(skill, capture)
    end
    self:invalidate()
end

-- Drops reads that no longer describe the profession window: one skill
-- (it was dropped, or a recipe of it was learned), or all of them (a recipe
-- of an unknown profession was learned).
function Service:forgetProfessionCaptures(skill)
    local captures = self.professionOwner == self.core.character and self.professionRecipes
    local changed = false
    if type(captures) == "table" then
        if skill then
            changed = captures[skill] ~= nil
            captures[skill] = nil
        else
            changed = next(captures) ~= nil
            self.professionRecipes = {}
        end
    end
    local private = self.core.private
    if private and type(private.forgetProfessionCaptures) == "function" then
        private:forgetProfessionCaptures(skill)
    end
    if changed then
        self:invalidate()
    end
    return changed
end

function Service:invalidateLeatherworkingCraft(item)
    local captures = self.professionOwner == self.core.character and self.professionRecipes
    local capture = captures and captures[165]
    if not capture then
        return false
    end
    for _, recipe in pairs(capture.recipes) do
        if recipe.item == item then
            return self:forgetProfessionCaptures(165)
        end
    end
    return false
end

-- How many the character has of what a scan counts: the materials of the
-- recipes read, in the bags alone, and the special rewards, in the bank too.
local function carried(platform, captures)
    local api = platform.api
    local read = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local counts = { bags = {}, all = {} }
    local function note(kind, id)
        if id and counts[kind][id] == nil then
            counts[kind][id] = platform:read(read, id, kind == "all") or false
        end
    end
    for _, capture in pairs(captures or {}) do
        for _, recipe in ipairs(capture.recipes) do
            for _, slot in ipairs(recipe.materials or {}) do
                for _, option in ipairs(slot.options) do
                    note("bags", not option.currency and option.id)
                end
            end
        end
    end
    for _, id in ipairs(addon.SpecialQuests.items()) do
        note("all", id)
    end
    return counts
end

local function sameCounts(one, other)
    for kind, counts in pairs(one) do
        for id, count in pairs(counts) do
            if other[kind][id] ~= count then
                return false
            end
        end
    end
    return true
end

--- Something moved in the bags. Most loot changes nothing of the advice: the
--- next look at it (snapshot) counts what the scan had counted.
function Service:bagChanged()
    self.bagsMoved = true
end

function Service:invalidate()
    self.recommendationRevision = (self.recommendationRevision or 0) + 1
    local now = self.core.platform:time()
    if now then
        self.nextRead = math.min(self.nextRead or now + 1, now + 1)
    end
end

function Service:questChanged(id)
    if self.questRequests and self.questRequests[id] then
        self:invalidate()
    end
end

function Service:itemChanged(id)
    if self.items and self.items[id] then
        -- Consume this job's pending observation once. A later scan can
        -- register the ID again if its data is still needed.
        self.items[id] = nil
        self:invalidate()
    end
end

function Service:observeNpc()
    local core = self.core
    local now = core.platform:time()
    if not now or not core:ready() then
        return
    end
    local zone = Signals.zone(core.platform)
    local rows = Reader.npcOffers(core.platform, zone)
    if rows and #rows > 0 then
        self.npc = { rows = rows, zone = zone, expires = now + 120, owner = core.character }
        self:invalidate()
    end
end

function Service:turnedIn(id)
    local core = self.core
    local now = core.platform:time()
    if now and core:ready() and addon.Profile.id(id) then
        local nextQuest = Reader.followUp(core.platform, id)
        if nextQuest then
            self.followUp = { quest = nextQuest, owner = core.character, expires = now + 300 }
        end
    end
    self:invalidate()
end

function Service:mapOffers(zone, now)
    local platform = self.core.platform
    local provider = platform.api.C_QuestLine
    if not provider or not addon.Profile.id(zone) then
        return
    end
    local last = self.mapRequests[zone]
    if not last or now >= last + 45 then
        self.mapRequests[zone] = now
        platform:read(provider.RequestQuestLinesForMap, zone)
    end
    return Reader.mapOffers(platform, zone)
end

local function better(a, b)
    if a.priority ~= b.priority then
        return a.priority > b.priority
    elseif a.xp ~= b.xp then
        return (a.xp or 0) > (b.xp or 0)
    elseif a.name ~= b.name then
        return a.name < b.name
    elseif a.kind ~= b.kind then
        return a.kind < b.kind
    end
    return a.id < b.id
end

local function bestReward(service, quest, measure, step, staticOnly)
    local best, rewards, alternate = nil, {}, nil
    local positiveRewards, seen = {}, {}
    for _, kind in ipairs({ "reward", "choice" }) do
        local items = Reader.rewards(service.core.platform, quest, kind, staticOnly)
        if #items > 0 then
            rewards[kind] = items
        end
        for _, item in ipairs(items) do
            local comparison, name = measure(item)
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
                    and comparison.contractVersion == 1
                    and comparison.dataConfidence == "observed"
                    and comparison.comparisonMetric == "score"
                    and comparison.item
                    and comparison.item.id == item
                    and not comparison.partial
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
                if
                    preserve
                    and comparison.contractVersion
                    and comparison.dataConfidence == "observed"
                    and comparison.comparisonMetric == "score"
                    and not comparison.partial
                then
                    alternate = reward
                end
            end
            step()
        end
    end
    return best, rewards, alternate ~= best and alternate or nil, positiveRewards
end

-- The page that shows a recommendation: expeditions stay in Dungeon & Raid,
-- quests and zones go to Esperienza, profession advice to Professioni.
function Service.page(row)
    if row.family == "profession" then
        return "rewardRecipeMaterials"
    elseif row.kind == "quest" or row.kind == "zone" then
        return "rewardExperience"
    end
    return "activities"
end

function Service.recommendedItem(row)
    local loot = row and row.loot
    -- An item that only serves the second build still beats none.
    local second = loot and loot.dual and loot.useful[1]
    local item = row
        and (loot and loot.upgrades[1] or row.reward or second and second.kind == "gain" and second)
    return item and addon.Profile.id(item.id) and item or nil
end

local function trackQuest(entries, destination, quest)
    if destination then
        local rows = entries[destination.id] or {}
        entries[destination.id] = rows
        rows[#rows + 1] = quest
    end
end

function Service:scan(member, level, now)
    local core, items = self.core, {}
    local upgrades = core.upgrades
    local chosenProfile = upgrades.chosenProfile
    local revision, bagRevision, owner =
        upgrades.personalRevision or 0, upgrades:wornBagRevision(), core.character
    local recommendationRevision = self.recommendationRevision or 0
    local usesBag
    local function current()
        return upgrades == core.upgrades
            and revision == (upgrades.personalRevision or 0)
            and (not usesBag or bagRevision == upgrades:wornBagRevision())
            and owner == core.character
    end
    local function publish(result)
        if current() then
            self:publish(result)
            self.publishedRevision = revision
            self.publishedProfile = chosenProfile
            self.publishedBagRevision = usesBag and bagRevision or nil
            -- A scan that yielded before an invalidation may still publish
            -- rows, but those rows must not authorize a source shortcut.
            self.publishedRecommendationRevision = recommendationRevision
        end
    end
    local platform = core.platform
    local api, log = platform.api, platform.api.C_QuestLog
    self.items = items
    local faction = platform:read(api.UnitFactionGroup, "player")
    local journal = Catalog.quests(platform)
    -- rewardQuests: every candidate quest with item rewards, whatever the
    -- automatic build makes of them; a Per me profile chosen by hand scores
    -- them for itself.
    local result = {
        quests = {},
        dungeons = {},
        offers = {},
        class = {},
        all = {},
        rewardQuests = {},
        hasJournal = journal ~= nil,
    }
    local remaining = 80
    local timer = api.debugprofilestop
    local started = platform:read(timer)
    local function step()
        remaining = remaining - 1
        -- At every step: one of them can be a comparison of a millisecond.
        local elapsed = started and platform:read(timer)
        if remaining == 0 or (elapsed and elapsed - started >= 2.5) then
            coroutine.yield()
            remaining, started = 80, platform:read(timer)
        end
    end
    local observed = self:professionCaptures()
    self.carried = carried(platform, observed)
    result.professions, result.hasProfessions =
        addon.ProfessionAdvice.plan(platform, observed, level, faction, step)
    local guided = addon.ProfessionAdvice.guidedQuests(result.professions)
    local activityCache = self.dungeons
    if not activityCache or activityCache.level ~= level or now >= activityCache.expires then
        local activities = Signals.dungeons(platform, level, false)
        local keys, byKey = DungeonCatalogue.forActivities(platform, activities or {})
        activityCache = {
            level = level,
            rows = activities,
            keys = keys,
            byKey = byKey,
            questIDs = DungeonCatalogue.questIDs(byKey),
            expires = now + (activities and 300 or 15),
        }
        self.dungeons = activityCache
    end
    result.hasDungeons = activityCache.rows ~= nil
    local match = Signals.dungeonMatcher(platform, activityCache.rows or {}, activityCache.byKey)
    local zoneID = Signals.zone(platform)
    local zone = zoneID > 0 and Catalog.zoneName(platform, zoneID)
    local zoneKey = zone and Catalog.key(zone)
    local xpMax = platform:read(api.UnitXPMax, "player")
    local loadout, comparisons = nil, {}
    local function measure(item)
        if comparisons[item] == nil then
            if loadout == nil then
                loadout = upgrades:loadoutOwned(member) or false
            end
            local comparison, problem, candidate = upgrades:measure(item, loadout)
            if
                (comparison and comparison.comparisonMetric == "capacity")
                or (candidate and candidate.bagKind)
            then
                usesBag = true
            end
            comparisons[item] = { comparison, candidate and candidate.name, problem }
            if problem == "upgradeLoading" then
                items[item] = true
            end
        end
        local cached = comparisons[item]
        return cached[1], cached[2], cached[3]
    end
    -- A quest reward counts for the active build or for the second one.
    local paired = {}
    local function measureReward(item)
        local comparison, name, problem = measure(item)
        if not loadout or problem == "upgradeLoading" or problem == "upgradeIneligible" then
            return comparison, name, problem
        end
        if loadout.pairRead == nil then
            loadout.pairRead = true
            loadout.second, loadout.activeLabel = Loot.second(upgrades, member, loadout)
        end
        if not loadout.second then
            return comparison, name, problem
        end
        if paired[item] == nil then
            paired[item] = upgrades:pairBuilds(item, comparison, loadout) or false
        end
        return paired[item] or nil, name, problem
    end

    local byDungeon, preparation, turnIns, requests = {}, {}, {}, {}
    local function requestQuest(id)
        local previous = self.questRequests[id]
        if not previous or previous <= now - 60 then
            previous, self.questRequests[id] = now, now
            platform:read(log and log.RequestLoadQuestByID, id)
        end
        requests[id] = previous
    end
    local candidates, seen = {}, {}
    for _, quest in ipairs(journal or {}) do
        if not guided[quest.id] then
            candidates[#candidates + 1], seen[quest.id] = quest, true
        end
    end
    local mapOffers = self:mapOffers(zoneID, now)
    local npc = self.npc
    local recent = npc and npc.zone == zoneID and now < npc.expires and npc.rows
    local followUp = self.followUp
    local continuation = followUp and now < followUp.expires and followUp.quest
    result.hasOffers = mapOffers ~= nil or type(recent) == "table" or type(continuation) == "table"
    for _, rows in ipairs({ recent or {}, mapOffers or {}, continuation and { continuation } or {} }) do
        for _, offer in ipairs(rows) do
            if
                not guided[offer.id]
                and not seen[offer.id]
                and Reader.canSuggest(platform, offer, member, level, faction)
            then
                candidates[#candidates + 1], seen[offer.id] = offer, true
            end
            step()
        end
    end
    if log and log.IsOnQuest and log.IsQuestFlaggedCompleted then
        local general, class = Reader.directLists(member.classID)
        for _, ids in ipairs({ activityCache.questIDs, general, class or {} }) do
            for _, id in ipairs(ids) do
                if not guided[id] and not seen[id] then
                    local offer, checked = Reader.catalogueOffer(platform, id, member, level, faction)
                    if offer then
                        candidates[#candidates + 1], seen[id] = offer, true
                    end
                    if checked then
                        step()
                    end
                end
            end
        end
        result.hasOffers = true
    end
    local mapNames, zoneQuests = {}, {}
    for _, quest in ipairs(candidates) do
        local id = quest.id
        local configured = Reader.configured(id)
        local dungeonEntry = DungeonCatalogue.quest(id)
        local offered = quest.source ~= nil
        local ready = not offered and addon.Navigation.questStage(platform, id) == "ready"
        local xp, reward, rewards, alternateReward, unlock, alreadyKnown, positiveRewards
        local rewardReady = platform:read(api.HaveQuestRewardData, id) ~= false
        if not rewardReady then
            if not offered then
                requestQuest(id)
            end
        else
            xp = xpMax ~= 0 and platform:read(api.GetQuestLogRewardXP, id) or nil
            xp = addon.isInteger(xp, 1, 10000000) and xp or nil
            unlock, alreadyKnown = Reader.unlock(platform, id)
        end
        if not unlock and configured and configured.spells then
            local known
            unlock, known = Reader.staticUnlock(platform, configured.spells)
            alreadyKnown = alreadyKnown or known
        end
        if rewardReady or configured then
            reward, rewards, alternateReward, positiveRewards =
                bestReward(self, id, measureReward, step, not rewardReady)
        end
        local class = Reader.isClassQuest(platform, id, member.classID)
        local dungeon = not ready and match(id, quest.detail or Reader.area(platform, id)) or nil
        local chain, futureUnlock
        if dungeonEntry and not dungeonEntry.objective and not ready then
            chain = DungeonCatalogue.destination(dungeonEntry, activityCache.byKey)
        elseif configured and configured.goal and not unlock then
            futureUnlock = Reader.staticUnlock(platform, configured.goal)
        elseif not dungeonEntry and not dungeon and not unlock then
            chain, futureUnlock = Reader.chainTarget(platform, id, match, member, level)
        end
        if ready then
            -- Done in the expedition, still to hand in: listed apart.
            local entry = { name = quest.name, id = id, xp = xp, reward = reward }
            if dungeonEntry then
                for _, key in ipairs(dungeonEntry.dungeons) do
                    trackQuest(turnIns, activityCache.byKey[key], entry)
                end
                -- Who takes it back is inside: a reason to go there all the same.
                local place = addon.DungeonQuests.place({ id = id, stage = "ready" })
                trackQuest(byDungeon, place and activityCache.byKey[place.inside], entry)
            else
                trackQuest(turnIns, match(id, quest.detail or Reader.area(platform, id)), entry)
            end
        end
        if not ready and (dungeon or chain) then
            local entries = dungeon and not offered and byDungeon or preparation
            local entry = {
                name = quest.name,
                id = id,
                npc = quest.npc or (dungeonEntry and dungeonEntry.npc),
                map = quest.map or (dungeonEntry and dungeonEntry.map),
                source = quest.source,
                chain = chain ~= nil,
                objectives = not offered and Reader.objectives(platform, id) or nil,
                reward = dungeon and reward or nil,
            }
            if dungeonEntry then
                for _, key in ipairs(dungeonEntry.dungeons) do
                    trackQuest(entries, activityCache.byKey[key], entry)
                end
            else
                trackQuest(entries, dungeon or chain, entry)
            end
        end
        local area = quest.detail
        if offered and quest.map then
            if mapNames[quest.map] == nil then
                mapNames[quest.map] = Catalog.zoneName(platform, quest.map) or false
            end
            area = mapNames[quest.map] or nil
        end
        if not dungeonEntry and not dungeon then
            zoneQuests[#zoneQuests + 1] = {
                id = id,
                name = quest.name,
                source = quest.source,
                map = quest.map,
                area = area,
                ready = ready,
                xp = xp,
                level = quest.level or (configured and configured.level),
                trivial = quest.trivial,
                daily = quest.daily,
                meta = quest.meta,
            }
        end
        if
            (offered and not quest.progression)
            or ready
            or xp
            or reward
            or unlock
            or futureUnlock
            or chain
            or (class and not alreadyKnown)
            or dungeon
        then
            local nearby = zoneKey ~= nil and Catalog.key(area) == zoneKey
            local priority = (
                unlock and 88
                or futureUnlock and 78
                or ready and 58
                or reward and 44
                or chain and 38
                or class and 34
                or dungeon and 24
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
            local row = {
                id = id,
                name = quest.name,
                kind = "quest",
                area = area,
                source = quest.source,
                map = quest.map,
                npc = quest.npc,
                ready = ready,
                xp = xp,
                class = class,
                reward = reward,
                rewards = rewards,
                alternateReward = ready and alternateReward or nil,
                positiveRewards = not offered and rewardReady and positiveRewards or nil,
                unlock = unlock,
                futureUnlock = futureUnlock,
                dungeon = dungeon or chain,
                chain = chain ~= nil and not dungeon,
                priority = priority,
                goal = (class or unlock or futureUnlock) and "unlock" or reward and "gear" or "level",
            }
            result.quests[#result.quests + 1] = row
            if class then
                result.class[#result.class + 1] = row
            end
            if offered then
                result.offers[#result.offers + 1] = row
            end
            if rewards and next(rewards) then
                result.rewardQuests[#result.rewardQuests + 1] = row
            end
        elseif rewards and next(rewards) then
            result.rewardQuests[#result.rewardQuests + 1] = {
                id = id,
                name = quest.name,
                kind = "quest",
                area = area,
                source = quest.source,
                map = quest.map,
                npc = quest.npc,
                ready = ready,
                rewards = rewards,
                goal = "gear",
            }
        end
        step()
    end
    local character = addon.DungeonPlan.character(platform, member, level, faction)
    for _, activity in ipairs(activityCache.rows or {}) do
        local dungeonKey = activityCache.keys[activity.id]
        local plan = dungeonKey and addon.DungeonPlan.build(platform, dungeonKey, character)
        local quests = byDungeon[activity.id] or {}
        local prepare = addon.DungeonPlan.offers(plan, preparation[activity.id] or {})
        local count, best = #quests, nil
        for _, rows in ipairs({ quests, prepare }) do
            for _, quest in ipairs(rows) do
                if quest.reward and (not best or quest.reward.delta > best.reward.delta) then
                    best = quest
                end
            end
        end
        local dungeon = {
            id = activity.id,
            name = activity.name,
            kind = "dungeon",
            activity = activity,
            quests = quests,
            preparation = prepare,
            turnIn = turnIns[activity.id] or {},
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
        result.dungeons[#result.dungeons + 1] = dungeon
        step()
    end
    local function title(id)
        local name = Catalog.questName(platform, id)
        if not name then
            requestQuest(id)
        end
        return name
    end
    result.zones = addon.QuestZones.plan(platform, level, zoneID, faction, zoneQuests, function(map)
        local offers = {}
        if map ~= zoneID then
            for index, offer in ipairs(self:mapOffers(map, now) or {}) do
                if
                    not guided[offer.id]
                    and not seen[offer.id]
                    and Reader.canSuggest(platform, offer, member, level, faction)
                then
                    offers[#offers + 1] = offer
                end
                if index % 8 == 0 then
                    step()
                end
            end
        end
        return offers
    end, function(fact)
        return not guided[fact.id]
            and not DungeonCatalogue.quest(fact.id)
            and Reader.canSuggest(
                platform,
                { id = fact.id, source = "zone", zoneFact = fact },
                member,
                level,
                faction
            )
    end, title, step)
    local comparesBags
    result.collection, result.extras, comparesBags =
        addon.SpecialQuests.list(platform, member, level, faction, title)
    usesBag = usesBag or comparesBags
    step()
    self.questRequests = requests
    local function requestReagent(id)
        items[id] = true
        local last = self.reagentRequests[id]
        if api.C_Item and (not last or last <= now - 60) and not Catalog.itemName(platform, id) then
            self.reagentRequests[id] = now
            platform:read(api.C_Item.RequestLoadItemDataByID, id)
        end
    end
    for _, row in ipairs(result.professions) do
        for _, option in ipairs(row.options or {}) do
            for _, material in ipairs(option.materials) do
                requestReagent(material.id)
            end
        end
        for _, material in ipairs(row.source and row.source.materials or {}) do
            requestReagent(material[1])
        end
        if row.source and row.source.item then
            requestReagent(row.source.item)
        end
        step()
    end
    if not self.result then
        publish(result)
    end
    if not result.hasJournal or not result.hasDungeons then
        self.nextRead = math.min(self.nextRead or now + 15, now + 15)
    end
    local withLoot, builds
    for index, row in ipairs(result.dungeons) do
        if row.lootReading then
            withLoot = withLoot or { unpack(result.dungeons) }
            local completed = {}
            for key, value in pairs(row) do
                completed[key] = value
            end
            completed.loot = Loot.evaluate(DungeonCatalogue.equipment(row.dungeonKey), measure, step, true)
            completed.lootReading = nil
            local loot = completed.loot
            if loot and not loot.noEquipment then
                builds = builds or Loot.builds(upgrades, member)
                local pending
                loot.useful, pending =
                    Loot.useful(DungeonCatalogue.equipment(row.dungeonKey), upgrades, builds, measure, step)
                loot.build, loot.pending = Loot.caption(builds), loot.pending or pending or nil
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
            withLoot[index] = completed
        end
    end
    if withLoot then
        local completed = {}
        for key, value in pairs(result) do
            completed[key] = value
        end
        completed.dungeons = withLoot
        publish(completed)
    elseif self.result ~= result then
        publish(result)
    end
    -- Finish the existing cooperative job, including pending data requests.
    -- Never publish across revisions; schedule one ordinary deferred rescan.
    if not current() then
        self:invalidate()
    end
end

function Service:publish(result)
    result.all = {}
    for _, rows in ipairs({ result.quests, result.dungeons, result.zones, result.professions }) do
        table.sort(rows, better)
        for _, row in ipairs(rows) do
            result.all[#result.all + 1] = row
        end
    end
    table.sort(result.all, better)
    result.overview = {}
    for _, row in ipairs(result.all) do
        if row.kind ~= "quest" or (not row.ready and (row.goal == "unlock" or row.reward)) then
            result.overview[#result.overview + 1] = row
        end
    end
    for index, row in ipairs(result.overview) do
        if row.goal == "profession" then
            if index > 2 then
                table.remove(result.overview, index)
                table.insert(result.overview, 2, row)
            end
            break
        end
    end
    table.sort(result.offers, better)
    table.sort(result.class, better)
    self.result = result
end

function Service:currentRecommendation(snapshot, target)
    if
        not snapshot
        or self.result ~= snapshot
        or self.publishedRecommendationRevision ~= (self.recommendationRevision or 0)
        or self.owner ~= self.core.character
        or self.level ~= self.core.groups:level()
    then
        return false
    end
    for _, row in ipairs(snapshot.all or {}) do
        if row == target and row.id ~= nil then
            return true
        end
    end
    return false
end

function Service:snapshot()
    local core, now = self.core, self.core.platform:time()
    if not now or not core:ready() then
        return nil, false
    end
    local guid = core.character
    local member = guid and core.roster.members[guid]
    local level = core.groups:level()
    if not member or not addon.SignalModel.level(level) then
        return nil, false
    end
    if self.owner ~= guid or self.level ~= level then
        local npc, followUp = self.npc, self.followUp
        -- A level-up keeps the last recommendations on screen while the new
        -- scan runs (they are replaced in place), instead of the skeleton.
        local previous = self.owner == guid and self.result or nil
        self:reset()
        if npc and npc.owner == guid then
            self.npc = npc
        end
        if followUp and followUp.owner == guid then
            self.followUp = followUp
        end
        self.owner, self.level = guid, level
        if previous then
            self.result, self.nextRead = previous, now
        end
    end
    if self.npc and now >= self.npc.expires then
        self.npc = nil
        self:invalidate()
    end
    if self.followUp and now >= self.followUp.expires then
        self.followUp = nil
        self:invalidate()
    end
    if not self.job and not self.nextRead and self.publishedRevision ~= nil then
        local upgrades = core.upgrades
        if
            self.publishedRevision ~= (upgrades.personalRevision or 0)
            or self.publishedProfile ~= upgrades.chosenProfile
            or (self.publishedBagRevision ~= nil and self.publishedBagRevision ~= upgrades:wornBagRevision())
        then
            self:invalidate()
        end
    end
    if self.bagsMoved and not self.job and self.carried then
        self.bagsMoved = nil
        if not sameCounts(self.carried, carried(core.platform, self:professionCaptures())) then
            self:invalidate()
        end
    end
    if not self.job and (not self.result and not self.nextRead or self.nextRead and now >= self.nextRead) then
        self.nextRead = nil
        self.job = coroutine.create(function()
            self:scan(member, level, now)
        end)
    end
    self:continueScan(now)
    return self.result, self.job ~= nil
end

function Service:continueScan(now)
    if self.job and (not self.lastStep or now >= self.lastStep + 0.1) then
        self.lastStep = now
        local ok, issue = coroutine.resume(self.job)
        if not ok or coroutine.status(self.job) == "dead" then
            self.job = nil
            if not ok then
                self.nextRead = now + 15
                if addon.DebugLog then
                    addon.DebugLog.capture(issue, true)
                end
            end
        end
    end
end
