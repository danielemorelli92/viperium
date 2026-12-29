local _, addon = ...
-- Equipaggiamento: the reading of the character and of the other lists, the
-- build it is made for, when it is out of date and its line in the debug report.
local L, Theme, Suggestions = addon.L, addon.Theme, addon.UpgradeSuggestions
local P = addon.ComparisonPresentation
local View = addon.UpgradeView
local ui = View.ui
local manualName, personalMember, personalPages, personalRowCurrent =
    ui.manualName, ui.personalMember, ui.personalPages, ui.personalRowCurrent
local updatingPersonalTitle = ui.updatingPersonalTitle

function View:clearPersonalSelection()
    if self.itemDetail then
        self.itemDetail:close()
    end
    self.manualSelection = nil
    if self.core.upgrades then
        self.core.upgrades.chosenProfile = nil
    end
    self.inventory, self.personalProjection, self.pilotProjection = nil, nil, nil
    self.personalOfferScan, self.personalOffers, self.personalOffersRevision = nil, nil, nil
    self.personalOffersRetry, self.personalOffersBags = nil, nil
    self.pilotKind, self.pilotKinds = nil, nil
    self.lastRevision, self.nextRefresh, self.initial, self.pending = nil, nil, nil, nil
    self.page = 1
end

function View:selectPersonalProfile(row)
    if self.screen ~= "personal" or (not row and not self.manualSelection) then
        return
    end
    if not self.core:verified() then
        return
    end
    local selection
    if row then
        local member = personalMember(self.core)
        if not member or not addon.Upgrade.manualContext(member, row.key) then
            return
        end
        -- The same choice keeps the same selection, so the comparisons
        -- already made for it stay current when the player comes back.
        local cacheKey = ("%s/%s/%s"):format(self.core.character, member.classID, row.key)
        self.selections = self.selections or {}
        selection = self.selections[cacheKey]
        if not selection then
            selection = {
                owner = self.core.character,
                classID = member.classID,
                key = row.key,
                name = manualName(row),
                pvp = row.pvp,
            }
            self.selections[cacheKey] = selection
        end
    end
    local old = self.manualSelection
    if
        not old and not selection
        or old
            and selection
            and old.owner == selection.owner
            and old.classID == selection.classID
            and old.key == selection.key
    then
        return
    end
    -- Each profile keeps its last scan: coming back to it reuses its
    -- comparisons and shows its list at once, while the scan checks that
    -- character, level, gear and build are still the same.
    local scans = self.profileScans or {}
    self.profileScans = scans
    scans[old or "auto"] = self.inventory
    self:clearPersonalSelection()
    self.manualSelection = selection
    -- The loot of the recommended expeditions is valued for the same profile.
    self.core.upgrades.chosenProfile = selection
    self.inventory = scans[selection or "auto"]
    self.picker:close()
    self:refresh()
end

-- Seconds the first Per me list waits for the first pass of the scan and
-- for the secondary scans; past them the page shows what is there.
local firstListWait = 2

function View:readPersonal(service, now)
    local profiles = self.activeSlotPilot and self.core.profiles
    local build = profiles and profiles.buildSnapshot
    if profiles and profiles.buildTransition then
        -- The scan waits for the new build; the last list stays, as updating.
        if not self:refreshingList(self.personalProjection) then
            self.inventory, self.personalProjection, self.pilotProjection = nil, nil, nil
        end
        self.initial, self.pending = nil, self.personalProjection and 1 or nil
        self.nextRefresh = now + 0.5
        return
    end
    local selection = self.manualSelection
    self.lastReadAt = now
    self.inventory = Suggestions.inventory(service, self.inventory, now, self.activeSlotPilot, selection)
    local activity, activityLoading
    if selection then
        -- The activity scan keeps its snapshot current; the pass for the
        -- profile scores the quest rewards of that snapshot itself.
        self.core.activities:snapshot()
    else
        activity, activityLoading = self.core.activities:snapshot()
        local gear, at = self.core.gearOffers, self.core.platform:serverTime()
        if at and gear.outbox then
            self.gearScan = gear:options(self.gearScan, at)
        else
            self.gearScan = nil
        end
    end
    if
        not selection
        and (
            self.personalOffersRevision ~= service.revision
            or self.personalOffersBags ~= service.bagRevision
            or self.personalOfferScan
            or now >= (self.personalOffersRetry or math.huge)
        )
    then
        local offers, pending
        self.personalOfferScan, offers, pending = service:offersChunk(self.personalOfferScan, true)
        if offers then
            self.personalOffers = offers
            self.personalOffersRetry = pending > 0 and now + 8 or nil
        end
        self.personalOffersRevision, self.personalOffersBags = service.revision, service.bagRevision
    end
    local offers = not selection and self.personalOffers or nil
    local scanning = self.inventory.worker
    local shared = not selection and self.gearScan and self.gearScan.rows or nil
    local saved = self.personalProjection
    if
        self.activeSlotPilot
        and saved
        and (
            saved.build ~= build
            or saved.selection ~= selection
            or selection and self.inventory.rows and saved.inventory ~= self.inventory.rows
        )
    then
        if saved.selection == selection and self:refreshingList(saved) then
            -- A new build or level with the rows of the last pass: the list
            -- is made again at once, without the wait of a first list.
            saved.outdated = true
        else
            self.personalProjection, self.pilotProjection, saved = nil, nil, nil
        end
    end
    local secondary = activityLoading
        or not selection and self.personalOfferScan
        or not selection and self.gearScan and self.gearScan.worker
    scanning = scanning or secondary
    -- The first list waits for the first pass of the scan, and for the
    -- activity, offer and guild scans, for a moment only: past it (at once
    -- for a scan the login preload handed over) the page shows what the
    -- pass has so far as a provisional list, and the rest joins in place.
    -- A list on screen never goes back to loading.
    if saved or not scanning then
        self.readingSince = nil
    else
        self.readingSince = self.readingSince or now
    end
    local due = saved ~= nil
        or self.preloadHandover
        or self.readingSince ~= nil and now - self.readingSince >= firstListWait
    local inventory, provisional = Suggestions.listRows(self.inventory, due)
    self.provisional = provisional or nil
    local blocking = (self.inventory.worker and not inventory) or secondary and not due
    self.initial = not saved and blocking and L.upgradePersonalReading or nil
    self.loadingReason = self.initial
            and (self.inventory.worker and not inventory and "first_pass" or "secondary_scans")
        or nil
    self.snapshotPages = nil
    if self.initial and not selection then
        local snapshot = self:savedSnapshot()
        if snapshot then
            self.snapshotPages, self.initial = snapshot, nil
        end
    end
    -- A provisional list is the running pass's own table: it is made again
    -- as the pass reads on (at most once a second) and when the pass ends.
    local read = provisional and self.inventory.itemObservation.read or nil
    local grown = provisional and saved ~= nil and saved.read ~= read and now - (saved.madeAt or now) >= 1
    -- A provisional list that read further, or whose offer, activity or
    -- guild scan came back, is made again only when what the page shows
    -- changed (rows, order, values as displayed). Its rows have no action
    -- until the pass publishes, which always makes the list again.
    local quiet = provisional
        and saved ~= nil
        and saved.provisional
        and not saved.outdated
        and saved.inventory == inventory
    local previous = saved
    if
        not self.initial
        and (
            not saved
            or saved.outdated
            or grown
            or (saved.provisional or false) ~= provisional
            or saved.inventory ~= inventory
            or saved.activity ~= activity
            or saved.offers ~= offers
            or saved.shared ~= shared
        )
    then
        local pilot = inventory and inventory.pilot
        local owned, acquire, sourceGroups, pages
        if selection then
            -- The catalogue groups by slot come from the scan (pilot); the
            -- copies in bags and bank are the items available now, and the
            -- quest rewards, offers and guild listings the items to get.
            owned, acquire = Suggestions.manualRows(service, inventory, selection)
            pages = personalPages(owned, acquire, self.pageSize - 1)
        else
            -- While the activity scan is due or runs again, its last rows
            -- made for the current build stay (as updating) until its new
            -- snapshot replaces them. Rows of an earlier build never return.
            if build ~= self.seenBuild then
                self.seenBuild, self.buildSince = build, service.personalRevision or 0
            end
            local refreshingActivity
            if activityLoading or self.core.activities.nextRead ~= nil then
                local character, since = self.core.character, self.buildSince
                refreshingActivity = function(result)
                    return service:currentPersonalResult(result)
                        or self.inventory.owner == character
                            and result.personalOwner == character
                            and type(result.personalRevision) == "number"
                            and result.personalRevision >= since
                end
            end
            owned, acquire, sourceGroups = Suggestions.merge(
                inventory,
                activity,
                offers,
                shared,
                function(result)
                    return service:currentPersonalResult(result)
                end,
                build ~= nil,
                function(row)
                    return self.core.activities:currentRecommendation(activity, row)
                end,
                refreshingActivity
            )
            pages = personalPages(owned, acquire, self.pageSize - 1)
        end
        saved = {
            inventory = inventory,
            provisional = provisional or nil,
            read = read,
            madeAt = now,
            activity = activity,
            offers = offers,
            shared = shared,
            pages = pages,
            owned = owned,
            acquire = acquire,
            sourceGroups = sourceGroups,
            build = build,
            selection = selection,
            pilot = pilot,
        }
        local same = false
        if quiet then
            local pilotProjection = self.pilotProjection
            same = self:listSignature(saved) == self:listSignature(previous)
            if same then
                self.pilotProjection = pilotProjection
                previous.activity, previous.offers, previous.shared = activity, offers, shared
                if grown then
                    previous.read, previous.madeAt = read, now
                end
                saved = previous
            end
        end
        if not same then
            self.personalProjection = saved
            self.preloadHandover = nil
        end
    end
    local equipment = self.core.profiles and self.core.profiles.equipmentComparisonPending
    self.pending = (scanning or equipment or self.inventory.retry or self.personalOffersRetry) and 1 or 0
    self.nextRefresh = now + ((scanning or equipment) and 0.5 or 2)
end

function View:pumpPersonal()
    local scan, service = self.inventory, self.core.upgrades
    if self.passEnded then
        self.passEnded = nil
        self:refresh()
        return
    end
    if
        self.screen ~= "personal"
        or not scan
        or not scan.worker
        or self.source ~= service
        or not self.core:verified()
        or (self.activeSlotPilot and self.core.profiles.buildTransition)
    then
        return
    end
    local now = self.core.platform:time() or 0
    if scan.clock == now then
        return
    end
    self.inventory = Suggestions.inventory(service, scan, now, self.activeSlotPilot, self.manualSelection)
    if not self.inventory.worker then
        self.nextRefresh, self.passEnded = 0, true
    end
end

function View:read()
    if not addon.pageAvailable("upgrades") then
        return
    end
    local service = self.core.upgrades
    self.source = service
    self.lastRevision, self.lastBagRevision = service.revision, service.bagRevision
    self.lastOwner = self.core.character
    local now = self.core.platform:time() or 0
    self.nextRefresh = now + 4
    self.initial = nil
    if self.screen == "personal" then
        self:readPersonal(service, now)
    elseif self.screen == "compare" then
        self.result, self.issue, self.candidate, self.effects = nil, nil, nil, nil
        local selected = self.selectedResult
        self.selectedResult = nil
        if self.recipientSnapshot then
            self.nextRefresh = now + 0.5
            self.result = service:recipientComparison(self.query, self.recipient)
            self.candidate = self.result and self.result.item
            self.issue = not self.result and "upgradeLoading" or nil
        elseif
            selected
            and selected.contractVersion
            and (not self.compareSelection or service:currentPersonalResult(selected, self.compareSelection))
            and (
                not (self.origin or self.offer or self.gearListing or selected.personalRevision ~= nil)
                or not service.currentPersonalResult
                or service:currentPersonalResult(selected, self.compareSelection)
            )
        then
            self.result, self.candidate = selected, selected.item
        elseif self.query and self.query ~= "" then
            self.result, self.issue, self.candidate = service:compare(
                self.query,
                self.recipient and self.recipient.guid,
                self.mode,
                nil,
                self.compareSelection
            )
        end
        if self.result and P.metric(self.result) == "score" then
            self.effects = self.comparison:effects(self.result)
        end
        self.orderable = self.offer
            and self.result
            and not self.mode
            and not self.compareSelection
            and not self.recipient
            and service:canPresentOrder(self.offer, self.result)
        self:renderComparison()
    elseif self.screen == "gear" then
        local gear, at = self.core.gearOffers, self.core.platform:serverTime()
        if at and gear.outbox then
            gear:touch(now)
            self.gearScan = gear:options(self.gearScan, at)
            self.entries = self.gearScan.rows
        else
            self.gearScan, self.entries = nil, nil
        end
        local scanning = self.gearScan and self.gearScan.worker
        local waiting = now < (gear.waitUntil or 0) and #(self.entries or {}) == 0
        self.initial = ((scanning and not self.entries) or waiting) and L.gearOffersReading or nil
        self.pending = (scanning or waiting or self.gearScan and self.gearScan.pending) and 1 or 0
        self.nextRefresh = now + ((scanning or waiting) and 0.5 or 2)
    elseif self.screen == "offers" then
        local rows, pending
        self.offerScan, rows, pending = service:offersChunk(self.offerScan)
        if rows then
            self.entries, self.pending = rows, pending
        else
            self.pending = 1
            self.initial = not self.entries and L.upgradeLoading or nil
            self.nextRefresh = now + 0.5
        end
    elseif self.screen == "recipients" then
        local pending
        self.entries, pending = service:recipientStatus(self.recipientItem.link)
        self.pending = pending and 1 or 0
        self.nextRefresh = now + 0.5
    else
        self.entries = {}
        for index, craft in ipairs(service.crafted) do
            self.entries[index] = craft
        end
    end
end

function View:appendPersonalDiagnostic(lines, profile)
    local service, scan = self.core.upgrades, self.inventory
    local saved, projection = self.personalProjection, self.pilotProjection
    local status, data, presentation = "not_captured"
    local inventory = "not_captured"
    if scan then
        inventory = Suggestions.diagnosticInventoryState(service, scan)
        if
            self.source ~= service
            or not Suggestions.activePilotCurrent(service, scan, profile, true)
            or not self.core.roster
            or not self.core.roster.members[self.core.character]
            or scan.level ~= self.core.roster.members[self.core.character].level
            or inventory == "changed"
        then
            status = "stale"
        elseif inventory ~= "current" then
            status = "not_captured"
        elseif scan.worker then
            status = "loading"
        elseif saved and saved.inventory and saved.inventory == scan.rows and scan.rows.pilotDiagnostic then
            status, data = "captured", scan.rows.pilotDiagnostic
            if
                projection
                and projection.saved == saved
                and projection.kind == self:sourceFilter()
                and projection.diagnostic
                and not self.initial
            then
                presentation = projection.diagnostic
            end
        end
    end
    local function value(v)
        return v == nil and "not_captured" or tostring(v)
    end
    local filter = presentation and (projection.kind or "all") or "not_captured"
    lines[#lines + 1] = ("snapshot=%s | generation=%s | inventory=%s | buildSnapshot=%s/%s | personalRevision=%s/%s | loadoutRevision=%s/%s | bagRevision=%s/%s | pending=%s | pages=%s | filter=%s"):format(
        status,
        value(scan and scan.diagnosticGeneration),
        inventory,
        scan and (scan.build and "present" or "missing") or "not_captured",
        self.core.profiles.buildSnapshot and "present" or "missing",
        value(scan and (scan.revision or 0)),
        value(service.personalRevision or 0),
        value(scan and (scan.loadout or 0)),
        value(service.loadoutRevision or 0),
        value(scan and (scan.bagRevision or 0)),
        value(service.bagRevision or 0),
        tostring(not not self.core.profiles.equipmentComparisonPending),
        value(presentation and #projection.pages),
        filter
    )
    -- Why the page still loads, and what the scan is doing and waiting for
    -- (no client read here: times are those of the last page read).
    local now = self.lastReadAt
    local reason = "none"
    if self.screen ~= "personal" then
        reason = "other_screen"
    elseif self.activeSlotPilot and self.core.profiles.buildTransition then
        reason = "build_transition"
    elseif self.initial then
        reason = self.loadingReason or "first_pass"
    elseif self.provisional then
        reason = "provisional_list"
    elseif (self.pending or 0) > 0 then
        reason = self.core.profiles.equipmentComparisonPending and "equipment_reread"
            or scan and scan.worker and "follow_up_pass"
            or scan and scan.retry and "retry_due"
            or self.personalOffersRetry and "offers_retry"
            or "secondary_scans"
    end
    lines[#lines + 1] = ("%s | list=%s | loading_reason=%s | reading_for=%s"):format(
        Suggestions.scanDiagnostic(service, scan),
        self.initial and "loading"
            or self.provisional and "provisional"
            or self.snapshotPages and "saved_snapshot"
            or saved and "published"
            or "none",
        reason,
        self.readingSince and now and ("%.1fs"):format(now - self.readingSince) or "-"
    )
    Suggestions.appendPilotDiagnostic(lines, data, presentation)
end

function View:pilotSourcesChanged()
    if self.inventory and self.inventory.pilotEnabled then
        self.inventory.pilotSourcesStale = true
        if self.screen == "personal" then
            self.lastRevision = nil
        end
        self:retirePilotIfStale()
    end
end

function View:retirePilotIfStale()
    if self.screen ~= "personal" or not self.pane:IsShown() then
        return
    end
    if self.activeSlotPilot and self.core.profiles.buildTransition then
        if self:refreshingList(self.personalProjection) then
            self.pilotProjection = nil
        else
            self.inventory, self.personalProjection, self.pilotProjection = nil, nil, nil
            self.initial, self.pending = nil, nil
        end
        self:redrawList()
    elseif
        self.manualSelection
        and self.personalProjection
        and not Suggestions.activePilotCurrent(self.core.upgrades, self.inventory)
    then
        -- A loot or a skill-up keeps the list of a profile chosen by hand,
        -- as for the automatic build, until the next pass replaces it.
        if not self:refreshingList(self.personalProjection) then
            self.personalProjection = nil
        end
        self.pilotProjection = nil
        self:redrawList()
    elseif
        self.pilotProjection and not Suggestions.activePilotCurrent(self.core.upgrades, self.inventory)
    then
        self.pilotProjection = nil
        self:redrawList()
    elseif self.itemDetail and self.itemDetail.pane:IsShown() then
        self.itemDetail:refresh()
    end
end

function View:retirePersonalRows()
    if
        self.screen ~= "personal"
        or not self.pane:IsShown()
        or self.pane.IsVisible and not self.pane:IsVisible()
    then
        return
    end
    for index, row in ipairs(self.rows) do
        local entry = self.visible and self.visible[index]
        if entry and not personalRowCurrent(self, entry) then
            Theme.setText(row.title, updatingPersonalTitle(entry))
            Theme.setText(row.replaces, "")
        end
    end
    if self.itemDetail and self.itemDetail.pane:IsShown() then
        self.itemDetail:refresh()
    end
end
