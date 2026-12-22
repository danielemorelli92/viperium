local _, addon = ...
local WorldMap = {}
addon.WorldMap = WorldMap

-- The one way Viperium opens a map. Pages call these functions and never
-- the client's map API, so every button lands on the same map.

local function nativeOpener(api)
    local open = api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
    return type(open) == "function" and open or nil
end

local function coordinate(value)
    return type(value) == "number" and value > 0 and value < 100 and value or nil
end

local function samePoint(waypoint, pin)
    local position = type(waypoint) == "table" and waypoint.position
    return pin ~= nil
        and type(position) == "table"
        and waypoint.uiMapID == pin.map
        and type(position.x) == "number"
        and type(position.y) == "number"
        and math.abs(position.x - pin.x) < 0.0005
        and math.abs(position.y - pin.y) < 0.0005
end

-- Places the user waypoint, unless the player tracks one of their own: a
-- waypoint is replaced only when absent or the one Viperium placed last.
-- No super tracking is set (World of Tools owns tracking).
local function placePin(platform, map, x, y)
    local maps, point = platform.api.C_Map, platform.api.UiMapPoint
    if
        type(maps) ~= "table"
        or type(point) ~= "table"
        or type(maps.SetUserWaypoint) ~= "function"
        or platform:read(maps.CanSetUserWaypointOnMap, map) ~= true
    then
        return
    end
    if
        platform:read(maps.HasUserWaypoint) == true
        and not samePoint(platform:read(maps.GetUserWaypoint), WorldMap.pin)
    then
        return
    end
    local waypoint = platform:read(point.CreateFromCoordinates, map, x / 100, y / 100)
    if waypoint then
        platform:read(maps.SetUserWaypoint, waypoint)
        WorldMap.pin = { map = map, x = x / 100, y = y / 100 }
    end
end

--- Whether a zone can be shown: buttons hide when it cannot.
function WorldMap.available(platform)
    return nativeOpener(platform.api) ~= nil
end

--- Opens the map on a zone (uiMapID) and, with coordinates (0-100), pins
--- the spot. Returns true when a map was asked to open; nothing happens in
--- combat.
function WorldMap.open(platform, map, x, y)
    local open = nativeOpener(platform.api)
    if not open or not addon.isInteger(map, 1, 100000) then
        return false
    end
    local combat = platform:read(platform.api.InCombatLockdown)
    if combat == true or combat == 1 then
        return false
    end
    platform:read(open, map)
    x, y = coordinate(x), coordinate(y)
    if x and y then
        placePin(platform, map, x, y)
    end
    return true
end
