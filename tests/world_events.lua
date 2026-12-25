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
            assert(guide.name and guide.native and guide.cover and guide.summary, key)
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
