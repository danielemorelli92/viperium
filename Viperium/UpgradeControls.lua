local _, addon = ...
-- Equipaggiamento: the controls of the page, one function for each part of it:
-- the strip that chooses the list, the table, the two menus, the comparison.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Picker = addon.NamePicker
local colors = Theme.colors
local View = addon.UpgradeView
local ui = View.ui
local fullTextTooltip, manualName, modelRoles, personalMember =
    ui.fullTextTooltip, ui.manualName, ui.modelRoles, ui.personalMember
local sourceKindCaption, styled = ui.sourceKindCaption, ui.styled

-- What a comparison is made for.
local roles = { "auto", "TANK", "HEALER", "physical", "caster" }
-- The order of the menu of the sources.
local sourceKinds = {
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
}

local function button(parent, caption, width, x, y, handler)
    local control = styled(Widgets.button(parent, caption, width, handler))
    control:SetPoint("TOPLEFT", x, y)
    return control
end

-- The longer lists behind the first look: one segmented strip, how the rows are
-- grouped, and what the list of the guild offers to do.
function View:addStrip()
    local pane = self.pane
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
end

-- The list scrolls with the mouse wheel; a thin thumb on the right shows where
-- the rows on screen are.
local function addScroll(self)
    self.table:EnableMouseWheel(true)
    self.table:SetScript("OnMouseWheel", function(_, delta)
        local last = (self.scrollRows or 0) - (self.scrollSize or 0) + 1
        local top = math.max(1, math.min(self.page - delta * 2, last))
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
end

-- Column captions sort the list: the best gain first until one is clicked; a
-- second click on the same column reverses it.
local function addColumns(self)
    self.tableHeader = Theme.tableHeader(self.table)
    self.tableHeader:SetPoint("TOPLEFT", 1, -1)
    self.tableHeader:SetPoint("TOPRIGHT", -1, -1)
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
end

-- The list: a framed table with column headers under the toolbar, its messages
-- under the header, and beside it a wide page's panel before an item is chosen.
function View:addTable()
    local pane = self.pane
    self.loading = addon.LoadingView.new(pane)
    self.loading.pane:SetPoint("TOPLEFT", 0, -76)
    self.loading.pane:SetPoint("TOPRIGHT", 0, -76)
    self.loading.pane:SetHeight(108)
    self.table = Theme.area(pane)
    self.table:SetPoint("TOPLEFT", 0, -76)
    self.table:SetPoint("BOTTOMRIGHT", 0, 0)
    addScroll(self)
    addColumns(self)
    self.detailEmpty = Theme.panel(pane, L.upgradeDetailTitle)
    self.detailEmpty:SetPoint("TOPLEFT", pane, "TOPRIGHT", -292, -76)
    self.detailEmpty:SetPoint("BOTTOMRIGHT", 0, 0)
    local pick = Theme.text(self.detailEmpty.body, "body", colors.muted)
    pick:SetPoint("TOPLEFT")
    pick:SetPoint("TOPRIGHT")
    pick:SetText(L.upgradeDetailPick)
    self.detailEmpty:Hide()
    self.tip = Theme.font(Theme.label(self.table, "GameFontHighlight", colors.muted), "body")
    self.tip:SetPoint("TOPLEFT", self.tableHeader, "BOTTOMLEFT", 12, -14)
    self.tip:SetPoint("TOPRIGHT", self.tableHeader, "BOTTOMRIGHT", -12, -14)
    self.tip:SetJustifyV("TOP")
    self.vacant = addon.PageParts.notice(self.table, "upgrades", 31)
    self.rows = {}
end

-- The profiles a player can choose by hand, under a title for each kind.
local function fillProfiles(self, menu)
    menu:CreateRadio(self:automaticCaption(), function()
        return not self.manualSelection
    end, function()
        self:selectPersonalProfile(nil)
    end, "auto")
    local member = self.core:verified() and personalMember(self.core)
    local titled = {}
    local function title(kind, text)
        if not titled[kind] then
            titled[kind] = true
            menu:CreateTitle(text)
        end
    end
    for _, row in ipairs(member and addon.Upgrade.manualProfiles(member) or {}) do
        if row.pvp and not titled.pvp then
            title("pvp", L.upgradeChoosePvp)
        elseif row.kind == "model" then
            title("model", L.upgradeChooseBuild)
        else
            title("generic", L.upgradeChooseRole)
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

local function fillSources(self, menu)
    local function add(kind, caption)
        menu:CreateRadio(caption, function()
            return self.pilotKind == kind
        end, function()
            self.pilotKind = kind
            self.page = 1
            self:refreshList()
        end, kind or false)
    end
    add(nil, L.rewardEquipmentAllSources)
    for _, kind in ipairs(sourceKinds) do
        if self.pilotKinds and self.pilotKinds[kind] then
            add(kind, sourceKindCaption(kind))
        end
    end
end

-- The build the lists are made for, and the source they show.
function View:addMenus()
    local pane = self.pane
    self.pilotBuildMenu = Picker.dropdown(pane, L.upgradeAutomaticBuildUnknown, 250, 0, -44, function(_, menu)
        fillProfiles(self, menu)
    end)
    fullTextTooltip(self.pilotBuildMenu, function()
        return self.pilotBuildMenu.selection
    end)
    local caption = L.upgradePilotSources:format(L.rewardEquipmentAllSources)
    self.pilotSourceMenu = Picker.dropdown(pane, caption, 180, 258, -44, function(_, menu)
        fillSources(self, menu)
    end)
end

-- An empty comparison: one drop target for an item from the bags.
local function addDropArea(self, choose)
    local area = Theme.surface(self.pane, choose)
    self.dropArea = area
    area.lip:Hide()
    area.edge:Hide()
    Theme.outline(area, colors.frame)
    area:SetPoint("TOPLEFT", 0, -44)
    area:SetPoint("TOPRIGHT", 0, -44)
    area:SetHeight(150)
    area:SetScript("OnReceiveDrag", function()
        self:drop()
    end)
    local well = CreateFrame("Frame", nil, area)
    well:SetSize(44, 44)
    Theme.rectangle(well, Theme.hex("#0E1411")):SetAllPoints()
    Theme.outline(well, colors.gold)
    well:SetPoint("TOP", 0, -28)
    local text = Theme.text(area, "body", colors.text)
    text:SetPoint("TOP", well, "BOTTOM", 0, -12)
    text:SetText(L.upgradePickOrDrop)
    area:SetFontString(text)
    area:Hide()
end

local function addModeMenu(self)
    self.modeMenu = Picker.dropdown(self.pane, L.upgradeModes.auto, 161, 231, -44, function(_, menu)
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
end

-- Where the compared item comes from: a dungeon, a quest, a member of the guild.
local function openOrigin(self)
    local journal = self.journalOrigin
    if self.origin and not journal then
        self.openSource(self.origin)
    elseif self.origin then
        if self:journalAlternativeCurrent(journal.entry, journal.snapshot) then
            self.openSource(self.origin, journal.snapshot)
        end
    elseif self.gearListing then
        self:actOnGear(self.gearListing)
    end
end

-- The comparison of one item with the worn one, and what to do with it.
function View:addComparison()
    local pane = self.pane
    local function choose()
        if not self:drop() then
            self:chooseItem()
        end
    end
    self.picker = Picker.new(pane)
    self.compareButton = button(pane, L.upgradePickOrDrop, 222, 0, -42, choose)
    self.compareButton:SetHeight(28)
    self.compareButton:SetScript("OnReceiveDrag", function()
        self:drop()
    end)
    addDropArea(self, choose)
    addModeMenu(self)
    self.comparison = addon.UpgradeComparisonView.new(self.core.platform, pane)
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
        openOrigin(self)
    end)
    styled(self.sourceButton)
    self.sourceButton:SetHeight(30)
    self.sourceButton:SetPoint("BOTTOMLEFT", 153, 2)
end
