local _, addon = ...
local Druid, Paladin = addon.DruidUpgrade, addon.PaladinUpgrade
-- Bump `version` whenever weights or scoring rules change: services discard
-- comparisons computed by an older version.
local Upgrade = { version = 5 }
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
    -- Protection Warrior units: 0.56 attack power, so one Stamina point is 1.4
    -- (the anchor of earlier engine versions). Threat and survival are blended
    -- as in the timesaver.gg Forever weights; see the research note.
    TANK = {
        stamina = 1.4,
        armor = 0.045,
        defense = 1,
        dodge = 1.4,
        parry = 1.12,
        blockRating = 1.12,
        blockValue = 0.28,
        strength = 1.12,
        agility = 1.57,
        attackPower = 0.56,
        hit = 3.36,
        expertise = 6.44,
        crit = 1.36,
        haste = 1.18,
        weaponDps = 3.92,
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
    -- Attack-power units divided by two: one Warrior Strength point is 1.
    physical = {
        strength = 1,
        agility = 0.65,
        attackPower = 0.5,
        hit = 2.35,
        crit = 0.96,
        expertise = 0.96,
        haste = 0.8,
        stamina = 0.125,
        armor = 0.005,
        weaponDps = 7,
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
        [4] = { strength = 0.5, agility = 0.95 },
        -- Hunter units: 2.5 ranged attack power, so one Agility point is 1.
        [3] = {
            strength = 0.08,
            agility = 1,
            intellect = 0.44,
            spirit = 0.04,
            attackPower = 0.4,
            rangedAttackPower = 0.4,
            hit = 1.88,
            crit = 0.77,
            expertise = 0,
            haste = 0.64,
            stamina = 0.12,
            armor = 0.004,
            weaponDps = 0.2,
            rangedDps = 5.6,
        },
        [7] = { intellect = 0.8, spellPower = 0.5, spellDamage = 0.5, mana = 0.5, spirit = 0.15 },
    },
    -- Protection Paladin: spell power units scaled by 0.7 (Stamina 1.4).
    -- Expertise equals hit and haste follows the Warrior haste-to-hit ratio:
    -- the Paladin source gives neither. Every key is set so that no Warrior
    -- value leaks into the Paladin table.
    TANK = {
        [2] = {
            stamina = 1.4,
            armor = 0.035,
            defense = 1.05,
            dodge = 0.88,
            parry = 0.7,
            blockRating = 1.12,
            blockValue = 0.21,
            strength = 0.28,
            agility = 0.35,
            intellect = 0.07,
            attackPower = 0.14,
            spellPower = 0.7,
            spellDamage = 0.7,
            holyDamage = 0.7,
            healing = 0.21,
            hit = 1.47,
            expertise = 1.47,
            crit = 0.6,
            haste = 0.51,
            weaponDps = 2.1,
        },
    },
    caster = {
        [5] = { intellect = 0.45, spirit = 0.4, crit = 0.71, rangedDps = 3 },
        [8] = { crit = 0.86 },
        [9] = { spirit = 0.3, crit = 0.5 },
        [11] = { crit = 0.57 },
    },
    HEALER = {
        [2] = { intellect = 0.6, spirit = 0.3, crit = 0.57, rangedDps = 0 },
        [5] = { intellect = 0.6, spirit = 0.4, crit = 0.43, mana = 1.2 },
        [7] = { intellect = 0.5, spirit = 0.3, crit = 0.71, mana = 0.8, rangedDps = 0 },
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
    [12163] = {
        role = "physical",
        invType = "INVTYPE_2HWEAPON",
        stat = "weaponDps",
        perRank = 0.02,
        ranks = 3,
    },
    -- Rogue Dual Wield Specialization (50/100% off-hand damage).
    [13715] = { role = "physical", slot = "SecondaryHandSlot", stat = "weaponDps", perRank = 0.5, ranks = 2 },
    -- Warrior Dual Wield Specialization (5% off-hand damage per rank).
    [23584] = { role = "physical", slot = "SecondaryHandSlot", stat = "weaponDps", perRank = 0.05, ranks = 5 },
    -- Hunter Predator's Edge (10% off-hand damage per rank).
    [1310627] = {
        role = "physical",
        slot = "SecondaryHandSlot",
        stat = "weaponDps",
        perRank = 0.1,
        ranks = 5,
    },
    -- Paladin Toughness (2% armor from items per rank).
    [20143] = { stat = "armor", perRank = 0.02, ranks = 5 },
}
-- Only the main-hand and two-handed swing is at full weight; an off-hand swing
-- deals half damage before talents.
local offhandFactor = 0.5

-- Hit chance (percent) that removes misses against a level-63 raid boss on
-- Forever 1.60.1: 8% for melee, ranged and special attacks, 17% for spells.
-- Sources (consulted 2026-12-21): Icy Veins Forever Protection Warrior and
-- Feral stat priorities, method.gg "How does hit chance work in WoW Forever",
-- conquestcapped.com Forever hit cap and the timesaver.gg Upgrade Finder,
-- whose weights stop at the 8% cap. Same-level mobs need only 5% and 4%, so
-- the boss cap is the generous choice for characters below level 60.
Upgrade.hitCaps = { melee = 8, ranged = 8, spell = 17 }
-- Expertise removes the boss's 6.5% dodge, then up to 14% its parry, which
-- only matters when attacking from the front (tanks). timesaver.gg values the
-- second band at 46/115 of the first for Protection Warriors.
Upgrade.expertiseCaps = { dodge = 6.5, parry = 14, parryValue = 0.4 }
-- Past the yellow cap a dual-wielding melee still removes some white misses
-- (about 27-29% are needed); timesaver.gg calls that value small.
local dualWieldPastCap = 0.1

-- Piecewise value bands for the capped stats: { upper percent, multiplier }.
local function capRules(context, classID)
    local kind = "melee"
    if context.scale == "caster" or context.scale == "HEALER" then
        kind = "spell"
    elseif context.scale == "physical" and classID == 3 then
        kind = "ranged"
    end
    local tank = context.role == "TANK"
    local past = (kind == "melee" and context.dualWield and not tank) and dualWieldPastCap or 0
    local rules = { hit = { kind = kind, bands = { { Upgrade.hitCaps[kind], 1 }, { math.huge, past } } } }
    if kind == "melee" then
        local caps = Upgrade.expertiseCaps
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
        if type(current) == "number" and type(factor) == "number" and factor > 0 then
            context.capState[stat] = { current = current, factor = factor }
        end
    end
    return context
end

function Upgrade.slotOptions(invType)
    return slots[invType]
end

-- Returns whether the armor type may be suggested automatically, and whether
-- it is lighter than the class preference. Lighter armor is suggested only
-- through its score: the lower armor value already counts against it, and no
-- Forever armor-type bonus was found that would justify a further penalty.
function Upgrade.recommendsArmor(item, context)
    local preferred = context.preferredArmor
    if
        not preferred
        or not item.armor
        or not armorSlots[item.invType]
        or not addon.isInteger(item.subclass, 1, 4)
    then
        return true, false
    end
    return item.subclass <= preferred, item.subclass < preferred
end

function Upgrade.context(member, profile, primary, dualWield, mode)
    local combat = profile.combat or {}
    local role = combat.preferred or combat.role
    local talents = profile.talents and profile.talents.values or {}
    local context = {
        level = member.level,
        preferredArmor = member.level and member.level >= 40 and heavierArmor[member.classID]
            or classArmor[member.classID],
        dualWield = dualWield,
        skills = combat.skills or {},
        armor = combat.armor or {},
        talents = {},
    }
    local feral, feralRole
    if member.classID == Druid.classID then
        feral, feralRole = Druid.scale(role, talents, roleWeights[mode] and mode)
    end
    if feral then
        context.role, context.scale = feralRole, feral
        context.weights, context.percentWeights = Druid.weights(feral, talents)
        context.inferred = profile.talents == nil
        return capRules(context, member.classID)
    end
    if member.classID == Paladin.classID then
        local ranks, identified = Paladin.retribution(combat, talents, mode)
        if ranks then
            context.role, context.scale = "DAMAGER", "retribution"
            context.weights, context.percentWeights = Paladin.weights(ranks)
            context.twoHandedWeight, context.weaponHitWeight = Paladin.weaponWeights(ranks)
            context.inferred = not identified or profile.talents == nil
            return capRules(context, member.classID)
        end
    end
    primary = primary or combat.primary
    local stat = primaryStats[primary] or classPrimary[member.classID]
    if role == "HEALER" then
        stat = "intellect"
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
    if not weights[stat] then
        weights[stat] = role == "TANK" and 0.55 or 1
    end
    for _, talent in ipairs(talents) do
        if talentRules[talent.spellID] then
            context.talents[#context.talents + 1] = talent
        end
    end
    context.role, context.scale, context.weights = role, scale, weights
    context.inferred = role == nil or profile.talents == nil or primaryStats[primary] == nil
    return capRules(context, member.classID)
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
}

local function score(item, slot, context, changes, factor)
    local sum = 0
    if not item then
        return sum
    end
    local twoHanded = item.invType == "INVTYPE_2HWEAPON" and context.twoHandedWeight
    for _, stat in ipairs(statOrder) do
        local value, weight = item.stats[stat], context.weights[stat] or 0
        if stat == "weaponDps" and slot == "RangedSlot" then
            weight = context.weights.rangedDps or 0
        end
        if context.capState and context.capState[stat] and weight > 0 then
            -- Capped stats are scored for the whole replacement in `evaluate`.
            value = nil
        end
        if value then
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
                        weight = weight * (1 + rule.perRank * math.min(talent.rank, rule.ranks))
                    end
                end
                if stat == "weaponDps" and slot == "SecondaryHandSlot" then
                    weight = weight * offhandFactor
                elseif stat == "weaponDps" and twoHanded then
                    weight = weight * twoHanded
                end
            end
            local points = value * weight
            sum = sum + points
            local line = changes[stat] or { delta = 0, points = 0 }
            line.points, line.delta = line.points + factor * points, line.delta + factor * value
            changes[stat] = line
        end
    end
    if twoHanded and context.weaponHitWeight and item.speed and item.stats.weaponDps then
        local value = item.speed * item.stats.weaponDps
        local points = value * context.weaponHitWeight * twoHanded
        local line = changes.weaponHit or { delta = 0, points = 0 }
        line.points, line.delta = line.points + factor * points, line.delta + factor * value
        changes.weaponHit = line
        sum = sum + points
    end
    return sum
end

local function coversOffhand(equipment)
    local main = equipment.MainHandSlot
    return main and main.invType == "INVTYPE_2HWEAPON" and equipment.SecondaryHandSlot == false
end

local function replacements(item, slot, equipment, context)
    if slot == "SecondaryHandSlot" then
        local main = equipment.MainHandSlot
        if main == nil or (main and main.invType == "INVTYPE_2HWEAPON") then
            return nil
        end
        if item.invType == "INVTYPE_WEAPON" or item.invType == "INVTYPE_WEAPONOFFHAND" then
            if not context.dualWield or main == false or not main.weapon then
                return nil
            end
        end
    end
    if item.invType == "INVTYPE_2HWEAPON" then
        if coversOffhand(equipment) then
            return { "MainHandSlot" }
        end
        if equipment.SecondaryHandSlot == nil then
            return nil
        end
        return { "MainHandSlot", "SecondaryHandSlot" }
    end
    return { slot }
end

local function uniqueConflict(item, equipment, removed)
    local relevant = slots[item.invType]
    if #relevant > 1 or item.weapon then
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
        return false
    end
    local count = 1
    for slot, equipped in pairs(equipment) do
        if equipped and not removed[slot] then
            if (item.category and equipped.category == item.category) or equipped.id == item.id then
                count = count + 1
            end
        end
    end
    return count > limit
end

local function evaluate(item, slot, equipment, context)
    local replace = replacements(item, slot, equipment, context)
    if not replace then
        return nil
    end
    local removed, replaced, changes, baseline, at = {}, {}, {}, 0, nil
    local speedRequired = context.weaponHitWeight and "INVTYPE_2HWEAPON"
    local uncertain = context.inferred or item.partial or (item.invType == speedRequired and not item.speed)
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
            uncertain = uncertain
                or equipped.partial
                or (equipped.invType == speedRequired and not equipped.speed)
            replaced[key] = equipped
        end
    end
    if uniqueConflict(item, equipment, removed) then
        return nil
    end
    local value = score(item, slot, context, changes, 1)
    local caps, capUnknown = {}, false
    for stat, rule in pairs(context.caps or {}) do
        local weight = context.weights[stat] or 0
        local after, before = item.stats[stat] or 0, 0
        for _, equipped in pairs(replaced) do
            before = before + (equipped.stats[stat] or 0)
        end
        local state = context.capState and context.capState[stat]
        if weight > 0 and state and (before ~= 0 or after ~= 0) then
            -- The current percentage includes the replaced items: remove them,
            -- then value each side over the same remaining base.
            local f = state.factor
            local base = math.max(0, state.current - before * f)
            local old = weight / f * covered(rule.bands, base, base + before * f)
            local new = weight / f * covered(rule.bands, base, base + after * f)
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
    if capUnknown then
        uncertain = true
    end
    if value == 0 and baseline == 0 then
        return nil
    end
    if not uncertain and context.percentWeights then
        for stat in pairs(context.percentWeights) do
            if
                changes[stat]
                and changes[stat].delta ~= 0
                and not (context.ratingFactors and context.ratingFactors[stat])
            then
                uncertain = true
                break
            end
        end
    end
    return {
        slot = slot,
        replace = replace,
        equipped = replaced,
        offhandCovered = slot == "MainHandSlot" and coversOffhand(equipment),
        item = item,
        scale = context.scale,
        ratingFactors = context.ratingFactors,
        baseline = baseline,
        value = value,
        delta = value - baseline,
        partial = not not uncertain,
        changes = changes,
        caps = caps,
        capUnknown = capUnknown,
        observedAt = at,
        gearLevel = levelCount == #replace and levels / levelCount or nil,
    }
end

function Upgrade.compare(item, equipment, context)
    if
        not context
        or not item
        or item.eligible ~= true
        or not context.level
        or context.level < item.minLevel
    then
        return nil
    end
    local best
    for _, slot in ipairs(slots[item.invType] or {}) do
        local result = evaluate(item, slot, equipment, context)
        if result and (not best or result.delta > best.delta) then
            best = result
        end
    end
    return best
end

function Upgrade.rankRecipients(rows)
    table.sort(rows, function(a, b)
        if a.comparison.gearLevel ~= b.comparison.gearLevel then
            return (a.comparison.gearLevel or math.huge) < (b.comparison.gearLevel or math.huge)
        end
        local relativeA = a.comparison.delta / math.max(1, a.comparison.baseline)
        local relativeB = b.comparison.delta / math.max(1, b.comparison.baseline)
        if relativeA ~= relativeB then
            return relativeA > relativeB
        end
        if a.comparison.partial ~= b.comparison.partial then
            return not a.comparison.partial
        end
        if a.comparison.observationAge ~= b.comparison.observationAge then
            return (a.comparison.observationAge or math.huge) < (b.comparison.observationAge or math.huge)
        end
        return a.guid < b.guid
    end)
    return rows
end

function Upgrade.setChanges(result, equipment)
    local counts, changes = {}, {}
    local complete = true
    for _, slot in ipairs(addon.Profile.slots) do
        local equipped = equipment[slot]
        if equipped and equipped.setID then
            counts[equipped.setID] = (counts[equipped.setID] or 0) + 1
        elseif equipped == nil then
            complete = false
        end
    end
    for _, item in pairs(result.equipped) do
        if item.setID then
            changes[item.setID] = (changes[item.setID] or 0) - 1
        end
    end
    local id = result.item.setID
    if id then
        changes[id] = (changes[id] or 0) + 1
    end
    local rows = {}
    for set, change in pairs(changes) do
        local before = counts[set] or 0
        rows[#rows + 1] = { id = set, before = before, after = before + change, complete = complete }
    end
    table.sort(rows, function(a, b)
        return a.id < b.id
    end)
    return rows
end
