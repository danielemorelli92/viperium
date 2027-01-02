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

-- C_Map.OpenWorldMap first: with it the client opens the map from its own code.
-- The older global runs the window's Lua inside the addon's, which leaves the
-- addon's mark on it (GameWindows.lua).
local function nativeOpener(api)
    local open = api.C_Map and api.C_Map.OpenWorldMap or api.OpenWorldMap
    return type(open) == "function" and open or nil
end

-- World of Tools moves to its map a place that another addon marks on the
-- client's map as it opens: it reads `_fdjKey` and `target` from a shown child
-- of the map canvas (seen from 1.3.6 to 1.4.2, used with its author's permission), closes
-- the client's map and centers its own there, open already or not. When it
-- does not (option off, map key left to the game, controller), the client's
-- map simply stays open on the zone.
local function announce(platform, map, x, y, label)
    local api = platform.api
    local frame = api.WorldMapFrame
    if type(api.WorldOfToolsAPI) ~= "table" or type(frame) ~= "table" then
        return
    elseif addon.GameWindows.gamepad(platform) then
        -- Nothing of ours inside a window of the client (docs/ADDON-RULES.md).
        return
    end
    local canvas = type(frame.GetCanvas) == "function" and platform:read(frame.GetCanvas, frame)
    if type(canvas) ~= "table" then
        return
    end
    local marker = WorldMap.marker
    if not marker then
        -- Put there after it is made: the client's gamepad code follows every
        -- CreateFrame inside its own windows.
        marker = CreateFrame("Frame")
        marker:SetParent(canvas)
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

-- World of Tools keeps the client's pin on the target of its own arrow, also
-- for a tracked quest, and notes it per character (seen from 1.3.6 to 1.4.2).
-- Such a pin is nobody's choice: it gives way to the place just asked for. One
-- it only took over (`claimed`) was put there by the player.
local function placedByWorldOfTools(platform, waypoint)
    local saved = platform.api.WorldOfToolsCharDB
    local pin = type(saved) == "table" and saved.arrowWorldPin
    return type(pin) == "table"
        and not pin.claimed
        and type(pin.x) == "number"
        and type(pin.y) == "number"
        and samePoint(waypoint, pin)
end

-- The pin Viperium placed last, also before a /reload.
local function ownPin()
    local saved = not WorldMap.pin and WorldMap.pointer and WorldMap.pointer:saved()
    local pin = saved and saved.pin
    if type(pin) == "table" and type(pin.x) == "number" and type(pin.y) == "number" then
        WorldMap.pin = pin
    end
    return WorldMap.pin
end

local function keepPin(pin)
    WorldMap.pin = pin
    local saved = WorldMap.pointer and WorldMap.pointer:saved()
    if saved then
        saved.pin = pin
    end
end

--- Places the user waypoint (coordinates 0-100), unless the player tracks
--- one of their own: a waypoint is replaced only when absent, the one
--- Viperium placed last or the one World of Tools moves with its arrow. No super tracking is set (World of Tools owns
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
        or platform:inCombat()
        or platform:read(maps.CanSetUserWaypointOnMap, map) ~= true
    then
        return nil
    end
    if platform:read(maps.HasUserWaypoint) == true then
        local current = platform:read(maps.GetUserWaypoint)
        if not samePoint(current, ownPin()) and not placedByWorldOfTools(platform, current) then
            return "kept"
        end
    end
    local waypoint = platform:read(point.CreateFromCoordinates, map, x / 100, y / 100)
    if not waypoint then
        return nil
    end
    platform:read(maps.SetUserWaypoint, waypoint)
    keepPin({ map = map, x = x / 100, y = y / 100 })
    return "placed"
end

--- Removes the pin Viperium placed, once the place is reached.
function WorldMap.dropPin(platform)
    local maps = platform.api.C_Map
    if
        type(maps) == "table"
        and type(maps.ClearUserWaypoint) == "function"
        and platform:read(maps.HasUserWaypoint) == true
        and samePoint(platform:read(maps.GetUserWaypoint), ownPin())
    then
        platform:read(maps.ClearUserWaypoint)
        keepPin(nil)
    end
end

--- Leads to a place: the pin on the map and the arrow (Pointer.lua). `owner`
--- is for a guide that moves the arrow on by itself, `detail` says what to do
--- there. Returns what placePin does.
function WorldMap.lead(platform, map, x, y, label, owner, detail)
    local pin = WorldMap.placePin(platform, map, x, y)
    x, y = coordinate(x), coordinate(y)
    if WorldMap.pointer and x and y and addon.isInteger(map, 1, 100000) and not platform:inCombat() then
        WorldMap.pointer:follow(map, x, y, label, owner, detail)
    end
    return pin
end

--- Whether a zone can be shown: buttons hide when it cannot.
function WorldMap.available(platform)
    return nativeOpener(platform.api) ~= nil
end

-- The point on the client's map has no words: a strip at the top of the map
-- says what it is for, until the map closes.
local noteWidth = 360
--- Above every pin of the map: the explored areas are one as large as the map,
--- and the highest pins reach 9000.
WorldMap.noteLevel = 9500

local function createNote()
    local Theme = addon.Theme
    local note = Theme.raisedPlate(UIParent)
    note:EnableMouse(false)
    note.title = Theme.text(note, "body", Theme.colors.goldTitle)
    note.title:SetPoint("TOPLEFT", 12, -8)
    note.detail = Theme.text(note, "meta", Theme.colors.text)
    for _, text in ipairs({ note.title, note.detail }) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        text:SetWidth(noteWidth - 24)
    end
    note.detail:SetPoint("TOPLEFT", note.title, "BOTTOMLEFT", 0, -3)
    return note
end

local function explain(platform, map, label, detail)
    local api = platform.api
    local frame, registry = api.WorldMapFrame, api.EventRegistry
    if WorldMap.note then
        WorldMap.note:Hide()
    end
    if
        not label
        or type(frame) ~= "table"
        or type(frame.IsShown) ~= "function"
        or not frame:IsShown()
        or type(registry) ~= "table"
        or type(registry.RegisterCallback) ~= "function"
    then
        return
    end
    local note = WorldMap.note
    if not note then
        note = createNote()
        WorldMap.note = note
        registry:RegisterCallback("WorldMapOnHide", function()
            note:Hide()
        end, WorldMap)
    end
    local zone = addon.NameCatalog.zoneName(platform, map)
    zone = zone and addon.Widgets.display(zone)
    addon.Theme.setText(note.title, label)
    addon.Theme.setText(note.detail, addon.joined(detail, zone ~= label and zone))
    local container = type(frame.GetCanvasContainer) == "function"
        and platform:read(frame.GetCanvasContainer, frame)
    note:ClearAllPoints()
    note:SetPoint("TOP", container or frame, "TOP", 0, -12)
    note:SetFrameStrata(frame:GetFrameStrata())
    note:SetFrameLevel(WorldMap.noteLevel)
    note:SetSize(
        noteWidth,
        20 + math.ceil(note.title:GetStringHeight() or 16) + math.ceil(note.detail:GetStringHeight() or 14)
    )
    note:Show()
end

--- Opens the map on a zone (uiMapID), centered on the coordinates (0-100)
--- where the map can. `label` names the place on World of Tools' map (the
--- zone's name by default), `detail` what to do there: both are written on the
--- client's map too. Returns true when a map was asked to open; nothing happens
--- in combat.
function WorldMap.show(platform, map, x, y, label, detail)
    local open = nativeOpener(platform.api)
    if not open or not addon.isInteger(map, 1, 100000) or platform:inCombat() then
        return false
    end
    x, y = coordinate(x), coordinate(y)
    if not (x and y) then
        x, y = nil, nil
    end
    WorldMap.makeRoom()
    local both = addon.joined(label, detail)
    announce(platform, map, x, y, both ~= "" and both or nil)
    platform:read(open, map)
    addon.GameWindows.did(platform, "map")
    explain(platform, map, label, detail)
    return true
end

--- What a map button calls: show() and, with coordinates, the pin and the arrow.
function WorldMap.open(platform, map, x, y, label, owner, detail)
    if not WorldMap.show(platform, map, x, y, label, detail) then
        return false
    end
    WorldMap.lead(platform, map, x, y, label, owner, detail)
    return true
end
