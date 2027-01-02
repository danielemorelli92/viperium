local addon, _, equal, test = ...
local Walk, Guide, Diagram = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonGuideDiagram
-- The data of the walks: every name in them exists, and their ways are drawn right.
local tools = assert(loadfile("tests/dungeon_walk_tools.lua"))(addon)
local onRoad = tools.onRoad

test("The walks name only bosses, steps, rooms and drawings that exist", function()
    for name, data in pairs(addon.DungeonWalkData) do
        local known, steps = {}, {}
        for _, room in ipairs(data.known) do
            known[room] = true
        end
        for _, step in ipairs(data.steps) do
            steps[step.id] = true
        end
        for _, step in ipairs(data.steps) do
            assert(data.levels[step.level], step.id)
            for room, level in pairs(step.floors or {}) do
                assert(known[room] and data.levels[level], step.id)
            end
            assert(step.stay == nil or known[step.stay], step.id)
            assert(not step.first or step.optional and step.door, step.id)
            local detour = step.optional
            for _, route in ipairs(data.routes or {}) do
                for _, id in ipairs(route.detours or {}) do
                    detour = detour or id == step.id
                end
            end
            assert(not detour or step.aside and step.during, step.id)
            assert(not step.tip or #step.tip <= 110, step.tip)
            for room, tip in pairs(step.tips or {}) do
                assert(known[room] and #tip <= 110, tip)
            end
            for _, id in ipairs(step.after or {}) do
                assert(steps[id], "before " .. step.id .. " comes " .. id)
            end
            local shut = step.shut
            if shut then
                assert(steps[shut.by] and #shut.tip <= 110, step.id)
                for room, caption in pairs(shut.way) do
                    assert((room == 1 or known[room]) and #caption <= 40, caption)
                end
                for room, path in pairs(shut.path) do
                    local level = data.levels[shut.floors[room] or step.level]
                    for index = 1, #path, 2 do
                        assert(
                            not level.plan or onRoad(level, path[index], path[index + 1]),
                            step.id .. " shut " .. index
                        )
                    end
                end
            end
            for _, boss in ipairs(step.bosses) do
                if type(boss[1]) == "number" then
                    assert(Guide.boss(name, boss[1]), step.id .. " " .. boss[1])
                    assert(boss.name or #boss > 1, step.id .. " has no sign of the kill")
                    for index = 2, #boss do
                        local fight, same = addon.EncounterData[boss[index]], false
                        for _, creature in ipairs(fight or {}) do
                            same = same or creature == boss[1]
                        end
                        assert(same or not fight, step.id .. " is not a boss of " .. boss[index])
                    end
                end
            end
            for _, quest in ipairs(step.quests or {}) do
                assert(addon.DungeonCatalogue.quest(quest[1]) or addon.DungeonData.steps[quest[1]], quest[1])
                assert(#quest[2] <= 60, quest[2])
            end
            for _, id in ipairs(step.needs or {}) do
                assert(addon.DungeonCatalogue.quest(id), id)
            end
            for _, room in ipairs(step.over or {}) do
                assert(known[room], room)
            end
            for _, list in ipairs({ step.rooms or {}, step.near or {} }) do
                for _, room in ipairs(list) do
                    assert(known[room], room)
                end
            end
            for _, caption in pairs(step.way) do
                assert(#caption <= 40, caption)
            end
            for _, list in ipairs({ step.way, step.path or {}, step.signs or {}, step.from or {} }) do
                for room in pairs(list) do
                    assert(room == 1 or known[room], tostring(room))
                end
            end
            for room, path in pairs(step.path or {}) do
                assert(#path >= 4 and #path % 2 == 0, step.id)
                local level = data.levels[step.floors and step.floors[room] or step.level]
                for index = 1, level.plan and #path or 0, 2 do
                    assert(
                        onRoad(level, path[index], path[index + 1]),
                        step.id .. " " .. room .. " " .. index
                    )
                end
            end
            for _, signs in pairs(step.signs or {}) do
                for _, sign in ipairs(signs) do
                    assert(Diagram.known("shape", sign[1]) or Diagram.known("glyph", sign[1]), sign[1])
                end
            end
            for _, door in pairs(step.from or {}) do
                assert(data.entrance.doors[door], step.id)
            end
            assert(not step.door or data.entrance.doors[step.door[1]] and #step.door[2] > 0, step.id)
            for _, room in ipairs(step.beyond or {}) do
                assert(known[room], room)
            end
            for _, list in ipairs({ step.proves or {}, step.during or {} }) do
                for _, id in ipairs(list) do
                    assert(steps[id], id)
                end
            end
        end
        for _, route in ipairs(data.routes or {}) do
            for _, list in ipairs({ route.steps, route.detours or {} }) do
                for _, id in ipairs(list) do
                    assert(steps[id], id)
                end
            end
        end
        for _, floor in ipairs(data.floors or {}) do
            assert(data.levels[floor[1]] and #floor[2] <= 14, name)
        end
        for _, landing in ipairs(data.landings or {}) do
            assert(
                known[landing.ring] and known[landing.below] and steps[landing.step] and landing.passage > 0
            )
        end
        for _, level in pairs(data.levels) do
            for _, stroke in ipairs(level.plan or {}) do
                assert(#stroke.points >= 2 and #stroke.points % 2 == 0 and stroke.width > 0, name)
                assert(not stroke.room or known[stroke.room], stroke.room)
                assert(not stroke.tint or Diagram.known("tint", stroke.tint), stroke.tint)
            end
            assert(Diagram.known("ground", level.ground))
            for room in pairs(level.rooms) do
                assert(known[room], room)
            end
            for _, shape in ipairs(level.shapes) do
                assert(Diagram.known("shape", shape[1]) or Diagram.known("glyph", shape[1]), shape[1])
                assert(Diagram.known("tint", shape[6]), shape[6])
            end
            for _, token in ipairs(level.tokens) do
                assert(Guide.boss(name, token[1]) or Diagram.known("glyph", token[1]), token[1])
            end
        end
    end
end)

-- Everything else that a Walk file names, dungeon by dungeon: what it speaks of.
local function names(name, data)
    local known, steps, tasks, journal = {}, {}, {}, {}
    for _, room in ipairs(data.known) do
        assert(not known[room], name .. " knows twice " .. room)
        known[room] = true
    end
    for _, group in ipairs(addon.DungeonCatalogue.lootGroups(name).groups) do
        journal[group.id] = true
    end
    for _, step in ipairs(data.steps) do
        assert(not steps[step.id], name .. " has two steps " .. step.id)
        assert(step.title and #step.bosses > 0, step.id)
        steps[step.id] = step
        for _, boss in ipairs(step.bosses) do
            tasks[boss[1]] = true
            assert(type(boss[1]) ~= "number" or journal[boss[1]], step.id .. " " .. boss[1])
            assert(boss.item == nil or addon.isInteger(boss.item, 1, 2 ^ 31), step.id)
        end
    end
    return known, steps, tasks, journal
end

test("The doors, the links and the ways of the walks name only what exists", function()
    local links, tokens = 0, 0
    for name, data in pairs(addon.DungeonWalkData) do
        local known, steps, tasks, journal = names(name, data)
        local function inside(what, ...)
            for _, value in ipairs({ ... }) do
                assert(value >= 0 and value <= 1, name .. " " .. what .. " " .. value)
            end
        end
        assert(addon.DungeonData.instances[name] and Guide.get(name), name)
        -- A place on a map, on one of its roads.
        local function place(what, level, x, y)
            assert(data.levels[level], name .. " " .. what .. " " .. tostring(level))
            inside(what, x, y)
            assert(not data.levels[level].plan or onRoad(data.levels[level], x, y), name .. " " .. what)
        end
        local shown = {}
        for _, step in ipairs(data.steps) do
            shown[step.level] = true
            for _, level in pairs(step.floors or {}) do
                shown[level] = true
            end
            assert(step.at == nil or known[step.at], step.id)
            for _, id in ipairs(step.leaves or {}) do
                assert(steps[id], step.id .. " leaves " .. id)
            end
            for _, signs in pairs(step.signs or {}) do
                for _, sign in ipairs(signs) do
                    inside(step.id, sign[2], sign[3])
                end
            end
            -- Ticked by clicking them on the map: they are there.
            for _, boss in ipairs(step.list and step.bosses or {}) do
                local found = false
                for _, token in ipairs(data.levels[step.level].tokens) do
                    found = found or token[1] == boss[1]
                end
                assert(found, step.id .. " cannot tick " .. boss[1])
            end
        end
        for id, level in pairs(data.levels) do
            assert(shown[id] or id == data.overview, name .. " never shows the map " .. id)
            for _, token in ipairs(level.tokens) do
                inside(id, token[2], token[3])
                assert(type(token[1]) ~= "number" or journal[token[1]], id .. " " .. tostring(token[1]))
                assert(token.task == nil or tasks[token.task], id .. " " .. tostring(token.task))
                assert(token.with == nil or tasks[token.with], id .. " " .. tostring(token.with))
                tokens = tokens + 1
            end
            for _, shape in ipairs(level.shapes) do
                inside(id, shape[2], shape[3])
            end
        end
        local ways = {}
        for _, route in ipairs(data.routes or {}) do
            assert(not ways[route.id] and #route.name > 0 and #route.about > 0, route.id)
            ways[route.id] = {}
            for _, id in ipairs(route.steps) do
                assert(not ways[route.id][id], route.id .. " goes twice to " .. id)
                ways[route.id][id] = true
            end
            for _, id in ipairs(route.detours or {}) do
                assert(ways[route.id][id], route.id .. " does not go to " .. id)
            end
            assert((route.item ~= nil) == (route.itemText ~= nil), route.id)
            assert((route.quest ~= nil) == (route.questText ~= nil), route.id)
            assert(route.quest == nil or addon.DungeonCatalogue.quest(route.quest), route.id)
            if route.portal then
                place(route.id, unpack(route.portal))
            end
        end
        -- A detour is offered from a step of the same way.
        for _, route in ipairs(data.routes or { { steps = {} } }) do
            for id, step in pairs(steps) do
                local mine = not route.id or ways[route.id][id]
                local detour = step.optional
                for _, other in ipairs(route.detours or {}) do
                    detour = detour or other == id
                end
                local offered = not (mine and detour) or step.needs ~= nil
                for _, during in ipairs(step.during or {}) do
                    offered = offered or not route.id or ways[route.id][during] == true
                end
                assert(offered, ("%s %s never offers %s"):format(name, route.id or "", id))
            end
        end
        for _, landing in ipairs(data.landings or {}) do
            for _, room in ipairs(landing.floor or {}) do
                assert(known[room], room)
            end
        end
        for _, door in ipairs(data.entrance and data.entrance.doors or {}) do
            inside("door", door[2], door[3], unpack(door.path))
        end
        local back = data.back or {}
        if back.portal then
            place("portal", unpack(back.portal))
        end
        for _, road in ipairs(back.roads or {}) do
            for index = 1, #road[2], 2 do
                place("road", road[1], road[2][index], road[2][index + 1])
            end
        end
        for _, link in ipairs(back.links or {}) do
            place("link", link[1], link[2], link[3])
            place("link", link[4], link[5], link[6])
            assert(link[1] ~= link[4], name .. " links a map to itself")
            assert(link.gives == nil or steps[link.gives], name)
            assert(link.need == nil or steps[link.need], name)
            assert(link.item == nil or addon.isInteger(link.item, 1, 2 ^ 31), name)
            links = links + 1
        end
        for _, wall in ipairs(back.walls or {}) do
            place("wall", wall[1], wall[2], wall[3])
            assert(steps[wall.by], name)
        end
    end
    assert(links > 40 and tokens > 300, links .. " " .. tokens)
end)

test("A step draws on a map only the lines of that map", function()
    local drawn = 0
    for name, data in pairs(addon.DungeonWalkData) do
        for _, step in ipairs(data.steps) do
            local owner = {}
            for _, list in ipairs({ step.path or {}, step.signs or {} }) do
                for room, lines in pairs(list) do
                    owner[lines] = step.floors and step.floors[room] or step.level
                end
            end
            for _, room in ipairs({ "", unpack(data.known) }) do
                local level = step.floors and step.floors[room] or step.level
                local way, signs = Walk.lines(step, room, level)
                for _, lines in ipairs({ way or {}, signs }) do
                    local its = owner[lines]
                    assert(not its or its == level, name .. " " .. step.id .. " " .. room)
                    drawn = drawn + (its and 1 or 0)
                end
            end
        end
    end
    assert(drawn > 1000)
    local steps = {}
    for _, step in ipairs(Walk.data("deadmines").steps) do
        steps[step.id] = step
    end
    equal(Walk.lines(steps.smite, "", "cove"), steps.smite.path[1])
    equal(Walk.lines(steps.smite, "Goblin Foundry", "mine"), nil, "his way is on the map of the ship")
    equal(Walk.lines(steps.cannon, "Goblin Foundry", "mine"), steps.cannon.path["Goblin Foundry"])
end)

test("The dots of a way flow to its end without a leap", function()
    local function dot()
        return {
            SetPoint = function(self, _, _, _, x, y)
                self.x, self.y = x, y
            end,
            SetAlpha = function(self, alpha)
                self.alpha = alpha
            end,
            SetRotation = function(self, turn)
                self.turn = turn
            end,
        }
    end
    -- 30 to the right, then 20 down.
    local drawn = {
        left = 5,
        phase = 0,
        dots = { dot(), dot(), dot() },
        trail = {
            gap = 20,
            length = 50,
            count = 3,
            legs = {
                { x = 0, y = 0, dx = 30, dy = 0, length = 30, till = 30, turn = -1 },
                { x = 30, y = 0, dx = 0, dy = 20, length = 20, till = 50, turn = 2 },
            },
        },
    }
    Diagram.layTrail(drawn)
    equal(drawn.dots[1].alpha, 0, "born at the start")
    equal(drawn.dots[2].x, 25)
    equal(drawn.dots[3].x .. " " .. drawn.dots[3].y, "35 -10")
    equal(drawn.dots[2].turn .. " " .. drawn.dots[3].turn, "-1 2", "each points along its stretch")
    drawn.phase = 5
    Diagram.layTrail(drawn)
    equal(drawn.dots[1].x, 10)
    equal(drawn.dots[1].alpha, 0.5)
    equal(drawn.dots[3].y, -15)
    equal(drawn.dots[3].alpha, 0.5)
    drawn.phase = 19
    Diagram.layTrail(drawn)
    equal(drawn.dots[3].alpha, 0, "gone at the end")
    equal(drawn.dots[3].y, -20)
end)

test("A map painted in the guide is painted in the steps, and the other way round", function()
    for key, data in pairs(addon.DungeonWalkData) do
        local pictures = {}
        local function look(drawing, place)
            local name = drawing.picture and drawing.picture[1]
                or drawing.chart and drawing.chart.map
                or "none"
            local floor = drawing.tokens
            assert(pictures[floor] == nil or pictures[floor] == name, key .. " " .. place)
            pictures[floor] = name
        end
        for place, part in ipairs(Guide.get(key).parts or {}) do
            if part.draw and part.draw.tokens then
                look(part.draw, place)
            end
        end
        for place, level in pairs(data.levels) do
            look(level, place)
        end
    end
end)

test("The close view holds the boss, the end of the way and the stretch that is drawn", function()
    local Hud, views = addon.DungeonWalkHud, 0
    for key, data in pairs(addon.DungeonWalkData) do
        for _, step in ipairs(data.steps) do
            local way, level = (step.path or {})[1], data.levels[step.level]
            local goals = {}
            for _, token in ipairs(level and level.tokens or {}) do
                for _, boss in ipairs(step.bosses or {}) do
                    if boss[1] == (token.task or token[1]) then
                        goals[#goals + 1] = token
                    end
                end
            end
            local view = level and Hud.closeUp(level, way, goals, step.zoom)
            if view then
                views = views + 1
                local part = Hud.within(way, view)
                local seen = { part[#part - 1], part[#part] }
                equal(seen[1] .. " " .. seen[2], way[#way - 1] .. " " .. way[#way])
                for _, goal in ipairs(goals) do
                    part[#part + 1], part[#part + 2] = goal[2], goal[3]
                end
                for index = 1, #part, 2 do
                    local x, y = part[index], part[index + 1]
                    local held = x >= view[1] - 1e-6 and x <= view[2] + 1e-6
                    held = held and y >= view[3] - 1e-6 and y <= view[4] + 1e-6
                    assert(held, key .. " " .. step.id)
                end
            end
        end
    end
    assert(views > 60, views)
    -- Lethtendris: the ramp and its foot, not the corridor of Pusillin.
    local data = addon.DungeonWalkData.direMaulEast
    local step = data.steps[2]
    local view = Hud.closeUp(data.levels.quarter, step.path[1], { data.levels.quarter.tokens[3] })
    assert(view[2] - view[1] < 0.35)
    assert(step.ramps[1][2] < view[4] and step.ramps[1][4] > view[3])
end)

test("What a creature says and a quest handed in close the steps without a boss", function()
    local function run(key, route)
        local state = Walk.run({}, key, 1000)
        Walk.choose(state, route)
        return state
    end
    local function step(key, id)
        for _, one in ipairs(addon.DungeonWalkData[key].steps) do
            if one.id == id then
                return one
            end
        end
    end
    local state = run("direMaulEast", "all")
    local ironbark = step("direMaulEast", "ironbark")
    equal(Walk.hear(state, "At last... Freed from his cursed grasp!", 1000), false)
    -- Spoken to before the way is chosen, or before his step is in front, and after /reload.
    for _, route in ipairs({ "all", false }) do
        local record = {}
        local early = Walk.run(record, "direMaulEast", 1000)
        early.route = route or nil
        equal(Walk.hear(early, "As you wish...", 1000), true)
        early = Walk.run(record, "direMaulEast", 1010)
        Walk.choose(early, "all")
        equal(Walk.finished(early, ironbark), true, "kept")
    end
    equal(Walk.hear(state, "Ironbark the Redeemed bashes the door in.", 1000), true)
    equal(Walk.finished(state, ironbark), true)
    equal(Walk.hear(state, "My strength wanes, mortal. I have done as promised.", 1001), false, "once")
    for _, case in ipairs({
        { "zulfarrak", "cages", "Oh no! Here they come!" },
        { "zulfarrak", "weegli", "Ok, here I go!" },
        { "shadowfangKeep", "adamant", "Good luck with Arugal. I must hurry back to Hadrec now." },
    }) do
        local other = run(case[1], (addon.DungeonWalkData[case[1]].routes or { {} })[1].id)
        equal(Walk.hear(other, case[3], 1000), true, case[2])
        equal(Walk.finished(other, step(case[1], case[2])), true, case[2])
    end
    state = run("direMaulNorth", "tribute")
    equal(Walk.handed(state, 5525, 1000), false, "not on this way")
    state = run("direMaulNorth", "all")
    equal(Walk.handed(state, 5518, 1000), false, "a quest only to take")
    equal(Walk.handed(state, 5525, 1000), true)
    equal(Walk.finished(state, step("direMaulNorth", "knot")), true)
    equal(Walk.closesLater("direMaulWest", step("direMaulWest", "pylon2")), true)
    equal(Walk.closesLater("direMaulNorth", step("direMaulNorth", "chest")), false)
    -- What the window says of how a step ends.
    for _, case in ipairs({
        { "direMaulEast", "ironbark", "voice" },
        { "direMaulEast", "jump", "hand" },
        { "direMaulEast", "isalien", "loot" },
        { "direMaulEast", "alzzin" },
        { "direMaulNorth", "tannin" },
        { "scarletGraveyard", "rares" },
    }) do
        equal(Walk.ending(step(case[1], case[2])), case[3], case[2])
    end
end)

test("The sign of the north keeps away from the way, the tokens and the other sign", function()
    equal(Diagram.corner({}, {})[1], "TOPRIGHT")
    equal(Diagram.corner({}, {}, Diagram.corner({}, {}))[1], "TOPLEFT")
    equal(Diagram.corner({ 0, 0.05, 1, 0.05 }, { { 1, 0.9, 0.9 } })[1], "BOTTOMLEFT")
end)

test("A run leaves out of the map the things of another way and those without their quest", function()
    local run = Walk.run({}, "direMaulNorth", 1000)
    run.route = "all"
    local away = Walk.absent(run, {})
    assert(away.trap and away.disguise and not away.tribute)
    run.route = "tribute"
    away = Walk.absent(run, {})
    assert(not away.trap and not away.tribute)
    for creature in pairs(away) do
        assert(type(creature) == "string", "a boss left alive is still there")
    end
    local west = Walk.run({}, "direMaulWest", 1000)
    for _, step in ipairs(Walk.data("direMaulWest").steps) do
        if step.needs then
            local boss = step.bosses[1][1]
            assert(Walk.absent(west, {})[boss])
            equal(Walk.absent(west, { [step.needs[1]] = true })[boss], nil)
        end
    end
end)
