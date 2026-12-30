local _, addon = ...

-- What can be fished, zone by zone (uiMapID). Only item IDs and published
-- percentages, compiled by hand; the sources are listed in REFERENCES.md.
--   forever  share of the zone's recorded catches on Forever, `catches` of them
--            when the source tells how many; `limited` when it only says that
--            they are few
--   waters   Classic loot of each kind of water, still to be confirmed on Forever
--   pools    fish that schools add, without a published percentage
--   others   fish known to be caught there, without a published percentage
--   rare     families of trophies and other rare catches known for the zone
--   junk     potions, skulls and scrap known for the zone
--   skill    Fishing skill from which nothing gets away
local Data = {}
addon.FishingData = Data

-- Trophies of one family, from the smallest to the largest.
Data.trophies = {
    snapper = { 6292, 6294, 6295 },
    catfish = { 6309, 6310, 6311 },
    bigCatfish = { 6363, 6364 },
    yellowtail = { 13876, 13877, 13878, 13879, 13880 },
    redgill = { 13885, 13886, 13882, 13883, 13884, 13887 },
    salmon = { 13901, 13902, 13903, 13904, 13905, 13906 },
    lobster = { 13907, 13908, 13909, 13910, 13911, 13912, 13913 },
    mightfish = { 13914, 13915, 13916, 13917 },
}

-- Rare catches that are not trophies: bloated fish, The 1 Ring and the
-- Steelscale Crushfish.
Data.ring = 8350
Data.singles = {
    [6643] = true,
    [6645] = true,
    [6647] = true,
    [8366] = true,
    [13881] = true,
    [13891] = true,
    [21162] = true,
    [21164] = true,
    [6360] = true,
    [8350] = true,
}

-- Trunks and elements come only from wreckage and schools.
Data.trunks = {
    [20708] = true,
    [21113] = true,
    [21150] = true,
    [21228] = true,
    [7070] = true,
    [7079] = true,
    [7080] = true,
}

-- Fish of the Sunday contest in Stranglethorn Vale.
Data.contest = { [19803] = true, [19805] = true, [19806] = true, [19807] = true }

-- Potions, skulls, scrap, weeds and rum: no points unless the organizer wants.
Data.junk = {
    [118] = true,
    [858] = true,
    [2455] = true,
    [3385] = true,
    [3820] = true,
    [6297] = true,
    [6301] = true,
    [6455] = true,
    [6456] = true,
    [6457] = true,
    [3857] = true,
    [20709] = true,
    [21114] = true,
    [21151] = true,
}

-- Classic loot of a kind of water: { place, { item, percent }, ... }. The
-- place is a key of L.fishingPlaces.
-- stylua: ignore
local waters = {
    starterInland = { "inland", { 6291, 59 }, { 6289, 40 } },
    starterCoast = { "coast", { 6303, 98 } },
    town = { "inland", { 6289, 50 }, { 6308, 30 }, { 6291, 18 } },
    undercity = { "inland", { 6289, 40 }, { 6297, 15 }, { 6299, 15 }, { 6308, 15 }, { 6291, 13 } },
    gloomy = { "inland", { 6289, 30 }, { 6299, 15 }, { 6297, 7 } },
    oasis = { "oasis", { 6289, 40 }, { 6522, 30 }, { 6308, 15 }, { 6291, 13 } },
    oily = { "sludge", { 6289, 36 }, { 6308, 15 }, { 6455, 10 }, { 6456, 10 }, { 6457, 10 } },
    lowCoast = { "coast", { 6361, 50 }, { 6303, 34 }, { 6358, 15 } },
    darkshoreInland = { "inland", { 6289, 35 }, { 12238, 30 }, { 6291, 18 }, { 6308, 15 } },
    darkshoreCoast = { "coast", { 6361, 30 }, { 12238, 30 }, { 6303, 19 }, { 6358, 10 } },
    midInland = { "inland", { 6308, 63 }, { 6289, 35 } },
    midCoast = { "coast", { 6361, 59 }, { 6358, 25 }, { 6359, 15 } },
    troutInland = { "inland", { 8365, 58 }, { 6308, 40 } },
    codCoast = { "coast", { 6362, 55 }, { 4603, 20 }, { 6358, 12 }, { 6359, 12 } },
    redgill = { "inland", { 13758, 35 }, { 13759, 18 }, { 13760, 18 }, { 6358, 10 }, { 8365, 10 } },
    salmon = { "inland", { 13889, 31 }, { 13759, 17 }, { 13760, 17 }, { 13890, 17 }, { 13757, 12 } },
    jademir = { "jademir", { 13889, 31 }, { 13759, 17 }, { 13760, 17 }, { 13890, 17 }, { 13757, 12 } },
    storms = { "storms", { 13888, 40 }, { 13756, 20 }, { 13422, 18 }, { 7973, 10 }, { 4603, 5 } },
    southCoast = { "coast", { 4603, 25 }, { 13422, 15 }, { 13754, 15 }, { 13756, 15 }, { 6359, 10 } },
}

local potions = { 118, 858, 2455, 3385 }

-- stylua: ignore
Data.zones = {
    -- Durotar
    [1411] = {
        skill = 25, catches = 3062, forever = { { 6303, 52 }, { 6291, 29 }, { 6289, 17 } },
        waters = { waters.starterInland, waters.starterCoast }, pools = { 6358 },
        rare = { "snapper", 6643, 20708 }, junk = potions,
    },
    -- Mulgore
    [1412] = {
        skill = 25, catches = 4315, forever = { { 6291, 59 }, { 6289, 40 } },
        waters = { waters.starterInland }, rare = { "snapper", 6643 }, junk = potions,
    },
    -- The Barrens
    [1413] = {
        skill = 75, catches = 12544,
        forever = { { 6358, 21 }, { 6361, 20 }, { 6522, 17 }, { 6303, 13 }, { 6289, 11 }, { 6308, 4 } },
        waters = { waters.lowCoast, waters.oasis, waters.oily, waters.town }, others = { 6458 },
        rare = { "catfish", 6645, 8350, 20708 }, junk = potions,
    },
    -- Alterac Mountains
    [1416] = {
        skill = 225, catches = 17690, forever = { { 21153, 39 }, { 8365, 30 } },
        waters = { waters.troutInland }, pools = { 21153, 21071 },
        rare = { "catfish", "bigCatfish", 8366, 21164, 21150 },
    },
    -- Arathi Highlands
    [1417] = {
        skill = 225, catches = 1563, forever = { { 8365, 61 }, { 6308, 35 } },
        waters = { waters.troutInland, waters.codCoast }, rare = { "catfish", "bigCatfish", 8366, 21150 },
    },
    -- Tirisfal Glades
    [1420] = {
        skill = 25, catches = 4586, forever = { { 6291, 50 }, { 6289, 30 }, { 6299, 16 }, { 6303, 2 } },
        waters = { waters.gloomy, waters.starterCoast }, rare = { "snapper", 6643 },
        junk = { 6297, 118, 858, 2455, 3385 },
    },
    -- Silverpine Forest
    [1421] = {
        skill = 75, catches = 3682,
        forever = { { 6289, 29 }, { 6361, 12 }, { 21071, 12 }, { 6358, 10 }, { 6308, 10 }, { 6291, 8 } },
        waters = { waters.gloomy, waters.lowCoast }, rare = { "catfish", 8350, 20708 },
        junk = { 6297, 118, 858, 2455, 3385 },
    },
    -- Western Plaguelands
    [1422] = {
        skill = 300,
        forever = { { 13758, 46 }, { 13760, 18 }, { 6358, 11 }, { 8365, 9 }, { 13759, 8 }, { 13757, 4 } },
        waters = { waters.redgill }, rare = { "redgill", 13881 },
    },
    -- Eastern Plaguelands
    [1423] = {
        skill = 425,
        forever = {
            { 13889, 21 }, { 8365, 14 }, { 6358, 13 }, { 13760, 10 },
            { 13890, 7 }, { 13759, 7 }, { 13757, 7 }, { 13758, 3 },
        },
        waters = { waters.salmon },
        rare = { "salmon", 13891, 6647 },
    },
    -- Hillsbrad Foothills
    [1424] = {
        skill = 150, catches = 6183,
        forever = { { 21071, 35 }, { 6308, 18 }, { 6361, 10 }, { 6289, 10 }, { 6358, 10 }, { 6359, 6 } },
        waters = { waters.midInland, waters.midCoast },
        rare = { "catfish", "bigCatfish", 6647, 13881, 6360, 21113 },
    },
    -- The Hinterlands
    [1425] = {
        skill = 300,
        forever = {
            { 4603, 29 }, { 13758, 13 }, { 13755, 8 }, { 6359, 7 }, { 6362, 7 }, { 13754, 6 },
            { 13422, 6 }, { 13760, 5 }, { 8365, 3 }, { 13759, 3 }, { 6358, 3 }, { 13757, 1 },
        },
        waters = { waters.redgill },
        rare = { "redgill", "yellowtail", 13881 },
    },
    -- Dun Morogh
    [1426] = {
        skill = 25, catches = 4124, forever = { { 6291, 60 }, { 6289, 37 } },
        rare = { "snapper", 6643 }, junk = potions,
    },
    -- Burning Steppes
    [1428] = {
        skill = 425, limited = true,
        forever = { { 13889, 35 }, { 13757, 21 }, { 13760, 18 }, { 13759, 12 }, { 13890, 6 }, { 13758, 5 } },
        waters = { waters.salmon },
    },
    -- Elwynn Forest
    [1429] = {
        skill = 25, catches = 8014, forever = { { 6291, 61 }, { 6289, 37 } },
        rare = { "snapper", 6643 }, junk = potions,
    },
    -- Deadwind Pass
    [1430] = {
        skill = 425,
        forever = { { 13889, 35 }, { 13760, 17 }, { 13890, 12 }, { 13759, 11 }, { 13757, 11 }, { 13758, 5 } },
        rare = { "salmon", 13891, 6647 },
    },
    -- Duskwood
    [1431] = {
        skill = 150, catches = 815, forever = { { 6308, 61 }, { 6289, 32 }, { 6291, 5 } },
        waters = { waters.midInland }, rare = { "catfish", "bigCatfish", 6647 },
    },
    -- Loch Modan
    [1432] = {
        skill = 75, catches = 2283,
        forever = { { 6289, 31 }, { 21071, 20 }, { 6317, 20 }, { 6308, 12 }, { 6291, 10 }, { 3820, 2 } },
        rare = { "catfish", 8350, 20708 }, junk = potions,
    },
    -- Redridge Mountains
    [1433] = {
        skill = 150, catches = 7300, forever = { { 6308, 56 }, { 6289, 31 }, { 251524, 2 } },
        waters = { waters.midInland }, rare = { "catfish", "bigCatfish", 6647 },
    },
    -- Stranglethorn Vale
    [1434] = {
        skill = 225, catches = 8246,
        forever = { { 6362, 41 }, { 4603, 14 }, { 6358, 12 }, { 6359, 11 }, { 8365, 9 }, { 6308, 5 } },
        waters = { waters.troutInland, waters.codCoast }, pools = { 21153, 13422 },
        others = { 19807, 19803, 19805, 19806 },
        rare = { "catfish", "bigCatfish", "yellowtail", 6647, 8366, 21164, 21150, 21228 },
    },
    -- Swamp of Sorrows
    [1435] = {
        skill = 225, catches = 122, forever = { { 6362, 57 }, { 4603, 16 }, { 6359, 8 }, { 6358, 7 } },
        waters = { waters.troutInland, waters.codCoast }, rare = { "bigCatfish" },
    },
    -- Westfall
    [1436] = {
        skill = 75, catches = 2882,
        forever = { { 6358, 31 }, { 6361, 19 }, { 6303, 13 }, { 6289, 12 }, { 6308, 7 }, { 3820, 4 } },
        waters = { waters.town, waters.lowCoast }, rare = { "catfish", 20708 }, junk = potions,
    },
    -- Wetlands
    [1437] = {
        skill = 150, catches = 2492,
        forever = { { 6361, 42 }, { 6358, 22 }, { 6359, 17 }, { 6308, 9 }, { 6289, 4 }, { 3820, 1 } },
        waters = { waters.midInland, waters.midCoast }, rare = { "bigCatfish", 6647, 6360, 21113 },
    },
    -- Teldrassil
    [1438] = {
        skill = 25, catches = 2324, forever = { { 6303, 53 }, { 6291, 27 }, { 6289, 18 } },
        rare = { "snapper", 6643 }, junk = potions,
    },
    -- Darkshore
    [1439] = {
        skill = 75, catches = 17464,
        forever = { { 12238, 30 }, { 6361, 19 }, { 6303, 13 }, { 6358, 10 }, { 6289, 9 }, { 6308, 3 } },
        waters = { waters.darkshoreCoast, waters.darkshoreInland }, rare = { "catfish", 6645, 8350, 20708 },
        junk = potions,
    },
    -- Ashenvale
    [1440] = {
        skill = 150, catches = 4393,
        forever = { { 6308, 35 }, { 6361, 21 }, { 6289, 19 }, { 21071, 12 }, { 6358, 7 }, { 6359, 3 } },
        waters = { waters.midInland, waters.midCoast }, rare = { "catfish", "bigCatfish", 6647, 6360, 21113 },
    },
    -- Thousand Needles
    [1441] = {
        skill = 225, catches = 301, forever = { { 8365, 59 }, { 6308, 38 } },
        waters = { waters.troutInland }, rare = { "bigCatfish" },
    },
    -- Stonetalon Mountains
    [1442] = {
        skill = 150, catches = 4757,
        forever = { { 6308, 47 }, { 6289, 26 }, { 21071, 13 }, { 6359, 8 }, { 3820, 2 } },
        waters = { waters.midInland, waters.oily }, rare = { "catfish", "bigCatfish", 6647, 13881, 21113 },
    },
    -- Desolace
    [1443] = {
        skill = 225, catches = 2816,
        forever = { { 8365, 53 }, { 6308, 30 }, { 6362, 6 }, { 6359, 4 }, { 4603, 3 }, { 6358, 2 } },
        waters = { waters.troutInland, waters.codCoast },
        rare = { "catfish", "bigCatfish", 8366, 21164, 21150 },
    },
    -- Feralas
    [1444] = {
        skill = 300, catches = 185,
        forever = { { 13758, 31 }, { 13760, 15 }, { 13759, 10 }, { 8365, 9 }, { 6358, 8 }, { 13422, 5 } },
        waters = { waters.troutInland, waters.jademir }, pools = { 6359 }, others = { 4603, 13755 },
        rare = { "redgill", "yellowtail", "salmon", 6647, 13881, 13891, 21228 },
    },
    -- Dustwallow Marsh
    [1445] = {
        skill = 225, catches = 3580,
        forever = { { 8365, 28 }, { 6362, 24 }, { 6308, 17 }, { 6359, 10 }, { 6358, 9 }, { 4603, 8 } },
        waters = { waters.troutInland, waters.codCoast },
        rare = { "catfish", "bigCatfish", 8366, 21164, 21150 },
    },
    -- Tanaris
    [1446] = {
        skill = 300, catches = 2799,
        forever = { { 4603, 37 }, { 13422, 10 }, { 6359, 10 }, { 13755, 10 }, { 7973, 10 }, { 6362, 10 } },
        waters = { waters.southCoast }, rare = { "yellowtail", 6647, 21228 },
    },
    -- Azshara
    [1447] = {
        skill = 300, catches = 68,
        forever = { { 13758, 56 }, { 4603, 9 }, { 6358, 7 }, { 13759, 7 }, { 13760, 6 }, { 8365, 4 } },
        waters = { waters.redgill, waters.storms, waters.southCoast }, others = { 13893, 13755 },
        rare = { "redgill", "yellowtail", "lobster", "mightfish", 6647, 13881, 21228, 7080, 7079, 7070 },
    },
    -- Felwood
    [1448] = {
        skill = 300,
        forever = { { 13758, 44 }, { 13760, 14 }, { 13759, 10 }, { 6358, 9 }, { 8365, 9 }, { 13757, 2 } },
        waters = { waters.redgill }, rare = { "redgill", 6647, 13881 },
    },
    -- Un'Goro Crater
    [1449] = {
        skill = 300,
        forever = { { 13758, 32 }, { 13760, 10 }, { 13759, 9 }, { 8365, 7 }, { 6358, 6 }, { 13757, 2 } },
        waters = { waters.redgill }, rare = { "redgill" }, junk = { 6297, 3857 },
    },
    -- Moonglade
    [1450] = {
        skill = 300, catches = 150,
        forever = { { 13758, 39 }, { 13760, 28 }, { 13757, 12 }, { 8365, 10 }, { 6358, 7 } },
        waters = { waters.redgill }, rare = { "redgill", 6647, 13881 },
    },
    -- Silithus
    [1451] = {
        skill = 425,
        forever = { { 13889, 37 }, { 13760, 22 }, { 13757, 13 }, { 13890, 11 }, { 13759, 6 }, { 13758, 4 } },
        waters = { waters.salmon },
    },
    -- Winterspring
    [1452] = {
        skill = 425,
        forever = { { 13889, 31 }, { 13890, 12 }, { 13759, 11 }, { 13760, 9 }, { 13757, 6 }, { 13758, 4 } },
        waters = { waters.salmon },
        rare = { "salmon", 6647, 13891 },
    },
    -- Stormwind City
    [1453] = {
        skill = 75, forever = { { 6289, 52 }, { 6308, 20 }, { 6291, 17 }, { 6361, 6 }, { 6303, 4 } },
        rare = { "catfish", 6645, 8350 }, junk = potions,
    },
    -- Orgrimmar
    [1454] = {
        skill = 75, forever = { { 6289, 60 }, { 6308, 20 }, { 6291, 17 } },
        rare = { "catfish", 6645, 8350 }, junk = potions,
    },
    -- Ironforge
    [1455] = {
        skill = 75, forever = { { 6289, 60 }, { 6308, 20 }, { 6291, 17 } },
        rare = { "catfish", 6645, 8350 }, junk = potions,
    },
    -- Thunder Bluff
    [1456] = {
        skill = 75, forever = { { 6289, 60 }, { 6308, 20 }, { 6291, 17 } },
        rare = { "catfish", 6645, 8350 }, junk = potions,
    },
    -- Darnassus
    [1457] = {
        skill = 75, forever = { { 6289, 58 }, { 6308, 20 }, { 6291, 17 } },
        rare = { "catfish", 6645, 8350 }, junk = potions,
    },
    -- Undercity
    [1458] = {
        skill = 75, forever = { { 6289, 43 }, { 6308, 20 }, { 6291, 17 }, { 6299, 15 } },
        waters = { waters.undercity }, rare = { "catfish", 6645, 8350 },
        junk = { 6301, 118, 858, 2455, 3385 },
    },
    -- Mount Hyjal
    [2482] = {
        forever = { { 13889, 35 }, { 13760, 15 }, { 13890, 13 }, { 13759, 12 }, { 13757, 10 }, { 13758, 5 }, { 6359, 1 } },
        rare = { "salmon", 7070, 7079, 7080, 21228, 6643, 6645, 6647, 8366, 13881, 13891, 21162, 21164 },
    },
    -- Zephras Isle
    [2521] = {
        catches = 6948, forever = { { 6291, 59 }, { 6289, 38 } }, rare = { "snapper", 6643 }, junk = potions,
    },
    -- Riverglades
    [2548] = {
        catches = 43970,
        forever = { { 6362, 21 }, { 21153, 13 }, { 6358, 13 }, { 6359, 12 }, { 13422, 10 }, { 8365, 8 } },
        rare = { "bigCatfish", 6647, 8366, 21164 },
    },
}
