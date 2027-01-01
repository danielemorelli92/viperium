local addon, World, equal, test = ...
local Facts, Route = addon.QuestFacts, addon.QuestRoute

test("the facts of a quest say what it gives, how hard it is and whom it is done on", function()
    local apes = Facts.read(4289)
    equal(apes.level, 55)
    equal(apes.xp, 5650)
    equal(apes.elite, false)
    equal(apes.names[1], "Un'Goro Gorilla")
    equal(Facts.read(4503).spread, true)
    equal(Facts.read(999999999), nil)
end)

test("a quest gives a fifth less for each level past five, never under a tenth", function()
    equal(Facts.share(55, 55), 1)
    equal(Facts.share(55, 50), 1)
    equal(Facts.share(55, 49), 0.8)
    equal(Facts.share(55, 46) < 0.21, true)
    equal(Facts.share(55, 40), 0.1)
    equal(Facts.share(55, nil), 1)
    -- The client may tell it in full or already without the share.
    equal(Facts.worth(4289, 61, nil, 5650), 4520)
    equal(Facts.worth(4289, 61, nil, 4520), 4520)
    equal(Facts.worth(999999999, 61, 60), nil)
end)

local function task(quest, kind, x, y, ...)
    return { quest = quest, kind = kind, x = x, y = y, after = { ... } }
end

local function told(stops)
    local parts = {}
    for index, stop in ipairs(stops) do
        local names = {}
        for place, one in ipairs(stop.tasks) do
            names[place] = one.kind .. one.quest
        end
        parts[index] = table.concat(names, "+")
    end
    return table.concat(parts, " ")
end

test("the way of a zone joins who stands together and hands in after the work", function()
    local one, two = task(1, "work", 60, 77), task(2, "work", 30, 40)
    local back = task(1, "hand", 72, 76, one)
    local follow = task(3, "take", 71, 75, back)
    local hunt = task(3, "work", 80, 50, follow)
    local stops = Route.plan(
        { two, task(2, "hand", 71, 76, two), one, back, follow, hunt, task(3, "hand", 72, 76, hunt) },
        { x = 62, y = 78 }
    )
    equal(told(stops), "work1 work2 hand1+take3 work3 hand3+hand2")
end)

test("the stop under way stays the first one", function()
    local far, near = task(1, "work", 10, 10), task(2, "work", 80, 80)
    local from = { x = 79, y = 79 }
    equal(told(Route.plan({ far, near }, from)), "work2 work1")
    equal(told(Route.plan({ far, near }, from, far)), "work1 work2")
end)

test("the way is never much longer than the shortest one", function()
    local seed = 7
    local function random(limit)
        seed = (seed * 1103515245 + 12345) % 2147483648
        return seed % limit
    end
    local function shortest(tasks, from)
        local best = math.huge
        local done = {}
        local function go(here, way, left)
            if way >= best then
                return
            elseif left == 0 then
                best = way
                return
            end
            for _, one in ipairs(tasks) do
                local free = not done[one] and (not one.after[1] or done[one.after[1]])
                if free then
                    done[one] = true
                    go(one.at, way + Route.distance(here, one.at), left - 1)
                    done[one] = nil
                end
            end
        end
        go(from, 0, #tasks)
        return best
    end
    local worst, sum = 0, 0
    for _ = 1, 60 do
        local tasks, camp = {}, { x = random(100), y = random(100) }
        for quest = 1, 4 do
            local work = task(quest, "work", random(100), random(100))
            tasks[#tasks + 1] = work
            tasks[#tasks + 1] = task(quest, "hand", camp.x, camp.y, work)
        end
        local from = { x = random(100), y = random(100) }
        local stops, way = Route.plan(tasks, from)
        local count = 0
        for _, stop in ipairs(stops) do
            count = count + #stop.tasks
        end
        equal(count, 8)
        local ratio = way / shortest(tasks, from)
        worst, sum = math.max(worst, ratio), sum + ratio
    end
    equal(sum / 60 < 1.05, true, sum / 60)
    equal(worst < 1.35, true, worst)
end)

-- A character of level 54 in Un'Goro Crater with the quests of `journal` ({ id,
-- title, objectives, ready }), which the test changes as the game would.
local function crater(journal)
    local world = World.new()
    local player = world:player("Scout", 1)
    player.classID, player.raceID, player.level = 3, 8, 54
    local core = world:connect(player)
    local api = core.platform.api
    core.slices = addon.Slices.new(core.platform, { SetScript = function() end })
    local game = {
        journal = journal,
        world = world,
        core = core,
        api = api,
        done = {},
        zone = 1449,
        x = 0.7,
        y = 0.76,
    }
    local function entry(id)
        for _, quest in ipairs(journal) do
            if quest.id == id then
                return quest
            end
        end
    end
    api.UnitLevel = function()
        return player.level
    end
    api.UnitFactionGroup = function()
        return "Horde"
    end
    api.Enum.UIMapType = { Zone = 3 }
    api.C_Map = {
        GetBestMapForUnit = function()
            return game.zone
        end,
        GetMapInfo = function(id)
            return { mapID = id, name = "Zone " .. id, mapType = 3, parentMapID = 1414 }
        end,
        GetPlayerMapPosition = function(id)
            return id == game.zone
                    and {
                        GetXY = function()
                            return game.x, game.y
                        end,
                    }
                or nil
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #journal
        end,
        GetInfo = function(index)
            local quest = journal[index]
            return quest and { title = quest.title, questID = quest.id, level = quest.level or 54 }
        end,
        GetTitleForQuestID = function(id)
            return "Quest " .. id
        end,
        IsOnQuest = function(id)
            return entry(id) ~= nil
        end,
        IsQuestFlaggedCompleted = function(id)
            return game.done[id] == true
        end,
        ReadyForTurnIn = function(id)
            return entry(id).ready == true
        end,
        GetQuestObjectives = function(id)
            return entry(id) and entry(id).objectives or {}
        end,
        GetMaxNumQuestsCanAccept = function()
            return 40
        end,
    }
    function game.changed()
        core.activities:journalChanged()
        core.tours:journalChanged()
    end
    -- Until nothing is being worked out any more.
    function game.settle()
        local state
        for _ = 1, 200 do
            world:step(0.5)
            core.activities:snapshot()
            state = core.tours:tick()
            while #core.slices.jobs > 0 do
                core.slices:pump()
            end
        end
        return state
    end
    return game
end

local function names(round)
    local parts = {}
    for index, stop in ipairs(round.stops) do
        local words = {}
        for place, line in ipairs(stop.lines) do
            words[place] = line.kind .. line.quest
        end
        parts[index] = stop.number .. ":" .. table.concat(words, "+")
    end
    return table.concat(parts, " ")
end

-- The journal with one quest of the crater, whose first one is handed in.
local function hunting()
    local scent = {
        id = 4291,
        title = "The Scent of Lar'korwi",
        objectives = {
            { type = "item", text = "Ravasaur Pheromone Gland: 0/2", numFulfilled = 0, numRequired = 2 },
        },
    }
    local game = crater({ scent })
    game.done[4290] = true
    game.settle()
    return game, scent
end

test("a round takes what is worth it, hands in after the work and goes on by itself", function()
    local game, scent = hunting()
    local tours = game.core.tours
    equal(tours:zones()[1].id, 1449)
    -- On the page before anybody follows it.
    tours:read(1449)
    game.settle()
    equal(names(tours:read(1449)):find("work4291", 1, true) ~= nil, true)
    equal(tours:start(1449), true)
    local state = game.settle()
    equal(state.kind, "stop")
    local words, total = names(state.round), state.round.total
    equal(state.stop.number, 1)
    equal(state.stop.title, "Torwa Pathfinder")
    -- What follows the quest of the journal is in the round too, after it.
    equal(words:find("hand4291+take4292", 1, true) ~= nil, true, words)
    equal(words:find("work4291", 1, true) < words:find("hand4291", 1, true), true)
    for _, mission in ipairs(state.round.row.refused) do
        equal(words:find(tostring(mission.id), 1, true), nil)
    end
    -- Nothing happens: the same round, not another one.
    equal(game.settle().round, state.round)

    -- A creature killed changes the count and not the way.
    scent.objectives[1].numFulfilled = 1
    game.changed()
    state = game.settle()
    equal(names(state.round), words)
    -- The quests of the first stop are taken: on to the second one.
    for _, line in ipairs(state.stop.lines) do
        equal(line.kind, "take")
        table.insert(game.journal, {
            id = line.quest,
            title = "Quest " .. line.quest,
            objectives = { { type = "monster", text = "Killed: 0/5", numFulfilled = 0, numRequired = 5 } },
        })
    end
    game.changed()
    state = game.settle()
    equal(state.stop.number, 2)
    equal(state.round.total, total)
    equal(state.round.done, 1)
end)

test("a stop skipped goes last, skipped again it leaves the round and can come back", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    local state = game.settle()
    local quest, skipped = state.stop.lines[1].quest, {}
    for _, line in ipairs(state.stop.lines) do
        skipped[line.quest] = true
    end
    equal(tours:skip(), true)
    state = game.settle()
    equal(state.round.done, 0)
    equal(skipped[state.stop.lines[1].quest], nil)
    local begun = false
    for _, stop in ipairs(state.round.stops) do
        for _, line in ipairs(stop.lines) do
            begun = begun or skipped[line.quest] == true
            -- After them only what waits for them.
            equal(begun and not skipped[line.quest] and line.mission.before[1] == nil, false)
        end
    end
    for _ = 1, 30 do
        if state.stop.lines[1].quest == quest then
            break
        end
        tours:skip()
        state = game.settle()
    end
    tours:skip()
    state = game.settle()
    local out
    for _, mission in ipairs(state.round.out) do
        out = out or mission.id == quest
    end
    equal(out, true)
    tours:restore(quest)
    state = game.settle()
    equal(names(state.round):find("take" .. quest, 1, true) ~= nil, true)
end)

test("the window stays away out of the zone and comes back where it was", function()
    local game = hunting()
    local tours = game.core.tours
    game.zone = 1446
    tours:start(1449)
    -- On the way there it already says where to go.
    local state = game.settle()
    equal(state.kind, "stop")
    game.zone = 1449
    state = game.settle()
    local words = names(state.round)
    game.zone = 1446
    equal(game.settle(), nil)
    game.zone = 1449
    -- After a /reload the saved round goes on with the same way.
    tours:reset()
    equal(names(game.settle().round), words)
    tours:stop()
    equal(game.settle(), nil)
end)

test("a quest taken on one's own joins the round, one abandoned leaves it", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    game.settle()
    local own = {
        id = 3882,
        title = "Roll the Bones",
        objectives = { { type = "item", text = "Dinosaur Bone: 0/8", numFulfilled = 0, numRequired = 8 } },
    }
    table.insert(game.journal, own)
    game.changed()
    local state = game.settle()
    -- Its bones are everywhere: they are found meanwhile.
    equal(#state.round.meanwhile, 1)
    equal(state.round.meanwhile[1].mission.id, 3882)
    equal(names(state.round):find("work3882", 1, true), nil)
    equal(names(state.round):find("hand3882", 1, true) ~= nil, true)
    table.remove(game.journal)
    game.changed()
    state = game.settle()
    equal(names(state.round):find("3882", 1, true), nil)
end)

test("what gives a fifth or less is for the end, and only that quest is abandoned", function()
    local game = hunting()
    local tours = game.core.tours
    -- Level 44 in Tanaris for who is 54.
    table.insert(game.journal, {
        id = 2875,
        title = "WANTED: Andre Firebeard",
        level = 45,
        objectives = { { type = "item", text = "Firebeard's Head: 0/1", numFulfilled = 0, numRequired = 1 } },
    })
    game.changed()
    game.settle()
    local rows = tours:leaves()
    equal(#rows, 1)
    equal(rows[1].id, 2875)
    local log, selected, chosen, gone = game.api.C_QuestLog, 4291, nil, {}
    log.GetSelectedQuest = function()
        return selected
    end
    log.SetSelectedQuest = function(id)
        selected = id
    end
    log.SetAbandonQuest = function()
        chosen = selected
    end
    log.GetAbandonQuest = function()
        return chosen
    end
    log.AbandonQuest = function()
        gone[#gone + 1] = chosen
    end
    equal(tours:canAbandon(2875), true)
    equal(tours:abandon(2875), true)
    equal(#gone, 1)
    equal(gone[1], 2875)
    equal(selected, 4291)
    -- The client holds another one: nothing is abandoned.
    log.SetAbandonQuest = function() end
    chosen = 4291
    equal(tours:abandon(2875), false)
    equal(#gone, 1)
    tours:keep(2875)
    equal(#tours:leaves(), 0)
end)
