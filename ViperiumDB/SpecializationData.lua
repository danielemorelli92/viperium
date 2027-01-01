local _, addon = ...
-- The specializations of the professions of Forever, and the quests that open
-- them, reviewed by hand (REFERENCES.md, "Profession specializations"). Read by
-- Specializations.lua. Where each quest is taken and handed in is in
-- QuestPlaceData, where the creatures stand in DropAreasData.
local Data = {}
addon.SpecializationData = Data

-- What a quest wants: { item, count, name, ... } and how it is had:
--   craft = { spell, rank, materials, pattern = the item that teaches it,
--             taught = a quest of the same path teaches it }
--   enemy, spots = who leaves it, and all those of the same zone that do
--   kind = "bar" | "gem" | "leather" | "plant"  found by gathering, or bought
local function made(item, count, name, spell, rank, materials, pattern, taught)
    return {
        item = item,
        count = count,
        name = name,
        craft = { spell = spell, rank = rank, materials = materials, pattern = pattern, taught = taught },
    }
end

local function found(item, count, name, kind)
    return { item = item, count = count, name = name, kind = kind }
end

local function dropped(item, count, name, enemy, ...)
    return { item = item, count = count, name = name, enemy = enemy, spots = { ... } }
end

local wildvine = function(count)
    return found(8153, count, "Wildvine", "plant")
end

-- A quest: `ids` are the same quest in its versions, or the ones of which any
-- is enough; `teaches` = the recipe it gives, asked for later; `word` = the
-- line to choose with the one of Data.smith before the quest appears.
--
-- A path: the spell of the specialization, the profession, the level and the
-- rank it asks for, its quests in order, what it makes (`products`, the best
-- known first). `parent` = the specialization it needs; `plans` = quests that
-- teach how to make what the path asks for, for who makes it alone.
Data.paths = {
    armorsmith = {
        profession = 164,
        spell = 9788,
        name = "Armorsmith",
        level = 40,
        rank = 200,
        plans = {
            level = 40,
            rank = 210,
            {
                ids = { 2756 },
                name = "The Old Ways",
                needs = {
                    made(7963, 4, "Steel Breastplate", 9916, 200, "3859x16,3486x3"),
                    made(7922, 4, "Steel Plate Helm", 9935, 215, "3859x14,7966x1"),
                },
            },
            { ids = { 2757 }, name = "Booty Bay or Bust!" },
            { ids = { 2760 }, name = "The Mithril Order" },
            {
                ids = { 2761 },
                name = "Smelt On, Smelt Off",
                needs = { found(3860, 40, "Mithril Bar", "bar"), found(3575, 40, "Iron Bar", "bar") },
            },
            {
                ids = { 2762 },
                name = "The Great Silver Deceiver",
                needs = { found(3860, 40, "Mithril Bar", "bar"), found(6037, 5, "Truesilver Bar", "bar") },
            },
            {
                ids = { 2763 },
                name = "The Art of the Imbue",
                needs = { found(3860, 40, "Mithril Bar", "bar"), found(3864, 4, "Citrine", "gem") },
            },
            { ids = { 2764 }, name = "Galvan's Finest Pupil" },
            {
                ids = { 2771 },
                name = "A Good Head On Your Shoulders",
                teaches = 9980,
                needs = {
                    made(7931, 2, "Mithril Coif", 9961, 230, "3860x10,4338x6"),
                    made(7928, 1, "Ornate Mithril Shoulders", 9952, 200, "3860x12,4304x6,6037x1", 7985),
                },
            },
            {
                ids = { 2772 },
                name = "The World At Your Feet",
                teaches = 9979,
                needs = {
                    made(7933, 2, "Heavy Mithril Boots", 9968, 235, "3860x14,4304x4"),
                    made(7926, 1, "Ornate Mithril Pants", 9945, 195, "3860x12,6037x1,7909x1,7966x1", 7983),
                },
            },
            {
                ids = { 2773 },
                name = "The Mithril Kid",
                teaches = 9972,
                needs = {
                    made(7930, 2, "Heavy Mithril Breastplate", 9959, 230, "3860x16"),
                    made(7927, 1, "Ornate Mithril Gloves", 9950, 195, "3860x10,4338x6,6037x1,7966x1", 7984),
                },
            },
        },
        {
            ids = { 5301, 85712 },
            name = "The Art of the Armorsmith",
            word = "I wish to become an armorsmith",
            needs = {
                made(7937, 4, "Ornate Mithril Helm", 9980, 245, "3860x16,6037x2,7966x1,7971x1", nil, true),
                made(
                    7936,
                    2,
                    "Ornate Mithril Boots",
                    9979,
                    245,
                    "3860x14,4304x4,6037x2,7909x1,7966x1",
                    nil,
                    true
                ),
                made(
                    7935,
                    1,
                    "Ornate Mithril Breastplate",
                    9972,
                    240,
                    "3860x16,6037x6,7077x1,7966x1",
                    nil,
                    true
                ),
            },
        },
        products = { 12640, 12639, 22385, 12618, 12620, 12633, 12628, 7939, 19148, 20039 },
    },
    weaponsmith = {
        profession = 164,
        spell = 9787,
        name = "Weaponsmith",
        level = 40,
        rank = 200,
        {
            ids = { 5302 },
            name = "The Way of the Weaponsmith",
            word = "I wish to become a weaponsmith",
            needs = {
                made(3853, 4, "Moonsteel Broadsword", 3496, 155, "3859x8,1705x3,4234x3,3466x2,3486x2", 12163),
                made(3855, 4, "Massive Iron Axe", 3498, 160, "3575x14,3577x4,4234x2,3466x2,3486x2", 12164),
                made(7941, 2, "Heavy Mithril Axe", 9993, 210, "3860x12,3864x2,4234x4,7966x1"),
                made(7945, 2, "Big Black Mace", 10001, 230, "3860x16,1210x4,4304x2,7966x1,7971x1"),
            },
        },
        products = { 7960, 12783, 7954, 7961, 7959, 19166, 19167 },
    },
    swordsmith = {
        profession = 164,
        parent = "weaponsmith",
        spell = 17039,
        name = "Master Swordsmith",
        level = 50,
        rank = 250,
        { ids = { 5307 }, name = "Corruption", dungeon = "stratholme" },
        products = { 12790, 12797, 12782, 22383, 12777, 19168 },
    },
    hammersmith = {
        profession = 164,
        parent = "weaponsmith",
        spell = 17040,
        name = "Master Hammersmith",
        level = 50,
        rank = 250,
        { ids = { 5305 }, name = "Sweet Serenity", dungeon = "stratholme" },
        products = { 12796, 12794, 22384, 12781, 12776, 19170 },
    },
    axesmith = {
        profession = 164,
        parent = "weaponsmith",
        spell = 17041,
        name = "Master Axesmith",
        level = 50,
        rank = 250,
        { ids = { 5306 }, name = "Snakestone of the Shadow Huntress", dungeon = "lowerBlackrockSpire" },
        products = { 12784, 12798, 19169, 12774, 17016 },
    },
    dragonscale = {
        profession = 165,
        spell = 10656,
        name = "Dragonscale Leatherworking",
        level = 40,
        rank = 225,
        {
            ids = { 5145 },
            name = "Dragonscale Leatherworking",
            needs = {
                made(8203, 2, "Tough Scorpid Breastplate", 10525, 195, "8154x12,4304x12,4291x4", 8395),
                made(8204, 2, "Tough Scorpid Gloves", 10542, 200, "8154x8,4304x6,4291x2", 8398),
                dropped(8165, 10, "Worn Dragonscale", "Firemane Ash Tail", "d4331", "d4324"),
            },
        },
        products = { 15047, 15050, 15052, 15048, 20295, 15045, 18509, 16984, 8367, 8347 },
    },
    elemental = {
        profession = 165,
        spell = 10658,
        name = "Elemental Leatherworking",
        level = 40,
        rank = 225,
        {
            ids = { 5146 },
            name = "Elemental Leatherworking",
            needs = {
                dropped(7077, 2, "Heart of Fire", "Magma Elemental", "d5855", "d5850"),
                dropped(7079, 2, "Globe of Water", "Sea Spray", "d5462", "d5461"),
                dropped(7075, 2, "Core of Earth", "Greater Obsidian Elemental", "d7032", "d7031"),
                dropped(7081, 2, "Breath of Wind", "Gusting Vortex", "d8667"),
            },
        },
        products = { 15056, 15057, 15058, 21278, 15059, 15060, 15053, 12632, 16983, 18511 },
    },
    tribal = {
        profession = 165,
        spell = 10660,
        name = "Tribal Leatherworking",
        level = 40,
        rank = 225,
        {
            ids = { 2854 },
            name = "Wild Leather Armor",
            needs = { found(4304, 10, "Thick Leather", "leather") },
        },
        {
            ids = { 2856, 82656 },
            name = "Wild Leather Vest",
            teaches = 10544,
            needs = {
                made(8189, 2, "Turtle Scale Breastplate", 10511, 210, "8167x12,4304x6,8343x1"),
                made(8187, 2, "Turtle Scale Gloves", 10509, 180, "8167x8,4304x6,8343x1", 8385),
                wildvine(1),
            },
        },
        {
            ids = { 2857 },
            name = "Wild Leather Helmet",
            teaches = 10546,
            needs = {
                made(8175, 2, "Nightscape Tunic", 10499, 205, "4304x7,4291x2"),
                made(8176, 2, "Nightscape Headband", 10507, 205, "4304x5,4291x2"),
                wildvine(1),
            },
        },
        {
            ids = { 2855 },
            name = "Wild Leather Shoulders",
            needs = { made(8173, 6, "Thick Armor Kit", 10487, 200, "4304x5,4291x1"), wildvine(1) },
        },
        {
            ids = { 2858 },
            name = "Wild Leather Boots",
            needs = {
                made(8193, 2, "Nightscape Pants", 10548, 235, "4304x14,4291x4"),
                made(8197, 2, "Nightscape Boots", 10558, 235, "4304x16,8343x2"),
                wildvine(2),
            },
        },
        {
            ids = { 2859 },
            name = "Wild Leather Leggings",
            needs = {
                made(8191, 2, "Turtle Scale Helm", 10552, 230, "8167x24,4304x14,8343x1"),
                made(8198, 2, "Turtle Scale Bracers", 10518, 210, "8167x12,4304x8,8343x1"),
                wildvine(2),
            },
        },
        { ids = { 2860 }, name = "Master of the Wild Leather" },
        {
            ids = { 5148 },
            name = "Tribal Leatherworking",
            needs = {
                made(8211, 1, "Wild Leather Vest", 10544, 200, "4304x12,8153x2,8172x1", 8404),
                made(8214, 1, "Wild Leather Helmet", 10546, 200, "4304x10,8153x2,8172x1", 8405),
            },
        },
        products = { 15063, 15062, 8345, 15064, 15065, 18510, 15067, 15066, 15068, 15075 },
    },
    gnomish = {
        profession = 202,
        spell = 20219,
        name = "Gnomish Engineer",
        level = 30,
        rank = 200,
        { ids = { 3637, 3635 }, name = "Gnome Engineering" },
        { ids = { 3642 }, name = "The Pledge of Secrecy", sign = true },
        {
            ids = { 3643 },
            name = "Show Your Work",
            needs = {
                made(10559, 6, "Mithril Tube", 12589, 195, "3860x3"),
                made(4407, 1, "Accurate Scope", 3979, 180, "3864x1,1529x1,4371x1", 13310),
                made(4392, 2, "Advanced Target Dummy", 3965, 185, "4234x4,4382x1,4387x1,4389x1"),
            },
        },
        products = { 10725, 10726, 10724, 10720, 10716, 10645, 10721, 18986 },
    },
    goblin = {
        profession = 202,
        spell = 20222,
        name = "Goblin Engineer",
        level = 30,
        rank = 200,
        { ids = { 3633, 3526 }, name = "Goblin Engineering" },
        { ids = { 3638 }, name = "The Pledge of Secrecy", sign = true },
        {
            ids = { 3639 },
            name = "Show Your Work",
            needs = {
                made(4394, 20, "Big Iron Bomb", 3967, 190, "3575x3,4377x3,4404x1"),
                made(10507, 20, "Solid Dynamite", 12586, 175, "4306x1,10505x1"),
                made(4384, 5, "Explosive Sheep", 3955, 150, "4375x1,4377x2,4382x1,2592x2"),
            },
        },
        products = { 10646, 10727, 10577, 10586, 10588, 18587, 10587, 18984 },
    },
    -- Not specializations, but the special quests of the professions without one.
    darkIron = {
        profession = 186,
        special = true,
        name = "Smelt Dark Iron",
        level = 40,
        rank = 230,
        {
            ids = { 4083 },
            name = "The Spectral Chalice",
            dungeon = "blackrockDepths",
            needs = {
                found(7910, 2, "Star Ruby", "gem"),
                found(3577, 20, "Gold Bar", "bar"),
                found(6037, 10, "Truesilver Bar", "bar"),
            },
        },
        products = { 11371 },
    },
    shadoweave = {
        profession = 197,
        special = true,
        name = "Shadoweave Mask",
        level = 46,
        rank = 230,
        { ids = { 3379 }, name = "Shadoweaver" },
        { ids = { 3385 }, name = "The Undermarket" },
        { ids = { 3402 }, name = "The Undermarket" },
        products = { 10025, 10463 },
    },
}

-- The names of the materials, until the client knows them.
Data.materials = {
    [1210] = "Shadowgem",
    [1529] = "Jade",
    [1705] = "Lesser Moonstone",
    [2592] = "Wool Cloth",
    [3466] = "Strong Flux",
    [3486] = "Heavy Grinding Stone",
    [3575] = "Iron Bar",
    [3577] = "Gold Bar",
    [3859] = "Steel Bar",
    [3860] = "Mithril Bar",
    [3864] = "Citrine",
    [4234] = "Heavy Leather",
    [4291] = "Silken Thread",
    [4304] = "Thick Leather",
    [4306] = "Silk Cloth",
    [4338] = "Mageweave Cloth",
    [4371] = "Bronze Tube",
    [4375] = "Whirring Bronze Gizmo",
    [4377] = "Heavy Blasting Powder",
    [4382] = "Bronze Framework",
    [4387] = "Iron Strut",
    [4389] = "Gyrochronatom",
    [4404] = "Silver Contact",
    [6037] = "Truesilver Bar",
    [7077] = "Heart of Fire",
    [7909] = "Aquamarine",
    [7966] = "Solid Grinding Stone",
    [7971] = "Black Pearl",
    [8153] = "Wildvine",
    [8154] = "Scorpid Scale",
    [8167] = "Turtle Scale",
    [8172] = "Cured Thick Hide",
    [8343] = "Heavy Silken Thread",
    [10505] = "Solid Blasting Powder",
}

-- The paths of a profession, in the order of the cards. A profession that is
-- not here has nothing to choose in Forever.
Data.order = {
    [164] = { "armorsmith", "weaponsmith", "swordsmith", "hammersmith", "axesmith" },
    [165] = { "dragonscale", "elemental", "tribal" },
    [202] = { "gnomish", "goblin" },
    [186] = { "darkIron" },
    [197] = { "shadoweave" },
}

-- Whom each path suits: the first rule that fits the class and the way it is
-- played ("TANK", "HEALER", "caster", "physical") names the path and, in the
-- texts, why. Who finds no rule, or one without a path, wears nothing of what
-- the profession makes, and is advised the path the guild has the least.
Data.advice = {
    [164] = {
        { classes = { 1, 2 }, play = "TANK", path = "armorsmith", reason = "plateTank" },
        { classes = { 2 }, play = "HEALER", path = "armorsmith", reason = "plateHealer" },
        { classes = { 7 }, play = "HEALER" },
        { classes = { 7 }, play = "caster" },
        { classes = { 1, 2, 3, 4, 7 }, path = "weaponsmith", reason = "weapons" },
    },
    [165] = {
        { classes = { 3 }, path = "dragonscale", reason = "mailHunter" },
        { classes = { 7 }, play = "HEALER", path = "tribal", reason = "leatherHealer" },
        { classes = { 7 }, play = "caster", path = "elemental", reason = "mailCaster" },
        { classes = { 7 }, path = "dragonscale", reason = "mailShaman" },
        { classes = { 11 }, play = "physical", path = "tribal", reason = "feral" },
        { classes = { 11 }, play = "TANK", path = "tribal", reason = "feral" },
        { classes = { 11 }, path = "tribal", reason = "leatherHealer" },
        { classes = { 4 }, path = "tribal", reason = "rogue" },
        { classes = { 1, 2 }, play = "physical", path = "tribal", reason = "devilsaur" },
    },
    [202] = {
        { play = "TANK", path = "goblin", reason = "goblinGroup" },
        { classes = { 1, 2, 4, 7, 11 }, play = "physical", path = "goblin", reason = "goblinGroup" },
        { path = "gnomish", reason = "gnomishTools" },
    },
}

-- Of those equally rare in the guild, the first: the cheapest to open.
Data.fallback = { [164] = { "armorsmith", "weaponsmith" }, [165] = { "elemental", "tribal", "dragonscale" } }

-- The mastery of a Weaponsmith follows the weapon in the hand: the subclasses
-- of the items, one and two hands. With none of them, the class decides.
Data.masters = {
    swordsmith = { [7] = true, [8] = true },
    hammersmith = { [4] = true, [5] = true },
    axesmith = { [0] = true, [1] = true },
}
Data.masterOfClass =
    { [1] = "axesmith", [2] = "hammersmith", [3] = "axesmith", [4] = "swordsmith", [7] = "axesmith" }

-- The rank that gives a specialization again to who began the profession anew.
Data.again = 225
-- The one in Orgrimmar who sets a smith on one of the two ways, the first time
-- and again: without the word the quest of the way does not appear.
Data.smith = { npc = "Krathok Moltenfist", map = 1454, x = 80.0, y = 23.3 }
-- In Forever who began Leatherworking again had the same specialization, and
-- the book below had nothing to choose: for now it cannot be changed.
Data.fixed = { [165] = true }
-- Who unlearned the profession and learns it again reads this book instead of
-- doing the quests twice: it lies in a hut north of Steamwheedle Port.
Data.book = {
    map = 1446,
    x = 65.3,
    y = 18.5,
    name = "Soothsaying for Dummies",
    professions = { [202] = true },
}
