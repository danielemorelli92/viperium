local _, addon = ...
-- The order of the members an item helps: the lowest item level it replaces
-- first, then the largest gain when their scores can be compared.
local Upgrade = addon.Upgrade
local finite = Upgrade.finite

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
