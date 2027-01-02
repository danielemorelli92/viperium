local addon, World, equal, test = ...
local WorldMap, Pointer, Button = addon.WorldMap, addon.Pointer, addon.QuestGuideButton

-- A client with a user waypoint; `api` adds other addons. The window of the
-- pointer is replaced by a note of what it would show.
local function client(state, extra)
    local api = {
        InCombatLockdown = function()
            return state.combat == true
        end,
        OpenWorldMap = function() end,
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
            end,
            ClearUserWaypoint = function()
                state.waypoint = nil
            end,
        },
        C_Timer = {
            After = function(_, action)
                state.timer = action
            end,
        },
    }
    for key, value in pairs(extra or {}) do
        api[key] = value
    end
    local core = { platform = addon.Platform.new(api), settings = {} }
    local record = state.record or {}
    core.private = {
        record = function()
            return record
        end,
    }
    local pointer = Pointer.new({ core = core })
    pointer.show = function(_, place)
        state.shown = place
    end
    return core, pointer, record
end

local function with(pointer, action)
    local before, pin = WorldMap.pointer, WorldMap.pin
    WorldMap.pointer, WorldMap.pin = pointer, nil
    local ok, message = pcall(action)
    WorldMap.pointer, WorldMap.pin = before, pin
    assert(ok, message)
end

test("without another arrow a map button shows Viperium's own", function()
    local state = {}
    local core, pointer = client(state)
    with(pointer, function()
        equal(WorldMap.open(core.platform, 1454, 40, 60, "Una"), true)
        equal(state.shown.label, "Una")
        equal(state.waypoint.uiMapID, 1454)
        -- A zone without coordinates has nothing to point at.
        state.shown = nil
        WorldMap.open(core.platform, 1454)
        equal(state.shown, nil)
        core.settings.pointer = false
        WorldMap.open(core.platform, 1454, 40, 60, "Una", "guidami")
        equal(state.shown, nil)
        equal(pointer.owner, nil)
    end)
end)

test("the pin of World of Tools' arrow gives way, the player's own never", function()
    local state = { waypoint = { uiMapID = 1454, position = { x = 0.2, y = 0.3 } } }
    local saved = { arrowWorldPin = { map = 1454, x = 0.2, y = 0.3 } }
    local core, pointer = client(state, { WorldOfToolsCharDB = saved })
    with(pointer, function()
        equal(WorldMap.placePin(core.platform, 1456, 50, 50), "placed")
        equal(state.waypoint.uiMapID, 1456)
        -- Claimed: the player put it there and World of Tools followed it.
        state.waypoint = { uiMapID = 1454, position = { x = 0.2, y = 0.3 } }
        saved.arrowWorldPin.claimed = true
        equal(WorldMap.placePin(core.platform, 1456, 50, 50), "kept")
        -- A stale note about another place says nothing of this pin.
        saved.arrowWorldPin = { map = 1454, x = 0.7, y = 0.3 }
        equal(WorldMap.placePin(core.platform, 1456, 50, 50), "kept")
        saved.arrowWorldPin = "changed"
        equal(WorldMap.placePin(core.platform, 1456, 50, 50), "kept")
    end)
end)

test("the pin of Viperium is still its own after a reload", function()
    local state = {}
    local core, pointer, record = client(state)
    with(pointer, function()
        WorldMap.placePin(core.platform, 1454, 40, 60)
    end)
    state.record = record
    core, pointer = client(state)
    with(pointer, function()
        equal(WorldMap.placePin(core.platform, 1456, 50, 50), "placed")
        WorldMap.dropPin(core.platform)
        equal(state.waypoint, nil)
        equal(record.pointer.pin, nil)
    end)
end)

test("World of Tools' arrow is used when it takes the place, else the own one", function()
    local state = {}
    local saved = { wayList = {} }
    local core, pointer = client(state, { WorldOfToolsArrow = {}, WorldOfToolsCharDB = saved })
    with(pointer, function()
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        equal(state.shown, nil)
        saved.wayList[1] = { m = 1454, x = 0.4, y = 0.6, from = "pin" }
        state.timer()
        equal(state.shown, nil)
        -- Its option is off: a second later nothing has arrived.
        saved.wayList = {}
        WorldMap.open(core.platform, 1454, 41, 60, "Karolek")
        state.timer()
        equal(state.shown.label, "Karolek")
        -- Closed, or another place chosen, before the answer.
        state.shown = nil
        WorldMap.open(core.platform, 1454, 41, 60, "Karolek")
        pointer:clear()
        state.timer()
        equal(state.shown, nil)
    end)
end)

test("TomTom gets the place with its name and only Viperium's are removed", function()
    local state, places, removed = {}, {}, {}
    local tomtom = {}
    function tomtom.WaypointExists(_, _, x)
        return x == 0.5
    end
    function tomtom.AddWaypoint(_, map, x, y, options)
        local place = { map, x, y, title = options.title, from = options.from }
        places[#places + 1] = place
        return place
    end
    function tomtom.RemoveWaypoint(_, place)
        removed[#removed + 1] = place
    end
    function tomtom.SetCrazyArrow(_, place)
        state.arrow = place
    end
    local core, pointer = client(state, { TomTom = tomtom })
    with(pointer, function()
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        equal(places[1].title, "Una")
        equal(places[1].from, "Viperium")
        equal(state.shown, nil)
        -- The next one takes the place of the last; one saved by the player
        -- is pointed at and stays.
        WorldMap.open(core.platform, 1454, 50, 60, "Banca")
        equal(removed[1], places[1])
        equal(state.arrow, places[2])
        WorldMap.open(core.platform, 1454, 60, 60, "Asta")
        equal(#removed, 1)
        pointer:clear()
        equal(removed[2], places[3])
        -- A TomTom that does not answer leaves the own arrow.
        tomtom.AddWaypoint = function()
            error("changed")
        end
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        equal(state.shown.label, "Una")
    end)
end)

test("a place asked for twice is still removed from TomTom", function()
    local saved, tomtom = {}, {}
    local function key(map, x, y, title)
        return table.concat({ map, x, y, title }, ":")
    end
    function tomtom.WaypointExists(_, ...)
        return saved[key(...)] ~= nil
    end
    -- TomTom gives back the place it already has under the same name.
    function tomtom.AddWaypoint(_, map, x, y, options)
        local name = key(map, x, y, options.title)
        saved[name] = saved[name] or { name = name }
        return saved[name]
    end
    function tomtom.RemoveWaypoint(_, place)
        saved[place.name] = nil
    end
    function tomtom.SetCrazyArrow() end
    local core, pointer = client({}, { TomTom = tomtom })
    with(pointer, function()
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        pointer:clear()
        equal(next(saved), nil)
        -- One of the player with the same name stays, asked for twice too.
        tomtom:AddWaypoint(1454, 0.4, 0.6, { title = "Una" })
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        WorldMap.open(core.platform, 1454, 40, 60, "Una")
        pointer:clear()
        equal(next(saved) ~= nil, true)
    end)
end)

test("the arrow's tooltip keeps what the mouse does, with or without a detail", function()
    local actions = #addon.L.pointerActions
    local title, rows = Pointer.hint({})
    equal(title, addon.L.pointerTitle)
    equal(#rows, actions)
    title, rows = Pointer.hint({ label = "Una", detail = "Prendila" })
    equal(title, "Una")
    equal(rows[1], "Prendila")
    equal(#rows, actions + 1)
end)

test("to a far place the arrow leads to what to take first, and says it", function()
    local state = { zone = 1411 }
    local core, pointer = client(state, {
        C_Map = nil,
        GetTime = function()
            return state.now or 0
        end,
    })
    local tower, asked = { place = "Orgrimmar", map = 1411, x = 51, y = 14 }, 0
    local ride = { kind = "zeppelin", from = tower, to = { place = "Undercity", map = 1420, x = 60, y = 58 } }
    local way = { id = 1, legs = { ride, { kind = "walk" } } }
    core.tours = {
        journey = {
            way = function()
                asked = asked + 1
                return way
            end,
            world = function(_, node)
                return { node = node }
            end,
        },
    }
    local zone = addon.SignalReader.zone
    addon.SignalReader.zone = function()
        return state.zone
    end
    local ok, message = pcall(function()
        local place = { map = 1458, x = 48, y = 69, label = "Faranell" }
        equal(pointer:trip(place), way)
        equal(place.station.node, tower)
        -- Looked at again after a second, not at every turn of the arrow.
        pointer:trip(place)
        equal(asked, 1)
        state.now = 1
        pointer:trip(place)
        equal(asked, 2)
        -- In flight there is nothing to reach.
        state.now, way = 2, { flying = true }
        equal(pointer:trip(place).flying, true)
        equal(place.station, nil)
        -- On foot, in the zone of the place or where the client hides it: the place itself.
        state.now, way = 3, { id = 2, legs = { { kind = "walk" } } }
        equal(pointer:trip(place), nil)
        state.now, way, state.zone = 4, { id = 3, legs = { ride } }, 1458
        equal(pointer:trip(place), nil)
        state.now, state.zone = 5, 0
        equal(pointer:trip(place), nil)
        equal(asked, 4)
    end)
    addon.SignalReader.zone = zone
    assert(ok, message)
    local title, rows = Pointer.hint({
        label = "Faranell",
        way = way,
        lines = { "Zeppelin per Undercity" },
        detail = "Parlaci",
    })
    equal(title, "Faranell")
    equal(rows[1], "Zeppelin per Undercity")
    equal(rows[2], "Parlaci")
end)

test("the arrow is bare: two lines under it, the rest in the tooltip, a right click takes it away", function()
    local Game = assert(loadfile("tests/game.lua"))()
    local game = Game.start(addon, World, { guild = true })
    local api, pointer = game.core.platform.api, game.ui.pointer
    api.UnitPosition = function()
        return 100, 50, 0, 1
    end
    api.GetPlayerFacing = function()
        return 0
    end
    local place = { label = "Karolek", detail = "Impara Leatherworking" }
    place.world = { north = 334, west = 50, continent = 1 }
    pointer:show(place)
    local card = pointer.card
    equal(card.distance:GetText(), "234 iarde")
    equal(card.name:GetText(), "Karolek")
    equal(card.arrow:IsShown(), true)
    -- Where the client does not say where the player is: the zone, without an arrow.
    api.UnitPosition = nil
    place.zone = "Orgrimmar"
    pointer:turn()
    equal(card.distance:GetText(), "Orgrimmar")
    equal(card.arrow:IsShown(), false)
    card:GetScript("OnClick")(card, "RightButton")
    equal(card:IsShown(), false)
    equal(pointer.target, nil)
end)

test("the arrow turns from where the player looks", function()
    local function turn(north, west, facing)
        local angle, distance = Pointer.direction(
            { north = 100 + north, west = 50 + west, continent = 1 },
            { north = 100, west = 50, continent = 1, facing = facing }
        )
        return math.floor(math.deg(angle) + 0.5), distance
    end
    equal(turn(10, 0, 0), 0)
    equal(turn(0, 10, 0), 90) -- west, looking north: to the left
    equal(turn(0, -10, 0), -90)
    equal(turn(0, 10, math.pi / 2), 0) -- looking west
    equal(turn(10, 0, 3 * math.pi / 2), 90) -- looking east, the north is to the left
    equal(select(2, turn(30, 40, 0)), 50)
    equal(
        Pointer.direction({ north = 1, west = 1, continent = 0 }, { north = 1, west = 1, continent = 1 }),
        nil
    )
    equal(Pointer.direction({ north = 1, west = 1, continent = 1 }, nil), nil)
end)

test("Seguimi moves its arrow on with the steps until another place is chosen", function()
    local state = {}
    local core, pointer = client(state)
    local ui = setmetatable({ core = core, pointer = pointer }, { __index = addon.UI })
    with(pointer, function()
        local first = { map = { map = 1454, x = 40, y = 60, label = "Una" } }
        local second = { map = { map = 1454, x = 41, y = 61, label = "Karolek" } }
        -- Not asked for: Seguimi never moves an arrow by itself.
        ui:followGuidami(first)
        equal(state.shown, nil)
        WorldMap.open(core.platform, 1454, 40, 60, "Una", "guidami")
        ui.guidamiLed = first.map
        state.shown = nil
        ui:followGuidami(first)
        equal(state.shown, nil)
        state.combat = true
        ui:followGuidami(second)
        equal(state.shown, nil)
        state.combat = false
        ui:followGuidami(second)
        equal(state.shown.label, "Karolek")
        -- A step without a place, then one with it.
        state.shown = nil
        ui:followGuidami({})
        -- The pin goes too: the arrow of World of Tools follows it.
        equal(state.waypoint, nil)
        ui:followGuidami(first)
        equal(state.shown.label, "Una")
        WorldMap.open(core.platform, 1456, 10, 10, "Altrove")
        ui:followGuidami(second)
        equal(state.shown.label, "Altrove")
    end)
end)

test("the map button of Guidami pressed in a fight does not lose the next place", function()
    local state, card = {}, {}
    local core, pointer = client(state)
    local ui = setmetatable({ core = core, pointer = pointer }, { __index = addon.UI })
    local create = addon.GuidamiFrame.create
    addon.GuidamiFrame.create = function(_, actions)
        card.actions = actions
        return card
    end
    ui:createGuidamiObjective()
    addon.GuidamiFrame.create = create
    with(pointer, function()
        local first = { map = { map = 1454, x = 40, y = 60, label = "Una" } }
        local second = { map = { map = 1454, x = 41, y = 61, label = "Karolek" } }
        ui.rewardRecipeMaterials = { guidamiState = first }
        card.actions.map()
        equal(state.shown.label, "Una")
        -- The step changes in a fight: the map does not open.
        ui.rewardRecipeMaterials.guidamiState, state.combat = second, true
        ui:followGuidami(second)
        card.actions.map()
        state.combat = false
        ui:followGuidami(second)
        equal(state.shown.label, "Karolek")
    end)
end)

test("Guida stands on the quest details of the client and of World of Tools", function()
    local made, opened, handler, hook = {}, {}, nil, nil
    local function frame()
        return setmetatable({}, {
            __index = function()
                return function() end
            end,
        })
    end
    local claimed = 0
    local core = client({}, {
        QuestMapFrame = {
            DetailsFrame = {
                GetFrameLevel = function()
                    return 1
                end,
            },
        },
        QuestMapFrame_ShowQuestDetails = function() end,
        hooksecurefunc = function(_, action)
            hook = action
        end,
        WorldOfToolsAPI = {
            version = 1,
            On = function(event, action)
                equal(event, "QuestDetailChanged")
                handler = action
            end,
            QuestDetailCorner = function()
                claimed = claimed + 1
                return frame()
            end,
        },
    })
    core.ready = function()
        return true
    end
    core.character, core.roster = "me", { members = { me = { classID = 11, raceID = 6 } } }
    local iconButton = addon.Theme.iconButton
    addon.Theme.iconButton = function(_, _, _, _, click)
        local control = frame()
        control.SetShown = function(_, shown)
            control.shown = shown
        end
        control.click = click
        made[#made + 1] = control
        return control
    end
    local ok, message = pcall(function()
        Button.attach({
            core = core,
            show = function() end,
            navigate = function(_, page, _, target)
                opened[#opened + 1] = { page, target }
            end,
        })
        local dungeon
        for id, quest in pairs(addon.DungeonData.quests) do
            if quest.dungeons[1] and not addon.ClassGuideQuests.find(11, 6, id) then
                dungeon = dungeon and math.min(dungeon, id) or id
            end
        end
        -- Nothing for an ordinary quest: no corner is asked for.
        handler(1)
        hook(1)
        equal(#made, 0)
        equal(claimed, 0)
        handler(dungeon)
        equal(made[1].shown, true)
        made[1].click()
        equal(opened[1][1], "dungeonGuide")
        equal(opened[1][2].key, addon.DungeonData.quests[dungeon].dungeons[1])
        handler(nil)
        equal(made[1].shown, false)
        local row = addon.ClassGuideQuests.list(11, 6)[1]
        local id = addon.ClassGuideQuests.ids(row.paths[1].steps[1])[1]
        hook(id)
        equal(made[2].shown, true)
        made[2].click()
        equal(opened[2][1], "classGuide")
        equal(opened[2][2], id)
    end)
    addon.Theme.iconButton = iconButton
    assert(ok, message)
end)
