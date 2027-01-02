local addon, _, equal, test = ...
local Walk = addon.DungeonWalk
-- The rules of a run, mostly in the Sunken Temple: steps, rooms, kills, ticks.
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
    equal(front(), "hole")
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

test("A road closes at the start of the fight it leads to, and a wrong kill opens nothing", function()
    local function start(dungeon, route)
        local state = Walk.run({}, dungeon, 1000)
        if route then
            Walk.choose(state, route)
        end
        return state
    end
    local west = start("direMaulWest")
    for _, creature in ipairs({ "pylon1", 11489 }) do
        west.done[creature] = 1000
    end
    local plan = Walk.plan(west, "", {})
    equal(plan.step.id, "portico")
    equal(plan.to.id, "kalendris")
    equal(plan.boss[1], 11487, "his strategy can be read on the road")
    equal(plan.next, "Dentro, poi il corridoio a sinistra")
    equal(Walk.pull(west, 348, nil, 1010), false)
    plan = Walk.plan(west, "", {})
    equal(plan.step.id, "kalendris", "a fight is enough, a wipe too")
    assert(west.guessed.portico and not west.done[11487])
    -- Tendris on the way in, with nobody pressing for the first pylon: left behind, still open.
    west = start("direMaulWest")
    local step, boss = Walk.encounter("direMaulWest", 350)
    Walk.pull(west, 350, nil, 1000)
    equal(Walk.plan(west, "", {}).step.id, "pylon1", "a fight says nothing of it")
    Walk.slay(west, step, boss[1], 1010)
    equal(Walk.plan(west, "", {}).step.id, "portico")
    assert(west.skipped.pylon1 and not west.done.pylon1)
    Walk.pull(west, 349, nil, 1020)
    assert(west.done.pylon1 and west.done.pylon4 and west.done.cell, "Immol'thar can be fought")
    assert(not west.done[11488], "no boss is taken for dead")
    -- On the other way of the east wing nobody has jumped.
    local east = start("direMaulEast", "all")
    Walk.pull(east, 344, nil, 1000)
    equal(east.done.jump, nil)
    -- An item in the bags since another day does not say where the group is.
    local north = start("direMaulNorth", "tribute")
    Walk.have(north, { "courtyard", item = 18266 }, 1000)
    equal(Walk.plan(north, "", {}).step.id, "sneak")
    north = start("direMaulNorth", "tribute")
    Walk.have(north, { "courtyard", item = 18266 }, 1000, true)
    equal(Walk.plan(north, "", {}).step.id, "trap")
    Walk.have(north, { "tannin", item = 18240 }, 1000, true)
    equal(Walk.plan(north, "", {}).step.id, "suit")
end)

test("Every road of a dungeon leads to a step, on every way", function()
    for dungeon, data in pairs(addon.DungeonWalkData) do
        for _, route in ipairs(data.routes or { {} }) do
            local state = Walk.run({}, dungeon, 1000)
            state.route = route.id
            for _, entry in ipairs(Walk.steps(state, {})) do
                if entry.step.walk then
                    state.target = entry.step.id
                    local plan = Walk.plan(state, "", {})
                    assert(plan.to and plan.next and plan.boss, dungeon .. " " .. entry.step.id)
                end
            end
        end
    end
end)
