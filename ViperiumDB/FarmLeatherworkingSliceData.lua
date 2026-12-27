local _, addon = ...
-- Reagents, estimates and farming zones of the Leatherworking path, read by
-- FarmLeatherworkingSlice.lua.
local SCRAPS, LIGHT_LEATHER, THICK_LEATHER = 2934, 2318, 4304

local vendorReagents =
    { [2320] = true, [2321] = true, [4340] = true, [2325] = true, [4291] = true, [14341] = true }

local tradeableReagents = {
    [2934] = true,
    [2318] = true,
    [2319] = true,
    [4234] = true,
    [4236] = true,
    [4304] = true,
    [8170] = true,
    [14047] = true,
}

-- Offline-only evidence from the individual Wowhead Forever spell records.
-- Rows fill catalog gaps without changing the installed guide.
local verifiedReagents = {
    [3756] = { { 2318, 3 }, { 2320, 2 } },
    [2165] = { { 2319, 4 }, { 2320, 1 } },
    [7135] = { { 2319, 12 }, { 4340, 1 }, { 2321, 1 } },
    [3780] = { { 4234, 5 }, { 2321, 1 } },
    [7151] = { { 4234, 8 }, { 4236, 1 }, { 2321, 2 } },
}

local firstGray = {
    [2881] = 40,
    [2152] = 60,
    [3756] = 100,
    [2165] = 105,
    [7135] = 140,
    [3780] = 165,
    [7151] = 190,
    [7156] = 205,
    [10487] = 215,
    [10548] = 245,
    [19058] = 245,
    [19049] = 275,
    [19071] = 295,
    [19082] = 305,
}

local guide = "https://www.wow-professions.com/forever/leatherworking-leveling-guide"

local published = {
    [2881] = { start = 1, target = 30, crafts = 35, source = guide },
    [2152] = { start = 30, target = 40, crafts = 14, source = guide },
}

-- Forever NPC Skinning tables confirm item 2934 for both level 1–2 mobs.
-- The Forever starter guide confirms required Skinning 1 and the Durotar
-- start in Valley of Trials. Quest 788 ties that start to Mottled Boars.
-- https://www.wowhead.com/forever/npc=3098/mottled-boar
-- https://www.wowhead.com/forever/npc=2955/plainstrider
-- https://www.wowhead.com/forever/guide/professions/skinning/overview-leveling
local starterZones = {
    {
        map = 1411,
        material = SCRAPS,
        npc = 3098,
        npcName = "Mottled Boar",
        areaKey = "farmValleyOfTrials",
        materialName = "Ruined Leather Scraps",
    },
    {
        map = 1412,
        material = SCRAPS,
        npc = 2955,
        npcName = "Plainstrider",
        materialName = "Ruined Leather Scraps",
    },
}

local feralasZones = {
    {
        map = 1444,
        material = THICK_LEATHER,
        npc = 5292,
        npcName = "Feral Scar Yeti",
        materialName = "Thick Leather",
    },
}

-- FARM-SOURCES. Level and Skinning gates cover the top of each mob's
-- documented range. These descriptors identify zones, never spawn pins.
-- https://www.wowhead.com/forever/npc=3247/thunderhawk-hatchling
-- https://www.wowhead.com/forever/npc=3249/greater-thunderhawk
-- https://www.wowhead.com/forever/npc=4248/pesterhide-hyena
-- https://www.wowhead.com/forever/npc=6506/ravasaur-runner
local hatchling = {
    map = 1413,
    material = 2319,
    npc = 3247,
    npcName = "Thunderhawk Hatchling",
    materialName = "Medium Leather",
}

local barrensZones = { hatchling }

local barrensAlternatives = {
    hatchling,
    {
        map = 1413,
        material = 2319,
        npc = 3249,
        npcName = "Greater Thunderhawk",
        materialName = "Medium Leather",
    },
}

local leatherZones = {
    [2319] = { rank = 100, level = 20, zones = barrensZones },
    [4234] = {
        rank = 135,
        level = 27,
        zones = {
            {
                map = 1441,
                material = 4234,
                npc = 4248,
                npcName = "Pesterhide Hyena",
                materialName = "Heavy Leather",
            },
        },
    },
    [8170] = {
        rank = 250,
        level = 50,
        zones = {
            {
                map = 1449,
                material = 8170,
                npc = 6506,
                npcName = "Ravasaur Runner",
                materialName = "Rugged Leather",
            },
        },
    },
}

-- Beside the documented goals above: a creature for Light Leather, and one for
-- Thick Leather before the yetis of Feralas are within reach. From the hardest.
-- https://db.icy-veins.com/wow-forever/npcs/3099 (3246, 5425), 24 December 2026
local easierZones = {
    [LIGHT_LEATHER] = {
        {
            rank = 30,
            level = 11,
            zones = {
                {
                    map = 1413,
                    material = LIGHT_LEATHER,
                    npc = 3246,
                    npcName = "Fleeting Plainstrider",
                    materialName = "Light Leather",
                },
            },
        },
        {
            rank = 1,
            level = 5,
            zones = {
                {
                    map = 1411,
                    material = LIGHT_LEATHER,
                    npc = 3099,
                    npcName = "Dire Mottled Boar",
                    materialName = "Light Leather",
                },
            },
        },
    },
    [THICK_LEATHER] = {
        {
            rank = 210,
            level = 40,
            zones = {
                {
                    map = 1446,
                    material = THICK_LEATHER,
                    npc = 5425,
                    npcName = "Starving Blisterpaw",
                    materialName = "Thick Leather",
                },
            },
        },
    },
}

addon.FarmLeatherworkingSliceData = {
    vendorReagents = vendorReagents,
    tradeableReagents = tradeableReagents,
    verifiedReagents = verifiedReagents,
    firstGray = firstGray,
    published = published,
    starterZones = starterZones,
    feralasZones = feralasZones,
    barrensAlternatives = barrensAlternatives,
    leatherZones = leatherZones,
    easierZones = easierZones,
}
