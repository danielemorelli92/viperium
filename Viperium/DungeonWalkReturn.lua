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

-- The width of a drawing in its own units (DungeonGuideDiagram).
local UNITS = 530
-- Two ways this near are the same road.
local NEAR = 12
-- The next way starts at the feet of the last boss: at most this far from the roads.
local GAP = 90

local Walk = addon.DungeonWalk

local function contains(list, value)
    for _, entry in ipairs(list or {}) do
        if entry == value then
            return true
        end
    end
    return false
end

local function distance(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local function node(graph, level, x, y)
    local made = { level = level, x = x, y = y, to = {} }
    graph.nodes[#graph.nodes + 1] = made
    return made
end

local function join(a, b, link)
    local length = link and 1 or distance(a, b)
    a.to[#a.to + 1] = { b, length, link }
    -- A link goes one way only: nobody comes back towards the entrance.
    if not link then
        b.to[#b.to + 1] = { a, length }
    end
end

-- The nearest point of the roads of a level: the distance, the stretch and
-- the place on it. `other` is a way to leave out, `among` the only nodes to look at.
local function nearest(graph, level, x, y, other, among)
    local best, stretch, bx, by
    for _, road in ipairs(graph.roads[level] or {}) do
        if road.way ~= other and (not among or among[road[1]]) then
            local a, b = road[1], road[2]
            local dx, dy = b.x - a.x, b.y - a.y
            local length = dx * dx + dy * dy
            local along = length > 0 and math.min(1, math.max(0, ((x - a.x) * dx + (y - a.y) * dy) / length))
                or 0
            local px, py = a.x + dx * along, a.y + dy * along
            local far = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
            if not best or far < best then
                best, stretch, bx, by = far, road, px, py
            end
        end
    end
    return best, stretch, bx, by
end

-- Joins a node to a point of a stretch of road.
local function attach(graph, from, stretch, x, y)
    local point = node(graph, from.level, x, y)
    join(point, stretch[1])
    join(point, stretch[2])
    -- More points on the same stretch: each one knows the others.
    for _, other in ipairs(stretch) do
        if other ~= stretch[1] and other ~= stretch[2] then
            join(point, other)
        end
    end
    stretch[#stretch + 1] = point
    join(from, point)
    return point
end

-- A road that is shut: `walls` are { level, x, y, by = step }.
local function walled(graph, level, a, b)
    for _, wall in ipairs(graph.walls) do
        if wall[1] == level then
            local x, y = wall[2] * UNITS, wall[3] * graph.data.levels[level].height
            local dx, dy = b.x - a.x, b.y - a.y
            local length = dx * dx + dy * dy
            local along = length > 0 and math.min(1, math.max(0, ((x - a.x) * dx + (y - a.y) * dy) / length))
                or 0
            if (x - a.x - along * dx) ^ 2 + (y - a.y - along * dy) ^ 2 <= NEAR * NEAR then
                return true
            end
        end
    end
    return false
end

-- The nodes joined to one, whatever the way between them.
local function reached(from)
    local seen, open = { [from] = true }, { from }
    while #open > 0 do
        for _, edge in ipairs(table.remove(open).to) do
            if not seen[edge[1]] then
                seen[edge[1]], open[#open + 1] = true, edge[1]
            end
        end
    end
    return seen
end

-- Adds a way x, y, x, y... to the roads of a level.
local function pave(graph, level, points)
    local height = graph.data.levels[level].height
    graph.roads[level] = graph.roads[level] or {}
    local roads, way, before = graph.roads[level], {}, nil
    local old = #roads
    for index = 1, #points - 1, 2 do
        way[#way + 1] = node(graph, level, points[index] * UNITS, points[index + 1] * height)
    end
    for _, point in ipairs(way) do
        if before and not walled(graph, level, before, point) then
            join(before, point)
            roads[#roads + 1] = { before, point, way = way }
        end
        before = point
    end
    if old == 0 then
        return
    end
    for _, point in ipairs(way) do
        local far, stretch, x, y = nearest(graph, level, point.x, point.y, way)
        if far and far <= NEAR then
            attach(graph, point, stretch, x, y)
        end
    end
    -- The corners of the older roads that touch this one.
    for index = 1, old do
        local road = roads[index]
        for _, corner in ipairs({ road[1], road[2] }) do
            for at = old + 1, #roads do
                local only = { nodes = graph.nodes, roads = { [level] = { roads[at] } } }
                local far, stretch, x, y = nearest(only, level, corner.x, corner.y)
                if far <= NEAR and corner.way ~= way then
                    attach(graph, corner, stretch, x, y)
                    corner.way = way
                end
            end
        end
    end
    -- Still apart from the first road of the map: from its start to the nearest.
    local main = reached(roads[1][1])
    if not main[way[1]] then
        local far, stretch, x, y = nearest(graph, level, way[1].x, way[1].y, way, main)
        if far and far <= GAP then
            attach(graph, way[1], stretch, x, y)
        end
    end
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

-- The point of the roads nearest to a place.
local function snap(graph, level, x, y)
    x, y = x * UNITS, y * graph.data.levels[level].height
    local point = node(graph, level, x, y)
    local far, stretch, px, py = nearest(graph, level, x, y)
    if far and far <= GAP then
        attach(graph, point, stretch, px, py)
    end
    return point
end

local function shortest(from, to)
    local open = { from }
    from.far = 0
    while #open > 0 do
        local at = 1
        for index = 2, #open do
            if open[index].far < open[at].far then
                at = index
            end
        end
        local current = table.remove(open, at)
        if current == to then
            return true
        end
        if not current.closed then
            current.closed = true
            for _, edge in ipairs(current.to) do
                local other, far = edge[1], current.far + edge[2]
                if not other.closed and (not other.far or far < other.far) then
                    other.far, other.from, other.link = far, current, edge[3]
                    open[#open + 1] = other
                end
            end
        end
    end
    return false
end

local function floorName(data, level)
    for _, floor in ipairs(data.floors or {}) do
        if floor[1] == level then
            return floor[2]
        end
    end
    return data.levels[level].name
end

-- The nodes from the entrance as pages.
local function pages(graph, from, to, step)
    local nodes, list = {}, {}
    local at = to
    while at do
        table.insert(nodes, 1, at)
        at = at ~= from and at.from or nil
    end
    local page
    for _, point in ipairs(nodes) do
        if not page or point.link then
            if page then
                page.way, page.next = point.link.way, floorName(graph.data, point.level)
            end
            page = { level = point.level, name = floorName(graph.data, point.level), path = {}, length = 0 }
            list[#list + 1] = page
        end
        local path, height = page.path, graph.data.levels[point.level].height
        local x, y = point.x / UNITS, point.y / height
        if #path > 0 then
            page.length = page.length
                + math.sqrt(((path[#path - 1] - x) * UNITS) ^ 2 + ((path[#path] - y) * height) ^ 2)
        end
        if #path == 0 or path[#path - 1] ~= x or path[#path] ~= y then
            path[#path + 1], path[#path + 2] = x, y
        end
    end
    page.goal = step.title
    -- A map only passed through says nothing.
    for index = #list - 1, 1, -1 do
        if list[index].length < NEAR and not list[index].way then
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
    local graph = { nodes = {}, roads = {}, walls = {}, data = data }
    local byID = {}
    for _, other in ipairs(data.steps) do
        byID[other.id] = other
    end
    for _, wall in ipairs(back.walls or {}) do
        if Walk.finished(run, byID[wall.by]) then
            graph.walls[#graph.walls + 1] = wall
        end
    end
    for _, other in ipairs(steps) do
        for _, way in ipairs(ways(other)) do
            pave(graph, way[1], way[2])
        end
    end
    for _, road in ipairs(back.roads or {}) do
        pave(graph, road[1], road[2])
    end
    local from = snap(graph, unpack(entrance))
    local to = snap(graph, unpack(target))
    for _, link in ipairs(passages(steps, data)) do
        local item = link.item
        local has = not item or held and held[item] or route and route.item == item
        has = has or link.gives and Walk.finished(run, byID[link.gives])
        if has and (not link.need or Walk.finished(run, byID[link.need])) then
            local a = snap(graph, link[1], link[2], link[3])
            join(a, snap(graph, link[4], link[5], link[6]), link)
        end
    end
    if shortest(from, to) then
        return pages(graph, from, to, step)
    end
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
