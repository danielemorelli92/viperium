local _, addon = ...
-- The areas of a zone worth a visit and a loop through them (GatheringAdvisor
-- says which zone): where the known places are thickest, in the order of a walk.
local Advisor = addon.GatheringAdvisor

local SKINNING = 393
Advisor.maximumAreas = 8
local HERDS = 4 -- areas for Skinning: creatures come back while one hunts
local REACH = 0.055 -- radius of an area, as a share of the width of the map
-- The grid that finds the richest block of a map.
local COLUMNS, ROWS = 24, 16

local function distance(a, b, width, height)
    return math.sqrt(((a.x - b.x) * width) ^ 2 + ((a.y - b.y) * height) ^ 2)
end

local function length(areas, width, height)
    local total = 0
    for index = 1, #areas do
        total = total + distance(areas[index], areas[index % #areas + 1], width, height)
    end
    return total
end

-- Nearest first from `start`, then crossings are undone.
local function order(areas, start, width, height)
    local left, result, from = addon.copy(areas), {}, start or areas[1]
    while left[1] do
        local best = 1
        for index = 2, #left do
            if distance(from, left[index], width, height) < distance(from, left[best], width, height) then
                best = index
            end
        end
        from = table.remove(left, best)
        result[#result + 1] = from
    end
    local improved = true
    while improved do
        improved = false
        for first = 2, #result - 1 do
            for last = first + 1, #result do
                local turned = {}
                for index = 1, #result do
                    turned[index] = index >= first and index <= last and result[first + last - index]
                        or result[index]
                end
                if length(turned, width, height) < length(result, width, height) - 0.01 then
                    result, improved = turned, true
                end
            end
        end
    end
    return result
end

-- Every place of these kinds, with the weight of its kind.
local function placesOf(rows)
    local points = {}
    for _, row in ipairs(rows) do
        local function add(x, y)
            points[#points + 1] = { x = x, y = y, weight = row.weight, row = row }
        end
        if row.places then
            Advisor.unpack(row.places, add)
        end
        for _, spot in ipairs(row.spots or {}) do
            add(spot.x, spot.y)
        end
    end
    return points
end

-- The middle of the richest block of three by three cells, counting the places
-- that no area has taken yet.
local function richestBlock(points)
    local cells, top, topKey = {}, 0, nil
    for _, point in ipairs(points) do
        if not point.area then
            local column, line = math.floor(point.x * COLUMNS), math.floor(point.y * ROWS)
            for i = column - 1, column + 1 do
                for j = line - 1, line + 1 do
                    local key = i * 100 + j
                    -- The middle cell counts more, so the block centres itself.
                    local share = i == column and j == line and 1 or 0.5
                    cells[key] = (cells[key] or 0) + point.weight * share
                    if cells[key] > top or cells[key] == top and key < topKey then
                        top, topKey = cells[key], key
                    end
                end
            end
        end
    end
    if not topKey then
        return nil
    end
    local line = topKey % 100
    return { x = ((topKey - line) / 100 + 0.5) / COLUMNS, y = (line + 0.5) / ROWS }
end

-- The area around `center`: three times to the middle of the free places within
-- reach, nil when there are none.
local function areaAround(points, center, tall)
    local area
    for _ = 1, 3 do
        local x, y, weight = 0, 0, 0
        for _, point in ipairs(points) do
            if not point.area and distance(point, center, 1, tall) <= REACH then
                x, y = x + point.x * point.weight, y + point.y * point.weight
                weight = weight + point.weight
            end
        end
        if weight == 0 then
            break
        end
        center = { x = x / weight, y = y / weight }
        area = { x = center.x, y = center.y, weight = 0, places = 0, kinds = {}, names = {} }
    end
    return area
end

-- Gives the free places within reach to the area. The places of rare veins do
-- not count, where there are others: they are the same places.
local function takePlaces(area, points, tall, onlyRare)
    for _, point in ipairs(points) do
        if not point.area and distance(point, area, 1, tall) <= REACH then
            point.area = area
            area.weight = area.weight + point.weight
            if onlyRare or not point.row.rare then
                area.places = area.places + 1
            end
            area.kinds[point.row] = (area.kinds[point.row] or 0) + point.weight
        end
    end
end

-- The richest areas, the best first: at least three where there are, then as
-- long as one is worth almost a third of the best.
local function richestAreas(points, limit, tall, onlyRare)
    local areas = {}
    while #areas < limit do
        local center = richestBlock(points)
        local area = center and areaAround(points, center, tall)
        if not area then
            break
        end
        takePlaces(area, points, tall, onlyRare)
        if area.weight == 0 or #areas >= 3 and area.weight < areas[1].weight * 0.3 then
            for _, point in ipairs(points) do
                point.area = point.area ~= area and point.area or nil
            end
            break
        end
        areas[#areas + 1] = area
    end
    return areas
end

-- Seconds to go through the places of every area and to take them.
local function harvestTime(goal, areas, width)
    local seconds, taken = unpack(Advisor.harvest[goal.skill])
    local reach, time = REACH * width, 0
    for _, area in ipairs(areas) do
        time = time
            + Advisor.travel(goal, Advisor.roundTrip(area.places, math.pi * reach * reach))
            + area.places * taken * seconds
    end
    return time
end

-- The places as dots of the map, one where several are side by side.
local function dotsOf(points, onlyRare)
    local dots, seen = {}, {}
    for _, point in ipairs(points) do
        local key = math.floor(point.x * 100) * 1000 + math.floor(point.y * 70)
        if not seen[key] and (onlyRare or not point.row.rare) then
            seen[key] = true
            dots[#dots + 1] =
                { x = point.x, y = point.y, inside = point.area ~= nil, found = point.row.found }
        end
    end
    return dots
end

--- The richest areas of a zone, in the order of a loop that starts from `start`
--- ({ x, y } as shares of the map): { areas = { { x, y, places, names } }, dots,
--- minutes, reach }. `reach` is the radius of an area as a share of the width.
function Advisor.areas(core, goal, map, start)
    local rows = goal and Advisor.sources(core, goal, map, {}) or {}
    if not rows[1] then
        return nil
    end
    local width, height = Advisor.sizeOf(core.platform, map)
    local points, tall = placesOf(rows), height / width
    local onlyRare = Advisor.onlyRare(rows)
    local limit = goal.skill == SKINNING and HERDS or Advisor.maximumAreas
    local areas = richestAreas(points, limit, tall, onlyRare)
    if not areas[1] then
        return nil
    end
    for _, area in ipairs(areas) do
        local kinds = {}
        for _, row in ipairs(rows) do
            kinds[#kinds + 1] = area.kinds[row] and row or nil
        end
        area.names = Advisor.names(kinds, 3)
    end
    local time = harvestTime(goal, areas, width)
    areas = order(areas, start, width, height)
    time = time + Advisor.travel(goal, length(areas, width, height))
    return {
        areas = areas,
        dots = dotsOf(points, onlyRare),
        reach = REACH,
        tall = tall,
        minutes = math.max(5, math.floor(time / 300 + 0.5) * 5),
        names = Advisor.names(rows, 4),
    }
end
