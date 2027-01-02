local _, addon = ...
-- Learning and vendor prices, read by ProfessionCosts.lua.
--
-- Learning prices known before the first visit, in copper and without any
-- reputation discount: what a Forever trainer asks for a recipe (by spell)
-- and a merchant for a pattern (by item). Read on 23 December 2026 from
--   https://classicwowforever.com/professions/<profession>/leveling/
--   https://timesaver.gg/tools/wow-forever/professions/<profession>
-- which agree wherever both list a price. The blacksmithing and tailoring
-- trainer prices those two miss come from https://stillsixty.com and
-- https://theforeverera.com, which show them 10% below the base, and the seven
-- merchant recipes at the end of the list from prices observed in Forever by
-- the DungeonsForever addon, brought back to the base the same way.
-- Checked in game on the same day:
-- Nightscape Pants 36 silver and the Artisan rank 4 gold 50 silver, both 10%
-- below the listed price. A recipe without a published price is not here:
-- item 16224 is a drop, spell 1231583 comes from a quest.
-- Private.learningCost replaces these with the price seen in game.

local recipes = {
    -- Leatherworking
    [3756] = 150,
    [2165] = 250,
    [7135] = 400,
    [3780] = 750,
    [7151] = 1200,
    [7156] = 2400,
    [10487] = 2000,
    [10548] = 4000,
    [19058] = 5000,
    -- Alchemy
    [2331] = 100,
    [2334] = 250,
    [3171] = 500,
    [3173] = 1500,
    [3452] = 5000,
    [11449] = 6500,
    [11448] = 9000,
    [11460] = 5000,
    -- Blacksmithing
    [3320] = 100,
    [2661] = 100,
    [19666] = 100,
    [2668] = 300,
    [2666] = 200,
    [9985] = 250,
    [2672] = 500,
    [3501] = 1000,
    [9928] = 5000,
    [7223] = 1000,
    [9931] = 5000,
    [9959] = 15000,
    [9968] = 20000,
    [2674] = 1000,
    [8768] = 250,
    [3506] = 1000,
    [16640] = 10000,
    [9961] = 15000,
    [10001] = 15000,
    [19669] = 10000,
    -- Enchanting
    [14293] = 50,
    [7426] = 100,
    [7457] = 250,
    [7795] = 1000,
    [14807] = 200,
    [13501] = 1500,
    [13628] = 2500,
    [13661] = 3600,
    [13702] = 4000,
    [13746] = 4200,
    [13815] = 4400,
    [13836] = 4600,
    [13858] = 4800,
    -- Engineering
    [3922] = 115,
    [7430] = 150,
    [3923] = 130,
    [3929] = 250,
    [3931] = 250,
    [3973] = 300,
    [3938] = 450,
    [3978] = 475,
    [3942] = 500,
    [3953] = 600,
    [3955] = 750,
    [12585] = 1000,
    [12590] = 1000,
    [12589] = 1300,
    [12591] = 1500,
    [12599] = 1800,
    [12619] = 2400,
    [19788] = 4000,
    -- Tailoring
    [2385] = 50,
    [8776] = 50,
    [2397] = 200,
    [2964] = 100,
    [2402] = 250,
    [3839] = 500,
    [8760] = 600,
    [3871] = 500,
    [3865] = 1000,
    [12053] = 5000,
    [18402] = 10000,
    [3848] = 500,
    [6690] = 1000,
    [8764] = 900,
    [8770] = 1000,
    [12048] = 4000,
    [12061] = 2500,
    [18401] = 10000,
}

local patterns = {
    [15725] = 12000, -- Wicked Leather Gauntlets
    [15756] = 22000, -- Runic Leather Headband
    [13477] = 12000, -- Superior Mana Potion
    [8030] = 10000, -- Ebon Shiv
    [20754] = 10000, -- Lesser Mana Oil
    [16217] = 12000, -- Enchant Shield - Greater Stamina
    [16243] = 22000, -- Runed Arcanite Rod
    [16042] = 12000, -- Thorium Widget
    [16047] = 16000, -- Thorium Tube
    [14488] = 20000, -- Runecloth Boots
    [254124] = 100000, -- Runecloth Cuffs
    [275580] = 75000, -- Venomspew Gloves
    [275581] = 75000, -- Venomspew Cord
    [275582] = 75000, -- Venomspew Footpads
    [9303] = 8000, -- Philosopher's Stone
    [251468] = 100000, -- Bold Dirk
    [12819] = 16000, -- Ornate Thorium Handaxe
    [11039] = 800, -- Enchant Cloak - Minor Agility
    [11101] = 2500, -- Enchant Bracer - Lesser Strength
    [14472] = 12000, -- Runecloth Cloak
    [19215] = 22000, -- Wisdom of the Timbermaw
}

-- Supplies every trade merchant sells without a limit, in copper for one
-- unit and without any reputation discount. Read on 24 December 2026 from
--   https://wowcalc.net/en/forever/wiki/vendors/thunder-bluff
--   https://wowcalc.net/en/forever/wiki/vendors/ironforge
--   https://www.wow-professions.com/forever/npc/lardan (item IDs)
-- Silken Thread is 4 silver 50 copper in game with the 10% discount.
-- A price seen at a merchant replaces these (AuctionPrices.vendor).
local supplies = {
    [2320] = 10, -- Coarse Thread
    [2321] = 100, -- Fine Thread
    [4291] = 500, -- Silken Thread
    [8343] = 2000, -- Heavy Silken Thread
    [14341] = 5000, -- Rune Thread
    [4289] = 50, -- Salt
    [2324] = 25, -- Bleach
    [2325] = 1000, -- Black Dye
    [2604] = 50, -- Red Dye
    [2605] = 100, -- Green Dye
    [4340] = 350, -- Gray Dye
    [4341] = 500, -- Yellow Dye
    [4342] = 2500, -- Purple Dye
    [6260] = 50, -- Blue Dye
    [6261] = 1000, -- Orange Dye
    [10290] = 2500, -- Pink Dye
    [2880] = 100, -- Weak Flux
    [3466] = 2000, -- Strong Flux
    [3857] = 500, -- Coal
    [4399] = 200, -- Wooden Stock
    [4400] = 2000, -- Heavy Stock
    [3371] = 4, -- Empty Vial
    [3372] = 40, -- Leaded Vial
    [8925] = 500, -- Crystal Vial
    [18256] = 6000, -- Imbued Vial
    [2678] = 2, -- Mild Spices
    [2692] = 40, -- Hot Spices
    [3713] = 160, -- Soothing Spices
    [159] = 5, -- Refreshing Spring Water
    [4470] = 38, -- Simple Wood
    [11291] = 4500, -- Star Wood
    [6217] = 124, -- Copper Rod
    -- From the merchants of food, reagents and the trades, seen on Forever by
    -- ForeverDB 0.97.1 (REFERENCES.md, "Merchants").
    [1179] = 25, -- Ice Cold Milk
    [1205] = 100, -- Melon Juice
    [1645] = 400, -- Moonberry Juice
    [1708] = 200, -- Sweet Nectar
    [8766] = 800, -- Morning Glory Dew
    [2594] = 1500, -- Flagon of Dwarven Honeymead
    [2596] = 120, -- Skin of Dwarven Stout
    [2723] = 50, -- Bottle of Dalaran Noir
    [4536] = 5, -- Shiny Red Apple
    [4605] = 25, -- Red-speckled Mushroom
    [3030] = 2, -- Razor Arrow
    [6530] = 100, -- Nightcrawlers
    [10284] = 200, -- Simple Flour
    [10647] = 2000, -- Engineer's Ink
    [10648] = 500, -- Blank Parchment
    [16583] = 10000, -- Demonic Figurine
    [17034] = 200, -- Maple Seed
    [17035] = 400, -- Stranglethorn Seed
    [18567] = 150000, -- Elemental Flux
    [247786] = 10, -- Mote of Magic
    [272941] = 200000, -- Thick Logs
}

-- Rank training of a crafting profession, by the cap it unlocks.
local ranks = { [150] = 500, [225] = 5000, [300] = 50000 }

-- The client lists a rank as "Artisan Leatherworking", in English also in
-- the Italian client (seen in game on 1.60.1).
local rankNames = { [150] = "Journeyman", [225] = "Expert", [300] = "Artisan" }

local professions = {
    [164] = "Blacksmithing",
    [165] = "Leatherworking",
    [171] = "Alchemy",
    [197] = "Tailoring",
    [202] = "Engineering",
    [333] = "Enchanting",
}

addon.ProfessionCostsData = {
    recipes = recipes,
    patterns = patterns,
    supplies = supplies,
    ranks = ranks,
    rankNames = rankNames,
    professions = professions,
}
