local _, addon = ...
-- Equipaggiamento, the suggestions: the comparison of what a pass has read (the
-- copies in bags and bank, the catalogue, the other sources of a chosen build).
local Suggestions = addon.UpgradeSuggestions
local fits, positive, recordCandidate = Suggestions.fits, Suggestions.positive, Suggestions.recordCandidate

function Suggestions.forSnapshot(service, loadout, snapshot, kind, measured, rows, step, items, pilotByID)
    local observedAt = snapshot
            and addon.isInteger(snapshot.observedAt, 1, 4294967295)
            and snapshot.observedAt
        or nil
    for _, container in pairs(snapshot and snapshot.containers or {}) do
        for _, entry in pairs(container.slots or {}) do
            if type(entry) == "table" and addon.Profile.id(entry.id) then
                local input = addon.Order.item(entry.link) == entry.id and entry.link or entry.id
                local _, variant = addon.Order.item(input)
                local pilot = pilotByID[entry.id]
                local exact = pilot ~= nil and variant == pilot.item.identity
                local comparison
                if not exact then
                    local sample = measured[input]
                    local first = not sample
                    if first then
                        step()
                        items[entry.id] = true
                        local result, reason = Suggestions.measure(service, input, loadout)
                        sample = { comparison = result }
                        measured[input] = sample
                        if reason == "upgradeLoading" and not addon.Upgrade.isRecommendation(result) then
                            rows.pending = true
                        end
                        -- An ID-only comparison may be reused, but does not
                        -- identify the variant observed in this container.
                        if
                            pilot
                            and input == pilot.item.id
                            and result
                            and result.item
                            and result.item.identity == pilot.item.identity
                        then
                            pilot.comparison = result
                        end
                    end
                    if (first or pilot or loadout.manualSelection) and not sample[kind] then
                        comparison = sample.comparison
                    end
                    sample[kind] = true
                end
                if exact or positive(service, comparison, loadout.manualSelection) then
                    local observation = {
                        id = entry.id,
                        input = input,
                        kind = kind,
                        observedAt = observedAt,
                        pilotObservation = pilot ~= nil,
                        catalogueCopy = exact or nil,
                        comparison = comparison,
                    }
                    if exact then
                        -- Keep the observation if the slot View cannot show this copy.
                        pilot.owned[kind] = observation
                    else
                        rows[#rows + 1] = observation
                    end
                end
            end
        end
    end
end

local notePriority = { upgradePilotNotEligible = 1, upgradePilotNoGain = 2, rewardComparisonIncomplete = 3 }

function Suggestions.note(group, state)
    -- At least one piece was compared and is no better.
    group.settled = group.settled or state == "upgradePilotNoGain" or nil
    if state and (not group.state or notePriority[state] > notePriority[group.state]) then
        group.state = state
    end
end

local verificationKinds = {
    dungeon = true,
    quest = true,
    reputation = true,
    event = true,
    recipe = true,
    vendor = true,
    world = true,
    pvp = true,
}

local function retainVerification(group, pilot, result, reason, candidate)
    if
        not Suggestions.likelyGain(result, reason, candidate)
        or result.simulation
        or result.item.identity ~= pilot.item.identity
    then
        return
    end
    local item = pilot.item
    local entry = group.verificationIndex and group.verificationIndex[item.identity]
    for _, source in ipairs(pilot.sources or {}) do
        -- Only already materialized catalogue routes. Never call readSource for an
        -- incomplete comparison, and do not infer availability from a route.
        if
            verificationKinds[source.kind]
            and type(source.key) == "string"
            and source.key ~= ""
            and type(source.name) == "string"
            and source.name ~= ""
        then
            if not entry then
                group.verificationOptions = group.verificationOptions or {}
                group.verificationIndex = group.verificationIndex or {}
                entry = {
                    id = item.id,
                    name = item.name,
                    identity = item.identity,
                    comparison = result,
                    sources = {},
                    routes = {},
                    seen = {},
                }
                group.verificationOptions[#group.verificationOptions + 1] = entry
                group.verificationIndex[item.identity] = entry
            end
            local key = source.kind .. ":" .. source.key
            if not entry.seen[key] then
                entry.seen[key] = true
                entry.sources[#entry.sources + 1] =
                    { kind = source.kind, name = source.name, dungeon = source.dungeon }
                -- The same route shape as RewardEquipment.buildCache.
                local why = type(source.effortReason) == "string"
                    and source.effortReason ~= ""
                    and source.effortReason
                local effort = why
                        and (source.effort == "low" or source.effort == "moderate" or source.effort == "high")
                        and source.effort
                    or "unknown"
                entry.routes[#entry.routes + 1] = {
                    key = source.key,
                    kind = source.kind,
                    state = (source.state == "ready" or source.state == "locked") and source.state
                        or "unknown",
                    effort = effort,
                    effortReason = effort ~= "unknown" and why or nil,
                    data = source,
                }
            end
        end
    end
    return entry ~= nil
end

function Suggestions.scorePilotCandidate(service, loadout, pilot, inventory)
    local group, item = pilot.group, pilot.item
    -- Rings, trinkets and one-hand weapons fit more than one slot: the
    -- comparison is made against every worn item it could replace.
    local known = false
    for _, slot in ipairs(addon.Upgrade.slotOptions(item.invType) or { pilot.slot }) do
        known = known or loadout.equipment[slot] ~= nil
    end
    if not known then
        Suggestions.note(group, "rewardComparisonIncomplete")
        recordCandidate(group, item.identity, "incomplete", nil, nil, "equippedMissing")
        return
    end
    local result, reason, candidate = pilot.comparison
    local reused = result ~= nil
    if not result then
        result, reason, candidate = Suggestions.measure(service, item.link, loadout, false)
    end
    -- The comparison keeps the slot whose replacement gains most (the weaker
    -- ring or trinket, the main or the off hand): the item is listed once,
    -- in the group of that slot.
    if result and result.slot ~= pilot.slot and pilot.groupFor and fits(result.slot, item.invType) then
        pilot.slot = result.slot
        pilot.group = pilot.groupFor(result.slot)
        group = pilot.group
    end
    if addon.Upgrade.isRecommendation(result) and service:currentPersonalResult(result) then
        for _, kind in ipairs({ "bags", "bank" }) do
            local observation = pilot.owned[kind]
            if observation then
                observation.comparison = result
                inventory[#inventory + 1] = observation
            end
        end
    end
    if
        not result
        and candidate
        and candidate.eligibility
        and candidate.eligibility.state == "known"
        and candidate.eligibility.value == false
    then
        Suggestions.note(group, "upgradePilotNotEligible")
        recordCandidate(group, item.identity, "discarded", result, reason, nil, not reused, reused)
        return
    end
    local matching = result and result.slot == pilot.slot and result.comparisonMetric == "score"
    local current = matching and service:currentPersonalResult(result)
    if
        not matching
        or not current
        or result.dataConfidence ~= "observed"
        or result.partial
        or result.deltaPartial
    then
        -- The worn piece itself, a lighter armor and a piece that scores lower
        -- are answers, not missing data.
        local settled = not result and (reason == "upgradeArmorMismatch" or reason == "upgradeNotComparable")
            or matching and current and result.delta <= 0 and not result.buildTransitionPartial
        Suggestions.note(group, settled and "upgradePilotNoGain" or "rewardComparisonIncomplete")
        local extra = result and (not matching and "wrongSlotOrMetric" or not current and "stale") or nil
        recordCandidate(group, item.identity, "incomplete", result, reason, extra, not reused, reused)
        if matching and current and retainVerification(group, pilot, result, reason, candidate) then
            inventory.hasVerification = true
        end
        return reason == "upgradeLoading"
    end
    if not addon.Upgrade.isRecommendation(result) then
        Suggestions.note(group, "upgradePilotNoGain")
        recordCandidate(group, item.identity, "discarded", result, reason, nil, not reused, reused)
        return
    end
    recordCandidate(group, item.identity, "positive", result, reason, nil, not reused, reused)

    local rows = {}
    local function add(source)
        if source.kind ~= "craft" then
            rows[#rows + 1] = { key = item.identity, item = item.link, name = item.name, source = source }
        end
    end
    for _, source in ipairs(pilot.sources or {}) do
        add(source)
    end
    local source = pilot.readSource and pilot.readSource(service.core.platform)
    if source then
        add(source)
    end
    if pilot.owned.bags then
        add({ key = "bags", kind = "bags", state = "ready" })
    end
    if pilot.owned.bank then
        add({ key = "bank", kind = "bank", state = "unknown", observedAt = pilot.owned.bank.observedAt })
    end
    local cache = addon.RewardEquipment.buildCache(rows, function()
        return result
    end, function(comparison)
        return service:currentPersonalResult(comparison)
    end)
    for _, variant in ipairs(cache) do
        group.cache[#group.cache + 1] = variant
    end
end

-- A catalogue candidate scored for a profile chosen by hand: the same pool
-- and routes as the automatic build, accepted as an estimate of that profile.
function Suggestions.scoreManualCandidate(service, loadout, pilot, inventory, selection)
    local group, item = pilot.group, pilot.item
    local known = false
    for _, slot in ipairs(addon.Upgrade.slotOptions(item.invType) or { pilot.slot }) do
        known = known or loadout.equipment[slot] ~= nil
    end
    if not known then
        Suggestions.note(group, "rewardComparisonIncomplete")
        return
    end
    local result, reason, candidate = pilot.comparison, nil, nil
    if not result then
        result, reason, candidate = Suggestions.measure(service, item.link, loadout)
    end
    if result and result.slot ~= pilot.slot and pilot.groupFor and fits(result.slot, item.invType) then
        pilot.slot = result.slot
        pilot.group = pilot.groupFor(result.slot)
        group = pilot.group
    end
    if
        not result
        or result.slot ~= pilot.slot
        or result.comparisonMetric ~= "score"
        or not result.item
        or result.item.identity ~= item.identity
        or not positive(service, result, selection, true)
    then
        local loading = reason == "upgradeLoading"
        local usable = candidate and candidate.eligibility
        if usable and usable.state == "known" and usable.value == false then
            Suggestions.note(group, "upgradePilotNotEligible")
        else
            -- Lighter armor and the worn item itself give no comparison, and
            -- neither is missing data.
            local settled = reason == "upgradeArmorMismatch" or reason == "upgradeNotComparable"
            Suggestions.note(
                group,
                (result or settled) and "upgradePilotNoGain" or "rewardComparisonIncomplete"
            )
        end
        return loading
    end
    local estimates = inventory.manualEstimates
    local rows = {}
    local function add(source)
        if source.kind ~= "craft" then
            rows[#rows + 1] = { key = item.identity, item = item.link, name = item.name, source = source }
        end
    end
    for _, source in ipairs(pilot.sources or {}) do
        add(source)
    end
    local source = pilot.readSource and pilot.readSource(service.core.platform)
    if source then
        add(source)
    end
    -- A copy already owned joins the list only as a complete estimate, as
    -- the automatic build lists it only as a confirmed gain.
    local complete = positive(service, result, selection)
    for _, kind in ipairs({ "bags", "bank" }) do
        local observation = pilot.owned[kind]
        if observation and complete then
            observation.comparison = result
            estimates[#estimates + 1] = observation
            add(
                kind == "bags" and { key = "bags", kind = "bags", state = "ready" }
                    or { key = "bank", kind = "bank", state = "unknown", observedAt = observation.observedAt }
            )
        end
    end
    local cache = addon.RewardEquipment.buildCache(rows, function()
        return result
    end, function(comparison)
        return service:currentPersonalResult(comparison, selection)
    end, function(comparison)
        return positive(service, comparison, selection, true)
    end)
    for _, variant in ipairs(cache) do
        group.cache[#group.cache + 1] = variant
    end
end

-- The page shows a few options per slot: complete comparisons first, then the
-- estimates, each from the largest gain.
function Suggestions.betterEstimate(a, b)
    local x, y = a.comparison, b.comparison
    if x.deltaPartial ~= y.deltaPartial then
        return not x.deltaPartial
    elseif x.delta ~= y.delta then
        return x.delta > y.delta
    end
    return a.key < b.key
end

-- Journal quest rewards, artisan offers and guild listings measured for the
-- profile chosen by hand, with the automatic build's rules and the scan's
-- memo: a positive estimate becomes an acquisition row of the list.
function Suggestions.scoreManualSources(service, loadout, selection, sources, rows, step, items)
    local core, pending = service.core, false
    local destination = rows.manualAcquire
    local function measure(input)
        local id = tonumber((addon.Order.item(input)))
        if id then
            items[id] = true
        end
        local result, reason = Suggestions.measure(service, input, loadout)
        if reason == "upgradeLoading" and not result then
            pending = true
        end
        return result, reason
    end
    local seen = {}
    for _, quest in ipairs(sources.activity and sources.activity.rewardQuests or {}) do
        for _, kind in ipairs({ "reward", "choice" }) do
            for _, id in ipairs(quest.rewards and quest.rewards[kind] or {}) do
                step()
                local key = tostring(quest.id) .. ":" .. tostring(id)
                if addon.Profile.id(id) and not seen[key] then
                    seen[key] = true
                    local result = measure(id)
                    if
                        result
                        and result.item
                        and result.item.id == id
                        and positive(service, result, selection)
                    then
                        destination[#destination + 1] = {
                            id = id,
                            input = result.item.link or id,
                            kind = "quest",
                            source = quest,
                            comparisonResult = result,
                            comparison = result,
                        }
                    end
                end
            end
        end
    end
    local offers, waiting = service:offerRows(step, true, {
        loadout = loadout,
        measure = function(input)
            return measure(input)
        end,
        accept = function(result)
            return result and positive(service, result, selection) or false
        end,
    })
    pending = pending or (waiting or 0) > 0
    for _, row in ipairs(offers or {}) do
        local item = row.comparison and row.comparison.item
        if
            item
            and item.id == row.item
            and type(row.guid) == "string"
            and row.guid ~= ""
            and addon.Profile.id(row.profession)
            and addon.Profile.id(row.recipe)
        then
            destination[#destination + 1] = {
                id = row.item,
                input = item.link or row.item,
                kind = "artisan",
                offer = row,
                comparison = row.comparison,
            }
        end
    end
    local roster = core.roster.members
    for _, listing in ipairs(sources.gear or {}) do
        step()
        local owner = roster[listing.owner]
        if listing.owner ~= core.character and owner and listing.variant then
            local result = measure(listing.variant)
            if result and positive(service, result, selection) then
                destination[#destination + 1] = {
                    id = listing.id,
                    input = listing.variant,
                    kind = "guild",
                    member = owner.target or owner.name or addon.L.none,
                    gearListing = listing,
                    comparison = result,
                }
            end
        end
    end
    return pending
end
