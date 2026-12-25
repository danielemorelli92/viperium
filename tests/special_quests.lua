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
            return has(state.items, id) and 1 or 0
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
    -- The disguise ends at Orgrimmar or at Booty Bay.
    equal(character({ level = 50, done = { [96377] = true } }).disguise, nil)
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
