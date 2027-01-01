local _, addon = ...
-- What a point of each stat is worth, by role and class, and what the talents
-- and the speed of a weapon change of it.
local Upgrade = addon.Upgrade

-- Unitless modeling weights for the supported Forever stats. No class or spec
-- grant is implied by these preferences. Sources and unit conversions are in
-- docs/research/gear/scoring/forever-stat-weights-71542.md. Rating stats are
-- weighted per rating point at the level-60 conversion (10 hit, 14 crit, 10
-- haste or expertise rating per 1%). `weaponDps` is the main-hand value and
-- `rangedDps` replaces it in the ranged slot (bows, guns, thrown and wands).
local roleWeights = {
    -- Protection Warrior: the WoWSims Forever weights of the balanced
    -- Pre-Raid set (threat and survival blended), scaled so that one Stamina
    -- point is 1.4, the anchor of earlier engine versions. Hit is its value
    -- below the cap, from the balanced raid set.
    TANK = {
        stamina = 1.4,
        armor = 0.085,
        defense = 0.39,
        dodge = 0.11,
        parry = 0.13,
        blockRating = 0,
        blockValue = 0.9,
        strength = 0.75,
        agility = 0.68,
        attackPower = 0.33,
        hit = 0.83,
        expertise = 2.63,
        crit = 0.54,
        haste = 0.33,
        weaponDps = 1.7,
    },
    -- Healing units: one point of +healing. Spell damage alone heals nothing.
    HEALER = {
        intellect = 0.55,
        spirit = 0.35,
        spellPower = 1,
        healing = 1,
        haste = 0.65,
        crit = 0.57,
        mana = 1,
        stamina = 0.25,
        armor = 0.002,
        rangedDps = 1,
    },
    -- Attack-power units divided by two.
    -- Warrior values: the WoWSims Forever weights shared by Arms and Fury.
    physical = {
        strength = 1.1,
        agility = 0.87,
        attackPower = 0.5,
        hit = 2.55,
        crit = 1.16,
        expertise = 1,
        haste = 0.85,
        stamina = 0.125,
        armor = 0.005,
        weaponDps = 7,
        offhandDps = 1.33,
        rangedDps = 0.7,
    },
    -- Spell-power units. Healing alone deals no damage.
    caster = {
        intellect = 0.4,
        spirit = 0.25,
        spellPower = 1,
        spellDamage = 1,
        hit = 1.2,
        crit = 0.71,
        haste = 0.8,
        mana = 1,
        stamina = 0.25,
        armor = 0.002,
        rangedDps = 2,
    },
}

-- Class adjustments over the role baseline, from the same Forever weight set.
local classWeights = {
    physical = {
        [4] = {
            strength = 0.55,
            agility = 0.98,
            crit = 0.85,
            haste = 0.86,
            expertise = 1.28,
            weaponDps = 5.3,
            offhandDps = 1.47,
        },
        -- Hunter units: one Agility point is 1.
        [3] = {
            strength = 0.05,
            agility = 1,
            intellect = 0.81,
            spirit = 0.21,
            attackPower = 0.34,
            rangedAttackPower = 0.34,
            hit = 1.32,
            crit = 0.87,
            expertise = 0,
            haste = 0.71,
            mana = 0.66,
            stamina = 0.12,
            armor = 0.004,
            weaponDps = 0.2,
            offhandDps = 0.1,
            rangedDps = 3.2,
        },
        [7] = {
            agility = 0.77,
            intellect = 1.1,
            spirit = 0.14,
            spellPower = 0.69,
            spellDamage = 0.69,
            mana = 0.5,
            hit = 3.85,
            crit = 1.46,
            haste = 1.26,
            expertise = 2.51,
            weaponDps = 7.2,
            offhandDps = 3.6,
        },
    },
    -- Protection Paladin: spell power units scaled by 0.7 (Stamina 1.4).
    -- The median of the MythicSim threat weights, the timesaver.gg ones and
    -- those the Pawn Forever and OneGear addons share. Every key is set so
    -- that no Warrior value leaks into the Paladin table.
    TANK = {
        [2] = {
            stamina = 1.4,
            armor = 0.085,
            defense = 1.12,
            dodge = 0.9,
            parry = 0.77,
            blockRating = 0.65,
            blockValue = 0.42,
            strength = 0.3,
            agility = 0.35,
            intellect = 0.07,
            attackPower = 0.14,
            spellPower = 0.7,
            spellDamage = 0.7,
            holyDamage = 0.7,
            healing = 0.21,
            hit = 0.46,
            expertise = 1.47,
            crit = 0.49,
            haste = 0.35,
            weaponDps = 1.4,
        },
    },
    caster = {
        [5] = { intellect = 0.45, spirit = 0.4, crit = 0.71, rangedDps = 3 },
        -- The builds of a Mage and a Warlock are in ClassSpecs; these are the
        -- values of Fire and Destruction.
        [8] = { intellect = 0.42, spirit = 0.18, hit = 1.46, crit = 0.86, haste = 0.55, mana = 0.31 },
        [9] = { spirit = 0.15, hit = 1.17, crit = 0.72, mana = 0.37, stamina = 0.18 },
        [11] = { crit = 0.57 },
    },
    -- Healers other than the Priest: the median of timesaver.gg, SwingTimer
    -- and the Pawn Forever and OneGear addons.
    HEALER = {
        [2] = { intellect = 0.85, spirit = 0.3, crit = 0.8, haste = 0.5, mana = 1.1, rangedDps = 0 },
        [5] = { intellect = 0.6, spirit = 0.4, crit = 0.43, mana = 1.2 },
        [7] = { intellect = 0.55, spirit = 0.35, crit = 0.71, mana = 2.1, rangedDps = 0 },
        [11] = { intellect = 0.55, spirit = 1, crit = 0.71, mana = 1.1, rangedDps = 0 },
    },
}

-- The stats a gain may be told in, for the one the build values most.
local plainStats = { "agility", "strength", "stamina", "healing", "spellDamage", "intellect" }

--- The stat a build values most and how much of it a gain is worth.
function Upgrade.equivalent(delta, weights)
    local best
    for _, stat in ipairs(plainStats) do
        if (weights[stat] or 0) > (best and weights[best] or 0) then
            best = stat
        end
    end
    if best then
        return best, delta / weights[best]
    end
end

-- Definition spell IDs with item-stat multipliers verified in the Forever
-- 71346 talent data (rank values in parentheses). A talent that grants a flat
-- chance, such as Deflection 16462, does not change what an item point is worth.
local talentRules = {
    -- Warrior Two-Handed Weapon Specialization (2/4/6% two-handed damage).
    -- Forever 71346: Arms TraitNodeEntry 130678, distinct from Retribution's 20111.
    [12163] = {
        classID = 1,
        maxRank = 3,
        role = "physical",
        invType = "INVTYPE_2HWEAPON",
        stat = "weaponDps",
        perRank = 0.02,
    },
    -- Rogue Dual Wield Specialization (50/100% off-hand damage; Forever
    -- 71346 TraitNodeEntry 141297).
    [13715] = {
        classID = 4,
        maxRank = 2,
        role = "physical",
        slot = "SecondaryHandSlot",
        stat = "weaponDps",
        perRank = 0.5,
    },
    -- Warrior Dual Wield Specialization (5% off-hand damage per rank).
    [23584] = {
        classID = 1,
        maxRank = 5,
        role = "physical",
        slot = "SecondaryHandSlot",
        stat = "weaponDps",
        perRank = 0.05,
    },
    -- Hunter Predator's Edge (10% off-hand damage per rank).
    [1310627] = {
        classID = 3,
        maxRank = 5,
        role = "physical",
        slot = "SecondaryHandSlot",
        stat = "weaponDps",
        perRank = 0.1,
    },
    -- Warrior Weaponmaster and Rogue Hack and Slash: what each point adds with
    -- the main-hand weapon in use, as a share of its damage per second. 1%
    -- critical chance, 1% chance of an extra attack or 3% of the target's
    -- armor ignored, in the units of the weights
    -- (docs/research/gear/scoring/specialization-weights.md).
    [1290261] = {
        classID = 1,
        maxRank = 5,
        role = "physical",
        weapons = {
            [0] = 0.3, -- axes
            [1] = 0.3,
            [6] = 0.3, -- polearms
            [4] = 0.26, -- maces
            [5] = 0.26,
            [10] = 0.26, -- staves
            [7] = 0.19, -- swords
            [8] = 0.19,
        },
    },
    [13960] = {
        classID = 4,
        maxRank = 5,
        role = "physical",
        weapons = { [0] = 0.24, [7] = 0.24, [13] = 0.3, [15] = 0.3, [4] = 0.28 },
    },
    -- Paladin Toughness (2% armor from items per rank). The legacy 20138
    -- aura is not this talent.
    [20143] = { classID = 2, maxRank = 5, stat = "armor", perRank = 0.02 },
}

-- The talent that strengthens the off hand, by class.
local offhandTalents = { [1] = 23584, [3] = 1310627, [4] = 13715 }

-- Strikes and seals add the damage of a whole blow, so between two weapons of
-- the same damage per second the slower one hits harder. `share` is the part
-- of the weapon's value that follows the average blow, measured on the item
-- runs of WoWSims Forever; `reference` is the speed the weights were made
-- with (by weapon type when missing). Ranged weapons have no such difference.
local weaponSpeeds = {
    [1] = { share = 0.6 },
    [2] = { share = 0.9, reference = 3.5 },
    [4] = { share = 0.55, dagger = 1.8 },
    [7] = { share = 0.6, reference = 3.5 },
}

-- How much of the damage of a build is of each school of magic: a point of
-- "Fire Damage" is worth that share of a point of damage of every school. The
-- shares of Shadow, Balance and Elemental are those of WoWSims Forever; those of
-- a Mage follow its rotations there, one school each. Demonology, whose two
-- builds burn or curse, Destruction and Enhancement are estimates, as is a Mage
-- without a specialization yet
-- (docs/research/gear/scoring/specialization-weights.md).
local schoolShares = {
    builds = {
        priestShadow = { shadow = 1 },
        shamanElemental = { nature = 0.69, fire = 0.31 },
        shamanEnhancement = { nature = 0.5, fire = 0.5 },
        mageArcane = { arcane = 1 },
        mageFire = { fire = 1 },
        mageFrost = { frost = 1 },
        warlockAffliction = { shadow = 1 },
        warlockDemonology = { fire = 0.5, shadow = 0.5 },
        warlockDestruction = { fire = 0.85, shadow = 0.15 },
        druidBalance = { arcane = 0.62, nature = 0.38 },
    },
    classes = {
        [5] = { shadow = 1 },
        [7] = { nature = 0.69, fire = 0.31 },
        [8] = { fire = 0.5, frost = 0.5 },
        [9] = { shadow = 1 },
        [11] = { arcane = 0.62, nature = 0.38 },
    },
}

-- What a point is worth of two stats that only some builds use
-- (docs/research/gear/scoring/specialization-weights.md, "Piercing and weapon
-- damage"). Spell Piercing in points of Spell Damage: below zero resistance the
-- target takes more damage, so it has no cap. Shadow, Elemental, Enhancement and
-- Retribution are of WoWSims Forever, the others are estimates between them.
-- Physical Damage, a flat amount on each blow, in points of Attack Power: the
-- Rogue is of WoWSims Forever, the others follow the speed of their weapons.
local stats = {
    spellPiercing = {
        per = "spellDamage",
        builds = { priestShadow = 2.49, shamanElemental = 1.81, shamanEnhancement = 2.24, retribution = 0.1 },
        classes = { [5] = 2, [7] = 1.8, [8] = 2, [9] = 2, [11] = 2 },
    },
    physicalDamage = {
        per = "attackPower",
        builds = {},
        classes = { [1] = 5, [2] = 4, [3] = 5, [4] = 8, [7] = 5, [11] = 8 },
    },
}

Upgrade.Weights = {
    schools = schoolShares,
    relative = stats,
    roles = roleWeights,
    classes = classWeights,
    talents = talentRules,
    offhandTalents = offhandTalents,
    speeds = weaponSpeeds,
}
