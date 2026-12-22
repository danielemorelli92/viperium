local _, addon = ...
local WorldMap = {}
addon.WorldMap = WorldMap

-- The one way Viperium opens a map. Pages call these functions and never
-- the client's map API, so every button lands on the same map: the one the
-- player's own map key opens.

local function nativeOpener(api)
    local open = api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
    return type(open) == "function" and open or nil
end

-- An addon that replaces the world map takes over the map key with a click
-- on its own button. The client reports that through its public binding API,
-- so no addon is named or inspected here. Returns the button and the mouse
-- button to click it with, or nil while the key opens the client's map.
local function replacement(platform)
    local api = platform.api
    local key = platform:read(api.GetBindingKey, "TOGGLEWORLDMAP")
    local action = type(key) == "string" and platform:read(api.GetBindingAction, key, true)
    local name, mouse
    if type(action) == "string" then
        name, mouse = action:match("^CLICK ([^:]+):?(.*)$")
    end
    local button = name and api[name]
    if type(button) == "table" and type(button.Click) == "function" then
        return button, mouse ~= "" and mouse or "LeftButton"
    end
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
    return nativeOpener(platform.api) ~= nil or replacement(platform) ~= nil
end

--- Opens the map on a zone (uiMapID) and, with coordinates (0-100), pins
--- the spot. A replacement map opens where it chooses: its key carries no
--- zone. Returns true when a map was asked to open; nothing happens in
--- combat.
function WorldMap.open(platform, map, x, y)
    if not WorldMap.available(platform) or not addon.isInteger(map, 1, 100000) then
        return false
    end
    local combat = platform:read(platform.api.InCombatLockdown)
    if combat == true or combat == 1 then
        return false
    end
    local button, mouse = replacement(platform)
    if not button or not pcall(button.Click, button, mouse) then
        local open = nativeOpener(platform.api)
        if not open then
            return false
        end
        platform:read(open, map)
    end
    x, y = coordinate(x), coordinate(y)
    if x and y then
        placePin(platform, map, x, y)
    end
    return true
end
