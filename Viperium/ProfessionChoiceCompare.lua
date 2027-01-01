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
        -- The crafts left of a step under way are a number already given.
        if not step or step.fixed or step.recipe.id ~= recipe.id or step.easy ~= entry.easy then
            step = { fixed = entry.underWay, recipe = recipe, from = rank, crafts = 0, easy = entry.easy }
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
            only = options.only,
            open = recipe.id,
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
        options.only and options.only.key or "",
        first.underWay and 1 or 0,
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

-- The rank of Mining: the bars that the character smelts for its other
-- professions depend on it (Choice.makes).
local function smelting(prices)
    local profile = Choice.profile(prices)
    local mining = addon.RewardRecipeMaterials.profession(profile and profile.professions, 186)
    return mining and mining.rank or 0
end

-- Everything a comparison depends on, except the counts of the items, the
-- reading and the saved recipes, which are compared apart.
local function question(prices, skill, guide, stations, ahead, open, only)
    local core, offers = prices.core or {}, addon.RecipeOffers
    local parts = {
        core.character or "",
        offers and offers.level(prices) or 0,
        skill.rank,
        skill.maximum,
        smelting(prices),
        prices.revision or 0,
        core.private and core.private.learningRevision or 0,
        addon.RewardRecipeMaterials.preferredCapital(prices.platform) or 0,
        stations and 1 or 0,
        ahead and 1 or 0,
        open and open.made or 0,
        only and only.key or "",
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

-- The number of crafts advised is a promise: once begun, the recipe stays until
-- all of them are made, whatever the points gained meanwhile. The number is an
-- average, so with luck the rank it aims at comes sooner: the crafts left still
-- give points and their materials are already there. Kept with the character, by
-- profession: { id, from, to, count, made, learn, at }.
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
        and addon.isInteger(step.to, step.from + 1, 1000)
        and addon.isInteger(step.count, 1, 65535)
        and addon.isInteger(step.made, 0, step.count - 1)
        -- Points without a single craft seen: they cannot be counted here.
        and (step.made > 0 or skill.rank < step.to)
        and addon.isInteger(step.at, now - STEP_LIFE, now + STEP_LIFE)
    then
        return step
    end
end

--- A cast of the player: the crafts of the steps under way are counted.
function Choice.crafted(prices, spell)
    for _, step in pairs(prices and keptSteps(prices) or {}) do
        if type(step) == "table" and step.id == spell and addon.isInteger(step.made, 0, 65535) then
            step.made = step.made + 1
        end
    end
end

-- Whether the materials of one craft are owned.
local function supplied(recipe, owned)
    local materials = addon.AuctionPrices.materials(recipe.materials)
    for _, row in ipairs(materials or {}) do
        if (owned(row[1]) or 0) < row[2] then
            return false
        end
    end
    return materials ~= nil
end

-- Before the first craft, with nothing in the bags and nothing paid, a better
-- recipe may still take the place of the advised one.
local function begun(step, skill, recipe, owned)
    return step.made > 0
        or skill.rank > step.from
        or step.learn and not recipe.learn
        or supplied(recipe, owned)
end

local function keepStep(prices, skill, result, now, open)
    local kept = keptSteps(prices)
    if not kept or result.fallback or result.underWay then
        return
    end
    local recipe = result.recipe or result.guide or result.best
    if open and open.id ~= recipe.id and result.estimated then
        -- The window is about to be read again: the step may only be out of sight.
        return
    end
    local step = result.steps and result.steps[1]
    kept[skill.id] = {
        id = recipe.id,
        from = skill.rank,
        to = math.max(skill.rank + 1, math.floor(result.target)),
        count = math.max(1, math.ceil(step and step.crafts or result.lot)),
        made = 0,
        learn = result.learn ~= nil or nil,
        at = now,
    }
end

-- A step already begun goes on until its last craft while its recipe gives
-- points, also when a cheaper one shows up, when it turns green or when a price
-- is missing: only materials that nobody sells and nobody has end it, or what
-- was gathered for it once there is no more (`most`). Returns the entry to use,
-- the same with the crafts left, and whether it holds a better one back.
local function underWay(prices, asked, best, unpriced)
    local skill, open = asked.skill, asked.open
    local entry = open and (best and best.entries[open.id] or unpriced[open.id])
    if
        not entry
        or not begun(open, skill, entry.recipe, asked.held)
        or best and entry.scarce and not best.scarce and not supplied(entry.recipe, asked.owned)
    then
        return best, best, false
    end
    local rest = best or { compared = 0, costs = {}, resales = {}, entries = {} }
    entry.compared, entry.costs, entry.resales, entry.entries =
        rest.compared, rest.costs, rest.resales, rest.entries
    local first = copy(entry)
    if open.made > 0 or skill.rank == open.from then
        first.lot = open.count - open.made
        first.points = prices.reach(entry.recipe, skill.rank, first.lot, skill.maximum)
    else
        first.lot, first.points = prices.crafts(entry.recipe, skill.rank, open.to - skill.rank)
    end
    if entry.most and entry.most < first.lot then
        first.lot = entry.most
        first.points = prices.reach(entry.recipe, skill.rank, first.lot, skill.maximum)
    end
    first.underWay = true
    return entry, first, entry ~= best
end

-- Where points stop, at the cap, luck would leave crafts without any: only as
-- many are advised as are needed at the very least, and more if it was not enough.
local function withinCap(skill, step)
    if step.to >= skill.maximum then
        local gains = addon.isInteger(step.recipe.gains, 2, 10) and step.recipe.gains or 1
        step.crafts = math.min(step.crafts, math.ceil((skill.maximum - step.from) / gains))
    end
end

-- The guide's recipe when the client did not describe it, from its documented
-- materials: what the comparison knows of a recipe, with the points it was
-- weighed for and its income. The second result is false without every price.
local function documented(prices, asked, seen, makes)
    local skill, guide, saved, owned = asked.skill, asked.guide, asked.saved, asked.owned
    local points = prices.points(skill.rank, skill.maximum)
    local crafts = points * (guide.perPoint or 1)
    if guide.colour then
        crafts, points = prices.crafts({ id = guide.id, difficulty = guide.colour }, skill.rank, points)
    end
    local total, known, scarce = prices:spend(guide.materials, crafts, owned, makes)
    local income, sure = nil, total / points
    local item, least = outputOf(prices.platform, guide)
    if item then
        local worth = known and prices:spend(guide.materials, crafts, nil, makes) or nil
        income = prices:resale(item, crafts * least, owned(item), worth)
        sure, total = (total - income.merchant) / points, total - income.total
    end
    local cost = total / points
    local learn = saved and next(saved) and not saved[guide.id]
    if learn and addon.RecipeOffers then
        cost = cost + addon.RecipeOffers.share(prices, skill, guide.id)
    end
    local row = captured(seen, guide.id)
    return {
        cost = cost,
        crafts = crafts / points,
        easy = row and row.difficulty == "easy" or guide.colour == "easy" or false,
        scarce = scarce,
        sure = sure,
        learn = learn,
        points = points,
        income = income,
    },
        known
end

-- Puts the guide's recipe in place of the best one when it is better all the same.
local function weighGuide(prices, asked, best, rival, known, result)
    local skill, guide, open = asked.skill, asked.guide, asked.open
    if not known then
        result.guideFloor, result.skipped = rival.cost, result.skipped + 1
        -- A green recipe is no answer while another one lacks only a price.
        if best.easy and not rival.easy then
            result.recipe, result.fallback, result.steps = nil, true, nil
        end
        return
    end
    result.guideCost = rival.cost
    result.second = result.second or second(best, best.recipe, guide, rival)
    -- A trip for a few coppers is not worth it, here neither.
    local weighed = copy(rival)
    if rival.learn and not best.recipe.learn and rival.easy == best.easy and rival.scarce == best.scarce then
        weighed.cost = math.max(0, rival.cost) / (1 - prices.trip)
    end
    local stays = open
        and skill.rank > open.from
        and open.id == guide.id
        and not rival.easy
        and not rival.scarce
    if stays or prices.better(weighed, best) then
        result.target = math.min(skill.rank + rival.points, skill.maximum)
        result.recipe, result.resale, result.learn = nil, rival.income, nil
        result.steps = nil
        result.points, result.cost = rival.points, rival.cost
        result.second = { recipe = best.recipe, cost = best.cost }
    end
end

-- One comparison. `asked` is what Choice.compare was asked, with the `owned`
-- count of an item, what is really `held` of it, the `saved` recipes and the
-- step under way (`open`).
local function work(prices, asked)
    local skill, guide, saved, owned = asked.skill, asked.guide, asked.saved, asked.owned
    local seen, estimated = reading(prices.platform, skill, asked.capture, saved)
    local makes = Choice.makes(prices, skill.id, saved)
    local offers = addon.RecipeOffers and addon.RecipeOffers.list(prices, skill, saved, owned) or {}
    local open = asked.open
    local advised = open and captured(seen, open.id)
    local best, skipped, unpriced = prices:cheapest(seen, owned, {
        makes = makes,
        stations = asked.stations,
        only = asked.only,
        open = advised and begun(open, skill, advised, asked.held) and open.id or nil,
        noResale = guide and not outputOf(prices.platform, guide) and not captured(seen, guide.id),
        offers = offers,
        guide = guide and guide.id,
    })
    local first, held
    best, first, held = underWay(prices, asked, best, unpriced)
    if not best then
        return guide and { guide = guide, fallback = true, estimated = estimated, skipped = skipped } or nil
    end
    local result = {
        guide = guide,
        guideCost = guide and best.costs[guide.id],
        best = best.recipe,
        second = second(best, best.recipe, guide),
        cost = best.cost,
        resale = best.resales[best.recipe.id],
        points = best.points,
        lot = best.lot,
        learn = best.recipe.learn,
        ready = best.ready,
        target = math.min(skill.rank + first.points, skill.maximum),
        held = held,
        underWay = first.underWay,
        offers = #offers > 0,
        estimated = estimated,
        skipped = skipped,
    }
    if asked.ahead then
        local options = { makes = makes, stations = asked.stations, only = asked.only }
        result.steps = steps(prices, skill, seen, saved, owned, first, options)
        if result.steps[1] then
            withinCap(skill, result.steps[1])
            result.target = result.steps[1].to
        end
    end
    if guide and best.recipe.id == guide.id then
        return result
    end
    result.recipe = best.recipe
    if not guide or best.entries[guide.id] or first.underWay then
        return result
    elseif saved and saved[guide.id] and not estimated and not captured(seen, guide.id) then
        -- The reading holds every learned recipe that still gives points.
        result.guideDone = true
    elseif guide.materials then
        local rival, known = documented(prices, asked, seen, makes)
        weighGuide(prices, asked, best, rival, known, result)
    end
    return result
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
--- until which rank, the first of them for the recipe chosen, and a step already
--- begun (`openStep`) keeps its recipe (`held`) until its last craft.
--- `only` { key, enough, stock } compares only some recipes (Prices:cheapest);
--- the key changes with what it allows, and its stock is the real one when
--- `stock` counts also what is free to get.
--- Costs are net of `resale`, the income of the recipe shown. When the product
--- of the guide's recipe is unknown, both costs are without it.
function Choice.compare(prices, skill, capture, guide, stock, stations, ahead, only)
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
    local asked = {
        skill = skill,
        capture = capture,
        guide = guide,
        owned = owned,
        held = only and only.stock and Choice.ownedStock(platform, only.stock, Choice.mailOf(prices))
            or owned,
        saved = saved,
        stations = stations,
        ahead = ahead,
        only = only,
    }
    local now = platform and platform:read(platform.api.GetServerTime)
    if not now or type(prices.snapshot) ~= "function" then
        return work(prices, asked)
    end
    local function choose()
        asked.open = ahead and openStep(prices, skill, now) or nil
        local result = work(prices:snapshot(), asked)
        if ahead and result then
            keepStep(prices, skill, result, now, asked.open)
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
    local key = question(prices, skill, guide, stations, ahead, openStep(prices, skill, now), only)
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
