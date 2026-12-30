local addon, World, equal, test = ...

test("training keeps exact trainer prices and spell ranks private to the local character", function()
    local world = World.new()
    local player, guildmate = world:player("Mage", 1), world:player("Guildmate", 2)
    player.level = 18
    local core, other = world:connect(player), world:connect(guildmate)
    local api, private = core.platform.api, core.private
    local partial, rankTwo, trainerType = false, false, 0
    local money = 82047
    api.GetMoney = function()
        return money
    end
    api.UnitLevel = function()
        return player.level
    end
    api.Enum.SpellBookSpellBank, api.Enum.SpellBookItemType = { Player = 0 }, { Spell = 1 }
    api.C_SpellBook = {
        GetNumSpellBookSkillLines = function()
            return 1
        end,
        GetSpellBookSkillLineInfo = function()
            return { itemIndexOffset = 0, numSpellBookItems = rankTwo and 2 or 1 }
        end,
        GetSpellBookItemInfo = function(index, bank)
            equal(bank, 0)
            if not partial then
                return { spellID = index + 10, itemType = 1, name = "Fireball", subName = "Rank " .. index }
            end
        end,
    }
    api.Enum.TrainerType = { General = 0, Tradeskills = 2 }
    api.C_Trainer = {
        GetTrainerType = function()
            return trainerType
        end,
    }
    api.GetNumTrainerServices = function()
        return 6
    end
    local rows = {
        { "Fireball", "used", 15, 1, "Rank 1", 0 },
        { "Fireball", "available", 15, 6, "(Rank 2)", 1000 },
        { "Blink", "unavailable", 16, 20, "", 8800 },
        { "New Spell", "unavailable", 18, 12, "", 2400 },
        { "Free Spell", "available", 19, 10, "", 0 },
        { "Alchemy Recipe", "available", 20, 1, "", 200, true },
    }
    api.GetTrainerServiceInfo = function(index)
        return unpack(rows[index], 1, 5)
    end
    api.GetTrainerServiceCost = function(index)
        return rows[index][6], rows[index][7]
    end
    private:enter()
    private:trainer(true)
    world:step(1)
    private:tick()
    local progress = assert(private:progression(player.guid))
    equal(progress.money.value, 82047)
    equal(#progress.spells.value, 1)
    local training = addon.TrainingReader
    local missing, total, unpriced = training.missing(progress.trainer.value, progress.spells.value)
    equal(#missing, 3)
    equal(total, 1000)
    equal(unpriced, false)
    equal(missing[2].blocked, true)
    equal(other.private:progression(player.guid), nil)
    equal(private:progression(guildmate.guid), nil)
    local public = core.profiles:memberProfile(player.guid)
    equal(public and public.progression, nil)

    trainerType, money, rankTwo, partial = 2, 81047, true, true
    local stamp = progress.trainer.observedAt
    private:dirty("money")
    private:dirty("spells")
    private:dirty("trainer")
    world:step(1)
    private:tick()
    progress = private:progression(player.guid)
    equal(progress.money.value, 81047)
    equal(#progress.spells.value, 1)
    equal(progress.trainer.observedAt, stamp)
    partial = false
    private:dirty("spells")
    world:step(1)
    private:tick()
    progress = private:progression(player.guid)
    missing, total = training.missing(progress.trainer.value, progress.spells.value)
    equal(#missing, 2)
    equal(total, 0)
end)

test("the public training baseline uses spell IDs and the highest learned rank", function()
    local reader = addon.TrainingReader
    local candidates, total = reader.estimate(8, 18, { { id = 9999, base = 145 } })
    assert(total > 1800)
    local fireball
    for _, row in ipairs(candidates) do
        assert(row.minimum <= 18)
        if row.name == "Fireball" then
            assert(not fireball)
            fireball = row
        end
    end
    equal(fireball.spell, 3140)
    equal(fireball.cost, 1800)
    equal(fireball.rankNumber, 4)
    equal(reader.estimate(8, 18, nil), nil)
    for _, class in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        local rows = assert(reader.estimate(class, 60, {}))
        assert(#rows >= 85)
    end
end)

test(
    "reputation is stored locally with faction thresholds and refreshed through collapsed headers",
    function()
        local world = World.new()
        local player = world:player("Trader", 1)
        local core = world:connect(player)
        local api, standing, collapsed = core.platform.api, 2000, false
        api.UnitFactionGroup = function()
            return "Horde"
        end
        local function row(id, name, rank, low, high, current)
            return {
                factionID = id,
                name = name,
                reaction = rank,
                currentReactionThreshold = low,
                nextReactionThreshold = high,
                currentStanding = current,
            }
        end
        api.C_Reputation = {
            GetNumFactions = function()
                return collapsed and 0 or 1
            end,
            GetFactionDataByIndex = function()
                return row(76, "Orgrimmar", 5, 3000, 9000, 3800)
            end,
            GetFactionDataByID = function(id)
                if id == 2587 then
                    local friendly = standing >= 3000
                    return row(
                        id,
                        "Durotar Supply and Logistics",
                        friendly and 5 or 4,
                        friendly and 3000 or 0,
                        friendly and 9000 or 3000,
                        standing
                    )
                end
            end,
        }
        local record = assert(core.private:record())
        core.private:observeProgression(record, "reputation", 100)
        local first = core.private:progression(player.guid).reputation.value
        equal(first[2587].standing, 2000)
        equal(first[2587].high, 3000)
        equal(first[76].standing, 3800)
        standing, collapsed = 3200, true
        core.private:observeProgression(record, "reputation", 200)
        local nextRead = core.private:progression(player.guid).reputation.value
        equal(nextRead[2587].low, 3000)
        equal(nextRead[2587].high, 9000)
        equal(nextRead[76].observedAt, 100)
        local profile = core.profiles:localProfile(player.guid)
        equal(profile and profile.reputation, nil)
    end
)

test("a profession trainer's prices are kept for the guided recipes only", function()
    local world = World.new()
    local core = world:connect(world:player("Tanner", 1))
    local api, private = core.platform.api, core.private
    local kind = 2
    api.Enum.TrainerType = { General = 0, Tradeskills = 2 }
    api.C_Trainer = {
        GetTrainerType = function()
            return kind
        end,
    }
    local rows = {
        { "Nightscape Pants", 4500 },
        { "Swift Boots", 900 },
        { "Kit pesante", 700 },
        { "Dark Leather Pants", 0 },
    }
    api.C_Spell = {
        GetSpellName = function(id)
            return id == 3780 and "Kit pesante" or nil
        end,
    }
    api.GetNumTrainerServices = function()
        return #rows
    end
    api.GetTrainerServiceInfo = function(index)
        return rows[index][1], "available"
    end
    api.GetTrainerServiceCost = function(index)
        return rows[index][2]
    end
    local function visit()
        private:trainer(true)
        world:step(1)
        private:tick()
        private:trainer(false)
    end
    private:enter()
    equal(private:recipeCost(10548), nil)
    kind = 0
    visit()
    equal(private:recipeCost(10548), nil)
    kind = 2
    visit()
    equal(private:recipeCost(10548), 4500)
    -- Matched by the client's own name; a free or unknown price stays unknown.
    equal(private:recipeCost(3780), 700)
    equal(private:recipeCost(7135), nil)
    -- The window's lines: the price only once seen.
    local view = setmetatable({ core = core, farmLearnTrainer = { npc = "Hahrana Ironhide", map = 1444 } }, {
        __index = addon.RewardRecipeMaterialsView,
    })
    local route = { recipe = { id = 10548, source = "trainer" }, preview = { map = 1444 } }
    local labels = addon.L.guidamiFacts
    local function value(facts, label)
        for _, fact in ipairs(facts) do
            if fact[1] == label then
                return fact[2]
            end
        end
    end
    local facts = view:recipeFacts(route)
    equal(value(facts, labels.trainer), "Hahrana Ironhide")
    equal(value(facts, labels.cost), core.prices:money(4500))
    -- Never seen in game: about the published price; unknown: no line.
    route.recipe.id = 7135
    facts = view:recipeFacts(route)
    equal(value(facts, labels.cost), core.prices:money(400))
    route.recipe.id = 999999
    equal(value(view:recipeFacts(route), labels.cost), nil)
    view.farmLearnTrainer = nil
    route.recipe = { id = 19049, source = "vendor", pattern = 15725, npc = "Werg Thickblade" }
    facts = view:recipeFacts(route)
    equal(value(facts, labels.vendor), "Werg Thickblade")
end)

test("every merchant of a recipe has an exact place for Guidami", function()
    local advice = addon.ProfessionAdvice
    local count = 0
    local function check(npc, map)
        local spot = advice.located({ npc = npc, map = map })
        assert(spot.x and spot.y, npc .. " has no place")
        equal(spot.map, map)
        count = count + 1
    end
    for _, row in ipairs(addon.RewardRecipeMaterials.leatherworkingPatterns()) do
        if row.place then
            check(row.place.npc, row.place.map)
        end
    end
    for _, rows in pairs(addon.RecipeOffersData.patterns) do
        for _, row in ipairs(rows) do
            check(row[8], row[9])
        end
    end
    for _, row in ipairs(addon.ProfessionRoutes.patterns()) do
        if row.place and row.place.map and not row.place.x then
            check(row.place.npc, row.place.map)
        end
    end
    assert(count > 30)
    -- A place already exact, a namesake elsewhere and somebody unknown stay.
    local own = { npc = "Werg Thickblade", map = 1420, x = 1, y = 2 }
    equal(advice.located(own), own)
    equal(advice.located({ npc = "Werg Thickblade", map = 1454 }).x, nil)
    equal(advice.located({ npc = "Nobody", map = 1454 }).x, nil)
end)

test("Guidami leads to the merchant of the recipe the guide asks for", function()
    local core = World.new()
    core = core:connect(core:player("Tanner", 1))
    local skill = { id = 165, name = "Conciatura", rank = 239, maximum = 300 }
    local route = addon.RewardRecipeMaterials.leatherworkingRoute(skill, "Horde")
    equal(route.recipe.npc, "Werg Thickblade")
    local view = setmetatable({ core = core, recipes = {}, capture = { recipes = {} } }, {
        __index = addon.RewardRecipeMaterialsView,
    })
    view:recipeReadStep(skill, route, { status = "gated" }, "Wicked Leather Gauntlets")
    local place = view.farmLearnTrainer
    equal(place.npc, "Werg Thickblade")
    equal(place.map, 1420)
    equal(place.x, 83.2)
    equal(place.y, 69.8)
end)

test("a rank without a trainer names its manual or its quest", function()
    local core = World.new()
    core = core:connect(core:player("Cook", 1))
    local view = setmetatable({ core = core }, { __index = addon.RewardRecipeMaterialsView })
    local words, labels = addon.L.professionGuide, addon.L.guidamiFacts
    local facts = view:rankSource({ item = 16072, title = "Expert Cookbook", npc = "Wulan" })
    equal(facts[1][1], words.book)
    equal(facts[2][1], labels.vendor)
    equal(facts[2][2], "Wulan")
    facts = view:rankSource({ quest = 6610, title = "Clamlette Surprise", npc = "Dirge Quikcleave" })
    equal(facts[1][1], words.quest)
    equal(facts[1][2], "Clamlette Surprise")
    equal(facts[2][2], "Dirge Quikcleave")
end)

test("a step without facts of its own takes those of the page", function()
    local words = addon.L.professionGuide
    local view = {
        stepFacts = {
            list = {
                { words.before, "apri", detail = "la finestra" },
                { title = "Intanto" },
                { words.nextRank, "dal livello 10" },
                "Una frase",
            },
        },
    }
    local facts = addon.RewardRecipeMaterialsView.pageFacts(view)
    equal(#facts, 2)
    equal(facts[1][2], "apri · la finestra")
    equal(facts[2], "Una frase")
end)

test("the page opens the profession only when the step needs it", function()
    local world = World.new()
    local core = world:connect(world:player("Cook", 1))
    core.platform.api.C_TradeSkillUI = { OpenTradeSkill = function() end }
    local view = setmetatable({ core = core }, { __index = addon.RewardRecipeMaterialsView })
    function view.ownSkill(_, id)
        return { id = id, name = "Cucina" }
    end
    local shown, text
    local button = {
        label = {
            GetText = function() end,
            SetText = function(_, value)
                text = value
            end,
        },
        SetShown = function(_, value)
            shown = value
        end,
    }
    view:presentOpener(button, { skill = 185, openProfession = true })
    equal(shown, true)
    equal(text, addon.L.professionOpen:format("Cucina"))
    view:presentOpener(button, { skill = 185 })
    equal(shown, false)
    view:presentOpener(button, nil)
    equal(shown, false)
    core.platform.api.C_TradeSkillUI = nil
    view:presentOpener(button, { skill = 185, openProfession = true })
    equal(shown, false)
end)

test("Guidami points out the next rank the trainer at hand teaches", function()
    local world = World.new()
    local core = world:connect(world:player("Tanner", 1))
    local api, private = core.platform.api, core.private
    local labels, L = addon.L.guidamiFacts, addon.L
    api.Enum.TrainerType = { General = 0, Tradeskills = 2 }
    api.C_Trainer = {
        GetTrainerType = function()
            return 2
        end,
    }
    local state = "available"
    api.GetNumTrainerServices = function()
        return 1
    end
    api.GetTrainerServiceInfo = function()
        return "Artisan Leatherworking", state
    end
    api.GetTrainerServiceCost = function()
        return 45000
    end
    local view = setmetatable({ core = core, faction = "Horde", level = 50 }, {
        __index = addon.RewardRecipeMaterialsView,
    })
    local skill = { id = 165, rank = 205, maximum = 225 }
    local hahrana = { npc = "Hahrana Ironhide" }
    private:enter()
    -- Before the visit: the recipe's trainer also teaches the rank.
    local function price(copper, seen)
        local text = core.prices:money(copper)
        return labels.rankCost:format(300, seen and text or L.learningListed:format(text))
    end
    equal(view:rankOffer(skill, hahrana), price(50000))
    equal(view:rankOffer(skill, { npc = "Karolek" }), nil)
    equal(view:rankOffer(skill, nil), nil)
    view.level = 34
    equal(view:rankOffer(skill, hahrana), nil)
    view.level, skill.rank = 50, 199
    equal(view:rankOffer(skill, hahrana), nil)
    skill.rank = 205
    -- At the open window: any step shows it, with the real price.
    private:trainer(true)
    world:step(1)
    equal(private:tick(), true)
    equal(view:rankOffer(skill, nil), price(45000, true))
    private:dirty("trainer")
    world:step(1)
    equal(not private:tick(), true)
    skill.maximum = 300
    equal(view:rankOffer(skill, nil), nil)
    skill.maximum = 225
    state = "unavailable"
    private:dirty("trainer")
    world:step(1)
    private:tick()
    equal(view:rankOffer(skill, nil), nil)
    private:trainer(false)
    equal(private:tick(), true)
    -- The price seen stays for the next visits.
    equal(view:rankOffer(skill, hahrana), price(45000, true))
end)
