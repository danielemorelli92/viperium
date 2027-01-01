local _, addon = ...
-- In which order to do the quests of one zone: who gives or takes them back
-- and where they are done, one stop after the other. Pure logic: places are in
-- hundredths of the map, nothing is asked to the client.
--
-- A task is { quest, kind = "take" | "work" | "hand", x, y, after = { tasks
-- that come first } }. Tasks of people that stand together are one stop, and so
-- are those of creatures that stand together.
local Route = {
    -- How close, in hundredths of the height of the map.
    people = 6,
    field = 8,
}
addon.QuestRoute = Route

-- A map is half again as wide as it is high.
local WIDE = 1.5

function Route.distance(a, b)
    local x, y = (a.x - b.x) * WIDE, a.y - b.y
    return math.sqrt(x * x + y * y)
end
local distance = Route.distance

-- The places where the tasks are done; `task.at` is the one of each.
local function gather(tasks)
    local spots = {}
    for _, task in ipairs(tasks) do
        local field, near = task.kind == "work", nil
        for _, spot in ipairs(spots) do
            local away = spot.field == field and distance(spot, task)
            if away and away <= (field and Route.field or Route.people) and (not near or away < near) then
                task.at, near = spot, away
            end
        end
        if not near then
            task.at = { x = task.x, y = task.y, field = field }
            spots[#spots + 1] = task.at
        end
    end
end

-- The nearest place with something to do there, over and over, from `start` if
-- there is something there. Also how many tasks the first stop has.
local function nearest(tasks, from, start)
    local order, done = {}, {}
    local function open(task)
        if done[task] then
            return false
        end
        for _, first in ipairs(task.after or {}) do
            if not done[first] then
                return false
            end
        end
        return true
    end
    -- All there is to do there, also what opens meanwhile.
    local function visit(spot)
        local more = true
        while more do
            more = false
            for _, task in ipairs(tasks) do
                if task.at == spot and open(task) then
                    done[task], order[#order + 1], more = true, task, true
                end
            end
        end
    end
    if start then
        visit(start)
    end
    local here, fixed = #order > 0 and start or from, #order
    while #order < #tasks do
        local best, away
        for _, task in ipairs(tasks) do
            if open(task) then
                local far = here and distance(here, task.at) or 0
                if not best or far < away - 0.001 then
                    best, away = task, far
                end
            end
        end
        if not best then
            break
        end
        here = best.at
        visit(here)
        addon.breathe()
    end
    return order, fixed
end

local function length(order, from)
    local total, here = 0, from
    for _, task in ipairs(order) do
        if here and here ~= task.at then
            total = total + distance(here, task.at)
        end
        here = task.at
    end
    return total
end

-- Whether every task still comes after those it waits for.
local function allowed(order)
    local seen = {}
    for _, task in ipairs(order) do
        for _, first in ipairs(task.after or {}) do
            if not seen[first] then
                return false
            end
        end
        seen[task] = true
    end
    return true
end

local function moved(order, first, last, to)
    local result, block = {}, {}
    for index = first, last do
        block[#block + 1] = order[index]
    end
    for index, task in ipairs(order) do
        if index == to then
            for _, one in ipairs(block) do
                result[#result + 1] = one
            end
        end
        if index < first or index > last then
            result[#result + 1] = task
        end
    end
    if to > #order then
        for _, one in ipairs(block) do
            result[#result + 1] = one
        end
    end
    return result
end

-- Moves one task, those done together or up to three stops in a row to wherever the
-- way gets shorter. `fixed` tasks at the start stay there.
local function shorten(order, from, fixed)
    local best = length(order, from)
    local function stopEnd(index)
        while order[index + 1] and order[index + 1].at == order[index].at do
            index = index + 1
        end
        return index
    end
    for _ = 1, 4 do
        local better = false
        local first = fixed + 1
        while first <= #order do
            local lasts = { stopEnd(first) }
            for count = 2, 3 do
                local before = lasts[count - 1]
                lasts[count] = before and before < #order and stopEnd(before + 1) or nil
            end
            if lasts[1] > first then
                lasts[#lasts + 1] = first
            end
            for _, last in ipairs(lasts) do
                for to = fixed + 1, #order + 1 do
                    if to < first or to > last + 1 then
                        local other = moved(order, first, last, to)
                        local way = length(other, from)
                        if way < best - 0.5 and allowed(other) then
                            order, best, better = other, way, true
                            break
                        end
                    end
                end
                addon.breathe()
            end
            first = first + 1
        end
        if not better then
            break
        end
    end
    return order, best
end

--- The tasks in the order to do them as stops: { x, y, field, tasks }, and how
--- long the way is. `from` is where the character stands, nil when not known;
--- `first` a task of the stop under way, which stays the first one.
function Route.plan(tasks, from, first)
    gather(tasks)
    local order, fixed = nearest(tasks, from, first and first.at)
    local way
    order, way = shorten(order, from, fixed)
    local stops = {}
    for _, task in ipairs(order) do
        local stop = stops[#stops]
        if not stop or stop.at ~= task.at then
            stop = { at = task.at, x = task.at.x, y = task.at.y, field = task.at.field, tasks = {} }
            stops[#stops + 1] = stop
        end
        stop.tasks[#stop.tasks + 1] = task
    end
    return stops, way
end
