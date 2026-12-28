local _, addon = ...
-- The specializations of every Forever class: how the addon recognizes them
-- from the committed talents and what they change in the item weights. Feral
-- (Bear and Cat) and Retribution keep their own models in DruidUpgrade and
-- PaladinUpgrade.
local Specs = {}
addon.ClassSpecs = Specs

-- The facts are in ViperiumDB/ClassSpecsData.lua.
local Data = addon.ClassSpecsData
local trees = Data.trees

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

--- The role in play when `role`, tank or healer, does not fit the committed
--- talents: nobody tanks with a healing tree or heals with a tank one, and a
--- Balance Druid does not tank: it heals when it `heals`, else deals damage.
--- Otherwise `role` stays: Fury and Feral do more than one thing, and one may
--- deal damage with a few points in a healing tree.
function Specs.playedRole(classID, talents, role, heals)
    local tree = (role == "TANK" or role == "HEALER") and Specs.tree(classID, talents)
    for _, spec in ipairs(tree and list[classID] or {}) do
        if spec.tree == tree then
            if spec.mode == "HEALER" or spec.mode == "TANK" then
                return spec.mode
            elseif classID == 11 and role == "TANK" then
                return heals and "HEALER" or "DAMAGER"
            end
        end
    end
    return role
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
