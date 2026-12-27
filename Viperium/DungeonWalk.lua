local _, addon = ...
-- Follows a group through a dungeon: which step it is at and where to go from
-- the room it stands in. The client gives no position inside an instance, so
-- it goes by three facts: the name of the room, the fights that start and end,
-- and what the player ticks by hand. The steps are in ViperiumDB
-- (WalkSunkenTemple.lua, with their format); DungeonWalkHud.lua shows them.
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
    if type(run.trail) ~= "table" then
        run.trail = {}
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
        run.done, run.trail = {}, {}
        return true
    end
    return false
end

--- Notes the rooms the client names, so that the data can be corrected.
function Walk.note(run, room, step)
    local last = run.trail[#run.trail]
    if room ~= "" then
        run.fresh = nil
    end
    if room == "" or last and last[1] == room then
        return
    end
    run.trail[#run.trail + 1] = { room, step or "" }
    if #run.trail > Walk.trail then
        table.remove(run.trail, 1)
    end
end

--- The group has come in, at the start or again after a death: until a room
--- has a name it is in the entrance hall.
function Walk.enter(run)
    run.fresh = true
end

local function atEntrance(run, step, room)
    local last = run.trail[#run.trail]
    return room == ""
        and step.door ~= nil
        and (run.fresh == true or not last or not contains(step.beyond, last[1]))
end

--- What to show in a room ("" where the client names none):
---   step      the step in front; nil when the dungeon is finished
---   boss      its next boss
---   way       where to go, nil on arrival
---   door      the door to take, when the entrance hall is the map to show
---   from      the door the group comes out of; nil from the portal
---   strategy  whether to show the strategy of the boss instead of the map
---   asides    the detours open now
---   done, total  the steps, detours left out
function Walk.plan(run, room)
    local plan, here = { done = 0, total = 0, asides = {}, strategy = false }, nil
    for _, step in ipairs(Walk.data(run.key).steps) do
        local finished = Walk.finished(run, step)
        if not step.optional then
            plan.total = plan.total + 1
            plan.done = plan.done + (finished and 1 or 0)
        end
        if not finished then
            if contains(step.rooms, room) then
                here = here or step
            end
            if not step.optional then
                plan.step = plan.step or step
            end
        end
    end
    plan.step = here or plan.step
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
    for _, other in ipairs(Walk.data(run.key).steps) do
        if contains(other.during, step.id) and not Walk.finished(run, other) then
            plan.asides[#plan.asides + 1] = other
        end
    end
    return plan
end
