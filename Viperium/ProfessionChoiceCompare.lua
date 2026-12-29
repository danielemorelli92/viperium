local _, addon = ...
-- The comparison behind the recommended recipe: what gives points at a rank, the
-- steps from there to the cap, the step already begun and the answers kept ready.
-- A recipe is chosen for five points at most and then weighed again: its colour,
-- and so its cost, changes with the rank.
local Choice = addon.ProfessionChoice
local copy, captured = addon.copy, Choice.captured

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

-- Ranks for which an old reading still tells the colour of a recipe nobody
-- documented.
local FRESH = 5

-- The recipes that still give points at this rank. The reading of the
-- profession window made at this rank, else what the saved recipes and the
-- ranks known for them say (second result true).
local function reading(platform, skill, capture, saved)
    if Choice.current(skill, capture) then
        return capture, false
    end
    local offers, ids, recipes = addon.RecipeOffers, {}, {}
    if not offers then
        return nil
    end
    for id in pairs(saved or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    local near = capture and math.abs(skill.rank - capture.rank) <= FRESH
    for _, id in ipairs(ids) do
        addon.breathe()
        recipes[#recipes + 1] = offers.known(platform, skill, id, saved[id], near and captured(capture, id))
    end
    return { rank = skill.rank, maximum = skill.maximum, recipes = recipes }, true
end

-- The dearer recipe closest to the chosen one: { recipe, cost }.
local function second(best, chosen, guide, rival)
    local result
    for id, entry in pairs(best.entries) do
        if
            id ~= chosen.id
            and (
                not result
                or addon.AuctionPrices.better(entry, result)
                or not addon.AuctionPrices.better(result, entry) and id < result.recipe.id
            )
        then
            result = entry
        end
    end
    if not result and rival and guide.id ~= chosen.id then
        result = { recipe = guide, cost = rival.cost }
    end
    return result and { recipe = result.recipe, cost = result.cost }
end

-- The steps from here to `limit`: { { recipe, from, to, crafts, materials } }.
-- Every few points the same comparison runs again, with the colours of that
-- rank, the recipes learnable by then and what the crafts before have used and
-- made. A recipe learned on the way is paid once. A step also ends where its
-- recipe turns green, as from there the crafts are many and the choice is worth
-- another look. The steps end where the ranks of the recipes are unknown, and
-- after the first points without the learned recipes (`saved`): nobody knows
-- what could be learned by then.
local function forecast(prices, skill, seen, saved, stock, first, options, limit)
    local steps, used, learned = {}, {}, addon.copy(saved or {})
    local function left(id)
        local units = stock(id)
        return units and math.max(0, units - (used[id] or 0)) or nil
    end
    local known = {}
    for _, recipe in ipairs(seen.recipes or {}) do
        known[#known + 1] = { recipe = recipe, from = skill.rank }
    end
    local rank, entry = skill.rank, first
    while entry do
        addon.breathe()
        local recipe, step = entry.recipe, steps[#steps]
        if not step or step.recipe.id ~= recipe.id or step.easy ~= entry.easy then
            step = { recipe = recipe, from = rank, crafts = 0, easy = entry.easy }
            step.materials = prices.materials(recipe.materials)
            steps[#steps + 1] = step
        end
        local crafts = math.ceil(entry.lot)
        for id, units in pairs(prices:plan(step.materials, crafts, left, options.makes).used) do
            used[id] = (used[id] or 0) + units
        end
        if recipe.item then
            local units = crafts * math.max(1, recipe.outputMinimum or 1)
            used[recipe.item] = (used[recipe.item] or 0) - units
        end
        if recipe.learn and not learned[recipe.id] then
            learned[recipe.id] = true
            local own = addon.copy(recipe)
            own.learn = nil
            known[#known + 1] = { recipe = own, from = rank }
        end
        step.crafts, rank = step.crafts + entry.lot, rank + entry.points
        step.to = rank
        if rank >= limit or not saved or not next(saved) then
            break
        end
        local later = { rank = rank, maximum = skill.maximum, recipes = {} }
        for _, row in ipairs(known) do
            later.recipes[#later.recipes + 1] = prices.recolour(row.recipe, row.from, rank)
        end
        entry = prices:cheapest(later, left, {
            makes = options.makes,
            stations = options.stations,
            offers = addon.RecipeOffers and addon.RecipeOffers.list(
                prices,
                { id = skill.id, rank = rank, maximum = skill.maximum },
                learned,
                left
            ) or nil,
        })
    end
    return steps
end

-- A forecast takes some milliseconds and Home, the page and Guidami ask for the
-- same one at every change of the bags: the last of each profession is kept
-- while the character, the ranks, the first recipe and its cost are the same,
-- for half a minute at most, as the rest of the bags and prices may change.
local KEPT = 30

local forecasts = setmetatable({}, { __mode = "k" })

local function steps(prices, skill, seen, saved, stock, first, options)
    local platform = prices.platform
    local now = platform:read(platform.api.GetServerTime)
    local key = table.concat({
        prices.core.character or "",
        skill.rank,
        skill.maximum,
        first.recipe.id,
        first.recipe.difficulty,
        ("%.3f %.3f"):format(first.cost, first.lot),
        #(seen.recipes or {}),
        options.stations and 1 or 0,
    }, "|")
    local owner = prices.origin or prices
    local cache = forecasts[owner] or {}
    forecasts[owner] = cache
    local last = cache[skill.id]
    if last and now and last.saved == saved and last.key == key and math.abs(now - last.at) < KEPT then
        return last.steps
    end
    local result = forecast(prices, skill, seen, saved, stock, first, options, skill.maximum)
    cache[skill.id] = now and { key = key, saved = saved, at = now, steps = result } or nil
    return result
end

-- The last comparisons of each profession. A bag change of something else, or
-- a second page asking the same question, finds the answer ready.
local REMEMBERED = 4

Choice.computed = 0 -- comparisons worked out, not found ready

local comparisons = setmetatable({}, { __mode = "k" })

-- Everything a comparison depends on, except the counts of the items, the
-- reading and the saved recipes, which are compared apart.
local function question(prices, skill, guide, stations, ahead)
    local core = prices.core or {}
    local parts = {
        core.character or "",
        skill.rank,
        skill.maximum,
        prices.revision or 0,
        core.private and core.private.learningRevision or 0,
        addon.RewardRecipeMaterials.preferredCapital(prices.platform) or 0,
        stations and 1 or 0,
        ahead and 1 or 0,
    }
    if guide then
        for _, field in ipairs({ "id", "name", "item", "colour", "perPoint" }) do
            parts[#parts + 1] = tostring(guide[field])
        end
        for _, row in ipairs(guide.materials or {}) do
            parts[#parts + 1] = row[1] .. "x" .. row[2]
        end
    end
    return table.concat(parts, "|")
end

-- `bags` is the revision of the bags. While it is the same, a count of a moment
-- ago holds: not for longer, as the bank changes without it.
local function remembered(rows, key, capture, saved, now, bags, count)
    for _, row in ipairs(rows) do
        if
            row.key == key
            and row.capture == capture
            and row.saved == saved
            and math.abs(now - row.at) < KEPT
        then
            if bags and row.bags == bags and math.abs(now - row.counted) <= 1 then
                return row
            end
            for id, units in pairs(row.counts) do
                addon.breathe()
                if (count(id) or false) ~= units then
                    return nil
                end
            end
            row.bags, row.counted = bags, now
            return row
        end
    end
end

-- A step that was advised is finished before another one is: every craft changes
-- the materials owned, and so the costs, and a cheaper recipe would show up
-- halfway. Kept with the character, by profession: { id, from, to, learn, at }.
local STEP_LIFE = 86400

local function keptSteps(prices)
    local private = prices.core and prices.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.professionSteps) ~= "table" then
        record.professionSteps = {}
    end
    return record.professionSteps
end

local function openStep(prices, skill, now)
    local kept = keptSteps(prices)
    local step = kept and kept[skill.id]
    if
        type(step) == "table"
        and addon.isInteger(step.id, 1, 4294967295)
        and addon.isInteger(step.from, 1, skill.rank)
        and addon.isInteger(step.to, skill.rank + 1, skill.maximum)
        and addon.isInteger(step.at, now - STEP_LIFE, now + STEP_LIFE)
    then
        return step
    end
end

-- Before the first craft, with nothing in the bags and nothing paid, a better
-- recipe may still take the place of the advised one.
local function begun(step, skill, recipe, owned)
    if skill.rank > step.from or step.learn and not recipe.learn then
        return true
    end
    local materials = addon.AuctionPrices.materials(recipe.materials)
    for _, row in ipairs(materials or {}) do
        if (owned(row[1]) or 0) < row[2] then
            return false
        end
    end
    return materials ~= nil
end

local function keepStep(prices, skill, result, now, open)
    local kept = keptSteps(prices)
    if not kept or result.fallback then
        return
    end
    local recipe = result.recipe or result.guide or result.best
    if open and open.id == recipe.id then
        open.to = math.max(open.to, math.floor(result.target))
        return
    elseif open and result.estimated then
        -- The window is about to be read again: the step may only be out of sight.
        return
    end
    kept[skill.id] = {
        id = recipe.id,
        from = skill.rank,
        to = math.floor(result.target),
        learn = result.learn ~= nil or nil,
        at = now,
    }
end

--- Works out the recipe for the next points. `guide` = { id, name, materials =
--- { { item, quantity } }, perPoint = average crafts for a point } is the one
--- of the online guides, compared like the others; it may be nil.
--- `stations` admits recipes that need an anvil, a forge or a fire.
--- Returns { recipe, cost, best, guide, guideCost } where `recipe` is the
--- recipe to use in place of the guide's, nil when that one is the choice.
--- `fallback` marks a comparison without any result: only the guide is left.
--- `estimated` marks one made without a reading of this rank, `skipped` counts
--- the recipes left out for a missing price, `second` is the next best.
--- With `ahead` the comparison goes on to the cap: `steps` has what to make and
--- until which rank, the first of them for the recipe chosen.
--- Costs are net of `resale`, the income of the recipe shown. When the product
--- of the guide's recipe is unknown, both costs are without it.
--- `open` is the step under way (`openStep`): its recipe stays the choice
--- (`held`) until its last rank, while it can be made and is not green.
local function work(prices, skill, capture, guide, owned, saved, stations, ahead, open)
    local seen, estimated = reading(prices.platform, skill, capture, saved)
    local makes = Choice.makes(prices, skill.id, saved)
    local item, least
    if guide then
        item, least = outputOf(prices.platform, guide)
    end
    local offers = addon.RecipeOffers and addon.RecipeOffers.list(prices, skill, saved, owned) or {}
    local best, skipped = prices:cheapest(seen, owned, {
        makes = makes,
        stations = stations,
        noResale = guide and not item and not captured(seen, guide.id),
        offers = offers,
        guide = guide and guide.id,
    })
    if not best then
        return guide and { guide = guide, fallback = true, estimated = estimated, skipped = skipped } or nil
    end
    local entry = open and best.entries[open.id]
    local first, held = best, false
    if
        entry
        and (not entry.easy or best.easy)
        and (not entry.scarce or best.scarce)
        and begun(open, skill, entry.recipe, owned)
    then
        held = entry ~= best
        entry.compared, entry.costs, entry.resales, entry.entries =
            best.compared, best.costs, best.resales, best.entries
        best, first = entry, copy(entry)
        first.lot, first.points = prices.crafts(entry.recipe, skill.rank, open.to - skill.rank)
    end
    local result = { guide = guide, best = best.recipe, cost = best.cost, held = held }
    result.estimated, result.skipped = estimated, skipped
    result.target = math.min(skill.rank + first.points, skill.maximum)
    if ahead then
        local options = { makes = makes, stations = stations }
        result.steps = steps(prices, skill, seen, saved, owned, first, options)
        result.target = result.steps[1] and result.steps[1].to or result.target
    end
    result.points, result.lot = best.points, best.lot
    result.resale = best.resales[best.recipe.id]
    result.offers, result.learn = #offers > 0, best.recipe.learn
    result.guideCost = guide and best.costs[guide.id]
    if guide and best.recipe.id == guide.id then
        result.second = second(best, best.recipe, guide)
        return result
    end
    result.recipe, result.second = best.recipe, second(best, best.recipe, guide)
    if not guide or best.entries[guide.id] or held then
        return result
    end
    -- The reading holds every learned recipe that still gives points.
    if saved and saved[guide.id] and not estimated and not captured(seen, guide.id) then
        result.guideDone = true
        return result
    end
    if not guide.materials then
        return result
    end
    -- The client did not describe the guide's recipe: what is documented of it.
    local count = prices.points(skill.rank, skill.maximum)
    local crafts = count * (guide.perPoint or 1)
    if guide.colour then
        crafts, count = prices.crafts({ id = guide.id, difficulty = guide.colour }, skill.rank, count)
    end
    local total, known, scarce = prices:spend(guide.materials, crafts, owned, makes)
    local income, sure = nil, total / count
    if item then
        local worth = known and prices:spend(guide.materials, crafts, nil, makes) or nil
        income = prices:resale(item, crafts * least, owned(item), worth)
        sure, total = (total - income.merchant) / count, total - income.total
    end
    local cost = total / count
    local learn = saved and next(saved) and not saved[guide.id]
    if learn and addon.RecipeOffers then
        cost = cost + addon.RecipeOffers.share(prices, skill, guide.id)
    end
    local row = captured(seen, guide.id)
    local easy = row and row.difficulty == "easy" or guide.colour == "easy" or false
    local rival = { cost = cost, crafts = crafts / count, easy = easy, scarce = scarce, sure = sure }
    if known then
        result.guideCost = cost
        result.second = result.second or second(best, best.recipe, guide, rival)
        -- A trip for a few coppers is not worth it, here neither.
        local weighed = copy(rival)
        if learn and not best.recipe.learn and easy == best.easy and scarce == best.scarce then
            weighed.cost = math.max(0, cost) / (1 - prices.trip)
        end
        local stays = open and skill.rank > open.from and open.id == guide.id and not easy and not scarce
        if stays or prices.better(weighed, best) then
            result.target = math.min(skill.rank + count, skill.maximum)
            result.recipe, result.resale, result.learn = nil, income, nil
            result.steps = nil
            result.points, result.cost = count, cost
            result.second = { recipe = best.recipe, cost = best.cost }
        end
    else
        result.guideFloor, result.skipped = cost, skipped + 1
        -- A green recipe is no answer while another one lacks only a price.
        if best.easy and not easy then
            result.recipe, result.fallback, result.steps = nil, true, nil
        end
    end
    return result
end

function Choice.compare(prices, skill, capture, guide, stock, stations, ahead)
    if not prices or not skill then
        return nil
    end
    local platform = prices.platform
    local saved = Choice.savedRecipes(prices, skill.id)
    local count, counts = Choice.ownedStock(platform, stock, Choice.mailOf(prices)), {}
    local function owned(id)
        if counts[id] == nil then
            counts[id] = count(id) or false
        end
        return counts[id] or nil
    end
    local now = platform and platform:read(platform.api.GetServerTime)
    if not now or type(prices.snapshot) ~= "function" then
        return work(prices, skill, capture, guide, owned, saved, stations, ahead)
    end
    local function choose()
        local open = ahead and openStep(prices, skill, now) or nil
        local result = work(prices:snapshot(), skill, capture, guide, owned, saved, stations, ahead, open)
        if ahead and result then
            keepStep(prices, skill, result, now, open)
        end
        return result
    end
    -- Only the running addon announces every change of what is compared here.
    if not (prices.core and prices.core.slices) then
        return choose()
    end
    local origin = prices.origin or prices
    local cache = comparisons[origin] or {}
    comparisons[origin] = cache
    local rows = cache[skill.id] or {}
    cache[skill.id] = rows
    local key = question(prices, skill, guide, stations, ahead)
    local bags = prices.core.upgrades and prices.core.upgrades.bagRevision
    local known = remembered(rows, key, capture, saved, now, bags, count)
    if known then
        return known.result
    end
    Choice.computed = Choice.computed + 1
    local result = choose()
    table.insert(rows, 1, {
        key = key,
        capture = capture,
        saved = saved,
        at = now,
        counts = counts,
        counted = now,
        bags = bags,
        result = result,
    })
    rows[REMEMBERED + 1] = nil
    return result
end
