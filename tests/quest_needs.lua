-- What a giver wants before offering a quest (QuestNeeds), on the page of the
-- quests of a dungeon, in the words of one quest and on the reputation page.
local addon, _, equal, test = ...
local Needs, Quests, Plan, Lead, L =
    addon.QuestNeeds, addon.DungeonQuests, addon.DungeonPlan, addon.QuestLead, addon.L

local function client(journal, api)
    api = api or {}
    api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return journal[id] == "done"
        end,
        IsOnQuest = function(id)
            return journal[id] == "active"
        end,
        ReadyForTurnIn = function()
            return false
        end,
        GetQuestObjectives = function()
            return { { text = "?" } }
        end,
    }
    return {
        api = api,
        plain = function(_, value)
            return value
        end,
        read = function(_, method, ...)
            return method and method(...)
        end,
    }
end

local who = { level = 60, faction = "Horde", class = 1, race = 2 }
local function kinds(platform, key, id)
    local entry = assert(Plan.quest(platform, key, who, id))
    local list, names = Quests.steps(platform, entry), {}
    for index, step in ipairs(list) do
        names[index] = step.kind .. (step.state == "done" and "+" or "-")
    end
    return table.concat(names, " "), list, entry
end

local function standings(points)
    return {
        C_Reputation = {
            GetFactionDataByID = function(id)
                return {
                    factionID = id,
                    name = "Timbermaw Hold",
                    reaction = points < 0 and 3 or 4,
                    currentReactionThreshold = points < 0 and -3000 or 0,
                    nextReactionThreshold = points < 0 and 0 or 3000,
                    currentStanding = points,
                }
            end,
        },
    }
end

test("a dungeon to enter first comes before the giver, until the character has been there", function()
    Needs.remember({})
    local states, list, entry = kinds(client({}), "direMaulEast", 5526)
    equal(states:match("^need%- before%- take%-"), "need- before- take-")
    assert(list[1].title:find("Dire Maul", 1, true), list[1].title)
    equal(list[1].place.inside, "direMaulEast")
    equal(#Quests.spots(client({}), list) > 0, true)
    equal(entry.needs, nil)
    -- The row of the first quest waits, and says for what.
    local platform = client({})
    local first = assert(Plan.quest(platform, "direMaulEast", who, 5527))
    local row = Quests.single(platform, first)
    equal(row.state, L.dungeonQuestNeeds)
    equal(row.tone, "waiting")
    equal(row.about, list[1].title)
    assert(Lead.read(platform, 5527).meta:find(list[1].title, 1, true))
    -- Any wing will do, and so does a quest finished in one of them.
    equal(#Needs.read(client({ [7441] = "done" }), 5527), 0)
    local record = {}
    Needs.remember(record, "direMaulWest")
    equal(record.dungeonsEntered.direMaulWest, true)
    equal(kinds(client({}), "direMaulEast", 5526):match("^%S+ %S+"), "before- take-")
    Needs.remember({})
    -- Taken already: it asks for nothing more.
    equal(#Needs.read(client({ [5527] = "active" }), 5527), 0)
end)

test("a standing and a rank are asked only while they are missing", function()
    local need = Needs.read(client({}, standings(-500)), 92066)[1]
    equal(need.kind, "standing")
    equal(need.faction, 576)
    assert(need.title:find("Timbermaw Hold", 1, true))
    equal(#Needs.read(client({}, standings(0)), 92066), 0)
    -- Never met: the standing it starts from.
    equal(#Needs.read(client({}), 92066), 1)
    -- The card of the dungeon does not send to who would give nothing.
    local plan = Plan.build(client({}, standings(-500)), "blackmawHold", who)
    local waits = 0
    for _, entry in ipairs(plan.pickup) do
        waits = waits + (entry.needs and 1 or 0)
    end
    equal(waits > 0, true)
    equal(Plan.quest(client({}, standings(-500)), "blackmawHold", who, 92066).needs[1].kind, "standing")

    local read = addon.ProfileReader.professions
    local own
    addon.ProfileReader.professions = function()
        return own
    end
    equal(#Needs.read(client({}), 4083), 0)
    own = { values = {} }
    assert(Needs.read(client({}), 4083)[1].title:find("230", 1, true))
    own.values[1] = { id = 186, rank = 229 }
    equal(#Needs.read(client({}), 4083), 1)
    own.values[1].rank = 230
    equal(#Needs.read(client({}), 4083), 0)
    addon.ProfileReader.professions = read
end)

test("a quest that only has to be in the journal is asked until it is taken", function()
    local need = Needs.read(client({}), 6922)[1]
    equal(need.quest, 6921)
    equal(#Needs.read(client({ [6921] = "active" }), 6922), 0)
    equal(#Needs.read(client({ [6921] = "done" }), 6922), 0)
    -- Warlord Goretooth gives his order after his questions.
    equal(kinds(client({}), "lowerBlackrockSpire", 4903):match("^%S+ %S+"), "before- take-")
    equal(kinds(client({ [98325] = "done" }), "lowerBlackrockSpire", 4903):match("^%S+"), "take-")
end)

test("the reputation page puts a quest later until the one before it is done", function()
    local Journey = addon.ReputationJourney
    local function state(journal)
        local platform = client(journal)
        return Journey.questState({ id = 2606, level = 44 }, 4, {
            level = 60,
            waits = function(id)
                return Needs.waits(platform, id) ~= nil
            end,
        })
    end
    equal(Needs.waits(client({}), 2606) ~= nil, true)
    equal(state({}), "locked")
    equal(state({ [2605] = "done" }), "open")
    equal(Needs.waits(client({ [2606] = "active" }), 2606), nil)
end)

test("whether a quest waits is told without the words, and always the same", function()
    local ids, journal = {}, {}
    for _, journey in pairs(addon.ReputationJourneyData.journeys) do
        for _, quest in ipairs(journey.quests or {}) do
            ids[#ids + 1] = quest.id
        end
    end
    for id in pairs(addon.QuestNeedsData) do
        ids[#ids + 1] = id
    end
    math.randomseed(7)
    local platform, waiting = client(journal), 0
    for _ = 1, 6 do
        for _, id in ipairs(ids) do
            local entry = addon.ItemSources.quest(id)
            for _, one in ipairs({ id, unpack(entry and entry.before or {}) }) do
                local dice = math.random(10)
                journal[one] = dice <= 5 and "done" or dice == 6 and "active" or nil
            end
        end
        for _, id in ipairs(ids) do
            local told = Needs.waits(platform, id) ~= nil
            equal(Needs.blocked(platform, id), told, id)
            waiting = waiting + (told and 1 or 0)
        end
    end
    assert(waiting > 300 and waiting < 6 * #ids)
end)

test("every need can be said in words", function()
    for id, row in pairs(addon.QuestNeedsData) do
        assert(next(row), id)
        assert(not row.skill or L.professionNames[row.skill[1]], id)
        assert(not row.visit or addon.DungeonData.instances[row.visit], id)
        assert(not row.visit or addon.DungeonEntrance.data(row.visit), id)
        for _, need in ipairs(Needs.read(client({}, { GetProfessions = function() end }), id)) do
            assert(need.title ~= "" and not need.title:find("  ", 1, true) and not need.title:find(" $"), id)
        end
    end
end)
