local _, addon = ...
-- The item weights of every build against other players: one for each PvP
-- guide (`id`), over the build of Equipaggiamento it comes from (`base`, a
-- specialization of ClassSpecs or a model of DruidUpgrade or PaladinUpgrade).
-- They replace all the weights of the base, in points per point of each
-- statistic; ratings per rating point at the level-60 table. Against a raid
-- boss damage decides and a healer keeps you alive; against players health
-- counts as much as damage, 5% hit is enough and a long fight is rare.
--
-- Sources: the PvP pages of conquestcapped.com, which give numbers for Arms,
-- Beast Mastery, Survival, Combat, Assassination, Holy Paladin, the three
-- Shaman builds, Frost, Affliction, Destruction and Balance, and only an order
-- for the others: those are our estimates, by likeness and by that order.
-- Editorial estimates all, not simulations.
-- docs/research/gear/scoring/specialization-weights.md.
local Pvp = {}
addon.PvpWeights = Pvp

Pvp.list = {
    [1] = {
        {
            id = "pvpArms",
            base = "warriorArms",
            weights = {
                strength = 1,
                agility = 0.7,
                stamina = 1,
                armor = 0.02,
                attackPower = 0.5,
                crit = 1,
                hit = 1.2,
                expertise = 0.3,
                haste = 0.3,
                weaponDps = 8.35,
                offhandDps = 1.33,
                rangedDps = 0.5,
            },
        },
        {
            id = "pvpWarriorFury",
            base = "warriorFury",
            weights = {
                strength = 1.1,
                agility = 0.75,
                stamina = 1,
                armor = 0.02,
                attackPower = 0.5,
                crit = 1.05,
                hit = 1.3,
                expertise = 0.4,
                haste = 0.4,
                weaponDps = 6.3,
                offhandDps = 1.33,
                rangedDps = 0.5,
            },
        },
        {
            id = "pvpWarriorProtection",
            base = "warriorProtection",
            weights = {
                strength = 0.8,
                agility = 0.4,
                stamina = 1.4,
                armor = 0.05,
                attackPower = 0.33,
                blockValue = 0.9,
                blockRating = 0,
                dodge = 0.2,
                parry = 0.2,
                crit = 0.5,
                hit = 1.2,
                expertise = 0.4,
                haste = 0.1,
                weaponDps = 1.7,
            },
        },
    },
    [2] = {
        {
            id = "pvpRetribution",
            base = "retribution",
            weights = {
                strength = 1.1,
                agility = 0.5,
                stamina = 1.4,
                intellect = 0.4,
                armor = 0.02,
                attackPower = 0.5,
                spellPower = 1,
                spellDamage = 1,
                holyDamage = 1,
                healing = 0.2,
                crit = 1,
                hit = 1.3,
                expertise = 0.4,
                haste = 0.4,
                weaponDps = 7.1,
            },
        },
        {
            id = "pvpPaladinHoly",
            base = "paladinHoly",
            weights = {
                stamina = 1.67,
                intellect = 1,
                spirit = 0.05,
                armor = 0.03,
                spellPower = 1,
                healing = 1,
                mana = 3.3,
                crit = 1.19,
                haste = 0.4,
            },
        },
        {
            id = "pvpPaladinProtection",
            base = "paladinProtection",
            weights = {
                strength = 0.3,
                agility = 0.3,
                stamina = 1.4,
                intellect = 0.5,
                armor = 0.04,
                attackPower = 0.14,
                spellPower = 0.9,
                spellDamage = 0.9,
                holyDamage = 0.9,
                healing = 0.3,
                blockValue = 0.4,
                blockRating = 0.4,
                dodge = 0.5,
                parry = 0.45,
                crit = 0.4,
                hit = 0.5,
                expertise = 0.3,
                haste = 0.2,
                weaponDps = 1.4,
            },
        },
    },
    -- Hunter units: one Agility point is 1.
    [3] = {
        {
            id = "pvpHunterBeast",
            base = "hunterBeast",
            weights = {
                strength = 0.05,
                agility = 1,
                stamina = 0.83,
                intellect = 0.42,
                spirit = 0.05,
                armor = 0.015,
                attackPower = 0.42,
                rangedAttackPower = 0.42,
                mana = 0.5,
                crit = 0.65,
                hit = 0.92,
                haste = 0.3,
                weaponDps = 0.2,
                offhandDps = 0.1,
                rangedDps = 3.6,
            },
        },
        {
            id = "pvpHunterMarksman",
            base = "hunterMarksman",
            weights = {
                strength = 0.05,
                agility = 1,
                stamina = 0.75,
                intellect = 0.42,
                spirit = 0.05,
                armor = 0.015,
                attackPower = 0.42,
                rangedAttackPower = 0.42,
                mana = 0.5,
                crit = 0.75,
                hit = 0.95,
                haste = 0.4,
                weaponDps = 0.2,
                offhandDps = 0.1,
                rangedDps = 3.8,
            },
        },
        {
            id = "pvpHunterSurvival",
            base = "hunterSurvival",
            weights = {
                strength = 0.1,
                agility = 1,
                stamina = 1.5,
                intellect = 0.4,
                spirit = 0.05,
                armor = 0.03,
                attackPower = 0.35,
                rangedAttackPower = 0.35,
                mana = 0.5,
                crit = 0.79,
                hit = 1.1,
                haste = 0.3,
                weaponDps = 0.6,
                offhandDps = 0.2,
                rangedDps = 3.2,
            },
        },
    },
    [4] = {
        {
            id = "pvpRogueSubtlety",
            base = "rogueSubtlety",
            weights = {
                strength = 0.5,
                agility = 0.8,
                stamina = 1,
                armor = 0.02,
                attackPower = 0.5,
                crit = 0.54,
                hit = 1,
                expertise = 0.8,
                haste = 0.3,
                weaponDps = 5.24,
                offhandDps = 1.14,
                rangedDps = 0.3,
            },
        },
        {
            id = "pvpRogueAssassination",
            base = "rogueAssassination",
            weights = {
                strength = 0.5,
                agility = 0.75,
                stamina = 1,
                armor = 0.02,
                attackPower = 0.5,
                crit = 0.54,
                hit = 1,
                expertise = 0.5,
                haste = 0.3,
                weaponDps = 4.22,
                offhandDps = 2.08,
                rangedDps = 0.3,
            },
        },
        {
            id = "pvpRogueCombat",
            base = "rogueCombat",
            weights = {
                strength = 0.5,
                agility = 0.75,
                stamina = 1,
                armor = 0.02,
                attackPower = 0.5,
                crit = 0.54,
                hit = 1,
                expertise = 0.5,
                haste = 0.4,
                weaponDps = 5.3,
                offhandDps = 1.47,
                rangedDps = 0.3,
            },
        },
    },
    [5] = {
        {
            id = "pvpPriestShadow",
            base = "priestShadow",
            weights = {
                stamina = 1,
                intellect = 0.3,
                spirit = 0.1,
                armor = 0.02,
                spellPower = 1,
                spellDamage = 1,
                mana = 1,
                crit = 0.57,
                hit = 0.5,
                haste = 0.2,
                rangedDps = 1,
            },
        },
        {
            id = "pvpPriestDiscipline",
            base = "priestDiscipline",
            weights = {
                stamina = 1.67,
                intellect = 0.8,
                spirit = 0.35,
                armor = 0.03,
                spellPower = 1,
                healing = 1,
                mana = 2,
                crit = 0.6,
                haste = 0.3,
                rangedDps = 1,
            },
        },
        {
            id = "pvpPriestHoly",
            base = "priestHoly",
            weights = {
                stamina = 1.67,
                intellect = 0.8,
                spirit = 0.55,
                armor = 0.03,
                spellPower = 1,
                healing = 1,
                mana = 2,
                crit = 0.4,
                haste = 0.4,
                rangedDps = 0.5,
            },
        },
    },
    [7] = {
        {
            id = "pvpShamanElemental",
            base = "shamanElemental",
            weights = {
                stamina = 1,
                intellect = 0.6,
                spirit = 0.05,
                armor = 0.02,
                spellPower = 1,
                spellDamage = 1,
                mana = 1.5,
                crit = 0.29,
                hit = 0.6,
                haste = 0.4,
            },
        },
        {
            id = "pvpShamanEnhancement",
            base = "shamanEnhancement",
            weights = {
                strength = 1,
                agility = 0.6,
                stamina = 1.2,
                intellect = 0.9,
                spirit = 0.05,
                armor = 0.02,
                attackPower = 0.5,
                spellPower = 0.6,
                spellDamage = 0.6,
                mana = 2,
                crit = 1.07,
                hit = 1,
                expertise = 0.5,
                haste = 0.4,
                weaponDps = 7.2,
                offhandDps = 3.6,
            },
        },
        {
            id = "pvpShamanRestoration",
            base = "shamanRestoration",
            weights = {
                stamina = 1.67,
                intellect = 0.83,
                spirit = 0.42,
                armor = 0.03,
                spellPower = 1,
                healing = 1,
                mana = 2.5,
                crit = 0.36,
                haste = 0.4,
            },
        },
    },
    [8] = {
        {
            id = "pvpMageFrost",
            base = "mageFrost",
            weights = {
                stamina = 1,
                intellect = 0.25,
                spirit = 0.05,
                armor = 0.02,
                spellPower = 1,
                spellDamage = 1,
                mana = 1,
                crit = 0.5,
                hit = 0.5,
                haste = 0.3,
                rangedDps = 0.5,
            },
        },
        {
            id = "pvpMageArcane",
            base = "mageArcane",
            weights = {
                stamina = 1,
                intellect = 0.6,
                spirit = 0.1,
                armor = 0.02,
                spellPower = 1,
                spellDamage = 1,
                mana = 1,
                crit = 0.6,
                hit = 0.5,
                haste = 0.3,
                rangedDps = 0.5,
            },
        },
        {
            id = "pvpMageFire",
            base = "mageFire",
            weights = {
                stamina = 1,
                intellect = 0.3,
                spirit = 0.05,
                armor = 0.02,
                spellPower = 1,
                spellDamage = 1,
                mana = 0.8,
                crit = 0.7,
                hit = 0.5,
                haste = 0.3,
                rangedDps = 0.5,
            },
        },
    },
    [9] = {
        {
            id = "pvpWarlockDemonology",
            base = "warlockDemonology",
            weights = {
                stamina = 1.43,
                intellect = 0.5,
                spirit = 0.14,
                armor = 0.03,
                spellPower = 1,
                spellDamage = 1,
                mana = 0.3,
                crit = 0.5,
                hit = 0.8,
                haste = 0.4,
                rangedDps = 0.5,
            },
        },
        {
            id = "pvpWarlockAffliction",
            base = "warlockAffliction",
            weights = {
                stamina = 1.43,
                intellect = 0.36,
                spirit = 0.14,
                armor = 0.03,
                spellPower = 1,
                spellDamage = 1,
                mana = 0.3,
                crit = 0.41,
                hit = 0.86,
                haste = 0.3,
                rangedDps = 0.5,
            },
        },
        {
            id = "pvpWarlockDestruction",
            base = "warlockDestruction",
            weights = {
                stamina = 1.54,
                intellect = 0.46,
                spirit = 0.1,
                armor = 0.03,
                spellPower = 1,
                spellDamage = 1,
                mana = 0.3,
                crit = 0.66,
                hit = 0.92,
                haste = 0.77,
                rangedDps = 0.5,
            },
        },
    },
    [11] = {
        {
            id = "pvpCat",
            base = "feralCat",
            weights = {
                strength = 1.1,
                agility = 1.2,
                stamina = 1.25,
                intellect = 0.25,
                spirit = 0.04,
                armor = 0.02,
                attackPower = 0.5,
                feralAttackPower = 0.5,
                mana = 0.5,
                crit = 1.07,
                hit = 1.5,
                expertise = 0.6,
                haste = 0.2,
                weaponDps = 4.43,
            },
        },
        {
            id = "pvpCarrier",
            base = "feralBear",
            weights = {
                strength = 0.3,
                agility = 0.6,
                stamina = 1.35,
                intellect = 0.35,
                armor = 0.15,
                attackPower = 0.15,
                feralAttackPower = 0.15,
                healing = 0.3,
                dodge = 0.2,
                crit = 0.25,
                hit = 0.5,
                expertise = 0.5,
                haste = 0.1,
                weaponDps = 1.2,
            },
        },
        {
            id = "pvpBalance",
            base = "druidBalance",
            weights = {
                stamina = 1,
                intellect = 0.6,
                spirit = 0.05,
                armor = 0.02,
                spellPower = 1,
                spellDamage = 1,
                mana = 1,
                crit = 0.57,
                hit = 0.5,
                haste = 0.6,
            },
        },
        {
            id = "pvpRestoration",
            base = "druidRestoration",
            weights = {
                stamina = 1.67,
                intellect = 0.85,
                spirit = 0.8,
                armor = 0.03,
                spellPower = 1,
                healing = 1,
                mana = 1.5,
                crit = 0.4,
                haste = 0.4,
            },
        },
    },
}

-- What a player on foot misses, dodges and parries at equal level: 5% each,
-- and 4% of the spells. Dual wielding misses 24%: past the cap a point of hit
-- still removes misses of the plain blows.
Pvp.hitCaps = { melee = 5, ranged = 5, spell = 4 }
Pvp.expertiseCaps = { dodge = 5, parry = 10, parryValue = 0.5 }
Pvp.dualWieldPastCap = 0.25

local byID = {}
for classID, rows in pairs(Pvp.list) do
    for _, row in ipairs(rows) do
        row.classID = classID
        byID[row.id] = row
        -- Named after the build it comes from; a carrier by what it does.
        for _, names in ipairs({ addon.L.upgradeManualModelNames, addon.L.upgradeModes }) do
            names[row.id] = names[row.id] or addon.L.upgradePvpBuild:format(names[row.base])
        end
    end
end

--- The build against players with this id, for this class.
function Pvp.get(id, classID)
    local row = byID[id]
    return row and row.classID == classID and row or nil
end

--- Turns the finished weights of the base build into those against players.
--- `ratings` is the rating points for 1% of each statistic.
function Pvp.apply(context, row, ratings)
    context.pvp, context.modelId, context.baseModelId = true, row.id, row.base
    context.weights, context.percentWeights, context.missPercentWeight = {}, {}, nil
    for stat, weight in pairs(row.weights) do
        context.weights[stat] = weight
        if ratings[stat] and weight > 0 then
            context.percentWeights[stat] = weight * ratings[stat]
        end
    end
end
