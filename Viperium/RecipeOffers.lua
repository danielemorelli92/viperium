local _, addon = ...
-- The recipes this character could learn now: what a trainer teaches, a
-- merchant sells or somebody auctions, drops included. ProfessionChoice compares them with the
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
-- https://timesaver.gg/tools/wow-forever/professions/cooking (and first-aid), 24
-- December 2026; the items it does not show are matched to the merchant through
-- RecipeSourceData.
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
        { 12226, 15935, 1, 45, 85, 25, "Crispy Bat Wing", "Abigail Shiel", 1420 },
        { 6326, 7752, 1, 45, 85, 40, "Slitherskin Mackerel", "Zansoa", 1411 },
        { 5483, 6413, 20, 60, 100, 140, "Scorpid Surprise", "Grimtak", 1411 },
        { 5484, 6414, 35, 75, 115, 240, "Roasted Kodo Meat", "Wunna Darkmane", 1412 },
        { 6368, 7827, 50, 90, 130, 400, "Rainbow Fin Albacore", "Shankys", 1454 },
        { 5486, 6416, 50, 90, 130, 440, "Strider Stew", "Tari'qa", 1413 },
        { 21099, 25704, 80, 120, 160, 500, "Smoked Sagefish", "Xen'to", 1454 },
        { 5488, 6418, 100, 140, 180, 400, "Crispy Lizard Tail", "Tari'qa", 1413 },
        { 3735, 3398, 125, 175, 215, 1800, "Hot Lion Chops", "Zargh", 1413 },
        { 20075, 24418, 150, 160, 180, 2000, "Heavy Crocolisk Stew", "Ogg'marr", 1445 },
        { 6369, 7828, 175, 190, 210, 2200, "Rockscale Cod", "Shankys", 1454 },
        { 17062, 20916, 175, 215, 255, 2200, "Mithril Head Trout", "Shankys", 1454 },
        { 12231, 15861, 175, 215, 255, 3000, "Jungle Stew", "Nerrist", 1434 },
        { 12232, 15863, 175, 215, 255, 5000, "Carrion Surprise", "Ogg'marr", 1445 },
        { 12229, 15856, 175, 215, 255, 5000, "Hot Wolf Ribs", "Sheendra Tallgrass", 1444 },
        { 21219, 25954, 175, 215, 255, 5000, "Sagefish Delight", "Xen'to", 1454 },
        { 6039, 7213, 175, 215, 255, 5000, "Giant Clam Scorcho", "Kelsey Yance", 1434 },
        { 12239, 15906, 200, 240, 280, 7000, "Dragonbreath Chili", "Ogg'marr", 1445 },
        { 12240, 15910, 200, 240, 280, 7000, "Heavy Kodo Stew", "Kireena", 1443 },
        { 16110, 15933, 225, 265, 305, 12000, "Monster Omelet", "Bale", 1448 },
        { 16111, 15915, 225, 265, 305, 12000, "Spiced Chili Crab", "Uthok", 1434 },
        { 13940, 18239, 225, 265, 305, 16000, "Cooked Glossy Mightfish", "Kelsey Yance", 1434 },
        { 13941, 18241, 225, 265, 305, 16000, "Filet of Redgill", "Kelsey Yance", 1434 },
        { 13942, 18240, 240, 280, 320, 16000, "Grilled Squid", "Gikkix", 1446 },
        { 13943, 18242, 240, 280, 320, 16000, "Hot Smoked Bass", "Kelsey Yance", 1434 },
        { 13945, 18243, 250, 290, 330, 20000, "Nightfin Soup", "Gikkix", 1446 },
        { 13946, 18244, 250, 290, 330, 20000, "Poached Sunscale Salmon", "Gikkix", 1446 },
    },
    [FIRST_AID] = {
        { 16112, 7929, 180, 180, 240, 2200, "Heavy Silk Bandage", "Balai Lok'Wein", 1445 },
        { 16113, 10840, 210, 210, 270, 5000, "Mageweave Bandage", "Balai Lok'Wein", 1445 },
    },
}

-- Cooking recipes that only drop or come from quests: { yellow, grey }.
-- Same source; the Forever ones turn yellow much sooner than the others.
local cookingRanks = {
    [2795] = { 60, 100 },
    [2542] = { 90, 130 },
    [3371] = { 100, 140 },
    [2543] = { 115, 155 },
    [3370] = { 120, 160 },
    [2545] = { 125, 165 },
    [8238] = { 125, 165 },
    [6501] = { 130, 170 },
    [6417] = { 130, 170 },
    [3372] = { 130, 170 },
    [2547] = { 135, 175 },
    [2549] = { 140, 180 },
    [2548] = { 130, 170 },
    [3397] = { 150, 190 },
    [3377] = { 150, 190 },
    [6419] = { 150, 190 },
    [3373] = { 160, 200 },
    [15853] = { 165, 205 },
    [3399] = { 190, 210 },
    [4094] = { 215, 255 },
    [15865] = { 215, 255 },
    [3400] = { 215, 255 },
    [20626] = { 265, 305 },
    [18245] = { 315, 355 },
    [18246] = { 315, 355 },
    [18247] = { 315, 355 },
    [22761] = { 315, 355 },
    [1249957] = { 30, 45 },
    [1249958] = { 105, 125 },
    [1249959] = { 155, 185 },
    [1249960] = { 195, 215 },
    [1249961] = { 220, 250 },
    [1249962] = { 260, 290 },
    [1250142] = { 230, 245 },
    [1250143] = { 280, 310 },
    [1250144] = { 280, 310 },
    [1250145] = { 280, 310 },
    [1250146] = { 285, 315 },
    [1250147] = { 280, 310 },
    [1250148] = { 280, 310 },
    [1250149] = { 280, 310 },
    [1250150] = { 280, 310 },
    [1250151] = { 200, 210 },
    [1250152] = { 280, 310 },
    [1250153] = { 230, 245 },
    [1250154] = { 115, 150 },
    [1250155] = { 195, 207 },
    [1250156] = { 35, 75 },
    [1250157] = { 80, 95 },
    [1250158] = { 280, 310 },
    [1252566] = { 125, 165 },
    [1319313] = { 245, 255 },
}

-- Recipes on a cooldown of days: no use for leveling. Transmutes, Mooncloth.
local cooldowns = { [18560] = true, [25146] = true, [11479] = true, [11480] = true, [17187] = true }
for spell = 17559, 17566 do
    cooldowns[spell] = true
end

-- Spells from here on are Forever's own, with ranks unlike the others'.
local FOREVER = 1000000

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
    for spell, row in pairs(cookingRanks) do
        ranks[spell] = row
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

-- The likely yellow and grey rank of a recipe nobody documented, from what the
-- recipes trainers teach at a similar rank do: the middle one of the nearest
-- five. Within a profession the distances change slowly with the rank.
local likelyRanks = {}

local function likely(skill, rank)
    local known = likelyRanks[skill * 1000 + rank]
    if known then
        return known[1], known[2]
    end
    local rows = {}
    for _, row in ipairs((addon.TrainerRecipes or {})[skill] or {}) do
        rows[#rows + 1] = row
    end
    if #rows < 5 then
        return nil
    end
    table.sort(rows, function(a, b)
        local first, second = math.abs(a[2] - rank), math.abs(b[2] - rank)
        return first < second or first == second and a[1] < b[1]
    end)
    local near = { unpack(rows, 1, 5) }
    table.sort(near, function(a, b)
        local first, second = a[4] - a[2], b[4] - b[2]
        return first < second or first == second and a[1] < b[1]
    end)
    local middle = near[3]
    known = { rank + middle[3] - middle[2], rank + middle[4] - middle[2] }
    likelyRanks[skill * 1000 + rank] = known
    return known[1], known[2]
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
            yellow, grey = nil, nil
            if row.spell < FOREVER then
                yellow, grey = likely(skill.id, row.rank)
            end
            if not grey then
                return nil
            end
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

--- A learned recipe at a rank nobody read yet, as a profession reading has
--- it, nil when it gives no more points or nothing tells its ranks. `saved` is
--- the profile's copy, `older` its row in a reading of a few ranks ago.
function Offers.known(platform, skill, spell, saved, older)
    local seen = describe(platform, spell)
    local output = type(saved) == "table" and saved.output
    if not seen and output and output.materials then
        seen = {
            item = output.item,
            outputMinimum = output.minimum,
            outputMaximum = output.maximum,
            materials = output.materials,
            gates = output.requirements and "gated" or "clear",
            requirementObservation = { listKnown = true, values = {} },
        }
    end
    if not seen or not seen.materials then
        return nil
    end
    -- What the client says of the grey rank comes before the documents.
    local yellow, grey = Offers.ranks(spell)
    yellow = addon.RewardRecipeMaterials.orangeEnd(spell) or yellow
    local native = addon.isInteger(seen.grey, 2, 1000) and seen.grey or older and older.grey
    if addon.isInteger(native, 2, 1000) then
        grey = native
    end
    local colour
    if grey then
        yellow = yellow and yellow < grey and yellow or math.max(1, grey - 30)
        colour = skill.rank < yellow and "optimal" or skill.rank < (yellow + grey) / 2 and "medium" or "easy"
        if skill.rank >= grey then
            return nil
        end
    else
        colour = older and older.difficulty
    end
    if not colour then
        return nil
    end
    local recipe = addon.copy(seen)
    recipe.id, recipe.name = spell, seen.name or type(saved) == "table" and saved.name or nil
    recipe.difficulty, recipe.yellow, recipe.grey = colour, grey and yellow, grey
    recipe.skillUpConfirmed = true
    return recipe.name and recipe or nil
end

-- What the client says of the pattern items of a profession, kept once read.
local readings = setmetatable({}, { __mode = "k" })

local function reading(platform, item)
    local cache = readings[platform] or {}
    readings[platform] = cache
    if cache[item] == nil then
        local recipe = addon.RecipeItemReader and addon.RecipeItemReader.read(platform, item)
        -- Without the rank the item is still loading.
        if not recipe or not recipe.rank then
            return nil
        end
        cache[item] = recipe
    end
    return cache[item]
end

-- Somebody else's pattern is gone soon: an older price is no advice.
Offers.auctionAge = 2 * 86400

-- What the auction house asks for a pattern, nil when it is not on sale or
-- nobody looked lately.
local function onSale(prices, item)
    local row = prices:auction(item)
    return row and row.quantity ~= 0 and row.age <= Offers.auctionAge and row.price or nil
end

-- After a look that found none, how long before looking again is worth it.
Offers.lookAgain = 12 * 3600

--- Whether the auction house may spare the trip to who gives a pattern:
--- { price } when it is on sale, {} when nobody looked lately. Nil for a bound
--- pattern, one the client has not loaded yet, or one just not found.
function Offers.market(prices, item)
    if not addon.Profile.id(item) or not prices:tradeable(item) then
        return nil
    end
    local price = onSale(prices, item)
    if price then
        return { price = price }
    end
    local looked = prices:looked(item)
    return not (looked and looked < Offers.lookAgain) and {} or nil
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
        addon.breathe()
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
        local owned = row.pattern and stock and stock(row.pattern)
        if addon.isInteger(owned, 1, 10000000) then
            add(row, { source = "owned", cost = 0, seen = true, pattern = row.pattern })
            return
        end
        local price = row.pattern and prices:pattern(row.pattern)
        local vendor = price or row.cost
        local auction = row.pattern and onSale(prices, row.pattern)
        if auction and (not vendor or auction < vendor) then
            add(row, { source = "auction", cost = auction, seen = true, pattern = row.pattern })
        elseif vendor and row.place then
            add(row, {
                source = "vendor",
                cost = vendor,
                seen = price ~= nil and price ~= false,
                pattern = row.pattern,
                place = row.place,
            })
        end
    end
    -- The other patterns, drops above all: only while somebody sells them, or
    -- when the character already owns one.
    local member = prices.core.roster and prices.core.roster.members[prices.core.character]
    local level = member and member.level
    local bySpell = {}
    local readable = readings[platform] or {}
    for _, item in ipairs((addon.RecipeItems or {})[skill.id] or {}) do
        addon.breathe()
        -- Learned recipes and documented patterns are not looked up again.
        local before = readable[item]
        local open = not soldByItem[item] and not (before and saved[before.spell])
        local owned = open and stock and stock(item)
        owned = addon.isInteger(owned, 1, 10000000)
        local recipe = open and (owned or onSale(prices, item)) and reading(platform, item)
        if
            recipe
            and recipe.profession == skill.id
            and not recipe.restricted
            and not cooldowns[recipe.spell]
            and (owned or recipe.transferable ~= false)
            and not (recipe.level and level and level < recipe.level)
        then
            bySpell[recipe.spell] = { pattern = item, spell = recipe.spell, rank = recipe.rank }
        end
    end
    for _, row in ipairs(sold[skill.id] or {}) do
        buy(row)
    end
    for _, row in pairs(bySpell) do
        addon.breathe()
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
