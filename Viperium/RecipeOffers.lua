local _, addon = ...
-- The recipes this character could learn now: what a trainer teaches, a
-- merchant sells or somebody auctions. ProfessionChoice compares them with the
-- learned ones, with the price of learning on top.
--
-- The client describes the recipe itself (product, materials, tools): only a
-- recipe it describes is offered. Where it is learned, its ranks and its price
-- come from TrainerRecipes, the leveling routes and the merchants visited.
local Offers = {}
addon.RecipeOffers = Offers

local LEATHERWORKING, FIRST_AID = 165, 129
-- From this rank only the trainers of the last rank are sure to teach it.
local ARTISAN = 200
-- Leatherworking recipes of the last trainers although their rank is lower.
local ARTISAN_LEATHER = 180

-- Patterns outside the leveling routes, with their documented ranks:
-- pattern item, spell, rank, first yellow, grey, copper, name, merchant, map.
-- https://timesaver.gg/tools/wow-forever/professions/cooking (and first-aid)
local patterns = {
    [185] = {
        { 6325, 7751, 1, 45, 85, 40, "Brilliant Smallfish", "Sewa", 1456 },
        { 6892, 8607, 40, 80, 120, 250, "Smoked Bear Meat", "Andrew Hilbert", 1421 },
        { 6328, 7753, 50, 90, 130, 400, "Longjaw Mud Snapper", "Naal", 1456 },
        { 6330, 7755, 100, 140, 180, 1200, "Bristle Whisker Catfish", "Naal", 1456 },
        { 3682, 3376, 130, 170, 210, 1600, "Curiously Tasty Omelet", "Keena", 1417 },
        { 12228, 15855, 175, 215, 255, 5000, "Roast Raptor", "Ogg'marr", 1445 },
        { 18046, 22480, 225, 265, 305, 12000, "Tender Wolf Steak", "Dirge", 1446 },
        { 13939, 18238, 225, 265, 305, 16000, "Spotted Yellowtail", "Gikkix", 1446 },
    },
    [FIRST_AID] = {
        { 16112, 7929, 180, 180, 240, 2200, "Heavy Silk Bandage", "Balai Lok'Wein", 1445 },
        { 16113, 10840, 210, 210, 270, 5000, "Mageweave Bandage", "Balai Lok'Wein", 1445 },
    },
}

local ranks, trained, sold, soldByItem

-- { [spell] = { yellow, grey } }, { [spell] = { cost, name } } and the
-- documented patterns { [skill] = { rows } }, built on the first request.
local function build()
    ranks, trained, sold, soldByItem = {}, {}, {}, {}
    for _, rows in pairs(addon.TrainerRecipes or {}) do
        for _, row in ipairs(rows) do
            ranks[row[1]] = { row[3], row[4] }
            trained[row[1]] = { cost = row[5], name = row[6] }
        end
    end
    local function pattern(skill, row)
        sold[skill] = sold[skill] or {}
        if not soldByItem[row.pattern] then
            soldByItem[row.pattern] = row
            table.insert(sold[skill], row)
        end
    end
    for skill, rows in pairs(patterns) do
        for _, row in ipairs(rows) do
            ranks[row[2]] = { row[4], row[5] }
            pattern(skill, {
                pattern = row[1],
                spell = row[2],
                rank = row[3],
                cost = row[6],
                name = row[7],
                place = { npc = row[8], map = row[9] },
            })
        end
    end
    for _, row in ipairs(addon.ProfessionRoutes.patterns()) do
        pattern(row.skill, row)
    end
    for _, row in ipairs(addon.RewardRecipeMaterials.leatherworkingPatterns()) do
        local grey = addon.FarmLeatherworkingSlice.firstGray[row.spell]
        ranks[row.spell] = grey and { addon.RewardRecipeMaterials.orangeEnd(row.spell), grey } or nil
        pattern(LEATHERWORKING, row)
    end
end

--- The documented yellow and grey rank of a recipe, nil when unknown.
function Offers.ranks(spell)
    if not ranks then
        build()
    end
    local row = ranks[spell]
    if row then
        return row[1], row[2]
    end
end

--- What a trainer asks for a recipe, as published, and its English name.
function Offers.trained(spell)
    if not trained then
        build()
    end
    local row = trained[spell]
    if row then
        return row.cost, row.name
    end
end

--- Every taught recipe: { [spell] = English name }.
function Offers.names()
    if not trained then
        build()
    end
    local names = {}
    for spell, row in pairs(trained) do
        names[spell] = row.name
    end
    return names
end

--- Adds the documented patterns to `ids`; a merchant's price is remembered
--- for them, and so is the auction one.
function Offers.patterns(ids)
    if not soldByItem then
        build()
    end
    for item in pairs(soldByItem) do
        ids[item] = true
    end
    return ids
end

local function trainer(skill, rank, capital, faction)
    local advice = addon.ProfessionAdvice
    if skill == FIRST_AID and rank >= 225 then
        local route = advice.rankRoute(skill, 225, faction)
        return route and route.source
    end
    local last = rank >= (skill == LEATHERWORKING and ARTISAN_LEATHER or ARTISAN)
    return advice.recipeTrainer(skill, last and 225 or rank, nil, capital)
        or advice.seniorTrainer(skill)
        or advice.recipeTrainer(skill, 1, nil, capital)
end

-- The points a recipe can still give before it turns green, which share the
-- price of learning it.
local function shared(skill, yellow, grey)
    local green = math.floor((yellow + grey) / 2)
    return math.max(1, math.min(Offers.span, green - skill.rank, skill.maximum - skill.rank))
end

--- What learning adds to each point of a taught recipe that the client does
--- not describe, 0 when its price is unknown.
function Offers.share(prices, skill, spell)
    local private = prices.core.private
    local cost = private and type(private.learningCost) == "function" and private:learningCost(spell)
        or addon.ProfessionCosts.recipe(spell)
    local yellow, grey = Offers.ranks(spell)
    return cost and grey and cost / shared(skill, yellow, grey) or 0
end

-- What the client says of a recipe never changes, except for the tools at
-- hand: a reading is kept once it is complete and asks for no missing tool.
local described = setmetatable({}, { __mode = "k" })

local function describe(platform, spell)
    local cache = described[platform] or {}
    described[platform] = cache
    if cache[spell] then
        return cache[spell]
    end
    local recipe = addon.RecipeReader.describe(platform, spell)
    if not recipe or not recipe.materials then
        return nil
    end
    for _, requirement in ipairs(recipe.requirementObservation.values) do
        -- Enum.RecipeRequirementType.SpellFocus = 0
        if requirement.category ~= 0 and requirement.met ~= true then
            return recipe
        end
    end
    cache[spell] = recipe
    return recipe
end

-- The recipe as ProfessionChoice compares it, or nil when it is still too
-- hard, already green at this rank, or unknown to the client.
local function offer(platform, skill, row, learn)
    if skill.rank < row.rank then
        return nil
    end
    local yellow, grey = Offers.ranks(row.spell)
    local seen
    if not grey then
        seen = describe(platform, row.spell)
        grey = seen and seen.grey
        yellow = addon.RewardRecipeMaterials.orangeEnd(row.spell)
        if not addon.isInteger(grey, skill.rank + 1, 1000) then
            return nil
        end
        -- As AuctionPrices: 30 ranks from yellow to grey is the usual distance.
        yellow = yellow or math.max(row.rank, grey - 30)
    end
    local green = (yellow + grey) / 2
    if skill.rank >= green then
        return nil
    end
    seen = seen or describe(platform, row.spell)
    if not seen then
        return nil
    end
    local recipe = addon.copy(seen)
    recipe.name = seen.name or row.name
    recipe.difficulty = skill.rank < yellow and "optimal" or "medium"
    recipe.yellow, recipe.grey = yellow, grey
    recipe.skillUpConfirmed = true
    recipe.learn = learn
    learn.points = shared(skill, yellow, grey)
    learn.rank = row.rank
    return recipe.name and recipe or nil
end

-- A recipe is replaced by a better one sooner or later: its price is never
-- spread over more points than these.
Offers.span = 20

--- The recipes to compare for { id, rank, maximum }. `saved` holds the learned
--- ones, by spell: without it nobody knows what is missing. `stock` counts an
--- item. Each is a recipe of a profession reading plus `learn` = { source =
--- "trainer" | "vendor" | "auction" | "owned", cost, seen, pattern, place,
--- points, rank }.
function Offers.list(prices, skill, saved, stock)
    local platform = prices.platform
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    if not saved or not next(saved) or faction ~= "Horde" then
        return {}
    end
    if not sold then
        build()
    end
    local private = prices.core.private
    local capital = addon.RewardRecipeMaterials.preferredCapital(platform)
    local result, taken = {}, {}
    local function add(row, learn)
        local recipe = not saved[row.spell] and not taken[row.spell] and offer(platform, skill, row, learn)
        if recipe then
            taken[row.spell] = true
            result[#result + 1] = recipe
        end
    end
    for _, row in ipairs((addon.TrainerRecipes or {})[skill.id] or {}) do
        local spell, rank, cost, seen = row[1], row[2], row[5], false
        if skill.rank >= rank and not saved[spell] then
            if private and type(private.learningCost) == "function" then
                cost, seen = private:learningCost(spell)
            end
            local place = trainer(skill.id, rank, capital, faction)
            if place and cost then
                add(
                    { spell = spell, rank = rank, name = row[6] },
                    { source = "trainer", cost = cost, seen = seen, place = place }
                )
            end
        end
    end
    local function buy(row)
        if skill.rank < row.rank or saved[row.spell] then
            return
        end
        local owned = stock and stock(row.pattern)
        if addon.isInteger(owned, 1, 10000000) then
            add(row, { source = "owned", cost = 0, seen = true, pattern = row.pattern })
            return
        end
        local price = prices:pattern(row.pattern)
        local vendor = price or row.cost
        local auction = prices:auction(row.pattern)
        auction = auction and auction.quantity ~= 0 and auction.price or nil
        if auction and (not vendor or auction < vendor) then
            add(row, { source = "auction", cost = auction, seen = true, pattern = row.pattern })
        elseif vendor and row.place then
            add(row, {
                source = "vendor",
                cost = vendor,
                seen = price ~= nil,
                pattern = row.pattern,
                place = row.place,
            })
        end
    end
    for _, row in ipairs(sold[skill.id] or {}) do
        buy(row)
    end
    -- Patterns met at a merchant, whatever they are.
    for item, row in pairs(prices:soldPatterns()) do
        if row.skill == skill.id and not soldByItem[item] then
            buy({
                pattern = item,
                spell = row.spell,
                rank = row.rank or 1,
                place = row.npc and { npc = row.npc, map = row.map } or nil,
            })
        end
    end
    table.sort(result, function(a, b)
        return a.id < b.id
    end)
    return result
end
