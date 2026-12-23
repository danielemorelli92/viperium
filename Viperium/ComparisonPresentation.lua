local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Presentation = {}
addon.ComparisonPresentation = Presentation

local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Only format numbers already computed by the comparison. Normalize the
-- displayed zero, not the underlying value used by filters and ranking.
function Presentation.number(value, precision, signed)
    if not finite(value) then
        return L.comparisonUnknown
    end
    local magnitude = ("%." .. precision .. "f"):format(math.abs(value))
    if tonumber(magnitude) == 0 then
        return magnitude, 0
    end
    local sign = value < 0 and -1 or 1
    return (sign < 0 and "-" or signed and "+" or "") .. magnitude, sign
end

-- Only stamped personal evidence is eligible for the freshness gate.
-- An unstamped canonical activity result is not a legacy projection.
function Presentation.personalStale(result, service)
    return result and service and service.currentPersonalResult and not service:currentPersonalResult(result)
end

function Presentation.metric(result)
    if result.contractVersion then
        return result.comparisonMetric
    end
    return result.metric == "capacity" and "capacity" or "score"
end

local function values(result)
    if result.contractVersion then
        local metric = Presentation.metric(result)
        if metric == "capacity" then
            return result.deltaRaw, result.baselineCapacity, result.candidateCapacity
        elseif metric == "score" then
            return result.deltaRaw, result.baselineScore, result.candidateScore
        end
        return nil
    end
    -- Older projected rows/fixtures have no contract. Do not invent evidence.
    return result.delta, result.baseline, result.value
end

-- The builds an item improves, for a character with two; nil otherwise.
function Presentation.buildNote(result)
    local builds = result and result.builds
    if not builds or not builds[1] then
        return nil
    end
    return builds[2] and addon.L.activityLootBoth:format(builds[1], builds[2]) or builds[1]
end

function Presentation.isPartial(result)
    local raw, baseline, candidate = values(result)
    return not result.contractVersion
        or not finite(raw)
        or not finite(baseline)
        or not finite(candidate)
        or result.deltaPartial
        or result.partial
        or result.dataConfidence ~= "observed"
        or result.explanationConsistent == false
end

function Presentation.gain(result)
    local raw = values(result)
    local metric = Presentation.metric(result)
    if metric ~= "score" and metric ~= "capacity" then
        return L.comparisonUnknown, nil
    end
    local formatted, sign = Presentation.number(raw, metric == "capacity" and 0 or 2, true)
    local gain = (metric == "capacity" and L.comparisonCapacity or L.comparisonPoints):format(formatted)
    if sign == 0 and raw ~= 0 then
        gain = gain .. " · " .. (raw > 0 and L.comparisonTinyPositive or L.comparisonTinyNegative)
    end
    return gain, sign
end

-- The gain as a share of the whole worn score ("+2,4%"), or nil when the
-- comparison carries no such base.
function Presentation.percent(value)
    if type(value) == "table" then
        value = value.comparisonMetric == "score" and value.gainPercent or nil
    end
    if not finite(value) then
        return nil
    end
    local formatted = Presentation.number(value, 1, true)
    return (formatted:gsub("%.", ",")) .. "%"
end

function Presentation.summary(result)
    local metric = Presentation.metric(result)
    local gain, sign = Presentation.gain(result)
    local raw, baseline, candidate = values(result)
    local precision = metric == "capacity" and 0 or 2
    local status = Presentation.isPartial(result) or not sign
    local knownBagPartial = metric == "capacity"
        and result.partial
        and not result.deltaPartial
        and finite(raw)
        and finite(baseline)
        and finite(candidate)
    local key = status and (knownBagPartial and "comparisonBagSearchPartial" or "upgradePartialScore")
        or sign > 0 and (metric == "capacity" and "comparisonCapacityPositive" or "upgradePositive")
        or sign < 0 and (metric == "capacity" and "comparisonCapacityNegative" or "upgradeNegative")
        or raw ~= 0 and "comparisonTiny"
        or metric == "capacity" and "comparisonEqualCapacity"
        or "upgradeEqual"
    local label = L[key]
    local format = metric == "capacity" and L.comparisonBagSummary or L.comparisonSummary
    return format:format(
        label,
        gain,
        Presentation.number(baseline, precision, false),
        (Presentation.number(candidate, precision, false))
    ),
        not status and sign or 0
end

-- Scalar evidence only: neither row nor selected detail needs the expensive
-- context, fingerprint, or provenance to describe its model and scenario.
function Presentation.labels(result)
    local labels = {}
    if Presentation.isPartial(result) then
        labels[#labels + 1] = L.activityEstimate
    end
    if not result.contractVersion then
        labels[#labels + 1] = L.comparisonLegacy
        return labels
    end
    if result.partialAlternative then
        labels[#labels + 1] = L.comparisonAlternative
    end
    if result.modelConfidence == "generic" or result.modelKind == "generic" then
        labels[#labels + 1] = L.comparisonGeneric
    elseif result.modelConfidence == "heuristic" then
        labels[#labels + 1] = L.comparisonHeuristic
    elseif result.modelConfidence ~= "notApplicable" then
        labels[#labels + 1] = L.comparisonModelUnknown
    end
    if result.modelSource == "inferred" then
        labels[#labels + 1] = L.comparisonInferred
    end
    if result.simulation then
        labels[#labels + 1] =
            L.comparisonSimulation:format(L.upgradeModes[result.simulation] or L.comparisonUnknown)
    elseif Presentation.metric(result) == "score" then
        labels[#labels + 1] = L.comparisonProfile
    end
    return labels
end

-- Only detail presentation consumes the reason codes already attached by the
-- service. Reasons covered by the existing stat/set/hand panels are not repeated.
local reasonLabels = {
    buildEvidenceUnverified = L.comparisonBuildUnverified,
    buildTransitionPartial = L.comparisonBuildUnverified,
    buildInferredOrIncomplete = L.comparisonBuildUnverified,
    genericInputsInferredOrIncomplete = L.comparisonBuildUnverified,
    observationAgeUnknown = L.comparisonAgeUnknown,
    observationOld = L.comparisonAgeOld,
    eligibilityNotVerified = L.comparisonEligibilityUnverified,
    itemPartial = L.comparisonProjectionPartial,
    statProjectionPartial = L.comparisonProjectionPartial,
    setIdentityUnverified = L.comparisonSetIdentityUnknown,
    enchantInclusionUnverified = L.comparisonEnchantInclusionUnknown,
    contributionMismatch = L.comparisonContributionMismatch,
    healingPowerPartial = L.comparisonHealingPowerUnknown,
}

function Presentation.reasons(result, lines)
    local seen = {}
    for _, reason in ipairs(result.unknownReasons or {}) do
        local key = reason:match("^[^:]+")
        local label = reasonLabels[key]
        if label and not seen[label] then
            lines[#lines + 1] = label
            seen[label] = true
        end
    end
end

function Presentation.slotStatus(result, slot, item)
    if item then
        if not item.name then
            return L.pickerUnknownItem
        end
        return nil
    end
    if result.contractVersion then
        if Presentation.metric(result) == "capacity" then
            return result.bag and not result.bag.id and result.baselineCapacity == 0 and L.upgradeEmptySlot
                or L.upgradeUnknownSlot
        end
        if result.equippedIdentities and result.equippedIdentities[slot] == false then
            return L.upgradeEmptySlot
        end
        return L.upgradeUnknownSlot
    end
    return L.upgradeUnknownSlot
end

function Presentation.replaced(result)
    local names = {}
    if result.contractVersion then
        if Presentation.metric(result) == "capacity" then
            local bag = result.bag
            local item = bag and bag.id and bag
            return item and item.name and Widgets.display(addon.GameNames.item(item.name))
                or Presentation.slotStatus(result, nil, item)
        end
        for _, slot in ipairs(result.replacementSlots or {}) do
            local item = result.equipped and result.equipped[slot]
            names[#names + 1] = item and item.name and Widgets.display(addon.GameNames.item(item.name))
                or Presentation.slotStatus(result, slot, item)
        end
    else
        for _, name in ipairs(result.previous or {}) do
            names[#names + 1] = Widgets.display(name)
        end
    end
    return #names > 0 and table.concat(names, " + ") or L.upgradeUnknownSlot
end

function Presentation.itemLevel(result, item, slot)
    local level
    if result and result.contractVersion then
        local levels = result.itemLevels
        level = levels and (slot and levels.slots and levels.slots[slot] or not slot and levels.candidate)
    else
        level = item and item.itemLevel
    end
    if not finite(level) then
        return L.comparisonItemLevelUnknown
    end
    return L.pickerItemLevel:format(level)
end

function Presentation.alternative(result)
    local gain = Presentation.gain(result)
    local _, baseline, candidate = values(result)
    return L.comparisonAlternativeDetail:format(
        L.equipmentSlots[result.slot] or L.upgradeUnknownSlot,
        gain,
        Presentation.number(baseline, 2, false),
        (Presentation.number(candidate, 2, false))
    )
end
