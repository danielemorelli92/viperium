local _, addon = ...
-- Equipaggiamento, the suggestions: one pass of the scan. It reads the gear, the
-- catalogue slot by slot, the bags and the bank, and compares every piece, a few
-- milliseconds at a time (in the coroutine of UpgradeSuggestionsScan).
local Suggestions = addon.UpgradeSuggestions
local fits, positive, recordCandidate = Suggestions.fits, Suggestions.positive, Suggestions.recordCandidate

-- A pass is one table: what it is for (service, selection, pilotEnabled, level,
-- bags, bank, profile, sources), the loadouts it compares with (worn, copies, loadout),
-- what it has found (rows, pilots) and `observed`, how far it is: the page and
-- Diagnostica read it while the pass runs. A "pilot" is a piece of the catalogue
-- with the group of its slot, where its ways are listed.

-- Work per slice: a few milliseconds or 40 steps, the loadouts included.
local sliceSteps, sliceMilliseconds = 40, 4

-- The two places where a pass lets a frame go: `step` after a small piece of
-- work, `pause` after a longer one, for which only the time spent counts.
local function slices(platform, observed)
    local timer = platform.api.debugprofilestop
    local count, started = 0, platform:read(timer)
    local function late()
        local now = started and platform:read(timer)
        return now and now - started >= sliceMilliseconds
    end
    local function rest()
        coroutine.yield()
        count, started = 0, platform:read(timer)
    end
    local function step()
        count = count + 1
        observed.read = observed.read + 1
        if count >= sliceSteps or count % 4 == 0 and late() then
            rest()
        end
    end
    local function pause()
        if late() then
            rest()
        end
    end
    return step, pause
end

-- What is still to get is compared with the best owned pieces, what is in the
-- bags with the worn ones: it only has to go on.
local function readLoadouts(pass, member)
    local service, observed, selection = pass.service, pass.observed, pass.selection
    if selection then
        pass.worn = service:loadout(member, nil, observed.items, nil, selection)
        pass.loadout = service:withOwned(pass.worn, nil, selection)
    else
        pass.loadout, pass.worn = service:loadoutBoth(member, observed.items)
    end
    -- The copies in the bags and in the bank may go beside a worn one.
    pass.copies = pass.worn and addon.copy(pass.worn)
    if pass.copies then
        pass.copies.copies = true
    end
    observed.ratings = pass.loadout and pass.loadout.ratingRevision
end

-- The list the pass fills; the page shows it when the first pass takes long.
local function startRows(pass)
    local rows = {}
    pass.rows, pass.observed.live = rows, rows
    if not pass.selection and addon.debugBuild and pass.pilotEnabled then
        local diagnostic = Suggestions.diagnosticBuild(pass.loadout)
        for _, slot in ipairs(Suggestions.pilotSlots) do
            diagnostic.slots[slot] = Suggestions.diagnosticSlot(pass.worn, slot)
        end
        rows.pilotDiagnostic, pass.diagnostic = diagnostic, diagnostic
    end
end

local function groupFor(pass, slot)
    local rows = pass.rows
    rows.pilot = rows.pilot or {}
    local group = rows.pilot[slot]
    if not group then
        local diagnostic = pass.diagnostic and pass.diagnostic.slots[slot]
        if diagnostic then
            diagnostic.catalogue = "present"
        end
        group = {
            cache = {},
            equipped = pass.worn.equipment[slot],
            diagnostic = diagnostic,
            diagnosticSeen = diagnostic and {} or nil,
        }
        rows.pilot[slot] = group
    end
    return group
end

local notePriority = { upgradePilotNotEligible = 1, upgradePilotNoGain = 2, rewardComparisonIncomplete = 3 }

-- What the slot says when it has no gain to show.
local function note(group, state)
    -- At least one piece was compared and is no better.
    group.settled = group.settled or state == "upgradePilotNoGain" or nil
    if not group.state or notePriority[state] > notePriority[group.state] then
        group.state = state
    end
end

-- The weapon kinds trained are the character's: a build chosen by hand reads
-- them from the saved profile.
local function trainedSkills(pass)
    if not pass.selection then
        return pass.loadout.context.skills
    end
    local combat = pass.profile and pass.profile.combat
    return type(combat) == "table" and combat.skills or {}
end

-- A worn two-hander leaves no off hand to compare: the off-hand items wait for
-- a one-hand weapon in one of the builds.
local function handsCovered(loadout)
    for _, build in ipairs(Suggestions.buildsOf(loadout)) do
        local main = build.equipment and build.equipment.MainHandSlot
        if type(main) ~= "table" or main.invType ~= "INVTYPE_2HWEAPON" then
            return false
        end
    end
    return true
end

-- Whether a ring, a trinket or a one-hand weapon is no advice, because the
-- character wears it. One that only waits in the bags or in the bank stays when
-- a second copy could go beside it.
local function alreadyWorn(pass, item)
    local options = addon.Upgrade.slotOptions(item.invType) or {}
    if #options < 2 then
        return false
    end
    return addon.Upgrade.isWorn(item, pass.worn.equipment)
        or item.unique ~= false and addon.Upgrade.isWorn(item, pass.loadout.equipment)
end

-- One piece of the catalogue, read and put among the pilots of the pass.
local function readCandidate(pass, slot, invType, candidate)
    local rows, id = pass.rows, candidate.id
    if pass.listed[id] then
        return
    end
    local platform = pass.service.core.platform
    if not Suggestions.proficient(addon.DungeonCatalogue.itemFacts(platform, id), pass.skills) then
        -- A weapon kind the character has not trained.
        rows.untrained = (rows.untrained or 0) + 1
        return
    end
    pass.listed[id], pass.observed.items[id] = true, true
    local item, problem = pass.service:resolve(id, true)
    local required = item and item.minLevel
    if pass.knownLevels and type(required) == "number" then
        pass.knownLevels[id] = required
    end
    if type(required) == "number" and required > pass.level then
        -- Not wearable yet: neither listed nor counted as missing data.
        rows.aboveLevel = (rows.aboveLevel or 0) + 1
    elseif item and alreadyWorn(pass, item) then
        rows.alreadyWorn = (rows.alreadyWorn or 0) + 1
        note(groupFor(pass, slot), "upgradePilotNoGain")
    elseif item and item.link and item.identity and (item.invType == invType or fits(slot, item.invType)) then
        local pilot = {
            slot = slot,
            item = item,
            group = groupFor(pass, slot),
            owned = {},
            sources = candidate.sources,
            readSource = candidate.readSource,
        }
        pass.pilots[#pass.pilots + 1], pass.pilotByID[item.id] = pilot, pilot
    else
        local group = groupFor(pass, slot)
        local why = item and "resolveMismatch" or not problem and "resolveMissing" or nil
        note(group, "rewardComparisonIncomplete")
        recordCandidate(group, "unresolved:" .. tostring(id), "incomplete", nil, problem, why)
        rows.pending = rows.pending or problem == "upgradeLoading"
    end
end

-- The catalogue, slot by slot. A ring, trinket or one-hand weapon is in the
-- catalogue of each slot it fits; it is compared and listed once.
local function readCatalogue(pass)
    local core, observed, loadout = pass.service.core, pass.observed, pass.loadout
    observed.phase = "catalogue"
    pass.knownLevels = addon.RewardEquipmentReader.knownLevels(core)
    pass.skills, pass.listed = trainedSkills(pass), {}
    local covered = handsCovered(loadout)
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local candidates, invType, quests, beaten
        if not (covered and slot == "SecondaryHandSlot") then
            candidates, invType, quests, beaten =
                Suggestions.catalogueCandidates(slot, core, loadout, pass.step)
        end
        for id, available in pairs(quests or {}) do
            observed.rewardQuests[id] = available
        end
        local diagnostic = pass.diagnostic and pass.diagnostic.slots[slot]
        if diagnostic then
            diagnostic.catalogue = candidates and "present" or "absent"
        end
        if beaten and pass.worn.equipment[slot] then
            note(groupFor(pass, slot), "upgradePilotNoGain")
        end
        if candidates then
            groupFor(pass, slot)
            for _, candidate in ipairs(candidates) do
                pass.step()
                readCandidate(pass, slot, invType, candidate)
            end
        end
    end
end

-- The comparison of a copy with the worn pieces, made once for each link;
-- nothing when a copy like it in the same container has already given it.
local function compareCopy(pass, copy, pilot, destination)
    local sample = pass.compared[copy.input]
    local first = not sample
    if first then
        pass.step()
        pass.observed.items[copy.id] = true
        local result, reason = Suggestions.measure(pass.service, copy.input, pass.copies)
        sample = { comparison = result }
        pass.compared[copy.input] = sample
        if reason == "upgradeLoading" and not addon.Upgrade.isRecommendation(result) then
            destination.pending = true
        end
        -- An ID-only comparison may be reused, but does not identify the
        -- variant observed in this container.
        if
            pilot
            and copy.input == pilot.item.id
            and result
            and result.item
            and result.item.identity == pilot.item.identity
        then
            pilot.comparison = result
        end
    end
    local wanted = (first or pilot or pass.selection) and not sample[copy.kind]
    sample[copy.kind] = true
    return wanted and sample.comparison or nil
end

-- The copies in the bags or in the bank. A copy of a piece of the catalogue
-- waits for the comparison of its pilot; of the others the gains are listed.
local function compareCopies(pass, snapshot, kind, destination)
    local observedAt = snapshot
            and addon.isInteger(snapshot.observedAt, 1, 4294967295)
            and snapshot.observedAt
        or nil
    for _, container in pairs(snapshot and snapshot.containers or {}) do
        for _, entry in pairs(container.slots or {}) do
            if type(entry) == "table" and addon.Profile.id(entry.id) then
                local pilot = pass.pilotByID[entry.id]
                local copy = {
                    id = entry.id,
                    input = addon.Order.item(entry.link) == entry.id and entry.link or entry.id,
                    kind = kind,
                    observedAt = observedAt,
                    pilotObservation = pilot ~= nil,
                }
                local _, variant = addon.Order.item(copy.input)
                if pilot and variant == pilot.item.identity then
                    -- Keep the observation if the slot View cannot show this copy.
                    copy.catalogueCopy = true
                    pilot.owned[kind] = copy
                else
                    copy.comparison = compareCopy(pass, copy, pilot, destination)
                    if positive(pass.service, copy.comparison, pass.selection) then
                        destination[#destination + 1] = copy
                    end
                end
            end
        end
    end
end

local function compareOwned(pass)
    local rows = pass.rows
    local destination = rows
    if pass.selection then
        rows.manualEstimates = {}
        destination = rows.manualEstimates
    end
    pass.observed.phase = "bags"
    compareCopies(pass, pass.bags, "bags", destination)
    compareCopies(pass, pass.bank, "bank", destination)
    rows.pending = rows.pending or destination.pending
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

-- The same shape as the routes of RewardEquipment.buildCache.
local function verificationRoute(source)
    local why = type(source.effortReason) == "string" and source.effortReason ~= "" and source.effortReason
    local effort = why
            and (source.effort == "low" or source.effort == "moderate" or source.effort == "high")
            and source.effort
        or "unknown"
    return {
        key = source.key,
        kind = source.kind,
        state = (source.state == "ready" or source.state == "locked") and source.state or "unknown",
        effort = effort,
        effortReason = effort ~= "unknown" and why or nil,
        data = source,
    }
end

local function verificationEntry(group, item, result)
    local entry = {
        id = item.id,
        name = item.name,
        identity = item.identity,
        comparison = result,
        sources = {},
        routes = {},
        seen = {},
    }
    group.verificationOptions = group.verificationOptions or {}
    group.verificationIndex = group.verificationIndex or {}
    group.verificationOptions[#group.verificationOptions + 1] = entry
    group.verificationIndex[item.identity] = entry
    return entry
end

-- An incomplete comparison that points to a gain stays in the group of its slot
-- with its ways: true when there is at least one.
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
            entry = entry or verificationEntry(group, item, result)
            local key = source.kind .. ":" .. source.key
            if not entry.seen[key] then
                entry.seen[key] = true
                entry.sources[#entry.sources + 1] =
                    { kind = source.kind, name = source.name, dungeon = source.dungeon }
                entry.routes[#entry.routes + 1] = verificationRoute(source)
            end
        end
    end
    return entry ~= nil
end

-- Rings, trinkets and one-hand weapons fit more than one slot: the comparison
-- is made against every worn item the piece could replace.
local function wornKnown(pilot, loadout)
    for _, slot in ipairs(addon.Upgrade.slotOptions(pilot.item.invType) or { pilot.slot }) do
        if loadout.equipment[slot] ~= nil then
            return true
        end
    end
    return false
end

-- The comparison keeps the slot whose replacement gains most (the weaker ring
-- or trinket, the main or the off hand): the item is listed once, in the group
-- of that slot.
local function comparePilot(pass, pilot, loadout)
    local result, reason, candidate = pilot.comparison, nil, nil
    if not result then
        result, reason, candidate = Suggestions.measure(pass.service, pilot.item.link, loadout)
    end
    if result and result.slot ~= pilot.slot and fits(result.slot, pilot.item.invType) then
        pilot.slot, pilot.group = result.slot, groupFor(pass, result.slot)
    end
    return result, reason, candidate
end

local function notEligible(candidate)
    local eligibility = candidate and candidate.eligibility
    return eligibility and eligibility.state == "known" and eligibility.value == false
end

-- The worn piece itself and a lighter armor give no comparison, and neither is
-- missing data.
local function answeredWithout(reason)
    return reason == "upgradeArmorMismatch" or reason == "upgradeNotComparable"
end

-- The copies of the piece in the bags and in the bank, with its comparison.
local function listOwned(pilot, result, destination)
    for _, kind in ipairs({ "bags", "bank" }) do
        local copy = pilot.owned[kind]
        if copy then
            copy.comparison = result
            destination[#destination + 1] = copy
        end
    end
end

-- The ways to get the piece, with its comparison, in the group of its slot.
local function listRoutes(pass, pilot, result, owned)
    local service, selection, item = pass.service, pass.selection, pilot.item
    local rows, bank = {}, pilot.owned.bank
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
    if owned and pilot.owned.bags then
        add({ key = "bags", kind = "bags", state = "ready" })
    end
    if owned and bank then
        add({ key = "bank", kind = "bank", state = "unknown", observedAt = bank.observedAt })
    end
    local variants = addon.RewardEquipment.buildCache(rows, function()
        return result
    end, function(comparison)
        return service:currentPersonalResult(comparison, selection)
    end, selection and function(comparison)
        return positive(service, comparison, selection, true)
    end)
    local cache = pilot.group.cache
    for _, variant in ipairs(variants) do
        cache[#cache + 1] = variant
    end
end

-- A piece of the catalogue for the active build: listed when it is a gain, kept
-- to be verified when it may be one. True while its data is still to come.
local function scorePilot(pass, pilot, loadout)
    local rows, identity = pass.rows, pilot.item.identity
    if not wornKnown(pilot, loadout) then
        note(pilot.group, "rewardComparisonIncomplete")
        recordCandidate(pilot.group, identity, "incomplete", nil, nil, "equippedMissing")
        return
    end
    local reused = pilot.comparison ~= nil
    local result, reason, candidate = comparePilot(pass, pilot, loadout)
    local group = pilot.group
    local gain = addon.Upgrade.isRecommendation(result)
    local current = result and pass.service:currentPersonalResult(result)
    local function record(outcome, extra)
        recordCandidate(group, identity, outcome, result, reason, extra, not reused, reused)
    end
    if gain and current then
        listOwned(pilot, result, rows)
    end
    if not result and notEligible(candidate) then
        note(group, "upgradePilotNotEligible")
        record("discarded")
        return
    end
    local matching = result and result.slot == pilot.slot and result.comparisonMetric == "score"
    if
        not matching
        or not current
        or result.dataConfidence ~= "observed"
        or result.partial
        or result.deltaPartial
    then
        -- A piece that scores lower is an answer too.
        local settled = not result and answeredWithout(reason)
            or matching and current and result.delta <= 0 and not result.buildTransitionPartial
        note(group, settled and "upgradePilotNoGain" or "rewardComparisonIncomplete")
        record(
            "incomplete",
            result and (not matching and "wrongSlotOrMetric" or not current and "stale") or nil
        )
        if matching and current and retainVerification(group, pilot, result, reason, candidate) then
            rows.hasVerification = true
        end
        return reason == "upgradeLoading"
    end
    if not gain then
        note(group, "upgradePilotNoGain")
        record("discarded")
        return
    end
    record("positive")
    listRoutes(pass, pilot, result, true)
end

-- A piece of the catalogue for a build chosen by hand: the same pieces and ways
-- as for the active one, accepted as an estimate of that build.
local function scoreManualPilot(pass, pilot, loadout)
    if not wornKnown(pilot, loadout) then
        note(pilot.group, "rewardComparisonIncomplete")
        return
    end
    local service, selection = pass.service, pass.selection
    local result, reason, candidate = comparePilot(pass, pilot, loadout)
    if
        not result
        or result.slot ~= pilot.slot
        or result.comparisonMetric ~= "score"
        or not result.item
        or result.item.identity ~= pilot.item.identity
        or not positive(service, result, selection, true)
    then
        if notEligible(candidate) then
            note(pilot.group, "upgradePilotNotEligible")
        else
            local settled = result or answeredWithout(reason)
            note(pilot.group, settled and "upgradePilotNoGain" or "rewardComparisonIncomplete")
        end
        return reason == "upgradeLoading"
    end
    -- A copy already owned joins the list only as a complete estimate, as for
    -- the active build it does only as a confirmed gain.
    local complete = positive(service, result, selection)
    if complete then
        listOwned(pilot, result, pass.rows.manualEstimates)
    end
    listRoutes(pass, pilot, result, complete)
end

local function scorePilots(pass)
    local rows, score = pass.rows, pass.selection and scoreManualPilot or scorePilot
    pass.observed.phase = "score"
    for _, pilot in ipairs(pass.pilots) do
        pass.step()
        local pending = score(pass, pilot, next(pilot.owned) and pass.copies or pass.loadout)
        rows.pending = rows.pending or pending
    end
end

-- A source of a build chosen by hand is compared with the rules of the active
-- build and the memo of the scan.
local function measureSource(pass, input)
    local id = tonumber((addon.Order.item(input)))
    if id then
        pass.observed.items[id] = true
    end
    local result, reason = Suggestions.measure(pass.service, input, pass.loadout)
    if reason == "upgradeLoading" and not result then
        pass.rows.pending = true
    end
    return result, reason
end

local function questRewards(pass, destination)
    local activity, seen = pass.sources.activity, {}
    for _, quest in ipairs(activity and activity.rewardQuests or {}) do
        for _, kind in ipairs({ "reward", "choice" }) do
            for _, id in ipairs(quest.rewards and quest.rewards[kind] or {}) do
                pass.step()
                local key = tostring(quest.id) .. ":" .. tostring(id)
                if addon.Profile.id(id) and not seen[key] then
                    seen[key] = true
                    local result = measureSource(pass, id)
                    if
                        result
                        and result.item
                        and result.item.id == id
                        and positive(pass.service, result, pass.selection)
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
end

local function artisanOffers(pass, destination)
    local service, selection = pass.service, pass.selection
    local offers, waiting = service:offerRows(pass.step, true, {
        loadout = pass.loadout,
        measure = function(input)
            return measureSource(pass, input)
        end,
        accept = function(result)
            return result and positive(service, result, selection) or false
        end,
    })
    pass.rows.pending = pass.rows.pending or (waiting or 0) > 0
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
end

local function guildListings(pass, destination)
    local core = pass.service.core
    local roster = core.roster.members
    for _, listing in ipairs(pass.sources.gear or {}) do
        pass.step()
        local owner = roster[listing.owner]
        if listing.owner ~= core.character and owner and listing.variant then
            local result = measureSource(pass, listing.variant)
            if result and positive(pass.service, result, pass.selection) then
                destination[#destination + 1] = {
                    id = listing.id,
                    input = listing.variant,
                    kind = "guild",
                    member = owner.target or addon.L.none,
                    gearListing = listing,
                    comparison = result,
                }
            end
        end
    end
end

-- The other sources of the active build, for a build chosen by hand: quest
-- rewards of the journal, artisan offers and guild listings.
local function scoreSources(pass)
    local destination = {}
    pass.rows.manualAcquire = destination
    pass.observed.phase = "sources"
    questRewards(pass, destination)
    artisanOffers(pass, destination)
    guildListings(pass, destination)
end

-- The page shows a few options per slot: complete comparisons first, then the
-- estimates, each from the largest gain.
local function betterEstimate(a, b)
    local x, y = a.comparison, b.comparison
    if x.deltaPartial ~= y.deltaPartial then
        return not x.deltaPartial
    elseif x.delta ~= y.delta then
        return x.delta > y.delta
    end
    return a.key < b.key
end

local function closeGroups(pass)
    for slot, group in pairs(pass.rows.pilot or {}) do
        if pass.selection then
            table.sort(group.cache, betterEstimate)
        end
        if pass.diagnostic then
            pass.diagnostic.slots[slot].state = group.state or "none"
            group.diagnosticSeen, group.diagnostic = nil, nil
        end
        -- Retain the identity index for deduplicating the same incomplete
        -- comparison in the legacy inventory projection.
        for _, option in ipairs(group.verificationOptions or {}) do
            option.seen = nil
        end
    end
end

--- A whole pass, from the gear to the last comparison: its list.
function Suggestions.runPass(pass)
    local core, observed, selection = pass.service.core, pass.observed, pass.selection
    observed.phase = "loadout"
    pass.step, pass.pause = slices(core.platform, observed)
    local member = core.roster.members[core.character]
    readLoadouts(pass, member)
    startRows(pass)
    local rows, loadout = pass.rows, pass.loadout
    if loadout then
        local readable = loadout.equipment and loadout.context
        rows.pending = loadout.pending
        pass.pause()
        if readable and not selection then
            rows.equipment = pass.worn.equipment
            rows.worth = Suggestions.wornWorth(pass.worn)
            rows.roles = Suggestions.roleContexts(pass.service, member, pass.pause)
        end
        pass.pilots, pass.pilotByID, pass.compared = {}, {}, {}
        if
            readable
            and pass.pilotEnabled
            and loadout.context.buildStatus == (selection and "manual" or "committed")
            and not core.profiles.equipmentComparisonPending
        then
            readCatalogue(pass)
        end
        compareOwned(pass)
        scorePilots(pass)
        if readable and pass.pilotEnabled and selection then
            scoreSources(pass)
        end
    end
    observed.phase = "done"
    closeGroups(pass)
    return rows
end
