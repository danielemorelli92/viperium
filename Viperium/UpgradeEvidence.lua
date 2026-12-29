local _, addon = ...
-- What a comparison says beside its numbers: the effects of the pieces, what
-- it was made with, how sure it is and why it is not.
local Upgrade = addon.Upgrade
local finite = Upgrade.finite

-- The reader has already weighed the effects it understands: they are part of
-- the item's stats ("counted") or change nothing ("neutral"). One it does not
-- understand leaves the comparison open.
function Upgrade.effectChanges(item, replaced)
    local rows, partial = {}, false
    local function collect(owner, after)
        if owner.triggerOverflow then
            rows[#rows + 1] = { after = after, state = "unknown" }
            partial = true
        end
        for _, effect in ipairs(owner.effects or {}) do
            if effect.kind == "trigger" then
                local weighed = effect.state == "counted" or effect.state == "neutral"
                rows[#rows + 1] = {
                    after = after,
                    text = effect.text,
                    trigger = effect.trigger,
                    duration = effect.duration,
                    cooldown = effect.cooldown,
                    state = weighed and effect.state or "unknown",
                }
                partial = partial or not weighed
            end
        end
    end
    for _, old in pairs(replaced) do
        collect(old, false)
    end
    collect(item, true)
    return rows, partial
end

local function identity(item)
    if not item then
        return false
    end
    return { id = item.id, identity = item.identity, link = item.link }
end

local uncertaintyFlags = {
    "capUnknown",
    "combinationPartial",
    "uniquePartial",
    "rangedPartial",
    "ratingPartial",
    "buildTransitionPartial",
    "setPartial",
    "effectPartial",
    "armorConditional",
}

-- Refresh only evidence labels after the service adds eligibility and age.
-- Never recompute scores, change recommendation gates or read native APIs.
function Upgrade.completeEvidence(result, referenceAt)
    local build = getmetatable(result)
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
        if result.comparisonMetric == "score" and (item.setState or "known") ~= "known" then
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
        if build.status ~= "committed" or not build.talentsObserved then
            reasons[#reasons + 1] = "buildEvidenceUnverified"
        end
        if result.modelKind == "generic" and build.inferred then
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
    if build.inferred then
        reasons[#reasons + 1] = "buildInferredOrIncomplete"
    end
    result.unknownReasons = reasons
    result.referenceAt = referenceAt
    result.eligibility = eligibility
end

-- Whether every number of a comparison is one.
function Upgrade.finiteResult(result)
    if not finite(result.baseline) or not finite(result.value) or not finite(result.delta) then
        return false
    end
    for _, field in ipairs({ "itemDelta", "setDelta", "gearLevel", "observedAt" }) do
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

for _, stat in ipairs(Upgrade.statOrder) do
    lineOrder[#lineOrder + 1] = stat
end

lineOrder[#lineOrder + 1] = "weaponHit"

lineOrder[#lineOrder + 1] = "weaponTalent"

-- What the pages and the services read beside the numbers of a comparison.
-- `deferred` leaves how sure it is (`completeEvidence`) to the caller.
function Upgrade.describe(result, context, deferred)
    local capacity = result.metric == "capacity"
    result.contractVersion = 1
    result.comparisonMetric = capacity and "capacity" or "score"
    result.deltaRaw = result.delta
    if capacity then
        result.baselineCapacity, result.candidateCapacity = result.baseline, result.value
    else
        result.baselineScore, result.candidateScore = result.baseline, result.value
        -- What the effects are worth is in the item: the reader counts them.
        result.scoreBreakdown = { item = result.itemDelta, set = result.setDelta, effect = 0 }
    end
    result.modelId = capacity and "bagCapacity" or context.modelId or context.scale or "genericUnspecified"
    result.modelVersion = Upgrade.version
    result.modelKind = capacity and "notApplicable" or context.modelKind or "generic"
    result.modelConfidence = capacity and "notApplicable"
        or result.modelKind == "specific" and "heuristic"
        or "generic"
    result.scenario = capacity and "bagReplacement" or context.simulation or "activeBuild"
    result.level = context.level
    result.replacementSlots = result.replace or { result.item.bagKind .. ":" .. result.bag.ordinal }
    result.equippedIdentities = {}
    if not capacity then
        result.itemLevels =
            { candidate = result.item.itemLevel, replacedAverage = result.gearLevel, slots = {} }
    end
    for _, slot in ipairs(result.replacementSlots) do
        local old = capacity and result.bag.id and result.bag or result.equipped and result.equipped[slot]
        result.equippedIdentities[slot] = identity(old)
        if not capacity then
            result.itemLevels.slots[slot] = not old and 0 or old.itemLevel
        end
    end
    -- The lines the pages list must add up to the gain.
    local total = capacity and result.delta or 0
    for index = 1, capacity and 0 or #lineOrder do
        local line = result.changes[lineOrder[index]]
        total = line and total + line.points or total
    end
    local tolerance = 1e-9 * math.max(1, math.abs(result.baseline), math.abs(result.value))
    result.explanationConsistent = finite(total) and math.abs(total - result.deltaRaw) <= tolerance
    -- What `completeEvidence` wants to know of the build.
    setmetatable(result, {
        status = context.buildStatus,
        talentsObserved = context.talentsObserved,
        inferred = context.inferred,
    })
    if not deferred then
        Upgrade.completeEvidence(result)
    end
    return result
end

--- A comparison as the pages and the services read it, or nil when one of its
--- numbers is not one.
function Upgrade.comparisonResult(result, context, deferred)
    return Upgrade.finiteResult(result) and Upgrade.describe(result, context, deferred) or nil
end
