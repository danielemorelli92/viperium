local _, addon = ...
-- A comparison in words: the gain, what it is a share of, the piece it takes
-- the place of. The numbers are the ones the engine has already made.
local L, Widgets = addon.L, addon.Widgets
local Presentation = {}
addon.ComparisonPresentation = Presentation

local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

--- A number the comparison has already computed, as the guild reads it: at
--- most `precision` decimals after a comma, none that says nothing, and the dot
--- of the thousands (1.234,5). With it its sign. The displayed zero is the
--- normal one, whatever small value the filters and the ranking see.
function Presentation.number(value, precision, signed)
    if not finite(value) then
        return L.comparisonUnknown
    end
    local magnitude = ("%." .. precision .. "f"):format(math.abs(value))
    if tonumber(magnitude) == 0 then
        return "0", 0
    end
    local whole, decimals = magnitude:match("^(%d+)%.?(%d*)$")
    decimals = decimals:gsub("0+$", "")
    local sign = value < 0 and -1 or 1
    return (sign < 0 and "-" or signed and "+" or "")
        .. addon.grouped(tonumber(whole))
        .. (decimals ~= "" and "," .. decimals or ""),
        sign
end

--- The change of a stat: +7, +0,5.
function Presentation.amount(value)
    return (Presentation.number(value, 2, true))
end

--- The points of a gain: +19, +8,7.
function Presentation.points(value)
    return (Presentation.number(value, 1, true))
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

function Presentation.gain(result)
    local raw, capacity = result.deltaRaw, result.comparisonMetric == "capacity"
    if not finite(raw) then
        return L.comparisonUpdating, nil
    end
    local formatted, sign = Presentation.number(raw, capacity and 0 or 1, true)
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
    -- Three figures are enough: a decimal more would not fit the big number.
    return Presentation.number(value, math.abs(value) >= 99.95 and 0 or 1, true) .. "%"
end

-- The points and the percentage of a gain, as text. `value` is a comparison, or
-- what a list keeps of one (`delta`, `percent`).
local function parts(value)
    local delta, percent = value.delta, value.percent
    if value.comparisonMetric then
        delta, percent = value.deltaRaw, value.gainPercent
    end
    return finite(delta) and L.comparisonPoints:format(Presentation.points(delta)) or nil,
        Presentation.percent(percent)
end

--- What a piece gains where there is room for one number: the percentage, or
--- the points of a piece that has none. Every page writes a gain this way.
function Presentation.brief(value)
    local points, share = parts(value)
    if value.comparisonMetric == "capacity" or value.comparisonMetric and not points then
        return (Presentation.gain(value))
    end
    return share or points
end

--- The same with both numbers: "+30,3% · +31,9 punti".
function Presentation.worth(value)
    local points, share = parts(value)
    if value.comparisonMetric == "capacity" or not points then
        return Presentation.brief(value)
    end
    return share and share .. " · " .. points or points
end

--- What the percentage is a share of; on a line of their own the points, and
--- the gain told as an amount of the stat the build values most ("+31,9 punti ·
--- come +3,4 Agilità").
function Presentation.gainMeaning(result)
    local caption = result.simulation and L.upgradeDetailForChosen or L.upgradeDetailForBuild
    local points, share = parts(result)
    if not share then
        return caption
    end
    if not result.simulation then
        caption = L.upgradeDetailOfGear
    end
    local stat = L.upgradeStats[result.equivalentStat]
    local amount, sign = Presentation.number(result.equivalentAmount, 1, true)
    if stat and sign and sign ~= 0 then
        points = points .. " · " .. L.upgradeDetailEquivalent:format(amount, stat)
    end
    return caption .. "\n" .. points
end

-- The value alone: whether some of its evidence is partial only decides the
-- order of the lists, and never becomes a label on screen.
function Presentation.summary(result)
    local capacity = result.comparisonMetric == "capacity"
    local gain, sign = Presentation.gain(result)
    local raw, baseline, candidate = values(result)
    local precision = capacity and 0 or 1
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
local function owned(item, column)
    local name = Widgets.display(addon.GameNames.item(item.name))
    local place = item.held and (column and L.equipmentHeldColumn or L.equipmentHeld)[item.held]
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

-- What an item takes the place of: one name, or two for two hands. In the
-- `column` of a list the place of one that is not worn goes on its own line.
function Presentation.replaced(result, column)
    if result.comparisonMetric == "capacity" then
        local bag = result.bag
        local item = bag and bag.id and bag
        return item and item.name and Widgets.display(addon.GameNames.item(item.name))
            or Presentation.slotStatus(result, nil, item)
    end
    local names = {}
    local slots = result.replacementSlots or {}
    for _, slot in ipairs(slots) do
        local item = result.equipped and result.equipped[slot]
        names[#names + 1] = item and item.name and owned(item, column and #slots == 1)
            or Presentation.slotStatus(result, slot, item)
    end
    return #names > 0 and table.concat(names, " + ") or L.upgradeUnknownSlot
end

--- Where a piece goes, as a sentence: the name `replaced` gives, or that nothing
--- is there.
function Presentation.instead(name, bag)
    if name == L.upgradeEmptySlot then
        return bag and L.equipmentNoBag or L.equipmentNothing
    end
    return L.equipmentInstead:format(name)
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
        Presentation.number(baseline, 1, false),
        (Presentation.number(candidate, 1, false))
    )
end
