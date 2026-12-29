local _, addon = ...
-- Equipaggiamento: the build the lists are made for, the reading of the lists
-- that are not the player's own (UpgradeReadingPersonal.lua), when they are out of
-- date and their lines in the debug report.
local L, Theme, Suggestions = addon.L, addon.Theme, addon.UpgradeSuggestions
local P = addon.ComparisonPresentation
local View = addon.UpgradeView
local ui = View.ui
local manualName, personalMember, personalRowCurrent = ui.manualName, ui.personalMember, ui.personalRowCurrent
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
