local addon, _, equal, test = ...
local Walk, Return = addon.DungeonWalk, addon.DungeonWalkReturn
-- The way back to the group after a wipe.
local tools = assert(loadfile("tests/dungeon_walk_tools.lua"))(addon)
local onRoad = tools.onRoad

local function levels(pages)
    local list = {}
    for index, page in ipairs(pages) do
        list[index] = page.level
    end
    return table.concat(list, " ")
end

-- Thousands of instructions that something takes.
local function cost(action)
    local count = 0
    debug.sethook(function()
        count = count + 1
    end, "", 1000)
    local result = action()
    debug.sethook()
    return result, count
end

test("After a wipe every step has a way from the entrance", function()
    for name, data in pairs(addon.DungeonWalkData) do
        local active = {}
        for _, id in ipairs(Walk.questIDs(name)) do
            active[id] = "on"
        end
        for _, link in ipairs(data.back and data.back.links or {}) do
            assert(data.levels[link[1]] and data.levels[link[4]], name)
            assert(not link.way or #link.way <= 40, link.way)
        end
        for _, route in ipairs(data.routes or { {} }) do
            local state = Walk.run({}, name, 1000)
            state.route = route.id
            local first
            for _, entry in ipairs(Walk.steps(state, active)) do
                local step = entry.step
                local where = name .. " " .. (route.id or "") .. " " .. step.id
                local pages, spent = cost(function()
                    return Return.pages(state, step, active, {})
                end)
                -- In one frame of the game: it was 44,000 in the Hyjal Summit, half a second.
                assert(spent < 400, where .. " takes " .. spent)
                if data.entrance then
                    equal(pages, nil, where)
                else
                    assert(pages and #pages > 0, where)
                    first = first or pages[1].level
                    equal(pages[1].level, first, where)
                    for index, page in ipairs(pages) do
                        local level = data.levels[page.level]
                        assert(#page.path >= 2 and #page.path % 2 == 0, where)
                        equal(page.next ~= nil or page.way ~= nil, index < #pages, where)
                        assert(#pages == 1 or page.name, where .. " " .. page.level)
                        for point = 1, #page.path, 2 do
                            local x, y = page.path[point], page.path[point + 1]
                            assert(x >= 0 and x <= 1 and y >= 0 and y <= 1, where)
                            assert(not level.plan or onRoad(level, x, y), where .. " " .. point)
                        end
                    end
                    equal(pages[#pages].goal, step.title)
                end
                for _, boss in ipairs(step.bosses) do
                    state.done[boss[1]] = 1000
                end
            end
        end
    end
end)

test("The way back goes along the roads as they are drawn", function()
    local function pagesTo(name, route, id, done)
        local state = Walk.run({}, name, 1000)
        state.route = route
        for _, creature in ipairs(done or {}) do
            state.done[creature] = 1000
        end
        for _, step in ipairs(Walk.data(name).steps) do
            if step.id == id then
                return Return.pages(state, step, {}, {}), step
            end
        end
    end
    -- Whether a way passes by every point of a drawn one, in order.
    local function follows(way, drawn)
        local place = 1
        for index = 1, #drawn, 2 do
            local x, y = drawn[index], drawn[index + 1]
            while place < #way and math.abs(way[place] - x) + math.abs(way[place + 1] - y) > 0.001 do
                place = place + 2
            end
            if place >= #way then
                return false
            end
        end
        return true
    end
    -- The second ramp of Maraudon turns under the bridge, the web of Khalith goes down
    -- in a spiral: near the road before, but not on it.
    local pages, step = pagesTo("maraudon", "scepter", "landslide", { "ritual" })
    assert(follows(pages[#pages].path, step.path[1]), "the bridge, not a jump onto it")
    pages, step = pagesTo("barrowDeeps", "north", "khalith")
    assert(follows(pages[1].path, step.path[1]), "down the spiral")
    -- First the cell of Gor'shak, then out again to Kharan.
    pages, step = pagesTo("blackrockDepths", "key", "prisoners", { 9018 })
    assert(follows(pages[1].path, step.path[1]), "both cells")
end)

test("The way back in Blackrock Depths minds the key and the shut door", function()
    local state = Walk.run({}, "blackrockDepths", 1000)
    local steps = {}
    for _, step in ipairs(Walk.data("blackrockDepths").steps) do
        steps[step.id] = step
    end
    Walk.choose(state, "key")
    state.done[9018], state.done.arena, state.done[9056] = 1, 1, 1
    local function way(id, held)
        return levels(Return.pages(state, steps[id], {}, held))
    end
    equal(way("incendius", {}), "prison arena city highway")
    equal(way("incendius", { [11000] = true }), "prison highway")
    state.done.lock = 1
    equal(way("incendius", { [11000] = true }), "prison city highway", "the giant door is shut")
    equal(way("baelgar", { [11000] = true }), "prison highway")
    Walk.choose(state, "emperor")
    equal(way("magmus", {}), "prison garrison tavern throne", "one of the group has the key")
    Walk.choose(state, "all")
    equal(way("magmus", {}), "prison arena garrison tavern throne")
end)

test("Coming back in keeps the step of the wipe until the next kill", function()
    local record = {}
    local state = Walk.run(record, "blackrockDepths", 1000)
    Walk.leave(state)
    equal(state.back, nil, "nothing done yet: the first way starts from the entrance")
    Walk.choose(state, "emperor")
    for _, id in ipairs({ "lock", 9033, 8983, 9502, 9156 }) do
        state.done[id] = 1000
    end
    Walk.leave(state, "seven")
    state = Walk.run(record, "blackrockDepths", 1200)
    equal(state.back.step, "seven")
    local pages = Return.pages(state, Walk.plan(state, "", {}).step, {}, {})
    equal(Return.page(state, pages, 1, ""), 1)
    equal(Return.page(state, pages, 1, "East Garrison"), 2)
    equal(Return.page(state, pages, 2, "The Grim Guzzler"), 3)
    equal(Return.page(state, pages, 3, "Detention Block"), 3, "never back by itself")
    equal(Walk.plan(state, "The Lyceum", {}).step.id, "seven", "a room passed through changes nothing")
    equal(Walk.plan(state, "Summoners' Tomb", {}).arrived, true)
    local step, boss = Walk.encounter("blackrockDepths", 243)
    Walk.kill(state, step, boss[1], 1300)
    equal(state.back, nil)
end)

test("On the way back the page turns with every room that belongs to one map", function()
    local function way(name, route, id)
        local state = Walk.run({}, name, 1000)
        if route then
            Walk.choose(state, route)
        end
        for _, step in ipairs(Walk.data(name).steps) do
            if step.id == id then
                local pages = Return.pages(state, step, {}, {})
                return function(index, room)
                    return Return.page(state, pages, index, room, step)
                end,
                    levels(pages)
            end
        end
    end
    local page, list = way("blackrockDepths", "emperor", "magmus")
    equal(list, "prison garrison tavern throne")
    for room, index in pairs({
        ["Detention Block"] = 1,
        ["West Garrison"] = 2,
        ["The Manufactory"] = 2,
        ["The Grim Guzzler"] = 3,
        ["Mold Foundry"] = 4,
        ["The Lyceum"] = 4,
        ["Shadowforge City"] = 1,
    }) do
        equal(page(1, room), index, room)
        equal(page(4, room), 4, "never back: " .. room)
    end
    page = way("deadmines", nil, "vancleef")
    equal(page(1, "Goblin Foundry"), 1)
    equal(page(1, "Ironclad Cove"), 2)
    page, list = way("scholomance", "gandling", "gandling")
    equal(list, "entry hall classes above below")
    equal(page(1, "The Great Ossuary"), 2, "the hall, for who goes to the crypt")
    equal(page(2, "The Viewing Room"), 3)
    equal(page(3, "Headmaster's Study"), 4)
    page = way("scholomance", "gandling", "jandice")
    equal(page(1, "The Great Ossuary"), 2, "off her way: the hall it is drawn on")
    page, list = way("lowerBlackrockSpire", nil, "wyrmthalak")
    equal(list, "ogres trollsUp trollsDown worgs arena")
    equal(page(1, "Hordemar City"), 1, "the hall of the entrance has the name of a later one")
end)
