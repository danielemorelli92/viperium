local addon, World, equal, test = ...
-- The advice: what comes first, when it is read again, what a profession gives.
local activity = World.activity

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
    -- What Missioni promises to collect: the quests to hand in, in every zone.
    equal(result.readyXP, 800)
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

test("a quest handed in leaves the advice at once, whatever a scan is doing", function()
    local activities, state = looter()
    local api, held = activities.core.platform.api, { [501] = true, [502] = true }
    local names = { [501] = "The Heart of the Mountain", [502] = "Wasteland" }
    local log = api.C_QuestLog
    log.GetNumQuestLogEntries = function()
        return 2
    end
    log.GetInfo = function(index)
        return { title = names[500 + index], questID = 500 + index }
    end
    log.IsOnQuest = function(id)
        return held[id] == true
    end
    log.ReadyForTurnIn = log.IsOnQuest
    api.UnitXPMax = function()
        return 100000
    end
    api.GetQuestLogRewardXP = function()
        return 1000
    end
    local function ready()
        local found = {}
        for _, rows in ipairs({ state.result.quests, state.result.all }) do
            for _, row in ipairs(rows) do
                if row.ready then
                    found[#found + 1] = row.id
                end
            end
        end
        table.sort(found)
        return table.concat(found, " ")
    end
    activities:invalidate()
    state.watch(60)
    equal(ready(), "501 501 502 502")
    equal(state.result.readyXP, 2000)

    -- The event arrives while the client still lists the quest.
    local before = state.result
    activities:turnedIn(501)
    equal(activities.result ~= before, true)
    state.result = activities.result
    equal(ready(), "502 502")
    equal(state.result.readyXP, 1000)
    held[501] = nil
    state.watch(60)
    equal(ready(), "502 502")

    -- Without that event the change of the journal is enough, also when the scan
    -- under way has already read the quest.
    held[501] = true
    activities:invalidate()
    state.watch(60)
    equal(ready(), "501 501 502 502")
    activities:invalidate()
    local judge = 0
    while not (activities.job and judge > 6) do
        state.watch(0.5)
        judge = activities.job and judge + 1 or 0
    end
    held[501] = nil
    activities:journalChanged()
    state.watch(0.5)
    equal(state.loading, true)
    equal(ready(), "502 502")
    for _ = 1, 120 do
        state.watch(0.5)
        equal(ready(), "502 502")
    end
    equal(state.loading, false)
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
        local observed = { capture = captures[165], record = record }
        return addon.FarmLeatherworkingSlice.plan(skill, "Horde", nil, observed).status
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
