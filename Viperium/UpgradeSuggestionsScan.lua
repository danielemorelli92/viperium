local _, addon = ...
-- Equipaggiamento, the suggestions: the scan. When a pass starts, what it reads
-- a few milliseconds at a time, and when its list is still current.
local Suggestions = addon.UpgradeSuggestions
local fits = Suggestions.fits

-- Work per slice of the Per me scan and the follow-up pass timing.
local sliceSteps, sliceMilliseconds = 40, 4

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
                and record == Suggestions.diagnosticRecord(core)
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
                and Suggestions.diagnosticBuild(loadout)
            if diagnostic then
                rows.pilotDiagnostic = diagnostic
                for _, slot in ipairs(Suggestions.pilotSlots) do
                    diagnostic.slots[slot] = Suggestions.diagnosticSlot(worn, slot)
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
                    for _, build in ipairs(Suggestions.buildsOf(loadout)) do
                        local main = build.equipment and build.equipment.MainHandSlot
                        handsCovered = handsCovered
                            and type(main) == "table"
                            and main.invType == "INVTYPE_2HWEAPON"
                    end
                    for _, slot in ipairs(Suggestions.pilotSlots) do
                        local candidates, invType, quests
                        if not (handsCovered and slot == "SecondaryHandSlot") then
                            candidates, invType, quests =
                                Suggestions.catalogueCandidates(slot, core, loadout, step)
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
                                    Suggestions.note(group, "rewardComparisonIncomplete")
                                    if d then
                                        Suggestions.recordCandidate(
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
                Suggestions.forSnapshot(
                    service,
                    worn,
                    bags,
                    "bags",
                    measured,
                    destination,
                    step,
                    observed.items,
                    byID
                )
                Suggestions.forSnapshot(
                    service,
                    worn,
                    bank,
                    "bank",
                    measured,
                    destination,
                    step,
                    observed.items,
                    byID
                )
                rows.pending = rows.pending or destination.pending
                observed.phase = "score"
                for _, pilot in ipairs(pilots) do
                    step()
                    local pending
                    local against = next(pilot.owned) and worn or loadout
                    if selection then
                        pending = Suggestions.scoreManualCandidate(service, against, pilot, rows, selection)
                    else
                        pending = Suggestions.scorePilotCandidate(service, against, pilot, rows)
                    end
                    rows.pending = rows.pending or pending
                end
                if selection and pilotEnabled and loadout.equipment and loadout.context then
                    -- The other sources of the automatic build, scored for
                    -- this profile: journal quest rewards, artisan offers and
                    -- guild listings.
                    rows.manualAcquire = {}
                    observed.phase = "sources"
                    local pending = Suggestions.scoreManualSources(
                        service,
                        loadout,
                        selection,
                        sources,
                        rows,
                        step,
                        observed.items
                    )
                    rows.pending = rows.pending or pending
                end
            end
            observed.phase = "done"
            for slot, group in pairs(rows.pilot or {}) do
                if selection then
                    table.sort(group.cache, Suggestions.betterEstimate)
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
