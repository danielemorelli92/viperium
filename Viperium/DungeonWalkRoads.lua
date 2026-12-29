local _, addon = ...
-- The roads of a dungeon as a graph, for the way back after a wipe
-- (DungeonWalkReturn.lua): the ways drawn for its steps, joined where they touch, and the
-- shortest way over them. It is worked out in one frame while the group is in the
-- dungeon: what several steps draw is there once, however many they are.
local Roads = {}
Roads.__index = Roads
addon.DungeonWalkRoads = Roads

-- The width of a drawing in its own units (DungeonGuideDiagram).
Roads.units = 530
-- Two ways this near are the same road.
Roads.near = 12
-- The next way starts at the feet of the last boss: at most this far from the roads.
local GAP = 90

--- `walls` are the places where a road is shut: { level, x, y }.
function Roads.new(levels, walls)
    return setmetatable({ levels = levels, walls = walls, maps = {}, links = {} }, Roads)
end

-- What is on a level: its points, its roads and its ways, in the order of the drawing.
local function mapOf(self, level)
    local map = self.maps[level]
    if not map then
        map = { level = level, height = self.levels[level].height, points = {}, at = {} }
        map.roads, map.ways, map.paved = {}, {}, {}
        self.maps[level] = map
    end
    return map
end

local function newPoint(map, x, y)
    local point = { level = map.level, x = x, y = y, to = {}, ways = {}, roads = {} }
    map.points[#map.points + 1] = point
    return point
end

-- The point of a place, in the units of the drawing: the same one for all the ways. A
-- way that comes by again has another one there: it is not over before what lies between.
local function pointAt(map, x, y, way)
    local row = map.at[x] or {}
    local point = row[y] or newPoint(map, x, y)
    map.at[x], row[y] = row, point
    while way and point.ways[way] do
        point.again = point.again or newPoint(map, x, y)
        point = point.again
    end
    return point
end

-- The points joined to one another have one head.
local function head(point)
    while point.head do
        point = point.head
    end
    return point
end

local function unite(a, b)
    a, b = head(a), head(b)
    if a ~= b then
        b.head = a
    end
end

-- How far a place is from the stretch between two points, and how far along it, 0 to 1.
local function off(a, b, x, y)
    local dx, dy = b.x - a.x, b.y - a.y
    local along = ((x - a.x) * dx + (y - a.y) * dy) / (dx * dx + dy * dy)
    along = along < 0 and 0 or along > 1 and 1 or along
    local px, py = x - a.x - along * dx, y - a.y - along * dy
    return math.sqrt(px * px + py * py), along
end

local function shut(self, map, a, b)
    for _, wall in ipairs(self.walls) do
        if wall[1] == map.level and off(a, b, wall[2] * Roads.units, wall[3] * map.height) <= Roads.near then
            return true
        end
    end
    return false
end

-- The road between two points: false where it is shut.
local function roadBetween(self, map, a, b)
    local road = a.roads[b]
    if road == nil then
        road = not shut(self, map, a, b) and { a, b, ways = {}, stops = {} }
        a.roads[b], b.roads[a] = road, road
        if road then
            map.roads[#map.roads + 1] = road
            road.left, road.right = math.min(a.x, b.x) - Roads.near, math.max(a.x, b.x) + Roads.near
            road.top, road.bottom = math.min(a.y, b.y) - Roads.near, math.max(a.y, b.y) + Roads.near
        end
    end
    return road
end

--- Adds a way x, y, x, y... of a level.
function Roads:pave(level, points)
    local map, way, before = mapOf(self, level), {}, nil
    if map.paved[points] then
        return
    end
    map.paved[points] = true
    for index = 1, #points - 1, 2 do
        local x, y = points[index] * Roads.units, points[index + 1] * map.height
        if not before or before.x ~= x or before.y ~= y then
            local point = pointAt(map, x, y, way)
            local road = before and roadBetween(self, map, before, point)
            if road then
                road.ways[way] = true
            end
            point.ways[way] = true
            way.start = way.start or point
            before = point
        end
    end
    way.points, way.roads = #map.points, #map.roads
    map.ways[#map.ways + 1] = way
end

-- From a point one can get onto a road there.
local function stop(road, point, far, along)
    road.stops[#road.stops + 1] = { point = point, far = far, along = along }
    point.joined = true
    unite(road[1], point)
end

-- A way does not touch itself: the turns of a stair are drawn side by side.
local function together(point, road)
    for way in pairs(point.ways) do
        if road.ways[way] then
            return true
        end
    end
    return false
end

-- Joins to a road those of the points `from` to `to` that touch it.
local function touch(map, road, from, to)
    local left, right, top, bottom = road.left, road.right, road.top, road.bottom
    for index = from, to do
        local point = map.points[index]
        local x, y = point.x, point.y
        if x >= left and x <= right and y >= top and y <= bottom and not together(point, road) then
            local far, along = off(road[1], road[2], x, y)
            if far <= Roads.near then
                stop(road, point, far, along)
            end
        end
    end
end

-- Joins a point to the nearest of the first `count` roads not farther than GAP; `main` is
-- the head of the only ones to look at.
local function lead(map, point, count, main)
    local best, road, along
    for index = 1, count do
        local other = map.roads[index]
        if not main or head(other[1]) == main then
            local far, at = off(other[1], other[2], point.x, point.y)
            if far <= GAP and (not best or far < best) then
                best, road, along = far, other, at
            end
        end
    end
    if road then
        stop(road, point, best, along)
    end
end

-- Joins each way to those before it that it touches. When it touches none it is the next
-- one: its start is joined to the nearest road.
local function join(map)
    local points, roads = 0, 0
    for _, way in ipairs(map.ways) do
        for index = roads + 1, way.roads do
            unite(map.roads[index][1], map.roads[index][2])
        end
        -- The new roads look at every point, the others at the new points.
        for index = way.points > points and 1 or roads + 1, way.roads do
            touch(map, map.roads[index], index > roads and 1 or points + 1, way.points)
        end
        local main = roads > 0 and head(map.roads[1][1])
        if main and head(way.start) ~= main then
            lead(map, way.start, way.roads, main)
        end
        points, roads = way.points, way.roads
    end
end

--- To call once, after all the ways.
function Roads:join()
    for _, map in pairs(self.maps) do
        join(map)
    end
end

--- A place of a level, joined to the roads it touches or to the nearest one.
function Roads:place(level, x, y)
    local map = mapOf(self, level)
    local count = #map.points
    local point = pointAt(map, x * Roads.units, y * map.height)
    if #map.points > count then
        for _, road in ipairs(map.roads) do
            touch(map, road, #map.points, #map.points)
        end
        if not point.joined then
            lead(map, point, #map.roads)
        end
    end
    return point
end

--- A passage goes one way only: nobody comes back towards the entrance.
function Roads:link(from, to, link)
    self.links[#self.links + 1] = { from, to, link }
end

-- Whether the roads and the passages lead from a place to another at all.
local function leads(self, from, to)
    local seen, more = { [head(from)] = true }, true
    while more and not seen[head(to)] do
        more = false
        for _, link in ipairs(self.links) do
            local there = head(link[2])
            if seen[head(link[1])] and not seen[there] then
                seen[there], more = true, true
            end
        end
    end
    return seen[head(to)] == true
end

local function connect(a, b, length)
    a.to[#a.to + 1], b.to[#b.to + 1] = { b, length }, { a, length }
end

local function sooner(a, b)
    return a.along < b.along
end

-- Cuts a road where one can get onto it.
local function cut(road)
    local a, b = road[1], road[2]
    local dx, dy = b.x - a.x, b.y - a.y
    local length = math.sqrt(dx * dx + dy * dy)
    local last, at = a, 0
    table.sort(road.stops, sooner)
    for _, entry in ipairs(road.stops) do
        local point = entry.point
        if entry.far > 0 then
            point = { level = a.level, x = a.x + dx * entry.along, y = a.y + dy * entry.along, to = {} }
            connect(point, entry.point, entry.far)
        end
        connect(last, point, (entry.along - at) * length)
        last, at = point, entry.along
    end
    connect(last, b, (1 - at) * length)
end

-- The points from the first to the last, once the shortest way is known.
local function trace(from, to)
    local list = { to }
    while list[1] ~= from do
        table.insert(list, 1, list[1].from)
    end
    return list
end

--- The points of the shortest way between two places, both included, or nil. One reached
--- through a passage has it in `link`. To call once.
function Roads:way(from, to)
    if not leads(self, from, to) then
        return
    end
    for _, map in pairs(self.maps) do
        for _, road in ipairs(map.roads) do
            cut(road)
        end
    end
    for _, link in ipairs(self.links) do
        local edges = link[1].to
        edges[#edges + 1] = { link[2], 1, link[3] }
    end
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
            return trace(from, to)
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
end
