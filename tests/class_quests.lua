local addon, _, equal, test = ...
local Quests, Guide = addon.ClassGuideQuests, addon.ClassGuide
-- The races of the Horde that can be each class; 34 are the Skyborne.
local races = { 2, 5, 6, 8, 34 }

local function text(value, longest, where)
    assert(type(value) == "string" and #value > 0, where .. " without a text")
    assert(#value <= longest, where .. " too long: " .. #value)
end

local function known(quest)
    return addon.QuestPlaces.start(quest) or addon.QuestPlaces.finish(quest)
end

local function checkGroup(group, where)
    assert(group == nil or Quests.groups[group], where .. " group")
end

local function checkStep(classID, steps, index, where)
    local step = steps[index]
    for _, id in ipairs(Quests.ids(step)) do
        assert(known(id), where .. " quest without a place " .. id)
    end
    -- A step without a quest is an item to get, with where.
    equal(#Quests.ids(step) == 0, step.get ~= nil)
    assert(not step.get or steps[index + 1] and #step.pins > 0, where .. " nothing to get it for")
    text(step[2], 80, where .. " name")
    text(step[3], 320, where)
    for _, line in ipairs({ step.warn or false, step.lost or false }) do
        assert(not line or #line > 0 and #line <= 220, where .. " warn or lost too long")
    end
    local function answers(row)
        for _, key in ipairs(Quests.answers) do
            if row[key] then
                text(row[key], 170, where .. " " .. key)
            end
        end
    end
    answers(step)
    for _, part in ipairs(Quests.parts(step)) do
        text(part[1], 240, where .. " part")
        answers(part)
    end
    checkGroup(step.group, where)
    for _, item in ipairs(step.items or {}) do
        assert(addon.isInteger(item[1], 1, 9999999) and addon.isInteger(item[2], 1, 1000), where)
    end
    for _, spell in ipairs(step.spells or {}) do
        assert(Quests.spell({ api = {} }, classID, spell) ~= "", where .. " spell without a name " .. spell)
    end
    for _, pin in ipairs(step.pins or {}) do
        assert(addon.isInteger(pin[1], 1, 99999), where .. " map")
        assert(pin[2] >= 0 and pin[2] <= 100 and pin[3] >= 0 and pin[3] <= 100, where .. " pin")
        text(pin[4], 60, where .. " pin")
    end
    for _, before in ipairs(step.after or {}) do
        assert(before < index and steps[before], where .. " after " .. before)
    end
    assert(not step.dungeon or addon.DungeonData.instances[step.dungeon], where .. " dungeon")
    assert(not step.boss or addon.DungeonData.bossPortraits[step.boss], where .. " boss")
end

test("The class quests follow the format of ClassGuideQuests.lua", function()
    for _, classID in ipairs(Guide.classes()) do
        local data, seen = assert(Quests.get(classID), "class " .. classID), {}
        for _, chain in ipairs(data.chains) do
            local where = classID .. " " .. tostring(chain.id)
            assert(type(chain.id) == "string" and not seen[chain.id], where .. " id")
            seen[chain.id] = true
            text(chain.name, 40, where .. " name")
            text(chain.about, 320, where .. " about")
            assert(addon.isInteger(chain.level, 1, 60), where .. " level")
            assert(chain.group, where .. " group")
            checkGroup(chain.group, where)
            assert(chain.icon.spell or chain.icon.item, where .. " icon")
            assert(#chain.rewards > 0, where .. " rewards")
            for _, reward in ipairs(chain.rewards) do
                local kinds = (reward.spell and 1 or 0) + (reward.item and 1 or 0) + (reward.icon and 1 or 0)
                equal(kinds, 1)
                text(reward[1], 160, where .. " reward")
                if reward.spell then
                    local name = Quests.spell({ api = {} }, classID, reward.spell)
                    assert(name ~= "", where .. " spell without a name " .. reward.spell)
                end
            end
            for _, row in ipairs(chain.bring or {}) do
                assert(addon.isInteger(row.item, 1, 9999999), where .. " bring")
                text(row[1], 160, where .. " bring")
            end
            for _, tip in ipairs(chain.tips or {}) do
                text(tip, 220, where .. " tip")
            end
            assert((chain.steps == nil) ~= (chain.paths == nil), where .. " steps or paths")
            for number, path in ipairs(chain.paths or { chain }) do
                local quests = {}
                assert(not chain.paths or #path.races > 0, where .. " races of path " .. number)
                for index, step in ipairs(path.steps) do
                    local place = ("%s path %d step %d"):format(where, number, index)
                    checkStep(classID, path.steps, index, place)
                    for _, id in ipairs(Quests.ids(step)) do
                        assert(not quests[id], place .. " twice " .. id)
                        quests[id] = true
                    end
                end
            end
        end
    end
end)

local function eachStep(run)
    for _, classID in ipairs(addon.ClassGuide.classes()) do
        for _, chain in ipairs(Quests.get(classID).chains) do
            for _, path in ipairs(chain.paths or { chain }) do
                for _, step in ipairs(path.steps) do
                    run(step, chain.id .. " " .. (Quests.ids(step)[1] or step[2]))
                end
            end
        end
    end
end

test("The places of a class quest step are on the map once, with a name", function()
    eachStep(function(step, where)
        local seen, places = {}, Quests.places(step)
        assert(#places <= 14, where .. " has too many places")
        for _, place in ipairs(places) do
            local key = table.concat({ place.map, place.x, place.y }, " ")
            assert(not seen[key], where .. " twice " .. key)
            seen[key] = true
            assert(place.x >= 0 and place.x <= 100 and place.y >= 0 and place.y <= 100, where)
        end
        for _, pin in ipairs(step.pins or {}) do
            assert(seen[table.concat({ pin[1], pin[2], pin[3] }, " ")], where .. " lost " .. pin[4])
        end
    end)
end)

test("Every class answers the doubts of its quests", function()
    for _, classID in ipairs(addon.ClassGuide.classes()) do
        local found = { first = 0, where = 0, sign = 0 }
        local function count(row)
            for _, answer in ipairs(Quests.answers) do
                found[answer] = found[answer] + (row[answer] and 1 or 0)
            end
        end
        for _, chain in ipairs(Quests.get(classID).chains) do
            for _, path in ipairs(chain.paths or { chain }) do
                for _, step in ipairs(path.steps) do
                    count(step)
                    for _, part in ipairs(Quests.parts(step)) do
                        count(part)
                    end
                end
            end
        end
        for _, answer in ipairs(Quests.answers) do
            assert(found[answer] > 0, classID .. " " .. answer)
        end
    end
end)

test("The names of a sentence lead to their place", function()
    local function read(step, sentence)
        local names = {}
        for index, row in ipairs(Quests.named(step, sentence)) do
            equal(sentence:sub(row.first, row.last), row.name)
            names[index] = row.name .. " " .. row.place.map
        end
        return table.concat(names, ", ")
    end
    local found = {}
    eachStep(function(step)
        found[Quests.ids(step)[1] or 0] = step
    end)
    local step = found[81924]
    equal(read(step, Quests.parts(step)[1][1]), "Shrine of the Warden 1444, Gordunni Warlock 1444")
    equal(read(step, Quests.parts(step)[2][1]), "Zukk'ash Wasp 1444")
    -- The answers under a sentence have links too.
    equal(read(step, Quests.parts(step)[3].where), "Shrine of the Warden 1444")
    -- A short name, a town and a kind of enemy.
    equal(read(found[1824], found[1824][3]), "Camp Taurajo 1413, Ruga 1413")
    equal(read(found[4783], found[4783][3]), "satiri Hatefury 1443, Lesser Infernal 1443, Menara 1413")
    -- A longer word is not the name.
    equal(read(step, "Tyrisiusa, Tyrisius"), "Tyrisius 1444")
end)

test("Marks too close on the map of a class quest move apart", function()
    local spots = addon.ClassGuideQuestsMap.spread({
        { x = 50, y = 50 },
        { x = 50, y = 50 },
        { x = 51, y = 51 },
        { x = 90, y = 10 },
    }, 640, 426)
    for index = 1, #spots do
        for other = index + 1, #spots do
            local x, y = spots[index].x - spots[other].x, spots[index].y - spots[other].y
            assert(math.sqrt(x * x + y * y) > 26, index .. " on " .. other)
        end
    end
    equal(spots[4].x, 576)
end)

test("Each race sees its own way to a class quest", function()
    local found = 0
    for _, race in ipairs(races) do
        for _, row in ipairs(Quests.list(1, race)) do
            if row.chain.id == "defensive" then
                found = found + 1
                equal(#row.paths, 1)
                equal(row.paths[1].steps[1][1], race == 5 and 1818 or race == 34 and 94003 or 1505)
            end
        end
    end
    equal(found, #races)
end)

test("The progress of a class quest follows the journal", function()
    local done, active = { [1505] = true }, {}
    local platform = {
        api = {
            C_QuestLog = {
                IsQuestFlaggedCompleted = function(id)
                    return done[id] == true
                end,
                IsOnQuest = function(id)
                    return active[id] ~= nil
                end,
                ReadyForTurnIn = function(id)
                    return active[id] == "ready"
                end,
                IsComplete = function(id)
                    return active[id] == "ready"
                end,
                GetQuestObjectives = function()
                    return { {} }
                end,
            },
        },
        read = function(_, call, ...)
            return call and call(...)
        end,
    }
    local row = Quests.find(1, 2, 1498)
    local function states(level)
        local rows, finished, current = Quests.progress(platform, row.chain, row.paths[1].steps, level)
        local list = {}
        for index = 1, 4 do
            list[index] = rows[index].state
        end
        return table.concat(list, " "), finished, current
    end
    local text1, finished, current = states(10)
    equal(text1, "done offer waiting waiting")
    equal(finished, 1)
    equal(current, 2)
    equal((states(9)), "done level waiting waiting")
    active[1498] = "active"
    equal((states(9)), "done active waiting waiting")
    -- A later quest in the journal proves the ones before it.
    done, active = {}, { [1503] = "ready" }
    equal((states(12)), "done done done ready")
    done = { [1503] = true }
    active = {}
    text1, finished, current = states(12)
    equal(text1, "done done done done")
    equal(finished, 4)
    equal(current, nil)
end)

test("The book of Dire Maul is a step of its own in every class, done when one has it", function()
    local held, active, asked = 0, {}, nil
    local platform = {
        api = {
            C_QuestLog = {
                IsOnQuest = function(id)
                    return active[id] ~= nil
                end,
            },
            C_Item = {
                GetItemCount = function(id, bank)
                    asked = bank and id
                    return held
                end,
            },
        },
        read = function(_, call, ...)
            return call and call(...)
        end,
    }
    local books = { [1] = 7499, [2] = 7501, [3] = 7503, [4] = 7498, [5] = 7504, [7] = 7505, [8] = 7500 }
    books[9], books[11] = 7502, 7506
    for classID, quest in pairs(books) do
        local row, way, index = Quests.find(classID, nil, quest)
        equal(index, 2)
        local steps = row.paths[way].steps
        equal(steps[1].get, steps[2].items[1][1])
        equal(row.chain.bring[1].item, 18249)
        local function states()
            local rows, done, current = Quests.progress(platform, row.chain, steps, 60)
            return rows[1].state .. " " .. rows[2].state, done, current
        end
        equal((states()), "offer waiting")
        equal(asked, steps[1].get)
        held = 1
        local text1, done, current = states()
        equal(text1, "done offer")
        equal(done, 1)
        equal(current, 2)
        -- The book is gone once the quest has it: the journal proves the step.
        held, active = 0, { [quest] = true }
        equal((states()), "done active")
        active = {}
    end
    for _, classID in ipairs({ 1, 2 }) do
        equal(select(3, Quests.find(classID, nil, 7507)), 2)
    end
end)

test("Quel'Serrar is for Warriors and Paladins, in the dungeons and in the walks", function()
    local Walk = addon.DungeonWalk
    for id, key in pairs({
        [7501] = "direMaulWest",
        [7507] = "direMaulWest",
        [7509] = "onyxiasLair",
        [7581] = "direMaulEast",
    }) do
        local said = {}
        for _, quest in ipairs(Walk.questIDs(key)) do
            said[quest] = true
        end
        assert(said[id] and #addon.DungeonQuests.guide(id).work > 0, id)
    end
    for class, open in pairs({ [1] = true, [2] = true, [8] = false }) do
        local who = { class = class, race = 2, level = 60, faction = "Horde" }
        local platform = { api = {}, read = function() end }
        local offered = addon.DungeonPlan.takeable(platform, "direMaulNorth", who)
        equal(addon.contains(offered, 7507), open)
    end
end)

test("Each class looks for the amulet of Valthalak where it is sent", function()
    local platform = { api = {}, read = function() end }
    local function shows(key, class, id)
        local plan = addon.DungeonPlan.build(platform, key, { class = class, level = 60, faction = "Horde" })
        local lists = { plan.pickup, plan.found, plan.later }
        for _, job in ipairs(plan.groups) do
            lists[#lists + 1] = job.goals
        end
        for _, rows in ipairs(lists) do
            for _, row in ipairs(rows) do
                if row.id == id then
                    return true
                end
            end
        end
        return false
    end
    for class, key in pairs({
        [1] = "",
        [2] = "scholomance",
        [3] = "stratholme",
        [4] = "stratholme",
        [7] = "scholomance",
    }) do
        equal(shows("stratholme", class, 8968), key == "stratholme")
        equal(shows("scholomance", class, 8969), key == "scholomance")
    end
end)

test("Each piece of Lord Valthalak's Amulet has its dungeon, its classes and its step", function()
    local Walk, Catalogue = addon.DungeonWalk, addon.DungeonCatalogue
    local places = {
        lowerBlackrockSpire = { 8966, 8989 },
        direMaulEast = { 8967, 8990 },
        stratholme = { 8968, 8991 },
        scholomance = { 8969, 8992 },
    }
    local left, right = {}, {}
    for key, pair in pairs(places) do
        for index, id in ipairs(pair) do
            local quest, side = Catalogue.quest(id), index == 1 and left or right
            equal(quest.dungeons[1], key)
            for _, class in ipairs(quest.classes) do
                equal(side[class], nil)
                side[class] = key
            end
            local found
            for _, entry in
                ipairs(Walk.steps({ key = key, route = "all", done = {}, skipped = {} }, { [id] = "on" }))
            do
                if not entry.optional and #Walk.quests(entry.step, { [id] = "on" }) > 0 then
                    found = entry.step.id
                end
            end
            assert(found, id .. " walk")
        end
    end
    -- Every class has one of each, in two different dungeons.
    for _, class in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        assert(left[class] and right[class] and left[class] ~= right[class], class)
    end
end)

-- On Forever the Horde has Paladins: their charger goes through three dungeons.
test("The charger of the Paladin is among the quests of its dungeons and in their walks", function()
    local Walk = addon.DungeonWalk
    for id, key in pairs({ [97179] = "stratholme", [97182] = "direMaulWest", [97185] = "scholomance" }) do
        equal(addon.DungeonCatalogue.quest(id).dungeons[1], key)
        assert(#addon.DungeonQuests.guide(id).work > 0, id)
        local said = {}
        for _, quest in ipairs(Walk.questIDs(key)) do
            said[quest] = true
        end
        assert(said[id], key .. " walk")
    end
    -- The rite in the room of Rattlegore is a step only for who has one of its quests.
    local function rite(active)
        for _, entry in
            ipairs(Walk.steps({ key = "scholomance", route = "all", done = {}, skipped = {} }, active))
        do
            if entry.step.id == "darkreaver" then
                return #Walk.quests(entry.step, active)
            end
        end
    end
    equal(rite({}), nil)
    equal(rite({ [97185] = "on" }), 1)
    equal(rite({ [8258] = "on" }), 1)
end)
