return function(addon, test, equal)
    local Quests, Guide = addon.ClassGuideQuests, addon.ClassGuide
    -- The races of the Horde that can be each class; 34 are the Skyborne.
    local races = { 2, 5, 6, 8, 34 }

    local function text(value, longest, where)
        assert(type(value) == "string" and #value > 0, where .. " without a text")
        assert(#value <= longest, where .. " too long: " .. #value)
    end

    local function known(quest)
        return addon.QuestPlaces.start(quest) or addon.QuestPlaces.finish(quest)
    end

    local function checkGroup(group, where)
        assert(group == nil or Quests.groups[group], where .. " group")
    end

    local function checkStep(classID, steps, index, where)
        local step = steps[index]
        for _, id in ipairs(Quests.ids(step)) do
            assert(known(id), where .. " quest without a place " .. id)
        end
        text(step[2], 80, where .. " name")
        text(step[3], 320, where)
        for _, line in ipairs({ step.warn or false, step.lost or false }) do
            assert(not line or #line > 0 and #line <= 220, where .. " warn or lost too long")
        end
        for _, part in ipairs(step.parts or {}) do
            text(part, 240, where .. " part")
        end
        checkGroup(step.group, where)
        for _, item in ipairs(step.items or {}) do
            assert(addon.isInteger(item[1], 1, 9999999) and addon.isInteger(item[2], 1, 1000), where)
        end
        for _, spell in ipairs(step.spells or {}) do
            assert(
                Quests.spell({ api = {} }, classID, spell) ~= "",
                where .. " spell without a name " .. spell
            )
        end
        for _, pin in ipairs(step.pins or {}) do
            assert(addon.isInteger(pin[1], 1, 99999), where .. " map")
            assert(pin[2] >= 0 and pin[2] <= 100 and pin[3] >= 0 and pin[3] <= 100, where .. " pin")
            text(pin[4], 60, where .. " pin")
        end
        for _, before in ipairs(step.after or {}) do
            assert(before < index and steps[before], where .. " after " .. before)
        end
        assert(not step.dungeon or addon.DungeonData.instances[step.dungeon], where .. " dungeon")
        assert(not step.boss or addon.DungeonData.bossPortraits[step.boss], where .. " boss")
    end

    test("The class quests follow the format of ClassGuideQuests.lua", function()
        for _, classID in ipairs(Guide.classes()) do
            local data, seen = assert(Quests.get(classID), "class " .. classID), {}
            for _, chain in ipairs(data.chains) do
                local where = classID .. " " .. tostring(chain.id)
                assert(type(chain.id) == "string" and not seen[chain.id], where .. " id")
                seen[chain.id] = true
                text(chain.name, 40, where .. " name")
                text(chain.about, 320, where .. " about")
                assert(addon.isInteger(chain.level, 1, 60), where .. " level")
                assert(chain.group, where .. " group")
                checkGroup(chain.group, where)
                assert(chain.icon.spell or chain.icon.item, where .. " icon")
                assert(#chain.rewards > 0, where .. " rewards")
                for _, reward in ipairs(chain.rewards) do
                    local kinds = (reward.spell and 1 or 0)
                        + (reward.item and 1 or 0)
                        + (reward.icon and 1 or 0)
                    equal(kinds, 1)
                    text(reward[1], 160, where .. " reward")
                    if reward.spell then
                        local name = Quests.spell({ api = {} }, classID, reward.spell)
                        assert(name ~= "", where .. " spell without a name " .. reward.spell)
                    end
                end
                for _, row in ipairs(chain.bring or {}) do
                    assert(addon.isInteger(row.item, 1, 9999999), where .. " bring")
                    text(row[1], 160, where .. " bring")
                end
                for _, tip in ipairs(chain.tips or {}) do
                    text(tip, 220, where .. " tip")
                end
                assert((chain.steps == nil) ~= (chain.paths == nil), where .. " steps or paths")
                for number, path in ipairs(chain.paths or { chain }) do
                    local quests = {}
                    assert(not chain.paths or #path.races > 0, where .. " races of path " .. number)
                    for index, step in ipairs(path.steps) do
                        local place = ("%s path %d step %d"):format(where, number, index)
                        checkStep(classID, path.steps, index, place)
                        for _, id in ipairs(Quests.ids(step)) do
                            assert(not quests[id], place .. " twice " .. id)
                            quests[id] = true
                        end
                    end
                end
            end
        end
    end)

    test("Each race sees its own way to a class quest", function()
        local found = 0
        for _, race in ipairs(races) do
            for _, row in ipairs(Quests.list(1, race)) do
                if row.chain.id == "defensive" then
                    found = found + 1
                    equal(#row.paths, 1)
                    equal(row.paths[1].steps[1][1], race == 5 and 1818 or race == 34 and 94003 or 1505)
                end
            end
        end
        equal(found, #races)
    end)

    test("The progress of a class quest follows the journal", function()
        local done, active = { [1505] = true }, {}
        local platform = {
            api = {
                C_QuestLog = {
                    IsQuestFlaggedCompleted = function(id)
                        return done[id] == true
                    end,
                    IsOnQuest = function(id)
                        return active[id] ~= nil
                    end,
                    ReadyForTurnIn = function(id)
                        return active[id] == "ready"
                    end,
                    IsComplete = function(id)
                        return active[id] == "ready"
                    end,
                    GetQuestObjectives = function()
                        return { {} }
                    end,
                },
            },
            read = function(_, call, ...)
                return call and call(...)
            end,
        }
        local row = Quests.find(1, 2, 1498)
        local function states(level)
            local rows, finished, current = Quests.progress(platform, row.chain, row.paths[1].steps, level)
            local list = {}
            for index = 1, 4 do
                list[index] = rows[index].state
            end
            return table.concat(list, " "), finished, current
        end
        local text1, finished, current = states(10)
        equal(text1, "done offer waiting waiting")
        equal(finished, 1)
        equal(current, 2)
        equal((states(9)), "done level waiting waiting")
        active[1498] = "active"
        equal((states(9)), "done active waiting waiting")
        -- A later quest in the journal proves the ones before it.
        done, active = {}, { [1503] = "ready" }
        equal((states(12)), "done done done ready")
        done = { [1503] = true }
        active = {}
        text1, finished, current = states(12)
        equal(text1, "done done done done")
        equal(finished, 4)
        equal(current, nil)
    end)
end
