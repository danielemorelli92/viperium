local _, addon = ...
local Choice = {}
addon.ProfessionChoice = Choice

local copy, Pairs = addon.copy, addon.ProfessionPairs
local COOKING, MINING = 185, 186

-- The one recipe the addon recommends for the next skill points. Home, the
-- profession cards, the guide page and Guidami all ask here, so they never
-- name different recipes. The addon works it out from the character: rank,
-- learned recipes, bags and bank, prices, income of the crafts, recipes still
-- to learn with the price of learning them (RecipeOffers). The recipe of the
-- online guides (`guide`) is one candidate like the others. It is followed
-- only when nothing can be worked out, and the page then says so.

-- A recipe is proposed for five points at most before choosing again: its
-- colour, and so its cost, changes with the rank.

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

-- What waits in the mail, bought in the auction house or sent by others.
local function mailOf(prices)
    local private = prices.core and prices.core.private
    return private and type(private.mailStock) == "function" and private:mailStock() or nil
end

-- Bags, bank and mail together: what is there is not to be bought again. The
-- second result are the units in the mail.
local function ownedStock(platform, stock, mail)
    local api = platform and platform.api
    local count = api and (api.C_Item and api.C_Item.GetItemCount or api.GetItemCount)
    return function(id)
        local all = count and platform:read(count, id, true)
        all = addon.isInteger(all, 0, 10000000) and all or nil
        -- Most of what is asked, the patterns above all, is nowhere: once is enough.
        local bags = all == 0 and 0 or stock(id)
        bags = addon.isInteger(bags, 0, 10000000) and bags or nil
        local held = bags and all and math.max(bags, all) or bags or all
        local waiting = held and mail and mail(id, bags) or 0
        return held and held + waiting, waiting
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

-- Three lesser essences for a greater one and back, by using them: no
-- profession needed. Item pages of https://db.icy-veins.com/wow-forever/items/
-- 10939, 11174 and 16202. Shards do not combine (10978).
local essences = { { 10938, 10939 }, { 10998, 11082 }, { 11134, 11135 }, { 11174, 11175 }, { 16202, 16203 } }

-- What this character can make of its materials: the recipes of the profession,
-- those of its other ones (Mining smelts for Blacksmithing), the essences.
local function allMakes(prices, skillID, saved)
    local result = {}
    for item, make in pairs(prices.makes(skillID, saved)) do
        result[item] = make
    end
    local profiles = prices.core and prices.core.profiles
    local profile = profiles
        and type(profiles.localProfile) == "function"
        and profiles:localProfile(prices.core.character)
    for _, row in ipairs(profile and profile.professions and profile.professions.values or {}) do
        local group = row.id ~= skillID and profile.recipes and profile.recipes[row.id]
        for item, make in pairs(group and prices.makes(row.id, group.values) or {}) do
            if not result[item] then
                result[item] = { quantity = make.quantity, materials = make.materials, skill = row.id }
            end
        end
        if row.id == MINING and skillID ~= MINING then
            Pairs.smelts(row.rank, result)
        end
    end
    for _, pair in ipairs(essences) do
        local lesser, greater = pair[1], pair[2]
        result[greater] = result[greater] or { quantity = 1, materials = { { lesser, 3 } }, swap = true }
        result[lesser] = result[lesser] or { quantity = 3, materials = { { greater, 1 } }, swap = true }
    end
    return result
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

-- Ranks for which an old reading still tells the colour of a recipe nobody
-- documented.
local FRESH = 5

-- The recipes that still give points at this rank. The reading of the
-- profession window made at this rank, else what the saved recipes and the
-- ranks known for them say (second result true).
local function reading(platform, skill, capture, saved)
    if current(skill, capture) then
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
    local makes = allMakes(prices, skill.id, saved)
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
    local saved = savedRecipes(prices, skill.id)
    local count, counts = ownedStock(platform, stock, mailOf(prices)), {}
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

--- What the learned recipes can turn into the materials of the guided batch,
--- and where the others come from: { makes, worth(item, make), vendor(item, units),
--- place(item) }. `worth` is false when selling the materials and buying the
--- result costs less. A missing price refuses nothing. `part` says for how many
--- crafts buying the materials that lack pays (AuctionPrices.worthMaking), `bank`
--- counts what the client remembers of a bank never read. `vendor` is true for what
--- a merchant sells at the best price, or alone in that number, `place` is the
--- caller's: { map, text } of a material to gather.
function Choice.conversion(prices, skillID, place)
    if not prices then
        return { place = place }
    end
    local platform = prices.platform
    return {
        place = place,
        part = function(item, make, crafts, owned)
            -- What the player gathers is not made of bought materials.
            local gathered = addon.GatheringAdvisor and addon.GatheringAdvisor.source(item) ~= nil
            return prices:worthMaking(item, make, crafts, owned, not gathered)
        end,
        bank = function(item)
            local count = platform.api.C_Item and platform.api.C_Item.GetItemCount
                or platform.api.GetItemCount
            local bags, all = Choice.bagCount(platform, item), count and platform:read(count, item, true)
            if addon.isInteger(bags, 0, 10000000) and addon.isInteger(all, bags, 10000000) then
                return all - bags
            end
        end,
        vendor = function(item, units)
            local unit = prices:purchase(item, units)
            return unit and unit.source == "vendor" or false
        end,
        makes = prices.makes(skillID, savedRecipes(prices, skillID)),
        worth = function(item, make)
            local result, value = prices:unit(item), 0
            -- Nobody sells it: there is nothing to buy instead.
            if not result or result.quantity == 0 then
                return true
            end
            for _, row in ipairs(make.materials) do
                value = value + prices:value(row[1]) * row[2]
            end
            return value <= result.price * make.quantity
        end,
    }
end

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
    local difficulty, places = stage.difficulty, addon.GatheringPlaces
    local skills, caught = { [356] = fishing.rank }, {}
    -- Any fish within reach, not only the one of the stage.
    local function fished(id)
        if caught[id] == nil then
            local place = id ~= stage.raw
                and places
                and places.material(id, level, skills, prices.core.fieldData)
            caught[id] = id == stage.raw or place and place.kind == "fish" or false
        end
        return caught[id]
    end
    local choice = Choice.compare(prices, skill, capture, {
        id = stage.spell,
        name = stage.batch.name,
        materials = { { stage.raw, 1 } },
        colour = skill.rank < difficulty[2] and "optimal"
            or skill.rank < difficulty[3] and "medium"
            or "easy",
    }, function(id)
        return free and fished(id) and PLENTY or stock(id)
    end, true, true)
    if not choice then
        return step
    end
    choice.fished = free
    return step, choice.recipe and batch(skill, choice, stock) or nil, choice
end

--- { { item, quantity } } of a step with `reagents`.
function Choice.rows(result)
    local rows = {}
    for index, reagent in ipairs(result and result.reagents or {}) do
        rows[index] = { reagent.id, reagent.need }
    end
    return rows
end

-- Marks as `own` the bars whose ore this character can dig: they are smelted,
-- not looked for or bought finished. True when the item needs no auction.
local function markOwn(prices, makes, place, item, depth)
    local make = depth > 0 and makes[item]
    if not make or make.skill ~= MINING then
        local unit = prices:unit(item)
        return unit and unit.source == "vendor" or place(item) ~= nil
    end
    local own = true
    for _, row in ipairs(make.materials) do
        own = markOwn(prices, makes, place, row[1], depth - 1) and own
    end
    make.own = own or nil
    return own
end

--- What is left to do for a batch of { { item, quantity } }: the
--- AuctionPrices.plan with bags, bank and mail, plus `bank` and `mail` =
--- { [item] = units to take from there } and `sources` = { [item] = "vendor" | "gather" |
--- "auction" }. `place(item)` says whether a material can be gathered and
--- `bought(item)`, when given, whether the player chose to buy it all the same
--- (`chosen` = { [item] = true }).
function Choice.plan(prices, skillID, materials, crafts, stock, place, bought)
    local owned = ownedStock(prices.platform, stock, mailOf(prices))
    local makes = allMakes(prices, skillID, savedRecipes(prices, skillID))
    local chosen = {}
    for _, row in ipairs(materials) do
        if bought and bought(row[1]) then
            chosen[row[1]], makes[row[1]] = true, nil
        elseif makes[row[1]] then
            markOwn(prices, makes, place, row[1], 3)
        end
    end
    local plan = prices:plan(materials, crafts, owned, makes)
    plan.bank, plan.mail, plan.sources, plan.chosen = {}, {}, {}, chosen
    for id, units in pairs(plan.used) do
        local bags = stock(id)
        if addon.isInteger(bags, 0, units - 1) then
            local all, waiting = owned(id)
            local mail = math.max(0, units - (all - waiting))
            plan.mail[id] = mail > 0 and mail or nil
            plan.bank[id] = units - mail > bags and units - mail - bags or nil
        end
    end
    for _, row in ipairs(plan.missing) do
        local unit = prices:purchase(row[1], row[2])
        plan.sources[row[1]] = unit and unit.source == "vendor" and "vendor"
            or not chosen[row[1]] and place(row[1]) and "gather"
            or "auction"
    end
    return plan
end

--- The recommended recipe in short, for Home and the profession cards:
--- { id, name, item, learn, materials, crafts }. `learn` is true when it must be learned first.
--- `progress` is the RewardRecipeMaterials.progress of the profession.
function Choice.summary(core, skill, faction, profile, progress, capture)
    local platform, prices = core.platform, core.prices
    local function stock(id)
        return Choice.bagCount(platform, id)
    end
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
            title = choice.held and L.priceHeldTitle or L.priceCheapestTitle,
            hint = choice.held and L.priceHeld or choice.offers and L.priceCheapestAll or L.priceCheapestThis,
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
