local _, addon = ...
local WorldMap = {}
addon.WorldMap = WorldMap

-- The one way Viperium opens a map. Pages call these functions and never
-- the client's map API, so every button lands on the same map: the client's,
-- or World of Tools' own when it holds the map key.

--- Called just before any map opens: the UI closes its window here, which
--- would cover the map (it sits on a higher strata).
function WorldMap.makeRoom()
    if WorldMap.beforeOpen then
        WorldMap.beforeOpen()
    end
end

local function nativeOpener(api)
    local open = api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
    return type(open) == "function" and open or nil
end

-- World of Tools moves to its map a place that another addon marks on the
-- client's map as it opens: it reads `_fdjKey` and `target` from a shown child
-- of the map canvas (seen in 1.3.6, used with its author's permission), closes
-- the client's map and centers its own there, open already or not. When it
-- does not (option off, map key left to the game, controller), the client's
-- map simply stays open on the zone.
local function announce(platform, map, x, y, label)
    local api = platform.api
    local frame = api.WorldMapFrame
    if type(api.WorldOfToolsAPI) ~= "table" or type(frame) ~= "table" then
        return
    end
    local canvas = type(frame.GetCanvas) == "function" and platform:read(frame.GetCanvas, frame)
    if type(canvas) ~= "table" then
        return
    end
    local marker = WorldMap.marker
    if not marker then
        marker = CreateFrame("Frame", nil, canvas)
        marker:SetSize(1, 1)
        marker:SetPoint("CENTER")
        marker._fdjKey = "Viperium"
        WorldMap.marker = marker
    end
    -- Each target is taken once, so every press needs a table of its own.
    local target = {
        mapID = map,
        x = (x or 50) / 100,
        y = (y or 50) / 100,
        label = label or addon.NameCatalog.zoneName(platform, map) or addon.L.title,
        markerType = "place",
    }
    marker.target = target
    marker:Show()
    if type(api.C_Timer) == "table" and type(api.C_Timer.After) == "function" then
        api.C_Timer.After(1, function()
            if marker.target == target then
                marker.target = nil
                marker:Hide()
            end
        end)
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

local function inCombat(platform)
    local combat = platform:read(platform.api.InCombatLockdown)
    return combat == true or combat == 1
end

--- Places the user waypoint (coordinates 0-100), unless the player tracks
--- one of their own: a waypoint is replaced only when absent or the one
--- Viperium placed last. No super tracking is set (World of Tools owns
--- tracking). Returns "placed", "kept" (the player's own stays) or nil.
function WorldMap.placePin(platform, map, x, y)
    local maps, point = platform.api.C_Map, platform.api.UiMapPoint
    x, y = coordinate(x), coordinate(y)
    if
        not x
        or not y
        or not addon.isInteger(map, 1, 100000)
        or type(maps) ~= "table"
        or type(point) ~= "table"
        or type(maps.SetUserWaypoint) ~= "function"
        or inCombat(platform)
        or platform:read(maps.CanSetUserWaypointOnMap, map) ~= true
    then
        return nil
    end
    if
        platform:read(maps.HasUserWaypoint) == true
        and not samePoint(platform:read(maps.GetUserWaypoint), WorldMap.pin)
    then
        return "kept"
    end
    local waypoint = platform:read(point.CreateFromCoordinates, map, x / 100, y / 100)
    if not waypoint then
        return nil
    end
    platform:read(maps.SetUserWaypoint, waypoint)
    WorldMap.pin = { map = map, x = x / 100, y = y / 100 }
    return "placed"
end

--- Whether a zone can be shown: buttons hide when it cannot.
function WorldMap.available(platform)
    return nativeOpener(platform.api) ~= nil
end

--- Opens the map on a zone (uiMapID), centered on the coordinates (0-100)
--- where the map can. `label` names the place on World of Tools' map (the
--- zone's name by default). Returns true when a map was asked to open;
--- nothing happens in combat.
function WorldMap.show(platform, map, x, y, label)
    local open = nativeOpener(platform.api)
    if not open or not addon.isInteger(map, 1, 100000) or inCombat(platform) then
        return false
    end
    x, y = coordinate(x), coordinate(y)
    if not (x and y) then
        x, y = nil, nil
    end
    WorldMap.makeRoom()
    announce(platform, map, x, y, label)
    platform:read(open, map)
    return true
end

--- What a map button calls: show() and, with coordinates, the pin.
function WorldMap.open(platform, map, x, y, label)
    if not WorldMap.show(platform, map, x, y, label) then
        return false
    end
    WorldMap.placePin(platform, map, x, y)
    return true
end
