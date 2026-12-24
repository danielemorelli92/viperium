local _, addon = ...
local Choice = {}
addon.ProfessionChoice = Choice

-- The one recipe the addon recommends for the next skill points. Home, the
-- profession cards, the guide page and Guidami all ask here, so they never
-- name different recipes. The guide's recipe is the rule; a learned recipe
-- takes its place when it costs less for each point, at the prices the client
-- holds now. Materials already owned are free, so a recipe whose materials
-- were just bought keeps its place when the prices move.

-- Points a recipe outside the guide is proposed for before choosing again:
-- its colour, and so its cost, changes with the rank.
local points = 5
local craftsPerPoint = { optimal = 1, medium = 1.5, easy = 4 }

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
    local profile = profiles and type(profiles.localProfile) == "function" and profiles:localProfile()
    local group = profile and profile.recipes and profile.recipes[skillID]
    return group and group.values or nil
end

--- Compares the guide's recipe with the learned ones. `guide` = { id, name,
--- materials = { { item, quantity } }, perPoint = average crafts for a point }.
--- `stations` admits recipes that need an anvil, a forge or a fire.
--- Returns { recipe, cost, guide, guideCost } where `recipe` is the learned
--- recipe to prefer, or nil to follow the guide; nil without a comparison.
--- `guideDone` marks a learned guide recipe that gives no more points.
function Choice.compare(prices, skill, capture, guide, stock, stations)
    if not prices or not guide or not current(skill, capture) then
        return nil
    end
    local saved = savedRecipes(prices, skill.id)
    local makes = prices.makes(skill.id, saved)
    local owned = ownedStock(prices.platform, stock)
    local best = prices:cheapest(capture, owned, { makes = makes, stations = stations })
    if not best then
        return nil
    end
    local result = { guide = guide, guideCost = best.costs[guide.id], best = best.recipe, cost = best.cost }
    if best.recipe.id == guide.id then
        return result
    end
    -- The reading holds every learned recipe that still gives points.
    if saved and saved[guide.id] and not captured(capture, guide.id) then
        result.guideDone, result.recipe = true, best.recipe
        return result
    end
    local floor = result.guideCost
    if not floor and guide.materials then
        local count = prices.points(skill.rank, skill.maximum)
        local total, known = prices:spend(guide.materials, count * (guide.perPoint or 1), owned, makes)
        floor = total / count
        result.guideCost = known and floor or nil
        result.guideFloor = not known and floor or nil
    end
    -- With a price missing, what is known of the guide's cost may be enough.
    if floor and best.cost < floor then
        result.recipe = best.recipe
    end
    return result
end

-- What the auction house keeps of a sale (faction houses).
local auctionCut = 0.05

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
                local each = vendor or auction and auction.price * (1 - auctionCut) or 0
                value = value + each * row[2]
            end
            return value <= result.price * make.quantity
        end,
    }
end

local copy = addon.copy

local function known(recipe)
    return { id = recipe.id, name = recipe.name, item = recipe.item, source = "known" }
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
        materials = route.materials,
        perPoint = skill.rank >= route.firstYellow and craftsPerPoint.medium or craftsPerPoint.optimal,
    }, stock)
    if not choice or not choice.recipe then
        return route, choice
    end
    local advised, recipe = copy(route), choice.recipe
    advised.advised, advised.estimate = true, nil
    advised.recipe, advised.materials = known(recipe), addon.AuctionPrices.materials(recipe.materials)
    advised.preview = { item = recipe.item, materials = advised.materials }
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
    advised.advised, advised.place = true, nil
    advised.recipe, advised.materials = known(recipe), addon.AuctionPrices.materials(recipe.materials)
    advised.finish = math.min(skill.rank + points, step.finish or skill.maximum)
    advised.remaining = math.ceil((advised.finish - skill.rank) * craftsPerPoint[recipe.difficulty])
    return advised, choice
end

--- The next craft where the guide reads the learned recipes directly (First
--- Aid, Cooking alone): the reading's own choice, or a cheaper one.
function Choice.nextPoints(prices, skill, capture, stock, preferred)
    local model = addon.RewardRecipeMaterials
    local result = model.nextPoints(skill, capture, stock, preferred)
    local recipe = result and result.recipe
    if not recipe then
        return result
    end
    local choice = Choice.compare(prices, skill, capture, { id = recipe.id, name = recipe.name }, stock)
    if not choice or not choice.recipe then
        return result, choice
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
        local result =
            Choice.nextPoints(prices, skill, capture, stock, progress.recipe and progress.recipe.id)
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

--- What the guide page says about the cost of its recipe, and why it differs
--- from the guide's or from the cheapest one.
function Choice.line(prices, choice)
    if not choice then
        return nil
    end
    local L, display = addon.L, addon.Widgets.display
    if choice.recipe then
        local text = choice.guideDone and L.priceChosenDone
            or choice.guideCost and L.priceChosen
            or L.priceChosenFloor
        local guideCost = choice.guideCost or choice.guideFloor
        return text:format(
            prices:money(choice.cost),
            display(addon.GameNames.recipe(choice.guide.name)),
            guideCost and prices:money(guideCost)
        )
    elseif not choice.guideCost then
        return L.priceGuideUnknown:format(
            display(addon.GameNames.recipe(choice.guide.name)),
            display(addon.GameNames.recipe(choice.best.name)),
            prices:money(choice.cost)
        )
    elseif choice.best.id == choice.guide.id then
        return L.priceCheapestThis:format(prices:money(choice.cost))
    end
    return L.priceGuide:format(prices:money(choice.guideCost))
end
