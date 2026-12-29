local addon, _, equal, test = ...
local Walk, Guide, Diagram = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonGuideDiagram
local key = "sunkenTemple"

local function run(record, now)
    return Walk.run(record or {}, key, now or 1000)
end
local function at(state, room)
    local plan = Walk.plan(state, room)
    return plan.step and plan.step.id, plan
end
local function kill(state, id, now)
    local step, boss = Walk.encounter(key, id)
    Walk.kill(state, step, boss[1], now or 1000)
end

-- Whether a point of a way lies on a road of the plan, or on the floor of a hall.
local function onRoad(level, x, y)
    x, y = x * 530, y * level.height
    for _, stroke in ipairs(level.plan) do
        local points, reach = stroke.points, stroke.width / 2 + 6
        for from = 1, stroke.tint ~= "lava" and math.max(#points - 3, 1) or 0, 2 do
            local x1, y1 = points[from] * 530, points[from + 1] * level.height
            local x2, y2 =
                (points[from + 2] or points[from]) * 530,
                (points[from + 3] or points[from + 1]) * level.height
            local dx, dy = x2 - x1, y2 - y1
            local length = dx * dx + dy * dy
            local along = length > 0 and math.min(1, math.max(0, ((x - x1) * dx + (y - y1) * dy) / length))
                or 0
            if (x - x1 - along * dx) ^ 2 + (y - y1 - along * dy) ^ 2 <= reach * reach then
                return true
            end
        end
    end
    return false
end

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
                        assert(onRoad(level, path[index], path[index + 1]), step.id .. " shut " .. index)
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
            assert(shown[id], name .. " never shows the map " .. id)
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

test("A walk goes from step to step as the bosses die", function()
    local state = run()
    local id, plan = at(state, "")
    equal(id, "basement", "the detour that comes first")
    equal(plan.door, 3)
    equal(plan.total, 5)
    Walk.skip(state, plan.step, 1000)
    id, plan = at(state, "")
    equal(id, "defenders")
    equal(#plan.asides, 0)
    equal(plan.strategy, false)
    Walk.kill(state, plan.step, 5714, 1000)
    equal(at(state, "Hall of the Cursed"), "defenders")
    kill(state, 3589)
    id, plan = at(state, "Lair of the Chosen")
    equal(id, "drakes")
    assert(plan.way and plan.step.path["Lair of the Chosen"], "the way back to the hall")
    equal(plan.strategy, false)
    assert(state.done[5715], "Jammal'an dead means the six defenders are dead")
    equal(plan.done, 2)
    kill(state, 3588)
    id, plan = at(state, "The Pit of Sacrifice")
    equal(id, "drakes")
    equal(plan.boss[1], 5720)
    kill(state, 487)
    Walk.note(state, "The Pit of Sacrifice")
    id, plan = at(state, "")
    equal(id, "guards")
    equal(plan.strategy, true)
    equal(plan.asides[1].id, "avatar")
    kill(state, 490)
    kill(state, 491)
    kill(state, 493)
    id, plan = at(state, "")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("A room puts its step in front, and an unknown room changes nothing", function()
    local state = run()
    local id, plan = at(state, "Sanctum of the Fallen God")
    equal(id, "avatar")
    equal(plan.arrived, true)
    equal(plan.way, nil)
    equal(at(state, "Stanza mai vista"), "basement")
    id, plan = at(state, "Lair of the Chosen")
    equal(id, "jammalan")
    equal(plan.strategy, true)
    kill(state, 492)
    equal(at(state, "Sanctum of the Fallen God"), "defenders")
end)

test("In the entrance hall it says which door to take", function()
    local state = run()
    kill(state, 3582)
    local _, plan = at(state, "")
    equal(plan.door, 2)
    equal(plan.from, nil)
    plan = select(2, at(state, "The Pit of Refuse"))
    equal(plan.door, 2, "back from the bottom")
    equal(plan.from, 4)
    Walk.note(state, "Hall of the Cursed")
    equal(select(2, at(state, "Hall of the Cursed")).door, nil)
    equal(select(2, at(state, "")).door, nil, "the stairs of a defender")
    for _, creature in ipairs({ 5714, 5713, 5717, 5712, 5716, 5715 }) do
        Walk.kill(state, Walk.of(key, creature), creature, 1000)
    end
    equal(select(2, at(state, "")).door, nil, "still up there, to jump down")
    Walk.leave(state)
    equal(select(2, at(state, "")).door, 1)
    Walk.note(state, "The Pit of Sacrifice")
    equal(select(2, at(state, "")).door, nil, "a passage of the floor above")
    kill(state, 3589)
    kill(state, 3588)
    kill(state, 3587)
    plan = select(2, at(state, ""))
    equal(plan.step.id, "guards")
    equal(plan.strategy, true)
    Walk.leave(state)
    plan = select(2, at(state, ""))
    equal(plan.door, 1, "back in after a death")
    equal(plan.strategy, false)
    Walk.note(state, "The Pit of Sacrifice")
    equal(select(2, at(state, "")).door, nil)
end)

-- Seen in the game on 2026-12-27: the balconies face the hall below and have
-- its name.
test("A balcony belongs to the ring it is reached from", function()
    local state = run()
    Walk.note(state, "Hall of the Cursed")
    Walk.kill(state, Walk.of(key, 5714), 5714, 1000)
    for _, room in ipairs({ "The Pit of Sacrifice", "", "The Pit of Sacrifice" }) do
        local id, plan = at(state, room)
        equal(id, "defenders")
        equal(plan.room, "Hall of the Cursed")
        equal(plan.arrived, true)
        equal(plan.door, nil)
        Walk.note(state, room)
    end
    equal(state.trail[2][1], "The Pit of Sacrifice", "the trail keeps the client's names")
    for _, creature in ipairs({ 5713, 5717, 5712, 5716, 5715 }) do
        Walk.kill(state, Walk.of(key, creature), creature, 1000)
    end
    local id, plan = at(state, "The Pit of Sacrifice")
    equal(id, "jammalan")
    equal(plan.room, "The Pit of Sacrifice")

    state = run()
    Walk.note(state, "Hall of Serpents")
    id, plan = at(state, "The Pit of Refuse")
    equal(id, "basement")
    equal(plan.room, "Hall of Serpents", "the balconies of the statues")
    equal(plan.below, true)
    equal(plan.strategy, false)
    plan = select(2, at(run(), "The Pit of Refuse"))
    equal(plan.room, "Hall of Serpents", "the ring was not named before")
end)

-- Seen in the game on 2026-12-27: up corridor 2, straight to Mijan.
test("The balcony of a defender is known without the ring before it", function()
    for _, before in ipairs({ "", "Hall of Serpents" }) do
        local state = run({}, 1000)
        Walk.note(state, before)
        for _, room in ipairs({ "The Pit of Sacrifice", "" }) do
            local id, plan = at(state, room)
            equal(id, "defenders")
            equal(plan.room, "Hall of the Cursed")
            equal(plan.door, nil)
            Walk.note(state, room)
        end
    end
    local state = run()
    Walk.note(state, "Lair of the Chosen")
    equal(select(2, at(state, "The Pit of Sacrifice")).room, "The Pit of Sacrifice", "down in the hall")
end)

-- The places the owner read with a command on 2026-12-27, in that order.
test("The seven places read in the game each show their own map", function()
    local state = run({}, 1000)
    for index, seen in ipairs({
        { "", "", 3 },
        { "The Pit of Sacrifice", "Hall of the Cursed" },
        { "", "Hall of the Cursed" },
        { "Hall of the Cursed", "Hall of the Cursed" },
        { "Hall of Serpents", "Hall of Serpents" },
        { "", "Hall of Serpents" },
        { "The Pit of Refuse", "Hall of Serpents" },
    }) do
        state.at = state.at + 40
        local _, plan = at(state, seen[1])
        equal(plan.room, seen[2], "place " .. index)
        equal(plan.door, seen[3], "door " .. index)
        Walk.note(state, seen[1])
    end
end)

-- Seen in the game on 2026-12-27.
test("The entrance hall is not taken for the ring left before", function()
    local state = run({}, 1000)
    Walk.note(state, "Hall of Serpents")
    state.at = 1010
    equal(select(2, at(state, "")).room, "Hall of Serpents", "a passage to a balcony")
    Walk.note(state, "")
    state.at = 1046
    local id, plan = at(state, "")
    equal(id, "basement")
    equal(plan.room, "")
    equal(plan.door, 3)
    Walk.note(state, "")
    equal(select(2, at(state, "")).door, 3)
    Walk.note(state, "Hall of the Cursed")
    state.at = 1100
    equal(select(2, at(state, "")).room, "Hall of the Cursed", "the stairs of a defender")
    state.at = 1227
    equal(select(2, at(state, "")).door, 3)
end)

test("A long stop in one room neither ends the run nor shortens the passage after it", function()
    local record = {}
    local state = run(record, 1000)
    kill(state, 3589, 1000)
    Walk.note(state, "Hall of Serpents")
    for minute = 1, 31 do
        Walk.stand(state, "Hall of Serpents", 1000 + minute * 60, false)
    end
    local now = 1000 + 31 * 60
    state = run(record, now + 10)
    assert(state.done[5710], "half an hour waiting for somebody is still the same run")
    equal(select(2, at(state, "")).room, "Hall of Serpents", "the passage counts from the way out")
    Walk.stand(state, "", now + 40, false)
    equal(Walk.place(state, ""), "Hall of Serpents")
    Walk.stand(state, "", now + 240, true)
    equal(Walk.place(state, ""), "Hall of Serpents", "fights left out")
    Walk.stand(state, "", now + 246, false)
    equal(Walk.place(state, ""), "")
end)

test("A run survives a reload and starts again in a new copy", function()
    local record = {}
    local state = run(record, 1000)
    kill(state, 3589, 1000)
    assert(run(record, 1500).done[5710], "back after a reload")
    equal(Walk.pull(state, 3589, nil, 1010), false)
    assert(state.done[5710], "a second report of the same fight")
    equal(Walk.pull(state, 3589, nil, 1500), true)
    equal(next(state.done), nil)
    kill(state, 3589, 1500)
    equal(next(run(record, 1500 + Walk.keep + 1).done), nil)
    record.dungeonWalk = "rotto"
    equal(next(run(record, 1000).done), nil)
end)

test("A boss passed over by hand and then fought does not start the run again", function()
    local mines, steps = "deadmines", {}
    for _, step in ipairs(Walk.data(mines).steps) do
        steps[step.id] = step
    end
    local state = Walk.run({}, mines, 1000)
    local function dead(id, now)
        local step, boss = Walk.encounter(mines, id)
        Walk.kill(state, step, boss[1], now)
    end
    dead(2741, 1000)
    Walk.finish(state, steps.sneed, 1100)
    assert(state.done[642], "ticked by hand")
    equal(Walk.pull(state, 2742, nil, 1400), false)
    assert(state.done[644], "the boss before stays dead")
    equal(state.done[642], nil, "this one is alive")
    equal(Walk.plan(state, "").step.id, "sneed", "in front again, also after a wipe")
    Walk.reach(state, "Goblin Foundry", 1500)
    assert(state.done[642], "proven by a room beyond him")
    equal(Walk.pull(state, 2742, nil, 1510), false)
    equal(state.done[642], nil)
    dead(2744, 1600)
    assert(state.done[646], "proven by another boss")
    equal(Walk.pull(state, 2745, nil, 1700), false)
    assert(state.done[647] and not state.done[646])
    Walk.tick(state, 642, 1700)
    assert(state.done[642])
    equal(Walk.pull(state, 2742, nil, 1800), false)
    dead(2742, 1800)
    Walk.tick(state, 642, 1900)
    equal(state.done[642], nil, "a click opens him again")
    dead(2742, 1950)
    equal(Walk.pull(state, 2742, nil, 2100), true, "killed for the client: another copy")
    equal(next(state.done), nil)
end)

test("Coming back to Upper Blackrock Spire through the lower part keeps the run", function()
    local lower, upper, record = "lowerBlackrockSpire", "upperBlackrockSpire", {}
    local state = Walk.run(record, upper, 1000)
    state.done[9816] = 1000
    Walk.leave(state, "rend")
    local passing = Walk.run(record, lower, 1100)
    equal(next(passing.done), nil)
    passing.done[9196] = 1100
    state = Walk.run(record, upper, 1200)
    assert(state.done[9816] and state.back.step == "rend", "the way back too")
    equal(record.dungeonWalk, state)
    assert(Walk.run(record, lower, 1300).done[9196], "and the other way round")
    equal(next(Walk.run(record, upper, 1300 + Walk.keep).done), nil, "for the usual time")
    Walk.run(record, "deadmines", 1300)
    equal(record.dungeonWalkAside, nil, "another instance")
    record.dungeonWalk, record.dungeonWalkAside = { key = lower, at = 1300 }, "rotto"
    equal(next(Walk.run(record, upper, 1300).done), nil)
end)

test("A later boss closes the steps ticked by hand before him, on the way chosen", function()
    local function way(name, route, active)
        local state = Walk.run({}, name, 1000)
        if route then
            Walk.choose(state, route)
        end
        local function dead(id)
            local step, boss = Walk.encounter(name, id, nil, state)
            Walk.slay(state, step, boss[1], 1000, active or {})
            return step.id
        end
        local function front(room)
            local step = Walk.plan(state, room or "", active or {}).step
            return step and step.id
        end
        return dead, state, front
    end
    local dead, state, front = way("deadmines")
    for _, id in ipairs({ 2741, 2742, 2743, 2745 }) do
        dead(id)
    end
    equal(front(), "greenskin", "nobody pressed Fatto on the cannon")
    assert(state.done.cannon)

    dead, state, front = way("direMaulEast", "jump")
    equal(dead(344), "below", "the step of this way")
    assert(state.done.jump)
    dead(343)
    equal(front(), "ironbark")
    dead(346)
    equal(front(), nil)
    dead, state = way("direMaulEast", "all")
    equal(dead(344), "hydrospawn")
    dead(346)
    equal(state.done.jump, nil, "nobody has jumped")

    dead, state, front = way("direMaulNorth", "tribute")
    equal(dead(368), "king")
    equal(front(), "tribute")
    equal(state.done[14324], nil, "Cho'Rush is alive: it is what the tribute wants")
    dead, state = way("direMaulNorth", "all")
    equal(dead(365), "slipkik")
    assert(state.done.courtyard)

    dead, state, front = way("blackmawHold", "varrox")
    dead(3323)
    equal(front(), "varrox")
    assert(state.done.jump)
    dead, state = way("blackmawHold", "all")
    dead(3323)
    assert(state.done.descent and not state.done.jump, "no jump on this way")
    Walk.choose(state, "varrox")
    assert(state.done.jump, "taken as done on the other one")

    -- The room of the boss has no name for the client: his death says the same.
    dead, state = way("blackfathomDeeps")
    dead(2767)
    assert(state.done.braziers)
    dead, state = way("upperBlackrockSpire")
    dead(3062)
    assert(state.done.runes)
end)

test("An item closes its step once for each run", function()
    local state, library = Walk.run({}, "scarletLibrary", 1000), Walk.data("scarletLibrary").steps
    local last = library[#library]
    local boss = last.bosses[1]
    Walk.have(state, boss, 1000)
    assert(state.done.key)
    Walk.go(state, last)
    Walk.have(state, boss, 1010)
    equal(state.done.key, nil, "open again by hand, with the key still in the bags")
    Walk.kill(state, library[1], library[1].bosses[1][1], 1020)
    equal(Walk.pull(state, 446, nil, 1200), true)
    Walk.have(state, boss, 1200)
    assert(state.done.key, "another copy")
end)

test("Encounters are known by ID or by name, others are ignored", function()
    local step, boss = Walk.encounter(key, 999999, "Zolo")
    equal(step.id, "defenders")
    equal(boss[1], 5712)
    equal(Walk.encounter(key, 999999, "Ragnaros"), nil)
    equal(Walk.encounter(key, nil, nil), nil)
end)

-- Seen in the game on 2026-12-28: after Katerina the room was the dungeon.
test("After a kill below, Alcaz Prison stays on the floor below", function()
    local prison, below, unnamed = "alcazPrison", "Maximum Security", "Alcaz Prison"
    local state = Walk.run({}, prison, 1000)
    local function enter(room)
        local plan = Walk.plan(state, room)
        Walk.note(state, room, plan.step.id)
        return Walk.plan(state, room)
    end
    local function dead(id)
        local step, boss = Walk.encounter(prison, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    dead(3410)
    dead(3403)
    equal(enter(unnamed).room, unnamed)
    dead(3418)
    equal(enter(unnamed).room, below)
    enter(below)
    equal(enter(unnamed).room, below, "the last hall may have no name")
    dead(3409)
    equal(enter(unnamed).room, below)
    enter(below)
    equal(enter(unnamed).room, unnamed, "back up the stairs")
    dead(3418)
    Walk.leave(state)
    equal(enter(unnamed).room, unnamed, "in again through the portal")
end)

test("Alcaz Prison goes by the kills above and by the room below", function()
    local prison, below = "alcazPrison", "Maximum Security"
    local state = Walk.run({}, prison, 1000)
    local function dead(id)
        local step, boss = Walk.encounter(prison, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local function shown(room, id)
        local plan = Walk.plan(state, room)
        equal(plan.step.id, id)
        equal(plan.door, nil)
        equal(plan.strategy, false)
        assert(plan.way, "the map, with the strategy behind a button")
        return plan
    end
    equal(shown("", "cazass").total, 5)
    dead(3410)
    shown("", "wrex")
    dead(3403)
    shown("", "katerina")
    equal(shown(below, "katerina").arrived, true)
    dead(3418)
    shown("", "blazeroar")
    shown(below, "blazeroar")
    dead(3409)
    assert(shown(below, "questioner").way:find("Mason", 1, true))
    shown("", "questioner")
    dead(3415)
    local plan = Walk.plan(state, "")
    equal(plan.step, nil)
    equal(plan.done, 5)
end)

local depths = "blackrockDepths"
local function descent(route)
    local state = Walk.run({}, depths, 1000)
    Walk.choose(state, route)
    local active = {}
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(depths, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    return state, enter, dead, active
end

test("Blackrock Depths asks for the way first", function()
    local state, enter = descent(nil)
    local id, plan = enter("Detention Block")
    equal(id, nil)
    equal(#plan.choose, 4)
    Walk.choose(state, "emperor")
    id, plan = enter("Detention Block")
    equal(id, "lock")
    equal(plan.choose, nil)
    equal(plan.total, 9)
    local record = { dungeonWalk = state }
    state.route = "gone"
    equal(Walk.run(record, depths, 1001).route, nil, "a way that is no more")
end)

test("The lock of the Highway never comes before what it shuts", function()
    local state, enter, dead = descent("all")
    for _, id in ipairs({ 227, 230 }) do
        dead(id)
    end
    for _, id in ipairs({ "prisoners", "corridor" }) do
        state.skipped[id] = 1000
    end
    local id, plan = enter("East Garrison")
    equal(id, "fineous", "the garrison is on the way out of the arena")
    assert(plan.step.tips["East Garrison"], "a word about the wheel")
    dead(234)
    dead(231)
    state.done.monument = 1000
    dead(232)
    state.skipped.vault = 1000
    equal(enter("East Garrison"), "baelgar")
    local open = plan.step
    plan = select(2, enter("Shadowforge City"))
    local before = plan.way
    state.done.lock = 1000
    id, plan = enter("Shadowforge City")
    equal(id, "baelgar", "still possible from the entrance")
    assert(plan.way ~= before and open ~= plan.step and plan.step.tip, "by another way")
    equal(plan.step.title, "Bael'Gar")
    dead(235)
    state.done.lock = nil
    equal(enter("East Garrison"), "lock")
end)

test("The way of the emperor goes by its rooms and its kills", function()
    local _, enter, dead = descent("emperor")
    equal(enter("East Garrison"), "lock")
    equal(enter("West Garrison"), "angerforge", "beyond the bridge the lock is open")
    dead(236)
    equal(enter("West Garrison"), "argelmach")
    dead(237)
    local id, plan = enter("The Grim Guzzler")
    equal(id, "phalanx")
    equal(#plan.asides, 2)
    equal(enter("Chamber of Enchantment"), "flamelash", "by another door")
    dead(242)
    equal(enter("Mold Foundry"), "seven")
    dead(243)
    equal(enter("The Lyceum"), "braziers")
    equal(enter("The Iron Hall"), "magmus")
    dead(244)
    dead(2790)
    id, plan = enter("The Imperial Seat")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("The way of the key turns back to the shrine", function()
    local state, enter, dead, active = descent("key")
    equal(enter("Detention Block"), "gerstahn")
    dead(227)
    local id, plan = enter("Detention Block")
    equal(id, "arena")
    equal(plan.asides[1].id, "corridor")
    active[3981] = "ready"
    equal(enter("Detention Block"), "prisoners")
    active[3981] = nil
    dead(230)
    equal(enter("Ring of the Law"), "fineous")
    equal(enter("Shrine of Thaurissan"), "shrine", "on the way")
    dead(234)
    dead(231)
    id, plan = enter("Hall of Crafting")
    equal(id, "shrine")
    equal(plan.boss[1], "monument")
    state.done.monument = 1000
    equal(enter("Shrine of Thaurissan"), "incendius")
    dead(232)
    equal(enter("Dark Iron Highway"), "baelgar")
    dead(235)
    equal(enter("Dark Iron Highway"), nil)
end)

test("A quest makes a step of a detour and says what to take", function()
    local state, enter, _, active = descent("emperor")
    active[4136] = "on"
    local _, plan = enter("The Grim Guzzler")
    equal(plan.total, 10)
    equal(#plan.asides, 1, "Hurley alone is still a detour")
    local step = Walk.of(depths, 9543)
    equal(#Walk.quests(step, active), 1)
    active[4136] = "ready"
    equal(#Walk.quests(step, active), 0)
    equal(#Walk.quests(Walk.of(depths, 9019), { [4003] = "ready" }), 1)
    Walk.go(state, step)
    local id = enter("East Garrison")
    equal(id, "ribbly")
end)

test("What the group has walked past does not come back", function()
    local _, enter, dead = descent("key")
    dead(230)
    local id, plan = enter("East Garrison")
    equal(id, "fineous", "without Gerstahn")
    equal(plan.total, 5)
    equal(plan.done, 1)
end)

test("A step chosen by hand stays in front until it is over", function()
    local state, enter, dead = descent("emperor")
    dead(236)
    local step = Walk.of(depths, 9033)
    Walk.go(state, step)
    equal(state.done[9033], nil, "open again")
    equal(enter("The Lyceum"), "angerforge")
    dead(236)
    equal(enter("The Lyceum"), "braziers")
    step = Walk.of(depths, 9537)
    Walk.go(state, step)
    Walk.skip(state, step, 1000)
    equal(enter("The Lyceum"), "braziers")
end)

test("Scholomance puts in front the room of the crypt the group is in", function()
    local school = "scholomance"
    local state = Walk.run({}, school, 1000)
    Walk.choose(state, "gandling")
    local active = {}
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(school, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local id, plan = enter("The Reliquary")
    equal(id, "rattlegore")
    equal(plan.total, 8)
    equal(#plan.asides, 2, "Kirtonos and Jandice")
    active[5341] = "on"
    equal(enter("The Reliquary"), "southshore")
    active[5341] = nil
    dead(2811)
    id, plan = enter("The Great Ossuary")
    equal(id, "polkelt")
    assert(plan.way, "to the locked door")
    equal(enter("The Viewing Room"), "classroom", "a detour, but on the way")
    equal(enter("Headmaster's Study"), "polkelt")
    id, plan = enter("Vault of the Ravenian")
    equal(id, "ravenian", "in any order")
    equal(plan.strategy, true)
    dead(2812)
    dead(2808)
    id, plan = enter("Hall of Secrets")
    equal(id, "krastinov")
    assert(plan.way and plan.step.path["Hall of Secrets"], "back through the study")
    for _, boss in ipairs({ 2802, 2803, 2806, 2807 }) do
        dead(boss)
    end
    id, plan = enter("Headmaster's Study")
    equal(id, "gandling")
    equal(plan.strategy, true)
    dead(2801)
    id, plan = enter("Headmaster's Study")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("Scholomance with every boss passes by Ras before the crypt", function()
    local school = "scholomance"
    local state = Walk.run({}, school, 1000)
    Walk.choose(state, "all")
    local function front(room)
        Walk.reach(state, room, 1000)
        return Walk.plan(state, room, {}).step.id
    end
    equal(front("The Reliquary"), "jandice")
    equal(front("The Viewing Room"), "classroom")
    assert(state.done[11622], "with a key of theirs")
    local step, boss = Walk.encounter(school, 2810)
    Walk.kill(state, step, boss[1], 1000)
    assert(state.skipped.classroom)
end)

test("Maraudon goes by the side the group came in from", function()
    local cave, state = "maraudon", nil
    local active = {}
    local function start(route)
        state = Walk.run({}, cave, 1000)
        Walk.choose(state, route)
    end
    local function enter(room)
        Walk.reach(state, room, 1000, active)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(cave, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    start("both")
    equal(enter("Foulspore Cavern"), "noxxion")
    dead(422)
    equal(enter("The Noxious Hollow"), "razorlash")
    dead(423)
    local id, plan = enter("Poison Falls")
    equal(id, "vyletongue")
    equal(plan.asides[1].id, "meshlok")
    dead(424)
    active[7044] = "ready"
    equal(enter("Vyletongue Seat"), "celebras")
    dead(425)
    equal(enter(""), "ritual")
    equal(enter("Earth Song Falls"), "gizlock")
    dead(427)
    dead(426)
    id, plan = enter("Zaetar's Grave")
    equal(id, "theradras")
    equal(plan.strategy, true)
    dead(429)
    id, plan = enter("Zaetar's Grave")
    equal(id, "rotgrip")
    assert(plan.way)
    dead(428)
    equal(enter("Zaetar's Grave"), nil)

    start("purple")
    equal(enter("The Wicked Grotto"), "vyletongue")
    equal(enter("Earth Song Falls"), "gizlock", "beyond the jump Celebras is over")
    start("scepter")
    id, plan = enter("Earth Song Falls")
    equal(id, "gizlock")
    equal(plan.total, 4)
end)

test("Lower Blackrock Spire goes by the kills and by the named rooms", function()
    local spire = "lowerBlackrockSpire"
    local state = Walk.run({}, spire, 1000)
    local function shown(room, id, level)
        local plan = Walk.plan(state, room)
        equal(plan.step.id, id)
        local step = plan.step
        equal(step.floors and step.floors[room] or step.level, level)
        return plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(spire, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    equal(shown("Blackrock Spire", "omokk", "ogres").total, 7)
    equal(shown("Mok'Doom", "omokk", "ogres").strategy, true)
    dead(267)
    assert(shown("Mok'Doom", "voshgajin", "ogres").way)
    assert(shown("Tazz'Alaor", "voshgajin", "trollsUp").way)
    dead(268)
    shown("Tazz'Alaor", "voone", "trollsDown")
    dead(269)
    shown("Tazz'Alaor", "smolderweb", "trollsDown")
    shown("Skitterweb Tunnels", "smolderweb", "worgs")
    dead(270)
    equal(shown("Hordemar City", "zigris", "worgs").asides[1].id, "urok")
    equal(shown("Halycon's Lair", "halycon", "worgs").strategy, true)
    dead(274)
    equal(shown("Halycon's Lair", "halycon", "worgs").boss[1], 10268)
    dead(273)
    shown("Halycon's Lair", "zigris", "worgs")
    dead(272)
    shown("Hordemar City", "wyrmthalak", "worgs")
    equal(shown("Chamber of Battle", "wyrmthalak", "arena").strategy, true)
    dead(275)
    equal(Walk.plan(state, "Chamber of Battle").step, nil)
end)

-- Kills the steps of a dungeon one after the other from a room, and returns
-- the order in which the window proposes them.
local function order(dungeon, rooms)
    local state, list = Walk.run({}, dungeon, 1000), {}
    for _ = 1, 20 do
        local room = rooms[#list + 1] or rooms[#rooms]
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room)
        if not plan.step then
            return table.concat(list, " ")
        end
        list[#list + 1] = plan.step.id
        for _, boss in ipairs(plan.step.bosses) do
            Walk.kill(state, plan.step, boss[1], 1000)
        end
    end
end

test("Wailing Caverns ends with the escort from the entrance", function()
    local gully, chasm, crag = "Screaming Gully", "Winding Chasm", "Crag of the Everliving"
    equal(
        order("wailingCaverns", { "", "Pit of Fangs", gully, chasm, crag, crag, "", "Dreamer's Rock" }),
        "anacondra cobrahn pythas skum serpentis verdan naralex mutanus"
    )
    local state = Walk.run({}, "wailingCaverns", 1000)
    equal(at(state, chasm), "pythas", "the group chose the other wing first")
    equal(at(state, crag), "anacondra", "the tunnel below the Crag proves nothing")
    local step, boss = Walk.encounter("wailingCaverns", 592)
    Walk.kill(state, step, boss[1], 1000)
    equal(select(2, at(state, "Dreamer's Rock")).step.id, "skum")
end)

test("The Deadmines passes the doors by the rooms beyond them", function()
    equal(
        order("deadmines", { "", "Mast Room", "Goblin Foundry", "", "Ironclad Cove" }),
        "rhahkzor sneed gilnid cannon smite greenskin vancleef"
    )
    local state = Walk.run({}, "deadmines", 1000)
    Walk.reach(state, "Ironclad Cove", 1000)
    equal(at(state, "Ironclad Cove"), "smite")
end)

test("Shadowfang Keep and Razorfen Kraul go by the kills alone", function()
    equal(
        order("shadowfangKeep", { "" }),
        "rethilgore adamant razorclaw silverlaine springvale odo fenrus nandos arugal"
    )
    equal(order("razorfenKraul", { "" }), "jargba aggem ramtusk roogug agathelos charlga willix")
    local state = Walk.run({}, "shadowfangKeep", 1000)
    local step, boss = Walk.encounter("shadowfangKeep", 2751)
    Walk.kill(state, step, boss[1], 1000)
    local plan = Walk.plan(state, "")
    equal(plan.step.id, "razorclaw", "who took the stairs may still go back to the kitchen")
end)

-- Checks what each room shows after the kills before it: { encounters..., }
-- then { room, step, level, whether it is the strategy }.
local function follow(dungeon, stages)
    local state = Walk.run({}, dungeon, 1000)
    for _, stage in ipairs(stages) do
        if type(stage) == "number" then
            local step, boss = Walk.encounter(dungeon, stage)
            Walk.kill(state, step, boss[1], 1000)
        else
            local plan = Walk.plan(state, stage[1])
            equal(plan.step and plan.step.id, stage[2], stage[1])
            if plan.step then
                local floors = plan.step.floors
                equal(floors and floors[stage[1]] or plan.step.level, stage[3], stage[2])
                equal(plan.strategy, stage[4] == true, stage[2])
                assert(plan.strategy or plan.way, stage[2])
            end
        end
    end
end

test("Hall of Thanes goes around by the cave to Plunder", function()
    follow("hallOfThanes", {
        { "", "faldrim", "hall" },
        { "Anvilmar's Rest", "faldrim", "hall", true },
        3493,
        { "Anvilmar's Rest", "magmatus", "hall" },
        { "Dark Iron Ingress", "magmatus", "hall", true },
        3495,
        { "Dark Iron Ingress", "plunder", "hall" },
        { "The Hall of Thanes", "plunder", "hall" },
        { "", "plunder", "hall", true },
        3494,
        { "", "durgen", "hall" },
        { "Reliquary of Kings", "durgen", "hall", true },
        3496,
        { "Reliquary of Kings" },
    })
end)

test("Ruins of Lordaeron goes around the palace, Viktor also last", function()
    follow("ruinsOfLordaeron", {
        { "", "witherfang", "ruins" },
        { "King's Alley", "witherfang", "ruins", true },
        3353,
        { "King's Alley", "baron", "ruins" },
        3355,
        { "Lordamere Overlook", "viktor", "ruins" },
        { "Market Street", "abandoned", "ruins", true },
        3357,
        { "Market Street", "bjork", "ruins" },
        3412,
        { "Lordaeron Graveyard", "rathmael", "ruins", true },
        3354,
        { "Lordaeron Graveyard", "viktor", "ruins" },
        3411,
        { "Lordamere Overlook" },
    })
end)

test("Excavation Site leaves Highland Horror aside", function()
    follow("excavationWetlands", {
        { "", "saltspine", "wetlands" },
        { "Lost Marsh", "saltspine", "wetlands", true },
        3480,
        { "Lost Marsh", "shadetooth", "wetlands" },
        { "Stalker's Thicket", "shadetooth", "wetlands", true },
        3481,
        { "Lost Dig Site", "guardian", "wetlands" },
        { "Site of the Guardian", "guardian", "wetlands", true },
        3482,
        { "Site of the Guardian" },
    })
end)

test("In the City of Dalaran the room puts its boss in front", function()
    follow("cityOfDalaran", {
        { "Sewer", "atrexis", "sewers" },
        { "The Underbelly", "atrexis", "sewers", true },
        3311,
        { "The Underbelly", "anomaly", "sewers" },
        { "Dalaran", "anomaly", "city" },
        { "Path of Renewal", "enigma", "city", true },
        3301,
        { "Magus Commerce Exchange", "sentinel", "city", true },
        3302,
        3298,
        { "The Violet Hold", "devourer", "city", true },
        { "Runeweaver Square", "ancient", "city", true },
        3300,
        { "Cantrips & Crows", "ancient", "sewers" },
        3299,
        { "The Violet Citadel", "shade", "city" },
        3303,
        { "Dalaran" },
    })
    local state = Walk.run({}, "cityOfDalaran", 1000)
    local plan = Walk.plan(state, "", { [96987] = "on" })
    equal(plan.total, 8, "the tome is a step for who has its quest")
end)

test("Stratholme goes by one side, by the other or by both", function()
    local hall = "stratholme"
    local state = Walk.run({}, hall, 1000)
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, {})
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(hall, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    equal(#select(2, enter("King's Square")).choose, 3)
    Walk.choose(state, "living")
    local id, plan = enter("King's Square")
    equal(id, "timmy")
    equal(#plan.asides, 3)
    equal(plan.total, 5)
    equal(enter("The Hall of Lights"), "malor", "past Timmy")
    dead(476)
    equal(enter("The Hoard"), "willey")
    dead(475)
    equal(enter("The Scarlet Bastion"), "galford", "Timmy does not come back")
    id, plan = enter("The Crimson Throne")
    equal(id, "galford", "his archive comes before Balnazzar")
    assert(plan.way, "back to the library")
    dead(477)
    dead(478)
    equal(enter("The Crimson Throne"), nil)
    Walk.choose(state, "all")
    equal(enter("Festival Lane"), "key")
    equal(enter("Elders' Square"), "key")
    dead(482)
    equal(enter("Elders' Square"), "aurius")
    equal(enter("The Gauntlet"), "aurius")
    state.done.aurius = 1000
    equal(enter("The Gauntlet"), "nerubenkan")
    dead(480)
    dead(479)
    equal(enter("Slaughter Square"), "ramstein", "the square is open: Maleki is dead")
    dead(483)
    id, plan = enter("Slaughter Square")
    equal(id, "rivendare")
    equal(plan.way ~= nil, true)
    equal(select(2, enter("The Slaughter House")).strategy, true)
    dead(484)
    equal(enter("The Slaughter House"), nil)
    state = Walk.run({}, hall, 1000)
    Walk.choose(state, "undead")
    for _, fight in ipairs({
        { "nerubenkan", 480 },
        { "anastari", 479 },
        { "maleki", 481 },
        { "barthilas", 482 },
    }) do
        equal(enter("The Gauntlet"), fight[1])
        dead(fight[2])
    end
    equal(enter("The Gauntlet"), "ramstein")
    equal(Walk.encounter(hall, 2799).id, "skul", "a rare one has its strategy")
end)

test("Shaper's Terrace follows the four panels and offers the rest", function()
    local crater = "shapersTerrace"
    local active = {}
    local function start(route)
        local state = Walk.run({}, crater, 1000)
        Walk.choose(state, route)
        return state,
            function(room)
                Walk.reach(state, room, 1000)
                local plan = Walk.plan(state, room, active)
                Walk.note(state, room, plan.step and plan.step.id)
                return plan.step and plan.step.id, plan
            end,
            function(id)
                local step, boss = Walk.encounter(crater, id)
                Walk.kill(state, step, boss[1], 1000)
            end
    end
    local plains = "The Verdant Plains"
    local _, enter, dead = start("nanaya")
    local id, plan = enter(plains)
    equal(id, "cinder")
    equal(plan.total, 6)
    equal(plan.asides[1].id, "titanosaur")
    id, plan = enter("Ruby Spring")
    equal(id, "cinder")
    equal(plan.strategy, true)
    equal(enter("Watcher's Overlook"), "snowtalon", "in any order")
    dead(3503)
    dead(3597)
    id, plan = enter("Walk of Communion")
    equal(id, "vitrix")
    assert(plan.way, "to the cave")
    dead(3600)
    id, plan = enter("Walk of Communion")
    equal(id, "venomridge", "the two raptors are a detour")
    equal(plan.asides[1].id, "hunters")
    dead(3501)
    equal(enter("Botanical Grounds"), "bolt")
    dead(3505)
    active[95926], active[97049] = "on", "on"
    equal(enter(plains), "fragment")
    equal(enter("Pillar of Assimilation"), "nanaya")
    active[95926], active[97049] = nil, nil
    dead(3502)
    id, plan = enter("Pillar of Assimilation")
    equal(id, nil)
    equal(plan.done, plan.total)
    _, enter, dead = start("all")
    dead(3503)
    equal(enter(plains), "titanosaur")
    for _, encounter in ipairs({ 3498, 3597, 3600, 3499 }) do
        dead(encounter)
    end
    equal(enter(plains), "matriarch")
    dead(3507)
    id, plan = enter("Shaper's Plateau")
    equal(id, "thunderhoof")
    equal(plan.asides[1].id, "kingop")
end)

test("Upper Blackrock Spire goes by its rooms, one encounter for Gyth and Rend", function()
    local spire = "upperBlackrockSpire"
    local state, active = Walk.run({}, spire, 1000), {}
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(spire, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local id, plan = enter("Hall of Blackhand")
    equal(id, "runes", "the entrance hall may have this name")
    equal(plan.total, 5)
    equal(enter("Dragonspire Hall"), "runes")
    equal(enter("Hall of Binding"), "emberseer", "the door is open: the runes are out")
    dead(3062)
    active[4768] = "on"
    equal(enter("The Rookery"), "tablet")
    active[4768] = nil
    id, plan = enter("The Rookery")
    equal(id, "rend")
    equal(#plan.asides, 2)
    active[5127] = "on"
    equal(enter("Hall of Blackhand"), "goraluk")
    active[5127] = nil
    equal(enter("Blackrock Stadium"), "rend")
    dead(3063)
    assert(state.done[10339], "Gyth stands for both")
    active[5127] = "on"
    equal(enter("Blackrock Stadium"), "beast", "Goraluk is behind the group")
    dead(3068)
    id, plan = enter("The Furnace")
    equal(id, "drakkisath")
    equal(plan.asides[1].id, "valthalak")
    assert(plan.way and not plan.strategy, "the way back to the throne")
    equal(select(2, enter("Spire Throne")).strategy, true)
    dead(3069)
    id, plan = enter("Spire Throne")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("Zul'Farrak goes on by the kills, without rooms", function()
    local city = "zulfarrak"
    local state = Walk.run({}, city, 1000)
    Walk.choose(state, "chief")
    local active = {}
    local function front()
        local plan = Walk.plan(state, "Zul'Farrak", active)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(city, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local id, plan = front()
    equal(id, "theka")
    equal(plan.total, 6)
    equal(#plan.asides, 1, "Antu'sul")
    dead(596)
    dead(597)
    equal(front(), "cages")
    dead(598)
    equal(front(), "stairs", "the cages were opened")
    dead(599)
    equal(front(), "weegli")
    active[2768] = "on"
    state.done.weegli = 1000
    equal(front(), "bly", "with his quest")
    active[2768] = nil
    id, plan = front()
    equal(id, "ukorz")
    equal(#plan.asides, 3)
    dead(600)
    id, plan = front()
    equal(id, nil)
    equal(plan.done, plan.total)
    Walk.choose(state, "all")
    equal(front(), "antusul")
end)

local function journey(dungeon, route, active)
    local state = Walk.run({}, dungeon, 1000)
    Walk.choose(state, route)
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id, name)
        local step, boss = Walk.encounter(dungeon, id, name)
        Walk.kill(state, step, boss[1], 1000)
    end
    return enter, dead, state
end

test("Uldaman goes from the three dwarves to Archaedas", function()
    local active = {}
    local enter, dead = journey("uldaman", "all", active)
    active[2284] = "on"
    equal(enter("Hall of the Keepers"), "paladin")
    active[2284] = nil
    local id, plan = enter("Hall of the Keepers")
    equal(id, "dwarves")
    equal(plan.total, 9)
    dead(548)
    equal(enter("Dig Two"), "revelosh")
    dead(547)
    id, plan = enter("Map Chamber")
    equal(id, "ironaya")
    assert(plan.way, "the staff, before the fight")
    id, plan = enter("Echomok Cavern")
    equal(id, "sentinel", "Ironaya left behind")
    equal(plan.strategy, true)
    equal(plan.asides[1].id, "annora")
    dead(1887)
    equal(enter("Temple Hall"), "keeper")
    dead(551)
    id, plan = enter("Temple Hall")
    equal(id, "galgann")
    equal(plan.step.floors["Temple Hall"], "caves")
    dead(552)
    equal(enter("The Stone Vault"), "grimlok")
    dead(553)
    equal(enter("Hall of the Crafters"), "keepers")
    id = enter("Khaz'goroth's Seat")
    equal(id, "archaedas", "beyond the door the four are dead")
    dead(554)
    id, plan = enter("Khaz'goroth's Seat")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("Uldaman from the back starts at the Obsidian Sentinel", function()
    local enter, dead = journey("uldaman", "back")
    local id, plan = enter("")
    equal(id, "sentinel")
    equal(plan.total, 6)
    dead(552)
    id = enter("Dig Three")
    equal(id, "grimlok", "the ones passed by stay behind")
    equal(journey("uldaman", "annora")(""), "annora")
end)

test("Krol'dok goes by the kills, Toof by the one of Mugg too", function()
    for _, room in ipairs({ "", "Krol'dok Stronghold" }) do
        local enter, dead, state = journey("kroldokStronghold", "all")
        local id, plan = enter(room)
        equal(id, "grox")
        equal(plan.total, 6)
        equal(plan.strategy, false)
        dead(3452)
        equal(enter(room), "ashka", "Grox passed by")
        dead(3449)
        equal(enter(room), "toof", "Ashka passed by")
        dead(3451)
        assert(state.done[264773], "Mugg is beyond the bridge of Toof")
        id, plan = enter(room)
        equal(id, nil)
        equal(plan.done, plan.total)
    end
end)

test("The key of Krol'dok leaves out Nar'gurk and the bridge", function()
    local enter, dead, state = journey("kroldokStronghold", "key")
    local id, plan = enter("")
    equal(id, "zarmok")
    equal(plan.asides[1].id, "grox")
    dead(3452)
    id, plan = enter("")
    equal(id, "gate")
    equal(plan.asides[1].id, "ashka")
    Walk.kill(state, plan.step, "gate", 1000)
    id, plan = enter("")
    equal(id, "mugg")
    equal(plan.asides[1].id, "kroog")
    equal(plan.total, 3)
end)

test("Blackmaw Hold goes by its rooms outside and by the kills inside", function()
    local hold = "blackmawHold"
    local state = Walk.run({}, hold, 1000)
    Walk.choose(state, "all")
    local function enter(room)
        local plan = Walk.plan(state, room, {})
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(hold, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    equal(enter(""), "impaan")
    local id, plan = enter("Festering Grotto")
    equal(id, "withermaw", "the cave first")
    assert(plan.way and plan.step.floors["Festering Grotto"] == "grotto")
    dead(3315)
    equal(enter("Bonesnout's Thicket"), "bonesnout")
    dead(3322)
    id, plan = enter("Defiled Peak")
    equal(id, "impaan")
    equal(plan.strategy, true)
    dead(3316)
    equal(enter("Bonesnout's Thicket"), "spirit")
    equal(enter("Blackmaw Hold"), "spirit")
    dead(3336)
    id, plan = enter("Blackmaw Hold")
    equal(id, "north", "the way down, by hand")
    Walk.kill(state, plan.step, "north", 1000)
    equal(enter("Blackmaw Hold"), "bloodmane")
    dead(3327)
    equal(enter("Blackmaw Hold"), "descent")
    dead(3323)
    assert(state.done.descent, "the Behemoth proves it")
    equal(enter("Blackmaw Hold"), "varrox")
    dead(3334)
    id, plan = enter("Blackmaw Hold")
    equal(id, nil)
    equal(plan.done, 9)
end)

test("Straight to Varrox: the bridge, the jump and two fights", function()
    local state = Walk.run({}, "blackmawHold", 1000)
    Walk.choose(state, "varrox")
    local plan = Walk.plan(state, "Bonesnout's Thicket", {})
    equal(plan.step.id, "jump", "Bonesnout is not on this way")
    equal(plan.total, 3)
    Walk.kill(state, plan.step, "jump", 1000)
    equal(Walk.plan(state, "Blackmaw Hold", {}).step.id, "behemoth")
end)

-- One wing of Dire Maul: `shown` is the step in front, `dead` ends a fight.
local function maul(wing, route)
    local state, active = Walk.run({}, wing, 1000), {}
    if route then
        Walk.choose(state, route)
    end
    local function shown(id)
        local plan = Walk.plan(state, "", active)
        equal(plan.step and plan.step.id, id)
        assert(id == nil or plan.way and not plan.strategy, "the map, no room has a name")
        return plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(wing, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local function done(id)
        local step = shown(id).step
        for _, boss in ipairs(step.bosses) do
            Walk.kill(state, step, boss[1], 1000)
        end
    end
    return shown, dead, done, active, state
end

test("Dire Maul East: the whole way, or the jump without Pusillin", function()
    local shown, dead, done = maul("direMaulEast", "all")
    equal(shown("pusillin").total, 6)
    dead(2792)
    shown("lethtendris")
    dead(345)
    shown("hydrospawn")
    dead(344)
    shown("zevrim")
    dead(343)
    done("ironbark")
    equal(shown("alzzin").asides[1].id, "isalien")
    dead(346)
    shown(nil)
    shown, dead, done = maul("direMaulEast", "jump")
    done("jump")
    shown("below")
    dead(344)
    dead(343)
    done("ironbark")
    dead(346)
    equal(shown(nil).total, 5)
end)

test("Dire Maul West: the pylons by hand, all proved by Immol'thar", function()
    local shown, dead, done, active, state = maul("direMaulWest")
    done("pylon1")
    shown("tendris")
    dead(350)
    done("portico")
    equal(shown("kalendris").asides[1].id, "tsuzee")
    dead(348)
    done("pylon2")
    dead(347)
    done("pylon3")
    done("cell")
    shown("pylons")
    dead(349)
    assert(state.done.pylon4 and state.done.pylon5)
    shown("prince")
    active[7631] = "on"
    shown("dreadsteed")
    dead(2793)
    active[7703] = "on"
    equal(#Walk.quests(shown("prince").step, active), 1)
    dead(361)
    shown(nil)
end)

test("Dire Maul North: the tribute leaves the guards alive, the other way does not", function()
    local shown, dead, done, active = maul("direMaulNorth", "tribute")
    equal(shown("sneak").asides[1].id, "library")
    done("sneak")
    active[7481] = "on"
    done("library")
    for _, id in ipairs({ "key", "trap", "tannin", "suit", "disguise" }) do
        done(id)
    end
    shown("king")
    dead(368)
    done("tribute")
    shown(nil)
    shown, dead, done, active = maul("direMaulNorth", "all")
    for index, id in ipairs({ "moldar", "kreeg", "fengus" }) do
        shown(id)
        dead(361 + index)
    end
    done("courtyard")
    equal(shown("slipkik").asides[1].id, "knot")
    dead(365)
    active[5525] = "ready"
    done("knot")
    dead(366)
    shown("chorush")
    dead(368)
    shown(nil)
end)

test("The Barrow Deeps goes in the order of the entrance, then through the prison", function()
    local deeps, state = "barrowDeeps", nil
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(deeps, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local function start(route)
        state = Walk.run({}, deeps, 1000)
        Walk.choose(state, route)
    end
    start("north")
    for _, stop in ipairs({
        { 3483, "well" },
        { 3489, "khalith" },
        { 3484, "amethrax" },
        { 3491, "chillhowl" },
    }) do
        equal(enter("Shimmering Cavern"), stop[2])
        dead(stop[1])
    end
    equal(enter("Lair of the Seer"), "tangleclaw")
    dead(3486)
    equal(enter("Lair of the Seer"), nil)
    start("south")
    for _, stop in ipairs({ { 3486, "tangleclaw" }, { 3491, "chillhowl" }, { 3484, "amethrax" } }) do
        equal(enter("Blackmaw Den"), stop[2])
        dead(stop[1])
    end
    local id, plan = enter("Fungi Forest")
    equal(id, "khalith")
    assert(plan.way)
    id, plan = enter("Silken Hollow")
    equal(id, "khalith")
    equal(plan.strategy, true)
    dead(3489)
    equal(enter("Silken Hollow"), "well")
    Walk.choose(state, "prison")
    equal(enter("Shimmering Cavern"), "gate")
    equal(enter("Vor'danaar Prison"), "dellynar", "inside, the door is open")
    equal(enter("Prison of Desire"), "ravus", "either side first")
    dead(3485)
    equal(enter("Prison of Desire"), "dellynar")
    dead(3487)
    equal(enter("Vor'danaar Prison"), "sonya")
    dead(3490)
    id, plan = enter("Seat of the Raven")
    equal(id, "revive")
    equal(plan.strategy, false)
    assert(plan.way)
    id, plan = enter("Vault of Chains")
    equal(id, "umbrinoth", "the passage is open")
    equal(plan.strategy, true)
    dead(3488)
    equal(enter("Vault of Chains"), nil)
end)

test("Every room of the Barrow Deeps has its way and a line on the map it shows", function()
    local data = addon.DungeonWalkData.barrowDeeps
    local caves = { "Fungi Forest", "Silken Hollow", "Lucent Grotto", "Shimmering Cavern" }
    caves[5], caves[6] = "Blackmaw Den", "Lair of the Seer"
    for _, step in ipairs(data.steps) do
        for _, room in ipairs(caves) do
            equal((step.floors or {})[room] or step.level, "caves", step.id .. " " .. room)
            local arrived = step.rooms and step.rooms[1] == room
            assert(arrived or step.way[room] or step.id == "khalith" and step.way[1], step.id .. " " .. room)
            assert(arrived or step.path[room] or step.path[1], step.id .. " " .. room)
        end
    end
end)

test("Onyxia's Lair names no room: her pull is after the Warders", function()
    local state = Walk.run({}, "onyxiasLair", 1000)
    local plan = Walk.plan(state, "")
    equal(plan.step.id, "warders")
    assert(plan.way)
    local step, boss = Walk.encounter("onyxiasLair", 1084)
    equal(step.id, "onyxia")
    Walk.kill(state, step, boss[1], 1000)
    plan = Walk.plan(state, "Onyxia's Lair")
    equal(plan.step, nil)
    equal(plan.done, 2)
end)

test("The three wings of Hyjal Summit go in the order chosen", function()
    local raid, state = "hyjalSummit", nil
    local active = {}
    local function start(route)
        state = Walk.run({}, raid, 1000)
        Walk.choose(state, route)
    end
    local function enter(room)
        Walk.reach(state, room, 1000, active)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(raid, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local starts = { north = "gloomlurker", east = "decay", south = "anara" }
    for route, first in pairs(starts) do
        start(route)
        local id, plan = enter("The Rootspire")
        equal(id, "bandalar")
        equal(plan.total, 13)
        dead(3337)
        equal(enter("Hyjal Summit"), first, "no room says the name of the raid")
    end
    start("south")
    dead(3337)
    equal(enter("Verdant Labyrinth"), "decay", "the wing the group is in goes first")
    equal(enter("Southern Peaks"), "anara")
    for _, id in ipairs({ 3341, 3342 }) do
        dead(id)
    end
    equal(enter(""), "stillwind")
    dead(3343)
    local id, plan = enter("Southern Peaks")
    equal(id, "gloomlurker")
    assert(plan.way and plan.step.path["Southern Peaks"], "back to the first platform")
    dead(3338)
    equal(enter("The Undergrove"), "gharalis")
    id, plan = enter("The Sunken Monolith")
    equal(id, "gharalis")
    equal(plan.strategy, true)
    dead(3345)
    equal(enter("Hyjal Caverns"), "kathris")
    equal(select(2, enter("Burial Chamber")).strategy, true)
    dead(3346)
    id, plan = enter("Burial Chamber")
    equal(id, "decay")
    equal(plan.step.floors["Burial Chamber"], "undergrove", "first out of the cave")
    -- A change of mind: what is dead stays dead.
    Walk.choose(state, "east")
    equal(enter(""), "decay")
    id, plan = enter("Emerald Antechamber")
    equal(id, "council", "the hall opens only after the three wings")
    equal(plan.done, 10)
    dead(3347)
    dead(3348)
    id, plan = enter("Emerald Antechamber")
    equal(id, "wildKing")
    assert(plan.way)
    equal(select(2, enter("Pinnacle of the Dream")).strategy, true)
    dead(3349)
    equal(enter("Pinnacle of the Dream"), nil)

    start("last")
    id, plan = enter("The Rootspire")
    equal(id, "council")
    equal(plan.total, 3)
end)

-- A run without quests: the step in front in a room, and the kills.
local function group(dungeon)
    local state = Walk.run({}, dungeon, 1000)
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, {})
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(dungeon, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    return enter, dead, state
end

test("The Drowned City asks for the two pearls until the barrier is behind", function()
    local enter, dead, state = group("drownedCity")
    equal(enter("Sunken Hollow"), "zulalai")
    dead(3474)
    equal(enter("Flooded Shrine"), "vartaka")
    equal(enter("Altar of the Serpent"), "dreadrise", "in any order")
    dead(3475)
    equal(enter("Deep Archives"), "pearlSouth")
    equal(enter("Ataal'Byzal"), "elemental")
    equal(enter("Eternal Amphitheater"), "marrow")
    assert(state.done.pearlSouth and state.done.pearlNorth)
    dead(3478)
    equal(enter("Eternal Amphitheater"), "dreadrise", "still to be done")
    local id, plan = enter("Abyssal Dais")
    equal(id, "minloth")
    equal(plan.strategy, true)
end)

test("Gnomeregan keeps Grubbis in front on the ledge over the Hall of Gears", function()
    local enter, dead, state = group("gnomeregan")
    local id, plan = enter("The Hall of Gears")
    equal(id, "grubbis")
    assert(plan.way)
    dead(2769)
    assert(state.skipped.grubbis, "nobody climbs back")
    equal(enter("The Hall of Gears"), "electrocutioner")
    dead(2770)
    equal(enter("Launch Bay"), "pummeler")
    dead(2771)
    id, plan = enter("Engineering Labs")
    equal(id, "thermaplugg")
    equal(plan.step.floors[plan.room], "bay", "down the elevator first")
    id, plan = enter("Tinkers' Court")
    equal(id, "thermaplugg")
    equal(plan.strategy, true)
    dead(2772)
    equal(enter("Tinkers' Court"), nil)
end)

test("Blackfathom Deeps goes by the kills, then by the rooms of the temple", function()
    local enter, dead = group("blackfathomDeeps")
    local id, plan = enter("The Pool of Ask'ar")
    equal(id, "ghamoora")
    equal(plan.strategy, true)
    dead(2697)
    equal(enter("The Pool of Ask'ar"), "sarevess")
    dead(2699)
    dead(2704)
    equal(enter(""), "lorgus")
    dead(2710)
    id, plan = enter("Moonshrine Ruins")
    equal(id, "kelris")
    equal(#plan.asides, 2)
    equal(enter("The Forgotten Pool"), "serrakis")
    dead(2766)
    equal(enter("Moonshrine Sanctum"), "braziers")
    equal(enter("Aku'mai's Lair"), "akumai")
end)

test("Razorfen Downs goes from the gong to the top of the spiral", function()
    local enter, dead = group("razorfenDowns")
    equal(enter("The Caller's Chamber"), "tutenkash")
    dead(2780)
    local id, plan = enter("The Murder Pens")
    equal(id, "mordresh")
    equal(plan.asides[1].id, "plaguemaw")
    dead(2782)
    equal(enter("Spiral of Thorns"), "glutton")
    dead(2784)
    id, plan = enter("Spiral of Thorns")
    equal(id, "amnennar")
    assert(plan.way)
    dead(2785)
    equal(enter("Spiral of Thorns"), nil)
end)

test("The small dungeons go boss by boss, with their detours aside", function()
    local state
    local function shown(room, id)
        local plan = Walk.plan(state, room, {})
        equal(plan.step and plan.step.id, id)
        return plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(state.key, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    state = Walk.run({}, "ragefireChasm", 1000)
    equal(shown("Cleft of Shadow", "oggleflint").total, 4)
    dead(2733)
    shown("", "bazzalan")
    dead(2734)
    dead(2735)
    shown("", nil)

    state = Walk.run({}, "stockade", 1000)
    dead(2756)
    equal(shown("", "dextren").asides[1].id, "bruegal")
    dead(2759)
    dead(2757)
    dead(2758)
    equal(shown("", "bazil").total, 5)

    state = Walk.run({}, "scarletLibrary", 1000)
    assert(shown("Huntsman's Cloister", "loksey").way)
    dead(446)
    assert(shown("Gallery of Treasures", "doan").way)
    dead(447)
    shown("Athenaeum", "key")

    state = Walk.run({}, "scarletGraveyard", 1000)
    equal(shown("Chamber of Atonement", "vishas").strategy, true)
    dead(444)
    equal(shown("Forlorn Cloister", "thalnos").asides[1].id, "rares")
    equal(shown("Honor's Tomb", "thalnos").strategy, true)
    dead(445)
    shown("Honor's Tomb", nil)

    state = Walk.run({}, "scarletArmory", 1000)
    assert(shown("Footman's Armory", "herod").way)
    equal(shown("Hall of Champions", "herod").strategy, true)

    state = Walk.run({}, "scarletCathedral", 1000)
    equal(shown("Chapel Gardens", "mograine").asides[1].id, "fairbanks")
    dead(450)
    assert(state.done[3977], "one encounter for both")
    shown("Crusader's Chapel", nil)
end)

local Return = addon.DungeonWalkReturn
local function levels(pages)
    local list = {}
    for index, page in ipairs(pages) do
        list[index] = page.level
    end
    return table.concat(list, " ")
end

-- Thousands of instructions that something takes.
local function cost(action)
    local count = 0
    debug.sethook(function()
        count = count + 1
    end, "", 1000)
    local result = action()
    debug.sethook()
    return result, count
end

test("After a wipe every step has a way from the entrance", function()
    for name, data in pairs(addon.DungeonWalkData) do
        local active = {}
        for _, id in ipairs(Walk.questIDs(name)) do
            active[id] = "on"
        end
        for _, link in ipairs(data.back and data.back.links or {}) do
            assert(data.levels[link[1]] and data.levels[link[4]], name)
            assert(not link.way or #link.way <= 40, link.way)
        end
        for _, route in ipairs(data.routes or { {} }) do
            local state = Walk.run({}, name, 1000)
            state.route = route.id
            local first
            for _, entry in ipairs(Walk.steps(state, active)) do
                local step = entry.step
                local where = name .. " " .. (route.id or "") .. " " .. step.id
                local pages, spent = cost(function()
                    return Return.pages(state, step, active, {})
                end)
                -- In one frame of the game: it was 44,000 in the Hyjal Summit, half a second.
                assert(spent < 400, where .. " takes " .. spent)
                if data.entrance then
                    equal(pages, nil, where)
                else
                    assert(pages and #pages > 0, where)
                    first = first or pages[1].level
                    equal(pages[1].level, first, where)
                    for index, page in ipairs(pages) do
                        local level = data.levels[page.level]
                        assert(#page.path >= 2 and #page.path % 2 == 0, where)
                        equal(page.next ~= nil or page.way ~= nil, index < #pages, where)
                        assert(#pages == 1 or page.name, where .. " " .. page.level)
                        for point = 1, #page.path, 2 do
                            local x, y = page.path[point], page.path[point + 1]
                            assert(x >= 0 and x <= 1 and y >= 0 and y <= 1, where)
                            assert(not level.plan or onRoad(level, x, y), where .. " " .. point)
                        end
                    end
                    equal(pages[#pages].goal, step.title)
                end
                for _, boss in ipairs(step.bosses) do
                    state.done[boss[1]] = 1000
                end
            end
        end
    end
end)

test("The way back goes along the roads as they are drawn", function()
    local function pagesTo(name, route, id, done)
        local state = Walk.run({}, name, 1000)
        state.route = route
        for _, creature in ipairs(done or {}) do
            state.done[creature] = 1000
        end
        for _, step in ipairs(Walk.data(name).steps) do
            if step.id == id then
                return Return.pages(state, step, {}, {}), step
            end
        end
    end
    -- Whether a way passes by every point of a drawn one, in order.
    local function follows(way, drawn)
        local place = 1
        for index = 1, #drawn, 2 do
            local x, y = drawn[index], drawn[index + 1]
            while place < #way and math.abs(way[place] - x) + math.abs(way[place + 1] - y) > 0.001 do
                place = place + 2
            end
            if place >= #way then
                return false
            end
        end
        return true
    end
    -- The second ramp of Maraudon turns under the bridge, the web of Khalith goes down
    -- in a spiral: near the road before, but not on it.
    local pages, step = pagesTo("maraudon", "scepter", "landslide", { "ritual" })
    assert(follows(pages[#pages].path, step.path[1]), "the bridge, not a jump onto it")
    pages, step = pagesTo("barrowDeeps", "north", "khalith")
    assert(follows(pages[1].path, step.path[1]), "down the spiral")
    -- First the cell of Gor'shak, then out again to Kharan.
    pages, step = pagesTo("blackrockDepths", "key", "prisoners", { 9018 })
    assert(follows(pages[1].path, step.path[1]), "both cells")
end)

test("The way back in Blackrock Depths minds the key and the shut door", function()
    local state = Walk.run({}, "blackrockDepths", 1000)
    local steps = {}
    for _, step in ipairs(Walk.data("blackrockDepths").steps) do
        steps[step.id] = step
    end
    Walk.choose(state, "key")
    state.done[9018], state.done.arena, state.done[9056] = 1, 1, 1
    local function way(id, held)
        return levels(Return.pages(state, steps[id], {}, held))
    end
    equal(way("incendius", {}), "prison arena city highway")
    equal(way("incendius", { [11000] = true }), "prison highway")
    state.done.lock = 1
    equal(way("incendius", { [11000] = true }), "prison city highway", "the giant door is shut")
    equal(way("baelgar", { [11000] = true }), "prison highway")
    Walk.choose(state, "emperor")
    equal(way("magmus", {}), "prison garrison tavern throne", "one of the group has the key")
    Walk.choose(state, "all")
    equal(way("magmus", {}), "prison arena garrison tavern throne")
end)

test("Coming back in keeps the step of the wipe until the next kill", function()
    local record = {}
    local state = Walk.run(record, "blackrockDepths", 1000)
    Walk.leave(state)
    equal(state.back, nil, "nothing done yet: the first way starts from the entrance")
    Walk.choose(state, "emperor")
    for _, id in ipairs({ "lock", 9033, 8983, 9502, 9156 }) do
        state.done[id] = 1000
    end
    Walk.leave(state, "seven")
    state = Walk.run(record, "blackrockDepths", 1200)
    equal(state.back.step, "seven")
    local pages = Return.pages(state, Walk.plan(state, "", {}).step, {}, {})
    equal(Return.page(state, pages, 1, ""), 1)
    equal(Return.page(state, pages, 1, "East Garrison"), 2)
    equal(Return.page(state, pages, 2, "The Grim Guzzler"), 3)
    equal(Return.page(state, pages, 3, "Detention Block"), 3, "never back by itself")
    equal(Walk.plan(state, "The Lyceum", {}).step.id, "seven", "a room passed through changes nothing")
    equal(Walk.plan(state, "Summoners' Tomb", {}).arrived, true)
    local step, boss = Walk.encounter("blackrockDepths", 243)
    Walk.kill(state, step, boss[1], 1300)
    equal(state.back, nil)
end)

test("On the way back the page turns with every room that belongs to one map", function()
    local function way(name, route, id)
        local state = Walk.run({}, name, 1000)
        if route then
            Walk.choose(state, route)
        end
        for _, step in ipairs(Walk.data(name).steps) do
            if step.id == id then
                local pages = Return.pages(state, step, {}, {})
                return function(index, room)
                    return Return.page(state, pages, index, room, step)
                end,
                    levels(pages)
            end
        end
    end
    local page, list = way("blackrockDepths", "emperor", "magmus")
    equal(list, "prison garrison tavern throne")
    for room, index in pairs({
        ["Detention Block"] = 1,
        ["West Garrison"] = 2,
        ["The Manufactory"] = 2,
        ["The Grim Guzzler"] = 3,
        ["Mold Foundry"] = 4,
        ["The Lyceum"] = 4,
        ["Shadowforge City"] = 1,
    }) do
        equal(page(1, room), index, room)
        equal(page(4, room), 4, "never back: " .. room)
    end
    page = way("deadmines", nil, "vancleef")
    equal(page(1, "Goblin Foundry"), 1)
    equal(page(1, "Ironclad Cove"), 2)
    page, list = way("scholomance", "gandling", "gandling")
    equal(list, "entry hall classes above below")
    equal(page(1, "The Great Ossuary"), 2, "the hall, for who goes to the crypt")
    equal(page(2, "The Viewing Room"), 3)
    equal(page(3, "Headmaster's Study"), 4)
    page = way("scholomance", "gandling", "jandice")
    equal(page(1, "The Great Ossuary"), 2, "off her way: the hall it is drawn on")
    page, list = way("lowerBlackrockSpire", nil, "wyrmthalak")
    equal(list, "ogres trollsUp trollsDown worgs arena")
    equal(page(1, "Hordemar City"), 1, "the hall of the entrance has the name of a later one")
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
                { x = 0, y = 0, dx = 30, dy = 0, length = 30, till = 30 },
                { x = 30, y = 0, dx = 0, dy = 20, length = 20, till = 50 },
            },
        },
    }
    Diagram.layTrail(drawn)
    equal(drawn.dots[1].alpha, 0, "born at the start")
    equal(drawn.dots[2].x, 25)
    equal(drawn.dots[3].x .. " " .. drawn.dots[3].y, "35 -10")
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
