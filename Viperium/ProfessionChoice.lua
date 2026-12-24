local _, addon = ...
local Choice = {}
addon.ProfessionChoice = Choice

local COOKING = 185

-- The one recipe the addon recommends for the next skill points. Home, the
-- profession cards, the guide page and Guidami all ask here, so they never
-- name different recipes. The guide's recipe is the rule; a learned recipe
-- takes its place when it costs less for each point, at the prices the client
-- holds now. Materials already owned are free, so a recipe whose materials
-- were just bought keeps its place when the prices move. A recipe still to
-- learn competes too, with the price of learning it (RecipeOffers).

-- A recipe outside the guide is proposed for five points at most before
-- choosing again: its colour, and so its cost, changes with the rank.

--- Count of an item in the bags; the bank is not at hand while crafting.
function Choice.bagCount(platform, id)
    local api = platform.api
    return platform:read(
        api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
        id,
        false,
        false,
        false,
        false
    )
end

--- Whether a recipe is learned: the open profession window first, then the
--- recipes saved in the profile. Nil when nothing says it.
function Choice.learned(platform, recipes, skillID, recipeID)
    local group = recipes and recipes[skillID] and recipes[skillID].values
    local learned = addon.RecipeReader and addon.RecipeReader.learnedState(platform, skillID, recipeID)
    if learned == nil and group and group[recipeID] then
        return true
    end
    return learned
end

-- The colours of a read made at another rank no longer hold.
local function current(skill, capture)
    return skill and capture and capture.rank == skill.rank and capture.maximum == skill.maximum
end

local function captured(capture, id)
    for _, recipe in ipairs(capture and capture.recipes or {}) do
        if recipe.id == id then
            return recipe
        end
    end
end

-- Bags and bank together: what is in the bank is not to be bought again.
local function ownedStock(platform, stock)
    local api = platform and platform.api
    local count = api and (api.C_Item and api.C_Item.GetItemCount or api.GetItemCount)
    return function(id)
        local bags = stock(id)
        local all = count and platform:read(count, id, true)
        bags = addon.isInteger(bags, 0, 10000000) and bags or nil
        all = addon.isInteger(all, 0, 10000000) and all or nil
        return bags and all and math.max(bags, all) or bags or all
    end
end

-- The saved recipes of this character's profession: { [recipe] = { output } }.
local function savedRecipes(prices, skillID)
    local profiles = prices.core and prices.core.profiles
    local profile = profiles
        and type(profiles.localProfile) == "function"
        and profiles:localProfile(prices.core.character)
    local group = profile and profile.recipes and profile.recipes[skillID]
    return group and group.values or nil
end

-- The product of a recipe, also when it is not learned: item, least yield.
local function outputOf(platform, guide)
    if guide.item then
        return guide.item, 1
    end
    local trades = platform and platform.api.C_TradeSkillUI
    local schematic = trades and platform:read(trades.GetRecipeSchematic, guide.id, false)
    if type(schematic) ~= "table" or platform:plain(schematic.recipeID) ~= guide.id then
        return nil
    end
    local item, least = platform:plain(schematic.outputItemID), platform:plain(schematic.quantityMin)
    if addon.Profile.id(item) then
        return item, addon.isInteger(least, 1, 65535) and least or 1
    end
end

--- Compares the guide's recipe with the learned ones. `guide` = { id, name,
--- materials = { { item, quantity } }, perPoint = average crafts for a point }.
--- `stations` admits recipes that need an anvil, a forge or a fire.
--- Returns { recipe, cost, guide, guideCost } where `recipe` is the learned
--- recipe to prefer, or nil to follow the guide; nil without a comparison.
--- `guideDone` marks a learned guide recipe that gives no more points.
--- Costs are net of `resale`, the income of the recipe shown. When the product
--- of the guide's recipe is unknown, both costs are without it.
function Choice.compare(prices, skill, capture, guide, stock, stations)
    if not prices or not guide or not current(skill, capture) then
        return nil
    end
    local saved = savedRecipes(prices, skill.id)
    local makes = prices.makes(skill.id, saved)
    local owned = ownedStock(prices.platform, stock)
    local item, least = outputOf(prices.platform, guide)
    local offers = addon.RecipeOffers and addon.RecipeOffers.list(prices, skill, saved, owned) or {}
    local best = prices:cheapest(capture, owned, {
        makes = makes,
        stations = stations,
        noResale = not item and not captured(capture, guide.id),
        offers = offers,
        guide = guide.id,
    })
    if not best then
        return nil
    end
    local result = { guide = guide, guideCost = best.costs[guide.id], best = best.recipe, cost = best.cost }
    result.points, result.lot = best.points, best.lot
    result.resale = best.resales[best.recipe.id]
    result.offers, result.learn = #offers > 0, best.recipe.learn
    if best.recipe.id == guide.id then
        return result
    end
    -- The reading holds every learned recipe that still gives points.
    if saved and saved[guide.id] and not captured(capture, guide.id) then
        result.guideDone, result.recipe = true, best.recipe
        return result
    end
    local rival = best.entries[guide.id]
    if not rival and guide.materials then
        local count = prices.points(skill.rank, skill.maximum)
        local crafts = count * (guide.perPoint or 1)
        if guide.colour then
            crafts, count = prices.crafts({ id = guide.id, difficulty = guide.colour }, skill.rank, count)
        end
        local total, known = prices:spend(guide.materials, crafts, owned, makes)
        if item then
            local worth = known and prices:spend(guide.materials, crafts, nil, makes) or nil
            result.guidePoints = count
            result.guideResale = prices:resale(item, crafts * least, owned(item), worth)
            total = total - result.guideResale.total
        end
        local floor = total / count
        if saved and next(saved) and not saved[guide.id] and addon.RecipeOffers then
            floor = floor + addon.RecipeOffers.share(prices, skill, guide.id)
        end
        result.guideCost = known and floor or nil
        result.guideFloor = not known and floor or nil
        local seen = captured(capture, guide.id)
        rival = { cost = floor, crafts = crafts / count, easy = seen and seen.difficulty == "easy" }
    end
    -- With a price missing, what is known of the guide's cost may be enough.
    if rival and prices.better(best, rival) then
        result.recipe = best.recipe
    elseif result.guideCost then
        result.resale = result.guideResale or best.resales[guide.id]
        result.points = result.guidePoints or rival.points
        result.learn = rival.recipe and rival.recipe.learn
    end
    return result
end

--- What the learned recipes can turn into the materials of the guided batch:
--- { makes, worth(item, make) }. `worth` is false when selling the materials
--- and buying the result costs less. A missing price refuses nothing.
function Choice.conversion(prices, skillID)
    if not prices then
        return nil
    end
    return {
        makes = prices.makes(skillID, savedRecipes(prices, skillID)),
        worth = function(item, make)
            local result, value = prices:unit(item), 0
            if not result then
                return true
            end
            for _, row in ipairs(make.materials) do
                local vendor, auction = prices:vendor(row[1]), prices:auction(row[1])
                local each = vendor or auction and auction.price * (1 - prices.auctionCut) or 0
                value = value + each * row[2]
            end
            return value <= result.price * make.quantity
        end,
    }
end

local copy = addon.copy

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

--- The Leatherworking band of this rank, with the preferred recipe in place
--- of the guide's (`advised`). Returns the band and the comparison.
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
    }, stock)
    if not choice or not choice.recipe then
        return route, choice
    end
    local advised, recipe = copy(route), choice.recipe
    advised.advised, advised.estimate = true, nil
    advised.lot = math.ceil(choice.lot)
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
    if not step.recipe or step.index ~= step.current or skill.rank >= skill.maximum then
        return step
    end
    local choice = Choice.compare(prices, skill, capture, {
        id = step.recipe.id,
        name = step.recipe.name,
        materials = step.materials,
        perPoint = step.crafts / (step.target - step.minimum),
    }, stock, true)
    if not choice or not choice.recipe then
        return step, choice
    end
    local advised, recipe = copy(step), choice.recipe
    advised.advised, advised.place = true, recipe.learn and recipe.learn.place or nil
    advised.recipe, advised.materials = known(recipe), addon.AuctionPrices.materials(recipe.materials)
    advised.finish, advised.remaining = skill.rank + choice.points, math.ceil(choice.lot)
    return advised, choice
end

-- The step of a recipe that RewardRecipeMaterials.nextPoints cannot plan: one
-- to learn first (state "learn"), or one that needs a fire.
local function batch(skill, choice, stock)
    local recipe = choice.recipe or choice.best
    local result = {
        recipe = recipe,
        learn = recipe.learn and known(recipe),
        place = recipe.learn and recipe.learn.place,
        target = math.min(skill.rank + choice.points, skill.maximum),
        craftCount = math.ceil(choice.lot),
        estimatedCraftCount = true,
        state = "covered",
        fire = skill.id == COOKING,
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
    if not recipe then
        return result
    end
    local choice = Choice.compare(
        prices,
        skill,
        capture,
        { id = recipe.id, name = recipe.name },
        stock,
        skill.id == COOKING
    )
    if not choice or not choice.recipe then
        -- Away from a fire the reading alone has no batch.
        if choice and not result.recipe and choice.best.gates == "gated" then
            return batch(skill, choice, stock), choice
        end
        return result, choice
    end
    if choice.recipe.learn or choice.recipe.gates ~= "clear" then
        return batch(skill, choice, stock), choice
    end
    local only = copy(capture)
    only.recipes = { choice.recipe }
    local cheaper = model.nextPoints(skill, only, stock, choice.recipe.id)
    if not cheaper or not cheaper.recipe then
        choice.recipe = nil
        return result, choice
    end
    return cheaper, choice
end

-- What the player fishes on the way costs nothing: more than any batch needs.
local PLENTY = 1000000

--- Cooking and Fishing raised together: the RewardRecipeMaterials.combinedStep
--- and, when another recipe costs less for each point than cooking the fish of
--- the stage, its next craft as `nextPoints` gives it. The fish is free while
--- Fishing can still grow there; otherwise it costs what the auction house
--- asks. Returns the step, that craft or nil, and the comparison.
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
    local free = addon.isInteger(fishing.rank, stage.fishingMinimum or 1, 299)
        and addon.isInteger(fishing.maximum, fishing.rank + 1, 300)
    local difficulty = stage.difficulty
    local choice = Choice.compare(prices, skill, capture, {
        id = stage.spell,
        name = stage.batch.name,
        materials = { { stage.raw, 1 } },
        colour = skill.rank < difficulty[2] and "optimal"
            or skill.rank < difficulty[3] and "medium"
            or "easy",
    }, function(id)
        return free and id == stage.raw and PLENTY or stock(id)
    end, true)
    if not choice then
        return step
    end
    choice.fished = free
    return step, choice.recipe and batch(skill, choice, stock) or nil, choice
end

--- The recommended recipe in short, for Home and the profession cards:
--- { id, name, item, learn }. `learn` is true when it must be learned first.
--- `progress` is the RewardRecipeMaterials.progress of the profession.
function Choice.summary(core, skill, faction, profile, progress, capture)
    local platform, prices = core.platform, core.prices
    local function stock(id)
        return Choice.bagCount(platform, id)
    end
    local recipe, item
    if progress.route then
        recipe = Choice.routeStep(prices, skill, progress.route, capture, stock).recipe
    elseif skill.id == 165 and faction == "Horde" and progress.state == "craft" then
        local route = Choice.leatherworking(prices, skill, faction, capture, stock)
        recipe, item = route.recipe, route.preview and route.preview.item
    else
        local result = Choice.nextPoints(prices, skill, capture, stock, progress.recipe)
        recipe = result and result.recipe or progress.recipe
    end
    if not recipe then
        return nil
    end
    local seen = captured(capture, recipe.id)
    local learned = seen ~= nil or Choice.learned(platform, profile and profile.recipes, skill.id, recipe.id)
    local result = { id = recipe.id, name = recipe.name, item = recipe.item or item or seen and seen.item }
    -- Without a reading of this rank nobody can say that it is missing.
    result.learn = learned == false
        or (learned == nil and current(skill, capture) and recipe.source ~= "known")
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
local function resaleText(prices, choice)
    local L, resale = addon.L, choice.resale
    if not resale or resale.total <= 0 then
        return nil
    end
    local pieces = math.max(1, math.floor(resale.auction + 0.5))
    local where = resale.auction == 0 and L.priceResaleVendor
        or (resale.vendor and L.priceResaleBoth or L.priceResaleAuction):format(pieces)
    return L.priceResale:format(prices:money(resale.total / choice.points), where)
end

--- What the guide page says about the cost of its recipe, why it differs from
--- the guide's or from the cheapest one, and what the resale is worth.
function Choice.line(prices, choice)
    if not choice then
        return nil
    end
    local L = addon.L
    local function name(recipe)
        return addon.Widgets.display(addon.GameNames.recipe(recipe.name))
    end
    local cost = costText(prices, choice.cost)
    local text
    if choice.recipe then
        local guideCost = choice.guideCost or choice.guideFloor
        text = choice.guideDone and L.priceChosenDone:format(cost, name(choice.guide))
            or (choice.guideCost and L.priceChosen or L.priceChosenFloor):format(
                cost,
                name(choice.guide),
                costText(prices, guideCost)
            )
    elseif not choice.guideCost then
        text = (choice.offers and L.priceGuideUnknownAll or L.priceGuideUnknown):format(
            name(choice.guide),
            name(choice.best),
            cost
        )
    elseif choice.best.id == choice.guide.id then
        text = (choice.offers and L.priceCheapestAll or L.priceCheapestThis):format(cost)
    else
        text = L.priceGuide:format(costText(prices, choice.guideCost))
    end
    local learn = choice.learn
    if learn and learn.cost > 0 then
        text = text .. "\n" .. L.priceLearn:format(prices:money(learn.cost), learn.points)
    end
    if choice.fished then
        text = text .. "\n" .. L.priceFished
    end
    local resale = resaleText(prices, choice)
    return resale and text .. "\n" .. resale or text
end
