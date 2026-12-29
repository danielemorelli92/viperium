local _, addon = ...
-- Equipaggiamento, the suggestions: what a pass did with each candidate and how
-- far the scan is, in English codes for the debug report. It only reads.
local Suggestions = addon.UpgradeSuggestions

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
    "upgradeItemUnreadable",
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

function Suggestions.recordCandidate(group, key, outcome, result, problem, extra, attempted, reused)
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

function Suggestions.diagnosticSlot(loadout, slot)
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

function Suggestions.diagnosticBuild(loadout)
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
function Suggestions.diagnosticRecord(core)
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
    local record = Suggestions.diagnosticRecord(core)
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

local function idList(set, limit)
    local ids = {}
    for id, flag in pairs(set or {}) do
        if flag and type(id) == "number" then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    local shown = {}
    for index = 1, math.min(#ids, limit) do
        shown[index] = tostring(ids[index])
    end
    return #ids, #shown > 0 and table.concat(shown, ",") .. (#ids > limit and ",..." or "") or "-"
end

--- One Diagnostica line in English codes for the Per me scan: the phase of
--- the pass, its number, the seconds since this pass and since the first
--- pass of the scan started, the steps read, the items it waits for and
--- those set aside (count and IDs), and whether the scan came from the
--- login preload. Times are measured to the last slice of the scan.
function Suggestions.scanDiagnostic(service, scan)
    if not scan then
        return "scan | state=none"
    end
    local clock = scan.clock
    local observed = scan.itemObservation or {}
    local waitingCount, waitingIDs = idList(observed.pendingReads and observed.pendingReads.waiting, 8)
    local asideCount, asideIDs = idList(service.unavailable, 8)
    local function seconds(since)
        return since and clock and ("%.1fs"):format(math.max(0, clock - since)) or "not_captured"
    end
    return ("scan | phase=%s | worker=%s | pass=%s | elapsed=%s | since_first=%s | read=%s | rows=%s | provisional=%s | waiting=%d:%s | set_aside=%d:%s | retry=%s | from_preload=%s"):format(
        scan.worker and tostring(observed.phase or "start") or "idle",
        scan.worker and "running" or "none",
        tostring(scan.passes or 0),
        seconds(scan.startedAt),
        seconds(scan.firstStartedAt),
        tostring(observed.read or 0),
        scan.rows and "present" or "missing",
        not scan.rows and (scan.provisional or observed.live) and "present" or "-",
        waitingCount,
        waitingIDs,
        asideCount,
        asideIDs,
        scan.retry and "due" or "none",
        tostring(scan.fromPreload == true)
    )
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
