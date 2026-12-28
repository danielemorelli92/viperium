return function(addon, test, equal)
    local Events, Date = addon.WorldEvents, addon.CalendarDate
    local keys = { "winterVeil", "darkmoonFaire", "fishingContest", "lunarFestival", "loveInTheAir" }

    local function rome(text)
        return assert(Date.parseRome(text), text)
    end

    local function running(text)
        local names = {}
        for index, row in ipairs(Events.active(rome(text))) do
            names[index] = row.key .. (row.away and "/away" or "")
        end
        return table.concat(names, " ")
    end

    test("World events run only between their hours", function()
        equal(running("15/12/2026 05:59"), "")
        equal(running("15/12/2026 06:00"), "winterVeil")
        equal(running("01/01/2027 12:00"), "winterVeil")
        equal(running("02/01/2027 06:00"), "")
        equal(running("20/12/2027 12:00"), "winterVeil")
        -- The Faire: from the Monday after the first Saturday, for a week.
        equal(running("07/12/2026 04:00"), "darkmoonFaire")
        equal(running("04/01/2027 03:59"), "")
        equal(running("04/01/2027 04:00"), "darkmoonFaire/away")
        equal(running("11/01/2027 04:00"), "")
        equal(running("03/05/2027 04:00"), "darkmoonFaire/away")
        equal(running("07/06/2027 04:00"), "darkmoonFaire")
        -- The contest: every Sunday, also while a feast is on.
        equal(running("27/12/2026 13:59"), "winterVeil")
        equal(running("27/12/2026 14:00"), "fishingContest winterVeil")
        equal(running("27/12/2026 17:00"), "winterVeil")
        equal(running("02/02/2027 10:00"), "lunarFestival")
        equal(running("12/02/2027 12:00"), "darkmoonFaire loveInTheAir lunarFestival")
        equal(running("16/02/2027 10:00"), "")
        equal(#Events.active(nil), 0)
    end)

    test("World event guides are complete", function()
        for _, key in ipairs(keys) do
            local guide = assert(Events.guide(key), key)
            assert(addon.L.worldEventShort[key], key)
            assert(guide.name and guide.native and guide.cover and guide.summary and guide.intro, key)
            for _, item in ipairs(guide.rewards) do
                local where = key .. " " .. tostring(item[2])
                assert(addon.Profile.id(item[1]) and item.note, where)
                assert(addon.L.worldEventKinds[item.kind] and guide.sections[item.section], where)
                assert(not item.quest or guide.quests[item.quest], where)
            end
            for _, section in ipairs(guide.sections) do
                assert(section.name and #section.blocks > 0, key)
                for _, block in ipairs(section.blocks) do
                    local where = key .. " " .. section.name .. " " .. tostring(block.card or block.step)
                    assert(block.card and block.text or block.step or block.title or block.text, where)
                    local place = block.place
                    if place then
                        assert(addon.isInteger(place[1], 1411, 1458), where)
                        assert(place[2] > 0 and place[2] < 100 and place[3] > 0 and place[3] < 100, where)
                    end
                    for _, item in ipairs(block.items or {}) do
                        assert(addon.Profile.id(item[1]) and type(item[2]) == "string", where)
                    end
                end
            end
        end
    end)

    test("World event quests follow level, date and journal", function()
        local done, active = {}, {}
        local platform = {
            api = {
                C_QuestLog = {
                    IsQuestFlaggedCompleted = function(id)
                        return done[id] == true
                    end,
                    IsOnQuest = function(id)
                        return active[id] == true
                    end,
                },
            },
            read = function(_, method, ...)
                return method(...)
            end,
        }
        local function left(text, level)
            local at = rome(text)
            local count = Events.remaining(platform, Events.active(at)[1], level, at)
            return count
        end
        equal(left("20/12/2026 12:00", 1), 1)
        equal(left("20/12/2026 12:00", 60), 9)
        equal(left("26/12/2026 12:00", 60), 14)
        equal(left("01/01/2027 12:00", 60), 14)
        done[6961], active[6962] = true, true
        equal(left("26/12/2026 12:00", 60), 13)
        local at = rome("26/12/2026 12:00")
        local event = Events.active(at)[1]
        local function status(quest, level)
            return Events.status(platform, event, { quest = quest, level = 10 }, level, at)
        end
        equal(status(6961, 60), "done")
        equal(status(6962, 60), "active")
        equal(status(1, 9), "level")
        equal(status(1, nil), "todo")
    end)

    test("World event rewards suit class, level and professions", function()
        local done, held, asked = {}, {}, {}
        local platform = {
            api = {
                C_QuestLog = {
                    IsQuestFlaggedCompleted = function(id)
                        return done[id] == true
                    end,
                },
                C_Item = {
                    GetItemInfo = function(id)
                        return "", nil, 1, 1, asked[id]
                    end,
                    GetItemCount = function(id)
                        return held[id] or 0
                    end,
                },
            },
            read = function(_, method, ...)
                if method then
                    return method(...)
                end
            end,
        }
        local function rewards(text, member, ranks)
            local at = rome(text)
            local now, later = Events.rewards(platform, Events.active(at)[1], member, ranks or {}, at)
            local states, levels = {}, {}
            for index, row in ipairs(now) do
                states[row.item[1]], states[index] = row.state, row.item[1]
            end
            for _, row in ipairs(later) do
                levels[row.item[1]] = row.level
            end
            return states, levels
        end
        local feast, fair = "26/12/2026 12:00", "05/01/2027 12:00"
        local now, later = rewards(feast, { level = 12, classID = 7 })
        equal(now[21328], "todo")
        equal(now[21301], nil)
        equal(later[21301], 20)
        equal(now[34261], nil) -- No Tailoring.
        equal(rewards(feast, { level = 12, classID = 7 }, { [197] = 40 })[34261], "todo")
        equal(rewards("20/12/2026 12:00", { level = 60, classID = 7 })[21301], "soon")
        -- A present already opened and a toy in the bags go last.
        done[8768], held[21328] = true, 1
        now = rewards(feast, { level = 60, classID = 7 })
        equal(now[21301], "done")
        equal(now[21328], "done")
        equal(now[now[#now]], "done")
        equal(now[now[1]], "todo")
        -- By class, and by the level the client reads on the item.
        equal(rewards(fair, { level = 60, classID = 1 })[19426], nil)
        equal(rewards(fair, { level = 60, classID = 8 })[19426], "todo")
        equal(rewards(fair, { level = 60, classID = 8 })[19491], nil)
        asked[11026] = 30
        now, later = rewards(fair, { level = 20, classID = 8 })
        equal(now[11026], nil)
        equal(later[11026], 30)
        -- A roster not read yet leaves nothing out by class or level.
        equal(rewards(fair, nil)[19426], "todo")
    end)

    test("The next events come in order and leave out those running", function()
        local rows = addon.WorldEvents.upcoming(rome("26/12/2026 12:00"))
        local names = {}
        for index, row in ipairs(rows) do
            names[index] = row.key
            assert(row.start > rome("26/12/2026 12:00") and row.finish > row.start)
            assert(index == 1 or row.start >= rows[index - 1].start)
        end
        equal(table.concat(names, " "), "fishingContest darkmoonFaire lunarFestival loveInTheAir")
        -- During the contest the next one is not listed twice.
        for _, row in ipairs(addon.WorldEvents.upcoming(rome("27/12/2026 15:00"))) do
            assert(row.key ~= "fishingContest")
        end
    end)

    test("The page of world events exists only while one runs", function()
        local active, at = addon.activeCore, rome("26/12/2026 12:00")
        addon.activeCore = {
            platform = {
                serverTime = function()
                    return at
                end,
            },
        }
        equal(addon.pageAvailable("worldEvents"), true)
        at = rome("03/01/2027 12:00")
        equal(addon.pageAvailable("worldEvents"), false)
        addon.activeCore = active
    end)
end
