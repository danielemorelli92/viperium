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
local Upgrade = { version = 18 }
addon.Upgrade = Upgrade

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
                * Upgrade.covered(rule.bands, math.min(now, reached.after), math.max(now, reached.after))
            reached.after, caps[stat] = now, reached
            local change = changes[stat] or { delta = 0, points = 0 }
            change.delta, change.points = change.delta + factor * amount, change.points + factor * worth
            changes[stat] = change
            points = points + worth
        end
    end
    return points
end

local function evaluate(item, slot, equipment, context, manual)
    local replace, combinationPartial = Upgrade.replacements(item, slot, equipment, context)
    if not replace then
        return nil
    end
    local removed, replaced, changes, baseline, at = {}, {}, {}, 0, nil
    local speedRequired = context.speedRequired and "INVTYPE_2HWEAPON"
    local deltaPartial = combinationPartial
        or item.partial
        or (item.invType == speedRequired and not item.speed)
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
            baseline = baseline + Upgrade.score(equipped, key, context, changes, -1)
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
    local conflict, uniquePartial = Upgrade.uniqueConflict(item, equipment, removed)
    if conflict then
        return nil
    end
    local rangedPartial = Upgrade.ranged(item) and context.remoteHands == true
    deltaPartial = deltaPartial or uniquePartial or rangedPartial
    local value = Upgrade.score(item, slot, context, changes, 1)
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
            local old = perPercent * Upgrade.covered(rule.bands, base, base + before * f)
            local new = perPercent * Upgrade.covered(rule.bands, base, base + after * f)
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
    local sets, setPartial = Upgrade.setChanges({ item = item, equipped = replaced, slot = slot }, equipment)
    local itemDelta = value - baseline
    for _, set in ipairs(sets) do
        for _, bonus in ipairs(set.bonuses) do
            if bonus.state == "modeled" then
                local factor, stats = bonus.after and 1 or -1, bonus.stats
                local points = Upgrade.score({ stats = stats }, nil, context, changes, factor)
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
    local setDelta = value - baseline - itemDelta
    local effects, effectPartial = Upgrade.effectChanges(item, replaced)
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
    deltaPartial = deltaPartial or ratingPartial or capUnknown
    local result = {
        slot = slot,
        replace = replace,
        equipped = replaced,
        offhandCovered = slot == "MainHandSlot" and Upgrade.coversOffhand(equipment),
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
--- asked for by hand, `slotTrace` receives why each slot counts or not, and
--- `onlySlot` tries a single slot; for `deferred` see `describe`.
function Upgrade.compare(item, equipment, context, manual, slotTrace, onlySlot, deferred)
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
