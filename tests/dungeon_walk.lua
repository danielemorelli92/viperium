return function(addon, test, equal)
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
                assert(not step.optional or step.aside and step.during, step.id)
                for _, boss in ipairs(step.bosses) do
                    assert(Guide.boss(name, boss[1]), step.id .. " " .. boss[1])
                    assert(boss.name or #boss > 1, step.id .. " has no sign of the kill")
                end
                for _, list in ipairs({ step.rooms or {}, step.near or {} }) do
                    for _, room in ipairs(list) do
                        assert(known[room], room)
                    end
                end
                for room in pairs(step.way) do
                    assert(room == 1 or known[room], tostring(room))
                end
                for _, list in ipairs({ step.proves or {}, step.during or {} }) do
                    for _, id in ipairs(list) do
                        assert(steps[id], id)
                    end
                end
            end
            for _, level in pairs(data.levels) do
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

    test("A walk goes from step to step as the bosses die", function()
        local state = run()
        local id, plan = at(state, "")
        equal(id, "defenders")
        equal(plan.asides[1].id, "basement")
        equal(plan.strategy, false)
        Walk.kill(state, plan.step, 5714, 1000)
        equal(at(state, "Hall of the Cursed"), "defenders")
        kill(state, 3589)
        id, plan = at(state, "Lair of the Chosen")
        equal(id, "drakes")
        assert(plan.way:find("ovest"))
        assert(state.done[5715], "Jammal'an dead means the six defenders are dead")
        equal(plan.done, 2)
        kill(state, 3588)
        id, plan = at(state, "The Pit of Sacrifice")
        equal(id, "drakes")
        equal(plan.boss[1], 5720)
        kill(state, 487)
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
        equal(at(state, "Stanza mai vista"), "defenders")
        id, plan = at(state, "Lair of the Chosen")
        equal(id, "jammalan")
        equal(plan.strategy, true)
        kill(state, 492)
        equal(at(state, "Sanctum of the Fallen God"), "defenders")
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

    test("Encounters are known by ID or by name, others are ignored", function()
        local step, boss = Walk.encounter(key, 999999, "Zolo")
        equal(step.id, "defenders")
        equal(boss[1], 5712)
        equal(Walk.encounter(key, 999999, "Ragnaros"), nil)
        equal(Walk.encounter(key, nil, nil), nil)
    end)
end
