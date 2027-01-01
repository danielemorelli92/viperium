-- Professioni › Specializzazione: the data, whom each path suits, and the steps
-- with what the character has already done.
local addon, World, equal, test = ...
local Spec, Data, L = addon.Specializations, addon.SpecializationData, addon.L
local T = L.specialization

-- `state` can be changed while the test goes on.
local function character(classID, level, skills)
    local world = World.new()
    local player = world:player("Spec", 1)
    player.classID, player.level = classID, level
    local core = world:connect(player)
    world:step(4)
    local state = { done = {}, taken = {}, held = {}, spells = {}, recipes = {}, equipment = {} }
    local api = core.platform.api
    api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return state.done[id] == true
        end,
        IsOnQuest = function(id)
            return state.taken[id] ~= nil
        end,
        ReadyForTurnIn = function(id)
            return state.taken[id] == "ready"
        end,
    }
    api.C_Item = setmetatable({
        GetItemCount = function(id)
            return state.held[id] or 0
        end,
    }, { __index = api.C_Item })
    api.Enum = setmetatable({ SpellBookSpellBank = { Player = 0 } }, { __index = api.Enum })
    api.C_SpellBook = {
        IsSpellKnown = function(id)
            return state.spells[id] == true
        end,
    }
    core.profiles.localProfile = function()
        return { professions = { values = skills }, equipment = state.equipment }
    end
    core.recipes.learning = function(_, recipe)
        return state.recipes[recipe.spell] == true
    end
    core.roster.members[core.character].level = level
    core.roster.members[core.character].classID = classID
    return core, state
end

local function skill(id, rank)
    return { id = id, name = "Fixture", rank = rank, maximum = 300 }
end

local function step(guide, text)
    for index, row in ipairs(guide.steps) do
        if row.title:find(text, 1, true) then
            return row, index
        end
    end
end

test("specializations: every path is whole and every place is known", function()
    local seen = {}
    for profession, keys in pairs(Data.order) do
        for _, key in ipairs(keys) do
            local path = assert(Data.paths[key], key)
            seen[key] = true
            equal(path.profession, profession)
            assert(T.paths[key] and T.suits[key], "no words for " .. key)
            assert(#path > 0 and #path.products > 0)
            assert(path.special or addon.Profile.professionSpecializations[path.spell] == profession, key)
            for _, group in ipairs({ path, path.plans or {} }) do
                for _, quest in ipairs(group) do
                    for _, id in ipairs(quest.ids) do
                        local start = addon.QuestPlaces.start(id)
                        assert(start and start.map, "no giver of " .. id)
                    end
                    for _, need in ipairs(quest.needs or {}) do
                        assert(need.craft or need.spots or T.kinds[need.kind], need.name)
                        for id in (need.craft and need.craft.materials or ""):gmatch("(%d+)x") do
                            assert(Data.materials[tonumber(id)], "no name of " .. id)
                        end
                        if need.spots then
                            local zones = addon.ItemSources.places({ spots = need.spots })
                            equal(#zones, 1)
                        end
                    end
                end
            end
        end
    end
    for key in pairs(Data.paths) do
        assert(seen[key], key .. " has no card")
    end
    for profession, rules in pairs(Data.advice) do
        for _, rule in ipairs(rules) do
            -- A rule without a path: nothing of the profession is for them.
            if rule.path then
                equal(Data.paths[rule.path].profession, profession)
                assert(T.reasons[rule.reason], rule.reason)
            end
        end
    end
end)

test("specializations: each class gets one path and a reason, whatever it plays", function()
    local play = Spec.play
    for _, class in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        local core = character(class, 50, { skill(164, 250), skill(165, 250), skill(202, 250) })
        for _, way in ipairs({ "TANK", "HEALER", "caster", "physical", "unknown" }) do
            Spec.play = function()
                return way
            end
            for _, profession in ipairs({ 164, 165, 202 }) do
                local key, reason = Spec.advised(core, profession)
                equal(Data.paths[key].profession, profession)
                assert(T.reasons[reason])
            end
            if class == 1 then
                equal(Spec.advised(core, 164), way == "TANK" and "armorsmith" or "weaponsmith")
            elseif class == 7 and (way == "HEALER" or way == "caster") then
                equal(select(2, Spec.advised(core, 164)), "guild")
            elseif class == 7 then
                equal(Spec.advised(core, 164), "weaponsmith")
            elseif class == 8 then
                equal(select(2, Spec.advised(core, 165)), "guild")
            end
        end
        equal(Spec.advised(core, 171), nil)
    end
    Spec.play = play
end)

test("specializations: the steps follow the journal and the bags", function()
    local core, state = character(1, 46, { skill(164, 232) })
    local guide = Spec.read(core, "weaponsmith")
    equal(guide.state, "open")
    equal(guide.next.note, L.dungeonQuestStates.offer)
    equal(guide.next.actions[1][1], "quest")
    -- Without the word to Krathok Moltenfist the quest does not appear.
    assert(guide.next.meta:find("I wish to become a weaponsmith", 1, true), guide.next.meta)
    -- A recipe without a pattern names who teaches it.
    local mace = step(guide, "Big Black Mace")
    equal(mace.actions[1][1], "place")
    state.taken[5302], state.held = "active", { [3853] = 9, [3855] = 1 }
    guide = Spec.read(core, "weaponsmith")
    equal(guide.state, "started")
    assert(not guide.steps[3].meta)
    equal(step(guide, "Moonsteel Broadsword").state, "done")
    local axe = step(guide, "Massive Iron Axe")
    equal(guide.next, axe)
    equal(axe.note, L.guideRank:format(1, 4))
    -- Three more: 14 Iron Bar each.
    assert(axe.meta:find("42 Iron Bar", 1, true), axe.meta)
    equal(axe.actions[1][1], "place")
    Spec.setMakes(core, false)
    equal(step(Spec.read(core, "weaponsmith"), "Massive Iron Axe").actions[1][1], "order")
    Spec.setMakes(core, true)
    state.taken[5302], state.held = "ready", { [3853] = 4, [3855] = 4, [7941] = 2, [7945] = 2 }
    guide = Spec.read(core, "weaponsmith")
    equal(guide.next.title, L.itemStepHandIn:format("The Way of the Weaponsmith"))
    equal(guide.done, guide.total - 1)
end)

test("specializations: Armorsmith teaches its plans only to who makes the pieces", function()
    local core, state = character(1, 46, { skill(164, 245) })
    local guide = Spec.read(core, "armorsmith")
    assert(step(guide, "The Old Ways"))
    assert(step(guide, "The Art of the Armorsmith"), "the last quest is always named")
    Spec.setMakes(core, false)
    assert(not step(Spec.read(core, "armorsmith"), "The Old Ways"))
    Spec.setMakes(core, true)
    state.recipes = { [9980] = true, [9979] = true, [9972] = true }
    guide = Spec.read(core, "armorsmith")
    assert(not step(guide, "The Old Ways"))
    equal(step(guide, "Ornate Mithril Helm").actions[1][1], "craft")
end)

test("specializations: learned, closed, lost, and the mastery after Weaponsmith", function()
    local core, state = character(4, 55, { skill(164, 260) })
    equal(Spec.first(core, { 164 }), "weaponsmith")
    equal(Spec.read(core, "swordsmith").next.actions[1][2], "weaponsmith")
    state.done[5302], state.spells[9787] = true, true
    equal(Spec.state(core, "weaponsmith"), "learned")
    equal(select(2, Spec.state(core, "armorsmith")), "weaponsmith")
    -- Nothing in the hand: the class decides, and it is the page to open, also for
    -- who had pressed the card of what is learned or closed by now.
    for _, key in ipairs({ "swordsmith", "weaponsmith", "armorsmith" }) do
        Spec.choose(core, key)
        equal(Spec.first(core, { 164 }), "swordsmith")
    end
    Spec.choose(core, "axesmith")
    equal(Spec.first(core, { 164 }), "axesmith")
    Spec.choose(core, "swordsmith")
    state.spells[17040] = true
    equal(Spec.state(core, "hammersmith"), "learned")
    equal(Spec.state(core, "swordsmith"), "closed")
    equal(Spec.state(core, "weaponsmith"), "learned")
    -- The quest without the spell: with the rank it counts, below it does not.
    state.spells = {}
    equal(Spec.state(core, "weaponsmith"), "learned")
    local low, other = character(4, 55, { skill(165, 90) })
    other.done[5146] = true
    equal(Spec.state(low, "elemental"), "lost")
    -- In Forever it comes back the same: only the rank is to do.
    local again = Spec.read(low, "elemental")
    equal(again.text, T.fixed)
    equal(again.next.actions[1][1], "leveling")
    other.spells[10660] = true
    equal(Spec.state(low, "elemental"), "closed")
    equal(#Spec.read(low, "elemental").steps, 0)
    equal(addon.Guides.of(low):read("specialization:elemental"), nil)
    -- Engineering has its book.
    local tools, used = character(8, 40, { skill(202, 90) })
    used.done[3639] = true
    local book = Spec.read(tools, "goblin").steps
    equal(book[#book].actions[1][2].map, 1446)
    -- A warrior of the axes for the masters of a path never taken.
    local armor, steel = character(1, 55, { skill(164, 260) })
    steel.spells[9788] = true
    equal(Spec.state(armor, "axesmith"), "closed")
    -- The word to Krathok Moltenfist first, then the quest never done.
    local way = Spec.read(armor, "axesmith")
    equal(way.steps[3].actions[1][2].map, Data.smith.map)
    assert(step(way, "Snakestone of the Shadow Huntress"))
    local change = Spec.read(armor, "weaponsmith").steps
    equal(change[#change].actions[1][2].map, Data.smith.map)
end)

test("specializations: two versions of a quest count as one, and the guide can be followed", function()
    local core, state = character(8, 40, { skill(202, 210) })
    state.done[3635] = true
    local guide = Spec.read(core, "gnomish")
    equal(guide.state, "started")
    equal(guide.steps[3].state, "done")
    local read = addon.Guides.of(core):read("specialization:gnomish")
    equal(read.target.id, 202)
    equal(read.target.specialization, "gnomish")
    equal(read.next, guide.next.title)
    equal(addon.Guides.of(core):read("specialization:tribal"), nil)
    equal(addon.Guides.of(core):read("specialization:nothing"), nil)
end)

test("specializations: Cerca opens the chapter by its word and a path by its name", function()
    local core = character(1, 50, { skill(164, 250), skill(171, 250) })
    local index = addon.SearchIndex.new(core)
    local pages = { { key = "rewardRecipeMaterials", name = L.navigationTabs.rewardRecipeMaterials } }
    local chapter = index:find("specializzazione", pages).pages
    equal(#chapter, 1)
    equal(chapter[1].target.id, 164)
    equal(index:find("master sw", pages).pages[1].target.specialization, "swordsmith")
end)
