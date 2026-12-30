local addon, _, equal, test = ...
local Routes, Materials = addon.ProfessionRoutes, addon.RewardRecipeMaterials
local crafts = { 171, 164, 333, 202, 197 }

local function skill(id, rank, maximum)
    return { id = id, name = "Fixture", rank = rank, maximum = maximum or 300 }
end

test("every crafting route covers each rank from 1 to 299 with complete steps", function()
    for _, id in ipairs(crafts) do
        local previous
        for rank = 1, 299 do
            local step = assert(Routes.step(skill(id, rank), "Horde"), id .. ":" .. rank)
            assert(rank >= step.minimum and rank < step.target)
            assert(step.finish == step.target)
            if step.disenchant then
                assert(id == 333 and not step.recipe)
            else
                assert(addon.Profile.id(step.recipe.id) and #step.recipe.name > 0)
                assert(#step.materials >= 1 and #step.materials <= 6)
                for _, material in ipairs(step.materials) do
                    assert(addon.Profile.id(material[1]) and addon.isInteger(material[2], 1, 100))
                end
                -- A step is learned somewhere the player can be sent to.
                local place = Routes.learnAt(step, 1454)
                assert(step.recipe.source == "known" or place and place.npc, step.recipe.name)
                assert(step.remaining >= 1 and step.remaining <= step.crafts)
            end
            if previous and previous.index ~= step.index then
                equal(step.index, previous.index + 1)
                equal(step.minimum, previous.target)
            end
            previous = step
        end
        equal(previous.index, previous.last)
        equal(previous.target, 300)
    end
end)

test("the documents of the professions have every rank that the comparisons read", function()
    local Offers, Slice = addon.RecipeOffers, addon.FarmLeatherworkingSlice
    for rank = 1, 299 do
        for _, maximum in ipairs({ 75, 150, 225, 300 }) do
            local route = rank <= maximum
                and Materials.leatherworkingRoute(skill(165, rank, maximum), "Horde")
            if route then
                assert(route.target > rank and addon.isInteger(route.firstYellow, 1, 300), rank)
            end
        end
    end
    for _, maximum in ipairs({ 75, 150, 225 }) do
        local unlock = addon.ProfessionAdvice.rankRoute(165, maximum, "Horde")
        assert(unlock.level and unlock.minimum and unlock.target > maximum)
    end
    local patterns = {}
    for _, row in ipairs(Materials.leatherworkingPatterns()) do
        patterns[row.spell] = true
    end
    for spell in pairs(Slice.firstGray) do
        patterns[spell] = true
    end
    for _, rows in pairs(addon.RecipeOffersData.patterns) do
        for _, row in ipairs(rows) do
            patterns[row[2]] = true
        end
    end
    for spell in pairs(patterns) do
        local yellow, grey = Offers.ranks(spell)
        assert(not grey or yellow and yellow < grey, spell)
    end
end)

test("a route step scales its average crafts to the points left and to the rank cap", function()
    local whole = Routes.step(skill(171, 90), "Horde")
    equal(whole.recipe.name, "Elixir of Wisdom")
    equal(whole.remaining, 30)
    equal(whole.materials[2][2], 2)
    equal(Routes.step(skill(171, 110), "Horde").remaining, 10)
    -- 120-160 with a cap of 150: only the part the rank allows.
    local capped = Routes.step(skill(171, 120, 150), "Horde")
    equal(capped.finish, 150)
    equal(capped.remaining, math.ceil(43 * 30 / 40))
    -- A later step beyond the cap has no estimate yet.
    local later = Routes.step(skill(171, 120, 150), "Horde", 7)
    equal(later.minimum, 160)
    equal(later.remaining, nil)
    equal(later.current, 6)
end)

test("routes stay silent for other factions, professions and unreadable ranks", function()
    equal(Routes.step(skill(171, 90), "Alliance"), nil)
    equal(Routes.step(skill(165, 90), "Horde"), nil)
    equal(Routes.step(skill(171, 0), "Horde"), nil)
    equal(Routes.step(skill(171, 200, 150), "Horde"), nil)
    equal(Routes.step(skill(171, 90), "Horde", 99), nil)
end)

test("the profession progress follows the route below the cap and the rank-up at the cap", function()
    local function progress(id, rank, maximum)
        local profile = { professions = { values = { skill(id, rank, maximum) } }, recipes = {} }
        return Materials.progress(profile, "Horde", 60, id)
    end
    local tailoring = progress(197, 262, 300)
    equal(tailoring.state, "craft")
    equal(tailoring.recipe.name, "Runecloth Cuffs")
    equal(tailoring.recipe.npc, "Pexmit")
    equal(progress(333, 8, 75).state, "disenchant")
    equal(progress(164, 300, 300).state, "complete")
    equal(progress(171, 75, 75).route, nil)
    assert(progress(171, 75, 75).state ~= "craft")
end)

test("the stages of a route are read by their place, in order up to the last", function()
    local step = Routes.step(skill(171, 0, 75), "Horde") or Routes.step(skill(171, 90), "Horde")
    local previous = 0
    for index = step.index, step.last do
        local stage = Routes.stage(171, index)
        equal(stage.index, index)
        assert(stage.minimum >= previous and stage.target > stage.minimum)
        previous = stage.minimum
    end
    equal(Routes.stage(171, 6).minimum, 120)
    equal(Routes.stage(171, 6).recipe.name, "Lesser Mana Potion")
    equal(Routes.stage(171, step.last + 1), nil)
    equal(Routes.stage(1, 1), nil)
end)
