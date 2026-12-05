local _, World, equal, test = ...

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
