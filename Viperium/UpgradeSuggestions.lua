local _, addon = ...
local Suggestions = {}
addon.UpgradeSuggestions = Suggestions
Suggestions.pilotSlots = {
    "HandsSlot",
    "BackSlot",
    "NeckSlot",
    "HeadSlot",
    "ShoulderSlot",
    "WristSlot",
    "ChestSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
}

local priority = { bags = 1, bank = 2, guild = 3, quest = 4, dungeon = 5, artisan = 6 }

local function better(a, b)
    if (a.comparison.metric == "capacity") ~= (b.comparison.metric == "capacity") then
        return a.comparison.metric ~= "capacity"
    elseif a.comparison.delta ~= b.comparison.delta then
        return a.comparison.delta > b.comparison.delta
    elseif a.kind ~= b.kind then
        return priority[a.kind] < priority[b.kind]
    end
    if a.id ~= b.id then
        return a.id < b.id
    end
    if a.input ~= b.input then
        return tostring(a.input) < tostring(b.input)
    end
    return (a.dungeonKey or "") < (b.dungeonKey or "")
end

local manualReasons = {
    buildEvidenceUnverified = true,
    genericInputsInferredOrIncomplete = true,
    buildInferredOrIncomplete = true,
    simulation = true,
    modelNotCalibrated = true,
    genericFallback = true,
}

function Suggestions.manualEstimate(service, result, selection)
    if
        not selection
        or not result
        or result.manualSelection ~= selection
        or not result.simulation
        or result.buildStatus ~= "manual"
        or result.dataConfidence == "observed"
        or not result.partial
        or result.comparisonMetric ~= "score"
        or result.deltaPartial
        or not service:currentPersonalResult(result, selection)
        or not result.eligibility
        or result.eligibility.state ~= "known"
        or result.eligibility.value ~= true
        or type(result.unknownReasons) ~= "table"
    then
        return false
    end
    local kind, id = selection.key:match("^(%a+):(%w+)$")
    if result.modelId ~= id or result.modelKind ~= (kind == "model" and "specific" or "generic") then
        return false
    end
    local simulation = false
    for _, reason in ipairs(result.unknownReasons) do
        if not manualReasons[reason] then
            return false
        end
        simulation = simulation or reason == "simulation"
    end
    return simulation
end

local function positive(service, result, selection)
    if selection then
        return Suggestions.manualEstimate(service, result, selection) and result.delta > 0
    end
    return addon.Upgrade.isRecommendation(result)
end

local function forSnapshot(service, loadout, snapshot, kind, measured, rows, step, items, pilotByID)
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
                        local result, reason = service:measure(input, loadout)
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

local function catalogueCandidates(slot, core)
    local reader = addon.RewardEquipmentReader
    if slot == "NeckSlot" then
        local candidates, quests = reader.neckCandidates(core, true)
        return candidates, "INVTYPE_NECK", quests
    elseif slot == "HeadSlot" then
        return reader.headCandidates(core, true), "INVTYPE_HEAD"
    elseif slot == "ShoulderSlot" then
        local candidates, quests = reader.shoulderCandidates(core, true, true)
        return candidates, "INVTYPE_SHOULDER", quests
    end
    local id, invType, sources, candidates = reader.catalogueCandidate(slot, true)
    if candidates and #candidates > 0 then
        return candidates, invType
    end
    if id and #sources > 0 then
        return { { id = id, sources = sources } }, invType
    end
end

-- The roles a class can fill; the detail shows the gain for each.
local roleModes = {
    [1] = { "TANK", "physical" },
    [2] = { "TANK", "physical", "HEALER" },
    [5] = { "HEALER", "caster" },
    [7] = { "physical", "caster", "HEALER" },
    [11] = { "TANK", "physical", "caster", "HEALER" },
}

function Suggestions.roleContexts(service, member)
    local roles = {}
    for _, mode in ipairs(roleModes[member.classID] or {}) do
        local loadout = service:loadout(member, mode)
        if loadout and loadout.context then
            roles[#roles + 1] = { mode = mode, context = loadout.context }
        end
    end
    return #roles > 1 and roles or nil
end

local notePriority = { upgradePilotNotEligible = 1, upgradePilotNoGain = 2, rewardComparisonIncomplete = 3 }

local function note(group, state)
    if state and (not group.state or notePriority[state] > notePriority[group.state]) then
        group.state = state
    end
end

local diagnosticReasons = {
    "setIdentityUnverified",
    "genericInputsInferredOrIncomplete",
    "buildInferredOrIncomplete",
    "buildEvidenceUnverified",
    "itemPartial",
    "statProjectionPartial",
    "enchantInclusionUnverified",
    "eligibilityNotVerified",
    "combinationPartial",
    "uniquePartial",
    "rangedPartial",
    "ratingPartial",
    "healingPowerPartial",
    "buildTransitionPartial",
    "setPartial",
    "effectPartial",
    "temporaryPartial",
    "armorConditional",
    "contributionMismatch",
    "deltaPartial",
    "observationAgeUnknown",
    "observationOld",
    "genericFallback",
    "modelNotCalibrated",
    "modelInferred",
    "simulation",
    "bagSearchPartial",
    "upgradeLoading",
    "upgradeNoEquipment",
    "upgradeIneligible",
    "upgradeEligibilityUnknown",
    "upgradeArmorMismatch",
    "upgradeNotComparable",
    "upgradeUnsupported",
    "upgradeInput",
    "equippedMissing",
    "wrongSlotOrMetric",
    "stale",
    "resolveMissing",
    "resolveMismatch",
    "other",
}
local allowedReason = {}
for _, key in ipairs(diagnosticReasons) do
    allowedReason[key] = true
end

local function markReason(seen, key)
    if type(key) == "string" then
        local base = key:match("^[^:]+")
        seen[allowedReason[base] and base or "other"] = true
    end
end

local objectReasons =
    { "setIdentityUnverified", "statProjectionPartial", "enchantInclusionUnverified", "itemPartial" }
local objectReasonAllowed = {}
for _, key in ipairs(objectReasons) do
    objectReasonAllowed[key] = true
end

local function markObjectReason(scoped, result, key)
    if type(key) ~= "string" then
        return
    end
    local base = key:match("^[^:]+")
    if not objectReasonAllowed[base] then
        return
    end
    local suffix = key:match("^[^:]+:([^:]+)$")
    local scope = "unattributed"
    if suffix == "candidate" and type(result.item) == "table" then
        scope = "candidate"
    elseif suffix and type(result.equipped) == "table" and type(result.equipped[suffix]) == "table" then
        for _, slot in ipairs(result.replace or {}) do
            if slot == suffix then
                scope = "equipped"
                break
            end
        end
    end
    scoped[scope][base] = true
end

local function incrementReasons(counts, seen)
    for key in pairs(seen) do
        counts[key] = (counts[key] or 0) + 1
    end
end

-- Only detached observations already carried by a comparison; no item queries.
local enchantStates = {
    "explicit_zero",
    "missing",
    "conflict",
    "positive_diff_known",
    "positive_diff_unverified",
    "not_captured",
}
local function countEnchant(counts, item)
    local observation = type(item) == "table" and item.permanentEnchant
    local state = "not_captured"
    if type(observation) == "table" then
        if observation.state == "missing" or observation.state == "conflict" then
            state = observation.state
        elseif observation.state == "known" then
            if observation.value == 0 then
                state = "explicit_zero"
            elseif addon.isInteger(observation.value, 1, 4294967295) then
                local delta = item.enchantDelta
                state = type(delta) == "table" and delta.state == "known" and "positive_diff_known"
                    or "positive_diff_unverified"
            end
        end
    end
    counts[state] = (counts[state] or 0) + 1
end

local statProjectionStates =
    { "unknown_key", "alias_conflict", "unreadable", "unsupported_projection", "not_captured" }
local function countStatProjection(counts, item)
    if type(item) ~= "table" or not item.partialStats then
        return
    end
    local issues, found = item.statProjectionIssues, false
    if type(issues) == "table" then
        for _, kind in ipairs(statProjectionStates) do
            if kind ~= "not_captured" and issues[kind] == true then
                counts[kind], found = (counts[kind] or 0) + 1, true
            end
        end
    end
    if not found then
        counts.not_captured = (counts.not_captured or 0) + 1
    end
end

local function recordCandidate(group, key, outcome, result, problem, extra, attempted, reused)
    local d = group.diagnostic
    if not d or group.diagnosticSeen[key] then
        return
    end
    group.diagnosticSeen[key] = true
    d.total = d.total + 1
    d[outcome] = d[outcome] + 1
    if attempted then
        d.attempted = d.attempted + 1
    end
    if reused then
        d.reused = d.reused + 1
    end
    local seen = {}
    if result then
        d.evaluated = d.evaluated + 1
        countEnchant(d.enchantEvidence.candidate, result.item)
        countStatProjection(d.statProjectionEvidence.candidate, result.item)
        for _, slot in ipairs(result.replace or {}) do
            local equipped = result.equipped and result.equipped[slot]
            if type(equipped) == "table" then
                countEnchant(d.enchantEvidence.equipped, equipped)
            end
            countStatProjection(d.statProjectionEvidence.equipped, equipped)
        end
    else
        markReason(seen, problem)
        if attempted then
            d.noResult = d.noResult + 1
            incrementReasons(d.noResultReasons, seen)
            if not next(seen) then
                d.noResultReasonMissing = d.noResultReasonMissing + 1
            end
        else
            d.notCompared = d.notCompared + 1
        end
    end
    markReason(seen, extra)
    if result and type(result.unknownReasons) == "table" then
        d.evidence = d.evidence + 1
        local scoped = { candidate = {}, equipped = {}, unattributed = {} }
        for _, reason in ipairs(result.unknownReasons) do
            markReason(seen, reason)
            markObjectReason(scoped, result, reason)
        end
        for scope, reasons in pairs(scoped) do
            incrementReasons(d.objectReasons[scope], reasons)
        end
    else
        d.evidenceMissing = d.evidenceMissing + 1
    end
    incrementReasons(d.reasons, seen)
end

local function diagnosticSlot(loadout, slot)
    local equipment = loadout and loadout.equipment
    local item = equipment and equipment[slot]
    return {
        equipped = item == false and "empty" or type(item) == "table" and "known" or "unknown",
        catalogue = "not_captured",
        total = 0,
        attempted = 0,
        reused = 0,
        evaluated = 0,
        discarded = 0,
        positive = 0,
        incomplete = 0,
        evidence = 0,
        evidenceMissing = 0,
        reasons = {},
        noResult = 0,
        notCompared = 0,
        noResultReasons = {},
        noResultReasonMissing = 0,
        objectReasons = { candidate = {}, equipped = {}, unattributed = {} },
        enchantEvidence = { candidate = {}, equipped = {} },
        statProjectionEvidence = { candidate = {}, equipped = {} },
    }
end

local function diagnosticBuild(loadout)
    local context = loadout and loadout.context
    local status = context and context.buildStatus
    local inferred = "not_captured"
    if context and type(context.inferred) == "boolean" then
        inferred = tostring(context.inferred)
    end
    return {
        slots = {},
        loadout = loadout and loadout.equipment and "present" or "missing",
        context = context and "present" or "missing",
        build = status == "committed" and "committed" or status ~= nil and "not_committed" or "not_captured",
        inferred = inferred,
        pendingEquippedLinks = loadout and loadout.pendingEquippedLinks,
        model = context
                and (context.modelKind == "generic" and "generic" or context.modelKind == "specific" and "specific")
            or nil,
    }
end

-- Resolve only the already-known private record key; never call Private:record here.
local function diagnosticRecord(core)
    local private, identity = core.private, core.identity
    if
        not private
        or not identity
        or identity.guid ~= core.character
        or not addon.isGUID(core.character)
        or not addon.isInteger(identity.region, 1, 100)
    then
        return nil
    end
    local records = private.settings and private.settings.privateCharacters
    local record = type(records) == "table" and records[("%d:%s"):format(identity.region, core.character)]
    return type(record) == "table" and record or nil
end

function Suggestions.diagnosticInventoryState(service, scan)
    if not scan or not scan.diagnosticInventoryBound then
        return "not_captured"
    end
    local core = service.core
    if scan.owner ~= core.character then
        return "changed"
    end
    local record = diagnosticRecord(core)
    if not record then
        return "not_captured"
    end
    if
        record ~= scan.diagnosticInventoryBound[1]
        or record ~= core.private.sessionRecord
        or scan.bags ~= record.bags
        or scan.bank ~= record.bank
    then
        return "changed"
    end
    return "current"
end

local verificationKinds = { dungeon = true, quest = true, reputation = true, event = true }

local function retainVerification(group, pilot, result, reason, candidate)
    if
        not result
        or result.contractVersion ~= 1
        or result.simulation
        or not result.item
        or result.item.identity ~= pilot.item.identity
        or result.eligibility and result.eligibility.value == false
        or result.item.eligibility and result.item.eligibility.value == false
        or candidate and candidate.eligibility and candidate.eligibility.value == false
        or reason == "upgradeIneligible"
        or reason == "upgradeArmorMismatch"
        -- Only a likely gain is worth listing as an estimate: an incomplete
        -- comparison that already scores lower is never shown as an upgrade.
        or not (type(result.delta) == "number" and result.delta > 0)
        or result.buildTransitionPartial
        or result.armorConditional
    then
        return
    end
    -- A replaced item whose new link is still unread is not the worn item.
    for _, equipped in pairs(result.equipped or {}) do
        if equipped and equipped.pendingLink then
            return
        end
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

local function scorePilotCandidate(service, loadout, pilot, inventory)
    local group, item = pilot.group, pilot.item
    if group.equipped == nil then
        note(group, "rewardComparisonIncomplete")
        recordCandidate(group, item.identity, "incomplete", nil, nil, "equippedMissing")
        return
    end
    local result, reason, candidate = pilot.comparison
    local reused = result ~= nil
    if not result then
        result, reason, candidate = service:measure(item.link, loadout, false)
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
        note(group, "upgradePilotNotEligible")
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
        note(group, "rewardComparisonIncomplete")
        local extra = result and (not matching and "wrongSlotOrMetric" or not current and "stale") or nil
        recordCandidate(group, item.identity, "incomplete", result, reason, extra, not reused, reused)
        if matching and current and retainVerification(group, pilot, result, reason, candidate) then
            inventory.hasVerification = true
        end
        return reason == "upgradeLoading"
    end
    if not addon.Upgrade.isRecommendation(result) then
        note(group, "upgradePilotNoGain")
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

-- Scalar guard for rows already admitted by activePilotCurrent during projection.
-- No additional profile/roster read for each displayed verification row.
function Suggestions.pilotEpochCurrent(service, scan)
    local core = service.core
    return scan
        and scan.pilotEnabled
        and scan.owner == core.character
        and scan.build == core.profiles.buildSnapshot
        and scan.loadout == service.loadoutRevision
        and scan.revision == service.personalRevision
        and scan.bagRevision == service.bagRevision
        and not scan.itemObservation.stale
        and not scan.pilotSourcesStale
        and not core.profiles.buildTransition
        and not core.profiles.equipmentComparisonPending
end

function Suggestions.activePilotCurrent(service, scan, cachedProfile, profileProvided)
    local core = service.core
    if not scan or not scan.pilotEnabled then
        return false
    end
    local profile = cachedProfile
    if not profileProvided then
        profile = core.profiles:localProfile(core.character)
    end
    return scan.professions == (profile and profile.professions)
        and scan.recipes == (profile and profile.recipes)
        and Suggestions.pilotEpochCurrent(service, scan)
end

function Suggestions.inventory(service, scan, clock, pilotEnabled, selection)
    local core = service.core
    local record = core.private:record()
    local bags, bank = record and record.bags, record and record.bank
    local level = core.roster.members[core.character].level
    local restart = not scan
        or scan.pilotEnabled ~= pilotEnabled
        or scan.selection ~= selection
        or (pilotEnabled and not Suggestions.activePilotCurrent(service, scan) and not core.profiles.equipmentComparisonPending)
        or scan.bags ~= bags
        or scan.bank ~= bank
        or scan.level ~= level
        or scan.loadout ~= service.loadoutRevision
        or scan.bagRevision ~= service.bagRevision
        or scan.itemObservation.stale
    local retry = not restart and scan.retry and clock >= scan.retry
    local earlyRetryAt
    local early = not restart
        and not retry
        and scan.earlyProbeAt
        and clock >= scan.earlyProbeAt
        and Suggestions.activePilotCurrent(service, scan)
    if early then
        scan.earlyProbes = scan.earlyProbes - 1
        scan.earlyProbeAt = scan.earlyProbes > 0 and clock + 2 or nil
        local observed = scan.itemObservation
        local pending = observed.pendingReads
        -- Batch only a fully tracked group of unresolved catalogue base IDs.
        -- Equipped/variant/overflow cases keep the existing immediate retry.
        local batch = #pending > 1
            and observed.pendingCandidates
            and scan.calculationRevision == service.revision
        if batch then
            local count = 0
            for id in pairs(pending.waiting) do
                count = count + 1
                if count > #pending or not observed.pendingCandidates[id] or not pending.seen[id] then
                    batch = false
                    break
                end
            end
            if count ~= #pending then
                batch = false
            end
            for _, query in ipairs(pending) do
                local id, variant = addon.Order.item(query)
                if variant or not pending.waiting[id] then
                    batch = false
                end
            end
        end
        local ready = scan.silentReady or {}
        local remaining, progress = 0, false
        for _, query in ipairs(pending) do
            -- A marker schedules work, never substitutes for a canonical comparison.
            if ready[query] or service:resolve(query, false) then
                ready[query], progress = true, true
                if not batch then
                    earlyRetryAt = scan.retry
                    retry = true
                    break
                end
            else
                remaining = remaining + 1
            end
        end
        if batch and progress then
            scan.silentReady = ready
            if remaining == 0 then
                earlyRetryAt = scan.retry
                retry = true
            elseif not scan.silentExtraUsed and clock + 2 < scan.retry then
                -- At most one extra round, earned by real progress. The original
                -- fallback is never postponed and a never-ready group earns none.
                scan.silentExtraUsed = true
                scan.earlyProbes = scan.earlyProbes + 1
                scan.earlyProbeAt = clock + 2
            end
        end
    end
    local coalesceUntil, carriedObservation
    if
        restart
        and scan
        and pilotEnabled
        and not selection
        and scan.pilotEnabled
        and not scan.selection
        and (not scan.worker or scan.coalesceUntil)
        and scan.owner == core.character
        and scan.level == level
        and scan.bags == bags
        and scan.bank == bank
        and scan.loadout == service.loadoutRevision
        and scan.bagRevision == service.bagRevision
        and scan.build == core.profiles.buildSnapshot
        and not core.profiles.buildTransition
        and not core.profiles.equipmentComparisonPending
        and not scan.pilotSourcesStale
    then
        local arrival = scan.itemObservation.candidateArrival
        local candidates = scan.itemObservation.pendingCandidates
        local profile = core.profiles:localProfile(core.character)
        if
            arrival
            and arrival.before == (scan.revision or 0)
            and arrival.after == service.personalRevision
            and arrival.serviceBefore == scan.calculationRevision
            and arrival.serviceAfter == service.revision
            and scan.professions == (profile and profile.professions)
            and scan.recipes == (profile and profile.recipes)
            and candidates
            and next(candidates)
        then
            local deadline = scan.coalesceUntil or clock + 1
            if clock < deadline then
                coalesceUntil, carriedObservation = deadline, scan.itemObservation
            end
        end
    end
    if restart or retry then
        -- A single, bounded set of comparable inventory/equipped IDs, not a
        -- general item event scan. Changes only retire work on the next read.
        local observed = {
            items = carriedObservation and carriedObservation.items or {},
            rewardQuests = carriedObservation and carriedObservation.rewardQuests or {},
        }
        local bounded = pilotEnabled and not selection
        -- Keep event evidence also on the last automatic retry, without renewing probes.
        if bounded then
            observed.pendingReads =
                { seen = {}, waiting = carriedObservation and carriedObservation.pendingReads.waiting or {} }
            observed.pendingCandidates = carriedObservation and carriedObservation.pendingCandidates or {}
        end
        local fallbackSpent = bounded and not restart and (scan.fallbackSpent or earlyRetryAt == nil)
        local profile = pilotEnabled and core.profiles:localProfile(core.character) or nil
        local generation = not selection
            and addon.debugBuild
            and pilotEnabled
            and ((scan and scan.diagnosticGeneration or 0) + 1)
        local bound = type(generation) == "number"
                and type(record) == "table"
                and record == core.private.sessionRecord
                and record == diagnosticRecord(core)
                and setmetatable({ record }, { __mode = "v" })
            or nil
        local worker = coroutine.create(function()
            local loadout =
                service:loadout(core.roster.members[core.character], nil, observed.items, nil, selection)
            local rows, measured = {}, {}
            local diagnostic = not selection
                and addon.debugBuild
                and pilotEnabled
                and diagnosticBuild(loadout)
            if diagnostic then
                rows.pilotDiagnostic = diagnostic
                for _, slot in ipairs(Suggestions.pilotSlots) do
                    diagnostic.slots[slot] = diagnosticSlot(loadout, slot)
                end
            end
            if loadout then
                rows.pending = loadout.pending
                if not selection and loadout.equipment and loadout.context then
                    rows.equipment = loadout.equipment
                    rows.roles = Suggestions.roleContexts(service, core.roster.members[core.character])
                end
                local count = 0
                local function step()
                    if count == 12 then
                        count = 0
                        coroutine.yield()
                    end
                    count = count + 1
                end
                local pilots, byID = {}, {}
                if
                    pilotEnabled
                    and not selection
                    and loadout.equipment
                    and loadout.context
                    and loadout.context.buildStatus == "committed"
                    and not core.profiles.equipmentComparisonPending
                then
                    for _, slot in ipairs(Suggestions.pilotSlots) do
                        local candidates, invType, quests = catalogueCandidates(slot, core)
                        for id, available in pairs(quests or {}) do
                            observed.rewardQuests[id] = available
                        end
                        local d = diagnostic and diagnostic.slots[slot]
                        if d then
                            d.catalogue = candidates and "present" or "absent"
                        end
                        if candidates then
                            local group = {
                                cache = {},
                                equipped = loadout.equipment[slot],
                                diagnostic = d,
                                diagnosticSeen = d and {} or nil,
                            }
                            rows.pilot = rows.pilot or {}
                            rows.pilot[slot] = group
                            for _, candidate in ipairs(candidates) do
                                step()
                                local wasObserved = observed.items[candidate.id]
                                observed.items[candidate.id] = true
                                local item, problem = service:resolve(candidate.id, true)
                                if
                                    observed.pendingCandidates
                                    and not wasObserved
                                    and not loadout.pending
                                    and problem == "upgradeLoading"
                                    and observed.pendingReads.waiting[candidate.id]
                                then
                                    observed.pendingCandidates[candidate.id] = true
                                end
                                if item and item.invType == invType and item.link and item.identity then
                                    local pilot = {
                                        slot = slot,
                                        item = item,
                                        group = group,
                                        owned = {},
                                        sources = candidate.sources,
                                        readSource = candidate.readSource,
                                    }
                                    pilots[#pilots + 1], byID[item.id] = pilot, pilot
                                else
                                    note(group, "rewardComparisonIncomplete")
                                    if d then
                                        recordCandidate(
                                            group,
                                            "unresolved:" .. tostring(candidate.id),
                                            "incomplete",
                                            nil,
                                            problem,
                                            item and "resolveMismatch"
                                                or not problem and "resolveMissing"
                                                or nil
                                        )
                                    end
                                    rows.pending = rows.pending or problem == "upgradeLoading"
                                end
                            end
                        end
                    end
                end
                local destination = rows
                if selection then
                    rows.manualEstimates = {}
                    destination = rows.manualEstimates
                end
                forSnapshot(service, loadout, bags, "bags", measured, destination, step, observed.items, byID)
                forSnapshot(service, loadout, bank, "bank", measured, destination, step, observed.items, byID)
                rows.pending = rows.pending or destination.pending
                for _, pilot in ipairs(pilots) do
                    step()
                    local pending = scorePilotCandidate(service, loadout, pilot, rows)
                    rows.pending = rows.pending or pending
                end
            end
            for slot, group in pairs(rows.pilot or {}) do
                if diagnostic then
                    diagnostic.slots[slot].state = group.state or "none"
                    group.diagnosticSeen, group.diagnostic = nil, nil
                end
                -- Retain the identity index for deduplicating the same incomplete
                -- comparison in the legacy inventory projection.
                for _, option in ipairs(group.verificationOptions or {}) do
                    option.seen = nil
                end
            end
            return rows
        end)
        scan = {
            worker = worker,
            earlyRetryAt = earlyRetryAt,
            coalesceUntil = coalesceUntil,
            calculationRevision = service.revision,
            earlyWindow = bounded and restart,
            fallbackSpent = fallbackSpent,
            diagnosticGeneration = generation,
            diagnosticInventoryBound = bound,
            bags = bags,
            bank = bank,
            level = level,
            loadout = service.loadoutRevision,
            bagRevision = service.bagRevision,
            itemObservation = observed,
            owner = core.character,
            professions = profile and profile.professions,
            recipes = profile and profile.recipes,
            build = pilotEnabled and core.profiles.buildSnapshot or nil,
            revision = service.personalRevision,
            pilotEnabled = pilotEnabled,
            selection = selection,
        }
    end
    service.inventoryItemObservation = scan.itemObservation
    if scan.worker and (not scan.coalesceUntil or clock >= scan.coalesceUntil) then
        if scan.coalesceUntil then
            scan.coalesceUntil = nil
            local observed = scan.itemObservation
            observed.items, observed.rewardQuests, observed.pendingCandidates = {}, {}, {}
            observed.pendingReads.waiting = {}
        end
        service.budget = 8
        local previousPending = service.inventoryPendingReads
        service.inventoryPendingReads = scan.itemObservation.pendingReads
        local ok, rows = coroutine.resume(scan.worker)
        service.inventoryPendingReads = previousPending
        service.budget = nil
        if not ok then
            if addon.DebugLog then
                addon.DebugLog.capture(rows, true)
            end
            scan.worker, scan.rows, scan.retry = nil, {}, clock + 15
        elseif coroutine.status(scan.worker) == "dead" then
            scan.worker = nil
            -- A yielded job may finish after the active character, build, or
            -- personal revision has changed. Never publish that generation.
            if not scan.pilotEnabled or Suggestions.activePilotCurrent(service, scan) then
                scan.rows = rows
                scan.retry = rows.pending and not scan.fallbackSpent and (scan.earlyRetryAt or clock + 8)
                    or nil
                scan.earlyRetryAt = nil
                local pending = scan.itemObservation.pendingReads
                if scan.retry and scan.earlyWindow and pending and #pending > 0 then
                    scan.earlyProbes, scan.earlyProbeAt = 2, clock + 2
                elseif not rows.pending then
                    scan.itemObservation.pendingReads = nil
                end
                scan.earlyWindow = nil
            end
        end
    end
    return scan
end

function Suggestions.appendPilotDiagnostic(lines, diagnostic, presentation)
    local function value(v)
        return v == nil and "not_captured" or tostring(v)
    end
    local function reasonCounts(counts, keys, empty)
        local reasons = {}
        for _, key in ipairs(keys) do
            if counts and counts[key] then
                reasons[#reasons + 1] = key .. "=" .. counts[key]
            end
        end
        return #reasons > 0 and table.concat(reasons, ",") or empty
    end
    if diagnostic then
        lines[#lines + 1] = ("build=%s | loadout=%s | context=%s | inferred=%s | model=%s | pendingEquippedLinks=%s"):format(
            diagnostic.build,
            diagnostic.loadout,
            diagnostic.context,
            diagnostic.inferred,
            value(diagnostic.model),
            value(diagnostic.pendingEquippedLinks)
        )
    end
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local d = diagnostic and diagnostic.slots[slot]
        local p = presentation and presentation[slot]
        if not d then
            lines[#lines + 1] = "PM " .. slot .. " | not_captured"
        else
            local counts =
                "total=not_captured | attempted=not_captured | evaluated=not_captured | discarded=not_captured | positive=not_captured | incomplete=not_captured"
            local evidence = "not_captured"
            local reasons = {}
            local attribution, enchant = "not_captured", "not_captured"
            local projection = "not_captured"
            if d.catalogue == "present" then
                counts = ("total=%d | attempted=%d | reused=%d | evaluated=%d | discarded=%d | positive=%d | incomplete=%d"):format(
                    d.total,
                    d.attempted,
                    d.reused,
                    d.evaluated,
                    d.discarded,
                    d.positive,
                    d.incomplete
                )
                evidence = d.evidence == 0 and "not_captured"
                    or ("%d/%d"):format(d.evidence, d.evidence + d.evidenceMissing)
                for _, key in ipairs(diagnosticReasons) do
                    if d.reasons[key] then
                        reasons[#reasons + 1] = key .. "=" .. d.reasons[key]
                    end
                end
                if d.enchantEvidence and d.evaluated > 0 then
                    enchant = ("candidate[%s];equipped[%s]"):format(
                        reasonCounts(d.enchantEvidence.candidate, enchantStates, "not_captured"),
                        reasonCounts(d.enchantEvidence.equipped, enchantStates, "none_recorded")
                    )
                end
                if d.statProjectionEvidence and d.evaluated > 0 then
                    projection = ("candidate[%s];equipped[%s]"):format(
                        reasonCounts(
                            d.statProjectionEvidence.candidate,
                            statProjectionStates,
                            "none_recorded"
                        ),
                        reasonCounts(d.statProjectionEvidence.equipped, statProjectionStates, "none_recorded")
                    )
                end
                if d.objectReasons then
                    local empty = d.evidence > 0 and "none_recorded" or "not_captured"
                    local noResultEmpty = d.noResult == 0 and "not_applicable" or "not_captured"
                    attribution = ("resultPresent=%d | noResult=%d | notCompared=%d | noResultReasons=%s | noResultReasonMissing=%d | candidateReasons=%s | equippedReasons=%s | unattributedReasons=%s"):format(
                        d.evaluated,
                        d.noResult,
                        d.notCompared,
                        reasonCounts(d.noResultReasons, diagnosticReasons, noResultEmpty),
                        d.noResultReasonMissing,
                        reasonCounts(d.objectReasons.candidate, objectReasons, empty),
                        reasonCounts(d.objectReasons.equipped, objectReasons, empty),
                        reasonCounts(d.objectReasons.unattributed, objectReasons, empty)
                    )
                end
            end
            lines[#lines + 1] = ("PM %s | equipped=%s | catalogue=%s | group=%s | currentUI=%s | options=%s | %s | evidence=%s | reasons=%s"):format(
                slot,
                d.equipped,
                d.catalogue,
                d.state or (d.catalogue == "absent" and "absent" or "not_captured"),
                p and p.current or "not_captured",
                value(p and p.options),
                counts,
                evidence,
                #reasons > 0 and table.concat(reasons, ",")
                    or d.evidence > 0 and "none_recorded"
                    or "not_captured"
            ) .. " | " .. (attribution == "not_captured" and "objectEvidence=not_captured" or attribution) .. " | enchantEvidence=" .. enchant .. " | statProjectionEvidence=" .. projection
        end
    end
end

local function project(options, row, owned, key)
    if not addon.Upgrade.isRecommendation(row.comparison) or (owned and owned[row.id]) then
        return
    end
    key = key or row.id
    local existing = options[key]
    if not existing or better(row, existing) then
        options[key] = row
    end
end

local function sorted(options)
    local rows = {}
    for _, row in pairs(options) do
        rows[#rows + 1] = row
    end
    table.sort(rows, better)
    return rows
end

local function sourceGroup(groups, result, current)
    if
        not result
        or result.contractVersion ~= 1
        or result.simulation
        or result.partial
        or result.dataConfidence ~= "observed"
        or not addon.Upgrade.isRecommendation(result)
        or not current(result)
    then
        return
    end
    local item, slot, metric = result.item, result.slot, result.comparisonMetric
    local _, identity = addon.Order.item(item and item.identity)
    if not identity or type(slot) ~= "string" or (metric ~= "score" and metric ~= "capacity") then
        return
    end
    local key = ("%s/%s/%s"):format(identity, slot, metric)
    local group = groups[key]
    if not group then
        group = { key = key, comparison = result, routes = {} }
        groups[key] = group
    end
    return group
end

local function addRoute(group, kind, key, evidence, action)
    local route = group.routes[key]
    if not route then
        route = { key = key, kind = kind, state = "unknown", evidence = {} }
        group.routes[key] = route
    end
    if evidence then
        route.evidence[#route.evidence + 1] = evidence
        if #route.evidence == 1 then
            route.state = evidence.state
        elseif route.state ~= evidence.state then
            route.state = "unknown"
        end
    end
    route.action = route.action or action
end

local function catalogueRoutes(inventory, groups, current)
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local group = inventory and inventory.pilot and inventory.pilot[slot]
        for _, variant in ipairs(group and group.cache or {}) do
            local sources = sourceGroup(groups, variant.comparison, current)
            if sources then
                for _, route in ipairs(variant.sources) do
                    local key = route.kind == "dungeon"
                            and route.data.dungeon
                            and "dungeon:" .. route.data.dungeon
                        or route.key
                    if route.kind and route.kind ~= "craft" then
                        addRoute(sources, route.kind, key, route)
                    end
                end
            end
        end
    end
end

local function acquisitionRoute(entry)
    local kind, source = entry.kind, entry.source
    if kind == "quest" and addon.Profile.id(source.id) then
        return ("quest:%d:%d"):format(source.id, entry.id)
    elseif kind == "dungeon" and type(source.dungeonKey) == "string" and source.dungeonKey ~= "" then
        return "dungeon:" .. source.dungeonKey
    elseif kind == "guild" then
        local listing = entry.gearListing
        if type(listing.owner) == "string" and addon.Profile.id(listing.id) then
            return ("guild:%s/%d"):format(listing.owner, listing.id)
        end
    elseif kind == "artisan" then
        local offer = entry.offer
        if
            type(offer.guid) == "string"
            and addon.Profile.id(offer.profession)
            and addon.Profile.id(offer.recipe)
        then
            return ("artisan:%s/%d/%d/%d"):format(offer.guid, offer.profession, offer.recipe, entry.id)
        end
    end
end

local function orderedRoutes(groups)
    local rows = {}
    for _, group in pairs(groups) do
        local routes = {}
        for _, route in pairs(group.routes) do
            routes[#routes + 1] = route
        end
        table.sort(routes, function(a, b)
            return a.key < b.key
        end)
        if #routes > 0 then
            rows[#rows + 1] = { key = group.key, comparison = group.comparison, routes = routes }
        end
    end
    table.sort(rows, function(a, b)
        return a.key < b.key
    end)
    return rows
end

function Suggestions.projectSources(groups, kind)
    if not kind then
        return groups
    end
    local rows = {}
    for _, group in ipairs(groups) do
        local routes = {}
        for _, route in ipairs(group.routes) do
            if route.kind == kind then
                routes[#routes + 1] = route
            end
        end
        if #routes > 0 then
            rows[#rows + 1] = { key = group.key, comparison = group.comparison, routes = routes }
        end
    end
    return rows
end

function Suggestions.manualRows(service, inventory, selection)
    if not selection then
        return {}
    end
    local options = {}
    for _, row in ipairs(inventory and inventory.manualEstimates or {}) do
        if positive(service, row.comparison, selection) then
            local key = row.kind .. ":" .. tostring(row.input)
            if not options[key] or better(row, options[key]) then
                options[key] = row
            end
        end
    end
    return sorted(options)
end

function Suggestions.merge(inventory, activities, offers, gear, current, freshBuild, questCurrent)
    local owned, ownedIDs, acquire, groups = {}, {}, {}, {}
    if current then
        catalogueRoutes(inventory, groups, current)
    end
    for _, row in ipairs(inventory or {}) do
        local _, variant = addon.Order.item(row.input)
        local key = row.pilotObservation and ("%d/%s/%s"):format(row.id, row.kind, variant or "")
        project(owned, row, nil, key)
        if not row.catalogueCopy and addon.Upgrade.isRecommendation(row.comparison) then
            ownedIDs[row.id] = true
        end
        if current then
            if variant and variant == row.comparison.item.identity then
                local group = sourceGroup(groups, row.comparison, current)
                if group then
                    local evidence =
                        { state = row.kind == "bags" and "ready" or "unknown", observedAt = row.observedAt }
                    addRoute(group, row.kind, row.kind, evidence)
                end
            end
        end
    end
    local function acquisition(entry, ownedRows, key, sourcesOnly)
        local result = entry.comparisonResult or entry.comparison
        if freshBuild and not current(result) then
            return
        end
        if current then
            local route = acquisitionRoute(entry)
            local group = route and sourceGroup(groups, result, current)
            if group then
                addRoute(group, entry.kind, route, nil, entry)
            end
        end
        if not sourcesOnly then
            project(acquire, entry, ownedRows, key)
        end
    end
    local pilotIDs = {}
    for _, group in pairs(inventory and inventory.pilot or {}) do
        for _, variant in ipairs(group.cache) do
            if variant.comparison then
                pilotIDs[variant.comparison.item.id] = true
            end
        end
    end
    local function activity(source, item, kind, sourcesOnly, journalAlternative)
        if item and item.id then
            local result = item.comparisonResult
            local identity = result and result.item.identity
            local dungeonKey = kind == "dungeon"
                and pilotIDs[item.id]
                and type(source.dungeonKey) == "string"
                and type(identity) == "string"
                and source.dungeonKey
            -- Retain alternative dungeon actions until the view can match an
            -- exact route, including when a copy is already in the bags.
            local key = dungeonKey and (dungeonKey .. ":" .. identity) or nil
            acquisition({
                id = item.id,
                input = item.comparisonResult and item.comparisonResult.item.link or item.id,
                kind = kind,
                source = source,
                journalAlternative = journalAlternative,
                dungeonKey = dungeonKey or nil,
                comparisonResult = result,
                comparison = {
                    item = item,
                    slot = item.slot,
                    delta = item.delta,
                    partial = item.partial,
                    deltaPartial = item.deltaPartial,
                    metric = item.metric,
                    previous = item.previous,
                },
            }, not key and ownedIDs or nil, key, sourcesOnly)
        end
    end
    if activities then
        for _, row in ipairs(activities.quests) do
            activity(row, row.reward, "quest")

            if current and row.alternateReward and pilotIDs[row.alternateReward.id] then
                activity(row, row.alternateReward, "quest", true)
            end

            if current and questCurrent and row.positiveRewards and questCurrent(row) then
                for _, item in ipairs(row.positiveRewards) do
                    local result = item.comparisonResult
                    if
                        (not row.reward or item.id ~= row.reward.id)
                        and result
                        and current(result)
                        and addon.Upgrade.isRecommendation(result)
                    then
                        activity(row, item, "quest", false, true)
                    end
                end
            end
        end
        for _, row in ipairs(activities.dungeons) do
            for _, item in ipairs(row.loot and row.loot.upgrades or {}) do
                activity(row, item, "dungeon")
            end
            for _, item in ipairs(current and row.loot and row.loot.alternatives or {}) do
                if pilotIDs[item.id] then
                    activity(row, item, "dungeon", true)
                end
            end
        end
    end
    for _, row in ipairs(offers or {}) do
        local item = row.comparison and row.comparison.item
        if
            item
            and item.id == row.item
            and item.transferable == true
            and type(row.guid) == "string"
            and row.guid ~= ""
            and addon.Profile.id(row.profession)
            and addon.Profile.id(row.recipe)
        then
            acquisition({
                id = row.item,
                input = item.link or row.item,
                kind = "artisan",
                offer = row,
                comparison = row.comparison,
            }, ownedIDs)
        end
    end
    for _, row in ipairs(gear or {}) do
        if row.comparison then
            local listing = row.listing
            local option = {
                id = listing.id,
                input = listing.variant,
                kind = "guild",
                member = row.member,
                gearListing = listing,
                comparison = row.comparison,
            }
            acquisition(option, ownedIDs)
        end
    end
    return sorted(owned), sorted(acquire), current and orderedRoutes(groups) or nil
end
