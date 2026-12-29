local addon, World, equal, test = ...

local function activity(name, low, high)
    return {
        categoryID = 2,
        shortName = name,
        minLevel = low,
        minLevelSuggestion = low,
        maxLevelSuggestion = high,
    }
end

test("suggestions rank unlocks, turn-ins, compatible rewards and in-range dungeon quests", function()
    local world = World.new()
    local player = world:player("Scout", 1)
    player.classID, player.level = 11, 24
    local core = world:connect(player)
    local api = core.platform.api
    api.UnitLevel = function()
        return player.level
    end
    api.UnitXPMax = function()
        return 10000
    end
    api.GetQuestLogRewardXP = function(id)
        return id == 10 and 800 or 0
    end
    local journal = {
        { title = "Caverne", isHeader = true },
        { title = "Missione da consegnare", questID = 10 },
        { title = "Missione interna", questID = 11 },
        { title = "Mulgore", isHeader = true },
        { title = "Missione di classe", questID = 12 },
        { title = "Magia già nota", questID = 13 },
        { title = "Passo della catena", questID = 14 },
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #journal
        end,
        GetInfo = function(index)
            return journal[index]
        end,
        IsOnQuest = function(id)
            return id >= 10 and id <= 14
        end,
        IsQuestFlaggedCompleted = function()
            return false
        end,
        ReadyForTurnIn = function(id)
            return id == 10
        end,
    }
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 31, 32, 33 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function(id)
            return ({
                [31] = activity("Caverne", 21, 29),
                [32] = activity("Abissi", 23, 28),
                [33] = activity("Torre", 40, 50),
            })[id]
        end,
    }
    api.C_Map = {
        GetBestMapForUnit = function()
            return 7
        end,
        GetMapInfo = function(map)
            return map == 71 and { name = "Caverne", mapType = 4 } or { name = "Mulgore", mapType = 3 }
        end,
    }
    api.GetQuestUiMapID = function(id)
        return id == 20 and 71 or 7
    end
    api.Enum.UIMapType, api.Enum.SpellBookSpellBank = { Dungeon = 4, Zone = 3 }, { Player = 0 }
    api.Enum.QuestCompleteSpellType = { Ability = 1, Spell = 2, Aura = 3 }
    api.C_QuestInfoSystem = {
        GetQuestRewardSpells = function(id)
            return id == 12 and { 97 } or id == 13 and { 98 } or {}
        end,
        GetQuestRewardSpellInfo = function()
            return { name = "Forma felina", type = 1 }
        end,
    }
    api.C_SpellBook = {
        IsSpellInSpellBook = function(spell)
            return spell == 98
        end,
    }
    api.LibQuestieDB = {
        Quest = {
            requiredClasses = function(id)
                return (id == 12 or id == 13) and 1024 or 0
            end,
            nextQuestInChain = function(id)
                return id == 14 and 20 or nil
            end,
        },
    }
    api.GetNumQuestLogChoices = function(id)
        return id == 11 and 2 or 0
    end
    api.GetQuestLogChoiceInfo = function(index)
        return nil, nil, nil, nil, index == 1, index == 1 and 201 or 202
    end
    world:step(2)
    core.upgrades.loadout = function(_, member)
        equal(member.guid, player.guid)
        return {}
    end
    local questComparison = {
        contractVersion = 1,
        comparisonMetric = "score",
        deltaRaw = 9,
        delta = 9,
        partial = true,
        item = { id = 201, name = "Arma utile" },
    }
    core.upgrades.measure = function(_, id)
        if id == 201 then
            return questComparison, nil, questComparison.item
        end
    end
    local function read()
        for _ = 1, 25 do
            world:step(0.5)
            local snapshot, loading = core.activities:snapshot()
            if snapshot and not loading then
                return snapshot
            end
        end
    end
    local result = assert(read())
    equal(#result.quests, 4)
    equal(result.quests[1].id, 12)
    equal(result.quests[1].class, true)
    equal(result.quests[1].unlock, "Forma felina")
    equal(result.quests[2].id, 10)
    equal(result.quests[2].ready, true)
    equal(result.quests[2].xp, 800)
    equal(result.quests[3].reward.name, "Arma utile")
    equal(result.quests[3].reward.choice, true)
    equal(result.quests[3].reward.comparisonResult, questComparison)
    equal(result.quests[4].chain, true)
    equal(result.quests[4].dungeon.name, "Caverne")
    equal(#result.dungeons, 2)
    equal(result.dungeons[1].name, "Caverne")
    equal(#result.dungeons[1].quests, 1)
    equal(result.dungeons[1].quests[1].name, "Missione interna")
    equal(#result.dungeons[1].turnIn, 1)
    equal(result.dungeons[1].turnIn[1].id, 10)

    -- The objectives of a quest still to do, then the same quest once done:
    -- it moves to the quests to hand in of its expedition.
    local done, wasReady = false, api.C_QuestLog.ReadyForTurnIn
    api.C_QuestLog.GetQuestObjectives = function(id)
        return id == 11
                and {
                    { text = "4/10 Frammento", finished = false, numFulfilled = 4, numRequired = 10 },
                    { text = "Parla con Celebras", finished = true },
                    { text = 7 },
                }
            or nil
    end
    api.C_QuestLog.ReadyForTurnIn = function(id)
        return done and id == 11 or wasReady(id)
    end
    core.activities:invalidate()
    world:step(2)
    result = assert(read())
    local objectives = result.dungeons[1].quests[1].objectives
    equal(#objectives, 2)
    equal(objectives[1].have, 4)
    equal(objectives[1].need, 10)
    equal(objectives[1].done, false)
    equal(objectives[2].done, true)
    equal(objectives[2].need, nil)
    done = true
    core.activities:invalidate()
    world:step(2)
    result = assert(read())
    local cave
    for _, row in ipairs(result.dungeons) do
        cave = row.name == "Caverne" and row or cave
    end
    equal(#cave.quests, 0)
    equal(#cave.turnIn, 2)
    equal(cave.turnIn[2].id, 11)
    api.C_QuestLog.ReadyForTurnIn, api.C_QuestLog.GetQuestObjectives = wasReady, nil
    core.activities:invalidate()
    world:step(2)
    assert(read())

    local count, choice = api.GetNumQuestLogChoices, api.GetQuestLogChoiceInfo
    local onQuest, ready = api.C_QuestLog.IsOnQuest, api.C_QuestLog.ReadyForTurnIn
    local comparison = core.upgrades.measure
    local primary = { id = 99302, name = "Fixture primary quest reward", delta = 20 }
    local choker = { id = 279859, name = "Indoctrinated Choker", delta = 5 }
    journal[#journal + 1] = { title = "Tome of Twilight", questID = 94972 }
    api.C_QuestLog.IsOnQuest = function(id)
        return id == 94972 or onQuest(id)
    end
    api.C_QuestLog.ReadyForTurnIn = function(id)
        return id == 94972 or ready(id)
    end
    api.GetNumQuestLogChoices = function(id)
        return id == 94972 and 2 or count(id)
    end
    api.GetQuestLogChoiceInfo = function(index, id)
        if id == 94972 then
            return nil, nil, nil, nil, true, index == 1 and primary.id or choker.id
        end
        return choice(index, id)
    end
    core.upgrades.measure = function(self, id, ...)
        local item = id == choker.id and choker or id == primary.id and primary
        if item then
            return {
                contractVersion = 1,
                comparisonMetric = "score",
                dataConfidence = "observed",
                slot = "NeckSlot",
                delta = item.delta,
                item = item,
            },
                nil,
                item
        end
        return comparison(self, id, ...)
    end
    core.activities:invalidate()
    world:step(2)
    result = assert(read())
    local twilight
    for _, row in ipairs(result.quests) do
        if row.id == 94972 then
            twilight = row
        end
    end
    assert(twilight and twilight.ready)
    equal(twilight.reward.id, primary.id)
    equal(twilight.alternateReward.id, choker.id)
    equal(twilight.alternateReward.comparisonResult.item, choker)

    journal[#journal] = nil
    api.C_QuestLog.IsOnQuest, api.C_QuestLog.ReadyForTurnIn = onQuest, ready
    api.GetNumQuestLogChoices, api.GetQuestLogChoiceInfo, core.upgrades.measure = count, choice, comparison
    player.level = 45
    result = assert(read())
    equal(#result.dungeons, 1)
    equal(result.dungeons[1].name, "Torre")
end)

test("standalone dungeon loot ranks usable upgrades and refreshes when item data arrives", function()
    local world = World.new()
    local player = world:player("Scout", 1)
    player.level = 37
    local core = world:connect(player)
    local api = core.platform.api
    local drowned = activity("Città sommersa", 35, 42)
    local classic = activity("Caverne dei Lamenti", 17, 26)
    classic.mapID = 43
    api.UnitLevel = function()
        return player.level
    end
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 31, 32, 33 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function(id)
            return ({ classic, drowned, activity("Altra spedizione", 36, 39) })[id - 30]
        end,
    }
    api.C_Map = {
        GetAreaInfo = function(id)
            return id == 16550 and "Città sommersa" or nil
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return 0
        end,
        GetInfo = function() end,
        IsOnQuest = function()
            return false
        end,
    }
    world:step(2)
    local calls = {}
    local cached = false
    local choices = {
        [274598] = {
            contractVersion = 1,
            comparisonMetric = "score",
            slot = "MainHandSlot",
            delta = 9,
            deltaRaw = 9,
            item = { id = 274598, name = "Oggetto 274598" },
        },
        [274603] = { slot = "MainHandSlot", delta = 8 },
        [274599] = { slot = "WristSlot", delta = 4 },
        [274600] = { slot = "WristSlot", delta = -2 },
        [286658] = { slot = "WaistSlot", delta = 15, partial = true },
    }
    core.upgrades.loadout = function()
        return {}
    end
    core.upgrades.measure = function(_, id)
        calls[id] = (calls[id] or 0) + 1
        if id == 286658 and not cached then
            return nil, "upgradeLoading"
        end
        if choices[id] then
            return choices[id], nil, { name = "Oggetto " .. id }
        end
        return nil, "upgradeIneligible", { name = "Oggetto " .. id }
    end
    local function read()
        for _ = 1, 25 do
            world:step(0.5)
            local result, loading = core.activities:snapshot()
            if result and not loading then
                return result
            end
        end
    end
    local result = assert(read())
    equal(#result.dungeons, 2)
    equal(result.dungeons[1].id, 32)
    equal(result.dungeons[2].loot, nil)
    local loot = result.dungeons[1].loot
    equal(loot.pending, true)
    equal(#loot.upgrades, 2)
    equal(loot.upgrades[1].id, 274598)
    equal(loot.upgrades[1].comparisonResult, choices[274598])
    equal(loot.upgrades[2].id, 274599)
    local measured = 0
    for _, count in pairs(calls) do
        equal(count, 1)
        measured = measured + 1
    end
    equal(measured, #addon.DungeonCatalogue.equipment("drownedCity"))

    cached = true
    core.activities:itemChanged(286658)
    equal(core.activities.items[286658], nil)
    local due = core.activities.nextRead
    core.activities:itemChanged(286658)
    core.activities:itemChanged(999999)
    equal(core.activities.nextRead, due)
    world:step(1)
    result = assert(read())
    loot = result.dungeons[1].loot
    equal(loot.pending, nil)
    equal(#loot.upgrades, 3)
    equal(loot.upgrades[1].name, "Oggetto 286658")
    equal(loot.upgrades[1].partial, true)
    world:step(90)
    local reopened, loading = core.activities:snapshot()
    equal(reopened, result)
    equal(loading, false)

    -- Exercise the real loot coroutine, including its second publish boundary.
    -- Force a deterministic timer yield after native-style measurements begin.
    local service = core.upgrades
    local originalMeasure = service.measure
    local timer, measuredInJob, capacity = 0, 0, false
    local offset, revisions = 0, {}
    service.measure = function(self, id, loadout)
        timer, measuredInJob = timer + 3, measuredInJob + 1
        revisions[self.personalRevision or 0] = true
        local comparison, problem, candidate = originalMeasure(self, id, loadout)
        if comparison then
            local canonical = {}
            for key, value in pairs(comparison) do
                canonical[key] = value
            end
            canonical.contractVersion = 1
            canonical.comparisonMetric = capacity and id == 286658 and "capacity" or "score"
            canonical.metric = canonical.comparisonMetric
            canonical.delta = canonical.delta + offset
            canonical.deltaRaw = canonical.delta
            canonical.item = canonical.item or { id = id, name = candidate.name }
            self:stampPersonalResult(canonical, { own = true })
            return canonical, problem, candidate
        end
        return comparison, problem, candidate
    end
    local activities = core.activities
    local function replacement(old)
        api.debugprofilestop = nil
        for _ = 1, 100 do
            world:step(0.5)
            local nextResult, busy = activities:snapshot()
            if nextResult and nextResult ~= old and not busy then
                return nextResult
            end
        end
        error("deferred replacement did not finish")
    end
    local function startLootScan(old)
        timer, measuredInJob, revisions = 0, 0, {}
        api.debugprofilestop = function()
            return timer
        end
        activities:invalidate()
        world:step(1)
        local previous, running = activities:snapshot()
        equal(previous, old)
        assert(running and activities.job)
        for _ = 1, 100 do
            if measuredInJob > 0 then
                break
            end
            world:step(0.5)
        end
        assert(measuredInJob > 0 and activities.job)
        equal(coroutine.status(activities.job), "suspended")
        equal(activities.result, old)
        return activities.job
    end
    local function finishJob(job, old, rejected)
        for _ = 1, 100 do
            if not activities.job then
                break
            end
            equal(activities.job, job)
            world:step(0.5)
            if rejected then
                equal(activities.result, old)
            end
        end
        equal(activities.job, nil)
        if rejected then
            equal(activities.result, old)
            assert(activities.nextRead)
        else
            assert(activities.result ~= old)
        end
        return activities.result
    end
    activities:invalidate()
    result = replacement(result)
    local oldScore = result.dungeons[1].loot.upgrades[1].comparisonResult
    assert(service:currentPersonalResult(oldScore))
    local job = startLootScan(result)
    local oldRevision = service.personalRevision or 0
    assert(revisions[oldRevision])
    service:dirty(true)
    offset = 2
    assert(not service:currentPersonalResult(oldScore))
    finishJob(job, result, true)
    assert(revisions[oldRevision + 1])
    result = replacement(result)
    local newScore = result.dungeons[1].loot.upgrades[1].comparisonResult
    assert(service:currentPersonalResult(newScore))
    equal(newScore.deltaRaw, oldScore.deltaRaw + 2)

    -- An ordinary bag signal does not retire score-only scans or evidence.
    job = startLootScan(result)
    service:bagChanged()
    assert(service:currentPersonalResult(newScore))
    result = finishJob(job, result, false)
    equal(activities.nextRead, nil)

    -- A capacity dependency, even if discovered later in the same scan, does
    -- require the captured bag revision to match at the publish boundary.
    capacity = true
    activities:invalidate()
    result = replacement(result)
    local oldCapacity = result.dungeons[1].loot.upgrades[1].comparisonResult
    local unaffected = result.dungeons[1].loot.upgrades[2].comparisonResult
    equal(oldCapacity.comparisonMetric, "capacity")
    equal(unaffected.comparisonMetric, "score")
    job = startLootScan(result)
    service:bagChanged()
    assert(not service:currentPersonalResult(oldCapacity))
    assert(service:currentPersonalResult(unaffected))
    finishJob(job, result, true)
    result = replacement(result)
    assert(service:currentPersonalResult(result.dungeons[1].loot.upgrades[1].comparisonResult))

    -- Simulate an owner transition before the session reset, without ticking
    -- unrelated services against the deliberately mismatched identity.
    job = startLootScan(result)
    local owner = core.character
    core.character = "other-owner-fixture"
    for _ = 1, 100 do
        if not activities.job then
            break
        end
        equal(activities.job, job)
        world.now = world.now + 0.5
        activities:continueScan(core.platform:time())
        equal(activities.result, result)
    end
    equal(activities.job, nil)
    assert(activities.nextRead)
    core.character = owner
    result = replacement(result)
    assert(service:currentPersonalResult(result.dungeons[1].loot.upgrades[1].comparisonResult))

    local catalogue = addon.DungeonCatalogue
    local keys = catalogue.forActivities(core.platform, {
        { id = 31, name = "Nome locale", mapID = 43 },
        { id = 32, name = "The Drowned City" },
        { id = 33, name = "The Drowned City outskirts" },
    })
    equal(#catalogue.sources(keys[31], 6447), 1)
    equal(catalogue.sources(keys[31], 6447)[1].id, 3653)
    equal(catalogue.sources(keys[32], 274598)[1].id, 258905)
    equal(keys[33], nil)
    local downs =
        catalogue.forActivities(core.platform, { { id = 42, name = "Razorfen Downs", mapID = 129 } })
    equal(downs[42], "razorfenDowns")
    local drops = {}
    for _, id in ipairs(catalogue.drops(downs[42])) do
        equal(drops[id], nil)
        drops[id] = true
    end
    equal(drops[274385], true)
    equal(drops[10776], true)
end)

-- A Horde character at level 30 with four bags, a leather recipe read and a
-- scan that yields often. `scans` counts how many started.
local function looter()
    local world = World.new()
    local player = world:player("Looter", 1)
    player.classID, player.raceID, player.level = 1, 2, 30
    local core = world:connect(player)
    local api = core.platform.api
    local state = { bags = { 6, 8, 10, 10 }, stock = {}, done = {}, scans = 0, clock = 0 }
    api.UnitLevel = function()
        return player.level
    end
    api.UnitFactionGroup = function()
        return "Horde"
    end
    api.Enum.BagIndex = { Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    api.C_Container = {
        ContainerIDToInventoryID = function(bag)
            return bag + 19
        end,
        GetContainerNumSlots = function(bag)
            return state.bags[bag]
        end,
        GetContainerNumFreeSlots = function()
            return 0, 0
        end,
    }
    local worn = api.GetInventoryItemID
    api.GetInventoryItemID = function(unit, slot)
        return state.bags[slot - 19] and 800 + slot or worn and worn(unit, slot)
    end
    api.C_Item = {
        GetItemCount = function(id)
            return state.stock[id] or 0
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return 0
        end,
        GetInfo = function() end,
        IsOnQuest = function()
            return false
        end,
        IsQuestFlaggedCompleted = function(id)
            return state.done[id] == true
        end,
    }
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 32 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function()
            return activity("Abissi", 25, 35)
        end,
    }
    api.debugprofilestop = function()
        state.clock = state.clock + 3
        return state.clock
    end
    world:step(2)
    local activities = core.activities
    activities.professionOwner = core.character
    activities.professionRecipes = {
        [165] = {
            rank = 150,
            maximum = 225,
            recipes = {
                {
                    id = 31,
                    difficulty = 0,
                    materials = { { quantity = 4, options = { { id = 4234 } } } },
                },
            },
        },
    }
    activities.scan = function(...)
        state.scans = state.scans + 1
        return addon.Activities.scan(...)
    end
    function state.loot()
        core.upgrades:bagChanged()
        activities:bagChanged()
    end
    -- Half seconds with a page open; `each` runs before every look.
    function state.watch(seconds, each)
        for _ = 1, seconds * 2 do
            world:step(0.5)
            if each then
                each()
            end
            state.result, state.loading = activities:snapshot()
        end
    end
    state.watch(60)
    assert(state.result and not state.loading)
    assert(activities.publishedBagRevision, "a bag quest compares the bags worn")
    return activities, state
end

test("a loot restarts the advice only when it changes something the advice counts", function()
    local activities, state = looter()
    local result, scans = state.result, state.scans
    state.watch(60, state.loot)
    equal(state.scans, scans)
    equal(state.result, result)
    -- One more leather, a special reward obtained, another bag on.
    state.stock[4234] = 3
    state.loot()
    state.watch(30)
    equal(state.scans, scans + 1)
    assert(state.result ~= result)
    state.stock[211527] = 1
    state.loot()
    state.watch(30)
    equal(state.scans, scans + 2)
    state.bags[1] = 16
    state.loot()
    state.watch(30)
    equal(state.scans, scans + 3)
    equal(state.loading, false)
    assert(activities.nextRead == nil)
end)

test("new advice arrives while the character keeps looting", function()
    local activities, state = looter()
    local result, scans = state.result, state.scans
    activities:invalidate()
    state.watch(60, state.loot)
    equal(state.scans, scans + 1)
    assert(state.result ~= result and not state.loading)
    -- Each loot changes the count of a material: what was read is still shown,
    -- and read again afterwards.
    result, scans = state.result, state.scans
    state.watch(60, function()
        state.stock[4234] = (state.stock[4234] or 0) + 1
        state.loot()
    end)
    assert(state.result ~= result)
    assert(state.scans > scans)
end)

test("a scan of the advice gives the frame back after the comparison that spends it", function()
    local activities, state = looter()
    local upgrades, api = activities.core.upgrades, activities.core.platform.api
    local clock, compared, most = 0, 0, 0
    function api.debugprofilestop()
        return clock
    end
    function api.C_LFGList.GetActivityInfoTable()
        local row = activity("Abissi", 25, 35)
        row.mapID = 2970 -- its known equipment is compared piece by piece
        return row
    end
    local measure, continue = upgrades.measure, activities.continueScan
    function upgrades.measure(...)
        clock, compared = clock + 2, compared + 1
        return measure(...)
    end
    function activities.continueScan(...)
        compared = 0
        continue(...)
        most = math.max(most, compared)
    end
    activities:reset()
    state.watch(60)
    assert(state.result.dungeons[1].loot and not state.loading)
    equal(most, 2)
end)

test("the built-in catalogue connects eligible dungeon quests and rewards without external addons", function()
    local world = World.new()
    local player = world:player("Scout", 1)
    player.classID, player.level = 8, 37
    local core = world:connect(player)
    local api = core.platform.api
    local faction, completed, active = "Horde", { [629] = true }, {}
    local function wing(name)
        local row = activity(name, 30, 42)
        row.mapID = 189
        return row
    end
    local entries = {
        activity("Local Drowned label", 35, 42),
        wing("Scarlet Graveyard"),
        wing("Scarlet Library"),
        wing("Scarlet Armory"),
        wing("Scarlet Cathedral"),
        wing("Scarlet Monastery"),
    }
    entries[1].mapID = 2970
    api.UnitLevel = function()
        return player.level
    end
    api.UnitFactionGroup = function()
        return faction
    end
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 31, 32, 33, 34, 35, 36 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function(id)
            return entries[id - 30]
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #active
        end,
        GetInfo = function(index)
            return { questID = active[index], title = "Quest in journal" }
        end,
        GetTitleForQuestID = function(id)
            return id == 95791 and "Il capitano" or nil
        end,
        IsOnQuest = function(id)
            for _, current in ipairs(active) do
                if current == id then
                    return true
                end
            end
            return false
        end,
        IsQuestFlaggedCompleted = function(id)
            return completed[id] == true
        end,
    }
    api.HaveQuestRewardData = function()
        return false
    end
    world:step(2)
    core.upgrades.loadout = function()
        return {}
    end
    core.upgrades.measure = function(_, id)
        if id == 279883 or id == 7710 or id == 7682 then
            return { slot = "MainHandSlot", delta = 9 }, nil, { name = "Fixture gear " .. id }
        end
    end
    local function byID(rows)
        local lookup = {}
        for _, row in ipairs(rows) do
            lookup[row.id] = row
        end
        return lookup
    end
    local function read()
        core.activities:invalidate()
        world:step(1)
        for _ = 1, 120 do
            world:step(0.5)
            local result, loading = core.activities:snapshot()
            if result and not loading then
                return byID(result.dungeons), byID(result.offers), result
            end
        end
        error("catalogue scan did not finish")
    end
    equal(addon.ActivityReader.rewards(core.platform, 95791, "choice", true)[1], 279883)
    local dungeons, offers, snapshot = read()
    equal(api.LibQuestieDB, nil)
    equal(offers[95791].name, "Il capitano")
    equal(offers[95791].npc, "Krazek")
    equal(offers[95791].map, 1434)
    equal(offers[95791].reward.id, 279883)
    equal(offers[95791].reward.choice, true)
    equal(offers[95748].dungeon.id, 31)
    equal(offers[95748].chain, true)
    equal(offers[95770], nil)
    equal(offers[95776], nil)
    equal(offers[1951], nil)
    equal(dungeons[31].reward.id, 279883)
    equal(dungeons[31].rewardQuest, "Il capitano")
    equal(dungeons[32].loot.upgrades[1].id, 7682)
    equal(dungeons[33].loot.upgrades[1].id, 7710)
    equal(dungeons[34].loot.upgrades[1], nil)
    equal(dungeons[36].loot, nil)
    local _, gear = addon.UpgradeSuggestions.merge({}, snapshot, {})
    assert(byID(gear)[279883])

    completed[95748], completed[1950] = true, true
    offers = select(2, read())
    equal(offers[95748], nil)
    equal(offers[95770].dungeon.id, 31)
    equal(offers[1951].dungeon.id, 33)
    equal(offers[1951].class, true)
    active = { 1048, 1951, 95770 }
    dungeons, offers = read()
    equal(offers[1048], nil)
    local signal = addon.SignalReader
    local platform = core.platform
    local quests = signal.dungeonQuests(platform, assert(signal.activity(platform, 33)))
    equal(#quests, 2)
    equal(quests[1], 1048)
    equal(quests[2], 1951)
    equal(#signal.dungeonQuests(platform, assert(signal.activity(platform, 32))), 0)
    equal(#dungeons[33].quests, 2)
    equal(#dungeons[32].quests, 0)
    equal(select(2, signal.helpQuest(platform, 1048, 37)), 33)

    active = {}
    completed[95770] = true
    offers = select(2, read())
    equal(offers[95776], nil)
    completed[95773] = true
    offers = select(2, read())
    equal(offers[95776].dungeon.id, 31)
    equal(offers[1048].dungeon.id, 33)
    faction = "Alliance"
    offers = select(2, read())
    equal(offers[95776], nil)
    equal(offers[1048], nil)
end)

test("a quest that only asks to reach who takes it back is ready, inside a dungeon or out", function()
    local world = World.new()
    local player = world:player("Scout", 1)
    player.classID, player.raceID, player.level = 1, 2, 22
    local core = world:connect(player)
    local api = core.platform.api
    api.UnitLevel = function()
        return player.level
    end
    api.UnitFactionGroup = function()
        return "Horde"
    end
    local journal = {
        { title = "Silverpine Forest", isHeader = true },
        { title = "Deathstalkers in Shadowfang", questID = 1098 },
        { title = "Ashenvale", isHeader = true },
        { title = "Trouble in the Deeps", questID = 6562 },
        { title = "Amongst the Ruins", questID = 6921 },
    }
    local objectives = { [1098] = {}, [6562] = {}, [6921] = { { text = "Fathom Core: 0/1" } } }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #journal
        end,
        GetInfo = function(index)
            return journal[index]
        end,
        IsOnQuest = function(id)
            return objectives[id] ~= nil
        end,
        IsQuestFlaggedCompleted = function()
            return false
        end,
        ReadyForTurnIn = function()
            return false
        end,
        GetQuestObjectives = function(id)
            return objectives[id]
        end,
    }
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 31, 32 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function(id)
            return id == 31 and activity("Shadowfang Keep", 18, 25) or activity("Blackfathom Deeps", 20, 27)
        end,
    }
    world:step(2)
    local result, loading
    for _ = 1, 60 do
        world:step(0.5)
        result, loading = core.activities:snapshot()
        if result and not loading then
            break
        end
    end
    local quests, dungeons = {}, {}
    for _, row in ipairs(result.quests) do
        quests[row.id] = row
    end
    for _, row in ipairs(result.dungeons) do
        dungeons[row.dungeonKey] = row
    end
    equal(quests[1098].ready, true)
    equal(quests[6562].ready, true)
    equal(quests[6921].ready, false)
    -- Deathstalker Vincent waits inside Shadowfang Keep: still a reason to go.
    local keep, deeps = dungeons.shadowfangKeep, dungeons.blackfathomDeeps
    equal(#keep.quests, 1)
    equal(keep.quests[1].id, 1098)
    equal(#keep.plan.deliver, 1)
    equal(#keep.plan.inside, 0)
    -- Handed in at Zoram'gar: nothing to do for it in the dungeon.
    equal(#deeps.quests, 1)
    equal(deeps.quests[1].id, 6921)
    for _, quest in ipairs(deeps.preparation) do
        assert(quest.id ~= 6562)
    end
    equal(#deeps.turnIn, 1)
    equal(deeps.turnIn[1].id, 6562)
end)

test("the dungeon journal resolves named sources and prerequisite destinations", function()
    local catalogue = addon.DungeonCatalogue
    local source = catalogue.sources("razorfenDowns", 274385)[1]
    equal(source.id, 8567)
    equal(source.kind, "boss")
    equal(catalogue.sourceName(source), "Glutton")
    equal(catalogue.sourceName(catalogue.sources("razorfenDowns", 10776)[1]), "Tuten'kash")
    local tribute
    for _, group in ipairs(catalogue.lootGroups("direMaulNorth").groups) do
        if group.id == 179564 then
            tribute = group
        end
    end
    equal(assert(tribute).kind, "container")
    equal(catalogue.sourceName(tribute), "Gordok Tribute")
    equal(catalogue.quest(3341).npc, "Andrew Brownell")
    equal(catalogue.quest(3341).faction, "Horde")
    equal(catalogue.quest(95786), nil)
end)

test("available activities distinguish map evidence, NPC offers and dungeon preparation", function()
    local world = World.new()
    local player = world:player("Scout", 1)
    player.classID, player.level = 11, 24
    local core = world:connect(player)
    local api = core.platform.api
    api.UnitLevel = function()
        return player.level
    end
    api.C_Map = {
        GetBestMapForUnit = function()
            return 7
        end,
        GetMapInfo = function()
            return { name = "Mulgore", mapType = 3 }
        end,
        GetAreaInfo = function(id)
            return id == 500 and "Caverne" or nil
        end,
    }
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 31 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function()
            return activity("Caverne", 21, 29)
        end,
    }
    local active = {}
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return active[5] and 1 or 0
        end,
        GetInfo = function()
            return { questID = 5, title = "Missione attiva" }
        end,
        IsOnQuest = function(id)
            return active[id] == true
        end,
        IsQuestFlaggedCompleted = function(id)
            return id == 3 or id == 80
        end,
    }
    local function marker(id)
        return {
            questID = id,
            questName = "Missione " .. id,
            isQuestStart = true,
            isHidden = false,
            inProgress = false,
        }
    end
    local requests = 0
    api.C_QuestLine = {
        RequestQuestLinesForMap = function(zone)
            equal(zone, 7)
            requests = requests + 1
        end,
        GetAvailableQuestLines = function()
            return {
                marker(1),
                marker(2),
                marker(3),
                marker(4),
                marker(5),
                marker(6),
                marker(7),
                {
                    questID = 8,
                    questName = "Nascosta",
                    isQuestStart = true,
                    isHidden = true,
                    inProgress = false,
                },
            }
        end,
    }
    api.C_GossipInfo = {
        GetAvailableQuests = function()
            return { { questID = 1, title = "Offerta dalle Caverne" } }
        end,
    }
    api.LibQuestieDB = {
        Quest = {
            requiredLevel = function(id)
                return id == 2 and 40 or 20
            end,
            requiredClasses = function(id)
                return id == 4 and 1 or 0
            end,
            preQuestGroup = function(id)
                return id == 6 and { 81 } or {}
            end,
            preQuestSingle = function(id)
                return id == 7 and { 81, 80 } or {}
            end,
            zoneOrSort = function(id)
                return id == 1 and 500 or nil
            end,
            nextQuestInChain = function(id)
                return id == 80 and 9 or nil
            end,
            name = function(id)
                return id == 9 and "Tappa successiva" or nil
            end,
        },
    }
    local function read()
        for _ = 1, 25 do
            world:step(0.5)
            local snapshot, loading = core.activities:snapshot()
            if snapshot and not loading then
                return snapshot
            end
        end
    end
    world:step(2)
    core.activities:observeNpc()
    local result = assert(read())
    equal(result.hasOffers, true)
    equal(#result.offers, 3)
    equal(result.offers[1].source, "npc")
    equal(result.offers[1].name, "Offerta dalle Caverne")
    equal(result.offers[1].dungeon.name, "Caverne")
    equal(#result.dungeons[1].quests, 0)
    equal(#result.dungeons[1].preparation, 1)
    equal(requests, 1)

    active[5] = true
    core.activities:invalidate()
    world:step(2)
    result = assert(read())
    equal(#result.offers, 2)
    equal(requests, 1)
    core.activities:turnedIn(80)
    world:step(2)
    result = assert(read())
    equal(#result.offers, 3)
    local continuation
    for _, offer in ipairs(result.offers) do
        if offer.id == 9 then
            continuation = offer
        end
    end
    equal(assert(continuation).source, "chain")
end)

test(
    "the Forever quest catalogue detects each class and recommends verified spell and bag rewards",
    function()
        local world = World.new()
        local player = world:player("Scout", 1)
        player.classID, player.raceID, player.level = 1, 2, 16
        local core = world:connect(player)
        local api, reader = core.platform.api, addon.ActivityReader
        api.UnitFactionGroup = function()
            return "Horde"
        end
        local alreadyKnown = false
        api.Enum.SpellBookSpellBank = { Player = 0 }
        api.C_SpellBook = {
            IsSpellInSpellBook = function()
                return alreadyKnown
            end,
        }
        api.C_Spell = {
            GetSpellName = function(id)
                return id == 71 and "Posizione difensiva" or nil
            end,
        }
        api.C_QuestLog = {
            GetNumQuestLogEntries = function()
                return 0
            end,
            IsOnQuest = function()
                return false
            end,
            IsQuestFlaggedCompleted = function(id)
                return id ~= 1498 and id ~= 791 and id ~= 1819
            end,
        }
        api.HaveQuestRewardData = function()
            return false
        end
        world:step(2)
        local classCount = 0
        for class, ids in pairs(addon.QuestData.classes) do
            assert(#ids >= 30)
            equal(reader.isClassQuest(core.platform, ids[1], class), true)
            equal(reader.isClassQuest(core.platform, ids[1], 13), false)
            classCount = classCount + 1
        end
        equal(classCount, 9)
        core.upgrades.loadout = function()
            return {}
        end
        core.upgrades.measure = function(_, id)
            if id == 11845 then
                return { delta = 2, metric = "capacity", slot = "Bag0Slot" }, nil, { name = "Sacca" }
            end
        end

        local function read()
            for _ = 1, 36 do
                world:step(0.5)
                local result, loading = core.activities:snapshot()
                if result and not loading then
                    return result
                end
            end
            error("reviewed quest scan did not finish")
        end
        local projection = read()
        equal(#projection.class, 1)
        equal(projection.class[1].id, 1498)
        equal(projection.class[1].unlock, "Posizione difensiva")
        equal(projection.quests[2].id, 791)
        equal(projection.quests[2].reward.metric, "capacity")
        local member = core.roster.members[player.guid]
        equal(reader.catalogueOffer(core.platform, 1498, member, 16, "Alliance"), nil)
        equal(reader.catalogueOffer(core.platform, 1498, member, 8, "Horde"), nil)
        alreadyKnown = true
        core.activities:invalidate()
        world:step(1)
        equal(#read().class, 0)
    end
)

test(
    "Horde Overview ranks zones by verified quests and puts profession unlocks above ordinary turn-ins",
    function()
        local world = World.new()
        local player = world:player("Scout", 1)
        player.level = 37
        local core = world:connect(player)
        local api = core.platform.api
        api.UnitLevel = function()
            return player.level
        end
        api.UnitFactionGroup = function()
            return "Horde"
        end
        api.UnitXPMax = function()
            return 80000
        end
        api.GetQuestLogRewardXP = function(id)
            return id == 10 and 1300 or 0
        end
        api.GetProfessions = function()
            return nil, nil, nil, 1
        end
        api.GetProfessionInfo = function()
            return "Fishing", nil, 225, 225, 0, 0, 356
        end
        local lead, final = true, false
        local journal = {
            { title = "Stranglethorn Vale", isHeader = true },
            { title = "Finished", questID = 10, level = 35 },
            { title = "In progress", questID = 11, level = 37 },
            { title = "You Too Good.", questID = 6608, level = 45 },
        }
        api.C_QuestLog = {
            GetNumQuestLogEntries = function()
                return #journal
            end,
            GetInfo = function(index)
                return journal[index]
            end,
            IsOnQuest = function(id)
                return id == 10 or id == 11 or (id == 6608 and lead) or (id == 6607 and final)
            end,
            IsQuestFlaggedCompleted = function(id)
                return id == 23 or (id > 25 and id ~= 6607 and id ~= 6608)
            end,
            ReadyForTurnIn = function(id)
                return id == 10 or id == 6608
            end,
            GetQuestDifficultyLevel = function(id)
                return id == 24 and 22 or 37
            end,
        }
        api.C_Map = {
            GetBestMapForUnit = function()
                return 1434
            end,
            GetMapInfo = function(id)
                return ({ [1434] = { name = "Stranglethorn Vale" }, [1417] = { name = "Arathi Highlands" } })[id]
            end,
        }
        api.C_QuestLine = {
            GetAvailableQuestLines = function(id)
                if id ~= 1417 then
                    return {}
                end
                local quests = {}
                for quest = 20, 25 do
                    quests[#quests + 1] = {
                        questID = quest,
                        questName = "Offer " .. quest,
                        isQuestStart = true,
                        isHidden = false,
                        inProgress = false,
                        startMapID = 1417,
                        isDaily = quest == 25,
                    }
                end
                return quests
            end,
        }
        local result
        for _ = 1, 50 do
            world:step(0.5)
            local snapshot, loading = core.activities:snapshot()
            if snapshot and not loading then
                result = snapshot
                break
            end
        end
        assert(result)
        equal(result.zones[1].id, 1417)
        equal(result.zones[1].available, 3)
        equal(result.zones[2].id, 1434)
        equal(result.zones[2].readyCount, 1)
        equal(result.zones[2].active, 1)
        equal(result.zones[2].xp, 1300)
        equal(result.overview[1].questID, 6608)
        equal(result.overview[1].name, "You Too Good.")
        equal(result.overview[1].nextQuestID, 6607)
        equal(result.overview[1].nextQuest, "Nat Pagle, Angler Extreme")
        equal(result.overview[1].ready, true)
        equal(result.overview[1].map, 1445)
        for _, row in ipairs(result.quests) do
            assert(row.id ~= 6608 and row.id ~= 6607)
        end
        local function plan()
            return addon.ProfessionAdvice.plan(core.platform, nil, player.level, "Horde", function() end)[1]
        end
        final = true
        equal(plan().questID, 6607)
        equal(plan().nextQuest, nil)
        equal(plan().active, true)
        lead, final = false, false
        equal(plan().questID, 6607)
        equal(plan().active, false)
        for _, row in ipairs(result.overview) do
            assert(row.kind ~= "quest" or not row.ready)
        end
    end
)

test("profession advice uses an owned recipe scan and only suggests accessible matching leather", function()
    local platform = addon.Platform.new({})
    local api = platform.api
    local rank, stock = 152, 1
    api.GetProfessions = function()
        return 1, 2
    end
    api.GetProfessionInfo = function(index)
        if index == 1 then
            return "Leatherworking", nil, rank, 225, 0, 0, 165
        end
        return "Skinning", nil, 160, 225, 0, 0, 393
    end
    api.C_Item = {
        GetItemCount = function(id, bank)
            equal(bank, false)
            return id == 4234 and stock or 0
        end,
    }
    local trades = {
        IsTradeSkillReady = function()
            return true
        end,
        GetChildProfessionInfo = function()
            return { professionID = 165, professionName = "Leatherworking" }
        end,
        GetAllRecipeIDs = function()
            return { 31, 32, 33 }
        end,
        GetRecipeInfo = function(id)
            return { name = "Recipe " .. id, learned = id ~= 33, relativeDifficulty = id == 32 and 3 or 0 }
        end,
        GetProfessionInfoByRecipeID = function()
            return { professionID = 165 }
        end,
        GetRecipeSchematic = function(id)
            return {
                recipeID = id,
                quantityMin = 1,
                quantityMax = 1,
                outputItemID = 123,
                reagentSlotSchematics = {
                    { required = true, quantityRequired = 4, reagents = { { itemID = 4234 } } },
                },
            }
        end,
    }
    for _, key in ipairs({
        "IsTradeSkillLinked",
        "IsTradeSkillGuild",
        "IsTradeSkillGuildMember",
        "IsNPCCrafting",
    }) do
        trades[key] = function()
            return false
        end
    end
    api.C_TradeSkillUI = trades
    local observations = {}
    local recipes = addon.RecipeReader.scan(platform, 100, nil, function(id, items)
        observations[id] = addon.ProfessionAdvice.capture(platform, id, items)
    end)
    equal(recipes[165].values[31].difficulty, nil)
    -- A build without the guard functions still scans the player's own pane.
    trades.IsTradeSkillGuildMember, trades.IsNPCCrafting = nil, nil
    assert(addon.RecipeReader.scan(platform, 101, nil, function() end))
    trades.IsNPCCrafting = function()
        return true
    end
    equal(addon.RecipeReader.scan(platform, 102, nil, function() end), nil)
    trades.IsNPCCrafting = function()
        return false
    end
    local function plan()
        return addon.ProfessionAdvice.plan(platform, observations, 34, "Horde", function() end)
    end
    local rows = plan()
    equal(#rows[1].options, 1)
    equal(rows[1].farm.item, 4234)
    equal(rows[1].farm.quantity, 3)
    equal(rows[1].farm.map, 1434)
    stock = 4
    rows = plan()
    equal(rows[1].options[1].materials[1].missing, 0)
    equal(rows[1].farm, nil)
    rank = rank + 1
    rows = plan()
    equal(rows[1].options, nil)
end)

test(
    "the bundled zone catalogue resolves remote work, native offers and gated chains without a map feed",
    function()
        local level = 25
        local zones = { [1413] = "Savane", [1441] = "Mille Aghi" }
        local complete = { [893] = true }
        local known = { [1153] = true }
        local unreadable = {}
        local active = {}
        local platform = addon.Platform.new({
            C_Map = {
                GetMapInfo = function(id)
                    return zones[id] and { name = zones[id] }
                end,
            },
            C_QuestLog = {
                IsOnQuest = function(id)
                    return active[id] == true
                end,
                IsQuestFlaggedCompleted = function(id)
                    if unreadable[id] then
                        return nil
                    end
                    return not known[id] or complete[id] == true
                end,
            },
        })
        local offers = {}
        local member = { raceID = 6, classID = 11 }
        local function plan()
            local result = addon.QuestZones.plan(platform, level, 1413, "Horde", {}, function()
                return offers
            end, function(fact)
                return fact.id == 1153
                    and addon.ActivityReader.canSuggest(
                        platform,
                        { id = fact.id, source = "zone", zoneFact = fact },
                        member,
                        level,
                        "Horde"
                    )
            end, function(id)
                if id == 1153 then
                    return "A New Ore Sample"
                end
            end, function() end)
            return result[1]
        end
        local row = plan()
        equal(row.id, 1441)
        equal(row.potential, 1)
        equal(row.potentialWork, 1)
        equal(row.examples[1].start, 1413)
        equal(row.examples[1].catalogued, true)

        offers[1] = { id = 1153, source = "map", name = "A New Ore Sample", level = 29, map = 1413 }
        row = plan()
        equal(row.id, 1441)
        equal(row.available, 1)
        equal(row.potential, 0)
        equal(row.examples[1].start, 1413)

        offers = {}
        complete[893], known[893] = nil, true
        row = plan()
        equal(row.potential, 0)
        complete[893], unreadable[1153] = true, true
        equal(plan().potential, 0)
        unreadable[1153], complete[1153] = nil, true
        equal(plan().potential, 0)
        complete[1153], active[1153] = nil, true
        equal(plan().potential, 0)
    end
)

test("the zones new in Forever rank from the journal and from the bundled catalogue", function()
    local names = { [2548] = "Riverglades", [2482] = "Mount Hyjal", [2652] = "Shen'dralas" }
    local platform = addon.Platform.new({
        C_Map = {
            GetMapInfo = function(id)
                return names[id] and { name = names[id] }
            end,
        },
    })
    local function plan(level, quests)
        return addon.QuestZones.plan(platform, level, 1413, "Horde", quests, function() end, function()
            return true
        end, function() end, function() end)
    end
    local journal = { id = 93788, name = "Borrowed Blades", area = "Riverglades", level = 41, ready = true }
    local rows = plan(41, { journal })
    equal(rows[1].id, 2548)
    equal(rows[1].readyCount, 1)
    assert(rows[1].potential > 0)
    equal(rows[2].id, 2652)
    equal(plan(57, {})[1].id, 2482)
end)

test("recommendations open on their page after owner decision B", function()
    local page = addon.Activities.page
    equal(page({ kind = "dungeon", id = 1 }), "activities")
    equal(page({ kind = "quest", id = 2 }), "rewardExperience")
    equal(page({ kind = "quest", id = 3, class = true }), "rewardExperience")
    equal(page({ kind = "zone", id = 1411 }), "rewardExperience")
    equal(page({ family = "profession", kind = "craft", id = 165 }), "rewardRecipeMaterials")
    equal(page({ family = "profession", kind = "profession", id = 185 }), "rewardRecipeMaterials")
end)

test("an English-client profession read persists per character until the rank or recipes change", function()
    local platform = addon.Platform.new({})
    local api = platform.api
    local guid, rank, now = "Player-1-0000AAAA", 205, 1000
    api.UnitGUID = function()
        return guid
    end
    api.GetCurrentRegion = function()
        return 1
    end
    api.GetServerTime = function()
        return now
    end
    api.GetProfessions = function()
        return 1, 2
    end
    api.GetProfessionInfo = function(index)
        if index == 1 then
            return "Leatherworking", nil, rank, 225, 0, 0, 165
        end
        return "Skinning", nil, 281, 300, 0, 0, 393
    end
    local learned = { [10548] = true, [10487] = true }
    local trades = {
        IsTradeSkillReady = function()
            return true
        end,
        -- The client's own (English) names, with the expansion child line
        -- under the 165 parent, as the retail-style API reports them.
        GetChildProfessionInfo = function()
            return {
                professionID = 2525,
                professionName = "Classic Leatherworking",
                parentProfessionID = 165,
                parentProfessionName = "Leatherworking",
            }
        end,
        GetAllRecipeIDs = function()
            return { 10548, 10487, 10490 }
        end,
        GetRecipeInfo = function(id)
            return {
                name = id == 10548 and "Nightscape Pants" or "Recipe " .. id,
                learned = learned[id] == true,
                relativeDifficulty = id == 10548 and 0 or 1,
                canSkillUp = true,
                disabled = false,
            }
        end,
        GetProfessionInfoByRecipeID = function()
            return { professionID = 2525, parentProfessionID = 165, parentProfessionName = "Leatherworking" }
        end,
        GetRecipeSchematic = function(id)
            return {
                recipeID = id,
                quantityMin = 1,
                quantityMax = 1,
                outputItemID = 8193,
                reagentSlotSchematics = {
                    { required = true, quantityRequired = 14, reagents = { { itemID = 4304 } } },
                    { required = true, quantityRequired = 4, reagents = { { itemID = 4291 } } },
                },
            }
        end,
        GetRecipeRequirements = function()
            return {}
        end,
    }
    for _, key in ipairs({
        "IsTradeSkillLinked",
        "IsTradeSkillGuild",
        "IsTradeSkillGuildMember",
        "IsNPCCrafting",
    }) do
        trades[key] = function()
            return false
        end
    end
    api.C_TradeSkillUI = trades
    local settings = {}
    local function session(character)
        local core = { character = character, platform = platform }
        core.private = addon.Private.new(platform, settings)
        core.activities = addon.Activities.new(core)
        return core
    end
    local skill = { id = 165, name = "Leatherworking", rank = 205, maximum = 225 }
    local record = { farmInventory = { bags = { complete = true, observedAt = 1, containers = {} } } }
    local function status(core)
        local captures = core.activities:professionCaptures()
        return addon.FarmLeatherworkingSlice.plan(skill, captures[165], record, "Horde").status
    end

    -- Before any read the guide waits for the profession window.
    local first = session("Muzio")
    equal(status(first), "await_recipe_observation")
    -- One open of the window: the scan keys the read by the 165 parent line.
    local groups = addon.RecipeReader.scan(platform, now, nil, function(id, rows)
        first.activities:observeProfession(id, rows)
    end)
    equal(groups[165].name, "Leatherworking")
    local live = first.activities:professionCaptures()[165]
    equal(live.rank, 205)
    assert(status(first) ~= "await_recipe_observation")
    equal(first.activities:professionCaptures()[2525], nil)

    -- Relog: a new session restores the same read from SavedVariables.
    local relog = session("Muzio")
    local saved = relog.activities:professionCaptures()[165]
    assert(saved and saved ~= live and saved.rank == 205 and saved.maximum == 225)
    equal(saved.recipes[1].id, 10548)
    equal(saved.recipes[1].name, "Nightscape Pants")
    equal(status(relog), status(first))
    -- Same table for the whole session, so views can compare by identity.
    equal(relog.activities:professionCaptures()[165], saved)

    -- Another character never sees this read.
    guid = "Player-1-0000BBBB"
    equal(session("Alt").activities:professionCaptures()[165], nil)
    guid = "Player-1-0000AAAA"

    -- A malformed saved read is dropped, not trusted.
    local key = "1:Player-1-0000AAAA"
    settings.privateCharacters[key].professionCaptures[165].recipes[1].difficulty = "trivial"
    equal(session("Muzio").activities:professionCaptures()[165], nil)
    equal(settings.privateCharacters[key].professionCaptures[165], nil)

    -- A rank change makes the read stale; learning a recipe drops it.
    addon.RecipeReader.scan(platform, now, nil, function(id, rows)
        relog.activities:observeProfession(id, rows)
    end)
    skill.rank = 206
    equal(status(session("Muzio")), "await_recipe_observation")
    skill.rank = 205
    -- Only of the profession the recipe belongs to: the others keep theirs.
    equal(addon.RecipeReader.professionOf(platform, 10548), 165)
    local cook = session("Muzio")
    cook.activities:forgetProfessionCaptures(185)
    assert(session("Muzio").activities:professionCaptures()[165])
    local learner = session("Muzio")
    assert(learner.activities:professionCaptures()[165])
    equal(learner.activities:forgetProfessionCaptures(), true)
    equal(learner.activities:professionCaptures()[165], nil)
    equal(session("Muzio").activities:professionCaptures()[165], nil)
end)

test("expedition loot lists partial gains, the companion role and the profile chosen by hand", function()
    local world = World.new()
    local player = world:player("Looter", 1)
    local core = world:connect(player)
    local Loot = addon.DungeonLoot
    local member = { guid = core.character, classID = 11, level = 50 }
    local selection = { owner = member.guid, classID = 11, key = "model:feralBear", name = "Orso" }
    local service = {
        chosenProfile = nil,
        loadoutOwned = function(_, _, mode, _, _, chosen)
            return {
                mode = chosen and "chosen" or mode,
                equipment = {},
                context = { scale = mode or "feralCat" },
            }
        end,
        measure = function(_, id, loadout)
            equal(loadout.mode, "chosen")
            return { delta = id, slot = "LegsSlot", gainPercent = id }, nil, { name = "Item " .. id }
        end,
    }
    local function result(slot, delta, extra)
        local row =
            { contractVersion = 1, slot = slot, delta = delta, gainPercent = delta, item = {}, equipped = {} }
        for key, value in pairs(extra or {}) do
            row[key] = value
        end
        return row
    end
    local loot = {
        [1] = result("LegsSlot", 3),
        [2] = result("NeckSlot", 5, { deltaPartial = true, partial = true }),
        [3] = result("HeadSlot", -2, { item = { bear = 4 } }),
        [4] = result("HeadSlot", -2, { item = { bear = -1 } }),
        [5] = result("BackSlot", 6, { deltaPartial = true, armorConditional = true, item = { bear = -1 } }),
        [6] = result("LegsSlot", 2),
        [7] = result("LegsSlot", 1),
    }
    local function measure(id)
        if id == 8 then
            return nil, nil, "upgradeLoading"
        end
        return loot[id], "Item " .. id
    end
    local compare, positive = addon.Upgrade.compare, addon.UpgradeSuggestions.positive
    addon.Upgrade.compare = function(item, _, context)
        equal(context.scale, "TANK")
        return { slot = "HeadSlot", delta = item.bear or 0, gainPercent = item.bear }
    end
    addon.UpgradeSuggestions.positive = function(_, _, chosen)
        return chosen == selection
    end
    local builds = Loot.builds(service, member)
    equal(builds.label, addon.L.upgradeRoleDruid.physical)
    equal(builds.other.label, addon.L.upgradeRoleDruid.TANK)
    local rows, pending = Loot.useful({ 1, 2, 3, 4, 5, 6, 7, 8 }, service, builds, measure, function() end)
    equal(pending, true)
    local seen = {}
    for _, row in ipairs(rows) do
        seen[#seen + 1] = row.id .. row.kind
    end
    -- Sure gains first (two per slot), then the estimate, then the Bear's.
    equal(table.concat(seen, " "), "1gain 6gain 2estimate 3role")
    equal(rows[4].role, addon.L.upgradeRoleDruid.TANK)
    -- The profile chosen in Per me replaces the active build.
    service.chosenProfile = selection
    builds = Loot.builds(service, member)
    equal(builds.label, "Orso")
    equal(builds.other, nil)
    rows = Loot.useful({ 9 }, service, builds, measure, function() end)
    equal(rows[1].kind, "gain")
    -- A profile chosen on another character does not count.
    selection.owner = "other"
    equal(Loot.builds(service, member).selection, nil)
    addon.Upgrade.compare, addon.UpgradeSuggestions.positive = compare, positive
end)

-- A Druid with two talent groups: Feral in play, `second` in the other. The
-- trees are the three groups of the talent window.
local function dualDruid(second, options)
    options = options or {}
    local world = World.new()
    local player = world:player("Dual", 1)
    player.classID, player.combatRole, player.primaryStat, player.talentGroup = 11, "DAMAGER", 2, 1
    local function config(spell, group, inactive)
        return {
            nodeIDs = { 10, 20 },
            nodes = {
                [10] = {
                    ID = 10,
                    activeRank = inactive and 0 or 5,
                    ranksPurchased = 5,
                    activeEntry = not inactive and { entryID = spell } or nil,
                    entryIDsWithCommittedRanks = { spell },
                    groupIDs = { group, 900 },
                },
                [20] = { ID = 20, activeRank = 0, ranksPurchased = 0, groupIDs = { 71 } },
            },
        }
    end
    player.talentConfigs = { config(16929, 72), config(second.spell, second.group, true) }
    local api = world:api(player)
    local specs = api.C_SpecializationInfo
    local rows = { { "Balance", "DAMAGER", 4 }, { "Feral", "DAMAGER", 2 }, { "Restoration", "HEALER", 4 } }
    api.GetNumSpecGroups = function()
        return options.groups or 2
    end
    -- A client that ignores the talent group answers for the active build.
    specs.GetSpecialization = function(_, _, group)
        return group == 2 and options.native or 2
    end
    specs.GetSpecializationInfo = function(index)
        local row = rows[index]
        return 100 + index, row[1], nil, nil, row[2], row[3]
    end
    api.C_Traits.GetGroupDisplayInfoByTreeID = not options.noTrees
            and function()
                return {
                    { groupID = 73, orderIndex = 3 },
                    { groupID = 71, orderIndex = 1 },
                    { groupID = 72, orderIndex = 2 },
                }
            end
        or nil
    return addon.Platform.new(api), player, api
end

test("the second talent group is read with the role of its own tree", function()
    local read = addon.ProfileReader.otherBuild
    local platform = dualDruid({ spell = 17003, group = 73 })
    local other = assert(read(platform, 42, { skills = { [54] = { rank = 1 } } }))
    equal(other.buildStatus, "committed")
    equal(other.talents.group, 2)
    equal(other.talents.values[1].spellID, 17003)
    equal(other.talents.values[1].rank, 5)
    equal(other.combat.role, "HEALER")
    equal(other.combat.name, "Restoration")
    equal(other.combat.skills[54].rank, 1)
    local function refused(expected, second, options, change)
        local client, owner = dualDruid(second or { spell = 17003, group = 73 }, options)
        if change then
            change(owner)
        end
        local build, reason = read(client, 42)
        equal(build, nil)
        equal(reason, expected)
    end
    refused("single", nil, { groups = 1 })
    -- Without tree data an answer equal to the active one proves nothing.
    refused("unknown-specialization", nil, { noTrees = true })
    refused("staged", nil, nil, function(owner)
        owner.talentConfigs[2].staged = true
    end)
    refused("empty", nil, nil, function(owner)
        owner.talentConfigs[2].nodes[10].ranksPurchased = 0
    end)
    platform = dualDruid({ spell = 17003, group = 73 }, { noTrees = true, native = 3 })
    equal(assert(read(platform, 42)).combat.role, "HEALER")
    -- Two Feral groups.
    platform = dualDruid({ spell = 16929, group = 72 })
    equal(assert(read(platform, 42)).combat.name, "Feral")
end)

test("loot is valued for both builds of a dual specialization", function()
    local Loot = addon.DungeonLoot
    local member = { guid = "own", classID = 11, level = 50 }
    local second = { combat = { name = "Restoration" } }
    local profiles = {
        buildSnapshot = { combat = { name = "Feral" } },
        otherBuild = second,
        memberProfile = function() end,
    }
    local values = {
        [1] = { cat = 3 },
        [2] = { heal = 5 },
        [3] = { cat = 2, heal = 6 },
        [4] = { cat = -1, heal = -1 },
        [5] = { heal = 4, partial = true },
    }
    local scale = "HEALER"
    local service = {
        core = { profiles = profiles },
        chosenProfile = { owner = "own", classID = 11, key = "model:feralBear", name = "Orso" },
        loadoutOwned = function(_, _, mode, _, _, selection, build)
            equal(selection, nil)
            return { equipment = {}, context = { scale = mode or build and scale or "feralCat" } }
        end,
        measure = function(_, id, loadout)
            local value = values[id]
            local delta = value[loadout.context.scale == "feralCat" and "cat" or "heal"] or -1
            return {
                contractVersion = 1,
                slot = "Slot" .. id,
                delta = delta,
                gainPercent = delta,
                partial = value.partial,
                deltaPartial = value.partial,
                item = {},
                equipped = {},
            },
                nil,
                { name = "Item " .. id }
        end,
    }
    local builds = Loot.builds(service, member)
    equal(Loot.caption(builds), "Cat e Cura")
    equal(builds.other, nil)
    equal(builds.selection, nil)
    local steps = 0
    local rows = Loot.useful({ 1, 2, 3, 4, 5 }, service, builds, function(id)
        return service:measure(id, builds.active), "Item " .. id
    end, function()
        steps = steps + 1
    end)
    equal(steps, 5)
    local seen = {}
    for _, row in ipairs(rows) do
        seen[#seen + 1] = row.id .. " " .. Loot.note(row, true)
    end
    equal(table.concat(seen, ", "), "3 Cura e Cat, 2 Cura, 1 Cat, 5 Cura")
    equal(rows[1].percent, 6)
    equal(rows[1].builds[2].percent, 2)
    equal(Loot.note(rows[3], false), nil)
    -- Two groups valued alike: the Bear stays a companion role.
    scale, second.combat.name = "feralCat", "Feral"
    service.chosenProfile = nil
    builds = Loot.builds(service, member)
    equal(builds.second, nil)
    equal(builds.other.label, addon.L.upgradeRoleDruid.TANK)
    equal(Loot.caption(builds), "Cat")
    -- Two damage trees of one class are told apart by name.
    member.classID, second.combat.name, profiles.buildSnapshot.combat.name = 1, "Fury", "Arms"
    scale = "physical"
    service.loadoutOwned = function()
        return { equipment = {}, context = { scale = "physical" } }
    end
    equal(Loot.caption(Loot.builds(service, member)), "Arms e Fury")
end)

test("a character with two builds compares with both loadouts and drops the second on a change", function()
    local _, source, api = dualDruid({ spell = 17003, group = 73 })
    local world = World.new()
    local player = world:player("Dual", 1)
    for key, value in pairs({ classID = 11, combatRole = "DAMAGER", primaryStat = 2, talentGroup = 1 }) do
        player[key] = value
    end
    player.talentConfigs, player.equipment = source.talentConfigs, {}
    local core = world:connect(player)
    local own = core.platform.api
    own.GetNumSpecGroups = api.GetNumSpecGroups
    own.C_SpecializationInfo.GetSpecialization = api.C_SpecializationInfo.GetSpecialization
    own.C_SpecializationInfo.GetSpecializationInfo = api.C_SpecializationInfo.GetSpecializationInfo
    own.C_Traits.GetGroupDisplayInfoByTreeID = api.C_Traits.GetGroupDisplayInfoByTreeID
    core.profiles:markProfileDirty("talents")
    world:step(1)
    local member = core.roster.members[core.character]
    local builds = addon.DungeonLoot.builds(core.upgrades, member)
    equal(addon.DungeonLoot.caption(builds), "Cat e Cura")
    equal(builds.active.context.scale, "feralCat")
    equal(builds.second.loadout.context.scale, "HEALER")
    equal(builds.second.loadout.context.buildIdentity.group, 2)
    equal(addon.UpgradeView.secondBuildLabel(core), "Cura")
    -- Quest rewards, Per me and the guild offers take the better build.
    local service = core.upgrades
    local both = service:loadoutBoth(member)
    equal(both.activeLabel, "Cat")
    local original, gains = service.measure, { cat = -1, heal = 4 }
    service.measure = function(_, _, loadout)
        local delta = loadout == both and gains.cat or gains.heal
        return { delta = delta }, nil, { name = "Item" }
    end
    local note = addon.ComparisonPresentation.buildNote
    local result = service:measureBoth(1, both)
    equal(result.delta, 4)
    equal(note(result), "Cura")
    gains.cat = 1
    result = service:measureBoth(1, both)
    equal(result.delta, 1)
    equal(note(result), "Cat e Cura")
    gains.heal = -2
    equal(note((service:measureBoth(1, both))), "Cat")
    gains.cat = -3
    result = service:measureBoth(1, both)
    equal(result.delta, -3)
    equal(note(result), nil)
    service.measure = original
    core.profiles:markProfileDirty("talents")
    equal(core.profiles.otherBuild, nil)
    equal(addon.DungeonLoot.builds(core.upgrades, member).second, nil)
end)
