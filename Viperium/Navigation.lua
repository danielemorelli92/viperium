local _, addon = ...
-- Tracking hand-offs shared by the Progressione pages, over WorldMap.lua,
-- which owns the map and the pin: open the world map on a zone, place a user waypoint at verified coordinates and
-- add a journal quest to the objective tracker. Every client call is
-- guarded, nothing runs in combat and super tracking is never set, so World
-- of Tools and the native tracker keep ownership of the active destination.
local Navigation = {}
addon.Navigation = Navigation

local function inCombat(platform)
    local api = platform.api
    return type(api.InCombatLockdown) == "function" and platform:read(api.InCombatLockdown) == true
end

function Navigation.canOpenMap(platform)
    return addon.WorldMap.available(platform)
end

-- Opens the map on a UI map ID, centered on percent coordinates when given;
-- false when it cannot.
function Navigation.openMap(platform, map, x, y)
    return addon.WorldMap.show(platform, map, x, y)
end

local function percent(value)
    if type(value) ~= "number" then
        return nil
    end
    -- Catalogue coordinates are percent, native ones fractions.
    return value > 1 and value or value * 100
end

-- Places a user waypoint at verified coordinates (percent or fractions),
-- under WorldMap's ownership rule. Returns "placed", "kept" (the player's
-- own waypoint stays) or nil.
function Navigation.placeWaypoint(core, map, x, y)
    return addon.WorldMap.placePin(core.platform, map, percent(x), percent(y))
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

-- Makes a journal quest the one the client's arrow (and World of Tools')
-- follows. Only a press on a "Traccia" button calls it; the player's own
-- map pin is never touched.
function Navigation.focusQuest(platform, id)
    local track = platform.api.C_SuperTrack
    if type(track) ~= "table" or type(track.SetSuperTrackedQuestID) ~= "function" or inCombat(platform) then
        return false
    end
    platform:read(track.SetSuperTrackedQuestID, id)
    return true
end

-- Whether a journal quest is the one being followed: the client's focused
-- quest where it tells, else any quest in the objective tracker.
function Navigation.isTracked(platform, id)
    local track, log = platform.api.C_SuperTrack, platform.api.C_QuestLog
    if type(track) == "table" and type(track.GetSuperTrackedQuestID) == "function" then
        return platform:read(track.GetSuperTrackedQuestID) == id
    end
    return type(log) == "table"
        and type(log.GetQuestWatchType) == "function"
        and platform:read(log.GetQuestWatchType, id) ~= nil
end

-- Opens the map on a journal quest; false when the client cannot.
function Navigation.openQuest(platform, id)
    local open = platform.api.QuestMapFrame_OpenToQuestDetails
    if type(open) ~= "function" or inCombat(platform) then
        return false
    end
    addon.WorldMap.makeRoom()
    platform:read(open, id)
    return true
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
        done.focused = done.watched and Navigation.focusQuest(platform, target.quest)
    end
    if target.map then
        done.waypoint = Navigation.placeWaypoint(core, target.map, target.x, target.y)
        if not done.watched or done.waypoint then
            done.map = Navigation.openMap(platform, target.map, percent(target.x), percent(target.y))
        end
    end
    return done
end
