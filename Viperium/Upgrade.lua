local _, addon = ...
-- The gear engine: what an item gains over the worn pieces it replaces, for one
-- build. It reads nothing of the game. This file compares; the other files of
-- the engine fill the same table: UpgradeWeights, UpgradeSlots, UpgradeCaps,
-- UpgradeContext, UpgradeScore, UpgradeSets, UpgradeEvidence, UpgradeRecipients.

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
-- Version 19 knows a worn piece by its item and not by its link, and does not
-- advise another copy of it. Version 20 knows the damage of one school of magic.
local Upgrade = { version = 20 }
addon.Upgrade = Upgrade

-- The stats that are combat ratings on Forever.
local ratingStats = { "defense", "dodge", "parry", "blockRating", "hit", "expertise", "crit", "haste" }

local huge = math.huge
local function finite(value)
    return type(value) == "number" and value > -huge and value < huge
end
Upgrade.finite = finite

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
        and finite(observed.value)
        and observed.value >= 0
    then
        return observed.value
    end
end

function Upgrade.shieldBlockValue(item)
    local observed = item and item.invType == "INVTYPE_SHIELD" and item.statData and item.statData.blockValue
    if observed and observed.state == "known" and finite(observed.value) then
        return observed.value
    end
end

-- A shield without its block value: about a third of the Forever shields
-- carry no such item stat (client item export, 1.60.1.71346), and the text of
-- the item may be missing too. For a model that weighs it, the value is
-- unknown rather than zero.
local function unreadShield(item)
    return item.invType == "INVTYPE_SHIELD" and Upgrade.shieldBlockValue(item) == nil
end

local function anyUnreadShield(item, replaced)
    if unreadShield(item) then
        return true
    end
    for _, equipped in pairs(replaced) do
        if unreadShield(equipped) then
            return true
        end
    end
end

local function differ(before, after)
    return before ~= nil and after ~= nil and before ~= after or nil
end

-- What a comparison asked by hand shows beside a score that does not weigh it:
-- whether the damage of the wand and the block value of the shield change.
local function unweighted(sum, item, slot, context)
    local old, weights = sum.replaced[slot], context.weights
    local caster = context.scale == "caster" or context.scale == "HEALER"
    if slot == "RangedSlot" and caster and (weights.rangedDps or 0) == 0 then
        return differ(wandDps(old), wandDps(item)), nil
    elseif slot == "SecondaryHandSlot" and (weights.blockValue or 0) <= 0 then
        return nil, differ(Upgrade.shieldBlockValue(old), Upgrade.shieldBlockValue(item))
    end
end

local function lacksSpeed(item, context)
    return context.speedRequired and item.invType == "INVTYPE_2HWEAPON" and not item.speed
end

-- Starts the sum of a comparison with what the replaced pieces take away: their
-- score, the oldest reading of them, their levels, the temporary enchants of
-- the hands. Nil when one of them is not known or is the item itself: that very
-- piece for a comparison asked by hand, any copy of it for a suggestion.
local function takeAway(item, replace, equipment, context, manual)
    local sum = {
        baseline = 0,
        changes = {},
        caps = {},
        capUnknown = false,
        replaced = {},
        removed = {},
        temporary = {},
        temporaryPartial = false,
        partial = item.partial or lacksSpeed(item, context),
    }
    local levels, levelCount = 0, 0
    for _, key in ipairs(replace) do
        local equipped = equipment[key]
        if
            equipped == nil
            or equipped
                and (equipped.identity == item.identity or not manual and Upgrade.sameItem(equipped, item))
        then
            return nil
        end
        sum.removed[key] = true
        local at = (equipped and equipped.observedAt) or (context.slotTimes and context.slotTimes[key])
        if at then
            sum.observedAt = sum.observedAt and math.min(sum.observedAt, at) or at
        end
        local level = not equipped and 0 or equipped.itemLevel
        if level then
            levels, levelCount = levels + level, levelCount + 1
        end
        if equipped then
            sum.baseline = sum.baseline + Upgrade.score(equipped, key, context, sum.changes, -1)
            sum.partial = sum.partial or equipped.partial or lacksSpeed(equipped, context)
            if key == "MainHandSlot" or key == "SecondaryHandSlot" then
                local state = context.temporaryHands and context.temporaryHands[key]
                sum.temporary[key] = (state == "active" or state == "inactive") and state or "unknown"
                sum.temporaryPartial = sum.temporaryPartial or sum.temporary[key] ~= "inactive"
            end
            sum.replaced[key] = equipped
        end
    end
    sum.gearLevel = levelCount == #replace and levels / levelCount or nil
    return sum
end

-- Hit and expertise are valued over the whole replacement against the
-- character's current percentage (engine version 5).
local function addCapped(sum, item, context)
    for stat, rule in pairs(context.caps or {}) do
        local weight = context.weights[stat] or 0
        local after, before = Upgrade.capAmount(item.stats, stat, context), 0
        for _, equipped in pairs(sum.replaced) do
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
            local old = perPercent * Upgrade.covered(rule.bands, base, base + before * f)
            local new = perPercent * Upgrade.covered(rule.bands, base, base + after * f)
            sum.baseline, sum.value = sum.baseline + old, sum.value + new
            sum.changes[stat] = { delta = after - before, points = new - old }
            sum.caps[stat] = {
                current = state.current,
                after = base + after * f,
                cap = rule.bands[1][1],
            }
        elseif weight > 0 and after ~= before then
            sum.capUnknown = true
        end
    end
end

-- Hit and expertise of a set bonus, which `score` leaves out: valued between
-- the percentage the character has with the bonus and the one without it.
local function cappedBonus(sum, stats, context, factor)
    local points = 0
    for stat, rule in pairs(context.caps or {}) do
        local amount, weight = Upgrade.capAmount(stats, stat, context), context.weights[stat] or 0
        local state = context.capState and context.capState[stat]
        if amount ~= 0 and weight > 0 and not state then
            sum.capUnknown = true
        elseif amount ~= 0 and weight > 0 then
            local perPercent = context.percentWeights and context.percentWeights[stat]
                or weight / state.factor
            local reached = sum.caps[stat]
                or { current = state.current, after = state.current, cap = rule.bands[1][1] }
            local now = math.max(0, reached.after + factor * amount * state.factor)
            local worth = perPercent
                * Upgrade.covered(rule.bands, math.min(now, reached.after), math.max(now, reached.after))
            reached.after, sum.caps[stat] = now, reached
            local change = sum.changes[stat] or { delta = 0, points = 0 }
            change.delta, change.points = change.delta + factor * amount, change.points + factor * worth
            sum.changes[stat] = change
            points = points + worth
        end
    end
    return points
end

-- Adds the bonuses of the sets that start or stop with the replacement.
local function addSets(sum, item, slot, equipment, context)
    local sets, partial = Upgrade.setChanges({ item = item, equipped = sum.replaced, slot = slot }, equipment)
    for _, set in ipairs(sets) do
        for _, bonus in ipairs(set.bonuses) do
            local factor, stats = bonus.after and 1 or -1, bonus.stats
            local points = Upgrade.score({ stats = stats }, nil, context, sum.changes, factor)
            points = points + cappedBonus(sum, stats, context, factor)
            bonus.points = factor * points
            if bonus.after then
                sum.value = sum.value + points
            else
                sum.baseline = sum.baseline + points
            end
        end
    end
    return sets, partial
end

-- A rating change is unverified only when the model weights it per percent and
-- no conversion is set (a held loadout whose conversions were invalidated).
-- The level-60 table converts at every level since the 3.2.1 probe (engine
-- version 8). A capped stat without the current percentage is unverified as
-- well (capUnknown).
local function unconverted(sum, context)
    local percents, factors = context.percentWeights, context.ratingFactors
    for _, stat in ipairs(ratingStats) do
        local change = sum.changes[stat]
        if
            change
            and change.delta ~= 0
            and (context.weights[stat] or 0) > 0
            and not (factors and factors[stat])
            and not sum.caps[stat]
            and percents
            and percents[stat]
        then
            return true
        end
    end
    return false
end

-- The comparison of an item in one slot, or nil when it cannot go there or
-- nothing of it counts.
local function evaluate(item, slot, equipment, context, manual)
    local replace, combinationPartial = Upgrade.replacements(item, slot, equipment, context)
    local sum = replace and takeAway(item, replace, equipment, context, manual)
    if not sum then
        return nil
    end
    local conflict, uniquePartial = Upgrade.uniqueConflict(item, equipment, sum.removed)
    if conflict then
        return nil
    end
    sum.value = Upgrade.score(item, slot, context, sum.changes, 1)
    addCapped(sum, item, context)
    local itemDelta = sum.value - sum.baseline
    local sets, setPartial = addSets(sum, item, slot, equipment, context)
    local effects, effectPartial = Upgrade.effectChanges(item, sum.replaced)
    local wandDpsUnweighted, shieldBlockUnweighted
    if manual and context.remoteHands == false then
        wandDpsUnweighted, shieldBlockUnweighted = unweighted(sum, item, slot, context)
    end
    -- Tank tables weigh block value (engine 5); other models show a known
    -- shield block value change beside the score instead.
    local blockValueScored = (context.weights.blockValue or 0) > 0 or nil
    local blockValueUnknown = blockValueScored and anyUnreadShield(item, sum.replaced)
    if
        sum.value == 0
        and sum.baseline == 0
        and #sets == 0
        and #effects == 0
        and not setPartial
        and not wandDpsUnweighted
        and not shieldBlockUnweighted
        and not blockValueUnknown
    then
        return nil
    end
    local rangedPartial = context.remoteHands == true and Upgrade.ranged(item)
    local ratingPartial = unconverted(sum, context)
    local deltaPartial = combinationPartial
        or sum.partial
        or uniquePartial
        or rangedPartial
        or setPartial
        or effectPartial
        or blockValueUnknown
        or ratingPartial
        or sum.capUnknown
    local result = {
        slot = slot,
        replace = replace,
        equipped = sum.replaced,
        offhandCovered = slot == "MainHandSlot" and Upgrade.coversOffhand(equipment),
        item = item,
        scale = context.scale,
        buildStatus = context.buildStatus,
        modelSource = context.modelSource,
        modelSupported = context.modelSupported,
        simulation = context.simulation,
        ratingFactors = context.ratingFactors,
        baseline = sum.baseline,
        value = sum.value,
        delta = sum.value - sum.baseline,
        itemDelta = itemDelta,
        setDelta = sum.value - sum.baseline - itemDelta,
        effects = effects,
        effectPartial = effectPartial,
        sets = sets,
        setPartial = setPartial,
        deltaPartial = not not deltaPartial,
        combinationPartial = not not combinationPartial,
        mutilateDaggerWarning = not combinationPartial
                and Upgrade.breaksMutilate(item, slot, equipment, context)
            or nil,
        uniquePartial = not not uniquePartial,
        rangedPartial = not not rangedPartial,
        ratingPartial = ratingPartial,
        mentalDexterityRatio = context.mentalDexterityRatio,
        ancestralKnowledgeRatio = context.ancestralKnowledgeRatio,
        spiritualGuidanceRatio = context.spiritualGuidanceRatio,
        livingSpiritRatio = context.livingSpiritRatio,
        heartIntellectRatio = context.heartIntellectRatio,
        arcaneMindIntellectRatio = context.arcaneMindIntellectRatio,
        wandDpsUnweighted = wandDpsUnweighted,
        shieldBlockUnweighted = shieldBlockUnweighted,
        blockValueScored = blockValueScored,
        blockValueUnknown = blockValueUnknown,
        temporary = sum.temporary,
        temporaryPartial = sum.temporaryPartial,
        partial = not not (context.inferred or deltaPartial),
        changes = sum.changes,
        caps = sum.caps,
        capUnknown = sum.capUnknown,
        observedAt = sum.observedAt,
        gearLevel = sum.gearLevel,
    }
    local total = Upgrade.equippedScore(equipment, context)
    if total > 0 then
        result.equippedScore = total
        result.gainPercent = result.delta / total * 100
    end
    result.equivalentStat, result.equivalentAmount = Upgrade.equivalent(result.delta, context.weights)
    return Upgrade.finiteResult(result) and result or nil
end

--- The bare comparison of a usable item in one slot, without the evidence a
--- page needs.
function Upgrade.trial(item, slot, equipment, context)
    if item.eligible ~= true or not finite(context.level) or context.level < (item.minLevel or 0) then
        return nil
    end
    return evaluate(item, slot, equipment, context)
end

--- The comparison of an item in the slot where it gains most. `manual` is one
--- asked for by hand, `onlySlot` tries a single slot; for `deferred` see
--- `describe`.
function Upgrade.compare(item, equipment, context, manual, onlySlot, deferred)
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
    for _, slot in ipairs(Upgrade.slotOptions(item.invType) or {}) do
        local result = (not onlySlot or onlySlot == slot) and evaluate(item, slot, equipment, context, manual)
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
    local result = Upgrade.describe(completePositive or best, context, deferred)
    if result ~= best then
        result.partialAlternative = Upgrade.describe(best, context, deferred)
    end
    return result
end

-- Incomplete numeric evidence and conditional equipment comparisons are diagnostic only. Other confidence
-- flags (inferred build/eligibility outside these gates, observation age) retain their existing semantics.
-- Bag capacity remains a separate metric: a known compatible positive replacement is sufficient.
function Upgrade.isRecommendation(result)
    return result and not result.deltaPartial and result.delta > 0
end
