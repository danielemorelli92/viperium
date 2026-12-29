local _, addon = ...
-- A comparison in words: the gain, what it is a share of, the piece it takes
-- the place of. The numbers are the ones the engine has already made.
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

--- The change of a stat, without trailing zeros: +7, +0,5.
function Presentation.amount(value)
    local text = Presentation.number(value, 2, true)
    if text:find("%.") then
        text = text:gsub("0+$", ""):gsub("%.$", "")
    end
    return (text:gsub("%.", ","))
end

--- The stats a comparison changes, the largest change first; with `limit` only
--- the first ones.
function Presentation.statChanges(result, limit)
    local rows = {}
    for key, change in pairs(result.changes or {}) do
        if L.upgradeStats[key] and change.delta ~= 0 then
            rows[#rows + 1] = { label = L.upgradeStats[key], value = change.delta }
        end
    end
    table.sort(rows, function(a, b)
        if math.abs(a.value) ~= math.abs(b.value) then
            return math.abs(a.value) > math.abs(b.value)
        end
        return a.label < b.label
    end)
    for index = #rows, (limit or #rows) + 1, -1 do
        rows[index] = nil
    end
    return rows
end

-- Whether a comparison of the player's own gear is of another moment. One that
-- was never stamped is not measured by this.
function Presentation.personalStale(result, service)
    return result and service and service.currentPersonalResult and not service:currentPersonalResult(result)
end

function Presentation.metric(result)
    return result.comparisonMetric
end

-- The gain, and the score (or the places of a bag) before and after.
local function values(result)
    if result.comparisonMetric == "capacity" then
        return result.deltaRaw, result.baselineCapacity, result.candidateCapacity
    end
    return result.deltaRaw, result.baselineScore, result.candidateScore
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
    return not finite(raw)
        or not finite(baseline)
        or not finite(candidate)
        or result.deltaPartial
        or result.partial
        or result.dataConfidence ~= "observed"
        or result.explanationConsistent == false
end

function Presentation.gain(result)
    local raw, capacity = result.deltaRaw, result.comparisonMetric == "capacity"
    if not finite(raw) then
        return L.comparisonUpdating, nil
    end
    local formatted, sign = Presentation.number(raw, capacity and 0 or 2, true)
    local gain = (capacity and L.comparisonCapacity or L.comparisonPoints):format(formatted)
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

--- What the percentage is a share of, and the gain told as an amount of the
--- stat the build values most ("come +3,4 Agilità").
function Presentation.gainMeaning(result)
    local caption = result.simulation and L.upgradeDetailForChosen or L.upgradeDetailForBuild
    if not Presentation.percent(result) then
        return caption
    end
    if not result.simulation then
        caption = L.upgradeDetailOfGear
    end
    local stat = L.upgradeStats[result.equivalentStat]
    local amount, sign = Presentation.number(result.equivalentAmount, 1, true)
    if not stat or not sign or sign == 0 then
        return caption
    end
    return caption .. " · " .. L.upgradeDetailEquivalent:format((amount:gsub("%.", ",")), stat)
end

-- The value alone: whether some of its evidence is partial only decides the
-- order of the lists, and never becomes a label on screen.
function Presentation.summary(result)
    local capacity = result.comparisonMetric == "capacity"
    local gain, sign = Presentation.gain(result)
    local raw, baseline, candidate = values(result)
    local precision = capacity and 0 or 2
    if not sign or not finite(baseline) or not finite(candidate) then
        return gain, 0
    end
    local key = sign > 0 and (capacity and "comparisonCapacityPositive" or "upgradePositive")
        or sign < 0 and (capacity and "comparisonCapacityNegative" or "upgradeNegative")
        or raw ~= 0 and "comparisonTiny"
        or capacity and "comparisonEqualCapacity"
        or "upgradeEqual"
    local label = L[key]
    local format = capacity and L.comparisonBagSummary or L.comparisonSummary
    return format:format(
        label,
        gain,
        Presentation.number(baseline, precision, false),
        (Presentation.number(candidate, precision, false))
    ),
        sign
end

-- What the score is made for: the build, whether it is inferred, a profile
-- chosen by hand.
function Presentation.labels(result)
    local labels = {}
    if result.modelConfidence == "generic" then
        labels[#labels + 1] = L.comparisonGeneric
    end
    if result.modelSource == "inferred" then
        labels[#labels + 1] = L.comparisonInferred
    end
    if result.simulation then
        labels[#labels + 1] =
            L.comparisonSimulation:format(L.upgradeModes[result.simulation] or L.comparisonUnknown)
    elseif result.comparisonMetric == "score" then
        labels[#labels + 1] = L.comparisonProfile
    end
    return labels
end

-- Only detail presentation consumes the reason codes already attached by the
-- service, and only those the player can do something about.
local reasonLabels = {
    observationOld = L.comparisonAgeOld,
    eligibilityNotVerified = L.comparisonEligibilityUnverified,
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

-- What to write in place of the name of a worn piece: nil when it has one.
function Presentation.slotStatus(result, slot, item)
    if item then
        return not item.name and L.pickerUnknownItem or nil
    end
    local empty
    if result.comparisonMetric == "capacity" then
        empty = result.bag and not result.bag.id and result.baselineCapacity == 0
    else
        empty = result.equippedIdentities and result.equippedIdentities[slot] == false
    end
    return empty and L.upgradeEmptySlot or L.upgradeUnknownSlot
end

-- The name of a piece to replace, with where it is when it is not worn.
local function owned(item)
    local name = Widgets.display(addon.GameNames.item(item.name))
    local place = item.held and L.equipmentHeld[item.held]
    return place and place:format(name) or name
end

--- Whether the comparison is with a piece of the bags or the bank.
function Presentation.holds(result)
    for _, item in pairs(result and result.equipped or {}) do
        if item and item.held then
            return true
        end
    end
    return false
end

-- What an item takes the place of: one name, or two for two hands.
function Presentation.replaced(result)
    if result.comparisonMetric == "capacity" then
        local bag = result.bag
        local item = bag and bag.id and bag
        return item and item.name and Widgets.display(addon.GameNames.item(item.name))
            or Presentation.slotStatus(result, nil, item)
    end
    local names = {}
    for _, slot in ipairs(result.replacementSlots or {}) do
        local item = result.equipped and result.equipped[slot]
        names[#names + 1] = item and item.name and owned(item) or Presentation.slotStatus(result, slot, item)
    end
    return #names > 0 and table.concat(names, " + ") or L.upgradeUnknownSlot
end

-- The level of the item offered, or with `slot` of the one worn there. Without
-- a comparison, of the item alone.
function Presentation.itemLevel(result, item, slot)
    local level
    if result then
        local levels = result.itemLevels
        level = levels and (slot and levels.slots and levels.slots[slot] or not slot and levels.candidate)
    else
        level = item and item.itemLevel
    end
    if not finite(level) then
        return nil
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
