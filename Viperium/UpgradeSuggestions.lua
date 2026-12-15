local _, addon = ...
local Suggestions = {}
addon.UpgradeSuggestions = Suggestions
Suggestions.pilotSlots = {
    "HandsSlot", "BackSlot", "NeckSlot", "HeadSlot", "ShoulderSlot", "WristSlot", "ChestSlot", "WaistSlot", "LegsSlot", "FeetSlot",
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
    buildEvidenceUnverified = true, genericInputsInferredOrIncomplete = true,
    buildInferredOrIncomplete = true, simulation = true,
    modelNotCalibrated = true, genericFallback = true,
}

function Suggestions.manualEstimate(service, result, selection)
    if not selection or not result or result.manualSelection ~= selection
        or not result.simulation or result.buildStatus ~= "manual" or result.dataConfidence == "observed"
        or not result.partial or result.comparisonMetric ~= "score" or result.deltaPartial
        or not service:currentPersonalResult(result, selection)
        or not result.eligibility or result.eligibility.state ~= "known" or result.eligibility.value ~= true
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
        if not manualReasons[reason] then return false end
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
    local observedAt = snapshot and addon.isInteger(snapshot.observedAt, 1, 4294967295)
        and snapshot.observedAt or nil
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
                        if pilot and input == pilot.item.id and result and result.item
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
        local candidates, quests = reader.neckCandidates(core)
        return candidates, "INVTYPE_NECK", quests
    elseif slot == "HeadSlot" then
        return reader.headCandidates(core), "INVTYPE_HEAD"
    elseif slot == "ShoulderSlot" then
        local candidates, quests = reader.shoulderCandidates(core, true)
        return candidates, "INVTYPE_SHOULDER", quests
    end
    local id, invType, sources = reader.catalogueCandidate(slot)
    if id and #sources > 0 then
        return { { id = id, sources = sources } }, invType
    end
end

local notePriority = { upgradePilotNotEligible = 1, upgradePilotNoGain = 2, rewardComparisonIncomplete = 3 }

local function note(group, state)
    if state and (not group.state or notePriority[state] > notePriority[group.state]) then
        group.state = state
    end
end

local diagnosticReasons = {
    "setIdentityUnverified", "genericInputsInferredOrIncomplete", "buildInferredOrIncomplete",
    "buildEvidenceUnverified", "itemPartial", "statProjectionPartial", "enchantInclusionUnverified",
    "eligibilityNotVerified", "combinationPartial", "uniquePartial", "rangedPartial", "ratingPartial",
    "healingPowerPartial", "buildTransitionPartial", "setPartial", "effectPartial", "temporaryPartial",
    "armorConditional", "contributionMismatch", "deltaPartial", "observationAgeUnknown", "observationOld",
    "genericFallback", "modelNotCalibrated", "modelInferred", "simulation", "bagSearchPartial",
    "upgradeLoading", "upgradeNoEquipment", "upgradeIneligible", "upgradeEligibilityUnknown",
    "upgradeArmorMismatch", "upgradeNotComparable", "upgradeUnsupported", "upgradeInput",
    "equippedMissing", "wrongSlotOrMetric", "stale", "resolveMissing", "resolveMismatch", "other",
}
local allowedReason = {}
for _, key in ipairs(diagnosticReasons) do allowedReason[key] = true end

local function markReason(seen, key)
    if type(key) == "string" then
        local base = key:match("^[^:]+")
        seen[allowedReason[base] and base or "other"] = true
    end
end

local objectReasons = { "setIdentityUnverified", "statProjectionPartial", "enchantInclusionUnverified", "itemPartial" }
local objectReasonAllowed = {}
for _, key in ipairs(objectReasons) do objectReasonAllowed[key] = true end

local function markObjectReason(scoped, result, key)
    if type(key) ~= "string" then return end
    local base = key:match("^[^:]+")
    if not objectReasonAllowed[base] then return end
    local suffix = key:match("^[^:]+:([^:]+)$")
    local scope = "unattributed"
    if suffix == "candidate" and type(result.item) == "table" then
        scope = "candidate"
    elseif suffix and type(result.equipped) == "table" and type(result.equipped[suffix]) == "table" then
        for _, slot in ipairs(result.replace or {}) do
            if slot == suffix then scope = "equipped"; break end
        end
    end
    scoped[scope][base] = true
end

local function incrementReasons(counts, seen)
    for key in pairs(seen) do counts[key] = (counts[key] or 0) + 1 end
end

local function recordCandidate(group, key, outcome, result, problem, extra, attempted, reused)
    local d = group.diagnostic
    if not d or group.diagnosticSeen[key] then return end
    group.diagnosticSeen[key] = true
    d.total = d.total + 1
    d[outcome] = d[outcome] + 1
    if attempted then d.attempted = d.attempted + 1 end
    if reused then d.reused = d.reused + 1 end
    local seen = {}
    if result then
        d.evaluated = d.evaluated + 1
    else
        markReason(seen, problem)
        if attempted then
            d.noResult = d.noResult + 1
            incrementReasons(d.noResultReasons, seen)
            if not next(seen) then d.noResultReasonMissing = d.noResultReasonMissing + 1 end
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
        for scope, reasons in pairs(scoped) do incrementReasons(d.objectReasons[scope], reasons) end
    else
        d.evidenceMissing = d.evidenceMissing + 1
    end
    incrementReasons(d.reasons, seen)
end

local function diagnosticSlot(loadout, slot)
    local equipment = loadout and loadout.equipment
    local item = equipment and equipment[slot]
    return {
        equipped = item == false and "empty" or type(item) == "table" and "known"
            or "unknown",
        catalogue = "not_captured", total = 0, attempted = 0, reused = 0,
        evaluated = 0, discarded = 0, positive = 0, incomplete = 0,
        evidence = 0, evidenceMissing = 0, reasons = {},
        noResult = 0, notCompared = 0, noResultReasons = {}, noResultReasonMissing = 0,
        objectReasons = { candidate = {}, equipped = {}, unattributed = {} },
    }
end

local function diagnosticBuild(loadout)
    local context = loadout and loadout.context
    local status = context and context.buildStatus
    local inferred = "not_captured"
    if context and type(context.inferred) == "boolean" then inferred = tostring(context.inferred) end
    return {
        slots = {}, loadout = loadout and loadout.equipment and "present" or "missing",
        context = context and "present" or "missing",
        build = status == "committed" and "committed" or status ~= nil and "not_committed" or "not_captured",
        inferred = inferred,
        pendingEquippedLinks = loadout and loadout.pendingEquippedLinks,
        model = context and (context.modelKind == "generic" and "generic"
            or context.modelKind == "specific" and "specific") or nil,
    }
end

-- Resolve only the already-known private record key; never call Private:record here.
local function diagnosticRecord(core)
    local private, identity = core.private, core.identity
    if not private or not identity or identity.guid ~= core.character
        or not addon.isGUID(core.character) or not addon.isInteger(identity.region, 1, 100)
    then
        return nil
    end
    local records = private.settings and private.settings.privateCharacters
    local record = type(records) == "table" and records[("%d:%s"):format(identity.region, core.character)]
    return type(record) == "table" and record or nil
end

function Suggestions.diagnosticInventoryState(service, scan)
    if not scan or not scan.diagnosticInventoryBound then return "not_captured" end
    local core = service.core
    if scan.owner ~= core.character then return "changed" end
    local record = diagnosticRecord(core)
    if not record then return "not_captured" end
    if record ~= scan.diagnosticInventoryBound[1] or record ~= core.private.sessionRecord
        or scan.bags ~= record.bags or scan.bank ~= record.bank
    then
        return "changed"
    end
    return "current"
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
    if not result and candidate and candidate.eligibility and candidate.eligibility.state == "known"
        and candidate.eligibility.value == false
    then
        note(group, "upgradePilotNotEligible")
        recordCandidate(group, item.identity, "discarded", result, reason, nil, not reused, reused)
        return
    end
    local matching = result and result.slot == pilot.slot and result.comparisonMetric == "score"
    local current = matching and service:currentPersonalResult(result)
    if not matching or not current or result.dataConfidence ~= "observed"
        or result.partial or result.deltaPartial
    then
        note(group, "rewardComparisonIncomplete")
        local extra = result and (not matching and "wrongSlotOrMetric" or not current and "stale") or nil
        recordCandidate(group, item.identity, "incomplete", result, reason, extra, not reused, reused)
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
        rows[#rows + 1] = { key = item.identity, item = item.link, name = item.name, source = source }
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

function Suggestions.activePilotCurrent(service, scan, cachedProfile, profileProvided)
    local core = service.core
    if not scan or not scan.pilotEnabled then
        return false
    end
    local profile = cachedProfile
    if not profileProvided then profile = core.profiles:localProfile(core.character) end
    return scan.professions == (profile and profile.professions)
        and scan.recipes == (profile and profile.recipes)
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

function Suggestions.inventory(service, scan, clock, pilotEnabled, selection)
    local core = service.core
    local record = core.private:record()
    local bags, bank = record and record.bags, record and record.bank
    local level = core.roster.members[core.character].level
    local restart = not scan
        or scan.pilotEnabled ~= pilotEnabled
        or scan.selection ~= selection
        or (pilotEnabled and not Suggestions.activePilotCurrent(service, scan)
            and not core.profiles.equipmentComparisonPending)
        or scan.bags ~= bags
        or scan.bank ~= bank
        or scan.level ~= level
        or scan.loadout ~= service.loadoutRevision
        or scan.bagRevision ~= service.bagRevision
        or scan.itemObservation.stale
        or (scan.retry and clock >= scan.retry)
    if restart then
        -- A single, bounded set of comparable inventory/equipped IDs, not a
        -- general item event scan. Changes only retire work on the next read.
        local observed = { items = {}, rewardQuests = {} }
        local profile = pilotEnabled and core.profiles:localProfile(core.character) or nil
        local generation = not selection and addon.debugBuild and pilotEnabled and ((scan and scan.diagnosticGeneration or 0) + 1)
        local bound = type(generation) == "number" and type(record) == "table"
            and record == core.private.sessionRecord and record == diagnosticRecord(core)
            and setmetatable({ record }, { __mode = "v" }) or nil
        local worker = coroutine.create(function()
            local loadout = service:loadout(core.roster.members[core.character], nil, observed.items, nil, selection)
            local rows, measured = {}, {}
            local diagnostic = not selection and addon.debugBuild and pilotEnabled and diagnosticBuild(loadout)
            if diagnostic then
                rows.pilotDiagnostic = diagnostic
                for _, slot in ipairs(Suggestions.pilotSlots) do
                    diagnostic.slots[slot] = diagnosticSlot(loadout, slot)
                end
            end
            if loadout then
                rows.pending = loadout.pending
                local count = 0
                local function step()
                    if count == 12 then
                        count = 0
                        coroutine.yield()
                    end
                    count = count + 1
                end
                local pilots, byID = {}, {}
                if pilotEnabled and not selection and loadout.equipment and loadout.context
                    and loadout.context.buildStatus == "committed"
                    and not core.profiles.equipmentComparisonPending
                then
                    for _, slot in ipairs(Suggestions.pilotSlots) do
                        local candidates, invType, quests = catalogueCandidates(slot, core)
                        for id, available in pairs(quests or {}) do
                            observed.rewardQuests[id] = available
                        end
                        local d = diagnostic and diagnostic.slots[slot]
                        if d then d.catalogue = candidates and "present" or "absent" end
                        if candidates then
                            local group = { cache = {}, equipped = loadout.equipment[slot], diagnostic = d,
                                diagnosticSeen = d and {} or nil }
                            rows.pilot = rows.pilot or {}
                            rows.pilot[slot] = group
                            for _, candidate in ipairs(candidates) do
                                step()
                                observed.items[candidate.id] = true
                                local item, problem = service:resolve(candidate.id, true)
                                if item and item.invType == invType and item.link and item.identity then
                                    local pilot = {
                                        slot = slot, item = item, group = group, owned = {},
                                        sources = candidate.sources, readSource = candidate.readSource,
                                    }
                                    pilots[#pilots + 1], byID[item.id] = pilot, pilot
                                else
                                    note(group, "rewardComparisonIncomplete")
                                    if d then
                                        recordCandidate(group, "unresolved:" .. tostring(candidate.id), "incomplete", nil, problem,
                                            item and "resolveMismatch" or not problem and "resolveMissing" or nil)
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
            if diagnostic then
                for slot, group in pairs(rows.pilot or {}) do
                    diagnostic.slots[slot].state = group.state or "none"
                    group.diagnosticSeen, group.diagnostic = nil, nil
                end
            end
            return rows
        end)
        scan = {
            worker = worker,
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
    if scan.worker then
        service.budget = 8
        local ok, rows = coroutine.resume(scan.worker)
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
                scan.retry = rows.pending and clock + 8 or nil
            end
        end
    end
    return scan
end

function Suggestions.appendPilotDiagnostic(lines, diagnostic, presentation)
    local function value(v) return v == nil and "not_captured" or tostring(v) end
    local function reasonCounts(counts, keys, empty)
        local reasons = {}
        for _, key in ipairs(keys) do
            if counts and counts[key] then reasons[#reasons + 1] = key .. "=" .. counts[key] end
        end
        return #reasons > 0 and table.concat(reasons, ",") or empty
    end
    if diagnostic then
        lines[#lines + 1] = ("build=%s | loadout=%s | context=%s | inferred=%s | model=%s | pendingEquippedLinks=%s"):format(
            diagnostic.build, diagnostic.loadout, diagnostic.context, diagnostic.inferred,
            value(diagnostic.model), value(diagnostic.pendingEquippedLinks))
    end
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local d = diagnostic and diagnostic.slots[slot]
        local p = presentation and presentation[slot]
        if not d then
            lines[#lines + 1] = "PM " .. slot .. " | not_captured"
        else
            local counts = "total=not_captured | attempted=not_captured | evaluated=not_captured | discarded=not_captured | positive=not_captured | incomplete=not_captured"
            local evidence = "not_captured"
            local reasons = {}
            local attribution = "not_captured"
            if d.catalogue == "present" then
                counts = ("total=%d | attempted=%d | reused=%d | evaluated=%d | discarded=%d | positive=%d | incomplete=%d"):format(
                    d.total, d.attempted, d.reused, d.evaluated, d.discarded, d.positive, d.incomplete)
                evidence = d.evidence == 0 and "not_captured"
                    or ("%d/%d"):format(d.evidence, d.evidence + d.evidenceMissing)
                for _, key in ipairs(diagnosticReasons) do
                    if d.reasons[key] then reasons[#reasons + 1] = key .. "=" .. d.reasons[key] end
                end
                if d.objectReasons then
                    local empty = d.evidence > 0 and "none_recorded" or "not_captured"
                    local noResultEmpty = d.noResult == 0 and "not_applicable" or "not_captured"
                    attribution = ("resultPresent=%d | noResult=%d | notCompared=%d | noResultReasons=%s | noResultReasonMissing=%d | candidateReasons=%s | equippedReasons=%s | unattributedReasons=%s"):format(
                        d.evaluated, d.noResult, d.notCompared,
                        reasonCounts(d.noResultReasons, diagnosticReasons, noResultEmpty), d.noResultReasonMissing,
                        reasonCounts(d.objectReasons.candidate, objectReasons, empty),
                        reasonCounts(d.objectReasons.equipped, objectReasons, empty),
                        reasonCounts(d.objectReasons.unattributed, objectReasons, empty))
                end
            end
            lines[#lines + 1] = ("PM %s | equipped=%s | catalogue=%s | group=%s | currentUI=%s | options=%s | %s | evidence=%s | reasons=%s"):format(
                slot, d.equipped, d.catalogue,
                d.state or (d.catalogue == "absent" and "absent" or "not_captured"), p and p.current or "not_captured", value(p and p.options),
                counts, evidence, #reasons > 0 and table.concat(reasons, ",")
                    or d.evidence > 0 and "none_recorded" or "not_captured")
                .. " | " .. (attribution == "not_captured" and "objectEvidence=not_captured" or attribution)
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
    if not result or result.contractVersion ~= 1 or result.simulation or result.partial
        or result.dataConfidence ~= "observed" or not addon.Upgrade.isRecommendation(result)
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
                    local key = route.kind == "dungeon" and route.data.dungeon
                        and "dungeon:" .. route.data.dungeon or route.key
                    if route.kind then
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
        if type(offer.guid) == "string" and addon.Profile.id(offer.profession) and addon.Profile.id(offer.recipe) then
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
        table.sort(routes, function(a, b) return a.key < b.key end)
        if #routes > 0 then
            rows[#rows + 1] = { key = group.key, comparison = group.comparison, routes = routes }
        end
    end
    table.sort(rows, function(a, b) return a.key < b.key end)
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
    if not selection then return {} end
    local options = {}
    for _, row in ipairs(inventory and inventory.manualEstimates or {}) do
        if positive(service, row.comparison, selection) then
            local key = row.kind .. ":" .. tostring(row.input)
            if not options[key] or better(row, options[key]) then options[key] = row end
        end
    end
    return sorted(options)
end

function Suggestions.merge(inventory, activities, offers, gear, current, freshBuild)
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
                    local evidence = { state = row.kind == "bags" and "ready" or "unknown", observedAt = row.observedAt }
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
    local function activity(source, item, kind, sourcesOnly)
        if item and item.id then
            local result = item.comparisonResult
            local identity = result and result.item.identity
            local dungeonKey = kind == "dungeon" and pilotIDs[item.id]
                and type(source.dungeonKey) == "string" and type(identity) == "string" and source.dungeonKey
            -- Retain alternative dungeon actions until the view can match an
            -- exact route, including when a copy is already in the bags.
            local key = dungeonKey and (dungeonKey .. ":" .. identity) or nil
            acquisition({
                id = item.id,
                input = item.comparisonResult and item.comparisonResult.item.link or item.id,
                kind = kind,
                source = source,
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
        acquisition({
            id = row.item,
            input = row.comparison.item.link or row.item,
            kind = "artisan",
            offer = row,
            comparison = row.comparison,
        }, ownedIDs)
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
