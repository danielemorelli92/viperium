local _, addon = ...
-- How to get from where the player is to another zone: which flight, ship or
-- zeppelin to take and where, out of ViperiumDB/JourneyData.lua. The flights of
-- the character are those the client showed at a flight master; until then all
-- of them count, and the first one asked tells which are missing.
local Journey = {
    -- Yards a second: on foot, mounted, in flight. The roads are longer than the
    -- straight line.
    foot = 7 / 1.35,
    ride = 11.2 / 1.35,
    mounted = 40,
    flight = 32 / 1.15,
    -- Seconds: to talk and take off, to wait for a ship and cross.
    board = 25,
    crossing = 210,
    -- Yards between two flight masters whose distance is not known.
    unknown = 6000,
}
Journey.__index = Journey
addon.Journey = Journey

function Journey.new(core)
    return setmetatable({ core = core, places = {}, kept = {}, version = 0 }, Journey)
end

-- Where a place is in yards, asked once.
function Journey:world(place)
    local known = self.places[place]
    if not known then
        known = addon.Pointer.worldPoint(self.core.platform, place.map, place.x, place.y)
        self.places[place] = known
    end
    return known
end

-- The flights ---------------------------------------------------------------------

-- What the client said of the flights of this character: { read = { net = true },
-- town = true }.
function Journey:flights()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record() or nil
    if not record then
        return { read = {} }
    end
    if type(record.flights) ~= "table" or type(record.flights.read) ~= "table" then
        record.flights = { read = {} }
    end
    return record.flights
end

local function key(name)
    return type(name) == "string" and name:match("^([^,]+)"):lower() or nil
end

-- The names on the map of the flight master that are in reach, or where one is.
local function shown(platform)
    local api, names = platform.api, {}
    local count = platform:read(api.NumTaxiNodes)
    for index = 1, addon.isInteger(count, 1, 500) and count or 0 do
        local kind = platform:read(api.TaxiNodeGetType, index)
        if kind == "CURRENT" or kind == "REACHABLE" then
            names[#names + 1] = platform:read(api.TaxiNodeName, index)
        end
    end
    local taxi, states = api.C_TaxiMap, api.Enum and api.Enum.FlightPathState
    if names[1] or type(taxi) ~= "table" or type(states) ~= "table" then
        return names
    end
    local map = platform:read(api.GetTaxiMapID)
    local nodes = map and platform:read(taxi.GetAllTaxiNodes, map)
    for index = 1, type(nodes) == "table" and math.min(#nodes, 500) or 0 do
        names[#names + 1] = platform:read(function()
            local node = nodes[index]
            local state = platform:plain(node.state)
            return (state == states.Current or state == states.Reachable) and platform:plain(node.name) or nil
        end)
    end
    return names
end

--- The player opened the map of a flight master.
function Journey:learn()
    local known, found = {}, {}
    for _, name in ipairs(shown(self.core.platform)) do
        local town = key(name)
        if town then
            known[town] = true
        end
    end
    local flights = self:flights()
    for _, node in ipairs(addon.JourneyData.flights) do
        if known[key(node.town)] then
            found[node.net] = true
        end
    end
    for _, node in ipairs(addon.JourneyData.flights) do
        if found[node.net] then
            flights[node.town] = known[key(node.town)]
        end
    end
    for net in pairs(found) do
        flights.read[net] = true
    end
    self.version, self.kept = self.version + 1, {}
end

-- The way -------------------------------------------------------------------------

local function gap(a, b)
    return a and b and select(2, addon.Pointer.direction(a, b)) or nil
end

-- The places that can be passed on the way, each with its world point.
function Journey:stations(from, map)
    local flights, list = self:flights(), {}
    for _, node in ipairs(addon.JourneyData.flights) do
        if not flights.read[node.net] or flights[node.town] then
            list[#list + 1] = { node = node, at = self:world(node) }
        end
    end
    for _, crossing in ipairs(addon.JourneyData.crossings) do
        if not crossing.only or crossing.only == from or crossing.only == map then
            local a = { node = crossing[1], at = self:world(crossing[1]) }
            local b = { node = crossing[2], at = self:world(crossing[2]) }
            a.other, a.kind, b.other, b.kind = b, crossing.kind, a, crossing.kind
            list[#list + 1] = a
            list[#list + 1] = b
        end
    end
    return list
end

--- The quickest way from `here` to `goal`, two world points, through `stations`:
--- { { kind = "flight" | "ship" | "zeppelin", from, to } ..., { kind = "walk" } }
--- and its seconds; nil when there is none. `pace` is yards a second on the ground.
function Journey.plan(stations, here, goal, pace)
    local start, finish = { at = here, cost = 0 }, { at = goal, cost = math.huge }
    local open = { start, finish }
    for _, station in ipairs(stations) do
        station.cost, station.done, station.before, station.by = math.huge, nil, nil, nil
        open[#open + 1] = station
    end
    while true do
        local best
        for _, place in ipairs(open) do
            if not place.done and place.cost < math.huge and (not best or place.cost < best.cost) then
                best = place
            end
        end
        if not best then
            return nil
        elseif best == finish then
            break
        end
        best.done = true
        local function reach(place, seconds, kind)
            if not place.done and best.cost + seconds < place.cost then
                place.cost, place.before, place.by = best.cost + seconds, best, kind
            end
        end
        local net = best.node and best.node.net
        for _, place in ipairs(open) do
            local yards = gap(best.at, place.at)
            if yards then
                reach(place, yards / pace, "walk")
            end
            if net and place.node and place.node.net == net then
                reach(place, Journey.board + (yards or Journey.unknown) / Journey.flight, "flight")
            end
        end
        if best.other then
            reach(best.other, Journey.crossing, best.kind)
        end
    end
    local legs, place = {}, finish
    while place.before do
        -- A walk to a station is told by what is taken there.
        if place.by ~= "walk" or place == finish then
            table.insert(legs, 1, {
                kind = place.by,
                from = place.before.node,
                to = place.node,
            })
        end
        place = place.before
    end
    return legs, finish.cost
end

local function airborne(platform)
    return platform:read(platform.api.UnitOnTaxi, "player") == true
end
Journey.airborne = airborne

--- The way from where the player is to a place { map, x, y }: { legs, cost, from,
--- flying }, without legs when the client does not say where they are. It changes
--- only with the zone, at the end of a flight and when a flight master tells more:
--- who walks about does not see another way each time.
function Journey:way(goal)
    local platform = self.core.platform
    local here, flying = addon.SignalReader.zone(platform), airborne(platform)
    if self.flying ~= flying then
        -- In flight the one before stays, whatever is below.
        self.flying = flying
        self.kept = flying and self.kept or {}
    end
    local id = ("%d:%.1f:%.1f"):format(goal.map, goal.x, goal.y)
    local kept = self.kept[id]
    if kept and (flying or kept.from == here) then
        kept.flying = flying
        return kept
    end
    local player = addon.Pointer.playerPoint(platform)
    local target = addon.Pointer.worldPoint(platform, goal.map, goal.x, goal.y)
    local way = { from = here, flying = flying }
    if player and target and player.north and target.north then
        local level = self.core.groups:level() or 1
        local pace = level >= Journey.mounted and Journey.ride or Journey.foot
        way.legs, way.cost = Journey.plan(self:stations(here, goal.map), player, target, pace)
        self.kept[id] = way
        self.version = self.version + 1
        way.id = self.version
    end
    return way
end

--- Where a way comes to a zone, in hundredths of its map; nil when not known.
function Journey:entrance(way, zone)
    local last
    for _, leg in ipairs(way.legs or {}) do
        last = leg.to or last
    end
    local platform = self.core.platform
    local x, y
    if last and last.map == zone then
        x, y = last.x, last.y
    elseif last then
        x, y = addon.Pointer.onMap(platform, last.map, last.x, last.y, zone)
    else
        local player = addon.Pointer.playerPoint(platform)
        local first = player and player.north and addon.Pointer.worldPoint(platform, zone, 0, 0)
        local far = first and addon.Pointer.worldPoint(platform, zone, 100, 100)
        if
            not (player and player.north and player.west and far and far.north)
            or first.continent ~= player.continent
            or first.west == far.west
            or first.north == far.north
        then
            return nil
        end
        x = (first.west - player.west) / (first.west - far.west) * 100
        y = (first.north - player.north) / (first.north - far.north) * 100
    end
    return x and { x = math.max(0, math.min(100, x)), y = math.max(0, math.min(100, y)) } or nil
end
