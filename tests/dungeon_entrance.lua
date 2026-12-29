local addon, _, equal, test = ...
local Entrance, WorldMap = addon.DungeonEntrance, addon.WorldMap

-- A flat world: a point of a zone is its map number (the continent is 1 for
-- all) and 10 yards for each hundredth.
local function world(point)
    return { north = -point.y * 10, west = -point.x * 10, continent = point.continent or 0 }
end
local function at(x, y, continent)
    return world({ x = x, y = y, continent = continent })
end

test("Every dungeon and raid has its way in, with complete points", function()
    for _, entry in ipairs(addon.DungeonCatalogue.journal()) do
        assert(Entrance.data(entry.key), entry.key .. " has no entrance")
    end
    for key, data in pairs(addon.DungeonEntranceData) do
        assert(addon.DungeonData.instances[key], key)
        for index, door in ipairs(data.doors) do
            assert(index == 1 or door.label, key)
            for number, point in ipairs(door) do
                for _, spot in ipairs({ point, point["or"] }) do
                    assert(addon.isInteger(spot.map, 1, 100000), key)
                    assert(spot.x > 0 and spot.x < 100 and spot.y > 0 and spot.y < 100, key)
                    assert(number == #door or spot.name, key .. " names its stops")
                end
                local need = point.need
                assert(not need or need.title and need.open, key)
                assert(not (need and need.item) or need.get, key)
            end
        end
    end
end)

test("The points of a way are passed one after the other", function()
    local door = { { x = 10, y = 10, name = "a" }, { x = 40, y = 10 } }
    local stage, point = Entrance.step(door, 1, at(5, 10), world)
    equal(stage, 1)
    equal(point.name, "a")
    equal(Entrance.step(door, 1, at(10, 12), world), 2)
    -- Beyond it without touching it, and on another continent.
    equal(Entrance.step(door, 1, at(25, 14), world), 2)
    equal(Entrance.step(door, 1, at(25, 14, 1), world), 1)
    equal(Entrance.step(door, 1, nil, world), 1)
    -- Something takes the player away: standing there is not enough.
    door[1].travel, door.past = true, 50
    equal(Entrance.step(door, 1, at(10, 10), world), 1)
    equal(Entrance.step(door, 1, at(37, 10), world), 2)
    -- Of two sides of a mountain, the nearest.
    door = { { x = 10, y = 10, name = "a", ["or"] = { x = 90, y = 10, name = "b" } }, { x = 50, y = 10 } }
    equal(select(2, Entrance.step(door, 1, at(5, 10), world)).name, "a")
    equal(select(2, Entrance.step(door, 1, at(95, 10), world)).name, "b")
end)

-- A client on that world, with a bag and a place.
local function client(state)
    local api = {
        InCombatLockdown = function()
            return state.combat == true
        end,
        OpenWorldMap = function(map)
            state.opened = map
        end,
        GetServerTime = function()
            return state.now
        end,
        IsInInstance = function()
            return state.inside ~= nil, state.inside or "none"
        end,
        GetItemCount = function(id)
            return state.bag and state.bag[id] or 0
        end,
        UnitPosition = function()
            return state.north, state.west, 0, 0
        end,
        GetPlayerFacing = function()
            return 0
        end,
        CreateVector2D = function(x, y)
            return { x = x, y = y }
        end,
        C_Map = {
            GetWorldPosFromMapPos = function(_, position)
                local north, west = -position.y * 1000, -position.x * 1000
                return 0,
                    {
                        GetXY = function()
                            return north, west
                        end,
                    }
            end,
        },
    }
    local record = state.record or {}
    state.record = record
    local core = {
        platform = addon.Platform.new(api),
        settings = state.settings or {},
        character = "one",
        ready = function()
            return true
        end,
        private = {
            record = function()
                return record
            end,
        },
    }
    local pointer = addon.Pointer.new({ core = core })
    pointer.show = function(_, place)
        state.shown = place
    end
    local entrance = Entrance.new({ core = core })
    entrance.card = {
        shown = function()
            return state.card ~= nil
        end,
        open = function(_, _, need)
            state.card = need.title
        end,
        close = function()
            state.card = nil
        end,
    }
    return entrance, pointer
end

local function move(state, x, y)
    state.north, state.west = -y * 10, -x * 10
end

local function with(state, action)
    local entrance, pointer = client(state)
    local before, pin = WorldMap.pointer, WorldMap.pin
    WorldMap.pointer, WorldMap.pin = pointer, nil
    local ok, message = pcall(action, entrance, pointer)
    WorldMap.pointer, WorldMap.pin = before, pin
    assert(ok, message)
end

test("Portami qui shows what is needed only near the door, until one is inside", function()
    local state = { now = 1000 }
    move(state, 10, 10)
    with(state, function(entrance, pointer)
        equal(entrance:lead("scholomance"), true)
        equal(state.opened, 1422)
        equal(pointer.owner, "entrance")
        equal(state.card, nil)
        move(state, 69, 66)
        entrance:tick()
        equal(state.card, "Skeleton Key")
        -- Closed for this time, back with the next click.
        entrance:dismiss()
        entrance:tick()
        equal(state.card, nil)
        entrance:lead("scholomance")
        equal(state.card, "Skeleton Key")
        state.inside = "party"
        entrance:tick()
        equal(state.card, nil)
        equal(entrance.way, nil)
        equal(state.record.entrance, nil)
        equal(pointer.owner, nil)
    end)
end)

test("Nothing appears where one just walks in, or with one's own amulet", function()
    local state = { now = 1000, bag = { [16309] = 1 } }
    with(state, function(entrance)
        for key, x in pairs({ zulfarrak = { 38, 20 }, hyjalSummit = { 89, 32 }, onyxiasLair = { 52, 76 } }) do
            move(state, x[1], x[2])
            entrance:lead(key)
            entrance:tick()
            equal(state.card, nil)
        end
        state.bag = nil
        entrance:tick()
        equal(state.card, entrance.way.key == "onyxiasLair" and "Drakefire Amulet" or nil)
        entrance:lead("onyxiasLair")
        move(state, 52, 76)
        entrance:tick()
        equal(state.card, "Drakefire Amulet")
    end)
end)

test("Non mostrare più holds for that dungeon and every character", function()
    local state = { now = 1000, settings = {} }
    move(state, 69, 73)
    with(state, function(entrance)
        entrance:lead("scholomance")
        equal(state.card, "Skeleton Key")
        entrance:hide("scholomance")
        equal(state.card, nil)
        entrance:lead("scholomance")
        entrance:tick()
        equal(state.card, nil)
        equal(state.settings.entranceHidden.scholomance, true)
        move(state, 8, 59)
        entrance:lead("cityOfDalaran")
        equal(state.card, "Dalaran Sewer Key")
    end)
end)

test("The way ends with another place or the closed arrow, and survives a reload", function()
    local state = { now = 1000 }
    move(state, 10, 10)
    with(state, function(entrance, pointer)
        entrance:lead("scholomance")
        WorldMap.open(entrance.core.platform, 1454, 40, 60, "Una")
        entrance:tick()
        equal(entrance.way, nil)
        equal(pointer.owner, nil)
        equal(state.shown.label, "Una")
        entrance:lead("scholomance")
        pointer:clear()
        entrance:tick()
        equal(entrance.way, nil)
        entrance:lead("scholomance")
    end)
    state.now, state.shown = 1500, nil
    with(state, function(entrance)
        entrance:tick()
        equal(entrance.way.key, "scholomance")
        assert(state.shown, "the arrow is back")
    end)
    state.now = 1000 + Entrance.keep + 1
    with(state, function(entrance)
        entrance:tick()
        equal(entrance.way, nil)
        equal(state.record.entrance, nil)
    end)
end)

test("In combat the button does nothing and the pin waits", function()
    local state = { now = 1000, combat = true }
    move(state, 10, 10)
    with(state, function(entrance)
        equal(entrance:lead("scholomance"), false)
        equal(entrance.way, nil)
    end)
end)
