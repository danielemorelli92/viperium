local _, addon = ...
-- Map and tracking hand-offs shared by the Progressione pages: open the
-- world map on a zone, place a user waypoint at verified coordinates and
-- add a journal quest to the objective tracker. Every client call is
-- guarded, nothing runs in combat and super tracking is never set, so World
-- of Tools and the native tracker keep ownership of the active destination.
local Navigation = {}
addon.Navigation = Navigation

local function inCombat(platform)
    local api = platform.api
    return type(api.InCombatLockdown) == "function" and platform:read(api.InCombatLockdown) == true
end

function Navigation.worldMap(api)
    return api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
end

function Navigation.canOpenMap(platform)
    return type(Navigation.worldMap(platform.api)) == "function"
end

-- Opens the world map on a UI map ID; false when it cannot.
function Navigation.openMap(platform, map)
    local open = Navigation.worldMap(platform.api)
    if not addon.Profile.id(map) or type(open) ~= "function" or inCombat(platform) then
        return false
    end
    platform:read(open, map)
    return true
end

local function fraction(value)
    if type(value) ~= "number" then
        return nil
    end
    -- Catalogue coordinates are percent, native ones fractions.
    if value > 1 then
        value = value / 100
    end
    return value > 0 and value < 1 and value or nil
end

-- Places a user waypoint at verified coordinates (percent or fractions).
-- A waypoint the player placed is never replaced: Viperium replaces only an
-- absent waypoint or the one it placed last in this session (core.waypoint).
-- Returns "placed", "kept" (the player's own waypoint stays) or nil.
function Navigation.placeWaypoint(core, map, x, y)
    local platform = core.platform
    local api = platform.api
    local maps, point = api.C_Map, api.UiMapPoint
    x, y = fraction(x), fraction(y)
    if
        not x
        or not y
        or not addon.Profile.id(map)
        or inCombat(platform)
        or type(maps) ~= "table"
        or type(point) ~= "table"
        or platform:read(maps.CanSetUserWaypointOnMap, map) ~= true
    then
        return nil
    end
    if platform:read(maps.HasUserWaypoint) == true then
        local current = platform:read(maps.GetUserWaypoint)
        local position = type(current) == "table" and current.position
        local function matches(owned)
            return owned
                and position
                and current.uiMapID == owned.map
                and type(position.x) == "number"
                and type(position.y) == "number"
                and math.abs(position.x - owned.x) < 0.0005
                and math.abs(position.y - owned.y) < 0.0005
        end
        -- Professioni records its own trainer waypoints in professionWaypoint.
        if not matches(core.waypoint) and not matches(core.professionWaypoint) then
            return "kept"
        end
    end
    local waypoint = platform:read(point.CreateFromCoordinates, map, x, y)
    if not waypoint or type(maps.SetUserWaypoint) ~= "function" then
        return nil
    end
    platform:read(maps.SetUserWaypoint, waypoint)
    core.waypoint = { map = map, x = x, y = y }
    core.professionWaypoint = core.waypoint
    return "placed"
end

-- Adds a quest of the journal to the objective tracker. A quest already
-- watched stays as it is; the call never removes or reorders watches.
function Navigation.watchQuest(platform, id)
    local api = platform.api
    local log = api.C_QuestLog
    if not addon.Profile.id(id) or type(log) ~= "table" or inCombat(platform) then
        return false
    end
    if platform:read(log.IsOnQuest, id) ~= true then
        return false
    end
    if type(log.GetQuestWatchType) == "function" and platform:read(log.GetQuestWatchType, id) ~= nil then
        return true
    end
    if type(log.AddQuestWatch) == "function" then
        platform:read(log.AddQuestWatch, id)
        return true
    end
    if type(api.GetQuestLogIndexByID) == "function" and type(api.AddQuestWatch) == "function" then
        local index = platform:read(api.GetQuestLogIndexByID, id)
        if addon.isInteger(index, 1, 200) then
            platform:read(api.AddQuestWatch, index)
            return true
        end
    end
    return false
end

-- Tracks a Progressione destination ({ quest?, map?, x?, y? }): the journal
-- quest goes to the objective tracker, verified coordinates get a user
-- waypoint, and the map opens on the zone. Returns what was done.
function Navigation.track(core, target)
    local platform = core.platform
    if type(target) ~= "table" or inCombat(platform) then
        return {}
    end
    local done = {}
    if target.quest then
        done.watched = Navigation.watchQuest(platform, target.quest)
    end
    if target.map then
        done.waypoint = Navigation.placeWaypoint(core, target.map, target.x, target.y)
        if not done.watched or done.waypoint then
            done.map = Navigation.openMap(platform, target.map)
        end
    end
    return done
end
