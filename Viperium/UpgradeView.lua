local _, addon = ...
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Catalog, Picker, Suggestions = addon.NameCatalog, addon.NamePicker, addon.UpgradeSuggestions
local colors = Theme.colors
local P = addon.ComparisonPresentation
local View = { pageSize = 6 }
View.__index = View
addon.UpgradeView = View

local roles = { "auto", "TANK", "HEALER", "physical", "caster" }

local function sourceKindCaption(kind)
    return L.upgradePilotSourceKinds[kind == "artisan" and "craft" or kind]
end

-- Compact token buttons: secondary unless told otherwise.
local function styled(control, kind)
    Theme.buttonFont(control, "meta")
    return Theme.styleButton(control, kind or "secondary", true)
end

local function button(parent, caption, width, x, y, handler)
    local control = styled(Widgets.button(parent, caption, width, handler))
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function fullTextTooltip(control, caption)
    control:HookScript("OnEnter", function(owner)
        local text = caption()
        if GameTooltip and text and text ~= "" then
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            GameTooltip:SetText(text, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    local function hide(owner)
        if GameTooltip and GameTooltip:IsOwned(owner) then
            GameTooltip:Hide()
        end
    end
    control:HookScript("OnLeave", hide)
    control:HookScript("OnHide", hide)
end

local function manualName(row)
    if row.kind == "model" then
        return L.upgradeManualModelNames[row.id] or row.id
    end
    return L.upgradeManualGeneric:format(L.upgradeModes[row.id])
end

local function personalMember(core)
    local members = core.roster and core.roster.members
    return members and core.character and members[core.character]
end

function View:activeBuildName()
    local core = self.core
    if not core:verified() then
        return
    end
    local member = personalMember(core)
    local profiles = core.profiles
    if not member or not profiles then
        return
    end
    local snapshot = profiles.buildSnapshot
    local profile = member
        and snapshot
        and not profiles.buildTransition
        and profiles:localProfile(core.character)
    if not profile then
        return
    end
    local scoring = profiles:scoringProfile(core.character, profile)
    if scoring.buildStatus ~= "committed" then
        return
    end
    if
        self.autoSnapshot ~= snapshot
        or self.autoClass ~= member.classID
        or self.autoOwner ~= core.character
    then
        local build = addon.Upgrade.resolveBuild(member, scoring)
        self.autoSnapshot, self.autoClass, self.autoOwner = snapshot, member.classID, core.character
        self.autoName = build.supported
                and build.variant
                and (L.upgradeManualModelNames[build.variant] or build.variant)
            or nil
    end
    return self.autoName
end

function View:automaticCaption()
    local name = self:activeBuildName()
    return name and L.upgradeAutomaticNamed:format(name) or L.upgradeAutomaticBuildUnknown
end

function View:manualCaption()
    local selection = self.manualSelection
    if selection then
        return L.upgradeManualNamed:format(selection.name)
    end
    return self:automaticCaption()
end

function View:clearPersonalSelection()
    if self.itemDetail then
        self.itemDetail:close()
    end
    self.manualSelection = nil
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
        selection =
            { owner = self.core.character, classID = member.classID, key = row.key, name = manualName(row) }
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
    self:clearPersonalSelection()
    self.manualSelection = selection
    self.picker:close()
    self:refresh()
end

function View.new(core, parent, heading, order, openSource, activeSlotPilot)
    if not addon.pageAvailable("upgrades") then
        return
    end
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -9)
    pane:SetPoint("BOTTOMRIGHT", -22, 16)
    local self = setmetatable({
        core = core,
        pane = pane,
        screen = "personal",
        page = 1,
        openOrder = order,
        openSource = openSource,
        activeSlotPilot = activeSlotPilot == true,
    }, View)
    self.backButton = button(pane, L.calendarBack, 110, 0, 0, function()
        self:load("personal")
    end)
    self.backButton:Hide()
    self.gearManage = button(pane, L.gearOffers, 160, 0, 0, function()
        if self.screen == "personal" and self.core:verified() and self.core.gearOffers.outbox then
            self:load("gear")
        end
    end)
    self.gearManage:Hide()
    self.gearAction = Theme.primaryButton(pane, L.gearOfferChoose, 112, function()
        self:offerGear()
    end)
    self.gearAction:SetPoint("TOPRIGHT", -4, -28)
    self.gearAction:SetHeight(27)
    self.gearCancel = Widgets.button(pane, L.recipeCancel, 95, function()
        self.gearDraft, self.gearStatus = nil, nil
        self:refresh()
    end)
    styled(self.gearCancel)
    self.gearCancel:SetPoint("BOTTOMRIGHT", -4, 3)
    self.loading = addon.LoadingView.new(pane)
    self.loading.pane:SetPoint("TOPLEFT", 0, -65)
    self.loading.pane:SetPoint("TOPRIGHT", -5, -65)
    self.loading.pane:SetHeight(108)
    self.tip = Theme.font(Theme.label(pane, "GameFontHighlight", colors.muted), "body")
    self.tip:SetPoint("TOPLEFT", 2, -60)
    self.tip:SetPoint("TOPRIGHT", -3, -60)
    self.tip:SetJustifyV("TOP")
    if self.activeSlotPilot then
        self.pilotBuildMenu = Picker.dropdown(
            pane,
            L.upgradeAutomaticBuildUnknown,
            270,
            0,
            -33,
            function(_, menu)
                menu:CreateRadio(self:automaticCaption(), function()
                    return not self.manualSelection
                end, function()
                    self:selectPersonalProfile(nil)
                end, "auto")
                menu:CreateTitle(L.upgradeDetectedBuilds)
                menu:CreateTitle(
                    L.upgradeDetectedActive:format(self:activeBuildName() or L.upgradeBuildUnknown)
                )
                menu:CreateTitle(L.upgradePreviousBuildUnavailable)
                menu:CreateTitle(L.upgradePreviousBuildLiveChecks)
                menu:CreateTitle(L.upgradeManualProfiles)
                local member = self.core:verified() and personalMember(self.core)
                local specific, generic = false, false
                for _, option in ipairs(member and addon.Upgrade.manualProfiles(member) or {}) do
                    local row = option
                    if row.kind == "model" then
                        specific = true
                    elseif not generic then
                        if not specific then
                            menu:CreateTitle(L.upgradeNoSpecificModels)
                        end
                        menu:CreateTitle(L.upgradeManualGenericProfiles)
                        generic = true
                    end
                    local label = manualName(row)
                    if addon.Upgrade.manualContext(member, row.key) then
                        menu:CreateRadio(label, function(value)
                            return self.manualSelection and self.manualSelection.key == value or false
                        end, function()
                            self:selectPersonalProfile(row)
                        end, row.key)
                    else
                        menu:CreateTitle(L.upgradeManualUnavailable:format(label))
                    end
                end
                if not specific and not generic then
                    menu:CreateTitle(L.upgradeNoSpecificModels)
                end
                menu:CreateTitle(L.upgradeManualCoverage)
                menu:CreateTitle(L.upgradeManualEligibility)
            end
        )
        fullTextTooltip(self.pilotBuildMenu, function()
            return self.pilotBuildMenu.selection
        end)
        self.pilotSourceMenu = Picker.dropdown(
            pane,
            L.upgradePilotSources:format(L.rewardEquipmentAllSources),
            190,
            278,
            -33,
            function(_, menu)
                menu:CreateRadio(L.rewardEquipmentAllSources, function()
                    return not self.pilotKind
                end, function()
                    self.pilotKind = nil
                    self.page = 1
                    self:refreshList()
                end, false)
                for _, kind in ipairs({
                    "bags",
                    "bank",
                    "dungeon",
                    "quest",
                    "event",
                    "artisan",
                    "reputation",
                    "guild",
                }) do
                    local source = kind
                    if self.pilotKinds and self.pilotKinds[source] then
                        menu:CreateRadio(sourceKindCaption(source), function()
                            return self.pilotKind == source
                        end, function()
                            self.pilotKind = source
                            self.page = 1
                            self:refreshList()
                        end, source)
                    end
                end
            end
        )
    end
    self.picker = Picker.new(pane)
    self.compareButton = button(pane, L.upgradePickOrDrop, 222, 0, -33, function()
        if not self:drop() then
            self:chooseItem()
        end
    end)
    self.compareButton:SetScript("OnReceiveDrag", function()
        self:drop()
    end)
    self.modeMenu = Picker.dropdown(pane, L.upgradeModes.auto, 161, 231, -33, function(_, menu)
        for _, mode in ipairs(roles) do
            menu:CreateRadio(L.upgradeModes[mode], function(value)
                return (self.mode or "auto") == value
            end, function(value)
                if self.compareSelection then
                    return
                end
                self.mode = value ~= "auto" and value or nil
                self.selectedResult = nil
                self.lastRevision = nil
                self:refresh()
            end, mode)
        end
    end)
    self.comparison = addon.UpgradeComparisonView.new(core.platform, pane)
    self.orderButton = Theme.primaryButton(pane, L.craftPersonalWith, 150, function()
        if self.offer and self.core.upgrades:canOrder(self.offer) then
            self.openOrder(self.offer)
        end
    end)
    self.orderButton:SetPoint("BOTTOMRIGHT", -3, 0)
    self.effectButton = Widgets.button(pane, L.upgradeEffects, 145, function()
        self.effectsOpen = not self.effectsOpen
        self:renderComparison()
    end)
    styled(self.effectButton)
    self.effectButton:SetPoint("BOTTOMLEFT", 0, 3)
    self.sourceButton = Widgets.button(pane, "", 145, function()
        if self.origin then
            local journal = self.journalOrigin
            if not journal then
                self.openSource(self.origin)
            elseif self:journalAlternativeCurrent(journal.entry, journal.snapshot) then
                self.openSource(self.origin, journal.snapshot)
            end
        elseif self.gearListing then
            self:actOnGear(self.gearListing)
        end
    end)
    styled(self.sourceButton)
    self.sourceButton:SetPoint("BOTTOMLEFT", 151, 3)

    self.rows = {}
    for index = 1, self.pageSize do
        local y = -82 - (index - 1) * 31
        local control = Theme.button(pane, "", 330, 27, function()
            self:openEntry(self.visible[index])
        end)
        Widgets.itemIcon(control, 26, 8)
        -- Table-row look: no fill, a divider and the hover tint.
        control.fill:SetColorTexture(0, 0, 0, 0)
        control.lip:Hide()
        control:HookScript("OnEnter", function(owner)
            if owner.verificationText and GameTooltip then
                GameTooltip:SetOwner(owner, "ANCHOR_TOP")
                GameTooltip:SetText(owner.verificationText, 1, 1, 1, 1, true)
                GameTooltip:Show()
            elseif
                owner.sourceDetails
                and GameTooltip
                and GameTooltip.AddLine
                and GameTooltip:IsOwned(owner)
            then
                for _, text in ipairs(owner.sourceDetails) do
                    GameTooltip:AddLine(text, 1, 1, 1, true)
                end
                GameTooltip:Show()
            end
        end)
        control.itemIcon:Hide()
        local action = Widgets.button(pane, "", 124, function()
            self:openEntrySource(self.visible[index])
        end)
        styled(action)
        action:SetPoint("TOPRIGHT", -4, y - 1)
        -- Source group header: the panel-header tint under a gold line.
        local band = CreateFrame("Frame", nil, pane)
        Theme.rectangle(band, colors.panelHeader):SetAllPoints()
        Theme.line(band, "TOP", colors.panelEdge)
        Theme.line(band, "BOTTOM", colors.frame)
        band:Hide()
        local headingRow = Theme.font(Theme.label(band, "GameFontNormal", colors.goldTitle), "body")
        -- The band owns the font string, so the band anchors to the pane and
        -- the text to the band: the client refuses the reverse direction.
        band:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y + 1)
        band:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, y + 1)
        band:SetHeight(42)
        headingRow:SetPoint("TOPLEFT", band, "TOPLEFT", 3, -3)
        headingRow:SetPoint("TOPRIGHT", band, "TOPRIGHT", -4, -3)
        headingRow:SetHeight(38)
        headingRow:SetJustifyV("TOP")
        headingRow:SetWordWrap(true)
        headingRow:SetNonSpaceWrap(true)
        headingRow:SetMaxLines(3)
        local headingHit = CreateFrame("Frame", nil, pane)
        headingHit:SetAllPoints(headingRow)
        headingHit:EnableMouse(true)
        headingHit:Hide()
        fullTextTooltip(headingHit, function()
            return headingRow:GetText()
        end)
        local title = Theme.font(Theme.label(control, "GameFontNormal", colors.text), "body")
        title:SetPoint("TOPLEFT", 43, -2)
        title:SetPoint("TOPRIGHT", -8, -2)
        title:SetWordWrap(false)
        local detail = Theme.font(Theme.label(control, "GameFontHighlightSmall", colors.muted), "meta")
        detail:SetPoint("TOPLEFT", 43, -15)
        detail:SetPoint("TOPRIGHT", -8, -15)
        detail:SetWordWrap(false)
        local replaces = Theme.font(Theme.label(control, "GameFontHighlightSmall", colors.secondary), "meta")
        replaces:SetPoint("TOPLEFT", 43, -27)
        replaces:SetPoint("TOPRIGHT", -8, -27)
        replaces:SetWordWrap(false)
        self.rows[index] = {
            control = control,
            action = action,
            heading = headingRow,
            band = band,
            headingHit = headingHit,
            title = title,
            detail = detail,
            replaces = replaces,
            top = y,
        }
    end
    self.previous = Widgets.button(pane, L.membersPrevious, 91, function()
        self.page = self.page - 1
        self:refresh()
    end)
    styled(self.previous)
    self.previous:SetPoint("BOTTOMLEFT", 0, 3)
    self.next = Widgets.button(pane, L.membersNext, 91, function()
        self.page = self.page + 1
        self:refresh()
    end)
    styled(self.next)
    self.next:SetPoint("BOTTOMLEFT", 186, 3)
    self.count = Theme.font(Theme.label(pane, "GameFontHighlightSmall", colors.muted), "meta")
    self.count:SetPoint("BOTTOMLEFT", 108, 10)
    pane:HookScript("OnHide", function()
        local service = self.core.upgrades
        if service.requestRecipients then
            service:requestRecipients(nil)
        end
    end)
    return self
end

function View:offerGear()
    local gear = self.core.gearOffers
    if self.gearDraft then
        self.gearStatus = gear:change(self.gearDraft.link)
        if self.gearStatus == "gearOfferPublished" then
            self.gearDraft = nil
        end
        self:refresh()
        return
    end
    self.picker:open(L.gearOfferChoose, function(query)
        return gear:choices(query)
    end, function(row)
        self.gearDraft, self.gearStatus = row, nil
        self:refresh()
    end, nil, L.gearOfferBagEmpty)
end

function View:actOnGear(row)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:verified() or core.gearOffers:find(row.owner, row.id, at) ~= row then
        return
    end
    if row.owner == core.character then
        self.gearStatus = core.gearOffers:change(row.variant, true)
        self:load("gear")
    else
        local member = core.roster.members[row.owner]
        local chat = core.platform.api.ChatFrameUtil
        if member and chat then
            core.platform:read(chat.SendTell, member.target)
        end
    end
end

function View:chooseItem()
    local seeds = {}
    for _, craft in ipairs(self.core.upgrades.crafted) do
        seeds[#seeds + 1] = craft.id
    end
    self.picker:open(L.pickerItem, function(query)
        return Catalog.items(self.core, query, seeds)
    end, function(row)
        self:compare(row.link or row.id, nil, self.recipient)
    end, nil, L.pickerItemsEmpty)
end

function View:drop()
    if not self.core:verified() then
        return false
    end
    local platform = self.core.platform
    local item = addon.UpgradeReader.cursorItem(platform)
    if not item then
        return false
    end
    platform:read(platform.api.ClearCursor)
    self:compare(item, nil, self.recipient)
    return true
end

function View:load(screen, deferRefresh)
    if not addon.pageAvailable("upgrades") then
        return
    end
    if self.itemDetail then
        self.itemDetail:close()
    end
    if screen ~= self.screen then
        self.entries, self.offerScan, self.pending, self.initial = nil, nil, nil, nil
    end
    if screen ~= "compare" then
        self.journalOrigin = nil
        if self.screen == "compare" then
            self.query, self.offer, self.recipient, self.origin = nil, nil, nil, nil
            self.recipientSnapshot, self.gearListing, self.mode, self.effectsOpen = nil, nil, nil, nil
            self.result, self.issue, self.candidate, self.effects, self.orderable = nil, nil, nil, nil, nil
        end
        self.selectedResult, self.compareSelection = nil, nil
    end
    self.screen, self.page, self.lastRevision, self.nextRefresh = screen, 1, nil, nil
    self.picker:close()
    if not deferRefresh then
        self:refresh()
    end
end

function View:compare(
    input,
    offer,
    recipient,
    origin,
    gearListing,
    selectedResult,
    recipientSnapshot,
    selection,
    journalOrigin
)
    if not addon.pageAvailable("upgrades") then
        return
    end
    self.journalOrigin = journalOrigin
    self.query, self.offer, self.recipient, self.origin =
        addon.trim(tostring(input or "")), offer, recipient, origin
    self.mode, self.effectsOpen = nil, nil
    self.compareSelection = selection
    self.selectedResult = selectedResult
    self.recipientSnapshot = recipientSnapshot
    self.gearListing = gearListing
    self.compareUntil = (self.core.platform:time() or 0) + 12
    self.comparison.pane:SetVerticalScroll(0)
    self:load("compare")
end

function View:journalAlternativeCurrent(entry, snapshot)
    local core = self.core
    local result = entry and entry.comparisonResult
    local log = core.platform.api.C_QuestLog

    return entry
        and entry.journalAlternative
        and entry.source
        and core:verified()
        and result
        and addon.Upgrade.isRecommendation(result)
        and core.upgrades:currentPersonalResult(result) == true
        and core.activities:currentRecommendation(snapshot, entry.source)
        and log
        and core.platform:read(log.IsOnQuest, entry.source.id) == true
end

function View:comparePersonalEntry(entry)
    local journalOrigin

    if entry.journalAlternative then
        local saved = self.personalProjection
        if not saved or not self:journalAlternativeCurrent(entry, saved.activity) then
            return
        end
        journalOrigin = { entry = entry, snapshot = saved.activity }
    end

    self:compare(
        entry.input,
        entry.offer,
        nil,
        entry.source,
        entry.gearListing,
        entry.comparisonResult or entry.comparison,
        nil,
        self.manualSelection,
        journalOrigin
    )
end

function View:openEntry(entry)
    if not entry or entry.section or entry.verification then
        return
    end
    if self.screen == "personal" then
        if
            self.manualSelection
            and (
                not Suggestions.activePilotCurrent(self.core.upgrades, self.inventory)
                or not self.core.upgrades:currentPersonalResult(
                    entry.comparisonResult or entry.comparison,
                    self.manualSelection
                )
            )
        then
            return
        end
        local result = entry.comparisonResult or entry.comparison
        if self.activeSlotPilot and result and result.contractVersion == 1 and self.personalProjection then
            self:openPersonalDetail(entry)
        else
            self:comparePersonalEntry(entry)
        end
    elseif self.screen == "gear" then
        self:compare(entry.listing.variant, nil, nil, nil, entry.listing, entry.comparison)
    elseif self.screen == "offers" then
        self:compare(entry.comparison.item.link or entry.item, entry, nil, nil, nil, entry.comparison)
    elseif self.screen == "crafts" then
        self.recipientItem = entry
        self:load("recipients")
    elseif self.screen == "recipients" then
        local input = self.recipientItem.link
        local result = self.core.upgrades:recipientComparison(input, entry)
        if result then
            self:compare(input, nil, entry, nil, nil, result, true)
        else
            self:refresh()
        end
    end
end

local function personalRowCurrent(view, entry)
    if entry and entry.verification then
        local scan, saved, member = view.inventory, view.personalProjection, personalMember(view.core)
        return view.core:ready()
            and not view.manualSelection
            and scan
            and scan == entry.verificationScan
            and not scan.worker
            and saved
            and saved.inventory == scan.rows
            and member
            and scan.level == member.level
            and Suggestions.pilotEpochCurrent(view.core.upgrades, scan)
    end
    local result = entry and (entry.comparisonResult or entry.comparison)
    return not result
        or (result.personalRevision == nil and not view.manualSelection)
        or view.core.upgrades:currentPersonalResult(result, view.manualSelection)
end

function View:openEntrySource(entry)
    if not entry or entry.verification then
        return
    end
    if entry.sourceChoices then
        return self:choosePersonalSource(entry)
    end
    if self.screen == "personal" and not personalRowCurrent(self, entry) then
        return
    end
    if entry.listing or entry.gearListing then
        self:actOnGear(entry.listing or entry.gearListing)
    elseif entry.source then
        if entry.journalAlternative then
            local saved = self.personalProjection
            if saved and self:journalAlternativeCurrent(entry, saved.activity) then
                self.openSource(entry.source, saved.activity)
            end
        else
            self.openSource(entry.source)
        end
    elseif entry.offer and self.core.upgrades:canOrder(entry.offer) then
        self.openOrder(entry.offer)
    else
        self:openEntry(entry)
    end
end

local function sourceCaption(source)
    return source.kind == "quest" and L.upgradeViewQuest or L.upgradeViewDungeon
end

local function actionCaption(entry)
    return entry.gearListing and L.recipeContact
        or entry.source and sourceCaption(entry.source)
        or entry.offer and L.craftPersonalWith
end

local function sourceChoice(route)
    local action = route.action
    if not action then
        return
    end
    if action.gearListing and action.member then
        return { name = L.upgradeContactSource:format(action.member), action = action }
    elseif action.offer and action.offer.member then
        return {
            name = L.upgradeArtisanSource:format(action.offer.member, action.offer.recipe),
            action = action,
        }
    elseif route.kind == "dungeon" and action.source and action.source.name then
        return { name = action.source.name, action = action }
    elseif route.kind == "quest" and action.source and action.source.name then
        if action.journalAlternative and action.comparisonResult then
            return { name = action.source.name, action = action }
        end
        -- Only the catalogue quests with a verified choice and a turn-in veto
        -- can take the guarded shortcut from the grouped equipment row.
        for _, evidence in ipairs(route.evidence) do
            if evidence.data and evidence.data.questID == action.source.id then
                return { name = action.source.name, action = action, questID = action.source.id }
            end
        end
    end
end

function View:personalSourceCurrent(entry, saved, kind, projection)
    local core = self.core
    if
        not entry
        or not core:verified()
        or self.screen ~= "personal"
        or not self.pane:IsShown()
        or self.pane.IsVisible and not self.pane:IsVisible()
        or self.personalProjection ~= saved
        or self.pilotKind ~= kind
        or self.pilotProjection ~= projection
        or not Suggestions.activePilotCurrent(core.upgrades, self.inventory)
    then
        return false
    end
    for _, row in pairs(self.visible or {}) do
        if row == entry then
            return true
        end
    end
    return false
end

function View:dispatchPersonalSource(entry, choice, saved, kind, projection)
    if not choice or not self:personalSourceCurrent(entry, saved, kind, projection) then
        return
    end
    local core, action = self.core, choice.action
    if action.journalAlternative and not self:journalAlternativeCurrent(action, saved.activity) then
        return
    end
    if action.gearListing then
        self:actOnGear(action.gearListing)
    elseif action.offer then
        if core.upgrades:canOrder(action.offer) then
            self.openOrder(action.offer)
        end
    elseif
        action.source
        and core.activities:currentRecommendation(saved.activity, action.source)
        and (not choice.questID or addon.RewardEquipmentReader.rewardQuestAvailable(core, choice.questID))
    then
        self.openSource(action.source, saved.activity)
    end
end

function View:openPersonalDetail(entry)
    local saved, kind, projection = self.personalProjection, self.pilotKind, self.pilotProjection
    local scan, service, selection, page = self.inventory, self.core.upgrades, self.manualSelection, self.page
    local result = entry.comparisonResult or entry.comparison
    local function current(e, s, r)
        return e == entry
            and s == saved
            and r == result
            and (e.comparisonResult or e.comparison) == r
            and self.core.upgrades == service
            and self.inventory == scan
            and scan ~= nil
            and not scan.worker
            and not self.initial
            and type(scan.rows) == "table"
            and saved.inventory == scan.rows
            and saved.selection == selection
            and scan.selection == selection
            and self.manualSelection == selection
            and self.page == page
            and self:personalSourceCurrent(entry, saved, kind, projection)
            and service:currentPersonalResult(r, selection) == true
    end
    local function visibleChoice(route)
        if selection or not route or not route.action then
            return
        end
        for _, choice in ipairs(entry.sourceChoices or {}) do
            if choice.route == route and choice.action == route.action then
                return choice
            end
        end
        if not entry.sourceChoices and route.action == entry and (not kind or kind == route.kind) then
            return sourceChoice(route)
        end
    end
    if not current(entry, saved, result) then
        return false
    end
    if not self.itemDetail then
        self.itemDetail = addon.UpgradeItemDetailView.new(self.core.platform, self.pane)
    end
    self.itemDetail.platform = self.core.platform
    return self.itemDetail:open(entry, saved, {
        isCurrent = current,
        canRoute = function(route)
            return visibleChoice(route) ~= nil
        end,
        onRoute = function(route, e, s, r)
            if not current(e, s, r) then
                return
            end
            self:dispatchPersonalSource(entry, visibleChoice(route), saved, kind, projection)
        end,
        onCompare = function(e, s, r)
            if not current(e, s, r) then
                return
            end
            self.itemDetail:close()
            self:comparePersonalEntry(entry)
        end,
    })
end

function View:choosePersonalSource(entry)
    local choices = entry.sourceChoices
    local saved, kind, projection = self.personalProjection, self.pilotKind, self.pilotProjection
    local function choose(choice)
        self:dispatchPersonalSource(entry, choice, saved, kind, projection)
    end
    if #choices == 1 then
        choose(choices[1])
    else
        self.picker:open(L.upgradeChooseSource, function(query)
            local matches = {}
            query = query:lower()
            for _, choice in ipairs(choices) do
                if choice.name:lower():find(query, 1, true) then
                    matches[#matches + 1] = choice
                end
            end
            return matches
        end, choose)
    end
end

local function personalPages(owned, acquire, size, pilotRows, pilotNotes, verificationRows)
    local pages, page = {}, {}
    local function append(caption, rows)
        if #rows == 0 then
            return
        end
        if #page >= size - 1 then
            page = {}
        end
        for index, row in ipairs(rows) do
            if #page == size then
                page = {}
            end
            if index == 1 or #page == 0 then
                if #page == 0 then
                    pages[#pages + 1] = page
                end
                page[#page + 1] = { section = caption }
            end
            page[#page + 1] = row
        end
    end
    for _, pilotRow in ipairs(pilotRows or {}) do
        append(pilotRow.heading, pilotRow.rows)
    end
    append(L.upgradeAvailableNow, owned)
    append(L.upgradeToAcquire, acquire)
    for _, group in ipairs(verificationRows or {}) do
        append(group.heading, group.rows)
    end
    for _, note in ipairs(pilotNotes or {}) do
        if #page == size then
            page = {}
        end
        if #page == 0 then
            pages[#pages + 1] = page
        end
        page[#page + 1] = { section = note }
    end
    return pages
end

function View:readPersonal(service, now)
    local profiles = self.activeSlotPilot and self.core.profiles
    local build = profiles and profiles.buildSnapshot
    if profiles and profiles.buildTransition then
        self.inventory, self.personalProjection, self.pilotProjection = nil, nil, nil
        self.initial, self.pending = nil, nil
        return
    end
    local selection = self.manualSelection
    self.inventory = Suggestions.inventory(service, self.inventory, now, self.activeSlotPilot, selection)
    local activity, activityLoading
    if not selection then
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
    local inventory, offers = self.inventory.rows, not selection and self.personalOffers or nil
    local shared = not selection and self.gearScan and self.gearScan.rows or nil
    local saved = self.personalProjection
    if
        self.activeSlotPilot
        and saved
        and (
            saved.build ~= build
            or saved.selection ~= selection
            or selection and saved.inventory ~= inventory
        )
    then
        self.personalProjection, self.pilotProjection, saved = nil, nil, nil
    end
    local scanning = self.inventory.worker
        or activityLoading
        or not selection and self.personalOfferScan
        or not selection and self.gearScan and self.gearScan.worker
    self.initial = not saved and scanning and L.upgradePersonalReading or nil
    if
        not self.initial
        and (
            not saved
            or saved.inventory ~= inventory
            or saved.activity ~= activity
            or saved.offers ~= offers
            or saved.shared ~= shared
        )
    then
        local pilot = inventory and inventory.pilot
        local owned, acquire, sourceGroups, pages
        if selection then
            owned, acquire = Suggestions.manualRows(service, inventory, selection), {}
            pages = personalPages(
                {},
                {},
                self.pageSize - 1,
                { { heading = L.upgradeManualEstimates, rows = owned } }
            )
        else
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
                end
            )
            pages = personalPages(owned, acquire, self.pageSize - 1)
        end
        saved = {
            inventory = inventory,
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
        self.personalProjection = saved
    end
    self.pending = (scanning or self.inventory.retry or self.personalOffersRetry) and 1 or 0
    self.nextRefresh = now + (scanning and 0.5 or 2)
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
        self.entries = service.crafted
    end
end

function View:renderComparison()
    local hasEffects = self.effects and #self.effects > 0
    local issue = self.issue
    if
        issue == "upgradeLoading"
        and not self.recipientSnapshot
        and (self.core.platform:time() or 0) >= (self.compareUntil or 0)
    then
        issue = "upgradeItemUnreadable"
    end
    self.comparison:render(
        self.result,
        self.candidate,
        issue,
        self.recipient,
        self.effectsOpen and self.effects
    )
    self.effectButton:SetShown(hasEffects == true)
    Theme.setText(self.effectButton, self.effectsOpen and L.upgradeHideEffects or L.upgradeEffects)
end

local function verificationText(entry)
    local routes = {}
    for _, source in ipairs(entry.verification.sources) do
        local instance = source.dungeon and addon.DungeonData.instances[source.dungeon]
        local kind = instance and instance.names[1] or L.upgradePilotSourceKinds[source.kind]
        routes[#routes + 1] = Widgets.display(kind) .. " · " .. Widgets.display(source.name)
    end
    return L.rewardVerify .. " · " .. Widgets.display(entry.verification.name),
        table.concat(routes, " / "),
        L.rewardUnconfirmedComparison
end

local function personalText(entry, service, selection)
    if entry.verification then
        return verificationText(entry)
    end
    local result = entry.comparisonResult or entry.comparison
    if entry.pilotSources then
        local labels, requirements, shownKinds, sourceDetails = {}, {}, {}, {}
        for _, route in ipairs(entry.pilotSources) do
            shownKinds[route.kind] = true
            local kind = L.upgradePilotSourceKinds[route.kind]
            if route.kind == "dungeon" then
                local instance = addon.DungeonData.instances[route.data.dungeon]
                kind = instance and instance.names[1] or kind
            elseif route.kind == "bank" then
                local at = route.data.observedAt
                kind = at and L.upgradeBankCopy:format(addon.CalendarDate.formatRome(at))
                    or L.upgradeBankUncertain
            end
            if kind then
                labels[#labels + 1] = Widgets.display(kind)
            end
            if route.kind ~= "bags" and route.kind ~= "bank" then
                requirements[#requirements + 1] = Widgets.display(route.data.name or kind or "")
                    .. " · "
                    .. L.rewardSourceState[route.state]
                    .. " · "
                    .. (L.rewardEffort[route.effort] or L.rewardUnknownEffort)
                for _, text in ipairs(addon.RewardEquipmentView.sourceLines(route)) do
                    sourceDetails[#sourceDetails + 1] = text
                end
            end
        end
        for _, choice in ipairs(entry.sourceChoices or {}) do
            local kind = choice.route.kind
            if not shownKinds[kind] then
                labels[#labels + 1] = sourceKindCaption(kind)
                shownKinds[kind] = true
            end
        end
        for _, label in ipairs(P.labels(result)) do
            labels[#labels + 1] = label
        end
        return P.gain(result) .. " · " .. Widgets.display(result.item.name),
            table.concat(labels, " · "),
            table.concat(requirements, " / "),
            #sourceDetails > 0 and sourceDetails or nil
    end
    local source
    if entry.source then
        source = Widgets.display(entry.source.name)
    elseif entry.offer then
        source = Widgets.display(entry.offer.member)
    elseif entry.member then
        source = L.gearOfferedBy:format(Widgets.display(entry.member))
    elseif entry.kind == "bank" then
        source = entry.observedAt
                and L.upgradeBankCopy:format(addon.CalendarDate.formatRome(entry.observedAt))
            or L.upgradeBankUncertain
    else
        source = L.upgradeBagCopy
    end
    local slot = P.metric(result) == "capacity" and L.upgradeBagSlot
        or L.equipmentSlots[result.slot]
        or L.upgradeUnknownSlot
    if
        (entry.comparisonResult or entry.offer or entry.gearListing or result.personalRevision ~= nil)
        and (
            selection and not service:currentPersonalResult(result, selection)
            or not selection and P.personalStale(result, service)
        )
    then
        return L.comparisonUpdating
            .. " · "
            .. (result.item.name and Widgets.display(result.item.name) or L.pickerUnknownItem),
            source,
            ""
    end
    local change = P.gain(result)
    local labels = P.labels(result)
    labels[#labels + 1] = slot
    labels[#labels + 1] = source
    return change .. " · " .. (result.item.name and Widgets.display(result.item.name) or L.pickerUnknownItem),
        table.concat(labels, " · "),
        L.upgradeReplaces:format(P.replaced(result))
end

function View:entryText(entry)
    local result = entry.comparison
    if self.screen == "gear" then
        local name = entry.item and Widgets.display(entry.item.name) or L.pickerUnknownItem
        if entry.own then
            return L.gearOwnRow:format(name)
        end
        local stale = P.personalStale(result, self.core.upgrades)
        local parts =
            { name, Widgets.display(entry.member), stale and L.comparisonUpdating or P.gain(result) }
        if not stale then
            for _, label in ipairs(P.labels(result)) do
                if label ~= "" then
                    parts[#parts + 1] = label
                end
            end
        end
        return table.concat(parts, " · ")
    elseif self.screen == "offers" then
        local stale = P.personalStale(result, self.core.upgrades)
        local parts = {
            Widgets.display(result.item.name),
            Widgets.display(entry.member),
            stale and L.comparisonUpdating or P.gain(result),
        }
        if not stale then
            for _, label in ipairs(P.labels(result)) do
                if label ~= "" then
                    parts[#parts + 1] = label
                end
            end
        end
        return table.concat(parts, " · ")
    elseif self.screen == "recipients" then
        local parts = { Widgets.display(entry.member) }
        if entry.rankLevel ~= nil then
            parts[#parts + 1] = L.upgradeRecipientLevel:format(entry.rankLevel)
            parts[#parts + 1] = entry.rankMethod == "relative" and L.upgradeRecipientRelative
                or L.upgradeRecipientEvidence
            if entry.rankMethod == "relative" then
                parts[#parts + 1] =
                    L.upgradeRecipientPercent:format(P.number(entry.rankRelative * 100, 2, true))
            end
            for _, label in ipairs(P.labels(result)) do
                if label ~= "" then
                    parts[#parts + 1] = label
                end
            end
        else
            parts[#parts + 1] = L.upgradeRecipientUnclassified
        end
        return table.concat(parts, " · ")
    end
    local item = self.source:resolve(entry.link, false)
    return Widgets.display(item and item.name or L.pickerUnknownItem)
end

local function samePilotComparison(existing, comparison)
    local identity = comparison.item and comparison.item.identity
    return identity
        and existing
        and existing.item
        and existing.item.identity == identity
        and existing.slot == comparison.slot
        and P.metric(existing) == P.metric(comparison)
end

local function personalSourceKey(result)
    return ("%s/%s/%s"):format(result.item.identity, result.slot, result.comparisonMetric)
end

local function sameDisplayedComparison(existing, result)
    return samePilotComparison(existing, result)
        and P.gain(existing) == P.gain(result)
        and P.replaced(existing) == P.replaced(result)
        and table.concat(P.labels(existing), "\n") == table.concat(P.labels(result), "\n")
end

local function verificationDuplicate(pilot, entry)
    local result = entry.comparisonResult or entry.comparison
    if
        not result
        or result.contractVersion ~= 1
        or result.comparisonMetric ~= "score"
        or result.simulation
        or not result.item
        or not (result.partial or result.deltaPartial or result.dataConfidence ~= "observed")
    then
        return false
    end
    local group = pilot[result.slot]
    return group and group.verificationIndex and group.verificationIndex[result.item.identity] ~= nil
end

local function projectedLegacy(rows, kind, covered, pilot)
    local projected = {}
    for _, entry in ipairs(rows) do
        if
            (not kind or entry.kind == kind)
            and not (covered and covered[entry])
            and not (pilot and verificationDuplicate(pilot, entry))
        then
            projected[#projected + 1] = entry
        end
    end
    return #projected == #rows and rows or projected
end

function View:personalPilotPages(saved)
    local service = self.core.upgrades
    if
        self.manualSelection
        and (
            not saved
            or saved.selection ~= self.manualSelection
            or not self.inventory
            or self.inventory.selection ~= self.manualSelection
            or not Suggestions.activePilotCurrent(service, self.inventory)
        )
    then
        self.pilotKinds, self.pilotKind, self.pilotProjection = nil, nil, nil
        return {}
    end
    local pilot = saved and saved.pilot
    if
        not pilot
        and saved
        and self.activeSlotPilot
        and Suggestions.activePilotCurrent(service, self.inventory)
    then
        -- Offers need not have an entry in the indexed catalogue.
        for _, group in ipairs(saved.sourceGroups or {}) do
            for _, route in ipairs(group.routes) do
                if route.kind == "artisan" then
                    pilot = {}
                    break
                end
            end
            if pilot then
                break
            end
        end
    end
    if not pilot or not Suggestions.activePilotCurrent(service, self.inventory) then
        self.pilotKinds, self.pilotKind, self.pilotProjection = nil, nil, nil
        if not pilot then
            return saved and saved.pages
        end
        -- Do not let inventory copies derived from a retired catalogue
        -- comparison reappear while the personal worker catches up.
        if not saved.stalePages then
            local owned = {}
            for _, entry in ipairs(saved.owned) do
                if not entry.catalogueCopy and not verificationDuplicate(pilot, entry) then
                    owned[#owned + 1] = entry
                end
            end
            saved.stalePages =
                personalPages(owned, projectedLegacy(saved.acquire, nil, nil, pilot), self.pageSize - 1)
        end
        return saved.stalePages
    end
    local scan = self.inventory
    local member = personalMember(self.core)
    local verificationCurrent = saved.inventory
        and saved.inventory.hasVerification
        and (
            self.core:ready()
            and not self.manualSelection
            and not scan.worker
            and saved.inventory == scan.rows
            and member ~= nil
            and scan.level == member.level
        )
    if
        not self.pilotProjection
        or self.pilotProjection.saved ~= saved
        or self.pilotProjection.kind ~= self.pilotKind
        or self.pilotProjection.verificationCurrent ~= verificationCurrent
    then
        local kinds, inventoryIndex, sourceIndex = {}, {}, {}
        for _, entry in ipairs(saved.owned) do
            if not verificationDuplicate(pilot, entry) then
                kinds[entry.kind] = true
            end
            local result = entry.comparison
            local _, variant = addon.Order.item(entry.input)
            if
                variant
                and result.item
                and variant == result.item.identity
                and service:currentPersonalResult(result, self.manualSelection)
            then
                local key = personalSourceKey(result)
                local copies = inventoryIndex[key] or {}
                copies[entry.kind] = entry
                inventoryIndex[key] = copies
            end
        end
        for _, group in ipairs(saved.sourceGroups or {}) do
            local choices = {}
            for _, route in ipairs(group.routes) do
                local choice = sourceChoice(route)
                if choice then
                    choice.route = route
                    choices[#choices + 1] = choice
                    if route.kind == "artisan" then
                        kinds.artisan = true
                    end
                end
            end
            sourceIndex[group.key] = choices
        end
        for _, slot in ipairs(Suggestions.pilotSlots) do
            if verificationCurrent then
                for _, option in ipairs(pilot[slot] and pilot[slot].verificationOptions or {}) do
                    for _, source in ipairs(option.sources) do
                        kinds[source.kind] = true
                    end
                end
            end
            for _, variant in ipairs(pilot[slot] and pilot[slot].cache or {}) do
                local result = variant.comparison
                if result and service:currentPersonalResult(result, self.manualSelection) then
                    for _, route in ipairs(variant.sources) do
                        kinds[route.kind] = true
                    end
                    for _, choice in ipairs(sourceIndex[personalSourceKey(result)] or {}) do
                        kinds[choice.route.kind] = true
                    end
                end
            end
        end
        self.pilotKinds = kinds
        if self.pilotKind and not kinds[self.pilotKind] then
            self.pilotKind = nil
        end
        local kind = self.pilotKind
        local entries, notes, covered, verificationRows, artisanEmitted = {}, {}, {}, {}, {}
        local diagnostic = addon.debugBuild and saved.inventory and saved.inventory.pilotDiagnostic and {}
        for _, slot in ipairs(Suggestions.pilotSlots) do
            local group = pilot[slot]
            if group then
                local options, emitted = {}, {}
                local function append(rows, additional)
                    for _, row in ipairs(rows) do
                        if #options == 3 then
                            break
                        end
                        local result = row.comparison
                        if result and service:currentPersonalResult(result, self.manualSelection) then
                            local key = personalSourceKey(result)
                            local choices, source = {}, nil
                            for _, choice in ipairs(sourceIndex[key] or {}) do
                                if not kind or choice.route.kind == kind then
                                    choices[#choices + 1] = choice
                                    source = source or choice.action.source
                                end
                            end
                            if not emitted[key] and (not additional or #choices > 0) then
                                emitted[key] = true
                                if kind == "artisan" then
                                    artisanEmitted[key] = true
                                end
                                for _, choice in ipairs(choices) do
                                    local action = choice.action
                                    local existing = action.comparisonResult or action.comparison
                                    if sameDisplayedComparison(existing, result) then
                                        covered[action] = true
                                    end
                                end
                                local pilotSources = additional and {} or row.sources
                                local copies = inventoryIndex[key]
                                for _, route in ipairs(pilotSources) do
                                    local copy = copies and copies[route.kind]
                                    if
                                        copy
                                        and sameDisplayedComparison(copy.comparison, result)
                                        and (route.kind ~= "bank" or copy.observedAt == route.data.observedAt)
                                    then
                                        covered[copy] = true
                                    end
                                end
                                options[#options + 1] = {
                                    input = result.item.link,
                                    comparisonResult = result,
                                    pilotSources = pilotSources,
                                    source = source,
                                    sourceChoices = #choices > 0 and choices or nil,
                                }
                            end
                        end
                    end
                end
                local projected = addon.RewardEquipment.project(group.cache, kind)
                append(projected.slots[slot] or {})
                append(projected.verify)
                if kind and #options < 3 then
                    -- An actionable route from Attività, Gilda or Artigiani
                    -- may not have an equivalent route in the catalogue.
                    local all = addon.RewardEquipment.project(group.cache)
                    append(all.slots[slot] or {}, true)
                    append(all.verify, true)
                end
                local equipped = group.equipped
                local current = L.rewardUnknownItem
                if equipped == false then
                    current = L.rewardEmptySlot
                elseif type(equipped) == "table" and equipped.name then
                    current = equipped.name
                end
                local heading = L.upgradePilotCurrent:format(L.equipmentSlots[slot], Widgets.display(current))
                if diagnostic then
                    diagnostic[slot] = {
                        options = #options,
                        current = #options > 0 and "shown" or "shown_no_options",
                    }
                end
                local verify = {}
                if verificationCurrent then
                    for _, option in ipairs(group.verificationOptions or {}) do
                        local sources = {}
                        for _, source in ipairs(option.sources) do
                            if not kind or source.kind == kind then
                                sources[#sources + 1] = source
                            end
                        end
                        if #sources > 0 then
                            verify[#verify + 1] = {
                                verification = {
                                    id = option.id,
                                    name = option.name,
                                    identity = option.identity,
                                    sources = sources,
                                },
                                verificationScan = scan,
                            }
                        end
                    end
                end
                if #verify > 0 then
                    verificationRows[#verificationRows + 1] =
                        { heading = heading .. " · " .. L.rewardVerify, rows = verify }
                end
                if #options > 0 then
                    entries[#entries + 1] = { heading = heading, rows = options }
                elseif #verify == 0 then
                    notes[#notes + 1] = not kind and group.state and (heading .. " · " .. L[group.state])
                        or heading
                end
            end
        end
        local owned = projectedLegacy(saved.owned, kind, covered, pilot)
        local acquire = projectedLegacy(saved.acquire, kind, covered, pilot)
        if kind == "artisan" then
            -- Project already measured offers even without a catalogue match or
            -- when another source won the legacy per-ID acquisition list.
            acquire = {}
            for _, group in ipairs(Suggestions.projectSources(saved.sourceGroups or {}, kind)) do
                if not artisanEmitted[group.key] and service:currentPersonalResult(group.comparison) then
                    local choices = {}
                    for _, choice in ipairs(sourceIndex[group.key] or {}) do
                        if choice.route.kind == kind then
                            choices[#choices + 1] = choice
                        end
                    end
                    if #choices > 0 then
                        acquire[#acquire + 1] = {
                            input = group.comparison.item.link,
                            comparisonResult = group.comparison,
                            pilotSources = {},
                            sourceChoices = choices,
                        }
                    end
                end
            end
        end
        self.pilotProjection = {
            saved = saved,
            kind = kind,
            diagnostic = diagnostic,
            verificationCurrent = verificationCurrent,
            pages = (
                #entries > 0
                or #notes > 0
                or #verificationRows > 0
                or owned ~= saved.owned
                or acquire ~= saved.acquire
            )
                    and personalPages(owned, acquire, self.pageSize - 1, entries, notes, verificationRows)
                or saved.pages,
        }
    end
    return self.pilotProjection.pages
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
                and projection.kind == self.pilotKind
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
    local kinds = {
        bags = true,
        bank = true,
        dungeon = true,
        quest = true,
        event = true,
        craft = true,
        reputation = true,
        guild = true,
        artisan = true,
    }
    local filter = presentation
            and (not projection.kind and "all" or kinds[projection.kind] and projection.kind)
        or "not_captured"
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
        self.inventory, self.personalProjection, self.pilotProjection = nil, nil, nil
        self.initial, self.pending = nil, nil
        self:refreshList()
    elseif
        self.manualSelection
        and self.personalProjection
        and not Suggestions.activePilotCurrent(self.core.upgrades, self.inventory)
    then
        self.personalProjection, self.pilotProjection = nil, nil
        self:refreshList()
    elseif
        self.pilotProjection and not Suggestions.activePilotCurrent(self.core.upgrades, self.inventory)
    then
        self.pilotProjection = nil
        self:refreshList()
    elseif self.itemDetail and self.itemDetail.pane:IsShown() then
        self.itemDetail:refresh()
    end
end

local function updatingPersonalTitle(entry)
    local result = entry.comparisonResult or entry.comparison
    return L.comparisonUpdating
        .. " · "
        .. (result.item.name and Widgets.display(result.item.name) or L.pickerUnknownItem)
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
            if entry.verification then
                self.pilotProjection = nil
                self:refreshList()
                return
            end
            Theme.setText(row.title, updatingPersonalTitle(entry))
            Theme.setText(row.replaces, "")
        end
    end
    if self.itemDetail and self.itemDetail.pane:IsShown() then
        self.itemDetail:refresh()
    end
end

function View:refreshList()
    local entries, size = self.entries or {}, self.pageSize
    local personal = self.screen == "personal"
    local buildPending = personal and self.activeSlotPilot and self.core.profiles.buildTransition
    local pageRows = buildPending and {} or personal and self:personalPilotPages(self.personalProjection)
    if self.pilotSourceMenu then
        self.pilotSourceMenu:SetShown(
            personal and not buildPending and self.pilotKinds and next(self.pilotKinds) ~= nil or false
        )
        Picker.caption(
            self.pilotSourceMenu,
            L.upgradePilotSources:format(sourceKindCaption(self.pilotKind) or L.rewardEquipmentAllSources)
        )
    end
    local pages = math.max(1, pageRows and #pageRows or math.ceil(#entries / size))
    self.page = math.max(1, math.min(self.page, pages))
    local offset = pageRows and 0 or (self.page - 1) * size
    if pageRows then
        entries = pageRows[self.page] or {}
    end
    if self.initial then
        entries = {}
    end
    self.visible = {}
    local loading = (self.pending or 0) > 0
    local caption = L.upgradeListTitles[self.screen] or L.upgradePersonalIntro
    if buildPending then
        caption = L.upgradeActiveBuildUpdating
    elseif loading then
        caption = personal and L.upgradePersonalReading or L.upgradeLoading
    elseif #entries == 0 then
        caption = personal and (self.activeSlotPilot and L.upgradePilotEmpty or L.upgradePersonalEmpty)
            or L.upgradeEmpty
    end
    if self.screen == "gear" then
        caption = not self.core.gearOffers.outbox and L.gearOffersUnavailable
            or self.gearStatus and L[self.gearStatus]
            or self.gearDraft and L.gearOfferConfirm:format(Widgets.display(self.gearDraft.name))
            or #entries == 0 and not loading and L.gearOffersEmpty
            or caption
    end
    if personal and self.manualSelection and not buildPending and not loading then
        caption = #entries == 0 and L.upgradeManualEmpty or L.upgradeManualAdvice
    end
    Theme.setText(self.tip, self.initial and "" or caption)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.previous:SetShown(pages > 1 and not self.initial)
    self.next:SetShown(pages > 1 and not self.initial)
    self.count:SetShown(pages > 1 and not self.initial)
    Theme.setText(self.count, L.membersPage:format(self.page, pages))
    for index, row in ipairs(self.rows) do
        local top = (personal and -86 or -82) - (index - 1) * (personal and 42 or 31)
        if row.top ~= top or row.personal ~= personal then
            row.top, row.inset, row.personal = top, nil, personal
            row.heading:ClearAllPoints()
            row.heading:SetPoint("TOPLEFT", 3, top - 2)
            row.heading:SetPoint("TOPRIGHT", -4, top - 2)
            row.heading:SetHeight(personal and 38 or 27)
            row.action:SetPoint("TOPRIGHT", -4, top - 2)
            row.control:SetHeight(personal and 38 or 27)
        end
        local entry = entries[offset + index]
        if personal and entry and entry.verification and not personalRowCurrent(self, entry) then
            entry = nil
        end
        local updating = personal and not personalRowCurrent(self, entry)
        self.visible[index] = entry
        local verificationEntry = entry and entry.verification and entry or nil
        if
            row.verificationEntry
            and row.verificationEntry ~= verificationEntry
            and GameTooltip
            and GameTooltip:IsOwned(row.control)
        then
            GameTooltip:Hide()
        end
        row.verificationEntry = verificationEntry
        row.control.sourceDetails, row.control.verificationText = nil, nil
        local isEntry = entry ~= nil and not entry.section
        local item = isEntry
                and not entry.verification
                and (personal and (entry.comparisonResult or entry.comparison).item or self.screen == "gear" and entry.item or self.screen == "offers" and entry.comparison.item)
            or nil
        if row.iconItem ~= item then
            row.iconItem = item
            Widgets.setItem(row.control, item and item.id, item and item.link)
        end
        row.heading:SetShown(entry ~= nil and not isEntry)
        row.band:SetShown(entry ~= nil and not isEntry)
        row.headingHit:SetShown(personal and entry ~= nil and not isEntry)
        row.control:SetShown(isEntry)
        if isEntry and entry.verification then
            if not row.verificationDisabled then
                row.control:SetEnabled(false)
                row.verificationDisabled = true
            end
        elseif row.verificationDisabled then
            row.control:SetEnabled(true)
            row.verificationDisabled = nil
        end
        local action = isEntry
            and (
                entry.listing and (entry.own and L.recipeCancel or L.recipeContact)
                or personal
                    and (entry.sourceChoices and (#entry.sourceChoices > 1 and L.upgradeChooseSource or actionCaption(
                        entry.sourceChoices[1].action
                    )) or actionCaption(entry))
            )
        row.action:SetShown(not not action)
        if isEntry then
            local inset = action and 134 or 4
            if row.inset ~= inset then
                Widgets.span(row.control, self.pane, 0, row.top, inset)
                row.inset = inset
            end
            row.control.label:SetShown(not personal)
            row.title:SetShown(personal)
            row.detail:SetShown(personal)
            row.replaces:SetShown(personal)
            if personal then
                local title, detail, replaces, sourceDetails =
                    personalText(entry, self.core.upgrades, self.manualSelection)
                row.control.sourceDetails = sourceDetails
                if entry.verification then
                    row.control.verificationText = table.concat({ title, detail, replaces }, "\n")
                end
                Theme.setText(
                    row.title,
                    updating and updatingPersonalTitle(entry)
                        or self.manualSelection and L.upgradeManualEstimateRow:format(title)
                        or title
                )
                Theme.setText(row.detail, detail)
                Theme.setText(row.replaces, updating and "" or replaces)
            else
                Theme.setText(row.control, self:entryText(entry))
            end
            if action then
                Theme.setText(row.action, action)
            end
        elseif entry then
            if
                row.heading:GetText() ~= entry.section
                and GameTooltip
                and GameTooltip:IsOwned(row.headingHit)
            then
                GameTooltip:Hide()
            end
            Theme.setText(row.heading, entry.section)
        end
    end
    if self.itemDetail and self.itemDetail.pane:IsShown() then
        self.itemDetail:refresh()
    end
end

function View:refresh()
    if not addon.pageAvailable("upgrades") then
        return
    end
    local service = self.core.upgrades
    if self.source and self.source ~= service then
        self:clearPersonalSelection()
        self.compareSelection, self.autoSnapshot, self.autoName = nil, nil, nil
        self.inventory, self.personalOfferScan, self.personalOffers, self.personalProjection =
            nil, nil, nil, nil
        self.personalOffersRevision, self.personalOffersRetry = nil, nil
        self.offerScan, self.query, self.recipient, self.offer, self.origin = nil, nil, nil, nil, nil
        self.selectedResult, self.recipientSnapshot = nil, nil
        self.gearScan, self.gearDraft, self.gearListing, self.gearStatus = nil, nil, nil, nil
        self.screen, self.page = "personal", 1
    end
    local ready = self.core:verified()
    local selection = self.manualSelection
    local member = selection and ready and personalMember(self.core)
    if
        selection
        and ready
        and (not member or selection.owner ~= self.core.character or selection.classID ~= member.classID)
    then
        self:clearPersonalSelection()
        self.compareSelection = nil
        if self.screen == "compare" then
            self.screen = "personal"
        end
    end
    local request = ready
        and self.pane:IsShown()
        and (not self.pane.IsVisible or self.pane:IsVisible())
        and (
            self.screen == "recipients" and self.recipientItem.link
            or self.screen == "compare" and self.recipientSnapshot and self.query
        )
    if service.requestRecipients then
        service:requestRecipients(request or nil)
    end
    local compare = ready and self.screen == "compare"
    local gear = ready and self.screen == "gear"
    local now = self.core.platform:time() or 0
    self.backButton:SetShown(self.screen ~= "personal")
    self.gearManage:SetShown(ready and self.screen == "personal" and self.core.gearOffers.outbox ~= nil)
    self.gearAction:SetShown(gear and self.core.gearOffers.outbox ~= nil)
    self.gearCancel:SetShown(gear and self.gearDraft ~= nil)
    Theme.setText(self.gearAction, self.gearDraft and L.gearOfferPublish or L.gearOfferChoose)
    self.compareButton:SetShown(compare)
    self.tip:SetShown(not compare)
    self.comparison.pane:SetShown(compare)
    if not ready then
        Theme.setText(self.tip, L.craftWaitingRoster)
    else
        local bagChanged = self.lastBagRevision ~= service.bagRevision
        local due = now >= (self.nextRefresh or 0)
        local recipientInput = self.screen == "recipients"
                and self.entries
                and #self.entries > 0
                and self.recipientItem.link
            or compare and self.recipientSnapshot and self.result and self.query
        local recipientExpired = recipientInput
            and not service:recipientCurrent(service.recipientResults[recipientInput], recipientInput)
        local bagPage = self.screen == "personal"
            or self.screen == "offers"
            or gear
            or (compare and self.query ~= nil)
        if
            self.source ~= service
            or self.lastRevision ~= service.revision
            or self.lastOwner ~= self.core.character
            or (bagChanged and bagPage)
            or recipientExpired
            or (
                due
                and (
                    self.screen == "personal"
                    or gear
                    or self.screen == "recipients"
                    or (compare and self.recipientSnapshot)
                    or ((self.pending or 0) > 0 and not compare)
                    or (
                        compare
                        and (self.issue == "upgradeLoading" or self.result and self.result.item.weapon)
                    )
                )
            )
        then
            self:read()
        end
    end
    local compareReading = compare
        and self.issue == "upgradeLoading"
        and (self.recipientSnapshot or now < (self.compareUntil or 0))
    self.comparison.pane:SetShown(compare and not compareReading)
    self.loading:set(compareReading and L.upgradeLoading or ready and not compare and self.initial or nil)
    self.modeMenu:SetShown(
        compare
            and not self.recipientSnapshot
            and self.query ~= nil
            and self.query ~= ""
            and (not self.result or P.metric(self.result) ~= "capacity")
    )
    self.modeMenu:SetEnabled(not self.compareSelection)
    Picker.caption(
        self.modeMenu,
        self.compareSelection and L.upgradeManualNamed:format(self.compareSelection.name)
            or L.upgradeModes[self.mode or "auto"]
    )
    self.orderButton:SetShown(compare and self.orderable == true)
    self.effectButton:SetShown(compare and self.effects ~= nil and #self.effects > 0)
    local listing = self.gearListing
    local at = listing and self.core.platform:serverTime()
    local liveListing = compare and at and self.core.gearOffers:find(listing.owner, listing.id, at) == listing
    self.sourceButton:SetShown(compare and (self.origin ~= nil or liveListing == true))
    if compare and self.origin then
        Theme.setText(self.sourceButton, sourceCaption(self.origin))
    elseif liveListing then
        Theme.setText(
            self.sourceButton,
            listing.owner == self.core.character and L.recipeCancel or L.recipeContact
        )
    end
    if self.pilotBuildMenu then
        local caption = ready and self:manualCaption() or L.upgradeAutomaticBuildUnknown
        if
            self.pilotBuildMenu.selection ~= caption
            and GameTooltip
            and GameTooltip:IsOwned(self.pilotBuildMenu)
        then
            GameTooltip:Hide()
        end
        Picker.caption(self.pilotBuildMenu, caption)
        self.pilotBuildMenu:SetShown(ready and self.screen == "personal")
        if not ready or self.screen ~= "personal" then
            self.pilotSourceMenu:Hide()
        end
    end
    if ready and not compare then
        self:refreshList()
    else
        if self.itemDetail then
            self.itemDetail:close()
        end
        self.previous:Hide()
        self.next:Hide()
        self.count:Hide()
        for _, row in ipairs(self.rows) do
            row.control:Hide()
            row.heading:Hide()
            row.band:Hide()
            row.headingHit:Hide()
            row.action:Hide()
        end
    end
end
