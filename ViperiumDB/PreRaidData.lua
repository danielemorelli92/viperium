local _, addon = ...
-- The best equipment a level-60 character can get before the raids, for each
-- build: published lists, read on 2026-12-28 (REFERENCES.md, "Pre-raid best in
-- slot"). Alliance pieces are replaced by the Horde one of the same kind, and
-- the old IDs of the second dungeon set by those of Forever.
local Data = {}
addon.PreRaidData = Data

Data.level = 60

-- The order of the numbers below; 0 is an empty place (the off hand of a
-- two-handed weapon, or a class without that slot).
Data.slots = {
    "HeadSlot",
    "NeckSlot",
    "ShoulderSlot",
    "BackSlot",
    "ChestSlot",
    "WristSlot",
    "HandsSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

-- stylua: ignore
Data.lists = {
    warriorArms = {
        12640, 15411, 22241, 272414, 252484, 13400, 15063, 272403, 15062, 226857,
        272408, 19325, 11815, 22321, 647, 0, 19107,
    },
    warriorFury = {
        12640, 15411, 22241, 272414, 252484, 12936, 15063, 272403, 15062, 287033,
        272408, 19325, 22321, 19289, 22384, 871, 18323,
    },
    warriorProtection = {
        226860, 275736, 226867, 272415, 226862, 13951, 226870, 226866, 13498, 226871,
        272408, 19325, 272437, 19120, 280022, 19321, 18323,
    },
    paladinHoly = {
        12633, 18723, 274247, 272413, 280027, 13969, 274256, 18327, 18386, 13954,
        16058, 22334, 272439, 11819, 18717, 0, 272436,
    },
    paladinProtection = {
        250599, 275736, 14552, 272411, 14624, 250583, 14622, 14620, 14623, 14621,
        272409, 22433, 272437, 272440, 22383, 12602, 272435,
    },
    retribution = {
        250599, 22403, 226969, 272411, 226973, 226970, 226975, 226971, 13498, 226974,
        19325, 272406, 272437, 13965, 647, 0, 23203,
    },
    hunterBeast = {
        252605, 15411, 18742, 13340, 252483, 226885, 15063, 22232, 15062, 13967,
        272408, 19325, 13965, 22321, 250619, 0, 19107,
    },
    hunterMelee = {
        252605, 15411, 18742, 13340, 252483, 226885, 15063, 22232, 15062, 13967,
        272408, 19325, 13965, 22321, 1728, 18392, 19107,
    },
    rogueAssassination = {
        226829, 15411, 15058, 272414, 226825, 226830, 21278, 272395, 15057, 226831,
        19325, 272408, 11815, 22321, 12590, 18392, 18323,
    },
    rogueCombat = {
        226829, 15411, 226826, 272414, 252483, 226830, 15063, 272395, 15062, 226831,
        19325, 272408, 11815, 22321, 22384, 871, 18323,
    },
    priestHoly = {
        226947, 1443, 14139, 18510, 226945, 226949, 226950, 272394, 226946, 226952,
        22334, 16058, 18469, 272439, 812, 0, 22254,
    },
    priestShadow = {
        226957, 22403, 226955, 272411, 14136, 226953, 226958, 18405, 226956, 226959,
        12545, 22433, 272438, 13968, 20214, 19309, 0,
    },
    shamanElemental = {
        227002, 22403, 227003, 272411, 227004, 227001, 227006, 18405, 252486, 227007,
        272406, 22339, 272438, 18465, 2243, 19315, 23199,
    },
    shamanEnhancement = {
        227021, 15411, 227019, 272411, 227024, 227017, 227022, 227018, 252606, 14616,
        272406, 19325, 22321, 11815, 19323, 0, 22395,
    },
    shamanRestoration = {
        252561, 18723, 273360, 18510, 13346, 13969, 12554, 14553, 18386, 273355,
        16058, 22334, 272439, 11819, 13360, 19312, 249398,
    },
    mageArcane = {
        226935, 22403, 226936, 272411, 14152, 226929, 226930, 18405, 226933, 226931,
        272406, 22339, 272438, 13968, 22383, 19315, 13938,
    },
    mageFire = {
        226935, 22403, 226936, 272411, 14152, 226929, 226930, 18405, 226933, 226931,
        272406, 22339, 272438, 13968, 22383, 19311, 13938,
    },
    mageFrost = {
        226935, 22403, 226936, 272411, 14152, 226929, 226930, 18405, 226933, 226931,
        272406, 22339, 272438, 13968, 22383, 19310, 19108,
    },
    warlockAffliction = {
        22267, 18691, 19050, 272411, 14153, 19595, 18407, 18405, 22747, 10247,
        12545, 22433, 18467, 272438, 18372, 19309, 0,
    },
    warlockDestruction = {
        22267, 18691, 19050, 272411, 14153, 18497, 18408, 18405, 13170, 22231,
        12545, 22433, 18467, 272438, 944, 0, 13938,
    },
    druidBalance = {
        226773, 19426, 226778, 272411, 226776, 19595, 226777, 226772, 252486, 226774,
        22339, 12545, 13968, 272438, 20220, 0, 272430,
    },
    feralCat = {
        226792, 19491, 226790, 13340, 252484, 226788, 19049, 272396, 15065, 226794,
        19325, 272408, 13965, 280065, 19323, 0, 220606,
    },
    feralBear = {
        226801, 275736, 226798, 18413, 226804, 226796, 226802, 226797, 226799, 226803,
        12544, 15855, 10418, 272437, 18531, 0, 23198,
    },
    druidRestoration = {
        252561, 18723, 14139, 18510, 13346, 19595, 226784, 14553, 226787, 226781,
        16058, 272407, 272439, 18470, 13360, 19312, 279250,
    },
}

-- Builds whose guide lists the same pieces as another one.
Data.same = {
    hunterMarksman = "hunterBeast",
    hunterSurvival = "hunterBeast",
    priestDiscipline = "priestHoly",
    rogueSubtlety = "rogueAssassination",
    warlockDemonology = "warlockAffliction",
}

-- The list of a class and role when the build is not recognized. A Shaman or a
-- Druid who deals damage may do it in two ways: those have none.
Data.roles = {
    [1] = { TANK = "warriorProtection", physical = "warriorFury" },
    [2] = { TANK = "paladinProtection", HEALER = "paladinHoly", physical = "retribution" },
    [3] = { physical = "hunterBeast" },
    [4] = { physical = "rogueCombat" },
    [5] = { HEALER = "priestHoly", caster = "priestShadow" },
    [7] = { HEALER = "shamanRestoration", caster = "shamanElemental", physical = "shamanEnhancement" },
    [8] = { caster = "mageFrost" },
    [9] = { caster = "warlockDestruction" },
    [11] = {
        TANK = "feralBear",
        HEALER = "druidRestoration",
        caster = "druidBalance",
        physical = "feralCat",
    },
}

-- A piece the other data have no source for: the reputation that sells it.
Data.places = { [19311] = "frostwolf" }
