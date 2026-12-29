local addon, World, equal, test = ...
local Advisor, Spots, Field = addon.GatheringAdvisor, addon.GatheringSpots, addon.FieldData

-- A character with one profession, without a guild around it.
local function character(level, skill, rank, extra)
    local core = {
        character = "me",
        roster = { members = { me = { level = level } } },
        profiles = {
            localProfile = function()
                return { professions = { values = { { id = skill, rank = rank, maximum = 300 } } } }
            end,
        },
        platform = addon.Platform.new({}),
    }
    for key, value in pairs(extra or {}) do
        core[key] = value
    end
    return core
end

test("every packed gathering place lies on its map and names a known item", function()
    local places = 0
    for map, zone in pairs(Spots.zones) do
        assert(zone.low >= 1 and zone.low <= 60, map)
        local packed = {}
        for index, text in pairs(zone.nodes) do
            assert(Spots.nodes[index], map)
            packed[#packed + 1] = text
        end
        for _, herd in ipairs(zone.skins) do
            assert(herd[2] <= herd[3] and herd[4]:match("^[1-5]+$"), herd[1])
            packed[#packed + 1] = herd[5]
        end
        for _, text in ipairs(packed) do
            equal(#text % 3, 0)
            Advisor.unpack(text, function(x, y)
                assert(x > 0 and x < 1 and y > 0 and y < 1, map)
                places = places + 1
            end)
        end
    end
    assert(places > 30000)
    for _, row in ipairs(Spots.nodes) do
        assert(Advisor.skills[row[1]] and row[3] and type(row[4]) == "table")
    end
end)

test("the zones advised suit the rank and the level of the character", function()
    for _, case in ipairs({ { 8, 1 }, { 20, 80 }, { 36, 170 }, { 50, 240 }, { 60, 299 } }) do
        for skill in pairs(Advisor.skills) do
            local core = character(case[1], skill, case[2])
            local goal = Advisor.goal(core, skill)
            equal(goal.mode, "rank")
            local zones = Advisor.zones(core, goal)
            for index, zone in ipairs(zones) do
                assert(index == 1 or zones[index - 1].score >= zone.score)
                assert(skill == 393 or zone.above or Spots.zones[zone.map].low <= case[1] + 2)
                assert(not zone.high or zone.high <= case[1] + 2)
                assert(zone.names[1] and zone.places > 0)
                assert(zone.map ~= 2521, "Zephras Isle needs a paid pack")
            end
            assert(zones[1] or skill == 356, skill .. " has a zone at level " .. case[1])
        end
    end
    -- No profession, no advice.
    equal(Advisor.goal(character(20, 182, 80), 186), nil)
    equal(#Advisor.zones(character(20, 182, 80), nil), 0)
end)

test("the areas of a zone are apart, inside the map and hold its places", function()
    local core = character(36, 182, 170)
    local goal = Advisor.goal(core, 182)
    for _, zone in ipairs(Advisor.zones(core, goal)) do
        local route = Advisor.areas(core, goal, zone.map)
        assert(#route.areas >= 1 and #route.areas <= Advisor.maximumAreas)
        assert(route.minutes >= 5 and route.names[1])
        local held = 0
        for _, area in ipairs(route.areas) do
            assert(area.x > 0 and area.x < 1 and area.y > 0 and area.y < 1 and area.places > 0)
            held = held + area.places
        end
        assert(held <= zone.places)
    end
    -- The loop starts from the area nearest to the player.
    local map = Advisor.zones(core, goal)[1].map
    local start = { x = 0.9, y = 0.9 }
    local route = Advisor.areas(core, goal, map, start)
    local function away(area)
        return (area.x - start.x) ^ 2 + ((area.y - start.y) * route.tall) ^ 2
    end
    for _, area in ipairs(route.areas) do
        assert(away(route.areas[1]) <= away(area) + 1e-9)
    end
    -- Creatures come back while one hunts: fewer areas.
    core = character(47, 393, 277)
    goal = Advisor.goal(core, 393)
    assert(#Advisor.areas(core, goal, Advisor.zones(core, goal)[1].map).areas <= 4)
end)

test("a goal of gold follows the auction prices", function()
    local price = {}
    local prices = {
        revision = 1,
        auction = function(_, item)
            return price[item] and { price = price[item] }
        end,
        sellPrice = function() end,
    }
    local core = character(60, 186, 300, { prices = prices })
    local goal = Advisor.goal(core, 186, "rank")
    -- At the maximum there is nothing to raise.
    equal(goal.mode, "gold")
    equal(Advisor.zones(core, goal).priced, false)
    price[2770] = 100000
    prices.revision = 2
    local zones = Advisor.zones(core, goal)
    equal(zones.priced, true)
    equal(zones[1].names[1], "Copper Vein")
end)

test("a material is looked for in the best zones, a bar as its ore", function()
    local core = character(20, 186, 100)
    local skills = { [186] = 100 }
    local skill, item = Advisor.source(2840)
    equal(skill, 186)
    equal(item, 2770)
    -- A gem has no place of its own: its vein does.
    skill, item = Advisor.source(774)
    equal(skill, 186)
    equal(item, 2770)
    equal(Advisor.source(2589), nil)
    local place = addon.GatheringPlaces.material(2840, 20, skills)
    local best = Advisor.material(core, 2840, place)
    equal(best.maps[1], Advisor.zones(core, Advisor.goal(core, 186, nil, 2770))[1].map)
    equal(best.name, place.name)
    -- Cloth is no gathering: the documents stay.
    -- What a vein leads to: grinding stones, Arcanite, and pearls from clams.
    local full = { [186] = 300, [393] = 300 }
    equal(addon.GatheringPlaces.material(3478, 60, full).name, "Tin Vein")
    equal(addon.GatheringPlaces.material(12360, 60, full).name, "Rich Thorium Vein")
    equal(addon.GatheringPlaces.material(7971, 60, full).name, "Coralshell Lurker")
    equal(addon.GatheringPlaces.material(12803, 60, full).kind, "kill")
    local cloth = addon.GatheringPlaces.material(2589, 20, skills)
    equal(Advisor.material(core, 2589, cloth), cloth)
    equal(Advisor.available(core, { skill = 186, item = 2770 }), true)
    equal(Advisor.available(core, { skill = 182 }), false)
end)

test("without known places the documented zone of the rank stays", function()
    local core = character(30, 171, 100)
    local map, names, other = Advisor.zone(core, 182, 80)
    equal(map, addon.ProfessionAdvice.gatheringZone(182, 80))
    local documented, second = addon.GatheringPlaces.leveling(182, 80)
    equal(table.concat(names, ","), table.concat(documented, ","))
    equal(other, second)
end)

-- What a gatherer of the guild meets.
local function gatherer(core, state)
    local api = core.platform.api
    for key, value in pairs({
        GetTime = function()
            state.clock = (state.clock or 0) + 10
            return state.clock
        end,
        GetNumLootItems = function()
            return 1
        end,
        GetLootSlotLink = function()
            return ("|cffffffff|Hitem:%d|h[x]|h|r"):format(state.item)
        end,
        GetLootSourceInfo = function()
            state.serial = (state.serial or 0) + 1
            return ("GameObject-0-1-2-3-1731-%010X"):format(state.serial), 1
        end,
        C_Map = {
            GetBestMapForUnit = function()
                return state.map
            end,
            GetPlayerMapPosition = function()
                return {
                    GetXY = function()
                        return state.x, state.y
                    end,
                }
            end,
        },
    }) do
        api[key] = value
    end
end

-- A spot of the map far from every known place of an item.
local function empty(map, item, field)
    for column = 1, 40 do
        for line = 1, 40 do
            local x, y = column / 41, line / 41
            if not Advisor.known(map, item, false, x, y, field) then
                return x, y
            end
        end
    end
end

test("a vein nobody listed reaches the guild once and older clients ignore it", function()
    local world, cores = World.new(), {}
    for index, name in ipairs({ "Alpha", "Beta" }) do
        local player = world:player(name, index == 1 and 1 or 6)
        player.presence = 1
        cores[index] = world:connect(player)
    end
    world:step(60)
    local a, b = cores[1].fieldData, cores[2].fieldData
    local state = { item = 2770, map = 1411 }
    state.x, state.y = empty(1411, 2770, a)
    gatherer(cores[1], state)
    equal(Advisor.known(1411, 2770, false, state.x, state.y, a), false)
    a:loot(false)
    a:loot(false)
    local spots = a:spots(1411)
    equal(#spots, 1)
    assert(math.abs(spots[1].x - state.x) < 0.01 and math.abs(spots[1].y - state.y) < 0.01)
    equal(Advisor.known(1411, 2770, false, state.x, state.y, a), true)
    world:step(150)
    equal(#b:spots(1411), 1)
    equal(b:spots(1411)[1].item, 2770)
    -- The place is no creature: the materials stay as they were.
    for _, place in ipairs(b:places(2770)) do
        assert((place.npc or 0) < 90000000)
    end
    -- The advice counts it, and shows it apart.
    local core = character(10, 186, 1, { fieldData = b })
    local route = Advisor.areas(core, Advisor.goal(core, 186), 1411)
    local found = 0
    for _, dot in ipairs(route.dots) do
        found = found + (dot.found and 1 or 0)
    end
    equal(found, 1)
    -- One member tells a limited number of places.
    a:own().spots = Field.memberSpots
    state.x, state.y = empty(1411, 2770, a)
    a:loot(false)
    equal(#a:spots(1411), 1)
end)

test("leather from a creature above the rank does not hide the same one from lower creatures", function()
    local function hide(high, x)
        return { item = 2319, skin = true, high = high, x = x, y = 0.5 }
    end
    local field = {
        spots = function()
            return { hide(40, 0.2), hide(15, 0.5), hide(16, 0.51) }
        end,
    }
    local core = character(45, 393, 60, { fieldData = field })
    -- No list has this map: only what the guild found counts.
    local route = Advisor.areas(core, Advisor.goal(core, 393), 1)
    equal(#route.areas, 1)
    equal(route.areas[1].places, 2)
end)

test(
    "a new place is told although many kinds of creatures were looted, and asked only where no list has one",
    function()
        local world, cores = World.new(), {}
        for index, name in ipairs({ "Alpha", "Beta" }) do
            local player = world:player(name, index == 1 and 1 or 6)
            player.presence = 1
            cores[index] = world:connect(player)
        end
        world:step(60)
        local a, b = cores[1].fieldData, cores[2].fieldData
        local creatures = 0
        while a:write("M", { 2589, 1411, 20000 + creatures, 1, 10, 10, 0 }) do
            creatures = creatures + 1
        end
        equal(creatures, 600)
        local state = { item = 2770, map = 1411 }
        state.x, state.y = empty(1411, 2770, a)
        gatherer(cores[1], state)
        a:loot(false)
        equal(#a:spots(1411), 1)
        -- Every client keeps it beside the creatures.
        world:step(1500)
        equal(#b:places(2589), 600)
        equal(#b:spots(1411), 1)
        -- The places of the guild are not even read for one the lists have.
        local asked = 0
        local field = {
            spots = function(_, map)
                asked = asked + 1
                return a:spots(map)
            end,
        }
        local listed
        for index, places in pairs(Spots.zones[1411].nodes) do
            if Spots.nodes[index][4][1] == 2770 then
                Advisor.unpack(places, function(x, y)
                    listed = listed or { x, y }
                end)
            end
        end
        equal(Advisor.known(1411, 2770, false, listed[1], listed[2], field), true)
        equal(asked, 0)
        equal(Advisor.known(1411, 2770, false, state.x, state.y, field), true)
        equal(asked, 1)
    end
)
