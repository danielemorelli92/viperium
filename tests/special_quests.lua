local addon, equal, test = ...
local L, Special, Advice = addon.L, addon.SpecialQuests, addon.HomeAdvice

-- A Horde character with four worn bags. `state` holds what the client says.
local function character(state)
    local bags = state.bags or { 6, 8, 10, 10 }
    local function has(list, id)
        return list ~= nil and list[id] == true
    end
    local platform = addon.Platform.new({
        Enum = { BagIndex = { Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 } },
        C_Container = {
            ContainerIDToInventoryID = function(bag)
                return bag + 19
            end,
            GetContainerNumSlots = function(bag)
                return bags[bag]
            end,
            GetContainerNumFreeSlots = function()
                return 0, 0
            end,
        },
        GetInventoryItemID = function(_, slot)
            local size = bags[slot - 19]
            return size and size > 0 and 800 + slot or nil
        end,
        GetItemCount = function(id)
            return type(state.items and state.items[id]) == "number" and state.items[id]
                or has(state.items, id) and 1
                or 0
        end,
        PlayerHasToy = function(id)
            return has(state.toys, id)
        end,
        C_QuestLog = {
            IsQuestFlaggedCompleted = function(id)
                if state.unread then
                    return nil
                end
                return has(state.done, id)
            end,
            IsOnQuest = function(id)
                return has(state.active, id)
            end,
        },
        GetNumQuestLogRewards = function()
            return state.reward and 1 or 0
        end,
        GetQuestLogRewardInfo = function()
            return "Oggetto", nil, 1, 1, true, state.reward
        end,
    })
    local collection, rows, usesBags = Special.list(
        platform,
        { classID = 7, raceID = state.race or 2 },
        state.level,
        state.faction or "Horde",
        function() end
    )
    local byKey = {}
    local states = {}
    for _, row in ipairs(collection) do
        states[row.special.key] = row.state
        if row.state == "now" then
            byKey[row.special.key] = row
        end
    end
    return byKey, rows, usesBags, states
end

test("every special quest has its texts and a well-formed path", function()
    local keys = {}
    for _, entry in ipairs(addon.SpecialQuestData) do
        assert(not keys[entry.key], entry.key)
        keys[entry.key] = true
        local texts = assert(L.specialQuests[entry.key], entry.key)
        assert(L.specialKinds[entry.kind], entry.key)
        assert(entry.slots or texts.benefit, entry.key)
        equal(entry.pieces ~= nil, texts.pieces ~= nil)
        equal(entry.kind == "bag", entry.slots ~= nil)
        assert(entry.minimum <= entry.level and entry.level <= (entry.maximum or 60), entry.key)
        for index, step in ipairs(entry.steps) do
            assert(addon.Profile.id(step[1]) and #step[2] > 0 and addon.Profile.id(step[3]), entry.key)
            equal(step[4] ~= nil, step[5] ~= nil)
            assert(texts[index] or texts.continue, entry.key .. " " .. index)
        end
        assert(texts.continue or #texts == #entry.steps, entry.key)
    end
    for key in pairs(L.specialQuests) do
        assert(keys[key], key)
    end
end)

test("a bag is proposed only when it is bigger than one the character wears", function()
    local rows, _, usesBags = character({ level = 24 })
    equal(usesBags, true)
    equal(rows.ratchetBag.worn, 6)
    equal(Advice.specialBenefit(rows.ratchetBag), "8 spazi al posto di 6")
    assert(rows.spidersilkBag and rows.toolbox)
    rows = character({ level = 24, bags = { 12, 12, 10, 12 } })
    equal(rows.ratchetBag, nil)
    equal(rows.deviateBag, nil)
    equal(rows.toolbox.worn, 10)
    rows = character({ level = 24, bags = { 14, 14, 14, 14 } })
    equal(rows.toolbox, nil)
    -- A free bag slot takes any bag.
    rows = character({ level = 24, bags = { 14, 14, 14, 0 } })
    assert(Advice.specialBenefit(rows.ratchetBag):find("posto libero", 1, true))
    -- Bags that cannot be read claim nothing; the other rewards stay.
    rows = character({ level = 24, bags = {} })
    equal(rows.ratchetBag, nil)
    assert(rows.sleepingBag)
    -- The satchel comes with a speed trinket, whatever the bags.
    rows = character({ level = 58, bags = { 18, 18, 18, 18 } })
    equal(rows.postalBag.worn, nil)
    equal(Advice.specialBenefit(rows.postalBag), L.specialQuests.postalBag.benefit)
    equal(rows.redBag, nil)
end)

test("a special quest follows the chain and leaves once its reward is owned", function()
    local rows = character({ level = 30 })
    equal(rows.sleepingBag.id, 79007)
    equal(rows.sleepingBag.source, "special")
    -- The first quest leads to the toolbox and to the sleeping bag: one row.
    local count = 0
    local _, list = character({ level = 30 })
    for _, row in ipairs(list) do
        count = count + (row.id == 79007 and 1 or 0)
    end
    equal(count, 1)
    rows = character({ level = 30, done = { [79007] = true, [79192] = true } })
    equal(rows.toolbox, nil)
    equal(rows.sleepingBag.id, 79980)
    equal(rows.sleepingBag.step, 3)
    rows = character({ level = 30, done = { [79007] = true }, active = { [79192] = true } })
    equal(rows.sleepingBag.source, nil)
    equal(rows.sleepingBag.active, true)
    equal(character({ level = 30, done = { [79976] = true } }).sleepingBag, nil)
    equal(character({ level = 30, items = { [211527] = true } }).sleepingBag, nil)
    -- The three robots go in any order; the last quest waits for all.
    rows = character({ level = 50, done = { [2766] = true, [2767] = true, [485] = true, [836] = true } })
    equal(rows.chicken.id, 351)
end)

test("finished quests that give a piece do not count as the reward", function()
    -- The disguise ends at Orgrimmar or at Booty Bay, with one piece of six.
    for _, quest in ipairs({ 96376, 96379 }) do
        local rows, offers, _, states =
            character({ level = 53, done = { [quest] = true }, items = { [279450] = 1 } })
        equal(states.disguise, "now")
        equal(rows.disguise.held, 1)
        equal(rows.disguise.step, 4)
        for _, row in ipairs(offers) do
            assert(row.special.key ~= "disguise")
        end
    end
    local done = { [96376] = true }
    equal(character({ level = 53, done = done, items = { [279450] = 6 } }).disguise.held, 6)
    equal(character({ level = 53, done = done }).disguise.held, 0)
    equal(select(4, character({ level = 53, done = done, items = { [279471] = true } })).disguise, "done")
    equal(select(4, character({ level = 53, done = done, toys = { [279471] = true } })).disguise, "done")
    -- The journal lists the piece as the reward of the last quest.
    local active = { [96376] = true }
    assert(character({ level = 53, active = active, reward = 279450 }).disguise)
    equal(character({ level = 53, active = active, reward = 4540 }).disguise, nil)
    -- Another item may have been chosen instead of the compass.
    equal(select(4, character({ level = 50, done = { [8554] = true } })).compass, nil)
    equal(
        select(4, character({ level = 50, done = { [8554] = true }, items = { [4130] = true } })).compass,
        "done"
    )
end)

test("special quests respect level, race, faction and what the client says", function()
    equal(character({ level = 13 }).sleepingBag, nil)
    equal(character({ level = 60 }).sleepingBag, nil)
    local rows = character({ level = 14 })
    equal(rows.sleepingBag.suited, false)
    equal(rows.torch.suited, false)
    equal(character({ level = 5, bags = { 0, 0, 0, 0 } }).mulgoreBag, nil)
    equal(character({ level = 5, race = 6, bags = { 0, 0, 0, 0 } }).durotarBag, nil)
    assert(character({ level = 5, race = 6, bags = { 0, 0, 0, 0 } }).mulgoreBag)
    equal(#select(2, character({ level = 30, faction = "Alliance" })), 0)
    equal(#select(2, character({ level = 30, unread = true })), 0)
    -- The journal lists another reward for the last quest: the row goes away.
    local active = { [98372] = true }
    assert(character({ level = 30, active = active }).torch)
    assert(character({ level = 30, active = active, reward = 280612 }).torch)
    equal(character({ level = 30, active = active, reward = 4540 }).torch, nil)
end)

test("a quest already taken leads to its end, never back to its giver", function()
    local function client(fields)
        local api = {
            C_QuestLog = {
                IsQuestFlaggedCompleted = function(id)
                    return fields.done ~= nil and fields.done[id] == true
                end,
                IsOnQuest = function(id)
                    return fields.on == id
                end,
                ReadyForTurnIn = function(id)
                    return fields.ready == id
                end,
                GetQuestObjectives = function()
                    return fields.objectives or { {} }
                end,
                GetQuestsOnMap = function(map)
                    return map == fields.map and { { questID = fields.on, x = 0.25, y = 0.5 } } or {}
                end,
            },
            GetQuestUiMapID = function()
                return fields.map or 0
            end,
        }
        return addon.Platform.new(api)
    end
    local entry
    for _, candidate in ipairs(addon.SpecialQuestData) do
        entry = candidate.key == "sleepingBag" and candidate or entry
    end
    local function lead(fields)
        local row = { state = "now", special = entry }
        Special.update(client(fields), row)
        return row
    end
    -- Not taken: the ruins in The Barrens.
    local row = lead({})
    equal(row.map, 1413)
    equal(row.active, false)
    -- Taken and to hand in: the farm in Westfall, with or without the
    -- client saying that a quest without objectives is ready.
    for _, fields in ipairs({ { on = 79007, ready = 79007 }, { on = 79007, objectives = {} } }) do
        row = lead(fields)
        equal(row.map, 1436)
        equal(row.x, 37.4)
        equal(row.ready, true)
    end
    -- In progress without objectives known: the client's mark, or no place.
    row = lead({ on = 79007 })
    equal(row.map, nil)
    equal(row.active, true)
    row = lead({ on = 79007, map = 1442 })
    equal(row.map, 1442)
    equal(row.x, 25)
    -- Handed in: the next one starts there.
    row = lead({ done = { [79007] = true } })
    equal(row.id, 79192)
    equal(row.map, 1436)
    -- Between these the character walks with what the first one gave.
    local walks = { demonBag8 = true, disguise2 = true }
    -- Every chain: a finished step leads to a known place, and what follows
    -- in the same zone or elsewhere is never the giver of a moved quest.
    for _, reward in ipairs(addon.SpecialQuestData) do
        for index, step in ipairs(reward.steps) do
            local place, stage =
                addon.Navigation.questPlace(client({ on = step[1], ready = step[1] }), step[1], nil, {
                    map = step[3],
                    x = step[4],
                    y = step[5],
                })
            equal(stage, "ready")
            assert(place.map, reward.key .. index)
            local following = not reward.free and reward.steps[index + 1]
            if following and following[4] and place.x then
                local apart = math.abs(place.x - following[4]) + math.abs(place.y - following[5])
                local moved = place.map ~= following[3] or apart > 1.5
                assert(not moved or walks[reward.key .. index], reward.key .. " " .. index)
            end
        end
    end
end)

test("a quest in progress leads to its first unfinished objective", function()
    local Places, Navigation = addon.QuestPlaces, addon.Navigation
    -- One objective: the scraps of Canvas in Durotar, away from the giver.
    local start, work = Places.start(791), Places.work(791)
    equal(start.npc, "Furl Scornbrow")
    equal(work.map, 1411)
    assert(math.abs(work.x - start.x) + math.abs(work.y - start.y) > 5)
    -- Two objectives in two places: the second once the first is finished.
    local function objectives(first)
        return { { type = "item", finished = first }, { type = "item", finished = false } }
    end
    equal(Places.work(92847, objectives(false)).map, 2652)
    equal(Places.work(92847, objectives(true)).map, 1443)
    -- The same through the map button, and what cannot be on a map is said.
    local calls, lines = {}, {}
    local listed = { [791] = objectives(false), [1] = { { type = "item", text = "Frost Oil: 0/1" } } }
    local platform = addon.Platform.new({
        C_QuestLog = {
            IsOnQuest = function()
                return true
            end,
            GetQuestObjectives = function(id)
                return listed[id] or { { type = "event" } }
            end,
        },
        QuestMapFrame_OpenToQuestDetails = function(id)
            calls[#calls + 1] = id
        end,
    })
    local place, stage = Navigation.questPlace(platform, 791, { map = 1411, x = 1, y = 1 })
    equal(stage, "active")
    equal(place.x, work.x)
    local printLine = addon.Widgets.printLine
    addon.Widgets.printLine = function(text)
        lines[#lines + 1] = text
    end
    for _, id in ipairs({ 1, 8367, 3 }) do
        Navigation.openQuestPlace(platform, id, { map = 1418, x = 1, y = 1 })
    end
    addon.Widgets.printLine = printLine
    equal(#calls, 3)
    equal(lines[1], L.questHowItem:format("Frost Oil: 0/1"))
    equal(lines[2], L.questHow[8367])
    equal(lines[3], L.questHowJournal)
    -- Whoever takes back an unknown or unmoved quest.
    equal(Places.finish(791), Places.start(791))
    equal(Places.start(3), nil)
end)

test("event quests lead to the giver, the work and the end in turn", function()
    local function place(stage)
        local platform = addon.Platform.new({
            C_QuestLog = {
                IsOnQuest = function()
                    return stage ~= nil
                end,
                ReadyForTurnIn = function()
                    return stage == "ready"
                end,
            },
        })
        for _, section in ipairs(addon.WorldEvents.sample(0)) do
            for _, part in ipairs(section.guide.sections) do
                for _, card in ipairs(part.blocks) do
                    if card.quest == 6983 then
                        return addon.WorldEvents.place(platform, card)
                    end
                end
            end
        end
    end
    equal(place().x, 35.4)
    equal(place("active").x, 37.3)
    equal(place("ready").map, 1454)
end)

test("the collection keeps what is for later and what was obtained", function()
    local states = select(4, character({ level = 13 }))
    equal(states.sleepingBag, "later")
    states = select(4, character({ level = 30, items = { [211527] = true }, done = { [98372] = true } }))
    equal(states.sleepingBag, "done")
    equal(states.torch, "done")
    -- Obtained stays obtained past the last useful level; missed goes away.
    equal(select(4, character({ level = 60, items = { [211527] = true } })).sleepingBag, "done")
    equal(select(4, character({ level = 60 })).sleepingBag, nil)
    -- A bag already carried, or no bigger than the worn ones, is no trophy.
    states = select(4, character({ level = 13, bags = { 18, 18, 18, 18 } }))
    equal(states.cortelloBag, nil)
    equal(states.postalBag, "later")
    equal(select(4, character({ level = 40, items = { [11324] = true } })).cortelloBag, nil)
end)

test("Home proposes the special quests comfortable at this level, one switch for all", function()
    local _, list = character({ level = 30 })
    local function advice(hidden)
        return Advice.list({
            platform = { api = {} },
            level = 30,
            snapshot = { extras = list },
            hidden = hidden or {},
        }, 4)
    end
    local rows = advice()
    equal(#rows, 2)
    equal(rows[1].section, "extras")
    equal(rows[1].page, "collection")
    equal(rows[1].item, rows[1].target.special.item)
    equal(addon.Art.adviceTile({ api = {} }, rows[1]), nil)
    for _, row in ipairs(rows) do
        assert(row.target.suited and row.meta and row.chip)
    end
    for _, row in ipairs(advice({ extras = true })) do
        assert(row.section ~= "extras")
    end
end)
