local _, addon = ...
local Druid, Paladin, Specs = addon.DruidUpgrade, addon.PaladinUpgrade, addon.ClassSpecs
local Pvp = addon.PvpWeights
-- Bump `version` whenever weights or scoring rules change: services discard
-- comparisons computed by an older version. Version 6 joins the version 5
-- weights and caps with the comparison contract of the 2.31 line. Version 7
-- treats an unreadable shield block value as unknown when it is weighted
-- and takes the Cat weights from the timesaver.gg Forever set. Version 8
-- converts ratings with the level-60 table whenever the client gives no
-- conversion (other members, levels below 60), weighs every generic role per
-- percent and knows resistances and attack power against a creature type as
-- unweighted stats (Forever probe, 3.2.1). Version 9 recognizes every
-- specialization from its talents (ClassSpecs) and gives the Restoration
-- Druid its own healing weights. Version 10 values the "Use:", "Equip:"
-- and "Chance on hit:" lines as average stats (ItemEffects) and ignores
-- enchants on both sides of a comparison. Version 11 also values what spells,
-- blows and blocks set off. Version 12 uses the rates measured on Forever and
-- estimates creatures, healing, weaknesses of the target and class spells.
-- Version 17 values the speed of a weapon, measures the off hand, lowers the
-- hit and expertise caps below level 60 and knows the weapon type talents.
local Upgrade = { version = 18 }
addon.Upgrade = Upgrade

local slots = {
    INVTYPE_HEAD = { "HeadSlot" },
    INVTYPE_NECK = { "NeckSlot" },
    INVTYPE_SHOULDER = { "ShoulderSlot" },
    INVTYPE_CLOAK = { "BackSlot" },
    INVTYPE_CHEST = { "ChestSlot" },
    INVTYPE_ROBE = { "ChestSlot" },
    INVTYPE_WRIST = { "WristSlot" },
    INVTYPE_HAND = { "HandsSlot" },
    INVTYPE_WAIST = { "WaistSlot" },
    INVTYPE_LEGS = { "LegsSlot" },
    INVTYPE_FEET = { "FeetSlot" },
    INVTYPE_FINGER = { "Finger0Slot", "Finger1Slot" },
    INVTYPE_TRINKET = { "Trinket0Slot", "Trinket1Slot" },
    INVTYPE_WEAPON = { "MainHandSlot", "SecondaryHandSlot" },
    INVTYPE_WEAPONMAINHAND = { "MainHandSlot" },
    INVTYPE_WEAPONOFFHAND = { "SecondaryHandSlot" },
    INVTYPE_2HWEAPON = { "MainHandSlot" },
    INVTYPE_SHIELD = { "SecondaryHandSlot" },
    INVTYPE_HOLDABLE = { "SecondaryHandSlot" },
    INVTYPE_RANGED = { "RangedSlot" },
    INVTYPE_RANGEDRIGHT = { "RangedSlot" },
    INVTYPE_THROWN = { "RangedSlot" },
    -- Librams, idols and totems. Forever relics carry only equip effects in the
    -- 71346 item data, so they compare only when native stats are readable.
    INVTYPE_RELIC = { "RangedSlot" },
}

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
local classPrimary = {
    [1] = "strength",
    [2] = "strength",
    [3] = "agility",
    [4] = "agility",
    [5] = "intellect",
    [6] = "strength",
    [7] = "intellect",
    [8] = "intellect",
    [9] = "intellect",
    [10] = "agility",
    [11] = "agility",
    [12] = "agility",
    [13] = "intellect",
}
-- The only damage kind a class deals. Shaman and Druid have two. The client
-- names a primary stat for the specialization it shows, which with few or no
-- talents can be another one: a Paladin read as Holy has Intellect and is not
-- a caster for that.
local damageKinds = {
    [1] = "physical",
    [2] = "physical",
    [3] = "physical",
    [4] = "physical",
    [5] = "caster",
    [8] = "caster",
    [9] = "caster",
}
Upgrade.damageKinds = damageKinds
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

local primaryStats = { [1] = "strength", [2] = "agility", [4] = "intellect" }
-- Forever's item armor subclasses. Only the eight armor slots use this preference.
local classArmor = { [1] = 3, [2] = 3, [3] = 2, [4] = 2, [5] = 1, [7] = 2, [8] = 1, [9] = 1, [11] = 2 }
local heavierArmor = { [1] = 4, [2] = 4, [3] = 3, [7] = 3 }
local armorSlots = {
    INVTYPE_HEAD = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_CHEST = true,
    INVTYPE_ROBE = true,
    INVTYPE_WRIST = true,
    INVTYPE_HAND = true,
    INVTYPE_WAIST = true,
    INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
}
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
-- An off-hand swing deals half damage before talents. The physical tables
-- measure the off hand (`offhandDps`) with its talent at full ranks.
local offhandFactor = 0.5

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
local twoHandSpeed, oneHandSpeed, daggerSubclass = 3.5, 2.6, 15

-- Hit chance (percent) that removes misses against a level-63 raid boss on
-- Forever 1.60.1: 8% for melee, ranged and special attacks, 17% for spells.
-- Sources (consulted 2026-12-21): Icy Veins Forever Protection Warrior and
-- Feral stat priorities, method.gg "How does hit chance work in WoW Forever",
-- conquestcapped.com Forever hit cap and the timesaver.gg Upgrade Finder,
-- whose weights stop at the 8% cap.
Upgrade.hitCaps = { melee = 8, ranged = 8, spell = 17 }
-- Expertise removes the boss's 6.5% dodge, then up to 14% its parry, which
-- only matters when attacking from the front (tanks). timesaver.gg values the
-- second band at 46/115 of the first for Protection Warriors.
Upgrade.expertiseCaps = { dodge = 6.5, parry = 14, parryValue = 0.4 }
-- Below level 60 there are no raid bosses: the caps are those of an enemy two
-- levels above, as in dungeons (WoWSims Forever, attack table).
local levellingHitCaps = { melee = 6, ranged = 6, spell = 6 }
local levellingExpertiseCaps = { dodge = 6, parry = 6, parryValue = 0.4 }

--- The hit caps and the expertise caps that matter at a level.
function Upgrade.capsAt(level)
    if level and level < 60 then
        return levellingHitCaps, levellingExpertiseCaps
    end
    return Upgrade.hitCaps, Upgrade.expertiseCaps
end
-- Past the yellow cap a dual-wielding melee still removes some white misses
-- (about 27-29% are needed); timesaver.gg calls that value small.
local dualWieldPastCap = 0.1

-- Piecewise value bands for the capped stats: { upper percent, multiplier }.
local function capRules(context, classID)
    local kind = "melee"
    if context.scale == "caster" or context.scale == "HEALER" then
        kind = "spell"
    elseif context.scale == "physical" and classID == 3 and context.attack ~= "melee" then
        kind = "ranged"
    end
    local tank = context.role == "TANK"
    local hitCaps, expertiseCaps = Upgrade.capsAt(context.level)
    local pastCap = dualWieldPastCap
    if context.pvp then
        hitCaps, expertiseCaps, pastCap = Pvp.hitCaps, Pvp.expertiseCaps, Pvp.dualWieldPastCap
    end
    local past = (kind == "melee" and context.dualWield and not tank) and pastCap or 0
    local rules = { hit = { kind = kind, bands = { { hitCaps[kind], 1 }, { math.huge, past } } } }
    if kind == "melee" then
        local caps = expertiseCaps
        rules.expertise = {
            bands = tank and { { caps.dodge, 1 }, { caps.parry, caps.parryValue }, { math.huge, 0 } }
                or { { caps.dodge, 1 }, { math.huge, 0 } },
        }
    end
    context.caps = rules
    return context
end

-- Value, in percent at full weight, of the band between `from` and `to`.
local function covered(bands, from, to)
    local total, low = 0, 0
    for _, band in ipairs(bands) do
        local a, b = math.max(from, low), math.min(to, band[1])
        if b > a then
            total = total + (b - a) * band[2]
        end
        low = band[1]
    end
    return total
end

-- Applies the current character's hit and expertise (percentages read from
-- the client) and their per-rating conversion. Without both, the stat stays
-- uncapped and a comparison that changes it is marked partial.
function Upgrade.applyCombatState(context, state, factors)
    context.capState = {}
    for stat, rule in pairs(context.caps or {}) do
        local current = state and (stat == "hit" and state.hit and state.hit[rule.kind] or state[stat])
        local factor = factors and factors[stat]
        if type(current) == "number" and stat == "hit" and rule.kind == "spell" then
            current = current + (context.schoolHit or 0)
        end
        if type(current) == "number" and type(factor) == "number" and factor > 0 then
            context.capState[stat] = { current = current, factor = factor }
        end
    end
    return context
end

function Upgrade.slotOptions(invType)
    return slots[invType]
end

function Upgrade.isArmorSlot(item)
    return armorSlots[item.invType] == true
end

-- A modeled preference, not an item-use eligibility test. Returns whether the
-- armor type may be suggested automatically, and whether it is lighter than
-- the class preference. One kind lighter is suggested through its score: the
-- lower armor value already counts against it, and no Forever armor-type bonus
-- was found that would justify a further penalty. Two kinds lighter never is,
-- and cloth only for a caster or a healer.
function Upgrade.recommendsArmor(item, context)
    local preferred = context.preferredArmor
    if
        not preferred
        or not item.armor
        or not Upgrade.isArmorSlot(item)
        or not addon.isInteger(item.subclass, 1, 4)
    then
        return true, false
    end
    local lighter = item.subclass < preferred
    local allowed = item.subclass == preferred
        or item.subclass == preferred - 1
            and (item.subclass > 1 or context.scale == "caster" or context.scale == "HEALER")
    return allowed, lighter
end

-- Only verified native spec-to-model mappings belong in specs. Existing
-- models use committed talent evidence until Forever's mappings are verified.
local registry = {
    [Druid.classID] = {
        specs = {},
        variants = {
            feralBear = function(context, talents)
                context.role = "TANK"
                context.weights, context.percentWeights, context.missPercentWeight =
                    Druid.weights("feralBear", talents)
            end,
            feralCat = function(context, talents)
                context.role = "DAMAGER"
                context.weights, context.percentWeights = Druid.weights("feralCat", talents)
            end,
        },
        infer = function(combat, talents, mode)
            if mode then
                return Druid.scale(combat.role, talents, mode)
            end
            local feral = Druid.scale("DAMAGER", talents)
            if feral and combat.role ~= "HEALER" then
                return combat.role == "TANK" and "feralBear" or feral
            end
        end,
    },
    [Paladin.classID] = {
        specs = {},
        variants = {
            retribution = function(context, _, ranks)
                context.role = "DAMAGER"
                context.weights, context.percentWeights = Paladin.weights(ranks)
                context.twoHandedWeight = Paladin.twoHandedWeight(ranks)
                context.weaponSpeed = weaponSpeeds[Paladin.classID]
                -- Seal of Command strikes with the weapon: without its speed
                -- the comparison is not complete.
                context.speedRequired = ranks.command ~= nil or nil
            end,
        },
        infer = function(combat, talents, mode)
            -- Without a role of the client a few Retribution points do not
            -- outweigh a Holy or Protection build.
            local tree = Specs.tree(Paladin.classID, talents)
            if not mode and not combat.role and tree and tree ~= 3 then
                return nil
            end
            local ranks = Paladin.retribution(combat, talents, mode)
            if ranks then
                local points = 0
                for _, rank in pairs(ranks) do
                    points = points + rank
                end
                -- The tree also counts the Retribution talents without a
                -- weight of their own.
                if mode == "physical" or ranks.command or points >= 3 or tree == 3 then
                    return "retribution", ranks
                end
            end
        end,
    },
}

local function manualChoice(classID, key)
    if type(key) ~= "string" then
        return
    end
    local kind, id = key:match("^(%a+):(%w+)$")
    if kind == "model" then
        -- A build against players starts from the one it comes from.
        local pvp = Pvp.get(id, classID)
        id = pvp and pvp.base or id
        local models = registry[classID]
        if models and models.variants[id] then
            return kind, id, models.variants[id], nil, pvp
        end
        local spec = Specs.get(id, classID)
        if spec then
            return kind, id, nil, spec, pvp
        end
    elseif kind == "generic" and classPrimary[classID] and roleWeights[id] then
        return kind, id
    end
end

function Upgrade.manualProfiles(member)
    local rows, models = {}, registry[member.classID]
    for id in pairs(models and models.variants or {}) do
        rows[#rows + 1] = { key = "model:" .. id, id = id, kind = "model" }
    end
    table.sort(rows, function(a, b)
        return a.id < b.id
    end)
    for _, spec in ipairs(Specs.list[member.classID] or {}) do
        rows[#rows + 1] = { key = "model:" .. spec.id, id = spec.id, kind = "model" }
    end
    for _, pvp in ipairs(Pvp.list[member.classID] or {}) do
        rows[#rows + 1] = { key = "model:" .. pvp.id, id = pvp.id, kind = "model", pvp = true }
    end
    if classPrimary[member.classID] then
        for _, id in ipairs({ "TANK", "HEALER", "physical", "caster" }) do
            rows[#rows + 1] = { key = "generic:" .. id, id = id, kind = "generic" }
        end
    end
    return rows
end

local function declaresHealing(combat)
    for _, role in ipairs(addon.Profile.rolesOf(addon.Profile.declaredRoles(combat))) do
        if role == "HEALER" then
            return true
        end
    end
    return false
end

-- Pure active-build resolution: verified native mapping (explicit model),
-- committed evidence, then generic fallback. An explicit local simulation
-- replaces only the comparison context, never the active profile.
function Upgrade.resolveBuild(member, profile, mode)
    local combat = profile.combat or {}
    local committed = profile.buildStatus == "committed" or profile.buildStatus == nil
    -- The role the member declared in the profile overrides the observed one,
    -- as in earlier engine versions; it is the player's own statement. Of
    -- several declared roles the active build tells which one is played.
    local declared = addon.Profile.playedRole(combat)
    if declared then
        combat = setmetatable({ role = declared }, { __index = combat })
    end
    local talents = committed and profile.talents and profile.talents.values or {}
    -- Between tank and healer the talents in play come before both: a member
    -- who does the two keeps one declaration while the talents change, and the
    -- client may still name the role of the other build.
    local played = Specs.playedRole(member.classID, talents, combat.role, declaresHealing(combat))
    if played ~= combat.role then
        combat = setmetatable({ role = played }, { __index = combat })
        declared = declared and played
    end
    local simulation = roleWeights[mode] and mode or nil
    local models = registry[member.classID]
    local variant, ranks, source
    if models then
        if simulation then
            variant, ranks = models.infer(combat, talents, simulation)
            source = "simulation"
        elseif committed and profile.talents then
            local explicit = models.specs[combat.specialization]
            if explicit then
                variant, ranks = explicit(combat, talents)
            end
            if variant then
                source = "explicit"
            else
                variant, ranks = models.infer(combat, talents)
                source = "inferred"
            end
        end
        -- Druids tank only in Bear Form, so a tank role (declared, or observed
        -- in a committed build) selects the Bear model without talent evidence;
        -- the generic tank table would value parry and block, which Bears lack.
        local role = declared or (committed and combat.role) or nil
        if not variant and not simulation and member.classID == Druid.classID and role == "TANK" then
            variant, source = "feralBear", "inferred"
        end
    end
    local model = variant and models.variants[variant]
    -- The other specializations: the tree with most committed ranks, when it
    -- plays the role asked for, declared or observed.
    local spec = not model
            and committed
            and profile.talents
            and Specs.infer(member.classID, talents, simulation or combat.role)
        or nil
    if spec then
        variant, source = spec.id, simulation and "simulation" or "inferred"
    end
    return {
        classID = member.classID,
        specialization = committed and combat.specialization or nil,
        group = committed and profile.talents and profile.talents.group or nil,
        configID = committed and profile.talents and profile.talents.configID or nil,
        level = member.level,
        observedAt = committed and profile.talents and profile.talents.observedAt or nil,
        role = declared or committed and combat.role or nil,
        talents = talents,
        simulation = simulation,
        variant = (model or spec) and variant or nil,
        model = model,
        spec = spec,
        ranks = ranks,
        source = (model or spec) and source or (simulation and "simulation" or "fallback"),
        supported = (model or spec) ~= nil and not simulation and committed,
    }
end

-- Level-60 combat ratings per 1% (forever-stat-weights-71542.md). The
-- Forever probe of 3.2.1 (client 1.60.1.71619, a level-50 character) read
-- exactly these conversions from GetCombatRatingBonusForCombatRatingValue,
-- for melee, ranged and spell hit, crit and haste alike: on Forever the
-- conversion does not depend on the level, at least between 50 and 60, nor
-- on the attack kind. The table is the conversion whenever the client gives
-- none (another member, an unanswered read) and below level 60.
local level60RatingsPerPercent =
    { hit = 10, crit = 14, haste = 10, expertise = 10, dodge = 12, parry = 15, blockRating = 5 }
Upgrade.level60RatingsPerPercent = level60RatingsPerPercent

-- The reader's keys for the ranged and spell conversions of a stat.
local kindRatingKeys = {
    ranged = { hit = "rangedHit", crit = "rangedCrit", haste = "rangedHaste" },
    spell = { hit = "spellHit", crit = "spellCrit", haste = "spellHaste" },
}

local function usableFactor(value)
    return type(value) == "number" and value == value and value > 0 and value < math.huge
end

--- Sets `context.ratingFactors` (percent per rating point) for every stat the
--- model weighs per percent. The client's own conversion (`client`, from
--- UpgradeReader.ratingFactors) comes first, for the attack kind the model
--- scores (melee, ranged or spell); a stat it does not answer uses the
--- level-60 table. `context.ratingFactorSources` says which, per stat.
function Upgrade.applyRatingFactors(context, client)
    local factors, sources = {}, {}
    local hit = context.caps and context.caps.hit
    local keys = kindRatingKeys[hit and hit.kind] or {}
    for stat in pairs(context.percentWeights or {}) do
        local ratings = level60RatingsPerPercent[stat]
        local read = client and client[keys[stat] or stat]
        if usableFactor(read) then
            factors[stat], sources[stat] = read, "client"
        elseif ratings then
            factors[stat], sources[stat] = 1 / ratings, "level60"
        end
    end
    context.ratingFactors, context.ratingFactorSources = factors, sources
    return factors
end

--- The conversion the hit and expertise caps use: the client's own, else
--- the level-60 table (same precedence as `applyRatingFactors`).
function Upgrade.capFactors(context, client)
    local factors = {}
    for stat, rule in pairs(context.caps or {}) do
        local key = kindRatingKeys[rule.kind] and kindRatingKeys[rule.kind][stat] or stat
        local read = client and client[key]
        factors[stat] = usableFactor(read) and read or 1 / level60RatingsPerPercent[stat]
    end
    return factors
end

-- Defense. Items carry DEFENSE_SKILL_RATING and CR_DEFENSE_SKILL converts
-- 1 rating to 1 defense skill point (per100 = 100 in the 3.2.1 probe). The
-- client does not report it through GetCombatRating (0 with 9 rating worn)
-- and UnitDefense is missing from client 71619, so the owner checked it in
-- game: removing 6 defense without changing Agility moved dodge from 22.724%
-- to 22.484%, exactly 0.04% per point, the classic rule (each point also
-- adds 0.04% to miss, parry and block and removes 0.04% from the chance to
-- be critically hit).
Upgrade.defensePerPoint = { miss = 0.04, dodge = 0.04, parry = 0.04, block = 0.04, critTaken = 0.04 }
Upgrade.defenseSkillPerRating = 1
-- The avoidance each tank model can use. A Bear cannot parry or block; it
-- keeps miss, dodge and the lower chance to be critically hit.
local defenseAvoidance = {
    TANK = { "miss", "dodge", "parry", "block", "critTaken" },
    feralBear = { "miss", "dodge", "critTaken" },
}
-- The per-percent weight of each avoidance, from the model's own per-percent
-- weights. A miss avoids the hit as a dodge does, so it takes the dodge
-- weight (without a Bear's rage from Natural Reaction, which only dodges
-- give). A critical hit deals twice the damage, so 1% fewer crits saves one
-- normal hit per hundred, as 1% more dodge does: critTaken takes the same
-- weight as a miss.
local function avoidanceWeight(context, kind)
    local percents = context.percentWeights or {}
    if kind == "miss" or kind == "critTaken" then
        return context.missPercentWeight or percents.dodge
    elseif kind == "block" then
        return percents.blockRating
    elseif kind == "dodge" or kind == "parry" then
        return percents[kind]
    end
end

--- Replaces a tank model's defense weight with the avoidance a defense
--- point gives, when `Upgrade.defensePerPoint` is set; otherwise nothing.
function Upgrade.applyDefenseModel(context, perPoint)
    perPoint = perPoint or Upgrade.defensePerPoint
    local kinds = defenseAvoidance[context.scale]
    if type(perPoint) ~= "table" or not kinds then
        return context
    end
    local weight, parts = 0, {}
    for _, kind in ipairs(kinds) do
        local value = avoidanceWeight(context, kind)
        if type(perPoint[kind]) == "number" and value then
            parts[kind] = perPoint[kind] * value * Upgrade.defenseSkillPerRating
            weight = weight + parts[kind]
        end
    end
    context.weights.defense = weight
    context.defenseModel = { perPoint = perPoint, parts = parts }
    return context
end

local function finishContext(context, classID, pvp)
    if pvp then
        Pvp.apply(context, pvp, level60RatingsPerPercent)
    end
    capRules(context, classID)
    Upgrade.applyDefenseModel(context)
    Upgrade.applyRatingFactors(context, nil)
    return context
end

function Upgrade.context(member, profile, primary, dualWield, mode, manualKey)
    local manualKind, manualId, manualModel, manualSpec, pvp
    if manualKey ~= nil then
        manualKind, manualId, manualModel, manualSpec, pvp = manualChoice(member.classID, manualKey)
        if not manualKind then
            return nil
        end
        -- Dual wield stays: it is the character's own capability (observed
        -- by the caller), and the dual-wield band past the hit cap needs it.
        profile, primary = { buildStatus = "manual" }, nil
        mode = manualKind == "generic" and manualId or nil
    end
    local combat = profile.combat or {}
    local fallback = profile.buildStatus ~= nil and profile.buildStatus ~= "committed"
    local context = {
        level = member.level,
        preferredArmor = member.level and member.level >= 40 and heavierArmor[member.classID]
            or classArmor[member.classID],
        dualWield = dualWield,
        skills = combat.skills or {},
        armor = combat.armor or {},
        talents = {},
        buildStatus = profile.buildStatus,
    }
    local build
    if manualKind then
        build = {
            classID = member.classID,
            level = member.level,
            talents = {},
            ranks = {},
            model = manualModel,
            variant = (manualModel or manualSpec) and manualId or nil,
            spec = manualSpec,
            source = "simulation",
            supported = false,
            simulation = mode or manualSpec and manualSpec.mode or "physical",
        }
    else
        build = Upgrade.resolveBuild(member, profile, mode)
    end
    local talentIdentity = {}
    for i, talent in ipairs(build.talents) do
        if
            member.classID == 4
            and profile.buildStatus == "committed"
            and not build.simulation
            and talent.nodeID == 105709
            and talent.entryID == 130438
            and talent.spellID == 399956
            and talent.rank == 1
        then
            context.mutilateObserved = true
        end
        talentIdentity[i] = {
            nodeID = talent.nodeID,
            entryID = talent.entryID,
            spellID = talent.spellID,
            rank = talent.rank,
        }
    end
    context.buildIdentity = {
        classID = build.classID,
        specialization = build.specialization,
        group = build.group,
        configID = build.configID,
        level = build.level,
        talents = talentIdentity,
        role = build.role,
    }
    context.buildObservedAt = build.observedAt
    context.combatObservedAt = combat.observedAt
    context.talentsObserved = not fallback and profile.talents ~= nil and profile.talents.values ~= nil
    context.modelKind = (build.model or build.spec) and "specific" or "generic"
    context.variant = build.variant
    context.modelSource, context.modelSupported = build.source, build.supported
    context.simulation = build.simulation
    local role = build.role
    local talents = build.talents
    if build.model then
        context.scale = build.variant
        if manualKind then
            -- No observed ranks are supplied to an explicitly chosen model.
            local ok = pcall(build.model, context, talents, build.ranks)
            if not ok or type(context.weights) ~= "table" or not next(context.weights) then
                return nil
            end
            for _, weight in pairs(context.weights) do
                if type(weight) ~= "number" or weight ~= weight or math.abs(weight) == math.huge then
                    return nil
                end
            end
            context.simulation = context.role == "TANK" and "TANK"
                or context.role == "HEALER" and "HEALER"
                or "physical"
        else
            build.model(context, talents, build.ranks)
        end
        context.inferred = fallback or profile.talents == nil
        return finishContext(context, member.classID, pvp)
    end
    primary = not fallback and (primary or combat.primary) or nil
    local spec = build.spec
    if spec then
        -- The talents say more than the role and primary stat of the client:
        -- a Shaman with Enhancement talents fights in melee whatever stat the
        -- client names.
        context.modelId, context.attack = spec.id, spec.attack
        mode = spec.mode
    end
    local stat = primaryStats[primary] or classPrimary[member.classID]
    -- What the class can play comes before the client's primary stat, and for
    -- Shaman and Druid so do the first talents.
    local kind = damageKinds[member.classID] or Specs.damageKind(member.classID, talents)
    if role == "HEALER" or kind == "caster" then
        stat = "intellect"
    elseif kind == "physical" and stat == "intellect" then
        stat = classPrimary[member.classID] == "strength" and "strength" or "agility"
    end
    if not stat then
        return nil
    end
    local scale = role == "TANK" and "TANK"
        or role == "HEALER" and "HEALER"
        or (stat == "intellect" and "caster" or "physical")
    if roleWeights[mode] then
        scale = mode
        role = (mode == "TANK" or mode == "HEALER") and mode or "DAMAGER"
        if mode == "caster" or mode == "HEALER" then
            stat = "intellect"
        elseif mode == "physical" and stat == "intellect" then
            stat = classPrimary[member.classID] == "strength" and "strength" or "agility"
        end
    end
    local weights = { stamina = 0.2 }
    for key, value in pairs(roleWeights[scale]) do
        weights[key] = value
    end
    for key, value in pairs(classWeights[scale] and classWeights[scale][member.classID] or {}) do
        weights[key] = value
    end
    for key, value in pairs(spec and spec.weights or {}) do
        weights[key] = value
    end
    if not weights[stat] then
        weights[stat] = role == "TANK" and 0.55 or 1
    end
    local invalidTalent = false
    -- Only a recognized build is known to use the strikes the share counts.
    if spec and scale == "physical" then
        context.weaponSpeed = spec.weaponSpeed or weaponSpeeds[member.classID]
    end
    for _, talent in ipairs(talents) do
        -- Shadow Focus counts for one school: the client leaves it out of the
        -- spell hit it reports.
        if talent.spellID == 15260 and scale == "caster" and addon.isInteger(talent.rank, 1, 5) then
            context.schoolHit = talent.rank
        end
        local rule = talentRules[talent.spellID]
        if rule then
            -- A foreign talent or impossible rank is incomplete evidence, not a bonus.
            if rule.classID ~= member.classID or not addon.isInteger(talent.rank, 1, rule.maxRank) then
                invalidTalent = true
            else
                context.talents[#context.talents + 1] = talent
            end
        end
    end
    -- The measured off hand has its talent at full ranks: a character starts
    -- from the value without it, and `score` adds the ranks observed.
    local training = offhandTalents[member.classID]
    if training and scale == "physical" and not manualKind then
        context.offhandShare = 1 / (1 + talentRules[training].perRank * talentRules[training].maxRank)
    end
    context.role, context.scale, context.weights = role, scale, weights
    context.primaryInput, context.primaryStat = primary, stat
    -- Generic weights are per rating point at the level-60 conversion.
    -- Expressed per 1%, they value a rating with the conversion the client
    -- reads for the scored attack kind (melee, ranged for Hunters, spell for
    -- casters and healers), else with the level-60 table. The 3.2.1 probe
    -- read the same conversion for all three kinds, so the per-percent
    -- weights are those of the sourced per-rating ones, for every role.
    local percents = {}
    for key, ratings in pairs(level60RatingsPerPercent) do
        if (weights[key] or 0) > 0 then
            percents[key] = weights[key] * ratings
        end
    end
    context.percentWeights, context.derivedPercentWeights = percents, true
    context.inferred = fallback
        or invalidTalent
        or (build.source == "fallback" and registry[member.classID] ~= nil)
        or profile.talents == nil
        or (not spec and (role == nil or primaryStats[primary] == nil))
    return finishContext(context, member.classID, pvp)
end

function Upgrade.manualContext(member, key, dualWield)
    if not member or not key then
        return nil
    end
    return Upgrade.context(member, {}, nil, dualWield, nil, key)
end

local statOrder = {
    "strength",
    "agility",
    "stamina",
    "intellect",
    "spirit",
    "armor",
    "attackPower",
    "feralAttackPower",
    "rangedAttackPower",
    "spellPower",
    "spellDamage",
    "holyDamage",
    "healing",
    "defense",
    "dodge",
    "parry",
    "blockRating",
    "blockValue",
    "hit",
    "expertise",
    "crit",
    "haste",
    "mana",
    "weaponDps",
    "attackSpeed",
    "spellHit",
    "spellCrit",
    "rangedHit",
    "rangedCrit",
    "meleePower",
    "reflected",
    "fightMana",
    "survival",
    "healerMana",
    "tankPower",
    "feralHit",
    "offhandHit",
    "petAttack",
    "petSpell",
    "physicalCrit",
    "strike",
}

-- Bonuses of one attack kind (ItemEffects), in points of the stat that weighs
-- them: they count only for a model that attacks that way, for a tank, for a
-- healer, for who attacks at all or for everyone, and with `classes` only for
-- the classes that can use them. `survival` is damage avoided or healed, in
-- points of Stamina. `strike` is damage that depends on no blow and no spell
-- of the wearer: it does not grow with either, so it weighs once, as the one
-- the model values more (`directDamageWeight`).
local kindStats = {
    attackSpeed = { stat = "haste", melee = true, ranged = true },
    spellHit = { stat = "hit", spell = true },
    spellCrit = { stat = "crit", spell = true },
    rangedHit = { stat = "hit", ranged = true },
    rangedCrit = { stat = "crit", ranged = true },
    physicalCrit = { stat = "crit", melee = true, ranged = true },
    meleePower = { stat = "attackPower", melee = true },
    reflected = { stat = "attackPower", tank = true },
    fightMana = { stat = "mana", attacker = true },
    survival = { stat = "stamina", all = true },
    healerMana = { stat = "mana", healer = true },
    tankPower = { stat = "attackPower", tank = true },
    feralHit = { stat = "hit", melee = true, classes = { [11] = true } },
    offhandHit = { stat = "hit", melee = true, classes = { [1] = true, [4] = true, [7] = true } },
    petAttack = { stat = "attackPower", all = true, classes = { [3] = true } },
    petSpell = { stat = "spellDamage", all = true, classes = { [9] = true } },
    strike = { stat = "attackPower", all = true },
}
Upgrade.kindStats = kindStats

-- What one point of `strike` weighs: the attack power or the spell damage that
-- would deal the same damage (ItemEffects).
local function directDamageWeight(weights)
    local effects = addon.ItemEffects
    local spell = (weights.spellDamage or 0) * effects.castTime / effects.attackPowerPerDps
    return math.max(weights.attackPower or 0, spell)
end

-- Stats no role weighs (UpgradeReader maps them from the 3.2.1 probe keys).
-- They score zero and appear in the detail as plain changes.
Upgrade.unweightedStats = {}
for _, school in ipairs({ "holy", "fire", "nature", "frost", "shadow", "arcane" }) do
    Upgrade.unweightedStats[#Upgrade.unweightedStats + 1] = school .. "Resistance"
end
for _, creature in ipairs({
    "Humanoid",
    "Beast",
    "Demon",
    "Dragonkin",
    "Elemental",
    "Giant",
    "Mechanical",
    "Undead",
}) do
    Upgrade.unweightedStats[#Upgrade.unweightedStats + 1] = "attackPowerVs" .. creature
end
for _, stat in ipairs(Upgrade.unweightedStats) do
    statOrder[#statOrder + 1] = stat
end

-- Legacy scoring keys whose canonical observations are combat ratings.
-- Raw model weights are retained for diagnosis, not a level/scenario conversion.
local ratingStats = {
    "defense",
    "dodge",
    "parry",
    "blockRating",
    "hit",
    "expertise",
    "crit",
    "haste",
}

local ratingUnits = {}
for _, stat in ipairs(ratingStats) do
    ratingUnits[stat] = true
end

local function countsFor(only, context)
    local identity = context.buildIdentity
    if only.classes and not only.classes[identity and identity.classID] then
        return false
    end
    local hit = context.caps and context.caps.hit
    return only.all
        or only[hit and hit.kind]
        or only.healer and context.role == "HEALER"
        or only.tank and context.role == "TANK"
        or only.attacker and context.role ~= "HEALER"
end

-- The bonuses of one kind of attack that weigh as each stat.
local kindsOf = {}
for _, kind in ipairs(statOrder) do
    local only = kindStats[kind]
    if only then
        kindsOf[only.stat] = kindsOf[only.stat] or {}
        table.insert(kindsOf[only.stat], kind)
    end
end

--- What counts toward the cap of a stat: the stat itself and the bonuses that
--- hold for one kind of attack only.
function Upgrade.capAmount(stats, stat, context)
    local amount, kinds = stats[stat] or 0, kindsOf[stat]
    for index = 1, kinds and #kinds or 0 do
        local kind = kinds[index]
        if stats[kind] and countsFor(kindStats[kind], context) then
            amount = amount + stats[kind]
        end
    end
    return amount
end

-- What the talents add with this main-hand weapon.
local function weaponTalentPoints(item, context)
    local points = 0
    for _, talent in ipairs(context.talents) do
        local rule = talentRules[talent.spellID]
        local perRank = rule and rule.weapons and rule.role == context.scale and rule.weapons[item.subclass]
        if perRank then
            points = points + perRank * math.min(talent.rank, rule.maxRank) * item.stats.weaponDps
        end
    end
    return points
end

-- The part of a melee weapon's points that follows its average blow, and the
-- speed those points were measured with.
local function blowShare(item, context)
    local rule = context.weaponSpeed
    if not rule or not item.speed or item.speed <= 0 then
        return nil
    end
    return rule.share,
        rule.reference
            or item.invType == "INVTYPE_2HWEAPON" and twoHandSpeed
            or item.subclass == daggerSubclass and rule.dagger
            or oneHandSpeed
end

local function score(item, slot, context, changes, factor)
    local sum = 0
    if not item then
        return sum
    end
    local stats, weights, capState = item.stats, context.weights, context.capState
    local twoHanded = item.invType == "INVTYPE_2HWEAPON" and context.twoHandedWeight
    -- Of the many stats an item has a few: the loop costs little for the others.
    for index = 1, #statOrder do
        local stat = statOrder[index]
        local value = stats[stat]
        if value then
            local only, weighed = kindStats[stat], stat
            if only then
                weighed = countsFor(only, context) and only.stat
            end
            local weight = weighed and weights[weighed] or 0
            if stat == "weaponDps" and slot == "RangedSlot" then
                weight = weights.rangedDps or 0
            elseif stat == "strike" then
                weight = directDamageWeight(weights)
            end
            local offhand = stat == "weaponDps" and slot == "SecondaryHandSlot"
            local measured = offhand and weights.offhandDps
            weight = measured or weight
            if capState and capState[weighed] and weight > 0 then
                -- Capped stats are scored for the whole replacement in `evaluate`.
                value = nil
            end
            if value then
                local conversion = weighed and context.ratingFactors and context.ratingFactors[weighed]
                if conversion and context.percentWeights and context.percentWeights[weighed] then
                    weight = conversion * context.percentWeights[weighed]
                end
                if weight > 0 then
                    for _, talent in ipairs(context.talents) do
                        local rule = talentRules[talent.spellID]
                        if
                            rule
                            and rule.stat == stat
                            and (not rule.role or rule.role == context.scale)
                            and (not rule.slot or slot == rule.slot)
                            and (not rule.invType or rule.invType == item.invType)
                        then
                            weight = weight * (1 + rule.perRank * math.min(talent.rank, rule.maxRank))
                        end
                    end
                    if offhand then
                        weight = weight
                            * (measured and context.offhandShare or not measured and offhandFactor or 1)
                    elseif stat == "weaponDps" and twoHanded then
                        weight = weight * twoHanded
                    end
                end
                local points = value * weight
                if stat == "weaponDps" and slot == "MainHandSlot" and points > 0 then
                    local share, reference = blowShare(item, context)
                    if share then
                        local blow = points * share * item.speed / reference
                        local line = changes.weaponHit or { delta = 0, points = 0 }
                        line.points = line.points + factor * blow
                        line.delta = line.delta + factor * value * item.speed
                        changes.weaponHit = line
                        points, sum = points * (1 - share), sum + blow
                    end
                    local bonus = weaponTalentPoints(item, context)
                    if bonus > 0 then
                        local line = changes.weaponTalent or { delta = 0, points = 0 }
                        line.points, line.delta = line.points + factor * bonus, line.delta + factor * bonus
                        changes.weaponTalent = line
                        sum = sum + bonus
                    end
                end
                sum = sum + points
                local line = changes[stat] or { delta = 0, points = 0 }
                line.points, line.delta = line.points + factor * points, line.delta + factor * value
                changes[stat] = line
            end
        end
    end
    return sum
end

-- The score of everything worn under one context, the base of the gain
-- percentage (as World of Tools' Gear+ shows it: the change of the whole
-- character, not of the slot). Capped stats count at their plain weight.
-- A scan compares hundreds of items against the same worn gear: the total is
-- kept for as long as the loadout's own tables live, and made again when the
-- rating conversions change.
local equippedScores = setmetatable({}, { __mode = "k" })

function Upgrade.equippedScore(equipment, context)
    local kept = equippedScores[equipment]
    if not kept then
        kept = setmetatable({}, { __mode = "k" })
        equippedScores[equipment] = kept
    end
    local known = kept[context]
    if known and known.factors == context.ratingFactors then
        return known.total
    end
    local plain = setmetatable({ capState = false }, { __index = context })
    local total = 0
    for _, slot in ipairs(addon.Profile.slots) do
        local item = equipment[slot]
        if type(item) == "table" and type(item.stats) == "table" then
            total = total + score(item, slot, plain, {}, 1)
        end
    end
    kept[context] = { factors = context.ratingFactors, total = total }
    return total
end

local function coversOffhand(equipment)
    local main = equipment.MainHandSlot
    return main and main.invType == "INVTYPE_2HWEAPON" and equipment.SecondaryHandSlot == false
end

local function oneHandMain(item)
    return item
        and item.weapon
        and (item.invType == "INVTYPE_WEAPON" or item.invType == "INVTYPE_WEAPONMAINHAND")
end

local function oneHandOff(item)
    return item
        and item.weapon
        and (item.invType == "INVTYPE_WEAPON" or item.invType == "INVTYPE_WEAPONOFFHAND")
end

local function shieldOrHoldable(item)
    return item and (item.invType == "INVTYPE_SHIELD" or item.invType == "INVTYPE_HOLDABLE")
end

local function replacements(item, slot, equipment, context)
    if slot ~= "MainHandSlot" and slot ~= "SecondaryHandSlot" then
        return { slot }
    end
    local main, off = equipment.MainHandSlot, equipment.SecondaryHandSlot
    local mainTwo = main and main.weapon and main.invType == "INVTYPE_2HWEAPON"
    -- An exceptional or inconsistent equipped pair is not evidence that a different
    -- two-handed weapon can coexist with an offhand. No native rule for that pair.
    if
        (main and not mainTwo and not oneHandMain(main))
        or (off and not oneHandOff(off) and not shieldOrHoldable(off))
        or (mainTwo and off)
    then
        return nil
    end
    -- Remote item-use eligibility and hand capability are inferred, not native.
    local conditional = context.remoteHands == true
        or (oneHandOff(off) and (main == false or context.dualWield == false))
    if slot == "SecondaryHandSlot" then
        if main == nil or mainTwo or off == nil then
            return nil
        end
        if oneHandOff(item) then
            if not oneHandMain(main) or context.dualWield == false then
                return nil
            end
            conditional = conditional or context.dualWield ~= true
        elseif shieldOrHoldable(item) then
            conditional = conditional or main == false
        else
            return nil
        end
        return { slot }, conditional
    end
    if item.invType == "INVTYPE_2HWEAPON" and item.weapon then
        if off == nil then
            return nil
        end
        if coversOffhand(equipment) then
            return { "MainHandSlot" }, conditional
        end
        return { "MainHandSlot", "SecondaryHandSlot" }, conditional
    end
    if not oneHandMain(item) or (mainTwo and off == nil) then
        return nil
    end
    if off == nil or (oneHandOff(off) and context.dualWield ~= true) then
        conditional = true
    end
    return { slot }, conditional
end

local function jewelry(item)
    return item.invType == "INVTYPE_FINGER" or item.invType == "INVTYPE_TRINKET"
end

local function ranged(item)
    local options = slots[item.invType]
    return options and options[1] == "RangedSlot"
end

local function uniqueConflict(item, equipment, removed)
    local relevant = slots[item.invType]
    local conditional = false
    if jewelry(item) then
        conditional = item.unique == nil or item.uniqueCategoryIncomplete
        for _, slot in ipairs(relevant) do
            if not removed[slot] and equipment[slot] == nil then
                conditional = true
            end
        end
        -- A known retained jewel can also carry a category shared with another
        -- inventory type. Do not assume a missing category is a distinct group,
        -- unless the text of the item says that its limit is its own.
        for slot, equipped in pairs(equipment) do
            if equipped and not removed[slot] and (jewelry(equipped) or equipped.id == item.id) then
                if equipped.unique == nil or equipped.uniqueCategoryIncomplete then
                    conditional = true
                elseif equipped.id == item.id then
                    if
                        item.unique ~= equipped.unique
                        or item.category ~= equipped.category
                        or item.limit ~= equipped.limit
                    then
                        conditional = true
                    end
                elseif item.category and item.category == equipped.category then
                    if item.limit ~= equipped.limit then
                        conditional = true
                    end
                elseif
                    (item.unique or item.category or item.uniqueCategoryIncomplete)
                    and (equipped.unique or equipped.category or equipped.uniqueCategoryIncomplete)
                    and (not item.category or not equipped.category)
                    and not (item.uniqueAlone or equipped.uniqueAlone)
                then
                    conditional = true
                end
            end
        end
    elseif ranged(item) then
        conditional = item.unique == nil or item.uniqueCategoryIncomplete
    elseif #relevant > 1 or item.weapon then
        for _, slot in ipairs(relevant) do
            if not removed[slot] and equipment[slot] == nil then
                return true
            end
        end
        if item.unique == nil then
            return true
        end
    end
    local limit = item.limit
    if item.unique and not limit then
        limit = 1
    end
    if not limit then
        return false, conditional
    end
    local count = 1
    for slot, equipped in pairs(equipment) do
        if equipped and not removed[slot] then
            if (item.category and equipped.category == item.category) or equipped.id == item.id then
                count = count + 1
            end
        end
    end
    return count > limit, conditional
end

-- The reader has already weighed the effects it understands: they are part of
-- the item's stats ("counted") or change nothing ("neutral"). Only explicit
-- offline fixture identities are modeled here.
local function effectChanges(item, replaced, context, fixture)
    local rows, pending, partial = {}, {}, false
    local function collect(owner, after)
        if owner.triggerOverflow then
            rows[#rows + 1] = { after = after, source = "reader", state = "unknown" }
        end
        for _, effect in ipairs(owner.effects or {}) do
            if effect.kind == "trigger" then
                local definition = fixture
                    and effect.fixtureID
                    and fixture.definitions
                    and fixture.definitions[effect.fixtureID]
                local verified = definition
                    and definition.source == "syntheticFixture"
                    and effect.source == "syntheticFixture"
                    and definition.members
                    and definition.members[owner.id] == true
                    and definition.independent == true
                    and (definition.trigger == "onUse" or definition.trigger == "onProc" or definition.trigger == "onEquip")
                    and effect.trigger == definition.trigger
                local row = {
                    after = after,
                    text = effect.text,
                    source = effect.source,
                    trigger = effect.trigger,
                    duration = verified and definition.duration or effect.duration,
                    cooldown = verified and definition.cooldown or effect.cooldown,
                    state = (effect.state == "counted" or effect.state == "neutral") and effect.state
                        or "unknown",
                }
                local key = verified and effect.fixtureID
                local queue = key and pending[key]
                local opposite = queue and queue[#queue]
                if opposite and opposite.after ~= after then
                    opposite.state = "unchanged"
                    table.remove(queue)
                else
                    rows[#rows + 1] = row
                    if key then
                        pending[key] = queue or {}
                        pending[key][#pending[key] + 1] = row
                    end
                    if
                        verified
                        and fixture.scenario == definition.scenario
                        and definition.scenario == "singleUseWindow"
                        and definition.trigger == "onUse"
                        and definition.unit == "points"
                        and definition.excludedFromItemStats == true
                        and definition.independent == true
                        and not context.remoteHands
                        and not context.simulation
                        and addon.isInteger(definition.duration, 1, 3600)
                        and addon.isInteger(definition.cooldown, definition.duration, 86400)
                        and addon.isInteger(fixture.window, definition.duration, definition.cooldown)
                        and ({
                            strength = true,
                            agility = true,
                            stamina = true,
                            intellect = true,
                            spirit = true,
                        })[definition.stat]
                        and addon.isInteger(definition.amount, 1, 100000)
                    then
                        row.state = "modeled"
                        row.stat, row.amount =
                            definition.stat, definition.amount * definition.duration / fixture.window
                        row.scenario, row.window, row.uptime, row.unit =
                            fixture.scenario,
                            fixture.window,
                            definition.duration / fixture.window,
                            definition.unit
                    end
                end
            end
        end
    end
    for _, old in pairs(replaced) do
        collect(old, false)
    end
    collect(item, true)
    for _, row in ipairs(rows) do
        partial = partial or row.state == "unknown"
    end
    return rows, partial
end

-- Canonical result extends the existing consumer-facing table. Legacy metric is
-- nil for combat score; comparisonMetric is always explicit.
local huge = math.huge
local function finite(value)
    return type(value) == "number" and value > -huge and value < huge
end

-- Whether a comparison keeps the whole evidence of its score (`detailFields`).
-- No page shows it and a scan makes hundreds of comparisons: only the tests of
-- the model turn it on.
Upgrade.keepsEvidence = false

-- Detached, flat evidence capture. Table boundaries are private sentinels;
-- no source tables are kept and no nested detail tables are built until read.
-- The reader/fixture schemas contain acyclic scalar-keyed observations.
local openTable, closeTable = {}, {}
local function primitive(value)
    local kind = type(value)
    if kind == "string" or kind == "boolean" or (kind == "number" and finite(value)) then
        return value
    end
end

local function capture(value)
    if type(value) ~= "table" then
        return primitive(value)
    end
    local packed, sources, keys = {}, {}, {}
    local source, key, depth, count = value, nil, 0, 0
    while source do
        local nextKey, entry = next(source, key)
        if nextKey ~= nil then
            key = nextKey
            if primitive(key) ~= nil then
                if type(entry) == "table" then
                    packed[count + 1], packed[count + 2] = key, openTable
                    count = count + 2
                    depth = depth + 1
                    sources[depth], keys[depth] = source, key
                    source, key = entry, nil
                else
                    local scalar = primitive(entry)
                    if scalar ~= nil then
                        packed[count + 1], packed[count + 2] = key, scalar
                        count = count + 2
                    end
                end
            end
        elseif depth > 0 then
            packed[count + 1] = closeTable
            count = count + 1
            source, key = sources[depth], keys[depth]
            sources[depth], keys[depth] = nil, nil
            depth = depth - 1
        else
            source = nil
        end
    end
    return packed
end

local function restore(packed)
    if type(packed) ~= "table" then
        return packed
    end
    local result, parents = {}, {}
    local target, depth, index = result, 0, 1
    while index <= #packed do
        local key = packed[index]
        if key == closeTable then
            target = parents[depth]
            parents[depth] = nil
            depth, index = depth - 1, index + 1
        else
            local value = packed[index + 1]
            if value == openTable then
                local child = {}
                target[key] = child
                depth = depth + 1
                parents[depth], target = target, child
            else
                target[key] = value
            end
            index = index + 2
        end
    end
    return result
end

local function evidenceCopy(value)
    return restore(capture(value))
end

-- A deterministic local context key, not a cryptographic digest.
local function fingerprint(value)
    if type(value) ~= "table" then
        local text = type(value) == "number" and string.format("%.17g", value) or tostring(value)
        return type(value) .. #text .. ":" .. text
    end
    local entries = {}
    for key, entry in pairs(value) do
        entries[#entries + 1] = fingerprint(key) .. fingerprint(entry)
    end
    table.sort(entries)
    return "{" .. table.concat(entries) .. "}"
end

local function identity(item)
    if not item then
        return false
    end
    return { id = item.id, identity = item.identity, link = item.link }
end

local function captureItem(item)
    if not item then
        return false
    end
    return capture({
        identity = identity(item),
        statData = item.statData,
        metadata = item.metadata,
        permanentEnchant = item.permanentEnchant,
        enchantDelta = item.enchantDelta,
        effects = item.effects,
        triggerOverflow = item.triggerOverflow,
        observedAt = item.observedAt,
        partial = item.partial,
        partialStats = item.partialStats,
        capacity = item.capacity or item.size,
        family = item.family,
        ordinal = item.ordinal,
    })
end

-- A prepared observation belongs to one comparison snapshot, not to an item
-- ID or a global cache. Only detached data is retained. The closure never
-- returns its backing tables; separate results materialize independent copies.
function Upgrade.prepareEvidence(context, fixtureSets, fixtureEffects, equipment)
    if not Upgrade.keepsEvidence then
        return nil
    end
    local captured = capture(context)
    local sets, effects = capture(fixtureSets), capture(fixtureEffects)
    local fixture = fixtureSets ~= nil or fixtureEffects ~= nil
    local loadout
    if equipment then
        loadout = {}
        for slot, item in pairs(equipment) do
            -- The retained gear evidence is a fixed scalar projection; do not
            -- clone the item or create its identity/metadata tables per candidate.
            if item then
                loadout[#loadout + 1] = {
                    slot,
                    true,
                    primitive(item.id),
                    primitive(item.identity),
                    primitive(item.link),
                    primitive(item.invType),
                    primitive(item.weapon),
                    primitive(item.setID),
                    primitive(item.setIdentityUnknown),
                    primitive(item.metadata and item.metadata.set and item.metadata.set.state),
                    primitive(item.unique),
                    primitive(item.category),
                    primitive(item.limit),
                    primitive(item.uniqueCategoryIncomplete),
                    primitive(item.observedAt),
                }
            else
                loadout[#loadout + 1] = { slot, false }
            end
        end
    end
    local function materializeContext()
        local result = restore(captured)
        if fixture then
            result.fixtureSets, result.fixtureEffects = restore(sets), restore(effects)
        end
        if loadout then
            result.loadout = {}
            for _, row in ipairs(loadout) do
                result.loadout[row[1]] = row[2]
                        and {
                            identity = { id = row[3], identity = row[4], link = row[5] },
                            invType = row[6],
                            weapon = row[7],
                            setID = row[8],
                            setIdentityUnknown = row[9],
                            setState = row[10],
                            unique = row[11],
                            category = row[12],
                            limit = row[13],
                            uniqueCategoryIncomplete = row[14],
                            observedAt = row[15],
                        }
                    or false
            end
        end
        return result
    end
    local buildId, contextKey, keyModel, keyVersion, keyScenario
    return function(field, modelId, modelVersion, scenario)
        if field == "context" then
            return materializeContext()
        elseif field == "buildId" then
            if not buildId then
                local build = restore(captured).buildIdentity
                buildId = build and fingerprint(build)
            end
            return buildId
        elseif field == "contextFingerprint" then
            -- Only one memoized serialization per observation, and only when
            -- explicitly requested. There is no global index or hash on compare.
            if
                not contextKey
                or keyModel ~= modelId
                or keyVersion ~= modelVersion
                or keyScenario ~= scenario
            then
                contextKey = fingerprint({
                    modelId = modelId,
                    modelVersion = modelVersion,
                    scenario = scenario,
                    context = materializeContext(),
                })
                keyModel, keyVersion, keyScenario = modelId, modelVersion, scenario
            end
            return contextKey
        end
    end
end

local detailFields = {
    "context",
    "buildId",
    "contextFingerprint",
    "provenance",
    "contributions",
    "setChanges",
    "unsupportedEffects",
}

-- Lua 5.1 pairs does not invoke __index. Explicitly materialize when exporting
-- or enumerating the full contract. Direct reads remain compatible; ordinary
-- ranking and filtering never request these fields.
function Upgrade.materializeEvidence(result)
    for _, field in ipairs(detailFields) do
        local value = result[field]
        if value ~= nil then
            rawset(result, field, value)
        end
    end
    if result.partialAlternative then
        Upgrade.materializeEvidence(result.partialAlternative)
    end
    return result
end

local uncertaintyFlags = {
    "capUnknown",
    "combinationPartial",
    "uniquePartial",
    "rangedPartial",
    "ratingPartial",
    "healingPowerPartial",
    "buildTransitionPartial",
    "setPartial",
    "effectPartial",
    "armorConditional",
}

-- Refresh only evidence labels after the service adds eligibility and age.
-- Never recompute scores, change recommendation gates or read native APIs.
function Upgrade.completeEvidence(result, referenceAt)
    local evidence = getmetatable(result)
    local buildStatus, talentsObserved, inferred = evidence.contextFacts()
    local reasons = {}
    for _, flag in ipairs(uncertaintyFlags) do
        if result[flag] then
            reasons[#reasons + 1] = flag
        end
    end
    local function itemReasons(item, key)
        if not item then
            return
        end
        if item.partial then
            reasons[#reasons + 1] = "itemPartial:" .. key
        end
        if item.partialStats then
            reasons[#reasons + 1] = "statProjectionPartial:" .. key
        end
        local set = item.metadata and item.metadata.set
        if result.comparisonMetric == "score" and set and set.state ~= "known" then
            reasons[#reasons + 1] = "setIdentityUnverified:" .. key
        end
        local enchant = item.permanentEnchant
        -- A known enchant is left out of the stats and changes nothing.
        if enchant and enchant.state ~= "known" then
            reasons[#reasons + 1] = "enchantInclusionUnverified:" .. key
        end
    end
    itemReasons(result.item, "candidate")
    for _, slot in ipairs(result.replace or {}) do
        itemReasons(result.equipped[slot], slot)
    end
    if result.explanationConsistent == false then
        reasons[#reasons + 1] = "contributionMismatch"
    end
    if result.deltaPartial then
        reasons[#reasons + 1] = "deltaPartial"
    end
    local eligibility = result.item.eligibility
    if not eligibility or eligibility.state ~= "known" then
        reasons[#reasons + 1] = "eligibilityNotVerified"
    end
    if result.comparisonMetric == "capacity" and result.partial then
        reasons[#reasons + 1] = "bagSearchPartial"
    end
    if result.comparisonMetric == "score" then
        if buildStatus ~= "committed" or not talentsObserved then
            reasons[#reasons + 1] = "buildEvidenceUnverified"
        end
        if result.modelKind == "generic" and inferred then
            reasons[#reasons + 1] = "genericInputsInferredOrIncomplete"
        end
        if not result.observedAt or not referenceAt or not result.observationAge then
            reasons[#reasons + 1] = "observationAgeUnknown"
        elseif result.observationAge > 86400 then
            reasons[#reasons + 1] = "observationOld"
        end
    end
    result.dataConfidence = #reasons == 0 and "observed" or "partial"
    if result.modelConfidence == "generic" then
        reasons[#reasons + 1] = "genericFallback"
    elseif result.modelConfidence == "heuristic" then
        reasons[#reasons + 1] = "modelNotCalibrated"
    end
    if result.modelSource == "inferred" then
        reasons[#reasons + 1] = "modelInferred"
    end
    if result.simulation then
        reasons[#reasons + 1] = "simulation"
    end
    if inferred then
        reasons[#reasons + 1] = "buildInferredOrIncomplete"
    end
    result.unknownReasons = reasons
    result.referenceAt = referenceAt
    result.eligibility = evidenceCopy(eligibility)
    evidence.finalizeCandidate(result, result.item.partial)
end

local function finiteResult(result)
    if not finite(result.baseline) or not finite(result.value) or not finite(result.delta) then
        return false
    end
    for _, field in ipairs({ "itemDelta", "setDelta", "effectDelta", "gearLevel", "observedAt" }) do
        if result[field] ~= nil and not finite(result[field]) then
            return false
        end
    end
    if result.item.itemLevel ~= nil and not finite(result.item.itemLevel) then
        return false
    end
    for _, item in pairs(result.equipped or {}) do
        if item and item.itemLevel ~= nil and not finite(item.itemLevel) then
            return false
        end
    end
    for _, factor in pairs(result.ratingFactors or {}) do
        if not finite(factor) then
            return false
        end
    end
    for _, line in pairs(result.changes or {}) do
        if not finite(line.delta) or not finite(line.points) then
            return false
        end
    end
    return true
end

-- The lines of a comparison in the order they are added up.
local lineOrder = {}
for _, stat in ipairs(statOrder) do
    lineOrder[#lineOrder + 1] = stat
end
lineOrder[#lineOrder + 1] = "weaponHit"
lineOrder[#lineOrder + 1] = "weaponTalent"

local function describe(result, context, fixtureSets, fixtureEffects, equipment, prepared, deferEvidence)
    local capacity = result.metric == "capacity"
    result.contractVersion = 1
    result.comparisonMetric = capacity and "capacity" or "score"
    result.deltaRaw = result.delta
    if capacity then
        result.baselineCapacity, result.candidateCapacity = result.baseline, result.value
    else
        result.baselineScore, result.candidateScore = result.baseline, result.value
        result.scoreBreakdown =
            { item = result.itemDelta, set = result.setDelta, effect = result.effectDelta }
    end
    result.modelId = capacity and "bagCapacity" or context.modelId or context.scale or "genericUnspecified"
    result.modelVersion = Upgrade.version
    result.modelKind = capacity and "notApplicable" or context.modelKind or "generic"
    result.modelConfidence = capacity and "notApplicable"
        or result.modelKind == "specific" and "heuristic"
        or "generic"
    result.scenario = capacity and "bagReplacement" or context.simulation or "activeBuild"
    result.level = context.level
    local buildStatus, talentsObserved, inferred =
        context.buildStatus, context.talentsObserved, context.inferred
    local kept = Upgrade.keepsEvidence
    prepared = prepared or Upgrade.prepareEvidence(context, fixtureSets, fixtureEffects, equipment)
    result.replacementSlots =
        evidenceCopy(result.replace or { result.item.bagKind .. ":" .. result.bag.ordinal })
    result.equippedIdentities = {}
    local candidateEvidence, candidatePartial = kept and captureItem(result.item), result.item.partial
    local equippedEvidence = {}
    local modelSource = capacity and "bagReplacement" or result.modelSource or "unspecified"
    local equipmentSource = capacity and "bagSlotReader"
        or context.remoteHands == true and "otherCharacterProfile"
        or context.remoteHands == false and "localProfile"
        or "unspecified"
    if not capacity then
        result.itemLevels =
            { candidate = result.item.itemLevel, replacedAverage = result.gearLevel, slots = {} }
    end
    for _, slot in ipairs(result.replacementSlots) do
        local old = capacity and result.bag.id and result.bag or result.equipped and result.equipped[slot]
        result.equippedIdentities[slot] = identity(old)
        equippedEvidence[slot] = kept and captureItem(old)
        if not capacity then
            result.itemLevels.slots[slot] = not old and 0 or old.itemLevel
        end
    end
    -- Only scalar contribution facts are captured on the scan path. The sum
    -- remains diagnostic and uses the original ordered arithmetic projection.
    local contributionData, total = {}, 0
    if capacity then
        contributionData = { "capacity", result.delta, result.delta, "slots", "capacityDifference" }
        total = result.delta
    else
        local changes = result.changes
        local function contribution(stat, line)
            local unit = (ratingUnits[stat] or kindStats[stat]) and "rating"
                or stat == "weaponDps" and "damagePerSecond"
                or stat == "weaponHit" and "damage"
                or stat == "mana" and "unknownInterval"
                or "points"
            local rule = stat == "weaponHit" and "weaponHitProxy"
                or context.ratingFactors and context.ratingFactors[stat] and context.percentWeights and context.percentWeights[stat] and "ratingConversion"
                or "modelWeights"
            local n = #contributionData
            contributionData[n + 1], contributionData[n + 2], contributionData[n + 3], contributionData[n + 4], contributionData[n + 5] =
                stat, line.delta, line.points, unit, rule
        end
        for index = 1, #lineOrder do
            local line = changes[lineOrder[index]]
            if line then
                total = total + line.points
                if kept then
                    contribution(lineOrder[index], line)
                end
            end
        end
    end
    local tolerance = 1e-9 * math.max(1, math.abs(result.baseline), math.abs(result.value))
    result.explanationConsistent = finite(total) and math.abs(total - result.deltaRaw) <= tolerance
    -- Set/effect rows are evaluator output. Capture only existing detail,
    -- never recompute scores or keep references to the original input.
    local setChanges = kept and result.sets and #result.sets > 0 and capture(result.sets)
    local unsupported = {}
    for _, effect in ipairs(kept and result.effects or {}) do
        if effect.state == "unknown" then
            unsupported[#unsupported + 1] = capture(effect)
        end
    end
    local modelId, modelVersion, scenario = result.modelId, result.modelVersion, result.scenario
    setmetatable(result, {
        __index = kept and function(target, field)
            local value
            if field == "provenance" then
                local candidate = restore(candidateEvidence)
                candidate.partial = candidatePartial
                local equipped = {}
                for slot, packed in pairs(equippedEvidence) do
                    equipped[slot] = restore(packed)
                end
                value = {
                    candidate = candidate,
                    equipped = equipped,
                    model = modelSource,
                    equipment = equipmentSource,
                }
            elseif field == "contributions" then
                value = {}
                for i = 1, #contributionData, 5 do
                    value[#value + 1] = {
                        stat = contributionData[i],
                        rawChange = contributionData[i + 1],
                        weightedChange = contributionData[i + 2],
                        unit = contributionData[i + 3],
                        rule = contributionData[i + 4],
                        source = capacity and "bagReplacement" or "existingScoreProjection",
                    }
                end
            elseif field == "setChanges" then
                value = setChanges and restore(setChanges) or {}
            elseif field == "unsupportedEffects" then
                value = {}
                for i, packed in ipairs(unsupported) do
                    value[i] = restore(packed)
                end
            elseif field == "context" or field == "buildId" or field == "contextFingerprint" then
                value = prepared(field, modelId, modelVersion, scenario)
            end
            if value ~= nil then
                rawset(target, field, value)
            end
            return value
        end or nil,
        contextFacts = function()
            return buildStatus, talentsObserved, inferred
        end,
        finalizeCandidate = function(target, partial)
            candidatePartial = partial
            local provenance = rawget(target, "provenance")
            if provenance then
                provenance.candidate.partial = partial
            end
        end,
    })
    if not deferEvidence then
        Upgrade.completeEvidence(result)
    end
    return result
end

--- A comparison as the pages and the services read it, or nil when one of its
--- numbers is not one.
function Upgrade.comparisonResult(result, ...)
    return finiteResult(result) and describe(result, ...) or nil
end

-- An ability restriction is not a gear restriction or a point penalty.
local function breaksMutilate(item, slot, equipment, context)
    if
        not context.mutilateObserved
        or context.remoteHands ~= false
        or (slot ~= "MainHandSlot" and slot ~= "SecondaryHandSlot")
        or not item.weapon
        or item.class ~= 2
        or not addon.isInteger(item.subclass, 0, 20)
        or item.subclass == 15
    then
        return nil
    end
    local main, off = equipment.MainHandSlot, equipment.SecondaryHandSlot
    if oneHandMain(main) and oneHandOff(off) and main.subclass == 15 and off.subclass == 15 then
        return true
    end
end

-- An ambiguous damage alias alone does not establish a benefit to healing.
-- Equal explicit general power already establishes the projected value; unequal
-- aliases are handled by the reader as a conflict. Do not reinterpret either key.
local function ambiguousHealingPower(item)
    local power = item.statData and item.statData.spellPower
    local aliases = power and power.aliases
    if not aliases or power.state ~= "known" or power.value == 0 then
        return false
    end
    return (aliases.SPELL_DAMAGE_DONE ~= nil or aliases.ITEM_MOD_SPELL_DAMAGE_DONE_SHORT ~= nil)
        and aliases.SPELL_POWER ~= power.value
        and aliases.ITEM_MOD_SPELL_POWER_SHORT ~= power.value
end

-- A manual caster comparison can show observed wand DPS separately even when
-- the scoring model gives it no weight. Do not infer this from item names.
local function wandDps(item)
    local observed = item and item.statData and item.statData.weaponDps
    if
        item
        and item.weapon
        and item.skill == 228
        and not item.dpsDisagreement
        and observed
        and observed.state == "known"
        and observed.unit == "damagePerSecond"
        and finite(observed.value)
        and observed.value >= 0
    then
        return observed.value
    end
end

function Upgrade.shieldBlockValue(item)
    local observed = item and item.invType == "INVTYPE_SHIELD" and item.statData and item.statData.blockValue
    if observed and observed.state == "known" and observed.unit == "points" and finite(observed.value) then
        return observed.value
    end
end

-- Hit and expertise of a set bonus, which `score` leaves out: valued between
-- the percentage the character has with the bonus and the one without it.
local function cappedSetPoints(stats, context, changes, caps, factor)
    local points = 0
    for stat, rule in pairs(context.caps or {}) do
        local amount, weight = Upgrade.capAmount(stats, stat, context), context.weights[stat] or 0
        local state = context.capState and context.capState[stat]
        if amount ~= 0 and weight > 0 and state then
            local perPercent = context.percentWeights and context.percentWeights[stat]
                or weight / state.factor
            local reached = caps[stat]
                or { current = state.current, after = state.current, cap = rule.bands[1][1] }
            local now = math.max(0, reached.after + factor * amount * state.factor)
            local worth = perPercent
                * covered(rule.bands, math.min(now, reached.after), math.max(now, reached.after))
            reached.after, caps[stat] = now, reached
            local change = changes[stat] or { delta = 0, points = 0 }
            change.delta, change.points = change.delta + factor * amount, change.points + factor * worth
            changes[stat] = change
            points = points + worth
        end
    end
    return points
end

local function evaluate(item, slot, equipment, context, fixtureSets, fixtureEffects, manual)
    local replace, combinationPartial = replacements(item, slot, equipment, context)
    if not replace then
        return nil
    end
    local removed, replaced, changes, baseline, at = {}, {}, {}, 0, nil
    local speedRequired = context.speedRequired and "INVTYPE_2HWEAPON"
    local deltaPartial = combinationPartial
        or item.partial
        or (item.invType == speedRequired and not item.speed)
    local healer = context.scale == "HEALER" and (context.weights.spellPower or 0) > 0
    local healingPowerPartial = healer and ambiguousHealingPower(item)
    local temporary, temporaryPartial = {}, false
    local levels, levelCount = 0, 0
    for _, key in ipairs(replace) do
        local equipped = equipment[key]
        if equipped == nil then
            return nil
        end
        removed[key] = true
        local observedAt = (equipped and equipped.observedAt)
            or (context.slotTimes and context.slotTimes[key])
        if observedAt then
            at = at and math.min(at, observedAt) or observedAt
        end
        local level = equipped == false and 0 or (equipped and equipped.itemLevel)
        if level then
            levels, levelCount = levels + level, levelCount + 1
        end
        if equipped then
            if equipped.identity == item.identity then
                return nil
            end
            baseline = baseline + score(equipped, key, context, changes, -1)
            healingPowerPartial = healingPowerPartial or (healer and ambiguousHealingPower(equipped))
            deltaPartial = deltaPartial
                or equipped.partial
                or (equipped.invType == speedRequired and not equipped.speed)
            if key == "MainHandSlot" or key == "SecondaryHandSlot" then
                local state = context.temporaryHands and context.temporaryHands[key]
                temporary[key] = (state == "active" or state == "inactive") and state or "unknown"
                temporaryPartial = temporaryPartial or temporary[key] ~= "inactive"
            end
            replaced[key] = equipped
        end
    end
    local conflict, uniquePartial = uniqueConflict(item, equipment, removed)
    if conflict then
        return nil
    end
    local rangedPartial = ranged(item) and context.remoteHands == true
    deltaPartial = deltaPartial or uniquePartial or rangedPartial
    local value = score(item, slot, context, changes, 1)
    -- Hit and expertise are valued over the whole replacement against the
    -- character's current percentage (engine version 5).
    local caps, capUnknown = {}, false
    for stat, rule in pairs(context.caps or {}) do
        local weight = context.weights[stat] or 0
        local after, before = Upgrade.capAmount(item.stats, stat, context), 0
        for _, equipped in pairs(replaced) do
            before = before + Upgrade.capAmount(equipped.stats, stat, context)
        end
        local state = context.capState and context.capState[stat]
        if weight > 0 and state and (before ~= 0 or after ~= 0) then
            -- The current percentage includes the replaced items: remove them,
            -- then value each side over the same remaining base. A model with
            -- a per-percent weight uses it directly.
            local f = state.factor
            local perPercent = context.percentWeights and context.percentWeights[stat] or weight / f
            local base = math.max(0, state.current - before * f)
            local old = perPercent * covered(rule.bands, base, base + before * f)
            local new = perPercent * covered(rule.bands, base, base + after * f)
            baseline, value = baseline + old, value + new
            changes[stat] = { delta = after - before, points = new - old }
            caps[stat] = {
                current = state.current,
                after = base + after * f,
                cap = rule.bands[1][1],
            }
        elseif weight > 0 and after ~= before then
            capUnknown = true
        end
    end
    local sets, setPartial =
        Upgrade.setChanges({ item = item, equipped = replaced, slot = slot }, equipment, fixtureSets)
    local itemDelta = value - baseline
    for _, set in ipairs(sets) do
        for _, bonus in ipairs(set.bonuses) do
            if bonus.state == "modeled" then
                local factor = bonus.after and 1 or -1
                local stats = bonus.stats or { [bonus.stat] = bonus.amount }
                local points = score({ stats = stats }, nil, context, changes, factor)
                points = points + cappedSetPoints(stats, context, changes, caps, factor)
                for stat in pairs(context.caps or {}) do
                    local known = context.capState and context.capState[stat]
                    local moved = Upgrade.capAmount(stats, stat, context) ~= 0
                    if moved and not known and (context.weights[stat] or 0) > 0 then
                        capUnknown = true
                    end
                end
                bonus.points = factor * points
                if bonus.after then
                    value = value + points
                else
                    baseline = baseline + points
                end
            end
        end
    end
    local effects, effectPartial = effectChanges(item, replaced, context, fixtureEffects)
    local setDelta = value - baseline - itemDelta
    for _, effect in ipairs(effects) do
        if effect.state == "modeled" then
            local factor = effect.after and 1 or -1
            local points = score({ stats = { [effect.stat] = effect.amount } }, nil, context, changes, factor)
            effect.points = factor * points
            if effect.after then
                value = value + points
            else
                baseline = baseline + points
            end
        end
    end
    local wandDpsUnweighted
    if
        manual
        and context.remoteHands == false
        and slot == "RangedSlot"
        and (context.scale == "caster" or context.scale == "HEALER")
        and (context.weights.rangedDps or 0) == 0
    then
        local before, after = wandDps(replaced.RangedSlot), wandDps(item)
        wandDpsUnweighted = before ~= nil and after ~= nil and before ~= after or nil
    end
    -- Tank tables weigh block value (engine 5); other models show a known
    -- shield block value change beside the score instead.
    local blockValueScored = (context.weights.blockValue or 0) > 0
    -- About a third of the Forever shields carry no block value item stat
    -- (client item export, 1.60.1.71346), and the tooltip fallback may be
    -- absent too. When the model weighs block value, an unreadable shield
    -- block value is unknown rather than zero.
    local blockValueUnknown
    if blockValueScored then
        local function unknownShield(candidate)
            return candidate
                and candidate.invType == "INVTYPE_SHIELD"
                and Upgrade.shieldBlockValue(candidate) == nil
        end
        blockValueUnknown = unknownShield(item) or nil
        for _, equipped in pairs(replaced) do
            blockValueUnknown = blockValueUnknown or unknownShield(equipped) or nil
        end
    end
    local shieldBlockUnweighted
    if manual and context.remoteHands == false and not blockValueScored and slot == "SecondaryHandSlot" then
        local before, after =
            Upgrade.shieldBlockValue(replaced.SecondaryHandSlot), Upgrade.shieldBlockValue(item)
        shieldBlockUnweighted = before ~= nil and after ~= nil and before ~= after or nil
    end
    if
        value == 0
        and baseline == 0
        and #sets == 0
        and #effects == 0
        and not setPartial
        and not wandDpsUnweighted
        and not shieldBlockUnweighted
        and not blockValueUnknown
    then
        return nil
    end
    deltaPartial = deltaPartial or setPartial or effectPartial or blockValueUnknown
    -- A rating change is unverified only when the model weights it per
    -- percent and no conversion is set (a held loadout whose conversions
    -- were invalidated). The level-60 table converts at every level since
    -- the 3.2.1 probe (engine version 8). A capped stat without the current
    -- percentage is unverified as well (capUnknown).
    local ratingPartial = false
    for _, stat in ipairs(ratingStats) do
        if
            changes[stat]
            and changes[stat].delta ~= 0
            and (context.weights[stat] or 0) > 0
            and not (context.ratingFactors and context.ratingFactors[stat])
            and not caps[stat]
            and context.percentWeights
            and context.percentWeights[stat]
        then
            ratingPartial = true
            break
        end
    end
    deltaPartial = deltaPartial or ratingPartial or healingPowerPartial or capUnknown
    local result = {
        slot = slot,
        replace = replace,
        equipped = replaced,
        offhandCovered = slot == "MainHandSlot" and coversOffhand(equipment),
        item = item,
        scale = context.scale,
        buildStatus = context.buildStatus,
        modelSource = context.modelSource,
        modelSupported = context.modelSupported,
        simulation = context.simulation,
        ratingFactors = context.ratingFactors,
        baseline = baseline,
        value = value,
        delta = value - baseline,
        itemDelta = itemDelta,
        setDelta = setDelta,
        effectDelta = value - baseline - itemDelta - setDelta,
        effects = effects,
        effectPartial = effectPartial,
        sets = sets,
        setPartial = setPartial,
        deltaPartial = not not deltaPartial,
        combinationPartial = not not combinationPartial,
        mutilateDaggerWarning = not combinationPartial and breaksMutilate(item, slot, equipment, context)
            or nil,
        uniquePartial = not not uniquePartial,
        rangedPartial = not not rangedPartial,
        ratingPartial = ratingPartial,
        healingPowerPartial = healingPowerPartial,
        mentalDexterityRatio = context.mentalDexterityRatio,
        ancestralKnowledgeRatio = context.ancestralKnowledgeRatio,
        spiritualGuidanceRatio = context.spiritualGuidanceRatio,
        livingSpiritRatio = context.livingSpiritRatio,
        heartIntellectRatio = context.heartIntellectRatio,
        arcaneMindIntellectRatio = context.arcaneMindIntellectRatio,
        wandDpsUnweighted = wandDpsUnweighted,
        shieldBlockUnweighted = shieldBlockUnweighted,
        blockValueScored = blockValueScored or nil,
        blockValueUnknown = blockValueUnknown,
        temporary = temporary,
        temporaryPartial = temporaryPartial,
        partial = not not (context.inferred or deltaPartial),
        changes = changes,
        caps = caps,
        capUnknown = capUnknown,
        observedAt = at,
        gearLevel = levelCount == #replace and levels / levelCount or nil,
    }
    local total = Upgrade.equippedScore(equipment, context)
    if total > 0 then
        result.equippedScore = total
        result.gainPercent = result.delta / total * 100
    end
    result.equivalentStat, result.equivalentAmount = Upgrade.equivalent(result.delta, context.weights)
    return finiteResult(result) and result or nil
end

--- What an item adds by itself in a slot, before limits and set bonuses.
function Upgrade.itemScore(item, slot, context)
    return score(item, slot, setmetatable({ capState = false }, { __index = context }), {}, 1)
end

--- The bare comparison of a usable item in one slot, without the evidence a
--- page needs.
function Upgrade.trial(item, slot, equipment, context)
    if item.eligible ~= true or not finite(context.level) or context.level < (item.minLevel or 0) then
        return nil
    end
    return evaluate(item, slot, equipment, context)
end

function Upgrade.compare(
    item,
    equipment,
    context,
    fixtureSets,
    fixtureEffects,
    prepared,
    deferEvidence,
    manual,
    slotTrace,
    onlySlot
)
    if
        not context
        or not item
        or item.eligible ~= true
        or not finite(context.level)
        or context.level < item.minLevel
    then
        return nil
    end
    local best, completePositive
    for _, slot in ipairs(slots[item.invType] or {}) do
        local result = (not onlySlot or onlySlot == slot)
            and evaluate(item, slot, equipment, context, fixtureSets, fixtureEffects, manual)
        if slotTrace then
            slotTrace[slot] = not result and "not_comparable"
                or result.deltaPartial and "partial_delta"
                or "evaluated"
        end
        if result and (not best or result.delta > best.delta) then
            best = result
        end
        if
            Upgrade.isRecommendation(result)
            and (not completePositive or result.delta > completePositive.delta)
        then
            completePositive = result
        end
    end
    if not best then
        return nil
    end
    prepared = prepared or Upgrade.prepareEvidence(context, fixtureSets, fixtureEffects, equipment)
    local result = completePositive or best
    describe(result, context, fixtureSets, fixtureEffects, equipment, prepared, deferEvidence)
    if result ~= best then
        result.partialAlternative =
            describe(best, context, fixtureSets, fixtureEffects, equipment, prepared, deferEvidence)
    end
    return result
end

-- Incomplete numeric evidence and conditional equipment comparisons are diagnostic only. Other confidence
-- flags (inferred build/eligibility outside these gates, observation age) retain their existing semantics.
-- Bag capacity remains a separate metric: a known compatible positive replacement is sufficient.
function Upgrade.isRecommendation(result)
    return result and not result.deltaPartial and result.delta > 0
end

-- Rank only observed replacement levels. Inferred/partial score evidence may
-- still describe a known slot level, but cannot decide a relative tie.
local function recipientLevel(result, age)
    if
        not Upgrade.isRecommendation(result)
        or not finite(result.gearLevel)
        or result.gearLevel < 0
        or not finite(age)
        or age < 0
        or age > 86400
    then
        return nil
    end
    return result.gearLevel
end

local function relativeBenefit(result)
    if
        result.comparisonMetric ~= "score"
        or result.modelKind ~= "specific"
        or result.dataConfidence ~= "observed"
        or result.partial
        or result.deltaPartial
        or result.scenario ~= "activeBuild"
        or not result.modelId
        or not result.modelVersion
        or not finite(result.level)
        or not finite(result.baselineScore)
        or result.baselineScore <= 0
        or not finite(result.deltaRaw)
        or result.baselineScore <= 1e-9 * math.max(math.abs(result.deltaRaw), result.baselineScore)
    then
        return nil
    end
    local relative = result.deltaRaw / result.baselineScore
    return finite(relative) and relative or nil
end

local function sameMap(a, b)
    for key, value in pairs(a or {}) do
        if not b or b[key] ~= value then
            return false
        end
    end
    for key, value in pairs(b or {}) do
        if not a or a[key] ~= value then
            return false
        end
    end
    return true
end

local function sameRecipientScale(a, b, ca, cb)
    -- Specific models fold their talent modifiers into weights. Be conservative
    -- about any remaining per-talent modifiers; never reconstruct the full context.
    return ca
        and cb
        and ca.weights
        and cb.weights
        and #(ca.talents or {}) == 0
        and #(cb.talents or {}) == 0
        and sameMap(ca.weights, cb.weights)
        and sameMap(ca.percentWeights, cb.percentWeights)
        and sameMap(ca.ratingFactors, cb.ratingFactors)
        and ca.twoHandedWeight == cb.twoHandedWeight
        and ca.weaponSpeed == cb.weaponSpeed
        and ca.speedRequired == cb.speedRequired
        and ca.offhandShare == cb.offhandShare
        and a.modelId == b.modelId
        and a.modelVersion == b.modelVersion
        and a.level == b.level
        and a.scenario == b.scenario
        and a.comparisonMetric == b.comparisonMetric
end

local function recipientAge(result, context, now)
    if not finite(now) or not context or not result.replace or #result.replace == 0 then
        return nil
    end
    local oldest
    for _, slot in ipairs(result.replace) do
        local at = context.slotTimes and context.slotTimes[slot]
        if not finite(at) or at > now or at <= 0 then
            return nil
        end
        oldest = oldest and math.min(oldest, at) or at
    end
    return now - oldest
end

function Upgrade.rankRecipients(rows, contexts, now)
    local groups = {}
    -- Decide tie policy once per complete group, not pairwise: a mixed-scale
    -- or missing-baseline member disables relative ordering for everyone.
    for _, row in ipairs(rows) do
        local result = row.comparison
        local context = contexts and contexts[row.guid]
        local age = recipientAge(result, context, now)
        local level = recipientLevel(result, age)
        row.rankAge = age
        row.rankLevel, row.rankRelative, row.rankMethod = level, nil, "unclassified"
        if level ~= nil then
            local relative = sameRecipientScale(result, result, context, context) and relativeBenefit(result)
                or nil
            local group = groups[level]
            if not group then
                group = { model = result, context = context, relative = relative ~= nil }
                groups[level] = group
            elseif relative == nil or not sameRecipientScale(group.model, result, group.context, context) then
                group.relative = false
            end
            row.rankRelative = relative
        end
    end
    for _, row in ipairs(rows) do
        if row.rankLevel ~= nil then
            row.rankMethod = groups[row.rankLevel].relative and "relative" or "evidence"
            if row.rankMethod ~= "relative" then
                row.rankRelative = nil
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.rankLevel ~= b.rankLevel then
            return (a.rankLevel or math.huge) < (b.rankLevel or math.huge)
        end
        if a.rankMethod == "relative" and a.rankRelative ~= b.rankRelative then
            return a.rankRelative > b.rankRelative
        end
        local ca, cb = a.comparison, b.comparison
        local reliableA = ca.dataConfidence == "observed" and not ca.partial and not ca.deltaPartial
        local reliableB = cb.dataConfidence == "observed" and not cb.partial and not cb.deltaPartial
        if reliableA ~= reliableB then
            return reliableA
        end
        local ageA, ageB = a.rankAge or math.huge, b.rankAge or math.huge
        if ageA ~= ageB then
            return ageA < ageB
        end
        return a.guid < b.guid
    end)
    return rows
end

-- What a set bonus is worth comes from ItemSetBonuses, by set ID. A synthetic
-- definition passed by an offline test comes first; no service, wire or saved
-- data supplies one.
local flatSetStats = { strength = true, agility = true, stamina = true, intellect = true, spirit = true }

local function membership(item)
    if item and item.setID ~= nil and addon.Profile.id(item.setID) and addon.Profile.id(item.id) then
        return item.setID, item.id
    end
end

local function unknownMembership(item)
    return item and (item.setIdentityUnknown or (item.setID ~= nil and not membership(item)))
end

local function missingMembership(item)
    return item and item.metadata and item.metadata.set and item.metadata.set.state == "missing"
end

-- Never read for a comparison: worn, they say nothing about the sets.
local cosmeticSlots = { ShirtSlot = true, TabardSlot = true }

local function snapshot(equipment)
    local sets, complete, conflict, seen = {}, true, false, {}
    for _, slot in ipairs(addon.Profile.slots) do
        local item = equipment[slot]
        if item then
            if unknownMembership(item) then
                conflict = true
            elseif missingMembership(item) then
                complete = false
            end
            local set, id = membership(item)
            if set then
                local members = sets[set] or {}
                sets[set] = members
                members[id] = (members[id] or 0) + 1
            end
            local itemID = id or addon.Profile.id(item.id)
            if itemID then
                local key = set or false
                if seen[itemID] ~= nil and seen[itemID] ~= key then
                    conflict = true
                end
                seen[itemID] = key
            end
        elseif item == nil and not cosmeticSlots[slot] then
            complete = false
        end
    end
    return sets, complete and not conflict, conflict, seen
end

local count = addon.count

local function sameMembers(before, after, copies)
    for id, quantity in pairs(before) do
        if not after[id] or (copies and after[id] ~= quantity) then
            return false
        end
    end
    for id in pairs(after) do
        if not before[id] then
            return false
        end
    end
    return true
end

local function fixtureDefinition(definition, before, after)
    if
        type(definition) ~= "table"
        or definition.source ~= "syntheticFixture"
        or definition.complete ~= true
    then
        return false
    end
    if
        type(definition.members) ~= "table"
        or type(definition.bonuses) ~= "table"
        or #definition.bonuses == 0
    then
        return false
    end
    for _, members in ipairs({ before, after }) do
        for id in pairs(members) do
            if definition.members[id] ~= true then
                return false
            end
        end
    end
    for id, member in pairs(definition.members) do
        if not addon.Profile.id(id) or member ~= true then
            return false
        end
    end
    local thresholds = {}
    for _, bonus in ipairs(definition.bonuses) do
        if
            type(bonus) ~= "table"
            or not addon.isInteger(bonus.threshold, 1, count(definition.members))
            or thresholds[bonus.threshold]
        then
            return false
        end
        thresholds[bonus.threshold] = true
    end
    return true
end

function Upgrade.setChanges(result, equipment, fixtureSets)
    local touched, identityUnknown, changedMissing = {}, false, false
    local function touch(item)
        local set = item and addon.Profile.id(item.setID)
        if set then
            touched[set] = true
        end
        if unknownMembership(item) then
            identityUnknown = true
        end
        if missingMembership(item) then
            changedMissing = true
        end
    end
    for _, item in pairs(result.equipped) do
        touch(item)
    end
    touch(result.item)
    -- Keep the U10 path for ordinary comparisons without any observed affected
    -- set or explicit identity conflict. A native nil setID is not verified absence.
    if not next(touched) and not identityUnknown then
        return {}, false
    end
    local afterEquipment = {}
    for slot, item in pairs(equipment) do
        afterEquipment[slot] = item
    end
    for slot in pairs(result.equipped) do
        afterEquipment[slot] = false
    end
    afterEquipment[result.slot] = result.item
    local beforeSets, beforeComplete, beforeConflict, beforeIDs = snapshot(equipment)
    local afterSets, afterComplete, afterConflict, afterIDs = snapshot(afterEquipment)
    identityUnknown = identityUnknown or beforeConflict or afterConflict
    for id, set in pairs(beforeIDs) do
        if afterIDs[id] ~= nil and afterIDs[id] ~= set then
            identityUnknown = true
        end
    end
    local complete = beforeComplete and afterComplete and not identityUnknown
    local rows, partial = {}, identityUnknown
    for set in pairs(touched) do
        local before, after = beforeSets[set] or {}, afterSets[set] or {}
        local row =
            { id = set, before = count(before), after = count(after), complete = complete, bonuses = {} }
        local definition = fixtureSets and fixtureSets[set]
        local verified = fixtureDefinition(definition, before, after)
        -- What the bonuses are worth, by number of different pieces worn.
        local known = not verified and addon.ItemSetBonuses[set]
        -- Unchanged observed copies of the same pieces cancel even with unread
        -- retained slots. Equal counts of different pieces are not enough without
        -- a verified distinct-piece definition and a complete snapshot.
        local unchanged = not identityUnknown
            and not changedMissing
            and (
                sameMembers(before, after, true)
                or (
                    (verified or known)
                    and (sameMembers(before, after) or (complete and row.before == row.after))
                )
            )
        if unchanged then
            row.state = "unchanged"
        elseif not complete then
            row.state = "unknownCount"
        elseif known then
            row.state = "modeled"
            for threshold, stats in pairs(known) do
                local was, now = row.before >= threshold, row.after >= threshold
                if was ~= now then
                    row.bonuses[#row.bonuses + 1] = {
                        threshold = threshold,
                        before = was,
                        after = now,
                        state = "modeled",
                        stats = stats,
                        source = "ItemSetBonuses",
                    }
                end
            end
            table.sort(row.bonuses, function(a, b)
                return a.threshold < b.threshold
            end)
        elseif not verified then
            row.state = "unknownBonuses"
        else
            row.state = "modeled"
            for _, bonus in ipairs(definition.bonuses) do
                local was, now = row.before >= bonus.threshold, row.after >= bonus.threshold
                if was ~= now then
                    local supported = flatSetStats[bonus.stat]
                        and bonus.unit == "points"
                        and addon.isInteger(bonus.amount, 1, 100000)
                        and bonus.excludedFromItemStats == true
                    row.bonuses[#row.bonuses + 1] = {
                        threshold = bonus.threshold,
                        before = was,
                        after = now,
                        state = supported and "modeled" or "unknownEffect",
                        stat = supported and bonus.stat or nil,
                        amount = supported and bonus.amount or nil,
                        source = definition.source,
                    }
                    if not supported then
                        row.state = "unknownEffect"
                    end
                end
            end
            table.sort(row.bonuses, function(a, b)
                return a.threshold < b.threshold
            end)
        end
        partial = partial or (row.state ~= "unchanged" and row.state ~= "modeled")
        rows[#rows + 1] = row
    end
    table.sort(rows, function(a, b)
        return a.id < b.id
    end)
    return rows, partial
end
