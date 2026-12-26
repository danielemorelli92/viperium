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

    test("the quests ahead leave out finished ones and set apart those taken", function()
        local done, log = {}, {}
        local platform = {
            api = {
                C_QuestLog = {
                    IsQuestFlaggedCompleted = function(id)
                        return done[id] == true
                    end,
                    IsOnQuest = function(id)
                        return log[id] == true
                    end,
                },
            },
            read = function(_, method, ...)
                return method and method(...)
            end,
        }
        local ahead, taken = Catalogue.ahead(platform, "ragefireChasm")
        equal(#ahead, 6)
        equal(#taken, 0)
        done[5723], log[5761] = true, true
        ahead, taken = Catalogue.ahead(platform, "ragefireChasm")
        equal(#ahead, 4)
        equal(taken[1].id, 5761)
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
