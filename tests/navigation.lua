local addon, equal, test = ...
local Navigation = addon.Navigation

-- A client with a user waypoint, a quest log and a world map, recording calls.
local function client(state)
    local calls = {}
    local api = {
        InCombatLockdown = function()
            return state.combat == true
        end,
        OpenWorldMap = function(map)
            calls[#calls + 1] = "map:" .. map
        end,
        UiMapPoint = {
            CreateFromCoordinates = function(map, x, y)
                return { uiMapID = map, position = { x = x, y = y } }
            end,
        },
        C_Map = {
            CanSetUserWaypointOnMap = function()
                return true
            end,
            HasUserWaypoint = function()
                return state.waypoint ~= nil
            end,
            GetUserWaypoint = function()
                return state.waypoint
            end,
            SetUserWaypoint = function(point)
                state.waypoint = point
                calls[#calls + 1] = "waypoint"
            end,
        },
        C_QuestLog = {
            IsOnQuest = function(id)
                return state.quests[id] ~= nil
            end,
            GetQuestWatchType = function(id)
                return state.quests[id]
            end,
            AddQuestWatch = function(id)
                state.quests[id] = 0
                calls[#calls + 1] = "watch:" .. id
            end,
        },
        C_SuperTrack = {
            SetSuperTrackedUserWaypoint = function()
                error("super tracking must stay with the player")
            end,
        },
    }
    return { platform = addon.Platform.new(api) }, calls
end

test("navigation places a waypoint only when absent or its own, never over the player's", function()
    local state = { quests = {} }
    local core, calls = client(state)
    equal(Navigation.placeWaypoint(core, 1446, 52.4, 28.1), "placed")
    equal(state.waypoint.uiMapID, 1446)
    equal(math.abs(state.waypoint.position.x - 0.524) < 1e-9, true)
    -- Its own waypoint is replaced by the next destination.
    equal(Navigation.placeWaypoint(core, 1444, 0.4, 0.6), "placed")
    equal(state.waypoint.uiMapID, 1444)
    -- The player moves the pin: Viperium keeps it.
    state.waypoint = { uiMapID = 1444, position = { x = 0.41, y = 0.6 } }
    equal(Navigation.placeWaypoint(core, 1446, 0.5, 0.5), "kept")
    equal(state.waypoint.position.x, 0.41)
    equal(#calls, 2)
    -- Invalid coordinates, maps and combat place nothing.
    state.waypoint = nil
    equal(Navigation.placeWaypoint(core, 1446, 0, 0.5), nil)
    equal(Navigation.placeWaypoint(core, "1446", 0.5, 0.5), nil)
    state.combat = true
    equal(Navigation.placeWaypoint(core, 1446, 0.5, 0.5), nil)
    equal(Navigation.openMap(core.platform, 1446), false)
    equal(#calls, 2)
end)

test("navigation watches journal quests once and opens the map only when useful", function()
    -- GetQuestWatchType returns nil for an unwatched quest in the journal.
    local state = { quests = { [1691] = 1 } }
    local core, calls = client(state)
    local onQuest = { [2973] = true, [1691] = true }
    core.platform.api.C_QuestLog.IsOnQuest = function(id)
        return onQuest[id] == true
    end
    local done = Navigation.track(core, { quest = 2973, map = 1444 })
    equal(done.watched, true)
    equal(done.map, nil)
    equal(calls[1], "watch:2973")
    -- An already watched quest is not touched.
    equal(Navigation.watchQuest(core.platform, 1691), true)
    equal(#calls, 1)
    -- A quest outside the journal cannot be watched: the map opens instead.
    done = Navigation.track(core, { quest = 9999, map = 1446 })
    equal(done.watched, false)
    equal(done.map, true)
    equal(calls[#calls], "map:1446")
    -- Coordinates add a waypoint and the map.
    done = Navigation.track(core, { quest = 1691, map = 1446, x = 50, y = 50 })
    equal(done.waypoint, "placed")
    equal(done.map, true)
    equal(next(Navigation.track(core, nil)), nil)
end)
