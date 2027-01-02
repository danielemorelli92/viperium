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
function Navigation.placeWaypoint(core, map, x, y, label, detail)
    return addon.WorldMap.lead(core.platform, map, percent(x), percent(y), label, nil, detail)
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

-- Opens the map on a journal quest; false when the client cannot. With the
-- gamepad interface the page of the quest cannot be opened by an addon without
-- a refusal later (GameWindows.lua): the map opens on the zone of the quest,
-- which becomes the followed one.
function Navigation.openQuest(platform, id)
    local open = platform.api.QuestMapFrame_OpenToQuestDetails
    if type(open) ~= "function" or inCombat(platform) then
        return false
    end
    if addon.GameWindows.gamepad(platform) then
        local map = platform:read(platform.api.GetQuestUiMapID, id, true)
        if not addon.WorldMap.show(platform, map) then
            return false
        end
        Navigation.focusQuest(platform, id)
        return true
    end
    addon.WorldMap.makeRoom()
    platform:read(open, id)
    addon.GameWindows.did(platform, "quest")
    return true
end

--- How a quest stands in the journal: nil when it is not there, "ready" when
--- it only waits to be handed in, else "active". A quest that asks for
--- nothing but reaching its end has no objectives and is ready at once.
function Navigation.questStage(platform, id)
    local log = platform.api.C_QuestLog
    if not addon.Profile.id(id) or type(log) ~= "table" or platform:read(log.IsOnQuest, id) ~= true then
        return nil
    end
    if platform:read(log.ReadyForTurnIn, id) == true or platform:read(log.IsComplete, id) == true then
        return "ready"
    end
    local objectives = platform:read(log.GetQuestObjectives, id)
    return type(objectives) == "table" and #objectives == 0 and "ready" or "active"
end

-- Where the client's own map marks a journal quest: its objectives, then the
-- character to hand it in to.
local function marked(platform, id)
    local api = platform.api
    local map = platform:read(api.GetQuestUiMapID, id, true)
    if not addon.isInteger(map, 1, 100000) then
        return nil
    end
    local pins = platform:read(api.C_QuestLog.GetQuestsOnMap, map)
    for index = 1, type(pins) == "table" and math.min(#pins, 128) or 0 do
        local pin = platform:plain(pins[index])
        if type(pin) == "table" and platform:plain(pin.questID) == id then
            local x, y = platform:plain(pin.x), platform:plain(pin.y)
            if type(x) == "number" and type(y) == "number" and x > 0 and x < 1 and y > 0 and y < 1 then
                return { map = map, x = x * 100, y = y * 100 }
            end
        end
    end
end

--- The objectives the client lists, as plain values.
function Navigation.objectives(platform, id)
    local rows = platform:read(platform.api.C_QuestLog.GetQuestObjectives, id)
    local list = {}
    for index = 1, type(rows) == "table" and math.min(#rows, 32) or 0 do
        local row = platform:plain(rows[index])
        list[index] = type(row) == "table"
                and {
                    type = platform:plain(row.type),
                    text = platform:plain(row.text),
                    finished = platform:plain(row.finished),
                }
            or {}
    end
    return list
end
local objectives = Navigation.objectives

-- A point of the data as the place of something inside a dungeon, or nil when
-- it is out in the world. Its point is the entrance.
local function within(id, place)
    local inside = place and addon.DungeonQuests and addon.DungeonQuests.inside(id, place)
    return inside and { map = place.map, x = place.x, y = place.y, npc = place.npc, inside = inside } or nil
end

-- Inside that dungeon the client's mark says more than the entrance.
local function better(platform, place, gate)
    return place and gate.inside == addon.DungeonLootModel.current(platform) and place or gate
end

--- Where a quest leads now, { map, x?, y?, npc?, inside? }, and its stage. Not
--- taken yet: `start`, or who gives it for QuestPlaces when `start` has no
--- point. In the journal the client's own mark wins; without one QuestPlaces
--- knows where the first unfinished objective is done and who takes the quest
--- back, else `finish`. `work` is a reviewed place where the quest is done. A
--- quest in progress without a place gives nil: never the character who gave it.
--- What is inside a dungeon has the entrance as point and `inside`: the key of
--- the dungeon, or true when it is not known which.
function Navigation.questPlace(platform, id, start, finish, work)
    local stage = Navigation.questStage(platform, id)
    local places = addon.QuestPlaces
    if not stage then
        local giver = places.here(platform, id, "start")
            or start and start.x and start
            or places.start(id)
            or start
        return within(id, giver) or giver, nil
    end
    local place = marked(platform, id)
    if stage == "ready" then
        local known = places.here(platform, id, "finish") or places.finish(id) or finish
        local gate = within(id, known)
        if gate then
            return better(platform, place, gate), stage
        end
        if place and known and known.map == place.map then
            place.npc = known.npc
        end
        return place or known, stage
    end
    if work then
        return place or work, stage
    end
    local known = places.work(id, objectives(platform, id))
    local gate = within(id, known)
    -- With objectives in the world too, the client knows which one is next.
    if
        gate
        and (
            not place
            or places.workIs(id, function(point)
                return within(id, point) ~= nil
            end)
        )
    then
        return better(platform, place, gate), stage
    end
    return place or known, stage
end

--- Leads to the entrance of the dungeon a place is in. False when it is not in
--- a known one, or when the player is already inside. `reason` is what to do
--- there, for the map and the arrow.
function Navigation.enter(place, reason)
    local entrance = addon.WorldMap.entrance
    return type(place) == "table"
        and type(place.inside) == "string"
        and entrance ~= nil
        and entrance:lead(place.inside, nil, reason) == true
end

--- Says in the chat how to go on with a quest in progress that has no place
--- on the map: its items are bought, crafted or earned.
function Navigation.explainQuest(platform, id)
    local L = addon.L
    local text = L.questHow[id]
    for _, objective in ipairs(not text and objectives(platform, id) or {}) do
        if objective.type == "item" and not objective.finished and type(objective.text) == "string" then
            text = L.questHowItem:format(addon.Widgets.display(objective.text))
            break
        end
    end
    addon.Widgets.printLine(text or L.questHowJournal)
end

--- Opens the map on questPlace. A quest in progress without a place opens its
--- journal page and says how to go on. What every map button of a quest calls:
--- the map and the arrow say which quest it is and what to do there.
function Navigation.openQuestPlace(platform, id, start, finish, label, owner)
    local place, stage = Navigation.questPlace(platform, id, start, finish)
    local reason, detail = addon.QuestLead.words(platform, id, stage, place)
    if Navigation.enter(place, reason) then
        return true
    end
    if place and place.map then
        local name = reason or not stage and label or place.npc
        return addon.WorldMap.open(platform, place.map, place.x, place.y, name, owner, detail)
    end
    if not stage then
        return false
    end
    Navigation.explainQuest(platform, id)
    return Navigation.openQuest(platform, id)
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
        done.waypoint =
            Navigation.placeWaypoint(core, target.map, target.x, target.y, target.label, target.detail)
        if not done.watched or done.waypoint then
            done.map = Navigation.openMap(platform, target.map, percent(target.x), percent(target.y))
        end
    end
    return done
end
