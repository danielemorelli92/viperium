local _, addon = ...
-- The recommended recipe as each page needs it: the step of a guided profession,
-- the next batch, Fishing and Cooking together, the short form for Home and what
-- the page says of the cost.
local Choice = addon.ProfessionChoice
local copy, captured, COOKING = addon.copy, Choice.captured, 185

-- The advised recipe, with where to learn it when it is still missing.
local function known(recipe)
    local learn = recipe.learn
    local place = learn and learn.place or {}
    return {
        id = recipe.id,
        name = recipe.name,
        item = recipe.item,
        source = learn and learn.source or "known",
        pattern = learn and learn.pattern,
        npc = place.npc,
        price = learn and learn.cost,
        priceSeen = learn and learn.seen,
    }
end

-- How far the chosen recipe goes and in how many crafts.
local function reach(skill, choice)
    local step = choice.steps and choice.steps[1]
    if step then
        return step.to, math.ceil(step.crafts)
    end
    return math.min(skill.rank + choice.points, skill.maximum), math.ceil(choice.lot)
end

-- What the steps after the first take: { [item] = units }.
local function laterNeeds(choice)
    local needs = {}
    for index, step in ipairs(choice.steps or {}) do
        for _, row in ipairs(index > 1 and step.materials or {}) do
            needs[row[1]] = (needs[row[1]] or 0) + math.ceil(row[2] * step.crafts)
        end
    end
    return needs
end

-- The places of a preview: nothing for a learned recipe.
local function placed(preview, recipe)
    local learn = recipe.learn
    if learn then
        local place = learn.place or {}
        preview.npc, preview.map, preview.minimum = place.npc, place.map, learn.rank
        preview.place = learn.place
    end
    return preview
end

--- The Leatherworking band of this rank, with the recipe worked out here in
--- place of the documented one (`advised`). Returns the band and the comparison.
function Choice.leatherworking(prices, skill, faction, capture, stock)
    local route = addon.RewardRecipeMaterials.leatherworkingRoute(skill, faction)
    if not route or skill.rank >= skill.maximum then
        return route
    end
    local choice = Choice.compare(prices, skill, capture, {
        id = route.recipe.id,
        name = route.recipe.name,
        item = route.preview and route.preview.item,
        materials = route.materials,
        colour = skill.rank >= route.firstYellow and "medium" or "optimal",
    }, stock, false, true)
    if not choice or not choice.steps then
        return route, choice
    end
    local advised, recipe = copy(route), choice.best
    advised.advised, advised.estimate = true, nil
    advised.target, advised.lot = reach(skill, choice)
    advised.steps, advised.later = choice.steps, laterNeeds(choice)
    if not choice.recipe then
        return advised, choice
    end
    advised.recipe, advised.materials = known(recipe), addon.AuctionPrices.materials(recipe.materials)
    advised.preview = placed({ item = recipe.item, materials = advised.materials }, recipe)
    -- Exact counts need a documented end of the orange range; without one the
    -- planner works in short lots and reads the colour again.
    advised.firstYellow = recipe.difficulty == "optimal" and addon.RewardRecipeMaterials.orangeEnd(recipe.id)
        or skill.rank
    return advised, choice
end

--- The same for a step of the 1-300 routes (ProfessionRoutes).
function Choice.routeStep(prices, skill, step, capture, stock)
    if step.index ~= step.current or skill.rank >= skill.maximum then
        return step
    end
    if not step.recipe then
        -- Disenchanting has no price to compare: a recipe takes its place only
        -- when it costs nothing.
        local choice = Choice.compare(prices, skill, capture, nil, stock, true, true)
        if not choice or not choice.recipe or choice.cost > 0 or choice.recipe.difficulty == "easy" then
            return step
        end
        return Choice.advise(skill, step, choice), choice
    end
    local choice = Choice.compare(prices, skill, capture, {
        id = step.recipe.id,
        name = step.recipe.name,
        materials = step.materials,
        perPoint = step.crafts / (step.target - step.minimum),
    }, stock, true, true)
    if not choice or not choice.steps then
        return step, choice
    end
    if not choice.recipe then
        step = copy(step)
        step.finish, step.remaining = reach(skill, choice)
        return step, choice
    end
    return Choice.advise(skill, step, choice), choice
end

--- A step of the routes with the recipe worked out here.
function Choice.advise(skill, step, choice)
    local advised, recipe = copy(step), choice.recipe
    advised.disenchant = nil
    advised.advised, advised.place = true, recipe.learn and recipe.learn.place or nil
    advised.recipe, advised.materials = known(recipe), addon.AuctionPrices.materials(recipe.materials)
    advised.finish, advised.remaining = reach(skill, choice)
    return advised
end

-- The step of a recipe that RewardRecipeMaterials.nextPoints cannot plan: one
-- to learn first (state "learn"), or one that needs a fire.
local function batch(skill, choice, stock)
    local recipe = choice.recipe or choice.best
    local target, crafts = reach(skill, choice)
    local result = {
        recipe = recipe,
        learn = recipe.learn and known(recipe),
        place = recipe.learn and recipe.learn.place,
        target = target,
        craftCount = crafts,
        estimatedCraftCount = true,
        state = "covered",
        fire = skill.id == COOKING and recipe.gates ~= "clear",
        reagents = {},
    }
    for index, row in ipairs(addon.AuctionPrices.materials(recipe.materials)) do
        local have = stock(row[1])
        have = addon.isInteger(have, 0, 10000000) and have or nil
        result.reagents[index] = { id = row[1], need = row[2], have = have }
        if have and have < row[2] then
            result.state = "short"
            result.shortages = result.shortages or {}
            result.shortages[row[1]] = row[2] - have
        end
        result.stockIncomplete = result.stockIncomplete or have == nil
    end
    result.state = recipe.learn and "learn"
        or not result.shortages and result.stockIncomplete and "unknown"
        or result.state
    return result
end

--- The next craft where the guide reads the learned recipes directly (First
--- Aid, Cooking alone): the reading's own choice, or a cheaper one, also one
--- to learn. `planned` is the guide's recipe { id, name }.
function Choice.nextPoints(prices, skill, capture, stock, planned)
    local model = addon.RewardRecipeMaterials
    local result = model.nextPoints(skill, capture, stock, planned and planned.id)
    local recipe = result and (result.recipe or planned)
    if not result then
        return nil
    end
    local choice = Choice.compare(
        prices,
        skill,
        capture,
        recipe and { id = recipe.id, name = recipe.name },
        stock,
        skill.id == COOKING,
        true
    )
    -- Without a comparison the reading alone gives one craft.
    if not choice or not choice.steps then
        return result, choice
    end
    return batch(skill, choice, stock), choice
end

-- What the player fishes on the way costs nothing: more than any batch needs.
local PLENTY = 1000000

--- Cooking and Fishing raised together: the RewardRecipeMaterials.combinedStep
--- and, when another recipe serves better than the fish of the stage, its next
--- craft as `nextPoints` gives it. Cooking goes on with what is fished: the other
--- food counts only when what it asks to gather is already owned, and then it is
--- cooked first, until it ends. The fish within reach costs nothing. Returns the
--- step, that craft or nil, and the comparison.
function Choice.combined(core, profile, faction, level, capture, stock)
    local step = addon.RewardRecipeMaterials.combinedStep(profile, faction, level, stock)
    local stage, prices = step.stage, core.prices
    if not stage or not prices then
        return step
    end
    local skill, fishing
    for _, row in ipairs(profile.professions.values) do
        skill = row.id == COOKING and row or skill
        fishing = row.id == 356 and row or fishing
    end
    local within = addon.RewardRecipeMaterials.stageWaters(stage, fishing.rank) ~= nil
    local difficulty, places = stage.difficulty, addon.GatheringPlaces
    local skills, caught = { [356] = fishing.rank }, { [stage.raw] = within }
    -- Any fish within reach, not only the one of the stage.
    local function fished(id)
        if caught[id] == nil then
            local place = places and places.material(id, level, skills, prices.core.fieldData)
            caught[id] = place ~= nil and place.kind == "fish"
        end
        return caught[id]
    end
    -- How many crafts a recipe can go on for: of something fished without an end,
    -- of something gathered as many as it is enough for; the rest comes from a
    -- merchant, and a recipe of that alone has no place here. The second result
    -- tells what is gathered and waits only to be cooked: it comes before going
    -- to fish.
    local function enough(materials, count)
        local fish, most = false, nil
        for _, row in ipairs(materials) do
            if fished(row[1]) then
                fish = true
            elseif not addon.ProfessionCosts.supply(row[1]) then
                most = math.min(most or PLENTY, math.floor((count(row[1]) or 0) / row[2]))
            end
        end
        return most or fish and PLENTY or 0, most ~= nil and not fish
    end
    local choice = Choice.compare(prices, skill, capture, within and {
        id = stage.spell,
        name = stage.batch.name,
        materials = { { stage.raw, 1 } },
        colour = skill.rank < difficulty[2] and "optimal"
            or skill.rank < difficulty[3] and "medium"
            or "easy",
    } or nil, function(id, all)
        return fished(id) and PLENTY or stock(id, all)
    end, true, true, { key = "fish" .. tostring(fishing.rank), enough = enough, stock = stock })
    if not choice then
        return step
    end
    choice.fished = not choice.recipe
    for _, row in ipairs(choice.recipe and addon.AuctionPrices.materials(choice.recipe.materials) or {}) do
        choice.fished = choice.fished or fished(row[1])
    end
    return step, choice.recipe and batch(skill, choice, stock) or nil, choice
end

--- The recommended recipe in short, for Home and the profession cards:
--- { id, name, item, learn, materials, crafts }. `learn` is true when it must be learned first.
--- `progress` is the RewardRecipeMaterials.progress of the profession.
function Choice.summary(core, skill, faction, profile, progress, capture)
    local platform, prices = core.platform, core.prices
    local stock = Choice.bagStock(platform)
    local recipe, item, materials, crafts
    if progress.route then
        local step = Choice.routeStep(prices, skill, progress.route, capture, stock)
        recipe, materials, crafts = step.recipe, step.materials, step.remaining
    elseif skill.id == 165 and faction == "Horde" and progress.state == "craft" then
        local route = Choice.leatherworking(prices, skill, faction, capture, stock)
        recipe, item = route.recipe, route.preview and route.preview.item
    else
        local result = Choice.nextPoints(prices, skill, capture, stock, progress.recipe)
        recipe = result and result.recipe or progress.recipe
        materials, crafts = Choice.rows(result), result and result.craftCount
    end
    if not recipe then
        return nil
    end
    local seen = captured(capture, recipe.id)
    local learned = seen ~= nil or Choice.learned(platform, profile and profile.recipes, skill.id, recipe.id)
    local result = { id = recipe.id, name = recipe.name, item = recipe.item or item or seen and seen.item }
    result.materials, result.crafts = materials, crafts or 1
    -- Without a reading of this rank nobody can say that it is missing.
    result.learn = learned == false
        or (learned == nil and Choice.current(skill, capture) and recipe.source ~= "known")
        or false
    return result
end

-- "circa 3a", or "guadagno di circa 2a" when the crafts sell for more than
-- they cost.
local function costText(prices, cost)
    local L = addon.L
    return (cost < 0 and L.priceGain or L.priceAbout):format(prices:money(math.abs(cost)))
end

-- Where the income taken off the cost comes from, nil without one.
local function resaleFact(prices, choice)
    local L, resale = addon.L, choice.resale
    if not resale or resale.total <= 0 then
        return nil
    end
    local pieces = math.max(1, math.floor(resale.auction + 0.5))
    local where = resale.auction == 0 and L.priceResaleVendor
        or (resale.vendor and L.priceResaleBoth or L.priceResaleAuction):format(pieces)
    return {
        L.priceFacts.resale,
        L.pricePerPoint:format(prices:money(resale.total / choice.points)),
        detail = where,
    }
end

--- What the guide page says about the cost of its recipe, what comes next,
--- what the resale is worth and what the comparison lacks (list of Facts).
function Choice.facts(prices, choice)
    if not choice then
        return {}
    end
    local L = addon.L
    local labels = L.priceFacts
    if choice.fallback then
        return {
            { title = L.priceFallbackTitle },
            choice.skipped and choice.skipped > 0 and L.priceFallbackPrices or L.priceFallbackRecipes,
        }
    end
    local learn, resale = choice.learn, resaleFact(prices, choice)
    learn = learn and learn.cost > 0 and learn or nil
    local counted = resale and learn and L.priceCountedBoth
        or resale and L.priceCountedResale
        or learn and L.priceCountedLearn
        or nil
    local facts = {
        {
            title = choice.held and L.priceHeldTitle
                or choice.ready and L.priceReadyTitle
                or L.priceCheapestTitle,
            hint = choice.held and L.priceHeld
                or choice.ready and L.priceReady
                or choice.offers and L.priceCheapestAll
                or L.priceCheapestThis,
        },
        {
            labels.point,
            costText(prices, choice.cost),
            detail = counted,
            tone = choice.cost < 0 and "success" or nil,
        },
    }
    facts[#facts + 1] = resale
    if learn then
        facts[#facts + 1] = {
            labels.learn,
            prices:money(learn.cost),
            detail = learn.points == 1 and L.priceLearnOne or L.priceLearn:format(learn.points),
        }
    end
    if choice.second and not choice.held then
        facts[#facts + 1] = {
            labels.second,
            addon.Widgets.display(addon.GameNames.recipe(choice.second.recipe.name)),
            detail = L.priceSecond:format(costText(prices, choice.second.cost)),
        }
    end
    if choice.fished then
        facts[#facts + 1] = L.priceFished
    end
    if choice.skipped and choice.skipped > 0 then
        facts[#facts + 1] = choice.skipped == 1 and L.priceSkippedOne or L.priceSkipped:format(choice.skipped)
    end
    if choice.estimated then
        facts[#facts + 1] = L.priceEstimated
    end
    return facts
end
