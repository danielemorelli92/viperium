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
    core.upgrades.measure = function(_, id)
        equal(id, 201)
        return { delta = 9, partial = true }, nil, { name = "Arma utile" }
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
    equal(result.quests[4].chain, true)
    equal(result.quests[4].dungeon.name, "Caverne")
    equal(#result.dungeons, 2)
    equal(result.dungeons[1].name, "Caverne")
    equal(#result.dungeons[1].quests, 1)
    equal(result.dungeons[1].quests[1].name, "Missione interna")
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
    world:step(2)
    local calls = {}
    local cached = false
    local choices = {
        [274598] = { slot = "MainHandSlot", delta = 9 },
        [274603] = { slot = "MainHandSlot", delta = 8 },
        [274599] = { slot = "WristSlot", delta = 4 },
        [274600] = { slot = "WristSlot", delta = -2 },
        [286658] = { slot = "WaistSlot", delta = 15, partial = true },
    }
    core.upgrades.loadout = function()
        return {}
    end
    core.upgrades.measure = function(_, id)
        assert(id >= 274598)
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
    equal(loot.upgrades[2].id, 274599)
    local measured = 0
    for _, count in pairs(calls) do
        equal(count, 1)
        measured = measured + 1
    end
    equal(measured, 24)

    cached = true
    core.activities:itemChanged(286658)
    world:step(1)
    result = assert(read())
    loot = result.dungeons[1].loot
    equal(loot.pending, nil)
    equal(#loot.upgrades, 3)
    equal(loot.upgrades[1].name, "Oggetto 286658")
    equal(loot.upgrades[1].partial, true)

    local catalog = addon.DungeonLoot.forActivities(core.platform, {
        { id = 31, name = "Nome locale", mapID = 43 },
        { id = 32, name = "The Drowned City" },
        { id = 33, name = "The Drowned City outskirts" },
    })
    equal(catalog[31][3653][1], 6447)
    equal(catalog[32][258905][1], 274598)
    equal(catalog[33], nil)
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
