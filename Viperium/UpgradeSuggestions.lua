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
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

-- Item weapon subclass (Enum.ItemWeaponSubclass) to the skill line that
-- gates it; Miscellaneous (14) needs none. Fishing poles are not listed.
local weaponSkill = {
    [0] = 44,
    [1] = 172,
    [2] = 45,
    [3] = 46,
    [4] = 54,
    [5] = 160,
    [6] = 229,
    [7] = 43,
    [8] = 55,
    [10] = 136,
    [13] = 473,
    [15] = 173,
    [16] = 176,
    [18] = 226,
    [19] = 228,
}

-- Whether the character has trained the weapon kind of catalogue facts. When
-- no trained weapon skill has been read yet, the class filter of the
-- catalogue stands alone.
function Suggestions.proficient(facts, skills)
    if type(facts) ~= "table" or facts.class ~= 2 or facts.subclass == 14 then
        return true
    end
    if type(skills) ~= "table" or next(skills) == nil then
        return true
    end
    local skill = weaponSkill[facts.subclass]
    local row = skill and skills[skill]
    return type(row) == "table" and addon.isInteger(row.rank, 1, 65535) or false
end

-- Whether an item of this inventory type goes in the slot.
local function fits(slot, invType)
    for _, option in ipairs(addon.Upgrade.slotOptions(invType) or {}) do
        if option == slot then
            return true
        end
    end
    return false
end
Suggestions.fits = fits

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

-- Open points that the automatic build lists too (an enchant whose share of
-- the worn item is not verified): the estimate stays a "stima parziale".
local manualReasonPrefixes = { "enchantInclusionUnverified:" }

local function manualReason(reason)
    if manualReasons[reason] then
        return true
    end
    for _, prefix in ipairs(manualReasonPrefixes) do
        if type(reason) == "string" and reason:sub(1, #prefix) == prefix then
            return true
        end
    end
    return false
end

-- Whether the only open points of an estimate for a profile chosen by hand
-- are those of the simulation itself: nothing that arrives later completes it.
local function settledEstimate(result)
    for _, reason in ipairs(result.unknownReasons or {}) do
        if not manualReason(reason) then
            return false
        end
    end
    return true
end

-- A comparison made for the profile chosen by hand, admitted by the rules of
-- the automatic build: a complete delta always; with `estimates`, for the
-- catalogue and the expedition loot, also an incomplete one that points to a
-- gain (an enchanted worn item, an unscored Use or Equip effect), which the
-- list marks "stima parziale".
function Suggestions.manualEstimate(service, result, selection, estimates)
    if
        not selection
        or not result
        or result.manualSelection ~= selection
        or not result.simulation
        or result.buildStatus ~= "manual"
        or result.comparisonMetric ~= "score"
        or not result.item
        or result.deltaPartial and not (estimates and Suggestions.likelyGain(result))
        or not service:currentPersonalResult(result, selection)
        or not result.eligibility
        or result.eligibility.state ~= "known"
        or result.eligibility.value ~= true
    then
        return false
    end
    local kind, id = selection.key:match("^(%a+):(%w+)$")
    return result.modelId == id and result.modelKind == (kind == "model" and "specific" or "generic")
end

local function positive(service, result, selection, estimates)
    if selection then
        -- Bag capacity does not depend on the build: the same gate as the
        -- automatic build, for the comparison made for this profile.
        if result and result.comparisonMetric == "capacity" then
            return addon.Upgrade.isRecommendation(result) and service:currentPersonalResult(result, selection)
        end
        return Suggestions.manualEstimate(service, result, selection, estimates) and result.delta > 0
    end
    return addon.Upgrade.isRecommendation(result)
end
Suggestions.positive = positive

-- Work per slice of the Per me scan and the follow-up pass timing.
local sliceSteps, sliceMilliseconds = 40, 4
local followUpQuiet, followUpLatest = 0.6, 2
Suggestions.followUpLatest = followUpLatest
-- Further passes for requests that are never answered, and their spacing.
local retryLimit, retryDelay = 3, 8
-- Item data requests sent per slice.
local requestBatch, requestSpacing = 16, 0.25

-- service:measure through the scan's memo: a pass after item arrivals makes
-- again only the comparisons of items read for the first time or read again.
function Suggestions.measure(service, input, loadout, manual)
    local memo = service.inventoryMemo
    -- A comparison belongs to the profile it was made for, and to the
    -- client rating conversions it was valued with (a level-up retires it).
    local selection = loadout and loadout.manualSelection
    local key = tostring(input)
        .. (manual == false and "|auto" or "")
        .. (selection and "|" .. selection.key or "")
        .. (loadout and loadout.ratingRevision and "|r" .. loadout.ratingRevision or "")
        .. (loadout and loadout.heldKey and "|h" .. loadout.heldKey or "")
    local entry = memo and memo[key]
    if entry then
        local id = tonumber((addon.Order.item(input)))
        local reread = id and service.rereadAt and service.rereadAt[id]
        -- Bag capacity comparisons also depend on the bags worn.
        local bags = entry.bagRevision == (service.bagRevision or 0)
        -- A partial comparison stands until an item arrives or the bags
        -- change: either may complete it, so the next pass makes it again.
        local fresh = not entry.partial or entry.at == (service.arrivalRevision or 0) and bags
        if fresh and (not reread or reread <= entry.at) and (bags or not entry.capacity) then
            return entry.result, entry.reason, entry.candidate
        end
    end
    local measure = loadout and loadout.second and service.measureBoth or service.measure
    local result, reason, candidate = measure(service, input, loadout, manual)
    -- Only final answers are kept: a partial comparison may complete later.
    -- An estimate for a profile chosen by hand is partial by nature: it is
    -- final when its only open points are those of the simulation.
    local final = reason ~= "upgradeLoading"
        and not (result and (result.partial or result.deltaPartial or result.buildTransitionPartial))
    if selection and result and reason ~= "upgradeLoading" and not final then
        final = settledEstimate(result) and Suggestions.manualEstimate(service, result, selection)
    end
    -- A partial comparison is kept too, for the passes that start before
    -- any item arrives (a skill-up, a bag update): the same inputs give the
    -- same estimate. One made for a build in transition is never kept.
    local keep = final or reason ~= "upgradeLoading" and not (result and result.buildTransitionPartial)
    if memo and keep then
        memo[key] = {
            result = result,
            reason = reason,
            candidate = candidate,
            partial = not final or nil,
            at = service.arrivalRevision or 0,
            bagRevision = service.bagRevision or 0,
            capacity = (result and result.comparisonMetric == "capacity" or candidate and candidate.bagKind)
                    and true
                or nil,
        }
    end
    return result, reason, candidate
end

-- Whether an item the Per me scan waits on (or a changed read) arrived since
-- `scan` started: arrivals of other reads do not count (Service:itemChanged).
local function arrivalsSame(scan, service)
    return (scan.personalStart or 0) == (service.personalArrivals or 0)
end
Suggestions.arrivalsSame = arrivalsSame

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

-- Whether a piece may be suggested to a build: for armor the rule of the
-- comparison itself, so that what is looked for is what it accepts.
function Suggestions.wearable(facts, context, classID, level)
    if facts and facts.class == 4 and addon.Upgrade.isArmorSlot(facts) and facts.subclass then
        return (
            addon.Upgrade.recommendsArmor(
                { armor = true, invType = facts.invType, subclass = facts.subclass },
                context
            )
        )
    end
    return addon.DungeonLootModel.forClass(facts, classID, level)
end

-- The builds of the character the pieces are chosen for: a double
-- specialization has two.
local function buildsOf(loadout)
    local second = loadout.second and loadout.second.loadout
    return second and second.context and { loadout, second } or { loadout }
end

local function reviewedCandidates(slot, core, contexts)
    local reader = addon.RewardEquipmentReader
    if slot == "NeckSlot" then
        local candidates, quests = reader.neckCandidates(core, true)
        return candidates, "INVTYPE_NECK", quests
    elseif slot == "HeadSlot" then
        return reader.headCandidates(core, true, contexts), "INVTYPE_HEAD"
    elseif slot == "ShoulderSlot" then
        local candidates, quests = reader.shoulderCandidates(core, true, true, contexts)
        return candidates, "INVTYPE_SHOULDER", quests
    end
    local id, invType, sources, candidates = reader.catalogueCandidate(slot, true, core, contexts)
    if candidates and #candidates > 0 then
        return candidates, invType
    end
    if id and #sources > 0 then
        return { { id = id, sources = sources } }, invType
    end
end

-- The dungeon catalogue and the best of the other sources (WorldGear).
local function catalogueCandidates(slot, core, loadout, step)
    local builds, contexts = buildsOf(loadout), {}
    for index, build in ipairs(builds) do
        contexts[index] = build.context
    end
    local candidates, invType, quests = reviewedCandidates(slot, core, contexts)
    local byID, rows = {}, {}
    for _, candidate in ipairs(candidates or {}) do
        -- The reader may keep its own rows: the sources join a copy.
        local row = { id = candidate.id, readSource = candidate.readSource, sources = {} }
        for index, source in ipairs(candidate.sources or {}) do
            row.sources[index] = source
        end
        rows[#rows + 1], byID[row.id] = row, row
    end
    for _, build in ipairs(builds) do
        for _, found in ipairs(addon.WorldGear.candidates(core, slot, build, step)) do
            local known = byID[found.id]
            if not known then
                rows[#rows + 1], byID[found.id] = found, found
            else
                local have = {}
                for _, source in ipairs(known.sources) do
                    have[source.key] = true
                end
                for _, source in ipairs(found.sources) do
                    if not have[source.key] then
                        known.sources[#known.sources + 1] = source
                    end
                end
            end
        end
    end
    return #rows > 0 and rows or candidates, invType, quests
end

local pairedSlots = { "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot" }

--- What each worn ring and trinket adds by itself: a new one is compared with
--- the weaker of the two only, the stronger is judged by these.
function Suggestions.wornWorth(loadout)
    local worth = {}
    if not loadout.context.weights then
        return worth
    end
    for _, slot in ipairs(pairedSlots) do
        local item = loadout.equipment[slot]
        worth[slot] = item and addon.Upgrade.itemScore(item, slot, loadout.context) or nil
    end
    return worth
end

-- The roles a class can fill; the detail shows the gain for each.
local roleModes = {
    [1] = { "TANK", "physical" },
    [2] = { "TANK", "physical", "HEALER" },
    [5] = { "HEALER", "caster" },
    -- An Enhancement Shaman tanks dungeons (Rockbiter, Spirit Weapons).
    [7] = { "TANK", "physical", "caster", "HEALER" },
    [11] = { "TANK", "physical", "caster", "HEALER" },
}
Suggestions.roleModes = roleModes

-- `pause` lets a frame go between one role and the next.
function Suggestions.roleContexts(service, member, pause)
    local roles = {}
    for _, mode in ipairs(roleModes[member.classID] or {}) do
        if pause then
            pause()
        end
        local loadout = service:loadoutOwned(member, mode)
        if loadout and loadout.context then
            roles[#roles + 1] = { mode = mode, context = loadout.context, equipment = loadout.equipment }
        end
    end
    return #roles > 1 and roles or nil
end

local notePriority = { upgradePilotNotEligible = 1, upgradePilotNoGain = 2, rewardComparisonIncomplete = 3 }

local function note(group, state)
    -- At least one piece was compared and is no better.
    group.settled = group.settled or state == "upgradePilotNoGain" or nil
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

-- An incomplete comparison that still points to a gain: Per me and the loot of
-- an expedition list it as "stima parziale".
function Suggestions.likelyGain(result, reason, candidate)
    if
        not result
        or result.contractVersion ~= 1
        or not result.item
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
        return false
    end
    -- A replaced item whose new link is still unread is not the worn item.
    for _, equipped in pairs(result.equipped or {}) do
        if equipped and equipped.pendingLink then
            return false
        end
    end
    return true
end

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

local function scorePilotCandidate(service, loadout, pilot, inventory)
    local group, item = pilot.group, pilot.item
    -- Rings, trinkets and one-hand weapons fit more than one slot: the
    -- comparison is made against every worn item it could replace.
    local known = false
    for _, slot in ipairs(addon.Upgrade.slotOptions(item.invType) or { pilot.slot }) do
        known = known or loadout.equipment[slot] ~= nil
    end
    if not known then
        note(group, "rewardComparisonIncomplete")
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
        -- The worn piece itself, a lighter armor and a piece that scores lower
        -- are answers, not missing data.
        local settled = not result and (reason == "upgradeArmorMismatch" or reason == "upgradeNotComparable")
            or matching and current and result.delta <= 0 and not result.buildTransitionPartial
        note(group, settled and "upgradePilotNoGain" or "rewardComparisonIncomplete")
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

-- A catalogue candidate scored for a profile chosen by hand: the same pool
-- and routes as the automatic build, accepted as an estimate of that profile.
local function scoreManualCandidate(service, loadout, pilot, inventory, selection)
    local group, item = pilot.group, pilot.item
    local known = false
    for _, slot in ipairs(addon.Upgrade.slotOptions(item.invType) or { pilot.slot }) do
        known = known or loadout.equipment[slot] ~= nil
    end
    if not known then
        note(group, "rewardComparisonIncomplete")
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
            note(group, "upgradePilotNotEligible")
        else
            -- Lighter armor and the worn item itself give no comparison, and
            -- neither is missing data.
            local settled = reason == "upgradeArmorMismatch" or reason == "upgradeNotComparable"
            note(group, (result or settled) and "upgradePilotNoGain" or "rewardComparisonIncomplete")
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
local function betterEstimate(a, b)
    local x, y = a.comparison, b.comparison
    if x.deltaPartial ~= y.deltaPartial then
        return not x.deltaPartial
    elseif x.delta ~= y.delta then
        return x.delta > y.delta
    end
    return a.key < b.key
end

-- The data of the other sources a pass for a profile chosen by hand scores:
-- the last activity snapshot (its quests with item rewards), the guild
-- listings and the calculation revision the artisan offers follow.
-- A new activity snapshot is made at every rescan; only a change of its
-- quests with item rewards is new data for the pass.
local rewardKeys = setmetatable({}, { __mode = "k" })

local function rewardKey(activity)
    if type(activity) ~= "table" then
        return ""
    end
    local key = rewardKeys[activity]
    if not key then
        local parts = {}
        for _, quest in ipairs(activity.rewardQuests or {}) do
            local rewards = type(quest.rewards) == "table" and quest.rewards or {}
            parts[#parts + 1] = ("%s:%s/%s"):format(
                tostring(quest.id),
                table.concat(rewards.reward or {}, ","),
                table.concat(rewards.choice or {}, ",")
            )
        end
        key = table.concat(parts, ";")
        rewardKeys[activity] = key
    end
    return key
end

-- The artisans and the recipe tables of their saved profiles: a received
-- profile or a new artisan is new offer data. Item arrivals are not: the
-- follow-up passes of the scan already make those comparisons.
local function offerKey(core)
    local parts = {}
    for _, member in ipairs(core:visibleMembers() or {}) do
        if member.guid ~= core.character and core.crafting:isArtisan(member.guid) then
            local profile = core.profiles:memberProfile(member.guid)
            parts[#parts + 1] = member.guid .. "=" .. tostring(profile and profile.recipes)
        end
    end
    return table.concat(parts, ",")
end

local function manualSources(core)
    local gear, at = core.gearOffers, core.platform:serverTime()
    local activity = core.activities and core.activities.result or nil
    return {
        activity = activity,
        rewards = rewardKey(activity),
        gear = gear and gear.outbox and at and gear:list(at) or nil,
        offers = offerKey(core),
    }
end

local function manualSourcesSame(a, b)
    return a ~= nil and a.rewards == b.rewards and a.gear == b.gear and a.offers == b.offers
end

-- Journal quest rewards, artisan offers and guild listings measured for the
-- profile chosen by hand, with the automatic build's rules and the scan's
-- memo: a positive estimate becomes an acquisition row of the list.
local function scoreManualSources(service, loadout, selection, sources, rows, step, items)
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

-- What the crafted sources of the catalogue read from the saved professions
-- and recipes: which professions are learned or removed, and the recipes
-- with their outputs and reagents. Ranks are not part of it: a skill-up
-- saves new profession rows with the same gate. Keys are kept per table.
local gateKeys = setmetatable({}, { __mode = "k" })

local function professionGate(professions)
    if type(professions) ~= "table" then
        return ""
    end
    local key = gateKeys[professions]
    if not key then
        local parts = {}
        for _, row in ipairs(type(professions.values) == "table" and professions.values or {}) do
            if type(row) == "table" then
                parts[#parts + 1] = "p" .. tostring(row.id) .. ":" .. tostring(row.name)
            end
        end
        for id in pairs(type(professions.removed) == "table" and professions.removed or {}) do
            parts[#parts + 1] = "r" .. tostring(id)
        end
        table.sort(parts)
        key = table.concat(parts, ",")
        gateKeys[professions] = key
    end
    return key
end

local function recipeGate(recipes)
    if type(recipes) ~= "table" then
        return ""
    end
    local key = gateKeys[recipes]
    if not key then
        local parts = {}
        for profession, group in pairs(recipes) do
            parts[#parts + 1] = "g" .. tostring(profession)
            for id, row in
                pairs(type(group) == "table" and type(group.values) == "table" and group.values or {})
            do
                local output = type(row) == "table" and type(row.output) == "table" and row.output or nil
                local reagents = {}
                for _, slot in ipairs(output and type(output.materials) == "table" and output.materials or {}) do
                    local options = type(slot) == "table" and type(slot.options) == "table" and slot.options
                        or {}
                    local first = type(options[1]) == "table" and options[1] or {}
                    reagents[#reagents + 1] = ("%s*%s/%d%s"):format(
                        tostring(first.id),
                        tostring(slot.quantity),
                        #options,
                        first.currency and "c" or ""
                    )
                end
                parts[#parts + 1] = ("%s.%s=%s[%s]"):format(
                    tostring(profession),
                    tostring(id),
                    tostring(output and output.item),
                    table.concat(reagents, ";")
                )
            end
        end
        table.sort(parts)
        key = table.concat(parts, ",")
        gateKeys[recipes] = key
    end
    return key
end

-- Whether the scan still describes the saved professions and recipes. New
-- tables with the same gate (a profession or weapon skill-up) are adopted,
-- so the scan, its memo and its list stay current.
local function professionsCurrent(scan, profile)
    local professions, recipes = profile and profile.professions, profile and profile.recipes
    if scan.professions == professions and scan.recipes == recipes then
        return true
    end
    if
        professionGate(scan.professions) ~= professionGate(professions)
        or recipeGate(scan.recipes) ~= recipeGate(recipes)
    then
        return false
    end
    scan.professions, scan.recipes = professions, recipes
    return true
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
    return professionsCurrent(scan, profile) and Suggestions.pilotEpochCurrent(service, scan)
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
        -- The rating conversions the pass valued ratings with (automatic
        -- build or a build chosen by hand) are no longer the client's.
        or (
            scan.itemObservation.ratings ~= nil
            and scan.itemObservation.ratings ~= (service.ratingRevision or 0)
        )
    -- While a worn piece is read again, a pass would compare against the old
    -- gear or none: the scan keeps its list, which the page shows as
    -- updating, and starts again once the new gear is read.
    if
        restart
        and scan
        and scan.rows
        and core.profiles.equipmentComparisonPending
        and scan.owner == core.character
        and scan.selection == selection
        and scan.pilotEnabled == pilotEnabled
    then
        scan.worker = nil
        service.inventoryItemObservation = scan.itemObservation
        return scan
    end
    -- Item arrivals never restart the scan. Once a pass is over, the items it
    -- was waiting for that have arrived since are read in a follow-up pass:
    -- it reuses every comparison already made, keeps the published list on
    -- screen and replaces it when done. Arrivals are coalesced: the pass
    -- starts when they pause, or after two seconds of steady arrivals.
    local refresh, reread = false, false
    if not restart and (service.rereadRevision or 0) > (scan.arrivalStart or 0) then
        -- An item this pass read has changed since: compare everything again
        -- (it may be worn), without waiting for the pass to end.
        local used = scan.itemObservation.items
        for id, at in pairs(service.rereadAt or {}) do
            if at > scan.arrivalStart and used[id] then
                reread = true
                break
            end
        end
        refresh = reread
    end
    if not refresh and not restart and not scan.worker and scan.rows and scan.rows.pending then
        if not arrivalsSame(scan, service) then
            local quiet = clock - (service.lastPersonalArrivalAt or clock) >= followUpQuiet
            refresh = quiet or clock - (scan.finishedAt or clock) >= followUpLatest
        elseif scan.retry and clock >= scan.retry then
            -- Requests the client never answered (or the per-pass request
            -- budget left unsent) get a bounded number of further passes.
            refresh = true
        end
    end
    if not refresh and not restart and selection and not scan.worker and scan.rows then
        -- New activity, offer or guild data: a follow-up pass scores them,
        -- with every comparison already made reused.
        refresh = not manualSourcesSame(scan.sources, manualSources(core))
    end
    if restart or refresh then
        -- A single, bounded set of comparable inventory/equipped IDs, not a
        -- general item event scan.
        -- `live` is the list the running pass is filling and `phase`/`read`
        -- its progress: the page shows the live list when the first pass
        -- takes long, Diagnostica the phase and what the pass waits for.
        local observed = {
            items = {},
            rewardQuests = {},
            pendingReads = { seen = {}, waiting = {} },
            phase = "start",
            read = 0,
        }
        local previous = scan
        -- Comparisons made for the same character, build, gear and bags are
        -- reused by the next pass; an item read again since is compared again.
        local sameInputs = previous
            and not reread
            and previous.memo
            and previous.owner == core.character
            and previous.selection == selection
            and previous.level == level
            and previous.loadout == service.loadoutRevision
            and previous.revision == service.personalRevision
            and previous.build == (pilotEnabled and core.profiles.buildSnapshot or nil)
            and (
                previous.itemObservation.ratings == nil
                or previous.itemObservation.ratings == (service.ratingRevision or 0)
            )
        local memo = sameInputs and previous.memo or {}
        local memoRevision = service.arrivalRevision or 0
        local retries = refresh and arrivalsSame(previous, service) and (previous.retries or 0) + 1 or 0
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
        local sources = selection and manualSources(core) or nil
        local worker = coroutine.create(function()
            observed.phase = "loadout"
            -- Bounded work per slice: a few milliseconds or 40 steps, the
            -- loadouts included.
            local platform = core.platform
            local timer = platform.api.debugprofilestop
            local count, started = 0, platform:read(timer)
            local member = core.roster.members[core.character]
            -- What is still to get is compared with the best owned pieces,
            -- what is in the bags with the worn ones: it only has to go on.
            local loadout, worn
            if selection then
                worn = service:loadout(member, nil, observed.items, nil, selection)
                loadout = service:withOwned(worn, nil, selection)
            else
                loadout, worn = service:loadoutBoth(member, observed.items)
            end
            observed.ratings = loadout and loadout.ratingRevision
            local rows, measured = {}, {}
            observed.live = rows
            local diagnostic = not selection
                and addon.debugBuild
                and pilotEnabled
                and diagnosticBuild(loadout)
            if diagnostic then
                rows.pilotDiagnostic = diagnostic
                for _, slot in ipairs(Suggestions.pilotSlots) do
                    diagnostic.slots[slot] = diagnosticSlot(worn, slot)
                end
            end
            if loadout then
                rows.pending = loadout.pending
                local function step()
                    count = count + 1
                    observed.read = observed.read + 1
                    local spent = started and count % 4 == 0 and platform:read(timer)
                    if count >= sliceSteps or (spent and spent - started >= sliceMilliseconds) then
                        coroutine.yield()
                        count, started = 0, platform:read(timer)
                    end
                end
                -- After a longer piece of work: only the time spent counts.
                local function pause()
                    local spent = started and platform:read(timer)
                    if spent and spent - started >= sliceMilliseconds then
                        coroutine.yield()
                        count, started = 0, platform:read(timer)
                    end
                end
                pause()
                if not selection and loadout.equipment and loadout.context then
                    rows.equipment = worn.equipment
                    rows.worth = Suggestions.wornWorth(worn)
                    rows.roles = Suggestions.roleContexts(service, member, pause)
                end
                local pilots, byID = {}, {}
                -- A profile chosen by hand scores the same catalogue as the
                -- automatic build, weapons included.
                if
                    pilotEnabled
                    and loadout.equipment
                    and loadout.context
                    and loadout.context.buildStatus == (selection and "manual" or "committed")
                    and not core.profiles.equipmentComparisonPending
                then
                    observed.phase = "catalogue"
                    local knownLevels = addon.RewardEquipmentReader.knownLevels(core)
                    -- The weapon kinds trained are the character's: a profile
                    -- chosen by hand reads them from the saved profile too.
                    local skills = loadout.context.skills
                    if selection then
                        local combat = profile and profile.combat
                        skills = type(combat) == "table" and combat.skills or {}
                    end
                    local catalogue = addon.DungeonCatalogue
                    local function groupFor(slot)
                        rows.pilot = rows.pilot or {}
                        local group = rows.pilot[slot]
                        if not group then
                            local d = diagnostic and diagnostic.slots[slot]
                            if d then
                                d.catalogue = "present"
                            end
                            group = {
                                cache = {},
                                equipped = worn.equipment[slot],
                                diagnostic = d,
                                diagnosticSeen = d and {} or nil,
                            }
                            rows.pilot[slot] = group
                        end
                        return group
                    end
                    -- A ring, trinket or one-hand weapon is in the catalogue
                    -- of each slot it fits; it is compared and listed once.
                    local listed = {}
                    -- A worn two-hander leaves no off hand to compare: the
                    -- off-hand items wait for a one-hand weapon in one of the
                    -- builds.
                    local handsCovered = true
                    for _, build in ipairs(buildsOf(loadout)) do
                        local main = build.equipment and build.equipment.MainHandSlot
                        handsCovered = handsCovered
                            and type(main) == "table"
                            and main.invType == "INVTYPE_2HWEAPON"
                    end
                    for _, slot in ipairs(Suggestions.pilotSlots) do
                        local candidates, invType, quests
                        if not (handsCovered and slot == "SecondaryHandSlot") then
                            candidates, invType, quests = catalogueCandidates(slot, core, loadout, step)
                        end
                        for id, available in pairs(quests or {}) do
                            observed.rewardQuests[id] = available
                        end
                        local d = diagnostic and diagnostic.slots[slot]
                        if d then
                            d.catalogue = candidates and "present" or "absent"
                        end
                        if candidates then
                            local group = groupFor(slot)
                            for _, candidate in ipairs(candidates) do
                                step()
                                local facts = catalogue.itemFacts(core.platform, candidate.id)
                                local item, problem, required
                                if listed[candidate.id] then
                                    item = false
                                elseif not Suggestions.proficient(facts, skills) then
                                    -- A weapon kind the character has not trained.
                                    rows.untrained = (rows.untrained or 0) + 1
                                    item = false
                                else
                                    listed[candidate.id] = true
                                    observed.items[candidate.id] = true
                                    item, problem = service:resolve(candidate.id, true)
                                    required = item and item.minLevel
                                    if knownLevels and type(required) == "number" then
                                        knownLevels[candidate.id] = required
                                    end
                                end
                                local options = item and addon.Upgrade.slotOptions(item.invType)
                                local inUse = false
                                for _, option in ipairs(options and #options > 1 and options or {}) do
                                    local equipped = loadout.equipment[option]
                                    inUse = inUse or (type(equipped) == "table" and equipped.id == item.id)
                                end
                                if item == false then -- luacheck: ignore 542
                                    -- Already listed, or not usable: nothing to note.
                                elseif type(required) == "number" and required > level then
                                    -- Not wearable yet: neither listed nor counted as missing data.
                                    rows.aboveLevel = (rows.aboveLevel or 0) + 1
                                elseif inUse and item.unique ~= false then
                                    -- The same ring, trinket or weapon is already worn:
                                    -- a second copy is unique-equipped or unverified.
                                    rows.alreadyWorn = (rows.alreadyWorn or 0) + 1
                                elseif
                                    item
                                    and (item.invType == invType or fits(slot, item.invType))
                                    and item.link
                                    and item.identity
                                then
                                    local pilot = {
                                        slot = slot,
                                        item = item,
                                        group = group,
                                        groupFor = groupFor,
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
                observed.phase = "bags"
                forSnapshot(service, worn, bags, "bags", measured, destination, step, observed.items, byID)
                forSnapshot(service, worn, bank, "bank", measured, destination, step, observed.items, byID)
                rows.pending = rows.pending or destination.pending
                observed.phase = "score"
                for _, pilot in ipairs(pilots) do
                    step()
                    local pending
                    local against = next(pilot.owned) and worn or loadout
                    if selection then
                        pending = scoreManualCandidate(service, against, pilot, rows, selection)
                    else
                        pending = scorePilotCandidate(service, against, pilot, rows)
                    end
                    rows.pending = rows.pending or pending
                end
                if selection and pilotEnabled and loadout.equipment and loadout.context then
                    -- The other sources of the automatic build, scored for
                    -- this profile: journal quest rewards, artisan offers and
                    -- guild listings.
                    rows.manualAcquire = {}
                    observed.phase = "sources"
                    local pending =
                        scoreManualSources(service, loadout, selection, sources, rows, step, observed.items)
                    rows.pending = rows.pending or pending
                end
            end
            observed.phase = "done"
            for slot, group in pairs(rows.pilot or {}) do
                if selection then
                    table.sort(group.cache, betterEstimate)
                end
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
        -- The list on screen stays until this pass replaces it: a restart
        -- for new bags or gear keeps the rows whose comparison is still
        -- current (the page filters the others), a follow-up keeps them all.
        local same = previous
            and previous.owner == core.character
            and previous.selection == selection
            and previous.pilotEnabled == pilotEnabled
        local carried = same and previous.rows or nil
        -- A pass that never finished leaves its live list: the next pass
        -- keeps it as the provisional list, so a restart before the first
        -- list (new bags, gear) does not start the page from nothing.
        local provisional = same and not carried and (previous.provisional or previous.itemObservation.live)
            or nil
        scan = {
            worker = worker,
            rows = carried,
            provisional = provisional,
            startedAt = clock,
            firstStartedAt = same and previous.firstStartedAt or clock,
            fromPreload = same and previous.fromPreload or nil,
            memo = memo,
            memoRevision = memoRevision,
            arrivalStart = service.arrivalRevision or 0,
            personalStart = service.personalArrivals or 0,
            retries = retries,
            passes = (refresh and previous.passes or 0) + 1,
            calculationRevision = service.revision,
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
            sources = sources,
        }
    end
    service.inventoryItemObservation = scan.itemObservation
    -- The time of the last slice: Diagnostica measures from it, without a read.
    scan.clock = clock
    if scan.worker then
        -- Item data requests go out in batches, at most four per second.
        local batch = clock - (service.lastRequestBatchAt or -math.huge) >= requestSpacing
        if batch then
            service.lastRequestBatchAt = clock
        end
        service.budget = batch and requestBatch or 0
        local previousPending, previousMemo = service.inventoryPendingReads, service.inventoryMemo
        service.inventoryPendingReads = scan.itemObservation.pendingReads
        service.inventoryMemo = scan.memo
        local ok, rows = coroutine.resume(scan.worker)
        service.inventoryPendingReads, service.inventoryMemo = previousPending, previousMemo
        service.budget = nil
        if not ok then
            if addon.DebugLog then
                addon.DebugLog.capture(rows, true)
            end
            scan.worker, scan.rows, scan.retry = nil, scan.rows or {}, nil
            scan.finishedAt = clock
            scan.itemObservation.phase = "failed"
        elseif coroutine.status(scan.worker) == "dead" then
            scan.worker = nil
            scan.finishedAt = clock
            -- A yielded job may finish after the active character, build, or
            -- personal revision has changed. Never publish that generation.
            if not scan.pilotEnabled or Suggestions.activePilotCurrent(service, scan) then
                scan.rows = rows
                scan.retry = rows.pending and scan.retries < retryLimit and clock + retryDelay or nil
            end
        end
    end
    return scan
end

--- The list a page can show for `scan`: the rows of its last finished pass,
--- or, when `provisional` is allowed and no pass has finished yet, the list
--- an unfinished pass left (or the running pass is filling). The second
--- value tells a provisional list.
function Suggestions.listRows(scan, provisional)
    if not scan then
        return nil, false
    end
    if scan.rows or not provisional then
        return scan.rows, false
    end
    local rows = scan.provisional or scan.itemObservation and scan.itemObservation.live
    return rows, rows ~= nil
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

-- The rows of a profile chosen by hand: the copies owned, and the items to
-- get (quest rewards, artisan offers, guild listings), one per item as in
-- the automatic list and none for an item already owned.
function Suggestions.manualRows(service, inventory, selection)
    if not selection then
        return {}, {}
    end
    local options, ownedIDs = {}, {}
    for _, row in ipairs(inventory and inventory.manualEstimates or {}) do
        if positive(service, row.comparison, selection) then
            local key = row.kind .. ":" .. tostring(row.input)
            if not options[key] or better(row, options[key]) then
                options[key] = row
            end
            ownedIDs[row.id] = true
        end
    end
    -- An item the catalogue already lists in its slot keeps that row.
    local catalogue = {}
    for _, group in pairs(inventory and inventory.pilot or {}) do
        for _, variant in ipairs(group.cache) do
            if variant.comparison and variant.comparison.item then
                catalogue[variant.comparison.item.identity] = true
            end
        end
    end
    local acquire = {}
    for _, row in ipairs(inventory and inventory.manualAcquire or {}) do
        local result = row.comparisonResult or row.comparison
        if
            not ownedIDs[row.id]
            and positive(service, result, selection)
            and not catalogue[result.item.identity]
        then
            local existing = acquire[row.id]
            if not existing or better(row, existing) then
                acquire[row.id] = row
            end
        end
    end
    return sorted(options), sorted(acquire)
end

-- `listed`, when given, admits an acquisition row whose comparison is being
-- made again: it stays on the list, marked as updating, instead of `current`.
function Suggestions.merge(inventory, activities, offers, gear, current, freshBuild, questCurrent, listed)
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
        if freshBuild and not (listed or current)(result) then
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
