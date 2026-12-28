local _, addon = ...
-- Follows a group through a dungeon: which step it is at and where to go from
-- the room it stands in. The client gives no position inside an instance, so
-- it goes by three facts: the name of the room, the fights that start and end,
-- and what the player ticks by hand. The steps are in ViperiumDB
-- (WalkSunkenTemple.lua, with their format, and the other Walk files); DungeonWalkHud.lua shows them.
local Walk = {
    -- Seconds outside after which a run is over and the next one starts afresh.
    keep = 1800,
    -- Seconds after a kill in which a second report of it is not a new run.
    again = 60,
    trail = 40,
}
addon.DungeonWalk = Walk

function Walk.data(key)
    return key and addon.DungeonWalkData[key]
end

local function contains(list, value)
    for _, entry in ipairs(list or {}) do
        if entry == value then
            return true
        end
    end
    return false
end

--- The run saved in `record` (the character's private data), or a new one.
--- A run is { key, at, done = { [creature] = time }, trail }.
function Walk.run(record, key, now)
    local run = record.dungeonWalk
    if
        type(run) ~= "table"
        or run.key ~= key
        or type(run.done) ~= "table"
        or type(run.at) ~= "number"
        or now - run.at > Walk.keep
        or run.at > now + 60
    then
        run = { key = key, done = {}, trail = {} }
        record.dungeonWalk = run
    end
    run.at = now
    for _, field in ipairs({ "trail", "skipped" }) do
        if type(run[field]) ~= "table" then
            run[field] = {}
        end
    end
    return run
end

function Walk.finished(run, step)
    for _, boss in ipairs(step.bosses) do
        if not run.done[boss[1]] then
            return false
        end
    end
    return true
end

function Walk.kill(run, step, creature, now)
    run.done[creature] = run.done[creature] or now
    run.stay = step.stay or run.stay
    for _, id in ipairs(step.proves or {}) do
        for _, other in ipairs(Walk.data(run.key).steps) do
            if other.id == id then
                for _, boss in ipairs(other.bosses) do
                    run.done[boss[1]] = run.done[boss[1]] or now
                end
            end
        end
    end
end

--- The step and the boss of an encounter, by its ID or its name.
function Walk.encounter(key, id, name)
    for _, step in ipairs(Walk.data(key).steps) do
        for _, boss in ipairs(step.bosses) do
            local same = type(name) == "string" and boss.name == name
            for index = 2, #boss do
                same = same or boss[index] == id
            end
            if same then
                return step, boss
            end
        end
    end
end

--- The step a creature belongs to.
function Walk.of(key, creature)
    for _, step in ipairs(Walk.data(key).steps) do
        for _, boss in ipairs(step.bosses) do
            if boss[1] == creature then
                return step, boss
            end
        end
    end
end

--- A fight has started. A boss already dead is alive only in a new copy of
--- the instance: the run starts again. Returns whether it did.
function Walk.pull(run, id, name, now)
    local _, boss = Walk.encounter(run.key, id, name)
    local died = boss and run.done[boss[1]]
    if died and now - died >= Walk.again then
        run.done, run.trail, run.skipped = {}, {}, {}
        run.base, run.seen, run.stay = nil, nil, nil
        return true
    end
    return false
end

local function open(run, id)
    for _, step in ipairs(Walk.data(run.key).steps) do
        if step.id == id then
            return not Walk.finished(run, step) and not run.skipped[id]
        end
    end
end

--- The room the group is really in. A balcony has the name of the hall below
--- it: until its step is over it belongs to its ring, unless the group comes from
--- that floor. So does a place without a name after the ring, but only for
--- `passage` seconds: the entrance hall has no name either. The second value is
--- whether the hall below was named.
function Walk.place(run, room)
    for _, landing in ipairs(Walk.data(run.key).landings or {}) do
        local passing = room == "" and run.at - (run.seen or 0) <= landing.passage
        local over = room == landing.below and not contains(landing.floor, run.base)
        if (over or passing and run.base == landing.ring) and open(run, landing.step) then
            return landing.ring, room ~= ""
        end
    end
    -- After the kill of a boss on a floor the group is still on it, whatever
    -- the client says: not all of its rooms have its name.
    if run.stay and not contains(Walk.data(run.key).known, room) then
        return run.stay, false
    end
    return room, false
end

--- Notes the rooms: the last one with a name, and as the client names them,
--- so that the data can be corrected.
function Walk.note(run, room, step)
    local last = run.trail[#run.trail]
    -- Out of the floor of the last kill, with nothing left to do there.
    if run.stay and last and last[1] == run.stay and room ~= run.stay then
        for _, other in ipairs(Walk.data(run.key).steps) do
            if other.id == step and not other.stay then
                run.stay = nil
            end
        end
    end
    local place = Walk.place(run, room)
    if place ~= "" then
        run.base = place
    end
    if room ~= "" then
        run.seen = run.at
    end
    if room == "" or last and last[1] == room then
        return
    end
    run.trail[#run.trail + 1] = { room, step or "" }
    if #run.trail > Walk.trail then
        table.remove(run.trail, 1)
    end
end

--- The group has gone out, after a death too: it comes back in through the
--- entrance hall. A reload does not pass from here.
function Walk.leave(run)
    run.base, run.stay = nil, nil
end

--- Passes over a step that is not needed.
function Walk.skip(run, step, now)
    run.skipped[step.id] = now
end

local function atEntrance(run, step, room)
    return room == "" and step.door ~= nil and (not run.base or not contains(step.beyond, run.base))
end

--- What to show in a room ("" where the client names none):
---   step      the step in front; nil when the dungeon is finished
---   room      the room on the map (Walk.place)
---   below     whether its boss may be just below: his abilities show too
---   boss      its next boss
---   way       where to go, nil on arrival
---   door      the door to take, when the entrance hall is the map to show
---   from      the door the group comes out of; nil from the portal
---   strategy  whether to show the strategy of the boss instead of the map
---   asides    the detours open now
---   done, total  the steps, detours left out
function Walk.plan(run, room)
    local place, below = Walk.place(run, room)
    local plan, here = { done = 0, total = 0, asides = {}, strategy = false, room = place }, nil
    local first
    room = place
    for _, step in ipairs(Walk.data(run.key).steps) do
        local finished = Walk.finished(run, step)
        if not step.optional then
            plan.total = plan.total + 1
            plan.done = plan.done + (finished and 1 or 0)
        end
        if not finished and not run.skipped[step.id] then
            if contains(step.rooms, room) then
                here = here or step
            end
            if step.first then
                first = step
            elseif not step.optional then
                plan.step = plan.step or step
            end
        end
    end
    -- A detour that comes first is proposed until the rest has begun.
    plan.step = here or next(run.done) == nil and first or plan.step
    local step = plan.step
    if not step then
        return plan
    end
    for _, boss in ipairs(step.bosses) do
        if not run.done[boss[1]] then
            plan.boss = boss
            break
        end
    end
    plan.arrived = here ~= nil
    plan.way = step.way[room] or not here and step.way[1] or nil
    if step.from and step.from[room] and not here then
        plan.door, plan.from = step.door[1], step.from[room]
    elseif atEntrance(run, step, room) then
        plan.door, plan.way = step.door[1], step.door[2]
    elseif not step.way[room] and not step.list then
        plan.strategy = here ~= nil or contains(step.near, room) or step.hall == true and room == ""
    end
    if plan.strategy then
        plan.way = nil
    end
    plan.below = below and not step.list
    for _, other in ipairs(Walk.data(run.key).steps) do
        if contains(other.during, step.id) and open(run, other.id) then
            plan.asides[#plan.asides + 1] = other
        end
    end
    return plan
end
