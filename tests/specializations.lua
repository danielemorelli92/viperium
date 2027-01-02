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
        if not state.unread then
            return state.recipes[recipe.spell] == true
        end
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
    equal(#Spec.options(core, 164), 2)
    state.done[5302], state.spells[9787] = true, true
    equal(Spec.state(core, "weaponsmith"), "learned")
    equal(select(2, Spec.state(core, "armorsmith")), "weaponsmith")
    -- Nothing in the hand: the class decides, and there is a mastery to choose.
    equal(Spec.first(core, { 164 }), "swordsmith")
    equal(Spec.followed(core, 164), nil)
    equal(table.concat(Spec.options(core, 164), " "), "swordsmith hammersmith axesmith")
    equal(#Spec.options(core, 164, true), 4)
    Spec.follow(core, "axesmith")
    equal(Spec.first(core, { 164 }), "axesmith")
    Spec.follow(core, "swordsmith")
    equal(Spec.followed(core, 164), "swordsmith")
    state.spells[17040] = true
    -- What is learned in the game wins over an older choice.
    equal(Spec.followed(core, 164), "hammersmith")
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

test("specializations: shown from the rank of the game on, and only where there is one", function()
    local low = character(11, 57, { skill(165, 224), skill(393, 300) })
    equal(#Spec.options(low, 165), 0)
    equal(Spec.first(low, { 165 }), nil)
    equal(Spec.any(low, { 165, 393 }), false)
    equal(#addon.SearchIndex.new(low):find("specializzazione", {}).pages, 0)
    local high = character(11, 57, { skill(165, 225) })
    equal(#Spec.options(high, 165), 3)
    local any, special = Spec.any(high, { 165, 393 })
    assert(any and not special)
    -- A special quest alone names the chapter.
    local miner = character(1, 57, { skill(186, 250), skill(171, 300) })
    any, special = Spec.any(miner, { 186 })
    assert(any and special)
    equal(Spec.any(miner, { 171 }), false)
end)

test("specializations: who has one in the game may look at another, and go back", function()
    local core, state = character(1, 55, { skill(164, 240) })
    Spec.follow(core, "weaponsmith")
    equal(Spec.followed(core, 164), "weaponsmith")
    -- Another one taken in the game since.
    state.spells[9788] = true
    equal(Spec.followed(core, 164), "armorsmith")
    Spec.follow(core, "weaponsmith")
    equal(Spec.followed(core, 164), "weaponsmith")
    -- Nobody is sent to give up a profession by Guidami.
    equal(Spec.task(core, 164), nil)
    Spec.follow(core, "armorsmith")
    equal(Spec.followed(core, 164), "armorsmith")
    equal(Spec.task(core, 164), nil)
end)

test("specializations: Guidami puts the chosen one first, and waits for the rank", function()
    local skills = { skill(164, 205) }
    local core, state = character(1, 46, skills)
    equal(Spec.task(core, 164), nil)
    Spec.follow(core, "weaponsmith")
    local _, now, index = Spec.task(core, 164)
    equal(now.lead.id, 5302)
    equal(index, 3)
    -- Taken: what it wants one by one, what can be done before what cannot.
    state.taken[5302] = "active"
    _, now = Spec.task(core, 164)
    equal(now.item, 3853)
    equal(now.need.need, 4)
    state.held = { [3853] = 4, [3855] = 4 }
    -- 210 and 230 for the other two: the ranks go on until then.
    equal(Spec.task(core, 164), nil)
    skills[1].rank = 210
    _, now = Spec.task(core, 164)
    equal(now.item, 7941)
    state.held[7941] = 2
    equal(Spec.task(core, 164), nil)
    skills[1].rank = 230
    _, now = Spec.task(core, 164)
    equal(now.item, 7945)
    state.held[7945] = 2
    state.taken[5302] = "ready"
    _, now = Spec.task(core, 164)
    equal(now.lead.stage, "ready")
    state.taken[5302], state.done[5302] = nil, true
    equal(Spec.task(core, 164), nil)
    -- Below the level of the quest too.
    local young = character(1, 39, { skill(164, 230) })
    Spec.follow(young, "weaponsmith")
    equal(Spec.task(young, 164), nil)
end)

test("specializations: a piece that waits for its rank leaves the turn to the next one", function()
    local core, state = character(1, 46, { skill(164, 215) })
    Spec.follow(core, "armorsmith")
    for _, id in ipairs({ 2756, 2757, 2760, 2761, 2762, 2763, 2764 }) do
        state.done[id] = true
    end
    state.taken[2771] = "active"
    local guide, now, index = Spec.task(core, 164)
    local first
    for at, row in ipairs(guide.steps) do
        first = first or row.state ~= "done" and at or nil
    end
    assert(guide.steps[first].blocked and first < index and now.need)
    -- The page and Panoramica say what Guidami says.
    local read = Spec.read(core, "armorsmith")
    equal(read.at, index)
    equal(read.next.title, now.title)
    -- Once it is had nothing can be done: the first one missing, and the ranks go on.
    state.held[now.item] = now.need.need
    read = Spec.read(core, "armorsmith")
    equal(read.at, nil)
    equal(read.next.title, guide.steps[first].title)
    equal(Spec.task(core, 164), nil)
end)

test("specializations: the step of Guidami is the one of the page", function()
    local core, state = character(8, 46, { skill(165, 240) })
    local row = { id = 165, name = "Fixture", rank = 240, maximum = 300 }
    local view = setmetatable(
        { core = core, requestRouteItem = function() end },
        { __index = addon.RewardRecipeMaterialsView }
    )
    Spec.follow(core, "elemental")
    local ranks = { title = "ranks" }
    view:chooseGuided(ranks, row)
    equal(view.guidamiState.special, "elemental")
    equal(view.guidamiState.map.quest, 5146)
    equal(view.guidamiState.kind, T.guidami:format(3, 8))
    state.taken[5146] = "active"
    equal(view:renewSpecialization(), false)
    view.specializationDue = true
    equal(view:renewSpecialization(), true)
    local now = view.guidamiState
    equal(now.item, 7077)
    equal(now.goal.need, 2)
    assert(now.map.spots and now.map.x > 1 and now.map.map)
    equal(now.next.item, 7079)
    -- Learned: back to the ranks.
    state.spells[10658] = true
    local read = false
    view.refresh = function()
        read = true
    end
    view.specializationDue = true
    view:renewSpecialization()
    equal(view.guidamiState, ranks)
    assert(read)
end)

-- The window of Guidami for the first piece of Weaponsmith.
local function pieceWindow(state, core, row)
    local view = setmetatable(
        { core = core, requestRouteItem = function() end },
        { __index = addon.RewardRecipeMaterialsView }
    )
    state.taken[5302] = "active"
    Spec.follow(core, "weaponsmith")
    view:chooseGuided({ title = "ranks" }, row)
    return view.guidamiState
end

test("specializations: a piece to make, from recipes never read to the crafting", function()
    local row = skill(164, 232)
    local core, state = character(1, 46, { row })
    -- Never read: nobody knows whether the recipe is there.
    state.unread = true
    local now = pieceWindow(state, core, row)
    local read = L.farmReadProfession:format(addon.Widgets.display(L.professionNames[164]))
    equal(now.title, read)
    equal(now.openProfession, true)
    equal(#now.facts, 0)
    equal(now.map, nil)
    local sword = step(Spec.read(core, "weaponsmith"), "Moonsteel Broadsword")
    equal(sword.actions[1][1], "craft")
    assert(sword.meta:find(read, 1, true), sword.meta)
    -- To learn: who gives it and where, before all, and no coordinates.
    state.unread = nil
    now = pieceWindow(state, core, row)
    equal(now.facts[1][1], L.guidamiFacts.vendor)
    equal(now.facts[2][1], L.guidamiFacts.zone)
    equal(#now.facts, 2)
    equal(#now.lines, 0)
    assert(now.map.x)
    -- Already bought.
    state.held[12163] = 1
    now = pieceWindow(state, core, row)
    equal(now.facts[1], T.usePattern)
    equal(now.map, nil)
    -- Known: its materials, once.
    state.recipes[sword.craft.spell] = true
    now = pieceWindow(state, core, row)
    equal(now.action, "craft")
    equal(#now.facts, 0)
    assert(now.lines[1].need > 0)
end)

test("specializations: a material the character gathers opens where to farm", function()
    local smith = skill(164, 245)
    local core, state = character(1, 46, { smith, skill(186, 245) })
    local quests = { [2756] = true, [2757] = true, [2760] = true }
    state.done = quests
    local bars = step(Spec.read(core, "armorsmith"), "Mithril Bar")
    equal(bars.gather.skill, 186)
    equal(bars.actions[1][1], "gather")
    assert(bars.gather.map)
    -- With its quest in the journal the window of Guidami says the zone first.
    state.done[2761], state.taken[2762] = true, true
    Spec.follow(core, "armorsmith")
    core.platform.api.C_Map = {
        GetMapInfo = function(map)
            return { name = "Zone " .. map }
        end,
    }
    local view = setmetatable({ core = core }, { __index = addon.RewardRecipeMaterialsView })
    local window = view:specializationState({ id = 164, name = "Forgiatura", rank = 245, maximum = 300 })
    equal(window.action, "gather")
    equal(window.facts[1][1], L.guidamiFacts.zone)
    equal(window.facts[1][2], "Zone " .. bars.gather.map)
    -- Without Mining it is bought.
    core, state = character(1, 46, { smith })
    state.done = quests
    bars = step(Spec.read(core, "armorsmith"), "Mithril Bar")
    equal(bars.gather, nil)
    equal(#bars.actions, 0)
end)

test("specializations: the ranks say what comes first, and a pair goes back to them", function()
    local smith = skill(164, 232)
    local core, state = character(1, 46, { smith })
    local view = setmetatable({
        core = core,
        farmingEnabled = true,
        selectedSkill = 164,
        requestRouteItem = function() end,
    }, { __index = addon.RewardRecipeMaterialsView })
    view:chooseGuided({ title = "ranks" }, smith)
    equal(view:guidedSpecial(), nil)
    Spec.follow(core, "weaponsmith")
    view:chooseGuided({ title = "ranks" }, smith)
    equal(view:guidedSpecial(), Spec.name(Data.paths.weaponsmith))
    view.selectedSkill = 186
    equal(view:guidedSpecial(), nil)
    -- At 300 and with the specialization, the page goes on with Mining.
    state.done[5302], state.spells[9787] = true, true
    view.guided, view.chapter = 164, 2
    equal(view:joinedSkill({ skill(164, 300), skill(186, 40) }, 164), 186)
    equal(view.chapter, nil)
end)

test("specializations: the masteries name their Dungeon", function()
    local core = character(1, 55, { skill(164, 260) })
    local rows = Spec.costs(core, Spec.read(core, "axesmith"))
    equal(rows[#rows][1], T.costs.dungeon)
    equal(rows[#rows][2], addon.DungeonCatalogue.name(core.platform, "lowerBlackrockSpire"))
end)

test("specializations: the rank reached is told once, and the chapter blinks until it is opened", function()
    local Notice, skills = addon.SpecializationNotice, { skill(165, 224), skill(186, 300) }
    local core, state = character(11, 57, skills)
    local told = {}
    core.verified = function()
        return state.out == nil
    end
    core.notify = function(_, key, _, subject, _, page, entity)
        told[#told + 1] = { key, subject, page, entity }
    end
    Notice.check(core)
    equal(#told, 0)
    equal(Notice.fresh(core, { 165 }), false)
    skills[1].rank = 225
    -- Out of the guild nothing is shown, and nothing is used up.
    state.out = true
    Notice.check(core)
    state.out = nil
    equal(#told, 0)
    Notice.check(core)
    Notice.check(core)
    equal(#told, 1)
    equal(
        table.concat(told[1], " "),
        "noticeSpecialization " .. L.professionNames[165] .. " rewardRecipeMaterials 165"
    )
    equal(addon.Notifications.page("noticeSpecialization", told[1][3]), "rewardRecipeMaterials")
    equal(Notice.fresh(core, { 165, 393 }), true)
    Notice.opened(core, { 165, 393 })
    equal(Notice.fresh(core, { 165 }), false)
    -- Opened before it was told, chosen here or taken in the game: silence.
    for _, know in ipairs({
        function(other)
            Notice.opened(other, { 165 })
        end,
        function(other)
            Spec.follow(other, "tribal")
        end,
        function(_, other)
            other.spells[10660] = true
        end,
    }) do
        local quiet, more = character(11, 57, { skill(165, 240) })
        quiet.verified, quiet.notify = core.verified, core.notify
        know(quiet, more)
        Notice.check(quiet)
        equal(#told, 1)
        equal(Notice.fresh(quiet, { 165 }), false)
    end
end)

test("specializations: Cerca opens the chapter by its word and a path by its name", function()
    local core = character(1, 50, { skill(164, 250), skill(171, 250) })
    local index = addon.SearchIndex.new(core)
    local pages = { { key = "rewardRecipeMaterials", name = L.navigationTabs.rewardRecipeMaterials } }
    local chapter = index:find("specializzazione", pages).pages
    equal(#chapter, 1)
    equal(chapter[1].target.id, 164)
    equal(chapter[1].target.specialization, true)
    equal(index:find("master sw", pages).pages[1].target.specialization, "swordsmith")
end)
