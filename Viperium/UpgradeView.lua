local _, addon = ...
-- Equipaggiamento: the page itself, its controls and its refresh.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Picker = addon.NamePicker
local colors = Theme.colors
local P = addon.ComparisonPresentation
local View = addon.UpgradeView
local ui = View.ui
local damageKinds, flatten, fullTextTooltip, manualName =
    ui.damageKinds, ui.flatten, ui.fullTextTooltip, ui.manualName
local modelRoles, personalMember, personalRowCurrent, sourceCaption =
    ui.modelRoles, ui.personalMember, ui.personalRowCurrent, ui.sourceCaption
local sourceKindCaption, styled = ui.sourceKindCaption, ui.styled

local roles = { "auto", "TANK", "HEALER", "physical", "caster" }

local function button(parent, caption, width, x, y, handler)
    local control = styled(Widgets.button(parent, caption, width, handler))
    control:SetPoint("TOPLEFT", x, y)
    return control
end

function View.new(core, parent, heading, order, openSource, activeSlotPilot, go)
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
        go = go,
    }, View)
    -- The automatic scan of the login preload, when it ran.
    self.inventory = self.activeSlotPilot and core.upgrades:takePreloadScan() or nil
    -- What the preload read is shown at once, even before its pass is over.
    self.preloadHandover = self.inventory ~= nil or nil
    -- The longer lists behind the first look: one segmented strip.
    self.chips = Theme.segmented(pane, {
        { "personal", L.upgradeChipMine },
        { "gear", L.upgradeChipGuild },
        { "offers", L.upgradeChipArtisans },
    }, function(key)
        self:openChip(key)
    end, 32)
    self.chips:SetPoint("TOPLEFT", 0, 0)
    self.groupingBar = Theme.segmented(pane, {
        { "source", L.upgradeGroupSource },
        { "slot", L.upgradeGroupSlot },
    }, function(key)
        if self.grouping ~= key then
            self.grouping, self.page = key, 1
            self.sourceProjection = nil
            self:refreshList()
        end
    end, 32)
    self.groupingBar:SetPoint("TOPRIGHT", 0, 0)
    self.groupingLabel = Theme.text(pane, "meta", colors.muted)
    self.groupingLabel:SetPoint("RIGHT", self.groupingBar, "LEFT", -8, 0)
    self.groupingLabel:SetText(L.upgradeGroupBy)
    self.backButton = button(pane, L.calendarBack, 96, 0, -42, function()
        self:goBack()
    end)
    self.backButton:Hide()
    self.gearAction = Theme.primaryButton(pane, L.gearOfferChoose, 132, function()
        self:offerGear()
    end)
    self.gearAction:SetPoint("TOPRIGHT", 0, -40)
    self.gearAction:SetHeight(28)
    self.gearCancel = Widgets.button(pane, L.recipeCancel, 95, function()
        self.gearDraft, self.gearStatus = nil, nil
        self:refresh()
    end)
    styled(self.gearCancel)
    self.gearCancel:SetPoint("TOPRIGHT", self.gearAction, "TOPLEFT", -8, -2)
    -- The Per me scan works a slice every frame while it runs, not only on
    -- the half-second refresh; the list is drawn again when a pass ends.
    pane:SetScript("OnUpdate", function()
        self:pumpPersonal()
    end)
    self.loading = addon.LoadingView.new(pane)
    self.loading.pane:SetPoint("TOPLEFT", 0, -76)
    self.loading.pane:SetPoint("TOPRIGHT", 0, -76)
    self.loading.pane:SetHeight(108)
    -- The list: a framed table with column headers under the toolbar.
    self.table = Theme.area(pane)
    self.table:SetPoint("TOPLEFT", 0, -76)
    self.table:SetPoint("BOTTOMRIGHT", 0, 0)
    -- The list scrolls with the mouse wheel; a thin thumb on the right
    -- shows where the rows on screen are.
    self.table:EnableMouseWheel(true)
    self.table:SetScript("OnMouseWheel", function(_, delta)
        local top =
            math.max(1, math.min(self.page - delta * 2, (self.scrollRows or 0) - (self.scrollSize or 0) + 1))
        if top ~= self.page then
            self.page = top
            self.topIdentity = nil
            self:refreshList()
        end
    end)
    local thumbLayer = CreateFrame("Frame", nil, self.table)
    thumbLayer:SetAllPoints()
    thumbLayer:SetFrameLevel(self.table:GetFrameLevel() + 20)
    self.scrollThumb = Theme.rectangle(thumbLayer, colors.frame, "OVERLAY")
    self.scrollThumb:SetWidth(3)
    self.scrollThumb:Hide()
    self.tableHeader = Theme.tableHeader(self.table)
    self.tableHeader:SetPoint("TOPLEFT", 1, -1)
    self.tableHeader:SetPoint("TOPRIGHT", -1, -1)
    -- Column captions sort the list: the best gain first until one is
    -- clicked; a second click on the same column reverses it.
    self.columns = {}
    self.sort = { field = "gain", descending = true }
    for _, key in ipairs({ "best", "slot", "replaces", "gain" }) do
        self.columns[key] = Theme.sortCaption(self.tableHeader, L.upgradeColumns[key], function()
            local sort = self.sort
            if sort.field == key then
                sort.descending = not sort.descending
            else
                -- The gain starts from the largest, the names from A.
                self.sort = { field = key, descending = key == "gain" }
            end
            self.page, self.topIdentity = 1, nil
            self:refreshList()
        end, key == "gain" and "RIGHT" or nil)
    end
    -- The right column of a wide pane before an item is selected.
    self.detailEmpty = Theme.panel(pane, L.upgradeDetailTitle)
    self.detailEmpty:SetPoint("TOPLEFT", pane, "TOPRIGHT", -292, -76)
    self.detailEmpty:SetPoint("BOTTOMRIGHT", 0, 0)
    local pick = Theme.text(self.detailEmpty.body, "body", colors.muted)
    pick:SetPoint("TOPLEFT")
    pick:SetPoint("TOPRIGHT")
    pick:SetText(L.upgradeDetailPick)
    self.detailEmpty:Hide()
    -- State and empty messages sit inside the table, under its header.
    self.tip = Theme.font(Theme.label(self.table, "GameFontHighlight", colors.muted), "body")
    self.tip:SetPoint("TOPLEFT", self.tableHeader, "BOTTOMLEFT", 12, -14)
    self.tip:SetPoint("TOPRIGHT", self.tableHeader, "BOTTOMRIGHT", -12, -14)
    self.tip:SetJustifyV("TOP")
    self.vacant = addon.PageParts.notice(self.table, "upgrades", 31)
    if self.activeSlotPilot then
        self.pilotBuildMenu = Picker.dropdown(
            pane,
            L.upgradeAutomaticBuildUnknown,
            250,
            0,
            -44,
            function(_, menu)
                menu:CreateRadio(self:automaticCaption(), function()
                    return not self.manualSelection
                end, function()
                    self:selectPersonalProfile(nil)
                end, "auto")
                local member = self.core:verified() and personalMember(self.core)
                local specific, pvp, generic = false, false, false
                for _, option in ipairs(member and addon.Upgrade.manualProfiles(member) or {}) do
                    local row = option
                    if row.pvp and not pvp then
                        menu:CreateTitle(L.upgradeChoosePvp)
                        pvp = true
                    elseif row.kind == "model" and not specific then
                        menu:CreateTitle(L.upgradeChooseBuild)
                        specific = true
                    elseif row.kind ~= "model" and not generic then
                        menu:CreateTitle(L.upgradeChooseRole)
                        generic = true
                    end
                    local label = manualName(row)
                    if addon.Upgrade.manualContext(member, row.key) then
                        local icon = addon.Art.roleIcon(modelRoles[row.id] or row.id, member.classID)
                        menu:CreateRadio(("|T%s:16:16:0:0|t %s"):format(icon, label), function(value)
                            return self.manualSelection and self.manualSelection.key == value or false
                        end, function()
                            self:selectPersonalProfile(row)
                        end, row.key)
                    else
                        menu:CreateTitle(L.upgradeManualUnavailable:format(label))
                    end
                end
            end
        )
        fullTextTooltip(self.pilotBuildMenu, function()
            return self.pilotBuildMenu.selection
        end)
        self.pilotSourceMenu = Picker.dropdown(
            pane,
            L.upgradePilotSources:format(L.rewardEquipmentAllSources),
            180,
            258,
            -44,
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
                    "recipe",
                    "vendor",
                    "reputation",
                    "world",
                    "pvp",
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
    self.compareButton = button(pane, L.upgradePickOrDrop, 222, 0, -42, function()
        if not self:drop() then
            self:chooseItem()
        end
    end)
    self.compareButton:SetHeight(28)
    -- An empty Confronta: one drop target for an item from the bags.
    self.dropArea = Theme.surface(pane, function()
        if not self:drop() then
            self:chooseItem()
        end
    end)
    self.dropArea.lip:Hide()
    self.dropArea.edge:Hide()
    Theme.outline(self.dropArea, colors.frame)
    self.dropArea:SetPoint("TOPLEFT", 0, -44)
    self.dropArea:SetPoint("TOPRIGHT", 0, -44)
    self.dropArea:SetHeight(150)
    self.dropArea:SetScript("OnReceiveDrag", function()
        self:drop()
    end)
    local well = CreateFrame("Frame", nil, self.dropArea)
    well:SetSize(44, 44)
    Theme.rectangle(well, Theme.hex("#0E1411")):SetAllPoints()
    Theme.outline(well, colors.gold)
    well:SetPoint("TOP", 0, -28)
    local dropText = Theme.text(self.dropArea, "body", colors.text)
    dropText:SetPoint("TOP", well, "BOTTOM", 0, -12)
    dropText:SetText(L.upgradePickOrDrop)
    self.dropArea:SetFontString(dropText)
    self.dropArea:Hide()
    self.compareButton:SetScript("OnReceiveDrag", function()
        self:drop()
    end)
    self.modeMenu = Picker.dropdown(pane, L.upgradeModes.auto, 161, 231, -44, function(_, menu)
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
    self.comparison.pane:ClearAllPoints()
    self.comparison.pane:SetPoint("TOPLEFT", 0, -80)
    self.comparison.pane:SetPoint("BOTTOMRIGHT", -24, 44)
    self.orderButton = Theme.primaryButton(pane, L.craftPersonalWith, 150, function()
        if self.offer and self.core.upgrades:canOrder(self.offer) then
            self.openOrder(self.offer)
        end
    end)
    self.orderButton:SetPoint("BOTTOMRIGHT", 0, 0)
    self.effectButton = Widgets.button(pane, L.upgradeEffects, 145, function()
        self.effectsOpen = not self.effectsOpen
        self:renderComparison()
    end)
    styled(self.effectButton)
    self.effectButton:SetHeight(30)
    self.effectButton:SetPoint("BOTTOMLEFT", 0, 2)
    self.sourceButton = Widgets.button(pane, L.upgradeViewDungeon, 145, function()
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
    self.sourceButton:SetHeight(30)
    self.sourceButton:SetPoint("BOTTOMLEFT", 153, 2)

    self.rows = {}
    -- The list scrolls instead of paging: these stay hidden and move the
    -- list by one screen of rows (the views around use them as steps).
    self.previous = Theme.iconButton(pane, "left", L.membersPrevious, 26, function()
        self.page, self.topIdentity = self.page - (self.scrollSize or 1), nil
        self:refresh()
    end)
    Theme.styleButton(self.previous, "secondary", true)
    self.next = Theme.iconButton(pane, "right", L.membersNext, 26, function()
        self.page, self.topIdentity = self.page + (self.scrollSize or 1), nil
        self:refresh()
    end)
    Theme.styleButton(self.next, "secondary", true)
    self.next:SetPoint("TOPRIGHT", 0, -43)
    self.count = Theme.font(Theme.label(pane, "GameFontHighlightSmall", colors.secondary), "meta")
    self.count:SetPoint("RIGHT", self.next, "LEFT", -8, 0)
    self.previous:SetPoint("RIGHT", self.count, "LEFT", -8, 0)
    if self.activeSlotPilot and go then
        self:addBoard()
    end
    pane:HookScript("OnSizeChanged", function()
        self.layoutWidth = nil
        self:fitModeMenu()
        if self.core:verified() and self.screen ~= "compare" then
            self:redrawList()
        end
    end)
    pane:HookScript("OnHide", function()
        local service = self.core.upgrades
        if service.requestRecipients then
            service:requestRecipients(nil)
        end
    end)
    return self
end

-- Out of a list or of a comparison: to the crafts for their recipients, to the
-- list the comparison was opened from, else to the worn pieces.
function View:goBack()
    if self.screen == "recipients" then
        self:load("crafts")
    else
        self:showBoard()
    end
end

--- The first look at the page: the worn pieces and their best choices.
function View:showBoard()
    self.listOpen, self.guideID = nil, nil
    self:load("personal")
    self:changed()
end

--- The menu and any link lead to the worn pieces, not to the list or to the
--- guide last open.
function View:toStart(card)
    local away = self.screen ~= "personal" or self.guideID ~= nil or self.board and self.listOpen
    self.listOpen, self.guideID = nil, nil
    if away or card then
        self:load("personal", true)
    end
end

--- The longer lists: every upgrade, the offers of the guild, the artisans.
function View:showLists()
    self.listOpen, self.guideID = true, nil
    self:load("personal")
    self:changed()
end

-- Tells the shell that the path of the page may be another one.
function View:changed()
    if self.onTab then
        self.onTab()
    end
end

function View:onBoard()
    return self.board ~= nil and self.screen == "personal" and not self.listOpen
end

--- The step guide of an item, from the board or from a followed guide.
function View:openGuide(id, choice)
    self.listOpen = nil
    if self.screen ~= "personal" then
        self:load("personal", true)
    end
    self.guideID, self.guideChoice = id, choice
    self:refresh()
    self:changed()
end

--- The path of the bar: nothing on the first look, else the way back to it.
function View:shellPath()
    local text
    if self.guideID and self:onBoard() then
        text = self.guide:title()
    elseif self.board and (self.screen ~= "personal" or self.listOpen) then
        text = self.screen == "gear" and L.upgradeChipGuild
            or self.screen == "offers" and L.upgradeChipArtisans
            or self.screen == "personal" and L.upgradeChipMine
            or self.screen == "compare" and L.upgradeComparePath
            or L.upgradeRecipientsPath
    end
    return text
        and {
            {
                text = L.navigationNames.equipment,
                open = function()
                    self:showBoard()
                end,
            },
            { text = text },
        }
end

-- The entry of a choice while it may be acted on: the source of the last list,
-- with nothing changed since.
local function choiceSource(choice)
    for _, option in ipairs(choice.entry.sourceChoices or {}) do
        local action = option.action
        if action.offer or action.gearListing then
            return option
        end
    end
    local way = choice.ways[1]
    return way and way.who and way.choice or nil
end

function View:actOnChoice(choice, option)
    self:dispatchPersonalSource(
        choice.entry,
        option,
        self.personalProjection,
        self.pilotKind,
        self.pilotProjection
    )
end

-- The board and the step guide with what their buttons do.
function View:addBoard()
    local core, go = self.core, self.go
    self.board = addon.EquipmentBoard.new(core, self.pane, {
        guide = function(choice)
            self:openGuide(choice.id, choice)
        end,
        dungeon = go.dungeon,
        lists = function()
            self:showLists()
        end,
        current = function(choice)
            return personalRowCurrent(self, choice.entry)
        end,
        action = function(choice)
            local option = choiceSource(choice)
            if option and choice.effort == "guild" then
                return option.action.gearListing and L.itemStepWriteAction or L.itemStepOrderAction,
                    function()
                        self:actOnChoice(choice, option)
                    end
            end
            local way = choice.ways[1]
            local data = way and type(way.data) == "table" and way.data or {}
            if data.dungeon and go.can("group", data.dungeon) then
                return L.equipmentCompanions,
                    function()
                        go.group(data.dungeon)
                    end
            end
            local how = way and not way.who and addon.ItemSources.describe(core, choice.id, data)
            if how and how.place then
                return L.howToMap,
                    function()
                        addon.ItemSources.open(core, how)
                    end
            end
        end,
    })
    self.guide = addon.ItemGuideView.new(
        core,
        self.pane,
        setmetatable({
            choice = function(option, _, choice)
                self:actOnChoice(choice, option)
            end,
        }, { __index = go })
    )
end

-- The worn pieces by slot, from the last reading of the character.
function View:wornPieces()
    local profile = self.core.profiles and self.core.profiles:localProfile(self.core.character)
    local worn = {}
    for slot, row in pairs(profile and profile.equipment or {}) do
        if type(row) == "table" and addon.Profile.id(row.id) then
            worn[slot] = { id = row.id, link = type(row.link) == "string" and row.link or nil }
        end
    end
    return worn
end

-- The board as a list with a heading for each slot, to be kept.
local function boardPages(model)
    local page = {}
    for _, row in ipairs(model.slots) do
        if row.choices[1] then
            page[#page + 1] = { section = L.equipmentSlots[row.slot] or L.upgradeBagSlot }
            for _, choice in ipairs(row.choices) do
                page[#page + 1] = choice.entry
            end
        end
    end
    return { page }
end

--- The pieces of the pre-raid list for the build the page compares with.
function View:preRaidPieces()
    local core, chosen = self.core, self.manualSelection
    local member = core.roster.members[core.character]
    if not member then
        return {}
    end
    if chosen then
        -- "model:warriorFury" or "generic:TANK".
        local id = tostring(chosen.key):match(":(%w+)$")
        return addon.PreRaid.pieces(addon.PreRaid.build(member.classID, id, id))
    end
    local profile = core.profiles:localProfile(core.character)
    local scoring = profile and core.profiles:scoringProfile(core.character, profile)
    local build = scoring and addon.Upgrade.resolveBuild(member, scoring)
    if not build then
        return {}
    end
    local scale = build.role
    if scale == "DAMAGER" then
        scale = damageKinds[member.classID]
    end
    return addon.PreRaid.pieces(addon.PreRaid.build(member.classID, build.variant, scale))
end

-- The board in place of the list. The rows on it are the visible ones for
-- everything that acts on a row.
function View:refreshBoard()
    local buildPending = self.core.profiles.buildTransition
    local pages = self.snapshotPages or self:personalPilotPages(self.personalProjection)
    local rows, states = flatten(pages or {}), {}
    local pilot = self.personalProjection and self.personalProjection.pilot
    for slot, group in pairs(not self.snapshotPages and type(pilot) == "table" and pilot or {}) do
        local state = type(group) == "table" and group.state or nil
        -- A piece the client never answered for does not hide the answer of
        -- the others once the reading is over.
        if state == "rewardComparisonIncomplete" and group.settled and (self.pending or 0) == 0 then
            state = "upgradePilotNoGain"
        end
        states[slot] = state
    end
    self.visible, self.groupEntries = {}, {}
    for _, entry in ipairs(rows) do
        if not entry.section then
            self.visible[#self.visible + 1] = entry
        end
    end
    local working = (self.pending or 0) > 0 or buildPending and true or false
    local key = pages
    if
        not self.boardModel
        or self.boardKey ~= key
        or self.boardStates ~= pilot
        or self.boardWorking ~= working
        or self.boardWorn ~= self.core.upgrades.revision
    then
        self.boardKey, self.boardStates, self.boardWorking = key, pilot, working
        self.boardWorn = self.core.upgrades.revision
        local inventory = not self.snapshotPages
            and self.personalProjection
            and self.personalProjection.inventory
        self.boardModel = addon.EquipmentChoices.build(
            self.core,
            rows,
            self:wornPieces(),
            states,
            self:preRaidPieces(),
            inventory and inventory.worth
        )
        if not working and not self.snapshotPages and pages then
            self:saveSnapshot(boardPages(self.boardModel), true)
        end
    end
    self.board:draw(self.boardModel, working, self.core.platform:time() or 0)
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
    if self.screen ~= screen then
        self.guideID = nil
    end
    self.screen, self.page, self.lastRevision, self.nextRefresh = screen, 1, nil, nil
    self.picker:close()
    if not deferRefresh then
        self:refresh()
    end
end

-- The first look, or the step guide open over it.
function View:refreshFirstLook()
    self:hideList()
    if self.itemDetail then
        self.itemDetail:close()
    end
    self.tip:Hide()
    self.vacant:say(nil)
    if self.detailEmpty then
        self.detailEmpty:Hide()
    end
    local guided = self.guideID ~= nil
    self.loading:set(not guided and self.initial or nil)
    self:placeBuildMenu()
    if self.initial then
        self.board.frame:Hide()
    else
        self:refreshBoard()
        self.board.frame:SetShown(not guided)
    end
    self.pilotBuildMenu:SetShown(not guided)
    if guided then
        local choice = self.guideChoice
        if not choice or self.guideModel ~= self.boardModel then
            choice = self:choiceFor(self.guideID, choice and choice.slot) or choice
            self.guideChoice, self.guideModel = choice, self.boardModel
        end
        self.guide:open(self.guideID, choice, self.core.platform:time() or 0)
    else
        self.guide:close()
    end
end

--- The choice of the last list for an item, for `slot` when the item fits
--- more than one; nil when the scan has none.
function View:choiceFor(id, slot)
    local other
    for _, row in ipairs(self.boardModel and self.boardModel.slots or {}) do
        for _, choice in ipairs(row.all) do
            if choice.id == id and choice.result then
                if not slot or choice.slot == slot then
                    return choice
                end
                other = other or choice
            end
        end
    end
    return other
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
    self:refreshChips(ready)
    local back = self.screen == "recipients"
        or self.screen == "crafts"
        or compare and (self.recipient ~= nil or (self.query or "") ~= "")
    -- The bar leads back from a comparison; choosing an item by hand is off
    -- for now (DECISIONS.md), so the numbers start at the top.
    local plain = compare and self.board ~= nil
    self.backButton:SetShown(ready and back and not plain or false)
    self.compareButton:ClearAllPoints()
    self.compareButton:SetPoint("TOPLEFT", back and 104 or 0, -42)
    self.modeMenu:ClearAllPoints()
    self.modeLeft = plain and 0 or (back and 104 or 0) + 231
    self.modeMenu:SetPoint("TOPLEFT", self.modeLeft, plain and -4 or -44)
    if self.comparisonTop ~= plain then
        self.comparisonTop = plain
        self.comparison.pane:SetPoint("TOPLEFT", 0, plain and -40 or -80)
    end
    self:fitModeMenu()
    self.gearAction:SetShown(gear and self.core.gearOffers.outbox ~= nil)
    self.gearCancel:SetShown(gear and self.gearDraft ~= nil)
    Theme.setText(self.gearAction, self.gearDraft and L.gearOfferPublish or L.gearOfferChoose)
    local emptyCompare = compare and (self.query or "") == "" and not self.recipient
    self.compareButton:SetShown(compare and not emptyCompare and not plain)
    self.dropArea:SetShown(emptyCompare)
    self.tip:SetShown(not compare)
    self.table:SetShown(not compare)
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
    self.comparison.pane:SetShown(compare and not compareReading and not emptyCompare)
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
    local board = ready and self:onBoard()
    if self.board and not board then
        self.board.frame:Hide()
        self.guide.frame:Hide()
    end
    if self.pilotBuildMenu then
        local caption = ready and self:manualCaption() or L.upgradeAutomaticPlain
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
    if board then
        self:refreshFirstLook()
    elseif ready and not compare then
        self:refreshList()
    else
        if self.itemDetail then
            self.itemDetail:close()
        end
        self.previous:Hide()
        self.next:Hide()
        self.count:Hide()
        self.groupingBar:Hide()
        self.groupingLabel:Hide()
        if self.detailEmpty then
            self.detailEmpty:Hide()
        end
        for _, row in ipairs(self.rows) do
            row.control:Hide()
            row.heading:Hide()
            row.band:Hide()
            row.headingHit:Hide()
            row.action:Hide()
            row.groupAction:Hide()
        end
    end
end
