local _, addon = ...
-- The way back after a wipe: from the entrance of the dungeon to the step where
-- the group was, as pages, one for each map it goes through.
--
-- The roads are the ways already drawn for the steps (ViperiumDB, the Walk files):
-- those of the steps up to that one, joined where they touch. Between two maps
-- it passes where the steps do, or by the `back` of the dungeon (format in
-- WalkSunkenTemple.lua). The shortest way over them is the one shown.
local Return = {}
addon.DungeonWalkReturn = Return

local Walk, Roads = addon.DungeonWalk, addon.DungeonWalkRoads

local function contains(list, value)
    for _, entry in ipairs(list or {}) do
        if entry == value then
            return true
        end
    end
    return false
end

-- The ways of a step: { level, points } for each room, everywhere else first.
local function ways(step)
    local list, rooms = {}, {}
    for room in pairs(step.path or {}) do
        rooms[#rooms + 1] = room
    end
    table.sort(rooms, function(a, b)
        if a == 1 or b == 1 then
            return a == 1 and b ~= 1
        end
        return a < b
    end)
    for _, room in ipairs(rooms) do
        local level = step.floors and step.floors[room] or step.level
        list[#list + 1] = { level, step.path[room], room = room }
    end
    return list
end

-- Where a step is: the end of its way in its own room, or of the way to it.
local function goal(steps, index, levels)
    for at = index, 1, -1 do
        local step = steps[at]
        local own = step.at or step.rooms and step.rooms[1]
        local points = step.path and (step.path[own or 1] or step.path[1])
        if points then
            local level = own and step.path[own] and step.floors and step.floors[own] or step.level
            return { level, points[#points - 1], points[#points] }
        end
        -- One with a map of its own but no way on it is at its token.
        for _, token in ipairs(levels[step.level].tokens) do
            if (token.task or token[1]) == step.bosses[1][1] then
                return { step.level, token[2], token[3] }
            end
        end
    end
end

-- The steps on the way to one, that one last: those before it in the way
-- chosen and those already over. With `all`, the others too, before it: a road may
-- be drawn only for a later step.
local function leading(run, step, active, all)
    local list, seen, passed = {}, { [step.id] = true }, false
    for _, entry in ipairs(Walk.steps(run, active)) do
        passed = passed or entry.step.id == step.id
        if not passed or all then
            if not seen[entry.step.id] then
                list[#list + 1], seen[entry.step.id] = entry.step, true
            end
        end
    end
    for _, other in ipairs(Walk.data(run.key).steps) do
        if not seen[other.id] and (all or Walk.finished(run, other)) then
            list[#list + 1] = other
        end
    end
    list[#list + 1] = step
    return list
end

-- The passages between maps: those that the dungeon gives and, to the other
-- maps, those of the first step there: from the end of its way on the map before,
-- else from the step before; or from its own way to its room on another map.
local function passages(steps, data)
    local links, seen = {}, {}
    for _, link in ipairs(data.back and data.back.links or {}) do
        links[#links + 1], seen[link[4]] = link, true
    end
    local before
    for index, step in ipairs(steps) do
        local list = ways(step)
        local first = list[1]
        if first and not seen[first[1]] then
            if before and before[1] ~= first[1] then
                local from = before
                for _, way in ipairs(list) do
                    if way[1] == before[1] then
                        from = { way[1], way[2][#way[2] - 1], way[2][#way[2]] }
                    end
                end
                links[#links + 1] = { from[1], from[2], from[3], first[1], first[2][1], first[2][2] }
            end
            seen[first[1]] = true
        end
        before = goal(steps, index, data.levels) or before
        if first and not seen[before[1]] then
            local own, points = before[1], first[2]
            for _, way in ipairs(list) do
                if way[1] == own then
                    links[#links + 1] =
                        { first[1], points[#points - 1], points[#points], own, way[2][1], way[2][2] }
                end
            end
            seen[own] = true
        end
    end
    return links
end

-- The entrance: of the way chosen, of the dungeon, or where the first of the
-- steps starts.
local function portal(run, data, steps)
    local route = Walk.route(run)
    if route and route.portal or data.back and data.back.portal then
        return route and route.portal or data.back.portal
    end
    for _, step in ipairs(steps) do
        if step.path and step.path[1] then
            return { step.level, step.path[1][1], step.path[1][2] }
        end
    end
end

local function floorName(data, level)
    for _, floor in ipairs(data.floors or {}) do
        if floor[1] == level then
            return floor[2]
        end
    end
    return data.levels[level].name
end

-- The points from the entrance as pages.
local function pages(data, points, step)
    local list, page = {}, nil
    for _, point in ipairs(points) do
        if not page or point.link then
            if page then
                page.way, page.next = point.link.way, floorName(data, point.level)
            end
            page = { level = point.level, name = floorName(data, point.level), path = {}, length = 0 }
            list[#list + 1] = page
        end
        local path, height = page.path, data.levels[point.level].height
        local x, y = point.x / Roads.units, point.y / height
        if #path > 0 then
            page.length = page.length
                + math.sqrt(((path[#path - 1] - x) * Roads.units) ^ 2 + ((path[#path] - y) * height) ^ 2)
        end
        if #path == 0 or path[#path - 1] ~= x or path[#path] ~= y then
            path[#path + 1], path[#path + 2] = x, y
        end
    end
    page.goal = step.title
    -- A map only passed through says nothing.
    for index = #list - 1, 1, -1 do
        if list[index].length < Roads.near and not list[index].way then
            table.remove(list, index)
        end
    end
    return list
end

local function search(run, step, active, held, all)
    local data = Walk.data(run.key)
    local steps = leading(run, step, active, all)
    local entrance, target = portal(run, data, steps), goal(steps, #steps, data.levels)
    if not entrance or not target then
        return
    end
    local back, route = data.back or {}, Walk.route(run)
    local byID, walls = {}, {}
    for _, other in ipairs(data.steps) do
        byID[other.id] = other
    end
    for _, wall in ipairs(back.walls or {}) do
        if Walk.finished(run, byID[wall.by]) then
            walls[#walls + 1] = wall
        end
    end
    local roads = Roads.new(data.levels, walls)
    for _, other in ipairs(steps) do
        for _, way in ipairs(ways(other)) do
            roads:pave(way[1], way[2])
        end
    end
    for _, road in ipairs(back.roads or {}) do
        roads:pave(road[1], road[2])
    end
    roads:join()
    local from, to = roads:place(unpack(entrance)), roads:place(unpack(target))
    for _, link in ipairs(passages(steps, data)) do
        local item = link.item
        local has = not item or held and held[item] or route and route.item == item
        has = has or link.gives and Walk.finished(run, byID[link.gives])
        if has and (not link.need or Walk.finished(run, byID[link.need])) then
            roads:link(roads:place(link[1], link[2], link[3]), roads:place(link[4], link[5], link[6]), link)
        end
    end
    local points = roads:way(from, to)
    return points and pages(data, points, step)
end

--- The pages of the way from the entrance to a step, nil when its ways are not
--- drawn: { level, name, path, way, next, goal }. `way` is the caption
--- when the dungeon has one, `next` the name of the map that follows, `goal` the
--- step on the last page. `held` are the items of the player.
function Return.pages(run, step, active, held)
    -- Where the entrance hall has a drawing of its own that one is the way back.
    if Walk.data(run.key).entrance then
        return
    end
    return search(run, step, active, held) or search(run, step, active, held, true)
end

local function draws(level, room)
    for _, stroke in ipairs(level.plan or {}) do
        if stroke.room == room then
            return true
        end
    end
    return false
end

-- The floors a room may be on: those the steps send to from it, then those of the
-- steps it belongs to. The second value is whether any step sends somewhere.
local function floorsOf(data, room)
    local list, own = {}, {}
    for _, step in ipairs(data.steps) do
        local floor = step.floors and step.floors[room]
        if floor then
            list[#list + 1] = floor
        elseif contains(step.rooms, room) then
            own[#own + 1] = step.level
        end
    end
    local sent = #list > 0
    for _, floor in ipairs(own) do
        list[#list + 1] = floor
    end
    return list, sent
end

--- The page to show in a room, on the way to `step`: the next one of that floor, from
--- `index` on; else the one shown already.
function Return.page(run, list, index, room, step)
    local levels = Walk.data(run.key).levels
    local function ahead(fits)
        for at = index, #list do
            if fits(levels[list[at].level], list[at].level) then
                return at
            end
        end
    end
    -- A map of that room alone.
    local at = ahead(function(level)
        return level.room == room or level.rooms[room] ~= nil
    end)
    if at or room == "" then
        return at or index
    end
    -- What the step in front says of the room, when it is this map or the next: from
    -- farther away the same name may be of another place.
    local floor = step and step.floors and step.floors[room]
    for near = index, floor and math.min(index + 1, #list) or 0 do
        if list[near].level == floor then
            return near
        end
    end
    local floors, sent = floorsOf(Walk.data(run.key), room)
    for _, other in ipairs(floors) do
        at = at or ahead(function(_, id)
            return id == other
        end)
    end
    -- No step says where it is: the first map it is drawn on.
    return at or not sent and ahead(function(level)
        return draws(level, room)
    end) or index
end
