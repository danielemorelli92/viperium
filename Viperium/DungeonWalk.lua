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

local contains = addon.contains

function Walk.data(key)
    return key and addon.DungeonWalkData[key]
end

--- The way chosen for a run, in a dungeon that has more than one.
function Walk.route(run)
    for _, route in ipairs(Walk.data(run.key).routes or {}) do
        if route.id == run.route then
            return route
        end
    end
end

-- Whether a step is of the way chosen; where there is one way only, every step is.
local function ours(run, id)
    local route = Walk.route(run)
    return not Walk.data(run.key).routes or route ~= nil and contains(route.steps, id)
end

local function wanted(step, active)
    for _, quest in ipairs(step.quests or {}) do
        if active and active[quest[1]] then
            return true
        end
    end
    return false
end

-- A step as it is once another has shut the way to it: what `shut` says, and
-- the rest as before. Kept, so that it is the same table every time.
local function current(run, step, byID)
    local shut = step.shut
    if not shut or not Walk.finished(run, byID[shut.by]) then
        return step
    end
    if not getmetatable(shut) then
        setmetatable(shut, { __index = step })
    end
    return shut
end

-- Whether a step has to wait for others of the way: being in its room does not
-- put it in front then.
local function waits(run, step, steps)
    for _, entry in ipairs(steps) do
        local id = entry.step.id
        if contains(step.after, id) and not run.skipped[id] and not Walk.finished(run, entry.step) then
            return true
        end
    end
    return false
end

--- The steps of a run in order, each with whether it is a detour: { step,
--- optional, detour }. Those of the way chosen, in its own order; one with `needs` only
--- with one of those quests. A detour with a quest of the player's is a step like the others.
--- `active` is { [quest] = "on" or "ready" }.
function Walk.steps(run, active)
    local data, route, list = Walk.data(run.key), Walk.route(run), {}
    if data.routes and not route then
        return list
    end
    local ordered, byID = data.steps, {}
    for _, step in ipairs(data.steps) do
        byID[step.id] = step
    end
    if route then
        ordered = {}
        for index, id in ipairs(route.steps) do
            ordered[index] = byID[id]
        end
    end
    for _, step in ipairs(ordered) do
        local needed = not step.needs
        for _, quest in ipairs(step.needs or {}) do
            needed = needed or active ~= nil and active[quest] ~= nil
        end
        if needed then
            local detour = step.optional or route and contains(route.detours, step.id)
            list[#list + 1] = {
                step = current(run, step, byID),
                optional = detour and not wanted(step, active) or false,
                detour = detour and true or false,
            }
        end
    end
    return list
end

-- The step that a stretch of road (`walk`) leads to: the first one after it with something
-- to do, detours left out.
local function goal(steps, walk)
    local passed = false
    for _, entry in ipairs(steps) do
        if passed and not entry.step.walk and not entry.detour then
            return entry.step
        end
        passed = passed or entry.step.id == walk.id
    end
end

--- What a step gives to the quests of the player: captions. A quest already
--- complete shows only where it is handed in (its third field).
function Walk.quests(step, active)
    local list = {}
    for _, quest in ipairs(step.quests or {}) do
        local state = active and active[quest[1]]
        if state == "on" or state and quest[3] then
            list[#list + 1] = quest[2]
        end
    end
    return list
end

--- Every quest that a dungeon's steps speak of.
function Walk.questIDs(key)
    local list, seen = {}, {}
    local function add(id)
        if not seen[id] then
            seen[id], list[#list + 1] = true, id
        end
    end
    for _, step in ipairs(Walk.data(key).steps) do
        for _, quest in ipairs(step.quests or {}) do
            add(quest[1])
        end
        for _, id in ipairs(step.needs or {}) do
            add(id)
        end
    end
    for _, route in ipairs(Walk.data(key).routes or {}) do
        if route.quest then
            add(route.quest)
        end
    end
    return list
end

--- Whether a saved run may still be going on.
function Walk.fresh(run, now)
    return type(run.key) == "string" and type(run.at) == "number" and now - run.at <= Walk.keep
end

-- The run saved for a dungeon. Of two parts of one instance with the same way in both
-- are kept, the one left behind in `dungeonWalkAside`: after a wipe in the upper part
-- of Blackrock Spire the group comes back through the lower one.
local function saved(record, key)
    local run, aside = record.dungeonWalk, record.dungeonWalkAside
    if type(run) ~= "table" or run.key == key then
        return run
    end
    record.dungeonWalkAside = addon.DungeonLootModel.joined(run.key, key) and run or nil
    return type(aside) == "table" and aside.key == key and aside or nil
end

--- The run saved in `record` (the character's private data), or a new one.
--- A run is { key, at, done = { [creature] = time }, trail }; `guessed` says which
--- of those done the client did not tell, `had` which items have closed their step.
function Walk.run(record, key, now)
    local run = saved(record, key)
    if
        type(run) ~= "table"
        or run.key ~= key
        or type(run.done) ~= "table"
        or type(run.at) ~= "number"
        or now - run.at > Walk.keep
        or run.at > now + 60
    then
        run = { key = key, done = {}, trail = {} }
    end
    record.dungeonWalk = run
    run.at = now
    if run.route and not Walk.route(run) then
        run.route = nil
    end
    if type(run.back) ~= "table" or type(run.back.page) ~= "number" then
        run.back = nil
    end
    for _, field in ipairs({ "trail", "skipped", "guessed", "had" }) do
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

-- Notes a boss as dead. `guess` for one the client did not tell: ticked by hand,
-- or proven by a room or by another boss.
local function close(run, creature, now, guess)
    if not run.done[creature] then
        run.done[creature], run.guessed[creature] = now, guess
    elseif not guess then
        run.guessed[creature] = nil
    end
end

-- Closes the steps that must be over when a boss of this one dies: those of the way
-- chosen, because on another the group may have gone around them. With `things` only the
-- things to do: no boss is taken for dead.
local function prove(run, step, now, things)
    for _, other in ipairs(Walk.data(run.key).steps) do
        local meant = not things or type(other.bosses[1][1]) == "string"
        if meant and contains(step.proves, other.id) and ours(run, other.id) then
            for _, boss in ipairs(other.bosses) do
                close(run, boss[1], now, true)
            end
        end
    end
end

function Walk.kill(run, step, creature, now, guess)
    run.back = nil
    close(run, creature, now, guess)
    run.stay = step.stay or run.stay
    if Walk.finished(run, step) then
        for _, id in ipairs(step.leaves or {}) do
            run.skipped[id] = run.skipped[id] or now
        end
    end
    prove(run, step, now)
end

--- A boss is dead for the client. He was in the room of his step: it proves what
--- it proves by its name (Walk.reach), also where the client gives it none.
function Walk.slay(run, step, creature, now, active)
    Walk.kill(run, step, creature, now)
    if step.rooms and #step.rooms == 1 then
        Walk.reach(run, step.rooms[1], now, active)
    end
end

--- Closes a step that the client did not tell: the player says so, or a room beyond it.
function Walk.finish(run, step, now)
    for _, boss in ipairs(step.bosses) do
        Walk.kill(run, step, boss[1], now, true)
    end
end

-- The group is at a step, in a fight or with the item found there: the road to it is behind,
-- and so are the things to do that it proves. Nothing else is closed.
local function behind(run, step, now)
    local back, steps = run.back, Walk.steps(run)
    prove(run, step, now, true)
    for _, entry in ipairs(steps) do
        local road = entry.step
        if road.walk and not Walk.finished(run, road) then
            local to = goal(steps, road)
            if to and to.id == step.id then
                Walk.finish(run, road, now)
            end
        end
    end
    run.back = back
end

--- The player has the item of a boss { token, item = ID }: it closes the step once
--- for each run, so that the step can be opened again by hand. Only an item `found` now says
--- that the group is there: it may be in the bags since another day.
function Walk.have(run, boss, now, found)
    if not run.had[boss.item] then
        run.had[boss.item] = true
        close(run, boss[1], now, true)
        local step = found and Walk.of(run.key, boss[1], run)
        if step then
            behind(run, step, now)
        end
    end
end

-- A thing to do and not a boss, still open on the way chosen. It counts before its turn
-- too, and before a way is chosen: what is done stays done.
local function task(run, step)
    local mine = not run.route or ours(run, step.id)
    return type(step.bosses[1][1]) == "string" and mine and not Walk.finished(run, step)
end

--- A creature speaks: some of what they say or do closes a step, whoever of the group
--- made them do it. Returns whether it did.
function Walk.hear(run, line, now)
    for _, step in ipairs(Walk.data(run.key).steps) do
        for _, words in ipairs(task(run, step) and step.says or {}) do
            if line:find(words, 1, true) then
                Walk.finish(run, step, now)
                return true
            end
        end
    end
    return false
end

--- The player has handed in a quest: it closes the thing to do where it is handed in.
function Walk.handed(run, id, now)
    for _, step in ipairs(Walk.data(run.key).steps) do
        for _, quest in ipairs(task(run, step) and step.quests or {}) do
            if quest[1] == id and quest[3] then
                Walk.finish(run, step, now)
                return true
            end
        end
    end
    return false
end

--- How a step ends for the window: "hand" when only the player can say it, "voice" when a
--- creature says it, "loot" when it takes the body of the boss. Nil when the client tells,
--- or a room or an item, and where the bosses are clicked on the map.
function Walk.ending(step)
    local voice, loot = step.says ~= nil, false
    -- A quest handed in during the step closes it as well.
    for _, quest in ipairs(step.quests or {}) do
        voice = voice or quest[3] == true
    end
    for _, boss in ipairs(step.bosses) do
        if type(boss[1]) == "string" and not boss.item and not step.over then
            return voice and "voice" or "hand"
        end
        loot = loot or type(boss[1]) == "number" and not boss[2] and not step.list
    end
    return loot and "loot" or nil
end

--- Whether a later boss closes a step that only the player can say to be over.
function Walk.closesLater(key, step)
    for _, other in ipairs(Walk.data(key).steps) do
        local boss = type(other.bosses[1][1]) == "number"
        if boss and (contains(other.proves, step.id) or contains(other.leaves, step.id)) then
            return true
        end
    end
    return false
end

--- What the map of a run leaves out: the things to do of another way, and the bosses and
--- the things of a step that wants a quest the player has not. { [creature or task] = true }.
function Walk.absent(run, active)
    local here, away = {}, {}
    for _, entry in ipairs(Walk.steps(run, active)) do
        for _, boss in ipairs(entry.step.bosses) do
            here[boss[1]] = true
        end
    end
    for _, step in ipairs(Walk.data(run.key).steps) do
        for _, boss in ipairs(step.bosses) do
            local leave = step.needs or type(boss[1]) == "string"
            away[boss[1]] = leave and not here[boss[1]] or nil
        end
    end
    return away
end

--- Marks one boss as dead, or alive again.
function Walk.tick(run, creature, now)
    if run.done[creature] then
        run.done[creature] = nil
    else
        close(run, creature, now, true)
    end
end

--- A room beyond a step proves that it is over: the bridge is open, the
--- braziers are lit.
function Walk.reach(run, room, now, active)
    for _, entry in ipairs(Walk.steps(run, active)) do
        local step = entry.step
        if contains(step.over, room) and not Walk.finished(run, step) then
            local back = run.back
            Walk.finish(run, step, now)
            run.back = back
        end
    end
end

--- Chooses the way; the kills stay, and prove what they prove on this one.
function Walk.choose(run, id)
    run.route, run.target, run.back = id, nil, nil
    for _, step in ipairs(Walk.data(run.key).steps) do
        for _, boss in ipairs(step.bosses) do
            if run.done[boss[1]] and ours(run, step.id) then
                prove(run, step, run.done[boss[1]])
            end
        end
    end
end

--- Puts a step in front whatever the room, until it is over. One that was over
--- or passed over is open again.
function Walk.go(run, step)
    if Walk.finished(run, step) then
        for _, boss in ipairs(step.bosses) do
            run.done[boss[1]] = nil
        end
    end
    run.skipped[step.id] = nil
    run.target = step.id
    if run.back then
        run.back = { step = step.id, page = 1 }
    end
end

-- The first step with a boss that `same` accepts. Two ways may meet the same boss in a
-- step of their own: with a `run` the one of the way chosen comes first.
local function find(key, run, same)
    local first, its
    for _, step in ipairs(Walk.data(key).steps) do
        for _, boss in ipairs(step.bosses) do
            if same(boss) then
                if not run or ours(run, step.id) then
                    return step, boss
                end
                first, its = first or step, its or boss
            end
        end
    end
    return first, its
end

--- The step and the boss of an encounter, by its ID or its name.
function Walk.encounter(key, id, name, run)
    return find(key, run, function(boss)
        local same = type(name) == "string" and boss.name == name
        for index = 2, #boss do
            same = same or boss[index] == id
        end
        return same
    end)
end

--- The step a creature belongs to.
function Walk.of(key, creature, run)
    return find(key, run, function(boss)
        return boss[1] == creature
    end)
end

--- Forgets what was done: another copy of the instance, or the player starts from the top.
function Walk.restart(run)
    run.done, run.guessed, run.had, run.skipped = {}, {}, {}, {}
    run.target, run.back = nil, nil
end

--- A fight has started. A boss the client gave as dead is alive only in a new
--- copy of the instance: the run starts again. One that was only taken for dead
--- is open again, and the rest stays. The road to him is behind the group, without waiting
--- for his death. Returns whether the run started again.
function Walk.pull(run, id, name, now)
    local step, boss = Walk.encounter(run.key, id, name, run)
    local died, again = boss and run.done[boss[1]], false
    if died and run.guessed[boss[1]] then
        run.done[boss[1]] = nil
    elseif died and now - died >= Walk.again then
        Walk.restart(run)
        run.trail, run.base, run.seen, run.stay = {}, nil, nil, nil
        again = true
    end
    if step then
        behind(run, step, now)
    end
    return again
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

--- The group is still in the same place: called again and again. The run ages only
--- outside, and the passage after a ring starts at the way out of it; there the
--- time of a fight does not count.
function Walk.stand(run, room, now, fighting)
    if room ~= "" then
        run.seen = now
    elseif run.seen and fighting then
        run.seen = run.seen + math.max(0, now - run.at)
    end
    run.at = now
end

--- The group has gone out, after a death too: it comes back in through the
--- entrance hall. A reload does not pass from here. `step` is the one that was
--- in front: once back inside the way to it starts from the entrance
--- (DungeonWalkReturn.lua). `run.back` is { step, page }.
function Walk.leave(run, step)
    run.base, run.stay = nil, nil
    if next(run.done) ~= nil or run.target ~= nil or type(run.skipped) == "table" and next(run.skipped) then
        run.back = { step = step or type(run.back) == "table" and run.back.step or nil, page = 1 }
    end
end

--- Passes over a step that is not needed.
function Walk.skip(run, step, now)
    run.skipped[step.id] = now
    run.back = nil
    run.target = run.target ~= step.id and run.target or nil
end

local function atEntrance(run, step, room)
    return room == "" and step.door ~= nil and (not run.base or not contains(step.beyond, run.base))
end

--- The way and the signs of a step for a room on the map of `level`. Those for
--- everywhere else are drawn on the map of the step, and on no other.
function Walk.lines(step, room, level)
    local own = level == step.level and 1 or room
    local paths, signs = step.path or {}, step.signs or {}
    return paths[room] or paths[own], signs[room] or signs[own] or {}
end

-- The step at the end of a road, as it will be once the road is over, and its caption.
local function ahead(run, road, steps, active)
    local to = goal(steps, road)
    if not to or Walk.finished(run, to) or run.skipped[to.id] then
        return
    end
    for _, boss in ipairs(road.bosses) do
        run.done[boss[1]] = run.done[boss[1]] or 0
    end
    for _, entry in ipairs(Walk.steps(run, active)) do
        to = entry.step.id == to.id and entry.step or to
    end
    for _, boss in ipairs(road.bosses) do
        run.done[boss[1]] = run.done[boss[1]] ~= 0 and run.done[boss[1]] or nil
    end
    return to, to.way[1]
end

--- What to show in a room ("" where the client names none):
---   step      the step in front; nil when the dungeon is finished
---   to, next  on a road: the step it leads to, and the caption of the way once there
---   room      the room on the map (Walk.place)
---   below     whether its boss may be just below: his abilities show too
---   boss      its next boss
---   way       where to go, nil on arrival
---   door      the door to take, when the entrance hall is the map to show
---   from      the door the group comes out of; nil from the portal
---   strategy  whether to show the strategy of the boss instead of the map
---   asides    the detours open now
---   done, total  the steps, detours left out
---   choose    the ways to choose from, when none is chosen yet
---   steps     all of them (Walk.steps)
---   optional  whether the step in front is a detour
function Walk.plan(run, room, active)
    local place, below = Walk.place(run, room)
    local plan, here = { done = 0, total = 0, asides = {}, strategy = false, room = place }, nil
    local first, target
    -- After a wipe the step where it happened stays in front, whatever the rooms
    -- passed through.
    local front = run.back and run.back.step or run.target
    room = place
    plan.steps = Walk.steps(run, active)
    plan.choose = Walk.data(run.key).routes and not Walk.route(run) and Walk.data(run.key).routes or nil
    for _, entry in ipairs(plan.steps) do
        local step, optional = entry.step, entry.optional
        local finished = Walk.finished(run, step)
        -- A road is no step of its own: it belongs to the one it leads to.
        if not optional and not step.walk and (finished or not run.skipped[step.id]) then
            plan.total = plan.total + 1
            plan.done = plan.done + (finished and 1 or 0)
        end
        if not finished and not run.skipped[step.id] then
            if step.id == front then
                target = step
            end
            if contains(step.rooms, room) and not waits(run, step, plan.steps) then
                here = here or step
            end
            if step.first and optional then
                first = step
            elseif not optional then
                plan.step = plan.step or step
            end
        end
    end
    if target then
        here = contains(target.rooms, room) and target or nil
    end
    -- A detour that comes first is proposed until the rest has begun.
    plan.step = target or here or next(run.done) == nil and first or plan.step
    local step = plan.step
    if not step then
        return plan
    end
    if step.walk then
        plan.to, plan.next = ahead(run, step, plan.steps, active)
    end
    for _, boss in ipairs((plan.to or step).bosses) do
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
    for _, entry in ipairs(plan.steps) do
        local other = entry.step
        if other == step then
            plan.optional = entry.optional
        elseif entry.optional and contains(other.during, step.id) and open(run, other.id) then
            plan.asides[#plan.asides + 1] = other
        end
    end
    return plan
end
