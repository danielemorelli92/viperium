local addon, _, equal, test = ...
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

test("trainers follow the hearthstone's city when it teaches the rank", function()
    local Advice = addon.ProfessionAdvice
    local function npc(...)
        local source = Advice.localTrainer(...)
        return source and source.npc
    end
    local karolek = { map = 1454, npc = "Karolek" }
    equal(npc(165, karolek, 150, 1456), "Una")
    equal(npc(165, karolek, 150, nil), "Karolek")
    -- Undercity trains Leatherworking to 150 only: Expert stays with Una.
    equal(npc(165, { map = 1456, npc = "Una" }, 225, 1458), "Una")
    equal(npc(165, { map = 1444, npc = "Hahrana Ironhide" }, 300, 1456), "Hahrana Ironhide")
    equal(npc(186, { map = 1454, npc = "Makaru" }, 300, 1456), "Brek Stonehoof")
    -- Books, quests and trainers outside the tables have one place.
    local quest = { map = 1417, npc = "Doctor Gregory Victor", quest = 6622 }
    equal(Advice.localTrainer(129, quest, 300, 1456), quest)
    local alliance = { map = 1455, npc = "Bengus Deepforge" }
    equal(Advice.localTrainer(164, alliance, 225, 1456), alliance)
    -- Recipes: a trainer of the needed rank, or the documented NPC alone.
    equal(Advice.recipeTrainer(165, 30, nil, 1456).npc, "Una")
    equal(Advice.recipeTrainer(165, 30, nil, nil).npc, "Karolek")
    equal(Advice.recipeTrainer(165, 185, nil, 1454).map ~= 1454, true)
    equal(Advice.recipeTrainer(165, 205, "Hahrana Ironhide", 1456).map, 1444)
end)

test("Traccia focuses the quest, says so and the next step opens the map", function()
    local state = { quests = { [3] = 0 } }
    local core, calls = client(state)
    local api = core.platform.api
    local focused
    api.C_SuperTrack.SetSuperTrackedQuestID = function(id)
        focused = id
    end
    api.C_SuperTrack.GetSuperTrackedQuestID = function()
        return focused
    end
    api.QuestMapFrame_OpenToQuestDetails = function(id)
        calls[#calls + 1] = "quest:" .. id
    end
    local row = { id = 3, name = "Seed of Life", map = 1443 }
    core.activities = {
        snapshot = function()
            return { quests = { row } }
        end,
    }
    local refreshed, lines = 0, {}
    local view = setmetatable({
        core = core,
        refresh = function()
            refreshed = refreshed + 1
        end,
    }, addon.RewardExperienceView)
    local printLine = addon.Widgets.printLine
    addon.Widgets.printLine = function(message)
        lines[#lines + 1] = message
    end
    -- Watched by the client already, but not the followed quest.
    equal(Navigation.isTracked(core.platform, 3), false)
    view:trackNextStop()
    equal(focused, 3)
    equal(calls[#calls], "quest:3")
    equal(lines[1], addon.L.experienceTrackDone:format("Seed of Life"))
    -- A second press opens the map again instead of doing nothing.
    view:trackNextStop()
    equal(#calls, 2)
    state.combat = true
    view:trackNextStop()
    equal(#calls, 2)
    equal(lines[#lines], addon.L.experienceTrackCombat)
    equal(refreshed, 2)
    addon.Widgets.printLine = printLine
end)

-- The quests of the report: who takes them back is in the world or inside.
test("a finished dungeon quest leads to who takes it back, or to the entrance", function()
    local state = { quests = { [97198] = 0, [4981] = 0 } }
    local core, calls = client(state)
    local api, platform = core.platform.api, core.platform
    api.C_QuestLog.ReadyForTurnIn = function()
        return true
    end
    -- Muln Earthfury is in Mulgore, not in Blackmaw Hold.
    local place, stage = Navigation.questPlace(platform, 97198)
    equal(stage, "ready")
    equal(place.map, 1412)
    equal(place.npc, "Muln Earthfury")
    equal(place.inside, nil)
    -- Bijou is inside Lower Blackrock Spire.
    place = Navigation.questPlace(platform, 4981)
    equal(place.npc, "Bijou")
    equal(place.inside, "lowerBlackrockSpire")
    -- In progress, the totem is inside; not taken, Muln again.
    api.C_QuestLog.ReadyForTurnIn = nil
    api.C_QuestLog.GetQuestObjectives = function()
        return { { type = "item", text = "Blackmaw Ritual Totem: 0/1", finished = false } }
    end
    place, stage = Navigation.questPlace(platform, 97198)
    equal(stage, "active")
    equal(place.inside, "blackmawHold")
    state.quests[97198] = nil
    place, stage = Navigation.questPlace(platform, 97198)
    equal(stage, nil)
    equal(place.inside, nil)
    -- A place whose dungeon is not known keeps its point.
    place = Navigation.questPlace(platform, 4295)
    equal(place.inside, true)
    equal(place.map, 1427)

    -- The button: the way to the entrance, or the place on the map.
    local entrance, led = addon.WorldMap.entrance, nil
    addon.WorldMap.entrance = {
        lead = function(_, key)
            led = key
            return true
        end,
    }
    local printLine, lines = addon.Widgets.printLine, {}
    addon.Widgets.printLine = function(message)
        lines[#lines + 1] = message
    end
    api.C_QuestLog.ReadyForTurnIn = function()
        return true
    end
    state.quests[97198] = 0
    local view = setmetatable({ core = core, refresh = function() end }, addon.RewardExperienceView)
    view:track({ id = 97198, name = "Blackmaw Magic", ready = true })
    equal(led, nil)
    equal(calls[#calls], "map:1412")
    view:track({ id = 4981, name = "Operative Bijou", ready = true })
    equal(led, "lowerBlackrockSpire")
    equal(lines[#lines], addon.L.experienceTrackDone:format("Operative Bijou"))
    -- Already inside: said in the chat, nothing to lead to.
    led = nil
    local current = addon.DungeonLootModel.current
    addon.DungeonLootModel.current = function()
        return "lowerBlackrockSpire"
    end
    view:track({ id = 4981, name = "Operative Bijou", ready = true })
    addon.DungeonLootModel.current = current
    equal(led, nil)
    equal(lines[#lines]:find("Sei già dentro", 1, true) ~= nil, true)
    addon.Widgets.printLine, addon.WorldMap.entrance = printLine, entrance
end)
