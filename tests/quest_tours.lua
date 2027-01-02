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

-- A character of level 54 in Un'Goro Crater, or another one (`who` = { level, race,
-- zone }), with the quests of `journal` ({ id, title, objectives, ready }), which
-- the test changes as the game would.
local function crater(journal, who)
    who = who or {}
    local world = World.new()
    local player = world:player("Scout", 1)
    player.classID, player.raceID, player.level = 3, who.race or 8, who.level or 54
    local core = world:connect(player)
    local api = core.platform.api
    core.slices = addon.Slices.new(core.platform, { SetScript = function() end })
    local game = {
        journal = journal,
        world = world,
        core = core,
        api = api,
        player = player,
        done = {},
        zone = who.zone or 1449,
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
    api.IsInGroup = function()
        return game.grouped == true
    end
    api.InCombatLockdown = function()
        return game.fighting == true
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
            return quest
                and {
                    title = quest.title,
                    questID = quest.id,
                    level = quest.level or 54,
                    suggestedGroup = quest.group,
                }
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
    -- What the player does with a quest: it has one objective, five creatures.
    function game.take(id, more)
        local quest = {
            id = id,
            title = "Quest " .. id,
            objectives = { { type = "monster", text = "Killed: 0/5", numFulfilled = 0, numRequired = 5 } },
        }
        for key, value in pairs(more or {}) do
            quest[key] = value
        end
        journal[#journal + 1] = quest
        game.changed()
        return quest
    end
    function game.finish(id)
        local quest = entry(id)
        quest.ready = true
        for _, objective in ipairs(quest.objectives) do
            objective.numFulfilled, objective.finished = objective.numRequired, true
        end
        game.changed()
    end
    function game.drop(id)
        for index, quest in ipairs(journal) do
            if quest.id == id then
                table.remove(journal, index)
                break
            end
        end
        game.changed()
    end
    function game.hand(id)
        game.done[id] = true
        game.drop(id)
    end
    -- As if all the quests had been done but these, and those under a level.
    function game.only(ids, level)
        local left, levels = {}, {}
        for _, id in ipairs(ids) do
            left[id] = true
        end
        for _, facts in pairs(addon.ZoneQuestData) do
            for _, fact in ipairs(facts) do
                levels[fact.id] = fact.level
            end
        end
        setmetatable(game.done, {
            __index = function(_, id)
                return not left[id] and (not level or (levels[id] or 0) <= level)
            end,
        })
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
            local before = line.mission.before
            equal(begun and not skipped[line.quest] and not (before.any[1] or before.all[1]), false)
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

-- Zones side by side on one continent, forty yards for each hundredth; the
-- player stands in the middle of the one they are in.
local function travels(game)
    local west = { [1449] = 0, [1446] = 20000, [1456] = 60000, [1454] = 90000, [1411] = 90000 }
    local east = { [1420] = 0, [1458] = 0 }
    for _, node in ipairs(addon.JourneyData.flights) do
        if node.net == "kingdoms" then
            east[node.map] = east[node.map] or node.map * 20000
        end
    end
    game.api.CreateVector2D = function(x, y)
        return { x, y }
    end
    local function world(map, x, y)
        return east[map] and 0 or 1, -y * 4000, (east[map] or west[map] or map * 20000) - x * 4000
    end
    game.api.C_Map.GetWorldPosFromMapPos = function(map, point)
        local continent, north, side = world(map, point[1], point[2])
        return continent,
            {
                GetXY = function()
                    return north, side
                end,
            }
    end
    game.api.UnitPosition = function()
        local continent, north, side = world(game.zone, game.x, game.y)
        return north, side, 0, continent
    end
    game.api.GetPlayerFacing = function()
        return 0
    end
    game.api.UnitOnTaxi = function()
        return game.flying == true
    end
end

local function legs(way)
    local parts = {}
    for index, leg in ipairs(way.legs) do
        parts[index] = leg.kind .. (leg.to and " " .. (leg.to.town or leg.to.place) or "")
    end
    return table.concat(parts, ", ")
end

test("out of the zone the round says how to get there, and goes on once there", function()
    local game = hunting()
    local tours, pins = game.core.tours, {}
    travels(game)
    game.zone = 1456
    game.x, game.y = 0.5, 0.5
    local lead = addon.WorldMap.lead
    addon.WorldMap.lead = function(_, map, x, _, label, _, detail)
        pins[#pins + 1] = { map, x, label, detail }
    end
    local ok, problem = pcall(function()
        tours:start(1449)
        local state = game.settle()
        equal(state.kind, "travel")
        equal(legs(state.way), "flight Marshal's Refuge, walk")
        equal(pins[#pins][1], 1456)
        equal(pins[#pins][3], "Tal")
        equal(pins[#pins][4], addon.L.tours.by.flight .. " Marshal's Refuge")
        local rows = addon.QuestTourWords.way(game.core.platform, state.way)
        equal(rows[1].text, "Marshal's Refuge")
        equal(rows[2].muted, true)
        -- In flight the zones below change nothing.
        game.flying, game.zone = true, 1446
        state = game.settle()
        equal(state.way.flying, true)
        equal(legs(state.way), "flight Marshal's Refuge, walk")
        -- It comes to the north of the crater: the round begins there.
        game.flying, game.zone = false, 1449
        game.x, game.y = 0.45, 0.06
        state = game.settle()
        equal(state.kind, "stop")
        equal(pins[#pins][1], 1449)
        local words = names(state.round)
        -- Away in the middle of it: the way back, and the same round.
        game.zone = 1456
        equal(game.settle().kind, "travel")
        game.zone = 1449
        -- After a /reload too.
        tours:reset()
        equal(names(game.settle().round), words)
    end)
    addon.WorldMap.lead = lead
    assert(ok, problem)
    tours:stop()
    equal(game.settle(), nil)
end)

test("the details of a quest say whom to kill, who leaves what and what to use", function()
    local Details = addon.QuestDetails
    local bounty = Details.read(1707)
    equal(bounty.parts[1].name, "Wastewander Water Pouch")
    equal(bounty.parts[1].from.name, "Wastewander Shadow Mage")
    equal(bounty.parts[1].goods, true)
    equal(bounty.parts[1].leaves[5618], true)
    equal(Details.read(1690).parts[2].from.level, "40-41")
    equal(#Details.read(3786).uses, 3)
    equal(#Details.read(3786).steps, 3)
    equal(#Details.read(4491).warnings, 1)
    equal(#Details.read(999999999).parts, 0)
    -- Each objective of the client goes to what the data asks for.
    local thief = { type = "monster", text = "Wastewander Thief slain", have = 1, need = 10 }
    local bandit = { type = "monster", text = "Wastewander Bandit slain", have = 2, need = 10 }
    equal(Details.asked(1690, { bandit, thief })[2].objective, thief)
end)

test("the window tells who is only to be killed from who must leave something", function()
    local Deeds, texts = addon.QuestTourDeeds, addon.L.tours
    equal(Deeds.aim({ act = "kill", need = 15 }).text, texts.aims.kill)
    equal(Deeds.aim({ act = "kill", need = 15 }).item, nil)
    equal(Deeds.aim({ act = "kill" }).text, texts.aims.killOne)
    local drop = Deeds.aim({ act = "collect", npc = 9163, item = 11830, need = 8 })
    equal(drop.text, texts.aims.drop)
    equal(drop.item, 11830)
    equal(Deeds.aim({ act = "collect", npc = 9163, item = 11830, need = 1 }).text, texts.aims.dropOne)
    -- From the ground or from a merchant nobody is killed.
    equal(Deeds.aim({ act = "collect", item = 11830, need = 8 }), nil)
    equal(Deeds.aim({ act = "find" }), nil)
end)

test("what there is to do at a stop is an action, a name and its quest", function()
    local Deeds = addon.QuestTourDeeds
    local platform = addon.Platform.new({
        C_QuestLog = {
            GetQuestObjectives = function(id)
                return id == 1690
                        and {
                            {
                                type = "monster",
                                text = "Wastewander Bandit slain",
                                numFulfilled = 3,
                                numRequired = 10,
                            },
                            { type = "monster", text = "Wastewander Thief slain", finished = true },
                        }
                    or {
                        {
                            type = "item",
                            text = "Wastewander Water Pouch",
                            numFulfilled = 0,
                            numRequired = 5,
                        },
                    }
            end,
        },
    })
    local justice = { id = 1690, name = "Wastewander Justice" }
    local bounty = { id = 1707, name = "Water Pouch Bounty" }
    local round = { row = { missions = { justice, bounty } }, meanwhile = {} }
    local stop = { tasks = { { kind = "work", quest = 1690, index = 1, mission = justice } } }
    local deeds = Deeds.at(platform, round, stop)
    equal(#deeds.now, 1)
    equal(Deeds.verb(deeds.now[1]), "Uccidine altri 7")
    equal(deeds.now[1].name, "Wastewander Bandit")
    equal(deeds.now[1].mission, justice)
    -- The bandits leave what the other quest asks for.
    equal(Deeds.line(deeds.same[1]), "Raccogli 5 Wastewander Water Pouch")
    equal(deeds.same[1].mission, bounty)
    -- Without details there is the name that the round knows.
    local unknown = { id = 999999999, name = "Something" }
    local seed = { kind = "work", quest = 999999999, target = "Seed", asks = "item", mission = unknown }
    equal(Deeds.at(platform, round, { tasks = { seed } }).now[1].act, "collect")
end)

test("before leaving for a zone the round says what to take from the bank and what can be bought", function()
    local game = crater({
        {
            id = 3786,
            title = "Morrowgrain Research",
            objectives = { { type = "item", text = "Morrowgrain: 0/10", numFulfilled = 0, numRequired = 10 } },
        },
        {
            id = 9052,
            title = "Bloodpetal Poison",
            objectives = {
                { type = "item", text = "Gorishi Sting: 0/8", numFulfilled = 0, numRequired = 8 },
                { type = "item", text = "Bloodcap: 8/8", numFulfilled = 8, numRequired = 8, finished = true },
            },
        },
    })
    travels(game)
    game.only({ 3786, 9052 })
    game.zone, game.x, game.y = 1456, 0.5, 0.5
    local bags, bank = { [11020] = 1 }, { [11022] = 20 }
    game.api.GetItemCount = function(item, all)
        return (bags[item] or 0) + (all and bank[item] or 0)
    end
    game.core.prices = {
        auction = function(_, item)
            return item == 22435 and { price = 1250, age = 0 } or nil
        end,
    }
    local pins, lead = {}, addon.WorldMap.lead
    addon.WorldMap.lead = function(_, map, _, _, label)
        pins[#pins + 1] = { map, label }
    end
    local ok, problem = pcall(function()
        local tours = game.core.tours
        game.settle()
        tours:start(1449)
        local state = game.settle()
        equal(state.kind, "prepare")
        local function listed()
            local rows = {}
            for index, row in ipairs(state.pack.rows) do
                rows[index] = row.item .. row.state
            end
            return table.concat(rows, " ")
        end
        equal(listed(), "11022bank 22435missing 11020have")
        equal(state.pack.rows[2].price, 1250)
        equal(state.pack.rows[2].left, 8)
        equal(pins[#pins][1], 1456)
        equal(pins[#pins][2], state.pack.place.npc)
        -- Taken from the bank: what can be bought is left, and the player chooses.
        bags[11022], bank[11022] = 20, 0
        state = game.settle()
        equal(listed(), "22435missing 11020have 11022have")
        -- Until they have, the arrow stays on the way to the zone.
        equal(state.pack.place, nil)
        equal(pins[#pins][2], "Tal")
        tours:choose(22435, "buy")
        state = game.settle()
        equal(state.pack.rows[1].state, "buy")
        equal(pins[#pins][2], "Auctioneer Stampi")
        tours:choose(22435, "own")
        state = game.settle()
        equal(state.kind, "travel")
        -- Once in the zone nothing sends back.
        tours:choose(22435, "buy")
        game.zone = 1449
        equal(game.settle().kind, "stop")
        game.zone = 1456
        equal(game.settle().kind, "travel")
        -- Another time it can be skipped.
        tours:stop()
        tours:start(1449)
        state = game.settle()
        equal(state.kind, "prepare")
        -- "Salta" on the page is for the stop shown there, not for what to prepare.
        local first = state.round.stops[1].title
        equal(tours:skip(true), true)
        state = game.settle()
        equal(state.kind, "prepare")
        assert(state.round.stops[1].title ~= first)
        equal(tours:skip(), true)
        equal(game.settle().kind, "travel")
    end)
    addon.WorldMap.lead = lead
    assert(ok, problem)
end)

test("what lies in the bank is told at the stop and proposed at every bank on the way", function()
    local game = crater({
        {
            id = 3786,
            title = "Morrowgrain Research",
            objectives = { { type = "item", text = "Morrowgrain: 0/10", numFulfilled = 0, numRequired = 10 } },
        },
    })
    travels(game)
    game.only({ 3786 })
    local bags, bank = {}, { [11040] = 6 }
    local afar = true
    game.api.GetItemCount = function(item, all)
        return (bags[item] or 0) + (all and afar and bank[item] or 0)
    end
    local pins, lead = {}, addon.WorldMap.lead
    addon.WorldMap.lead = function(_, _, _, _, label)
        pins[#pins + 1] = label
    end
    local ok, problem = pcall(function()
        local tours, Deeds = game.core.tours, addon.QuestTourDeeds
        game.settle()
        tours:start(1449)
        local state = game.settle()
        -- Started in the zone: it is the stop, and the window says what the bank has.
        equal(state.kind, "stop")
        local function said()
            return Deeds.bank(
                game.core,
                { act = "collect", item = 11040, have = bags[11040] or 0, need = 10 }
            )
        end
        equal(said(), "In banca ne hai 6")
        bank[11040] = 12
        equal(said(), "In banca ne hai 12: bastano")
        equal(Deeds.bank(game.core, { act = "kill", npc = 1 }), nil)
        -- In Tanaris, far from the town, then in it.
        game.zone, game.x, game.y = 1446, 0.1, 0.9
        equal(game.settle().kind, "travel")
        game.x, game.y = 0.5, 0.3
        state = game.settle()
        equal(state.kind, "prepare")
        equal(state.pack.passing, true)
        equal(#state.pack.rows, 1)
        equal(state.pack.rows[1].take, 10)
        equal(state.pack.place.place, "Gadgetzan")
        equal(pins[#pins], "Gimblethorn")
        -- Taken: the round goes on.
        bags[11040], bank[11040] = 10, 2
        equal(game.settle().kind, "travel")
        -- In a capital, wherever one is in it. What is left there is not proposed again.
        bags[11040], bank[11040] = 0, 12
        game.zone, game.x, game.y = 1456, 0.05, 0.05
        equal(game.settle().kind, "prepare")
        equal(tours:skip(), true)
        equal(game.settle().kind, "travel")
        game.zone, game.x, game.y = 1446, 0.5, 0.3
        equal(game.settle().kind, "travel")
        -- A client that does not count the bank from afar: the last time it was open.
        afar = false
        equal(said(), nil)
        local record = { bank = { containers = { [6] = { slots = { { id = 11040, count = 4 } } } } } }
        local private = game.core.private
        game.core.private = {
            record = function()
                return record
            end,
        }
        equal(said(), "In banca ne hai 4")
        game.core.private = private
    end)
    addon.WorldMap.lead = lead
    assert(ok, problem)
end)

test("the preparation counts an item for all the quests that ask for it, and waits for the client", function()
    local function asks(text, have, need)
        return { type = "item", text = text, numFulfilled = have, numRequired = need }
    end
    local game = crater({
        { id = 3761, title = "Un'Goro Soil", objectives = { asks("Un'Goro Soil: 5/20", 5, 20) } },
        {
            id = 4496,
            title = "Bungle in the Jungle",
            objectives = { asks("Gorishi Scent Gland: 0/1", 0, 1), asks("Un'Goro Soil: 5/20", 5, 20) },
        },
        {
            id = 9052,
            title = "Bloodpetal Poison",
            objectives = { asks("Gorishi Sting: 0/8", 0, 8), asks("Bloodcap: 0/8", 0, 8) },
        },
    })
    travels(game)
    game.only({ 3761, 4496, 9052 })
    game.zone, game.x, game.y = 1456, 0.5, 0.5
    local bags, loaded = { [11018] = 5 }, {}
    game.api.GetItemCount = function(item)
        return bags[item] or 0
    end
    -- What binds when it is picked up is not bought; until it is loaded it is not named.
    game.api.GetItemInfo = function(item)
        if loaded[item] then
            return "Item " .. item, nil, 1, 1, 1, "", "", 20, "", 1, 0, 7, 0, loaded[item]
        end
    end
    local lead = addon.WorldMap.lead
    addon.WorldMap.lead = function() end
    local ok, problem = pcall(function()
        game.settle()
        game.core.tours:start(1449)
        equal(game.settle().kind, "travel")
        loaded[11018], loaded[22435] = 0, 1
        local pack = game.settle().pack
        -- The client counts the same five for both, and only one can have them.
        equal(#pack.rows, 1)
        equal(pack.rows[1].item, 11018)
        equal(pack.rows[1].left, 35)
        bags[11018] = 40
        equal(game.settle().kind, "travel")
    end)
    addon.WorldMap.lead = lead
    assert(ok, problem)
    -- The prices are those of the faction: no neutral auction house.
    for _, place in ipairs(addon.JourneyData.auctions) do
        assert(place.map ~= 1434 and place.map ~= 1446 and place.map ~= 1452, place.place)
    end
end)

test("on the way to the zone another guide keeps the arrow it took", function()
    local game = hunting()
    local tours, map, leads = game.core.tours, addon.WorldMap, {}
    travels(game)
    game.zone = 1456
    game.x, game.y = 0.5, 0.5
    local lead, before = map.lead, map.pointer
    local pointer = { owner = "entrance" }
    function pointer.enabled()
        return true
    end
    function pointer:clear()
        self.owner = nil
    end
    map.pointer = pointer
    map.lead = function(_, zone, _, _, _, owner)
        leads[#leads + 1], pointer.owner = zone, owner
    end
    local ok, problem = pcall(function()
        -- Who starts the round gives it the arrow, from one zone to the next.
        tours:start(1449)
        game.settle()
        game.zone = 1454
        game.settle()
        equal(table.concat(leads, " "), "1456 1454")
        -- «Portami qui» of a dungeon, then other zones and a flight.
        pointer.owner = "entrance"
        for _, zone in ipairs({ 1456, 1446 }) do
            game.zone, game.flying = zone, zone == 1446
            equal(game.settle().kind, "travel")
        end
        game.zone, game.flying = 1454, false
        equal(game.settle().kind, "travel")
        equal(#leads, 2)
        equal(pointer.owner, "entrance")
        -- There, the first stop is pointed at.
        game.zone = 1449
        equal(game.settle().kind, "stop")
        equal(leads[3], 1449)
    end)
    map.lead, map.pointer = lead, before
    assert(ok, problem)
end)

test("the way takes only the flights the character has, and ships between the continents", function()
    local game = hunting()
    travels(game)
    game.zone = 1456
    local journey = game.core.tours.journey
    local basin, glades = { map = 1449, x = 50, y = 50 }, { map = 1420, x = 50, y = 50 }
    equal(legs(journey:way(basin)), "flight Marshal's Refuge, walk")
    local known = { "Thunder Bluff, Mulgore", "Orgrimmar, Durotar", "Gadgetzan, Tanaris", "Somewhere, Else" }
    game.api.NumTaxiNodes = function()
        return #known
    end
    game.api.TaxiNodeName = function(index)
        return known[index]
    end
    game.api.TaxiNodeGetType = function(index)
        return index == 1 and "CURRENT" or index == 4 and "NONE" or "REACHABLE"
    end
    journey:learn()
    equal(legs(journey:way(basin)), "flight Gadgetzan, walk")
    local way = legs(journey:way(glades))
    equal(way, "flight Orgrimmar, zeppelin Undercity, walk")
    -- Who does not say where they are has no way, only the place.
    game.api.UnitPosition = nil
    game.zone = 1454
    equal(journey:way(basin).legs, nil)
    equal(addon.QuestTourWords.way(game.core.platform, {})[1].text, addon.L.tours.ride)
end)

test("a quest done in the round and handed in elsewhere closes it", function()
    local game = hunting()
    local tours = game.core.tours
    travels(game)
    tours:start(1449)
    local state = game.settle()
    local person, tour = addon.QuestTourPlan.person, tours:under()
    addon.QuestTourPlan.person = function(id, role, zone)
        if id == 4291 and role == "finish" then
            return { map = 1446, x = 50, y = 50, npc = "Somebody" }
        end
        return person(id, role, zone)
    end
    local ok, problem = pcall(function()
        game.journal[1].ready = true
        tour.taken[4291] = true
        game.x, game.y = 0.45, 0.1
        local stop = tours:carried(tour)
        equal(stop.zone, 1446)
        equal(stop.lines[1].kind, "hand")
        equal(tours:lead(state.round, stop).kind, "travel")
        game.zone = 1446
        equal(tours:lead(state.round, stop).kind, "stop")
        equal(addon.QuestTours.skippable(stop), true)
        tours.round = { zone = 1449, stops = {}, done = 3, total = 3 }
        equal(tours:skip(), true)
        equal(tours:carried(tour), nil)
    end)
    addon.QuestTourPlan.person = person
    assert(ok, problem)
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

test("room in the journal is made with what is worth the least, and never with what serves", function()
    local game, scent = hunting()
    local tours = game.core.tours
    local function add(id, level, have)
        table.insert(game.journal, {
            id = id,
            title = "Quest " .. id,
            level = level,
            objectives = { { type = "item", text = "Thing", numFulfilled = have or 0, numRequired = 10 } },
        })
    end
    add(2875, 45) -- grey
    add(1707, 44, 9) -- nearly done
    add(4289, 55)
    add(1690, 44)
    game.changed()
    game.settle()
    local function proposed()
        local rows, ids = tours:space(), {}
        for index, mission in ipairs(rows) do
            ids[index] = mission.id
        end
        return table.concat(ids, " "), rows
    end
    local words, rows = proposed()
    assert(words:find("2875", 1, true) and words:find("4289", 1, true), words)
    for index = 2, #rows do
        local function cost(row)
            return (row.xp * (1 + row.part) + (row.ahead or 0)) * (row.elite and 0.5 or 1)
        end
        assert(cost(rows[index - 1]) <= cost(rows[index]), words)
    end
    local taken, limit = tours:places()
    equal(taken, 5)
    equal(limit, 40)
    -- To be handed in: counted, never to be left.
    game.finish(1707)
    game.settle()
    equal(select(2, tours:space()), 1)
    equal(proposed():find("1707", 1, true), nil)
    -- Nor what the player keeps, nor what is of the round under way.
    tours:keep(2875)
    equal(proposed():find("2875", 1, true), nil)
    tours:start(1449)
    game.settle()
    equal(proposed():find("4289", 1, true), nil)
    equal(proposed():find(tostring(scent.id), 1, true), nil)
    -- Without what the client needs nothing is abandoned, and it says so.
    local done, message = tours:drop({ id = 1690, name = "Wastewander Justice" })
    equal(done, false)
    equal(message, addon.L.tours.abandonFailed:format("Wastewander Justice"))
    -- Handed in or gone meanwhile: nothing is asked to the client.
    game.drop(1690)
    tours.abandon = function()
        error("a quest that is not there")
    end
    equal(tours:drop({ id = 1690, name = "Wastewander Justice" }), false)
    game.fighting = true
    equal(select(2, tours:drop({ id = 1690, name = "Wastewander Justice" })), addon.L.why.combat)
end)

-- The quests of a full journal, each with one thing still to do.
local function carried(level, ...)
    local journal = {}
    for index, id in ipairs({ ... }) do
        journal[index] = {
            id = id,
            title = "Quest " .. id,
            level = (Facts.read(id) or {}).level,
            objectives = { { type = "item", text = "Thing", numFulfilled = 0, numRequired = 10 } },
        }
    end
    return crater(journal, { level = level })
end

local function left(game)
    local ids = {}
    for index, mission in ipairs(game.core.tours:space()) do
        ids[index] = mission.id
    end
    return table.concat(ids, " ")
end

test("what the addon itself sends the player to is never to be left", function()
    -- A key, two accesses, a bag, a specialization, what teaches it, a rank of
    -- cooking; 4289 only gives experience.
    local game = carried(57, 5096, 98325, 545, 2681, 5301, 2761, 6610, 4289)
    game.settle()
    equal(left(game), "4289")
    -- A small bag serves the first levels only.
    equal(Facts.serves(791, 10), true)
    equal(Facts.serves(791, 40), false)
    equal(Facts.serves(4289, 57), false)
end)

test("a reward still to be loaded and a standing that is followed keep their quest", function()
    local game = carried(54, 4289, 1690)
    local loaded, api = false, game.api
    api.C_Item = api.C_Item or {}
    api.C_Item.IsItemDataCachedByID = function()
        return loaded
    end
    api.GetNumQuestLogRewards = function(id)
        return id == 4289 and 1 or 0
    end
    api.GetQuestLogRewardInfo = function(_, id)
        return "Piece", 1, 1, 3, true, id == 4289 and 11908 or nil
    end
    game.settle()
    equal(left(game), "1690")
    loaded = true
    game.changed()
    game.settle()
    equal(left(game), "1690 4289")
    -- Wastewander Justice is among the quests of Gadgetzan.
    local guides, ids = addon.Guides.of(game.core), addon.Guides.ids
    addon.Guides.ids = function()
        return { "reputation:369" }
    end
    game.changed()
    game.settle()
    addon.Guides.ids = ids
    equal(guides ~= nil and left(game), "4289")
end)

test("a quest that opens others is worth what comes after it too", function()
    -- Divine Retribution gives little and is the first of a long chain.
    local game = carried(48, 3441, 2875)
    game.settle()
    equal(left(game), "2875 3441")
    local rows = game.core.tours:space()
    equal(rows[2].xp < rows[1].xp, true)
    equal(rows[2].ahead > rows[1].xp, true)
    equal(rows[2].after ~= nil, true)
end)

test("a quest finished or gone before the answer is not abandoned, and it says so", function()
    local game = carried(54, 4289, 1690)
    game.settle()
    local texts, tours = addon.L.tours, game.core.tours
    game.finish(4289)
    equal(select(2, tours:drop({ id = 4289, name = "Apes" })), texts.abandonReady:format("Apes"))
    game.drop(1690)
    equal(select(2, tours:drop({ id = 1690, name = "Justice" })), texts.abandonGone:format("Justice"))
end)

-- Whether a line of a round is there, by its kind and quest: "take4292".
local function has(round, words)
    return names(round):find(words, 1, true) ~= nil
end

test("what follows an abandoned quest leaves the round with it", function()
    local game = hunting()
    game.core.tours:start(1449)
    equal(has(game.settle().round, "take4292"), true)
    game.drop(4291)
    local words = names(game.settle().round)
    equal(words:find("4291", 1, true), nil)
    equal(words:find("4292", 1, true), nil, words)
end)

test("a quest is taken after all those it follows, and only when they are there", function()
    local game = crater({})
    -- Three pylons after the first talk, then what asks for all the three.
    game.only({ 4284, 4285, 4287, 4288, 4321 })
    game.settle()
    local tours = game.core.tours
    tours:start(1449)
    local words = names(game.settle().round)
    for _, id in ipairs({ 4285, 4287, 4288 }) do
        equal(words:find("hand4284", 1, true) < words:find("take" .. id, 1, true), true, words)
        equal(words:find("hand" .. id, 1, true) < words:find("take4321", 1, true), true, words)
    end
    -- One of the three abandoned: the last one waits for another day.
    game.hand(4284)
    for _, id in ipairs({ 4285, 4287, 4288 }) do
        game.take(id)
    end
    game.settle()
    game.drop(4287)
    words = names(game.settle().round)
    equal(words:find("hand4285", 1, true) ~= nil, true, words)
    equal(words:find("4321", 1, true), nil, words)
end)

test("of two quests that exclude each other only one is proposed", function()
    local game = crater({}, { level = 18, race = 2, zone = 1413 })
    game.only({ 6541, 6543 })
    game.settle()
    local missions = game.core.tours:row(1413).missions
    equal(#missions, 1)
    equal(missions[1].id, 6543, "the one that gives more")
end)

test("a skipped quest that is taken all the same is in the round as the others", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    local quest = game.settle().stop.lines[1].quest
    tours:skip()
    game.settle()
    equal(tours:under().skips[quest], 1)
    game.take(quest)
    game.settle()
    equal(tours:under().skips[quest], nil)
    -- Abandoned it is out, also with the next scans.
    game.drop(quest)
    game.settle()
    equal(has(game.settle().round, tostring(quest)), false)
end)

test("the skipped stop whose turn has come stays, whatever joins the round", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    local state = game.settle()
    local quest = state.stop.lines[1].quest
    tours:skip()
    for _ = 1, 30 do
        state = game.settle()
        if state.stop.lines[1].quest == quest then
            break
        end
        tours:skip()
    end
    equal(state.stop.lines[1].quest, quest)
    game.take(3882)
    equal(game.settle().stop.lines[1].quest, quest)
end)

test("the quests of a round stay in it after a /reload and a level", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    local state = game.settle()
    local inside = {}
    for id in names(state.round):gmatch("%a(%d+)") do
        inside[id] = true
    end
    for _, line in ipairs(state.stop.lines) do
        game.take(line.quest)
    end
    game.settle()
    tours:reset()
    game.core.activities:invalidate()
    game.player.level = 55
    local words = names(game.settle().round)
    for _, row in ipairs(tours.round.meanwhile) do
        words = words .. " while" .. row.mission.id
    end
    for id in pairs(inside) do
        equal(words:find("%a" .. id) ~= nil, true, id .. " left " .. words)
    end
end)

test("a round holds twelve quests, and all those to hand in", function()
    local ids, journal = {}, {}
    for _, fact in ipairs(addon.ZoneQuestData[1449]) do
        if fact.start == 1449 then
            ids[#ids + 1] = fact.id
        end
    end
    for index = 1, 20 do
        journal[index] = {
            id = ids[index],
            title = "Quest " .. ids[index],
            ready = index > 15,
            objectives = index <= 15
                    and { { type = "monster", text = "Killed: 0/5", numFulfilled = 0, numRequired = 5 } }
                or {},
        }
    end
    local game = crater(journal)
    game.only({})
    game.settle()
    local ready, others = 0, 0
    for _, mission in ipairs(game.core.tours:row(1449).missions) do
        ready, others = ready + (mission.ready and 1 or 0), others + (mission.ready and 0 or 1)
    end
    equal(ready, 5)
    equal(others, addon.QuestTourPlan.quests)
end)

test("the round followed stays among the zones, also when six others give more", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    game.settle()
    -- Nothing more to take in the crater, and something to hand in all around.
    game.only({ 4291 })
    for zone, facts in pairs(addon.ZoneQuestData) do
        local count = 0
        for _, fact in ipairs(facts) do
            local taker = addon.QuestTourPlan.person(fact.id, "finish", zone)
            if zone ~= 1449 and fact.start == zone and fact.level >= 50 and taker and taker.map == zone then
                count = count + 1
                if count <= 4 and #game.journal < 36 then
                    game.take(fact.id, { ready = true, level = fact.level, objectives = {} })
                end
            end
        end
    end
    game.settle()
    local zones, there = tours:zones(), false
    for _, row in ipairs(zones) do
        there = there or row.id == 1449
    end
    equal(#zones > addon.QuestTourPlan.zones, true, #zones)
    equal(there, true)
end)

test("a quest for a group is in the round of who is in a group", function()
    local game = hunting()
    local tours = game.core.tours
    tours:start(1449)
    game.take(3882, { group = 3 })
    equal(has(game.settle().round, "3882"), false)
    game.grouped = true
    local state = game.settle()
    equal(has(state.round, "3882"), true)
    game.grouped = false
    equal(has(game.settle().round, "3882"), false)
    equal(tours:leaves()[1], nil)
end)

test("the last level ends the round, without other ones", function()
    local game = hunting()
    local tours = game.core.tours
    game.player.level = 59
    game.settle()
    tours:start(1449)
    equal(game.settle().kind, "stop")
    game.player.level = 60
    equal(game.settle(), nil)
    equal(tours:under(), nil)
    equal(tours:zones(), nil)
end)

test("who begins is shown the zone of the race, or the one where they are", function()
    local function first(who)
        local game = crater({}, who)
        game.settle()
        local ids = {}
        for _, row in ipairs(game.core.tours:zones()) do
            ids[#ids + 1] = row.id
        end
        table.sort(ids)
        return table.concat(ids, " ")
    end
    equal(first({ level = 3, race = 2, zone = 1411 }), "1411")
    equal(first({ level = 3, race = 5, zone = 1420 }), "1420")
    -- An orc who went to Tirisfal Glades.
    equal(first({ level = 3, race = 2, zone = 1420 }), "1411 1420")
    -- Zephras Isle is opened by a pack: only for who is there.
    equal(first({ level = 3, race = 2, zone = 2521 }), "1411 2521")
end)

test("with nothing left near one's level it looks further, not at an empty page", function()
    for _, level in ipairs({ 14, 22, 29, 45 }) do
        local game = crater({}, { level = level, race = 2, zone = 1413 })
        game.only({}, level + 1)
        game.settle()
        local zones = game.core.tours:zones()
        equal(#zones > 0, true, level)
        game.core.tours:start(zones[1].id)
        game.zone = zones[1].id
        equal(game.settle().kind, "stop", level)
    end
end)

test("a quest is handed in only when nothing of it is missing", function()
    local function thing(text)
        return { type = "item", text = text .. ": 0/1", numFulfilled = 0, numRequired = 1 }
    end
    local game = crater({}, { level = 38, race = 2, zone = 1418 })
    -- Where the second potion comes from nobody knows.
    game.take(
        715,
        { level = 37, objectives = { thing("Healing Potion"), thing("Lesser Invisibility Potion") } }
    )
    game.settle()
    local tours = game.core.tours
    tours:start(1418)
    local state = game.settle()
    equal(has(state.round, "hand715"), false, names(state.round))
    game.finish(715)
    state = game.settle()
    equal(has(state.round, "hand715"), true, names(state.round))
end)

test("what is given in a zone and done elsewhere is named, and comes when nothing else is left", function()
    local game = crater({}, { zone = 1452 })
    game.done[3908] = true
    game.settle()
    local said
    for _, refused in ipairs(game.core.tours:row(1452).refused) do
        said = refused.id == 3909 and refused or said
    end
    equal(said.reason, "away")
    equal(said.zone ~= nil and said.zone ~= 1452, true)
    game = crater({}, { zone = 1452 })
    game.only({ 3909 })
    game.settle()
    local zones = game.core.tours:zones()
    equal(#zones, 1)
    equal(zones[1].id, 1452)
    equal(zones[1].missions[1].id, 3909)
end)

test("what was proposed because nothing else was left stays in its round when something comes", function()
    local game = crater({}, { zone = 1452 })
    game.only({ 3909 })
    game.settle()
    game.core.tours:start(1452)
    equal(has(game.settle().round, "take3909"), true)
    -- Now there is something else to do, in another zone.
    game.take(4291)
    game.settle()
    equal(game.core.tours:row(1449) ~= nil, true)
    game.core.tours:reset()
    game.core.activities:invalidate()
    equal(has(game.settle().round, "take3909"), true)
end)

test("a quest that the character cannot take yet is not proposed", function()
    local met = addon.QuestNeeds.met
    addon.QuestNeeds.met = function(platform, id)
        return id ~= 4284 and met(platform, id)
    end
    local game = crater({})
    game.only({ 4284, 4285, 4289 })
    game.settle()
    addon.QuestNeeds.met = met
    local missions = game.core.tours:row(1449).missions
    equal(#missions, 1)
    equal(missions[1].id, 4289)
end)

test("after the last stop the window waits for the next scan before it says what comes", function()
    local game = hunting()
    game.only({ 4291 })
    game.settle()
    local core = game.core
    core.tours:start(1449)
    game.finish(4291)
    equal(names(game.settle().round), "1:hand4291")
    game.hand(4291)
    local kinds = {}
    for _ = 1, 200 do
        game.world:step(0.5)
        core.activities:snapshot()
        local state = core.tours:tick()
        while #core.slices.jobs > 0 do
            core.slices:pump()
        end
        if state.kind ~= kinds[#kinds] then
            kinds[#kinds + 1] = state.kind
        end
    end
    equal(table.concat(kinds, " "), "stop wait over")
end)

test(
    "the rewards are asked to the client once somebody looks at a round, and for the one under way",
    function()
        local game = crater({})
        local items, asked = game.api.C_Item or {}, {}
        game.api.C_Item = items
        items.IsItemDataCachedByID = function()
            return false
        end
        items.RequestLoadItemDataByID = function(id)
            asked[id] = true
        end
        -- What a quest of the crater gives; the advice asks for its own.
        game.settle()
        equal(asked[11908], nil)
        game.core.tours:look()
        game.settle()
        equal(asked[11908], true)
    end
)

test("what the client was asking about is the same after the items of a quest are named", function()
    local game = hunting()
    game.take(2875)
    local log, selected, chosen = game.api.C_QuestLog, 4291, 4291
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
        error("nobody asked for it")
    end
    log.GetAbandonQuestItems = function()
        return { 6948 }
    end
    equal(#game.core.tours:lost(2875) <= 1, true)
    equal(chosen, 4291)
    equal(selected, 4291)
end)

test("a quest done in two zones stays in the round that is followed while something is left there", function()
    local game = crater({}, { level = 23, race = 2, zone = 1440 })
    -- The second of its four things comes from another zone.
    local quest = game.take(6571, { level = 27 })
    quest.objectives = {}
    for index = 1, 4 do
        quest.objectives[index] =
            { type = "item", text = "Thing " .. index .. ": 0/1", numFulfilled = 0, numRequired = 1 }
    end
    game.settle()
    local tours = game.core.tours
    tours:start(1440)
    game.settle()
    quest.objectives[1].numFulfilled, quest.objectives[1].finished = 1, true
    game.changed()
    equal(has(game.settle().round, "work6571"), true)
    tours:reset()
    game.core.activities:invalidate()
    equal(has(game.settle().round, "work6571"), true)
end)
