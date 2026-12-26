local _, addon = ...
-- The specializations of every Forever class: how the addon recognizes them
-- from the committed talents and what they change in the item weights. Feral
-- (Bear and Cat) and Retribution keep their own models in DruidUpgrade and
-- PaladinUpgrade.
local Specs = {}
addon.ClassSpecs = Specs

-- Definition spell IDs of the talents, by class and tree in the order of the
-- talent window (client 1.60.1.71346; the trees agree with the 71309 export).
-- Hunter 19464 is missing from the later build. An unknown talent counts for
-- no tree.
-- stylua: ignore
local trees = {
    -- Warrior: Arms, Fury, Protection.
    [1] = {
        {
            12163, 12282, 12285, 12286, 12289, 12290, 12292, 12294, 12295, 12296,
            12834, 12862, 16462, 16493, 1289682, 1290261, 1310222,
        },
        {
            12317, 12319, 12320, 12321, 12322, 12323, 12328, 16487, 20500, 20502,
            20504, 23584, 23881, 1310315, 1323963, 1323964, 1323967, 1329555,
        },
        {
            12287, 12297, 12298, 12301, 12308, 12311, 12312, 12313, 12792, 12797,
            12809, 12962, 12975, 16538, 23922, 29787, 1310316, 1310317,
        },
    },
    -- Paladin: Holy, Protection, Retribution.
    [2] = {
        {
            5923, 20205, 20210, 20216, 20224, 20237, 20262, 426065, 429144, 1237268,
            1310899, 1310904, 1310905, 1310911, 1311606, 1328548, 1328550,
        },
        {
            20096, 20127, 20143, 20150, 20174, 20177, 20189, 20257, 20468, 20487,
            20925, 1224697, 1310994, 1311015, 1311034, 1328544, 1328546,
        },
        {
            9452, 9453, 9799, 20049, 20060, 20066, 20101, 20111, 20117, 20375,
            25956, 26022, 1310735, 1311074, 1311084, 1311087, 1328370,
        },
    },
    -- Hunter: Beast Mastery, Marksmanship, Survival.
    [3] = {
        {
            19549, 19552, 19559, 19572, 19574, 19577, 19578, 19583, 19590, 19596,
            19598, 19616, 19621, 24443, 1223755, 1293241,
        },
        {
            19407, 19416, 19426, 19454, 19461, 19485, 19498, 19503, 19507, 415370,
            415405, 1223984, 1223987, 1299346, 1310661, 1310687,
        },
        {
            19159, 19168, 19184, 19228, 19239, 19255, 19263, 19290, 19295, 19306,
            19376, 24293, 440529, 1310496, 1310532, 1310533, 1310627, 1317257,
        },
    },
    -- Rogue: Assassination, Combat, Subtlety.
    [4] = {
        {
            13741, 14113, 14128, 14138, 14144, 14156, 14165, 14168, 14174, 14177,
            14179, 14186, 14983, 16513, 399956, 1329256, 1329328,
        },
        {
            13705, 13712, 13713, 13715, 13732, 13742, 13743, 13750, 13754, 13877,
            13960, 14162, 14251, 18427, 30919, 1224716, 1310711, 1329265, 1329284,
        },
        {
            13958, 13975, 13976, 13981, 13983, 14057, 14079, 14082, 14171, 14183,
            14185, 14278, 16511, 30894, 1224782, 1310728, 1316709, 1329286,
        },
    },
    -- Priest: Discipline, Holy, Shadow.
    [5] = {
        {
            10060, 14520, 14521, 14523, 14524, 14531, 14747, 14748, 14750, 14751,
            18551, 402000, 402174, 425280, 431622, 1225132, 1309957, 1309969,
        },
        {
            14889, 14892, 14898, 14901, 14908, 14909, 14912, 14913, 15237, 18530,
            20711, 27789, 27811, 27900, 401859, 1317006, 1328569,
        },
        {
            15257, 15259, 15260, 15270, 15273, 15275, 15286, 15326, 15392, 15407,
            15473, 15487, 17322, 1225139, 1309950, 1310076, 1326159,
        },
    },
    -- Shaman: Elemental, Enhancement, Restoration.
    [7] = {
        {
            16035, 16038, 16039, 16040, 16086, 16089, 16120, 16164, 16166, 16578,
            28996, 28999, 29062, 30160, 408438, 1222988,
        },
        {
            16043, 16252, 16254, 16255, 16256, 16258, 16261, 16262, 16266, 16268,
            17364, 17485, 30812, 408498, 415140, 425336, 1223030, 1223031,
        },
        {
            16173, 16176, 16178, 16179, 16181, 16182, 16184, 16187, 16188, 16190,
            16194, 29187, 29206, 408510, 408521, 1223033,
        },
    },
    -- Mage: Arcane, Fire, Frost.
    [8] = {
        {
            6057, 11210, 11213, 11232, 11237, 11242, 11247, 11252, 11255, 12042,
            12043, 15058, 18462, 28574, 29441, 400574, 400588, 1326079,
        },
        {
            11069, 11078, 11083, 11094, 11095, 11100, 11103, 11108, 11113, 11115,
            11119, 11124, 11129, 11366, 18459, 29074, 400624,
        },
        {
            11070, 11071, 11160, 11165, 11170, 11175, 11180, 11185, 11189, 11190,
            11207, 11426, 11958, 12472, 16757, 29438, 400647, 1312002,
        },
    },
    -- Warlock: Affliction, Demonology, Destruction.
    [9] = {
        {
            17783, 17804, 17810, 18094, 18174, 18182, 18218, 18223, 18265, 18271,
            18288, 18827, 403511, 427712, 437032, 1310949, 1316697,
        },
        {
            18694, 18697, 18703, 18705, 18708, 18709, 18731, 18754, 18769, 18788,
            19028, 23785, 412732, 425464, 440870, 1225214, 1225217, 1235316, 1293695,
        },
        {
            17778, 17788, 17793, 17877, 17917, 17927, 17959, 18073, 18119, 18135,
            412751, 412758, 426316, 1225220, 1225228, 1293817,
        },
    },
    -- Druid: Balance, Feral Combat, Restoration.
    [11] = {
        {
            5570, 16814, 16819, 16821, 16845, 16850, 16880, 16909, 16918, 17245,
            24858, 408248, 408258, 1223081, 1223082, 1223083,
        },
        {
            16929, 16934, 16940, 16942, 16947, 16958, 16966, 16972, 16998, 17002,
            17007, 17056, 407995, 417051, 1223242, 1223246, 1238122, 1322605, 1328613, 1328617,
        },
        {
            16833, 17003, 17063, 17069, 17074, 17104, 17106, 17111, 17116, 17118,
            17123, 18562, 24968, 408120, 1309631, 1328621,
        },
    },
}

local treeOf = {}
for classID, rows in pairs(trees) do
    treeOf[classID] = {}
    for tree, ids in ipairs(rows) do
        for _, id in ipairs(ids) do
            treeOf[classID][id] = tree
        end
    end
end

-- Melee Survival: Predator's Edge (off-hand damage) is also taken by builds
-- that alternate shots, Strider Kick only by those that fight in melee.
local function meleeHunter(ranks)
    return (ranks[1310627] or 0) > 0 and (ranks[1317257] or 0) > 0
end

-- `mode` is the role table the specialization starts from. `weights` replace
-- the class values of that table where the specialization differs, in the same
-- units (Upgrade.lua). Source: the WoWSims Forever simulations of each build
-- (2026-12-25). For the builds it does not measure, the median of the other
-- published simulations (MythicSim, SwingTimer, neverff), of the timesaver.gg
-- weights and of those the Pawn Forever and OneGear addons share.
-- `weaponSpeed` replaces the class rule of Upgrade.lua.
-- docs/research/gear/scoring/specialization-weights.md.
local list = {
    [1] = {
        {
            id = "warriorArms",
            tree = 1,
            mode = "physical",
            weaponSpeed = { share = 0.6, reference = 3.5 },
            weights = { agility = 0.88, hit = 2.52, expertise = 0.79, haste = 0.65, weaponDps = 8.35 },
        },
        {
            id = "warriorFury",
            tree = 2,
            mode = "physical",
            weights = { agility = 0.85, crit = 1.13, expertise = 1.18, haste = 0.88, weaponDps = 6.3 },
        },
        { id = "warriorProtection", tree = 3, mode = "TANK" },
    },
    [2] = {
        { id = "paladinHoly", tree = 1, mode = "HEALER" },
        { id = "paladinProtection", tree = 2, mode = "TANK" },
    },
    [3] = {
        { id = "hunterBeast", tree = 1, mode = "physical" },
        { id = "hunterMarksman", tree = 2, mode = "physical" },
        {
            id = "hunterMelee",
            tree = 3,
            mode = "physical",
            attack = "melee",
            when = meleeHunter,
            -- One Agility point is 1. Weapon DPS adds the value of its
            -- average hit at the usual speed (2.6 melee, 2.8 ranged).
            weaponSpeed = { share = 0.75 },
            weights = {
                strength = 0.38,
                agility = 1,
                intellect = 0.69,
                spirit = 0,
                attackPower = 0.34,
                rangedAttackPower = 0.14,
                hit = 2.32,
                expertise = 1.84,
                crit = 1.13,
                haste = 0.83,
                mana = 0.22,
                weaponDps = 4.2,
                offhandDps = 1.14,
                rangedDps = 0.34,
            },
        },
        { id = "hunterSurvival", tree = 3, mode = "physical", weights = { strength = 0.2 } },
    },
    [4] = {
        {
            id = "rogueAssassination",
            tree = 1,
            mode = "physical",
            weights = {
                agility = 1.03,
                crit = 1.01,
                haste = 0.97,
                expertise = 1.39,
                weaponDps = 4.22,
                offhandDps = 2.08,
            },
        },
        { id = "rogueCombat", tree = 2, mode = "physical" },
        {
            id = "rogueSubtlety",
            tree = 3,
            mode = "physical",
            weights = {
                agility = 0.97,
                crit = 0.82,
                haste = 0.72,
                expertise = 1.21,
                weaponDps = 5.24,
                offhandDps = 1.14,
            },
        },
    },
    [5] = {
        {
            id = "priestDiscipline",
            tree = 1,
            mode = "HEALER",
            weights = { intellect = 0.2, spirit = 0.13, crit = 0.59, haste = 0.13, mana = 0.3, rangedDps = 2 },
        },
        {
            id = "priestHoly",
            tree = 2,
            mode = "HEALER",
            weights = { intellect = 0.33, spirit = 0.28, crit = 0.27, haste = 0.49, mana = 0.6 },
        },
        -- Haste made the simulated Shadow Priest lose damage: no value.
        {
            id = "priestShadow",
            tree = 3,
            mode = "caster",
            weights = { intellect = 0.26, crit = 0.99, haste = 0 },
        },
    },
    [7] = {
        {
            id = "shamanElemental",
            tree = 1,
            mode = "caster",
            weights = {
                intellect = 0.19,
                spirit = 0.02,
                hit = 1.18,
                crit = 0.61,
                haste = 1.23,
                rangedDps = 0,
            },
        },
        { id = "shamanEnhancement", tree = 2, mode = "physical" },
        { id = "shamanRestoration", tree = 3, mode = "HEALER" },
    },
    [8] = {
        {
            id = "mageArcane",
            tree = 1,
            mode = "caster",
            weights = { intellect = 0.71, spirit = 0.26, hit = 1.22, crit = 0.71, haste = 0.56, mana = 0.61 },
        },
        { id = "mageFire", tree = 2, mode = "caster" },
        -- Frost needs little hit from gear: its talents give most of it.
        {
            id = "mageFrost",
            tree = 3,
            mode = "caster",
            weights = { intellect = 0.42, spirit = 0.14, hit = 0.65, crit = 0.67, haste = 0.8, mana = 0.48 },
        },
    },
    [9] = {
        {
            id = "warlockAffliction",
            tree = 1,
            mode = "caster",
            weights = { spirit = 0.2, hit = 0.7, crit = 0.7, mana = 0.34 },
        },
        {
            id = "warlockDemonology",
            tree = 2,
            mode = "caster",
            weights = { intellect = 0.45, hit = 1.27, crit = 0.7, mana = 0.43, stamina = 0.2 },
        },
        { id = "warlockDestruction", tree = 3, mode = "caster" },
    },
    [11] = {
        {
            id = "druidBalance",
            tree = 1,
            mode = "caster",
            weights = {
                intellect = 0.23,
                spirit = 0.02,
                hit = 1.15,
                crit = 0.72,
                haste = 1,
                rangedDps = 0,
            },
        },
        { id = "druidRestoration", tree = 3, mode = "HEALER" },
    },
}
Specs.list = list

local byID = {}
for classID, rows in pairs(list) do
    for order, spec in ipairs(rows) do
        spec.classID, spec.order = classID, order
        byID[spec.id] = spec
    end
end

--- The specialization with this id, for `classID` when given.
function Specs.get(id, classID)
    local spec = byID[id]
    return spec and (not classID or spec.classID == classID) and spec or nil
end

-- As many ranks as the Feral and Retribution models ask for: one or two
-- points do not make a build.
local minimumRanks = 3

--- The tree holding most of the committed ranks, 1 to 3. Nil with fewer than
--- three ranks in it (or `minimum`) or when two trees hold as many.
function Specs.tree(classID, talents, minimum)
    local known, ranks = treeOf[classID], { 0, 0, 0 }
    for _, talent in ipairs(known and talents or {}) do
        local tree = known[talent.spellID]
        if tree then
            ranks[tree] = ranks[tree] + (talent.rank or 0)
        end
    end
    local best = 1
    for tree = 2, 3 do
        if ranks[tree] > ranks[best] then
            best = tree
        end
    end
    for tree = 1, 3 do
        if tree ~= best and ranks[tree] == ranks[best] then
            return nil
        end
    end
    return ranks[best] >= (minimum or minimumRanks) and best or nil
end

--- The damage the talents lean to, "physical" or "caster", from the first
--- rank on. Nil without talents, on a tie and for a healing or tank tree.
function Specs.damageKind(classID, talents)
    local tree = Specs.tree(classID, talents, 1)
    if classID == 11 and tree == 2 then
        return "physical"
    end
    for _, spec in ipairs(tree and list[classID] or {}) do
        if spec.tree == tree and (spec.mode == "physical" or spec.mode == "caster") then
            return spec.mode
        end
    end
end

local function plays(spec, role)
    if role == nil then
        return true
    elseif role == "DAMAGER" then
        return spec.mode == "physical" or spec.mode == "caster"
    end
    return spec.mode == role
end

--- The specialization of a committed build, when it plays `role` (a role of
--- the client, or a role table such as "caster"). Nil otherwise.
function Specs.infer(classID, talents, role)
    local tree = Specs.tree(classID, talents)
    if not tree then
        return nil
    end
    local ranks = {}
    for _, talent in ipairs(talents) do
        if talent.spellID then
            ranks[talent.spellID] = talent.rank
        end
    end
    for _, spec in ipairs(list[classID]) do
        if spec.tree == tree and plays(spec, role) and (not spec.when or spec.when(ranks)) then
            return spec
        end
    end
end
