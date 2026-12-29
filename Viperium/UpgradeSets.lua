local _, addon = ...
-- The sets a comparison touches, and the bonuses that start or stop with it.
local Upgrade = addon.Upgrade

local function membership(item)
    if item and item.setID ~= nil and addon.Profile.id(item.setID) and addon.Profile.id(item.id) then
        return item.setID, item.id
    end
end

local function unknownMembership(item)
    return item and (item.setIdentityUnknown or (item.setID ~= nil and not membership(item)))
end

local function missingMembership(item)
    return item and item.setState == "missing"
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

-- The worn pieces after the replacement.
local function exchanged(result, equipment)
    local after = {}
    for slot, item in pairs(equipment) do
        after[slot] = item
    end
    for slot in pairs(result.equipped) do
        after[slot] = false
    end
    after[result.slot] = result.item
    return after
end

-- What a replacement does to one set, from its pieces worn before and after.
-- `complete`: every slot is known. `comparable`: every piece that moves says its
-- set, and says the same one everywhere.
local function setRow(set, before, after, complete, comparable)
    local row = { id = set, before = count(before), after = count(after), complete = complete, bonuses = {} }
    -- What the bonuses are worth, by number of different pieces worn.
    local known = addon.ItemSetBonuses[set]
    -- Unchanged observed copies of the same pieces cancel even with unread
    -- retained slots. Equal counts of different pieces are not enough without
    -- known bonuses and a complete snapshot.
    local unchanged = comparable
        and (
            sameMembers(before, after, true)
            or (known and (sameMembers(before, after) or (complete and row.before == row.after)))
        )
    if unchanged then
        row.state = "unchanged"
    elseif not complete then
        row.state = "unknownCount"
    elseif not known then
        row.state = "unknownBonuses"
    else
        row.state = "modeled"
        for threshold, stats in pairs(known) do
            local was, now = row.before >= threshold, row.after >= threshold
            if was ~= now then
                row.bonuses[#row.bonuses + 1] =
                    { threshold = threshold, before = was, after = now, stats = stats }
            end
        end
        table.sort(row.bonuses, function(a, b)
            return a.threshold < b.threshold
        end)
    end
    return row
end

--- The sets a replacement touches: how many different pieces of each are worn
--- before and after it, and the bonuses that start or stop. What a bonus is
--- worth comes from ItemSetBonuses, by set ID. The second value says that a
--- count or a bonus is not known.
function Upgrade.setChanges(result, equipment)
    local touched, identityUnknown, changedMissing = {}, false, false
    local function touch(item)
        local set = item and addon.Profile.id(item.setID)
        if set then
            touched[set] = true
        end
        identityUnknown = identityUnknown or unknownMembership(item) or false
        changedMissing = changedMissing or missingMembership(item) or false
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
    local beforeSets, beforeComplete, beforeConflict, beforeIDs = snapshot(equipment)
    local afterSets, afterComplete, afterConflict, afterIDs = snapshot(exchanged(result, equipment))
    identityUnknown = identityUnknown or beforeConflict or afterConflict
    for id, set in pairs(beforeIDs) do
        if afterIDs[id] ~= nil and afterIDs[id] ~= set then
            identityUnknown = true
        end
    end
    local complete = beforeComplete and afterComplete and not identityUnknown
    local comparable = not identityUnknown and not changedMissing
    local rows, partial = {}, identityUnknown
    for set in pairs(touched) do
        local row = setRow(set, beforeSets[set] or {}, afterSets[set] or {}, complete, comparable)
        partial = partial or (row.state ~= "unchanged" and row.state ~= "modeled")
        rows[#rows + 1] = row
    end
    table.sort(rows, function(a, b)
        return a.id < b.id
    end)
    return rows, partial
end
