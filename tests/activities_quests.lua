local addon, World, equal, test = ...
-- The quests of the advice: journal, catalogue, offers on the map, dungeons and zones.
local activity = World.activity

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
