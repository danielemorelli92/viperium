local _, addon = ...
-- Equipaggiamento, the suggestions: the scan. When a pass starts and why, its
-- slices, and whether its list is still current.
local Suggestions = addon.UpgradeSuggestions

-- A follow-up pass starts when the arrivals pause, or at the latest after this.
local followUpQuiet, followUpLatest = 0.6, 2
Suggestions.followUpLatest = followUpLatest
-- Further passes for requests that are never answered, and their spacing.
local retryLimit, retryDelay = 3, 8
-- Item data requests sent per slice.
local requestBatch, requestSpacing = 16, 0.25

-- Whether an item the Per me scan waits on (or a changed read) arrived since
-- `scan` started: arrivals of other reads do not count (Service:itemChanged).
local function arrivalsSame(scan, service)
    return (scan.personalStart or 0) == (service.personalArrivals or 0)
end
Suggestions.arrivalsSame = arrivalsSame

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

-- What a pass is made from, as it is now.
local function currentInputs(service, pilotEnabled, selection)
    local core = service.core
    local record = core.private:record()
    return {
        record = record,
        bags = record and record.bags,
        bank = record and record.bank,
        level = core.roster.members[core.character].level,
        pilotEnabled = pilotEnabled,
        selection = selection,
    }
end

-- Whether what the scan was made from has changed.
local function restartNeeded(service, scan, inputs)
    local profiles = service.core.profiles
    return not scan
        or scan.pilotEnabled ~= inputs.pilotEnabled
        or scan.selection ~= inputs.selection
        or (inputs.pilotEnabled and not Suggestions.activePilotCurrent(service, scan) and not profiles.equipmentComparisonPending)
        or scan.bags ~= inputs.bags
        or scan.bank ~= inputs.bank
        or scan.level ~= inputs.level
        or scan.loadout ~= service.loadoutRevision
        or scan.bagRevision ~= service.bagRevision
        -- The rating conversions the pass valued ratings with (automatic
        -- build or a build chosen by hand) are no longer the client's.
        or (
            scan.itemObservation.ratings ~= nil
            and scan.itemObservation.ratings ~= (service.ratingRevision or 0)
        )
end

-- While a worn piece is read again, a pass would compare against the old gear
-- or none: the scan keeps its list, which the page shows as updating, and
-- starts again once the new gear is read.
local function waitsForGear(service, scan, inputs)
    local core = service.core
    return scan
        and scan.rows
        and core.profiles.equipmentComparisonPending
        and scan.owner == core.character
        and scan.selection == inputs.selection
        and scan.pilotEnabled == inputs.pilotEnabled
end

-- Whether an item this pass read has changed since: everything is compared
-- again (it may be worn), without waiting for the pass to end.
local function rereadSince(service, scan)
    if (service.rereadRevision or 0) <= (scan.arrivalStart or 0) then
        return false
    end
    local used = scan.itemObservation.items
    for id, at in pairs(service.rereadAt or {}) do
        if at > scan.arrivalStart and used[id] then
            return true
        end
    end
    return false
end

-- Item arrivals never restart the scan. Once a pass is over, the items it was
-- waiting for that have arrived since are read in a follow-up pass: it reuses
-- every comparison already made, keeps the published list on screen and
-- replaces it when done. Arrivals are coalesced: the pass starts when they
-- pause, or after two seconds of steady arrivals.
local function followUpNeeded(service, scan, clock, selection)
    if scan.worker or not scan.rows then
        return false
    end
    if scan.rows.pending then
        if not arrivalsSame(scan, service) then
            local quiet = clock - (service.lastPersonalArrivalAt or clock) >= followUpQuiet
            if quiet or clock - (scan.finishedAt or clock) >= followUpLatest then
                return true
            end
        elseif scan.retry and clock >= scan.retry then
            -- Requests the client never answered (or the per-pass request
            -- budget left unsent) get a bounded number of further passes.
            return true
        end
    end
    -- New activity, offer or guild data: a follow-up pass scores them, with
    -- every comparison already made reused.
    return selection ~= nil and not manualSourcesSame(scan.sources, manualSources(service.core))
end

-- Why a pass starts now; nothing while the list, or the running pass, stands.
local function passReason(service, scan, clock, inputs)
    if restartNeeded(service, scan, inputs) then
        return "restart"
    elseif rereadSince(service, scan) then
        return "reread"
    elseif followUpNeeded(service, scan, clock, inputs.selection) then
        return "followUp"
    end
end

-- Whether the comparisons of the last pass were made for the same character,
-- build, gear and rating conversions.
local function sameComparisons(service, previous, inputs)
    local core, ratings = service.core, previous.itemObservation.ratings
    return previous.memo
        and previous.owner == core.character
        and previous.selection == inputs.selection
        and previous.level == inputs.level
        and previous.loadout == service.loadoutRevision
        and previous.revision == service.personalRevision
        and previous.build == (inputs.pilotEnabled and core.profiles.buildSnapshot or nil)
        and (ratings == nil or ratings == (service.ratingRevision or 0))
end

-- The number of the pass in the debug report, and the record it reads there.
local function diagnosticOf(service, previous, inputs)
    local core, record = service.core, inputs.record
    local generation = not inputs.selection
        and addon.debugBuild
        and inputs.pilotEnabled
        and ((previous and previous.diagnosticGeneration or 0) + 1)
    local bound = type(generation) == "number"
            and type(record) == "table"
            and record == core.private.sessionRecord
            and record == Suggestions.diagnosticRecord(core)
            and setmetatable({ record }, { __mode = "v" })
        or nil
    return generation, bound
end

-- A new pass, with what the last one leaves it: its comparisons, unless what
-- they were made from has changed, and its list, on screen until this pass
-- replaces it (the page filters the rows whose comparison is not current).
local function newScan(service, previous, clock, inputs, reason)
    local core = service.core
    local pilotEnabled, selection = inputs.pilotEnabled, inputs.selection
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
    local refresh = reason ~= "restart"
    -- An item read again since is compared again.
    local reuse = previous and reason ~= "reread" and sameComparisons(service, previous, inputs)
    local profile = pilotEnabled and core.profiles:localProfile(core.character) or nil
    local generation, bound = diagnosticOf(service, previous, inputs)
    local same = previous
        and previous.owner == core.character
        and previous.selection == selection
        and previous.pilotEnabled == pilotEnabled
    local carried = same and previous.rows or nil
    local pass = {
        service = service,
        observed = observed,
        selection = selection,
        pilotEnabled = pilotEnabled,
        level = inputs.level,
        bags = inputs.bags,
        bank = inputs.bank,
        profile = profile,
        sources = selection and manualSources(core) or nil,
    }
    return {
        worker = coroutine.create(function()
            return Suggestions.runPass(pass)
        end),
        rows = carried,
        -- A pass that never finished leaves its live list: the next pass
        -- keeps it as the provisional list, so a restart before the first
        -- list (new bags, gear) does not start the page from nothing.
        provisional = same and not carried and (previous.provisional or previous.itemObservation.live) or nil,
        startedAt = clock,
        firstStartedAt = same and previous.firstStartedAt or clock,
        fromPreload = same and previous.fromPreload or nil,
        memo = reuse and previous.memo or {},
        arrivalStart = service.arrivalRevision or 0,
        personalStart = service.personalArrivals or 0,
        retries = refresh and arrivalsSame(previous, service) and (previous.retries or 0) + 1 or 0,
        passes = (refresh and previous.passes or 0) + 1,
        diagnosticGeneration = generation,
        diagnosticInventoryBound = bound,
        bags = inputs.bags,
        bank = inputs.bank,
        level = inputs.level,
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
        sources = pass.sources,
    }
end

-- One slice of the running pass, and its list once it is over.
local function advance(service, scan, clock)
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

--- The scan of the character's upgrades, one slice further: `scan` is the last
--- answer, or nothing. `selection` is a build chosen by hand; `pilotEnabled`
--- compares the catalogue too, not only the bags and the bank.
function Suggestions.inventory(service, scan, clock, pilotEnabled, selection)
    local inputs = currentInputs(service, pilotEnabled, selection)
    local reason = passReason(service, scan, clock, inputs)
    if reason == "restart" and waitsForGear(service, scan, inputs) then
        scan.worker = nil
        service.inventoryItemObservation = scan.itemObservation
        return scan
    elseif reason then
        scan = newScan(service, scan, clock, inputs, reason)
    end
    service.inventoryItemObservation = scan.itemObservation
    -- The time of the last slice: Diagnostica measures from it, without a read.
    scan.clock = clock
    if scan.worker then
        advance(service, scan, clock)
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
