-- Pages of a character that has just started: what to learn, where to aim.
return function(addon, test, equal)
    local Learning, Catalogue = addon.ProfessionLearning, addon.DungeonCatalogue

    local function advised(rows)
        local ids = {}
        for _, row in ipairs(rows) do
            if row.advised then
                ids[#ids + 1] = row.id
            end
        end
        table.sort(ids)
        return table.concat(ids, ",")
    end
    local function known(...)
        local values = {}
        for index, id in ipairs({ ... }) do
            values[index] = { id = id, rank = 1, maximum = 75, slot = index }
        end
        return { values = values }
    end

    test("a character without professions sees them all, its pair first", function()
        local missing = Learning.missing(known(), 1)
        equal(#missing.main, 9)
        equal(#missing.secondary, 3)
        assert(missing.main[1].advised and missing.main[2].advised and not missing.second)
        equal(advised(missing.main), "164,186")
        equal(advised(Learning.missing(known(), 11).main), "165,393")
        equal(advised(Learning.missing(known(), 8).main), "197,333")
        for _, rows in ipairs({ missing.main, missing.secondary }) do
            for _, row in ipairs(rows) do
                local trainer = row.trainer
                assert(trainer and trainer.map and trainer.x and trainer.y and trainer.npc, row.id)
                assert(addon.L.professionNames[row.id] and addon.L.professionGives[row.id], row.id)
            end
        end
    end)

    test("one main profession leaves its partner to learn, two leave none", function()
        local missing = Learning.missing(known(171, 185), 1)
        equal(#missing.main, 8)
        equal(missing.main[1].id, 182)
        equal(advised(missing.main), "182")
        assert(missing.second)
        equal(#missing.secondary, 2)
        equal(#Learning.missing(known(171, 182), 1).main, 0)
        equal(#Learning.missing(known(171, 182, 185, 356, 129), 1).secondary, 0)
        equal(Learning.missing(nil, 1), nil)
    end)

    test("the first trainer is in the city of the hearthstone", function()
        for _, city in ipairs({ 1454, 1456, 1458 }) do
            for _, row in ipairs(Learning.missing(known(), 1, city).secondary) do
                equal(row.trainer.map, city)
            end
        end
    end)

    test("every level has a dungeon to aim at, never one of Alliance lands", function()
        equal((Catalogue.forLevel(1)), "ragefireChasm")
        equal((Catalogue.forLevel(14)), "ragefireChasm")
        for level = 1, 60 do
            local key, range = Catalogue.forLevel(level)
            assert(key and range[2] >= level, level)
            assert(key ~= "deadmines" and key ~= "stockade" and key ~= "hallOfThanes", level)
            assert(not addon.DungeonData.instances[key].raid, level)
        end
    end)

    -- The plan of a dungeon for a journal: { id = "done" | "ready" | "active" }.
    local function planOf(key, journal, who)
        local log = {
            IsQuestFlaggedCompleted = function(id)
                return journal[id] == "done"
            end,
            IsOnQuest = function(id)
                return journal[id] == "active" or journal[id] == "ready"
            end,
            ReadyForTurnIn = function(id)
                return journal[id] == "ready"
            end,
        }
        local platform = {
            api = { C_QuestLog = log },
            plain = function(_, value)
                return value
            end,
            read = function(_, method, ...)
                return method and method(...)
            end,
        }
        who.faction = who.faction or "Horde"
        return addon.DungeonPlan.build(platform, key, who), platform
    end

    local function ids(rows)
        local list = {}
        for _, row in ipairs(rows) do
            list[#list + 1] = row.id
        end
        return table.concat(list, " ")
    end

    test("a dungeon plan starts from the first prequest and follows the journal", function()
        local tauren = { level = 50, class = 11, race = 6 }
        local plan = planOf("maraudon", {}, tauren)
        local chain = plan.groups[1]
        equal(#plan.groups, 1)
        equal(chain.goals[1].id, 93404)
        equal(ids(chain.steps), "92914 96010 96018 93016 93394 93341 93594")
        equal(chain.steps[1].now, true)
        equal(chain.steps[2].now, false)
        equal(plan.steps, 7)
        equal(plan.taken, 0)
        local journal = { [92914] = "done", [96010] = "done", [96018] = "ready", [7067] = "active" }
        plan = planOf("maraudon", journal, tauren)
        chain = plan.groups[1]
        equal(chain.done, 2)
        equal(chain.steps[1].id, 96018)
        equal(chain.steps[1].stage, "ready")
        equal(chain.steps[1].now, true)
        equal(chain.steps[2].now, false)
        equal(ids(plan.inside), "7067")
        equal(plan.taken, 1)
        -- A chain that is over leaves the quest itself to pick up.
        for _, id in ipairs({ 96018, 93016, 93394, 93341, 93594 }) do
            journal[id] = "done"
        end
        plan = planOf("maraudon", journal, tauren)
        equal(#plan.groups, 0)
        assert((" " .. ids(plan.pickup) .. " "):find(" 93404 ", 1, true))
        journal[93404] = "ready"
        equal(ids((planOf("maraudon", journal, tauren)).deliver), "93404")
    end)

    test("a dungeon plan tells what is taken inside and what waits", function()
        local plan = planOf("stratholme", {}, { level = 60, class = 1, race = 2 })
        -- Aurius stands in Stratholme: his quest is no reason to wait outside.
        equal(ids(plan.found), "5122")
        local after
        for _, row in ipairs(plan.later) do
            after = row.id == 5125 and row.after or after
        end
        equal(after, "The Medallion of Faith")
        for _, row in ipairs(plan.pickup) do
            assert(not addon.DungeonData.quests[row.id].within, row.id)
        end
        -- A prequest done in another dungeon says which one.
        plan = planOf("onyxiasLair", {}, { level = 60, class = 1, race = 2 })
        equal(plan.groups[1].steps[1].dungeon, "lowerBlackrockSpire")
        -- Below the level everything waits, and says for what.
        plan = planOf("ragefireChasm", {}, { level = 5, class = 11, race = 6 })
        equal(plan.total, 0)
        equal(#plan.later, 6)
        equal(plan.later[1].minimum, 9)
    end)

    test("a dungeon plan leaves out what the character can never take", function()
        for _, class in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
            for key in pairs(addon.DungeonData.instances) do
                local plan = planOf(key, {}, { level = 60, class = class, race = 2, professions = {} })
                for _, job in ipairs(plan.groups) do
                    local first = false
                    for _, step in ipairs(job.steps) do
                        local quest = addon.DungeonData.quests[step.id] or addon.DungeonData.steps[step.id]
                        assert(not quest.class or quest.class == class, step.id)
                        assert(not quest.profession, step.id)
                        first = first or step.now
                    end
                    assert(first, key .. ": no step can be done now")
                end
            end
        end
    end)

    test("a dungeon plan keeps the quests that only the client knows", function()
        local row = {
            quests = { { id = 1, name = "Diario" } },
            turnIn = { { id = 2, name = "Finita", xp = 500 } },
            preparation = {
                { id = 3, name = "Offerta", npc = "Tizio" },
                { id = 4, name = "Catena", chain = true },
            },
        }
        local plan = addon.DungeonPlan.with(nil, row)
        equal(ids(plan.inside), "1")
        equal(plan.deliver[1].xp, 500)
        equal(ids(plan.pickup), "3")
        equal(ids(plan.groups[1].steps), "4")
        equal(plan.total, 3)
    end)

    test("offered quests keep their number without counting as under way", function()
        local details = addon.RewardExperience.details({
            zones = {
                {
                    kind = "zone",
                    goal = "level",
                    id = 1411,
                    name = "Durotar",
                    level = { 1, 12 },
                    examples = {
                        { id = 837, name = "Encroachment", catalogued = true },
                        { id = 788, name = "Cutting Teeth", offered = true },
                        { id = 789, name = "Sting of the Scorpid" },
                    },
                },
            },
        }, 1411)
        local evidence = {}
        for index, quest in ipairs(details) do
            evidence[index] = quest.id .. quest.evidence
        end
        equal(table.concat(evidence, " "), "837catalogued 788suggested 789active")
    end)
end
