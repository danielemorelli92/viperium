local _, addon = ...
-- Guided batches, recipes, merchants and capitals, read by RewardRecipeMaterials.lua.

-- https://www.wowhead.com/forever/profession-leveling-guides/leatherworking?guide=5
-- Individual spell rows supply difficulty bands. This list suggests recipes
-- to verify; only the profession reader can confirm a learned craft.
local leatherworking = {
    { 1, 2881, "Light Leather", "known" },
    { 30, 2152, "Light Armor Kit", "known" },
    { 40, 3756, "Embossed Leather Gloves", "trainer" },
    { 75, 2165, "Medium Armor Kit", "trainer" },
    { 90, 7135, "Dark Leather Pants", "trainer" },
    { 125, 3780, "Heavy Armor Kit", "trainer" },
    { 150, 7151, "Barbaric Shoulders", "trainer" },
    { 165, 7156, "Guardian Gloves", "trainer" },
    { 185, 10487, "Thick Armor Kit", "trainer" },
    { 205, 10548, "Nightscape Pants", "trainer" },
    { 225, 19058, "Rugged Armor Kit", "trainer" },
    { 235, 19049, "Wicked Leather Gauntlets", "vendor", 15725, "Werg Thickblade" },
    { 255, 19071, "Wicked Leather Headband", "drop", 15744, "Jadefire Trickster" },
    -- Pattern 15756 requires skill 265; spell 19082 turns gray at 305.
    -- Prefer the documented vendor for the fallback. Observed learned crafts
    -- such as Wicked Leather Belt still compete in nextPoints.
    { 275, 19082, "Runic Leather Headband", "vendor", 15756, "Jase Farlane" },
}

-- Forever recipe color thresholds: https://www.method.gg/wow-forever/all-leatherworking-recipes-and-best-leatherworking-gear-in-wow-forever
-- Light Leather: build 71427, https://zephras.com/forever/enUS/spell/2881/
-- Alternate recipes are not route steps: use their own first-yellow boundary.
-- Wowhead Forever spell records 10499, 10507, 10511, 10516, 10518.
local leatherworkingAlternative = {
    [10499] = { yellow = 200, materials = { [4304] = 7, [4291] = 2 } },
    [10507] = { yellow = 200, materials = { [4304] = 5, [4291] = 2 } },
    [10511] = { yellow = 205, materials = { [4304] = 6, [8167] = 12, [8343] = 1 } },
    [10516] = { yellow = 205, materials = { [4304] = 8, [4338] = 6, [4291] = 3 } },
    [10518] = { yellow = 205, materials = { [4304] = 8, [8167] = 12, [8343] = 1 } },
}

local leatherworkingYellow = {
    [2881] = 20,
    [2152] = 30,
    [3756] = 70,
    [2165] = 90,
    [7135] = 115,
    [3780] = 145,
    [7151] = 170,
    [7156] = 185,
    [10487] = 195,
    [10548] = 225,
    [19058] = 225,
    [19049] = 255,
    [19071] = 275,
    [19082] = 285,
}

-- Conservative bands, not the minimum skill required to skin a corpse.
-- NPC levels/zones: Forever NPC records (efficient.games/wowf/npcs).
-- Wowhead Forever Skinning tables also list loot for 8961, 7447 and 7434.
local skinningBands = {
    { 1 },
    { 25, 1413, "Savannah Huntress", 11, 12 },
    { 50, 1413, "Lost Barrens Kodo", 14, 15 },
    { 70, 1413, "Ornery Plainstrider", 16, 17 },
    { 100, 1413, "Thunderhawk Hatchling", 18, 20 },
    { 120, 1413, "Greater Thunderhawk", 23, 24 },
    { 140, 1441, "Needles Cougar", 27, 28 },
    { 155, 1434, "Young Stranglethorn Tiger", 30, 31 },
    { 190, 1434, "Shadowmaw Panther", 38, 38 },
    { 220, 1444, "Feral Scar Yeti", 43, 44 },
    { 235, 1444, "Rage Scar Yeti", 46, 47 },
    { 260, 1448, "Felpaw Ravager", 51, 52 },
    { 275, 1452, "Fledgling Chillwind", 53, 54 },
    { 290, 1452, "Elder Shardtooth", 57, 57 },
    { 295, 1452, "Frostsaber Pride Watcher", 59, 60 },
}

-- Forever guide route transitions. These bands are recommendations, not learning thresholds.
local firstAidBandageBands = {
    { 40, 3276, "Heavy Linen Bandage", 2, "Linen Cloth" },
    { 80, 3277, "Wool Bandage", 1, "Wool Cloth" },
    { 115, 3278, "Heavy Wool Bandage", 2, "Wool Cloth" },
    { 150, 7928, "Silk Bandage", 1, "Silk Cloth" },
    { 180, 7929, "Heavy Silk Bandage", 2, "Silk Cloth", 16112 },
    { 210, 10840, "Mageweave Bandage", 1, "Mageweave Cloth", 16113 },
}

-- First Aid route after the observed Artisan cap. 225 is the route start
-- for the previously learned Mageweave recipe, not its learning threshold.
local artisanFirstAid = {
    { 225, 10840, "Mageweave Bandage", "known" },
    { 240, 10841, "Heavy Mageweave Bandage", "trainer" },
    { 260, 18629, "Runecloth Bandage", "trainer" },
    { 290, 18630, "Heavy Runecloth Bandage", "trainer" },
}

-- Horde cooking route using land ingredients. The first column is a suggested
-- transition, not the minimum skill needed to learn the recipe.
local cookingBands = {
    { 1, 8604, "Herb Baked Egg", { 6889, 2678 } },
    { 40, 8607, "Smoked Bear Meat", { 3173 }, "rewardCookingBearVendor", 1421, 6892 }, -- Andrew Hilbert 3556
    { 75, 2544, "Crab Cake", { 2674, 2678 }, "rewardCookingCrabTrainer", 1456 }, -- Aska Mistrunner 3026
    { 130, 3376, "Curiously Tasty Omelet", { 3685, 2692 }, "rewardCookingOmeletVendor", 1417, 3682 }, -- Keena 2821
    { 175, 15855, "Roast Raptor", { 12184, 2692 }, "rewardCookingRoastRaptorVendor", 1445, 12228 }, -- Ogg'marr 4879
    { 225, 22480, "Tender Wolf Steak", { 12208, 3713 }, "rewardCookingWolfVendor", 1446, 18046 }, -- Dirge 8125
}

-- First yellow skill from the individual Wowhead Forever spell records.
local cookingYellow = {
    [8604] = 45,
    [8607] = 80,
    [2544] = 115,
    [3376] = 170,
    [15855] = 215,
    [22480] = 265,
}

-- Forever spell records (recipe IDs), product/tooltips and learning sources.
-- https://www.wowhead.com/forever/spell=10487
-- https://www.wowhead.com/forever/spell=10548
-- https://www.wowhead.com/forever/spell=19058
-- https://www.wowhead.com/forever/item=15725
-- https://www.wowhead.com/forever/item=15744
-- https://www.wowhead.com/forever/item=15756
local leatherworkingPreviews = {
    [10487] = { item = 8173, materials = { { 4304, 5 }, { 4291, 1 } } },
    [10548] = {
        item = 8193,
        materials = { { 4304, 14 }, { 4291, 4 } },
        minimum = 205,
        npc = "Hahrana Ironhide",
        map = 1444,
    },
    [19058] = {
        item = 15564,
        materials = { { 8170, 5 } },
        minimum = 225,
        npc = "Hahrana Ironhide",
        map = 1444,
    },
    [19049] = {
        item = 15083,
        materials = { { 8170, 8 }, { 2325, 1 }, { 14341, 1 } },
        minimum = 235,
        map = 1420,
    },
    [19071] = {
        item = 15086,
        materials = { { 8170, 12 }, { 2325, 1 }, { 14341, 1 } },
        minimum = 255,
        map = 1448,
    },
    [19082] = {
        item = 15094,
        materials = { { 8170, 14 }, { 14047, 10 }, { 14341, 1 } },
        minimum = 265,
        map = 1423,
    },
}

-- Guardian Gloves' complete reagent list is documented by its Forever spell.
-- https://www.wowhead.com/forever/spell=7156
local guardianPreparation = { { 4234, 4 }, { 4236, 1 }, { 4291, 1 } }

-- Full observed-start estimates. A shorter cap or an intermediate rank cannot
-- reuse these guide totals.
local leatherworkingEstimates = {
    [19058] = {
        start = 225,
        target = 235,
        crafts = 20,
        source = "https://mobalytics.gg/wow-forever/guides/leatherworking-profession-guide",
    },
    [19082] = {
        start = 290,
        target = 300,
        crafts = 27,
        source = "https://www.wow-professions.com/forever/leatherworking-leveling-guide",
    },
}

local leatherworkingMaterials = {
    [2881] = { { 2934, 3 } }, -- https://www.wowhead.com/forever/spell=2881
    [2152] = { { 2318, 1 } }, -- https://www.wowhead.com/forever/spell=2152
    [7156] = guardianPreparation,
}

-- Fishing locations are indicative. Difficulty thresholds refer to Cooking only.
local combinedStages = {
    {
        minimum = 1,
        raw = 6291,
        recipe = 6325,
        spell = 7751,
        vendor = "Sewa",
        npcID = 3029,
        map = 1456,
        location = "rewardProfessionCombinedThunderBluff",
        difficulty = { 1, 45, 65, 85 },
        -- Full Cooking interval and estimate from the Forever leveling guide.
        -- https://www.wow-professions.com/forever/cooking-leveling-guide
        batch = { target = 50, count = 55, name = "Brilliant Smallfish" },
    },
    {
        minimum = 50,
        raw = 6289,
        recipe = 6328,
        spell = 7753,
        vendor = "Naal",
        npcID = 3027,
        map = 1456,
        location = "rewardProfessionCombinedThunderBluff",
        difficulty = { 50, 90, 110, 130 },
        batch = { target = 100, count = 55, name = "Longjaw Mud Snapper" },
    },
    {
        minimum = 100,
        raw = 6308,
        recipe = 6330,
        spell = 7755,
        vendor = "Naal",
        npcID = 3027,
        vendorLocation = "rewardProfessionCombinedThunderBluff",
        difficulty = { 100, 140, 160, 180 },
        map = 1442,
        location = "rewardProfessionCombinedSunRock",
        batch = { name = "Bristle Whisker Catfish" },
    },
    {
        minimum = 175,
        raw = 8365,
        recipe = 17062,
        spell = 20916,
        vendor = "Wulan",
        difficulty = { 175, 215, 235, 255 },
        map = 1445,
        location = "rewardProfessionCombinedDustwallow",
        batch = { target = 225, count = 55, name = "Mithril Headed Trout" },
    },
    {
        minimum = 225,
        raw = 4603,
        recipe = 13939,
        spell = 18238,
        vendor = "Gikkix",
        npcID = 8137,
        vendorLocation = "rewardProfessionCombinedSteamwheedle",
        difficulty = { 225, 265, 285, 305 },
        map = 1446,
        location = "rewardProfessionCombinedTanaris",
        fishingMinimum = 205,
        fishingNoEscape = 300,
        batch = { name = "Spotted Yellowtail" },
    },
}

-- Full-interval estimates from the Forever leveling table; never prorated.
-- https://www.wowhead.com/forever/guide/professions/first-aid/overview
local firstAidBatches = {
    -- [starting rank] = { target rank, spell, cloth item, cloth per craft, crafts }
    [1] = { 40, 3275, 2589, 1, 45 },
    [40] = { 80, 3276, 2589, 2, 65 },
    [80] = { 115, 3277, 2592, 1, 50 },
    [115] = { 150, 3278, 2592, 2, 50 },
    [150] = { 180, 7928, 4306, 1, 45 },
    [180] = { 210, 7929, 4306, 2, 45 },
    [210] = { 225, 10840, 4338, 1, 20 },
    [225] = { 240, 10840, 4338, 1, 30 },
    [240] = { 260, 10841, 4338, 2, 30 },
    [260] = { 290, 18629, 14047, 1, 50 },
    [290] = { 300, 18630, 14047, 2, 15 },
}

-- Indicative observed points from Wowhead Forever g_mapperData (uiMapId,
-- separate from its AreaTable key). Prices are documented per vendor/item.
-- https://www.wowhead.com/forever/npc=3366/tamar
-- https://www.wowhead.com/forever/npc=5817/shimra
-- https://www.wowhead.com/forever/npc=8363/shadi-mistrunner
local merchantCatalog = {
    [3366] = { name = "Tamar", map = 1454, x = 0.630, y = 0.452, prices = { [4291] = 450 } },
    [5817] = { name = "Shimra", map = 1454, x = 0.480, y = 0.802, items = { [4291] = true } },
    [8363] = { name = "Shadi Mistrunner", map = 1456, x = 0.406, y = 0.636, items = { [4291] = true } },
}

local capitals = {
    [1454] = "Orgrimmar",
    [1456] = "Thunder Bluff",
    [1458] = "Undercity",
}

local silkenThreadVendors = { [1454] = 3366, [1456] = 8363 }

-- Districts a hearthstone can name instead of the city.
local capitalDistricts = {
    ["Valley of Strength"] = 1454,
    ["Valley of Honor"] = 1454,
    ["Valley of Spirits"] = 1454,
    ["Valley of Wisdom"] = 1454,
    ["The Drag"] = 1454,
    ["Lower Rise"] = 1456,
    ["Middle Rise"] = 1456,
    ["High Rise"] = 1456,
    ["Hunter Rise"] = 1456,
    ["Spirit Rise"] = 1456,
    ["Elder Rise"] = 1456,
    ["Trade Quarter"] = 1458,
    ["The Trade Quarter"] = 1458,
}

-- Forever: repeat only the known missing reagents for the exact observed
-- recipe/output pair. Recipe requirements and quantities are never static here.
-- https://www.wowhead.com/forever/spell=2165/medium-armor-kit
-- https://db.icy-veins.com/wow-forever/npcs/3256 · https://foreverdb.net/npc/3482-tariqa
local documentedLeatherSources150 = {
    [19058] = { item = 15564, ids = { 8170 } },
    [19049] = { item = 15083, ids = { 8170, 2325, 14341 } },
    [19071] = { item = 15086, ids = { 8170, 2325, 14341 } },
    [19092] = { item = 15088, ids = { 8170, 2325, 14341 } },
    [3780] = { item = 4265, ids = { 4234, 2321 } },
    [7149] = { item = 5963, ids = { 4234, 2321, 1206 } },
    [7151] = { item = 5964, ids = { 4234, 4236, 2321 } },
    [7156] = { item = 5966, ids = { 4234, 4236, 4291 } },
    [10507] = { item = 8176, ids = { 4304, 4291 } },
    [10548] = { item = 8193, ids = { 4304, 4291 } },
}

addon.RewardRecipeMaterialsData = {
    leatherworking = leatherworking,
    leatherworkingAlternative = leatherworkingAlternative,
    leatherworkingYellow = leatherworkingYellow,
    skinningBands = skinningBands,
    firstAidBandageBands = firstAidBandageBands,
    artisanFirstAid = artisanFirstAid,
    cookingBands = cookingBands,
    cookingYellow = cookingYellow,
    leatherworkingPreviews = leatherworkingPreviews,
    guardianPreparation = guardianPreparation,
    leatherworkingEstimates = leatherworkingEstimates,
    leatherworkingMaterials = leatherworkingMaterials,
    combinedStages = combinedStages,
    firstAidBatches = firstAidBatches,
    merchantCatalog = merchantCatalog,
    capitals = capitals,
    silkenThreadVendors = silkenThreadVendors,
    capitalDistricts = capitalDistricts,
    documentedLeatherSources150 = documentedLeatherSources150,
}
