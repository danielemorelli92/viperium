local _, addon = ...
-- For the report of the tests: the reviewed necks and shoulders compared one by
-- one, with what came out of each. Debug builds only.
local Reader = addon.RewardEquipmentReader
local View = addon.RewardEquipmentView

local function unsure(comparison)
    return comparison.partial or comparison.deltaPartial or comparison.dataConfidence ~= "observed"
end

-- What came out of a candidate, in one word.
local function outcomeOf(service, slot, comparison, excluded, problem)
    if not comparison then
        return excluded and "excluded" or problem or "unknown"
    elseif comparison.slot ~= slot or comparison.comparisonMetric ~= "score" then
        return "other-slot"
    elseif not service:currentPersonalResult(comparison) then
        return "stale"
    elseif unsure(comparison) then
        return "partial"
    end
    return addon.Upgrade.isRecommendation(comparison) and "positive" or "not-positive"
end

-- Compares with what is worn the pieces that `candidatesOf` gives for a slot.
-- Each leaves a row in `trace`: { id, outcome, routes }.
local function slotComparison(core, candidatesOf, slot, invType, trace)
    if not core:verified() then
        return nil, "unavailable"
    elseif core.profiles.equipmentComparisonPending then
        return nil, "upgradeLoading"
    end
    local service, member = core.upgrades, core.roster.members[core.character]
    local candidates = candidatesOf(core)
    trace.slot = slot
    local loadout = member and service:loadoutOwned(member, nil, nil, trace)
    if not loadout or not loadout.context or not loadout.equipment then
        return nil, "upgradeNoEquipment"
    end
    local equipped = loadout.equipment[slot]
    trace.equipped = equipped == false and "empty" or type(equipped) == "table" and "equipped" or "unknown"
    local rows, scored, pending, incomplete = {}, {}, false, nil
    for _, candidate in ipairs(candidates) do
        local entry = { id = candidate.id }
        trace[#trace + 1] = entry
        local item, problem = service:resolve(candidate.id, true)
        if item and item.invType == invType and item.link and item.identity then
            local comparison, reason, measured = service:measure(item.link, loadout, false)
            local eligibility = measured and measured.eligibility
            local excluded = not comparison
                and eligibility
                and eligibility.state == "known"
                and eligibility.value == false
            entry.outcome = outcomeOf(service, slot, comparison, excluded, reason)
            if entry.outcome == "positive" then
                scored[item.link] = comparison
                local sources = candidate.sources or { candidate.readSource(core.platform) }
                entry.routes = #sources
                for _, source in ipairs(sources) do
                    rows[#rows + 1] =
                        { key = item.identity, item = item.link, name = item.name, source = source }
                end
            elseif
                entry.outcome == "stale"
                or entry.outcome == "partial"
                or not comparison and reason and not excluded and reason ~= "upgradeArmorMismatch"
            then
                incomplete = true
            end
        else
            entry.outcome = problem or "item-unread"
            pending = pending or problem == "upgradeLoading"
        end
    end
    local cache = addon.RewardEquipment.buildCache(rows, function(link)
        return scored[link]
    end, function(comparison)
        return service:currentPersonalResult(comparison)
    end)
    local result = addon.RewardEquipment.project(cache)
    result.cache, result.pending, result.incomplete = cache, pending, incomplete
    return result
end

function Reader.pilotNeck(core, trace)
    return slotComparison(core, Reader.neckCandidates, "NeckSlot", "INVTYPE_NECK", trace)
end

function Reader.pilotShoulder(core, trace)
    return slotComparison(core, Reader.shoulderCandidates, "ShoulderSlot", "INVTYPE_SHOULDER", trace)
end

local function candidateSummary(trace)
    local items = {}
    for _, entry in ipairs(trace) do
        items[#items + 1] = ("%d:%s:%s"):format(entry.id, entry.outcome, tostring(entry.routes or "-"))
    end
    return table.concat(items, ", ")
end

local function collectSlot(core, slot, read)
    local trace = {}
    local result, reason = read(core, trace)
    local state = reason
        or (result and result.pending and "loading")
        or (result and result.incomplete and "partial")
        or (result and "read")
        or "unknown"
    return ("Equip %s | slot=%s | profile=%s | state=%s | cache-variants=%s | offers=%s | to-verify=%s | %s"):format(
        slot,
        trace.equipped or "unknown",
        trace.profileState or "unknown",
        state,
        result and result.cache and tostring(#result.cache) or "-",
        result and tostring(#(result.slots[slot] or {})) or "-",
        result and tostring(#result.verify) or "-",
        candidateSummary(trace)
    )
end

function View.appendEquipmentChecks(core, lines)
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    lines[#lines + 1] = collectSlot(core, "ShoulderSlot", Reader.pilotShoulder)
    lines[#lines + 1] = collectSlot(core, "NeckSlot", Reader.pilotNeck)
end
