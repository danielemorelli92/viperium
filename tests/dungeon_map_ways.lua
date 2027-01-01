local addon, _, equal, test = ...
local Ways, Walk, Guide = addon.DungeonMapWays, addon.DungeonWalk, addon.DungeonGuide
local onRoad = assert(loadfile("tests/dungeon_walk_tools.lua"))(addon).onRoad

local function part(key, index)
    return Guide.get(key).parts[index].draw
end

local function find(list, id, kind)
    for _, quest in ipairs(list) do
        if quest.id == id and (not kind or quest.kind == kind) then
            return quest
        end
    end
end

test("The marks of the maps name quests, floors and doors that exist", function()
    local kinds = { take = true, work = true, hand = true, bring = true }
    for key, marks in pairs(addon.DungeonMapMarks) do
        local data = assert(Walk.data(key), key)
        for _, row in ipairs(marks.quests or {}) do
            local id, level, x, y, kind, text, name = unpack(row, 1, 7)
            local floor = assert(data.levels[level], level)
            assert(addon.DungeonCatalogue.quest(id) or addon.DungeonData.steps[id], id)
            assert(kinds[kind] and #text <= 60, id)
            local at = addon.DungeonPlans.path(getmetatable(floor).__index, { x, y })
            local near = name ~= nil
            for _, token in ipairs(floor.tokens) do
                near = near or math.abs(token[2] - at[1]) < 0.001 and math.abs(token[3] - at[2]) < 0.001
            end
            assert(near, id .. " stands on no token and has no name")
            assert(onRoad(floor, at[1], at[2]) or not name, id)
        end
        for _, door in ipairs(marks.doors or {}) do
            local found = false
            for _, token in ipairs(data.levels[door[1]].tokens) do
                found = found or token.text == door[2]
            end
            assert(found, key .. " " .. door[2])
        end
    end
end)

test("Every map of a dungeon with marks shows the road, on one of its ways", function()
    for key in pairs(addon.DungeonMapMarks) do
        local shown, parts = {}, Guide.get(key).parts or {}
        parts = #parts > 0 and parts or Ways.maps(key)
        for _, route in ipairs(Walk.data(key).routes or { {} }) do
            for index, entry in ipairs(parts) do
                local ways = assert(Ways.of(key, entry.draw, route.id, {}, {}), key .. index)
                equal(#ways.signs, 0, key)
                shown[index] = shown[index] or #ways.dots > 0
            end
        end
        for index in ipairs(parts) do
            -- Not the whole of Blackmaw Hold seen at once, nor the rings of the temple.
            local level = parts[index].draw == Walk.data(key).levels.whole
            assert(
                shown[index] or addon.DungeonMapMarks[key].parts or not level and key == "blackmawHold",
                key
            )
        end
    end
end)

test("Every dungeon is offered, one without maps takes those of Seguimi", function()
    equal(Ways.offered("direMaulEast"), true)
    equal(Ways.offered("maraudon"), true)
    equal(Ways.offered("nowhere"), false)
    equal(#Ways.maps("gnomeregan"), 4)
    equal(Ways.maps("gnomeregan")[2][1], "Sala")
    equal(#Ways.maps("hallOfThanes"), 1)
    assert(Ways.of("sunkenTemple", part("sunkenTemple", 2), nil, {}, {}))
    equal(Ways.of("maraudon", { tokens = {} }, "both", {}, {}), nil)
end)

test("A quest with two things to do on a map has two signs, and keeps the steps", function()
    local maps = Ways.maps("gnomeregan")
    local ways = Ways.of("gnomeregan", maps[4].draw, nil, { [2841] = "on" }, {})
    equal(#ways.quests, 2)
    equal(#ways.signs, 2)
    -- Marks that only say who takes it leave the work to the steps.
    ways = Ways.of("lowerBlackrockSpire", part("lowerBlackrockSpire", 1), nil, { [4742] = "on" }, {})
    equal(find(ways.quests, 4742).kind, "work")
    ways = Ways.of("lowerBlackrockSpire", part("lowerBlackrockSpire", 1), nil, { [4742] = "ready" }, {})
    equal(find(ways.quests, 4742).kind, "hand")
end)

test("The stops are numbered through the maps in the order of the way", function()
    equal(Ways.of("direMaulEast", part("direMaulEast", 1), "all", {}, {}).numbers[14354], 1)
    equal(Ways.of("direMaulEast", part("direMaulEast", 1), "all", {}, {}).numbers[14327], 2)
    equal(Ways.of("direMaulEast", part("direMaulEast", 2), "all", {}, {}).numbers[13280], 3)
    equal(Ways.of("direMaulEast", part("direMaulEast", 1), "jump", {}, {}).numbers.jump, 1)
    equal(Ways.of("direMaulEast", part("direMaulEast", 1), "jump", {}, {}).numbers[14354], nil)
    equal(Ways.of("blackrockDepths", part("blackrockDepths", 1), "arena", {}, {}).numbers[9319], nil)
end)

test("A detour is there only for who has a quest that still needs it", function()
    local prison = part("blackrockDepths", 1)
    local function read(active)
        return Ways.of("blackrockDepths", prison, "arena", active, {})
    end
    equal(read({}).detours, false)
    local ways = read({ [3981] = "ready" })
    equal(ways.detours, true)
    equal(find(ways.quests, 3981).kind, "hand")
    equal(#ways.signs, 1)
    equal(read({ [3981] = "on" }).detours, false)
    equal(find(read({ [4001] = "on" }).quests, 4001).kind, "work")
    -- Handed in to Thrall: nothing more to do here.
    equal(read({ [4001] = "ready" }).detours, false)
    equal(#read({ [4001] = "ready" }).quests, 0)
    -- An offer is marked as well, and wins the sign over what is to do there.
    ways = read({ [3982] = "offer", [3981] = "ready" })
    equal(#ways.signs, 1)
    equal(ways.signs[1].kind, "hand")
    equal(#ways.signs[1].quests, 2)
end)

test("A quest complete shows where it is handed in and nothing else", function()
    local west = part("direMaulWest", 3)
    local function signs(state)
        return Ways.of("direMaulWest", west, nil, { [7461] = state }, {}).signs
    end
    equal(signs("offer")[1].kind, "take")
    equal(#signs("on"), 0)
    equal(signs("ready")[1].kind, "hand")
    local east = part("direMaulEast", 1)
    equal(#Ways.of("direMaulEast", east, "all", { [7441] = "on" }, {}).signs, 1)
    equal(#Ways.of("direMaulEast", east, "all", { [7441] = "ready" }, {}).signs, 0)
end)

test("An arrow points where one goes", function()
    local function turn(...)
        return math.floor(math.deg(Ways.dots({ { path = { ... } } }, 530)[1].turn) + 0.5)
    end
    equal(turn(0.5, 0.9, 0.5, 0.1), 0)
    equal(turn(0.9, 0.5, 0.1, 0.5), 90)
    equal(turn(0.1, 0.5, 0.9, 0.5), -90)
end)

test("Each way says what it gives, and which quests of the player it leaves out", function()
    for key, marks in pairs(addon.DungeonMapMarks) do
        for _, route in ipairs(Walk.data(key).routes or {}) do
            local note = assert((marks.routes or {})[route.id], key .. " " .. route.id)
            assert(#note.gives <= 120 and #note.suits <= 120, route.id)
        end
        for id in pairs(marks.routes or {}) do
            local known = false
            for _, route in ipairs(Walk.data(key).routes or {}) do
                known = known or route.id == id
            end
            assert(known, key .. " " .. id)
        end
    end
    local active = { [7441] = "on", [5526] = "on", [7489] = "ready" }
    local on, out = Ways.missions("direMaulEast", "all", active)
    equal(table.concat(on, " "), "5526 7441")
    equal(#out, 0)
    on, out = Ways.missions("direMaulEast", "jump", active)
    equal(table.concat(on, " "), "5526")
    equal(table.concat(out, " "), "7441")
    -- One whose place is in the marks goes by the map it is on.
    equal(Ways.missions("blackrockDepths", "arena", { [4003] = "on" })[1], nil)
    equal(Ways.missions("blackrockDepths", "emperor", { [4003] = "on" })[1], 4003)
end)

test("A door says that it wants a key only when the player has none", function()
    local prison = part("blackrockDepths", 1)
    equal(Ways.of("blackrockDepths", prison, "arena", {}, { [11000] = false }).doors.Cancelli, true)
    equal(Ways.of("blackrockDepths", prison, "arena", {}, { [11000] = true }).doors.Cancelli, nil)
    equal(Ways.of("blackrockDepths", prison, "arena", {}, {}).doors.Cancelli, nil)
end)

test("A stretch walked twice has its dots once and a way apart is joined", function()
    local there = { path = { 0.1, 0.5, 0.5, 0.5 } }
    local count = #Ways.dots({ there }, 300)
    equal(#Ways.dots({ there, { path = { 0.5, 0.5, 0.1, 0.5 } } }, 300), count)
    local dots = Ways.dots({ there, { path = { 0.5, 0.65, 0.5, 0.9 }, detour = true } }, 300)
    local joined = false
    for _, dot in ipairs(dots) do
        joined = joined or dot.detour and dot.y < 0.64
    end
    assert(joined)
end)

test("The journal gives the state and the count of the quests, and the keys", function()
    local api = {
        C_QuestLog = {
            IsOnQuest = function(id)
                return id == 4081 or id == 3981
            end,
            ReadyForTurnIn = function(id)
                return id == 3981
            end,
            GetQuestObjectives = function()
                return {
                    { text = "a", numFulfilled = 4, numRequired = 15 },
                    { text = "b", numFulfilled = 1, numRequired = 10 },
                }
            end,
        },
        GetItemCount = function()
            return 0
        end,
    }
    local core = {
        platform = {
            api = api,
            read = function(_, run, ...)
                return run and run(...)
            end,
            plain = function(_, value)
                return value
            end,
        },
    }
    local character = addon.DungeonQuests.character
    addon.DungeonQuests.character = function() end
    local active, held, counts, sign = Ways.read(core, "blackrockDepths")
    addon.DungeonQuests.character = character
    equal(active[4081], "on")
    equal(active[3981], "ready")
    equal(active[4001], nil)
    equal(counts[4081], "5/25")
    equal(counts[3981], nil)
    equal(held[11000], false)
    assert(sign:find("4081on5/25", 1, true))
end)
