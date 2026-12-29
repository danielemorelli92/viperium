local _, addon = ...
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Catalog, Picker, Suggestions = addon.NameCatalog, addon.NamePicker, addon.UpgradeSuggestions
local colors = Theme.colors
local P = addon.ComparisonPresentation
local View = { pageSize = 6, maxRows = 16, grouping = "source" }
View.__index = View
addon.UpgradeView = View

local roles = { "auto", "TANK", "HEALER", "physical", "caster" }
local personalRowCurrent, flatten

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

-- The role each specific model plays, for its menu icon and its order.
local modelRoles = { feralBear = "TANK", feralCat = "physical", retribution = "physical" }
for _, specs in pairs(addon.ClassSpecs.list) do
    for _, spec in ipairs(specs) do
        modelRoles[spec.id] = spec.mode
    end
end
for _, rows in pairs(addon.PvpWeights.list) do
    for _, row in ipairs(rows) do
        modelRoles[row.id] = modelRoles[row.base]
    end
end

local function personalMember(core)
    local members = core.roster and core.roster.members
    return members and core.character and members[core.character]
end

-- A narrow pane shrinks the role menu so it stays inside the window.
function View:fitModeMenu()
    local width = self.pane:GetWidth() or 0
    local room = width - (self.modeLeft or 231) - 4
    self.modeMenu:SetWidth(width > 0 and math.max(110, math.min(161, room)) or 161)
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
        self.autoSnapshot, self.autoClass, self.autoOwner = snapshot, member.classID, core.character
        local build = addon.Upgrade.resolveBuild(member, scoring)
        self.autoName = build.supported
                and build.variant
                and (L.upgradeManualModelNames[build.variant] or build.variant)
            or nil
    end
    return self.autoName
end

-- The damage kind of the classes with one.
local damageKinds = addon.Upgrade.damageKinds
local roleOrder = { TANK = 1, physical = 2, caster = 3, HEALER = 4 }

-- A role as the item detail names it (Druid: Orso, Gatto, Equilibrio, Cura).
local function roleLabel(classID, role)
    return classID == 11 and L.upgradeRoleDruid[role] or L.upgradeModes[role]
end

-- The short name of a resolved build: its model's role, or the role the
-- character declares when no model covers it.
function View.buildLabel(member, build)
    if build.supported and build.variant then
        local role = modelRoles[build.variant]
        return member.classID == 11 and role and L.upgradeRoleDruid[role]
            or L.upgradeManualModelNames[build.variant]
            or build.variant
    end
    local role = build.role == "DAMAGER" and damageKinds[member.classID] or build.role
    return role and roleOrder[role] and roleLabel(member.classID, role) or nil
end

-- The profiles a player chooses between: the class models and, for the
-- roles no model covers, the generic profile of that role. A class with
-- no role table gets the generic profile of its damage kind.
function View.buildProfiles(member)
    local available, rows, covered = {}, {}, {}
    for _, row in ipairs(member and addon.Upgrade.manualProfiles(member) or {}) do
        available[row.key] = row
        if row.kind == "model" and not row.pvp then
            local role = modelRoles[row.id]
            if role then
                covered[role] = true
            end
            rows[#rows + 1] = {
                key = row.key,
                id = row.id,
                kind = row.kind,
                role = role,
                order = #rows,
                label = role and member.classID == 11 and L.upgradeRoleDruid[role] or manualName(row),
            }
        end
    end
    local wanted = Suggestions.roleModes[member and member.classID]
        or { member and damageKinds[member.classID] or "physical" }
    for _, role in ipairs(wanted) do
        local row = available["generic:" .. role]
        if row and not covered[role] then
            rows[#rows + 1] = {
                key = row.key,
                id = row.id,
                kind = row.kind,
                role = role,
                label = roleLabel(member.classID, role),
            }
        end
    end
    table.sort(rows, function(a, b)
        local x, y = roleOrder[a.role] or 9, roleOrder[b.role] or 9
        if x ~= y then
            return x < y
        elseif a.order and b.order then
            return a.order < b.order
        end
        return a.key < b.key
    end)
    return rows
end

-- The active build's short name for Diagnostica (no view needed).
function View.activeBuildLabel(core)
    local member = core:verified() and personalMember(core)
    local profiles = core.profiles
    local profile = member
        and profiles
        and profiles.buildSnapshot
        and not profiles.buildTransition
        and profiles:localProfile(core.character)
    if not profile then
        return nil
    end
    local scoring = profiles:scoringProfile(core.character, profile)
    if scoring.buildStatus ~= "committed" then
        return nil
    end
    return View.buildLabel(member, addon.Upgrade.resolveBuild(member, scoring))
end

-- The build of the second talent group, when the client gave it.
function View.secondBuildLabel(core)
    local member = core:verified() and personalMember(core)
    local other = member and core.profiles and core.profiles.otherBuild
    return other and View.buildLabel(member, addon.Upgrade.resolveBuild(member, other)) or nil
end

function View:automaticCaption()
    local name = self:activeBuildName()
    return name and L.upgradeAutomaticNamed:format(name) or L.upgradeAutomaticBuildUnknown
end

function View:manualCaption()
    local selection = self.manualSelection
    if selection then
        -- Only a hand can choose a build against players: its name says it.
        return selection.pvp and selection.name or L.upgradeManualNamed:format(selection.name)
    end
    return self:automaticCaption()
end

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

-- Where the item of a row comes from, under its tooltip.
local function sourceLines(owner)
    if owner.sourceDetails and GameTooltip and GameTooltip.AddLine and GameTooltip:IsOwned(owner) then
        for position, line in ipairs(owner.sourceDetails) do
            if type(line) == "string" then
                GameTooltip:AddLine(line, 1, 1, 1, true)
            else
                -- A source: its name, then how hard it is.
                if position > 1 then
                    GameTooltip:AddLine(" ")
                end
                local gold, muted = colors.gold, colors.muted
                GameTooltip:AddLine(line[1], gold[1], gold[2], gold[3], true)
                GameTooltip:AddLine(line[2], muted[1], muted[2], muted[3], true)
            end
        end
        GameTooltip:Show()
    end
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
    for index = 1, self.maxRows do
        local control = Theme.tableRow(pane, function()
            self:openEntry(self.visible[index])
        end)
        control:SetHeight(38)
        Widgets.itemIcon(control, 24, 10)
        control.compareTooltip = true
        control:HookScript("OnEnter", sourceLines)
        control.itemIcon:Hide()
        local action = Widgets.button(pane, "", 104, function()
            self:openEntrySource(self.visible[index])
        end)
        styled(action)
        -- Group header: the panel-header tint under a gold line, a chevron,
        -- the caption, one meta line, the best gain and the group action.
        local band = CreateFrame("Frame", nil, pane)
        Theme.rectangle(band, colors.panelHeader):SetAllPoints()
        Theme.line(band, "TOP", colors.frame)
        Theme.line(band, "BOTTOM", colors.frame)
        band:SetHeight(36)
        band:Hide()
        -- A dungeon group shows a strip of the dungeon's picture on the right
        -- of its heading, fading in from the header tint.
        local bandArt = band:CreateTexture(nil, "BORDER")
        bandArt:SetPoint("TOPRIGHT", 0, -1)
        bandArt:SetPoint("BOTTOMRIGHT", 0, 1)
        bandArt:SetWidth(260)
        local chevron = Theme.icon(band, "right", 12, colors.goldTitle)
        chevron:SetPoint("LEFT", 10, 0)
        local headingRow = Theme.font(Theme.label(band, "GameFontNormal", colors.goldTitle), "panel")
        headingRow:SetWordWrap(false)
        headingRow:SetJustifyV("MIDDLE")
        headingRow:SetJustifyH("LEFT")
        local groupMeta = Theme.text(band, "meta", colors.secondary)
        groupMeta:SetWordWrap(false)
        local groupGain = Theme.text(band, "body", colors.mint)
        groupGain:SetJustifyH("RIGHT")
        local groupAction = Widgets.button(pane, "", 112, function()
            local group = self.visible[index] and self.visible[index].group
            if group and group.entry then
                self:openEntrySource(group.entry)
            end
        end)
        styled(groupAction)
        groupAction:Hide()
        -- A plain mouse frame, not a button: the header is not a control of
        -- its own, a click only opens or folds the group.
        local headingHit = CreateFrame("Frame", nil, pane)
        headingHit:SetAllPoints(band)
        headingHit:EnableMouse(true)
        headingHit:Hide()
        headingHit:SetScript("OnMouseUp", function()
            local group = self.visible[index] and self.visible[index].group
            if group then
                self.collapsed = self.collapsed or {}
                self.collapsed[group.key] = not group.collapsed
                self.sourceProjection = nil
                self:refreshList()
            end
        end)
        fullTextTooltip(headingHit, function()
            return headingRow:GetText()
        end)
        groupAction:SetFrameLevel(headingHit:GetFrameLevel() + 2)
        local title = Theme.font(Theme.label(control, "GameFontNormal", colors.text), "body")
        title:SetWordWrap(false)
        local detail = Theme.font(Theme.label(control, "GameFontHighlightSmall", colors.muted), "meta")
        detail:SetWordWrap(false)
        local slot = Theme.text(control, "body", colors.secondary)
        slot:SetWordWrap(false)
        local replaces = Theme.font(Theme.label(control, "GameFontHighlightSmall", colors.secondary), "body")
        replaces:SetWordWrap(false)
        local replacesIcon = control:CreateTexture(nil, "ARTWORK")
        replacesIcon:SetSize(16, 16)
        replacesIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        replacesIcon:Hide()
        local gain = Theme.text(control, "body", colors.mint)
        gain:SetJustifyH("RIGHT")
        gain:SetWordWrap(false)
        self.rows[index] = {
            control = control,
            action = action,
            heading = headingRow,
            band = band,
            bandArt = bandArt,
            chevron = chevron,
            groupMeta = groupMeta,
            groupGain = groupGain,
            groupAction = groupAction,
            headingHit = headingHit,
            title = title,
            detail = detail,
            slot = slot,
            replaces = replaces,
            replacesIcon = replacesIcon,
            gain = gain,
        }
    end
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
    if self.screen ~= screen then
        self.guideID = nil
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
    if not entry or entry.section or entry.cached then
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
            if self:openPersonalDetail(entry) then
                self:placeDetail()
                self:coverList()
            end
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

function personalRowCurrent(view, entry)
    local result = entry and (entry.comparisonResult or entry.comparison)
    return not result
        or (result.personalRevision == nil and not view.manualSelection)
        or view.core.upgrades:currentPersonalResult(result, view.manualSelection)
end

-- The selection is the item and its slot, not the row: a list made again
-- has new rows for the same items.
local function sameItem(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or type(a.item) ~= "table" or type(b.item) ~= "table" then
        return false
    end
    if a.slot ~= b.slot or a.item.id ~= b.item.id then
        return false
    end
    if a.item.identity and b.item.identity then
        return a.item.identity == b.item.identity
    end
    return a.item.link == b.item.link
end

-- A row of a page by what it shows, to find it again in a list made again.
local function entryIdentity(entry)
    if not entry then
        return nil
    end
    if entry.section then
        return "#" .. tostring(entry.section)
    end
    local result = entry.comparisonResult or entry.comparison
    local item = result and result.item or entry.cached
    if type(item) ~= "table" then
        return nil
    end
    return tostring(item.identity or item.link or item.id)
        .. "@"
        .. tostring(result and result.slot or entry.cached and entry.cached.slot)
end

function View:openEntrySource(entry)
    if not entry then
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
        -- Only a quest among the sources of the piece can take the shortcut
        -- from the grouped equipment row, which a turn-in can veto.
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
    -- A row scrolled off the screen is still one of the list.
    for _, page in ipairs(projection and projection.pages or {}) do
        for _, row in ipairs(page) do
            if row == entry then
                return true
            end
        end
    end
    -- The action of a source group header acts for its first row.
    return self.groupEntries ~= nil and self.groupEntries[entry] == true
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

-- The gain percentage of the same item for each role the class can fill
-- (World of Tools' Gear+ shows one per spec), from the role contexts the
-- scan prepared: opening the detail never starts a service comparison.
function View:rolePercents(result)
    local rows = self.inventory and self.inventory.rows
    local contexts = rows and rows.roles
    local member = personalMember(self.core)
    if not contexts or not member or self.manualSelection or type(result.item) ~= "table" then
        return nil
    end
    -- The detail is opened again at every refresh of the page: the
    -- percentages of a result are kept while the scan's role contexts stand.
    self.rolePercentCache = self.rolePercentCache or setmetatable({}, { __mode = "k" })
    local cached = self.rolePercentCache[result]
    if cached and cached.contexts == contexts and cached.equipment == rows.equipment then
        return cached.percents
    end
    local labels = member.classID == 11 and L.upgradeRoleDruid or L.upgradeRoleShort
    local percents = {}
    self.rolePercentCache[result] = { contexts = contexts, equipment = rows.equipment, percents = percents }
    for _, role in ipairs(contexts) do
        local equipment = role.equipment or rows.equipment
        local ok, other =
            pcall(addon.Upgrade.compare, result.item, equipment, role.context, nil, nil, nil, true)
        if ok and other and other.slot == result.slot and type(other.gainPercent) == "number" then
            percents[#percents + 1] = {
                label = labels[role.mode],
                percent = other.gainPercent,
                mode = role.mode,
                classID = member.classID,
            }
        end
    end
    return percents
end

-- Opens the item detail on `entry`. While a pass runs the detail of a row
-- the player picks shows as updating (no action) until the pass publishes;
-- `strict` (the automatic pick of a wide pane) opens only a current one.
function View:openPersonalDetail(entry, strict)
    local saved, kind, projection = self.personalProjection, self.pilotKind, self.pilotProjection
    local scan, service, selection = self.inventory, self.core.upgrades, self.manualSelection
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
    local function canShow(e, s, r)
        return e == entry
            and s == saved
            and r == result
            and (e.comparisonResult or e.comparison) == r
            and self.personalProjection == saved
            and self.core.upgrades == service
            and self.inventory == scan
            and scan ~= nil
            and not self.initial
            and saved.selection == selection
            and self.manualSelection == selection
            and (
                personalRowCurrent(self, e)
                or self:refreshingList(saved) and r.personalOwner == self.core.character
            )
    end
    if not current(entry, saved, result) and (strict or not canShow(entry, saved, result)) then
        return false
    end
    if not self.itemDetail then
        self.itemDetail = addon.UpgradeItemDetailView.new(self.core.platform, self.pane)
    end
    local detail = self.itemDetail
    detail.platform = self.core.platform
    local callbacks = {
        isCurrent = current,
        canShow = not strict and canShow or nil,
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
        rolePercents = function(_, r)
            return self:rolePercents(r)
        end,
        describe = function(id, source)
            return addon.ItemSources.describe(self.core, id, source)
        end,
        places = addon.ItemSources.places,
        openPlace = function(how, map)
            addon.ItemSources.open(self.core, how, map)
        end,
        onBack = function()
            if self.covered then
                self.covered = nil
                self:refresh()
            end
        end,
    }
    -- The same item from a list made again: the panel takes the new row and
    -- is drawn again only when what it shows changed.
    if detail.pane:IsShown() and detail:rebind(entry, saved, callbacks) then
        return true
    end
    return detail:open(entry, saved, callbacks)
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

-- Seconds the first Per me list waits for the first pass of the scan and
-- for the secondary scans; past them the page shows what is there.
local firstListWait = 2

local function personalPages(owned, acquire, size, pilotRows, pilotNotes)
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
    -- The verdict compares roles only for your own character.
    self.comparison.roles = self.result
        and not self.recipient
        and not self.recipientSnapshot
        and self:rolePercents(self.result)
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

-- The gain column: the score delta to one decimal, or the bag capacity.
local function compactGain(result)
    local percent = P.percent(result)
    if percent then
        return percent
    end
    if P.metric(result) == "score" then
        return (P.number(result.contractVersion and result.deltaRaw or result.delta, 1, true))
    end
    return (P.gain(result))
end

local function gainValue(result)
    local raw = result and (result.contractVersion and result.deltaRaw or result.delta)
    return type(raw) == "number" and raw == raw and raw or -math.huge
end

local function slotCaption(result)
    return P.metric(result) == "capacity" and L.upgradeBagSlot
        or L.equipmentSlots[result.slot]
        or L.upgradeUnknownSlot
end

local function itemName(result)
    return result.item.name and Widgets.display(addon.GameNames.item(result.item.name)) or L.pickerUnknownItem
end

-- The model and profile labels stay in the comparison and in Diagnostica.
local function buildLabel(labels, result)
    -- With two builds, the builds the item improves ("Gatto e Cura").
    local note = P.buildNote and P.buildNote(result)
    if note then
        labels[#labels + 1] = note
    end
    return labels
end

-- A personal row as table cells: title, meta line, replaced item, slot,
-- gain and the extra tooltip lines.
-- The saved Per me list. The scan needs item data the client loads only
-- on request, so the first open of a session used to wait on a loading card
-- although nothing had changed. The last complete list is kept in the
-- character's private record under a key of everything it depends on
-- (addon and engine version, level, worn item links, role and talents) and
-- is shown at once while the scan runs; the scan's list replaces it.
local snapshotLimit = 90

local function snapshotKey(core)
    local member = personalMember(core)
    local profile = member and core.profiles and core.profiles:localProfile(core.character)
    if not profile or type(profile.equipment) ~= "table" then
        return nil
    end
    local parts = { addon.version, addon.Upgrade.version, tostring(member.level), tostring(member.classID) }
    for _, slot in ipairs(addon.Profile.slots) do
        local row = profile.equipment[slot]
        local link = row and type(row.link) == "string" and row.link:match("item:[%-%d:]+")
        parts[#parts + 1] = link or (row and tostring(row.id)) or "-"
    end
    local combat = type(profile.combat) == "table" and profile.combat or {}
    parts[#parts + 1] = ("%s:%s"):format(
        tostring(addon.Profile.playedRole(combat) or combat.role),
        tostring(combat.primary)
    )
    for _, talent in ipairs(profile.talents and profile.talents.values or {}) do
        parts[#parts + 1] = ("%s:%s"):format(tostring(talent.spellID), tostring(talent.rank))
    end
    return table.concat(parts, "|")
end

local function snapshotText(value)
    return type(value) == "string" and value:sub(1, 120) or ""
end

-- Where the piece comes from, in a few words: the boss, or what ItemSources
-- says of the first source outside the dungeons.
local function sourceBrief(core, entry)
    local result = entry.comparisonResult or entry.comparison
    local id = result and result.item and result.item.id
    for _, route in ipairs(id and entry.pilotSources or {}) do
        local data = type(route.data) == "table" and route.data or {}
        local text = data.dungeon and data.name and Widgets.display(addon.GameNames.source(data))
            or addon.ItemSources.brief(core, id, data)
        if text and text ~= "" then
            return text
        end
    end
end

local function personalText(entry, service, selection)
    local cached = entry.cached
    if cached then
        return cached.name, cached.detail, cached.replaces, cached.slot, cached.gain
    end
    local result = entry.comparisonResult or entry.comparison
    if entry.pilotSources then
        local labels, shownKinds, sourceDetails = {}, {}, {}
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
                local origin = addon.GameNames.source(route.data)
                sourceDetails[#sourceDetails + 1] = {
                    Widgets.display(origin or kind or ""),
                    L.rewardSourceState[route.state]
                        .. (L.rewardEffort[route.effort] and " · " .. L.rewardEffort[route.effort] or ""),
                }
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
        if
            selection and not service:currentPersonalResult(result, selection)
            or not selection and P.personalStale(result, service)
        then
            return L.comparisonUpdating .. " · " .. itemName(result),
                table.concat(labels, " · "),
                "",
                slotCaption(result),
                ""
        end
        buildLabel(labels, result)
        return Widgets.display(addon.GameNames.item(result.item.name)),
            table.concat(labels, " · "),
            P.replaced(result),
            slotCaption(result),
            compactGain(result),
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
    if
        (entry.comparisonResult or entry.offer or entry.gearListing or result.personalRevision ~= nil)
        and (
            selection and not service:currentPersonalResult(result, selection)
            or not selection and P.personalStale(result, service)
        )
    then
        return L.comparisonUpdating .. " · " .. itemName(result), source, "", slotCaption(result), ""
    end
    return itemName(result),
        table.concat(buildLabel({ source }, result), " · "),
        P.replaced(result),
        slotCaption(result),
        compactGain(result)
end

-- A row of the other lists as table cells: title, meta, replaced, slot, gain.
function View:entryText(entry)
    local result = entry.comparison
    if self.screen == "gear" or self.screen == "offers" then
        local gear = self.screen == "gear"
        local name = gear
                and (entry.item and Widgets.display(addon.GameNames.item(entry.item.name)) or L.pickerUnknownItem)
            or Widgets.display(addon.GameNames.item(result.item.name))
        if gear and entry.own then
            return L.gearOwnRow:format(name), "", "", "", ""
        end
        if P.personalStale(result, self.core.upgrades) then
            return L.comparisonUpdating .. " · " .. name,
                Widgets.display(entry.member),
                "",
                slotCaption(result),
                ""
        end
        return name,
            table.concat(buildLabel({ Widgets.display(entry.member) }, result), " · "),
            P.replaced(result),
            slotCaption(result),
            compactGain(result)
    elseif self.screen == "recipients" then
        local parts = {}
        if entry.rankLevel ~= nil then
            parts[#parts + 1] = L.upgradeRecipientLevel:format(entry.rankLevel)
            if entry.rankMethod == "relative" then
                parts[#parts + 1] = L.upgradeRecipientRelative
                parts[#parts + 1] =
                    L.upgradeRecipientPercent:format(P.number(entry.rankRelative * 100, 2, true))
            end
        end
        return Widgets.display(entry.member), table.concat(parts, " · "), "", "", ""
    end
    local item = self.source:resolve(entry.link, false)
    return Widgets.display(item and addon.GameNames.item(item.name) or L.pickerUnknownItem), "", "", "", ""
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

-- The list on screen comes from the character's last complete pass. When
-- that pass is no longer current (new bags, gear, build or level), the next
-- read makes it again: until the new list replaces it, its rows stay, those
-- whose comparison is out of date marked as updating, so the list never
-- empties for an ordinary change. Retired catalogue sources (a quest turned
-- in, a reputation) still hide the catalogue rows until the next pass.
function View:refreshingList(saved)
    local scan = self.inventory
    return scan ~= nil
        and saved ~= nil
        and saved.inventory ~= nil
        and saved.inventory == scan.rows
        and saved.selection == self.manualSelection
        and scan.selection == self.manualSelection
        and scan.owner == self.core.character
        and not scan.pilotSourcesStale
        and not (scan.itemObservation and scan.itemObservation.stale)
end

function View:personalPilotPages(saved)
    local service = self.core.upgrades
    local refreshing = self:refreshingList(saved)
    local character = self.core.character
    -- A row of the list: current, or kept as updating while it is refreshed.
    local function listed(result, selection)
        return service:currentPersonalResult(result, selection)
            or refreshing and result.personalOwner == character
    end
    if
        self.manualSelection
        and (
            not saved
            or saved.selection ~= self.manualSelection
            or not self.inventory
            or self.inventory.selection ~= self.manualSelection
            or not (refreshing or Suggestions.activePilotCurrent(service, self.inventory))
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
        and (refreshing or Suggestions.activePilotCurrent(service, self.inventory))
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
    if not pilot or not (refreshing or Suggestions.activePilotCurrent(service, self.inventory)) then
        self.pilotKinds, self.pilotProjection = nil, nil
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
    -- The estimates of the last complete pass stay while a new pass runs.
    local verificationCurrent = saved.inventory
        and saved.inventory.hasVerification
        and (
            self.core:ready()
            and not self.manualSelection
            and saved.inventory == scan.rows
            and member ~= nil
            and scan.level == member.level
        )
    -- The source chosen in the lists is not for the first look, which has no
    -- control to show it.
    local filter = not self:onBoard() and self.pilotKind or nil
    if
        not self.pilotProjection
        or self.pilotProjection.saved ~= saved
        or self.pilotProjection.kind ~= filter
        or (self.pilotProjection.pooled or false) ~= self:onBoard()
        or self.pilotProjection.verificationCurrent ~= verificationCurrent
    then
        local kinds, inventoryIndex, sourceIndex = {}, {}, {}
        if self.manualSelection then
            -- A profile chosen by hand has no source groups: its quest,
            -- offer and guild rows give their kinds to the source menu.
            for _, entry in ipairs(saved.acquire) do
                kinds[entry.kind] = true
            end
        end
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
                and listed(result, self.manualSelection)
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
                if result and listed(result, self.manualSelection) then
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
        local kind = not self:onBoard() and self.pilotKind or nil
        -- A list shows the best three; the board weighs how easy each is to get.
        local limit = not self:onBoard() and 3 or math.huge
        local pieces = self:onBoard() and self:preRaidPieces() or nil
        local entries, notes, covered, artisanEmitted = {}, {}, {}, {}
        local diagnostic = addon.debugBuild and saved.inventory and saved.inventory.pilotDiagnostic and {}
        for _, slot in ipairs(Suggestions.pilotSlots) do
            local group = pilot[slot]
            if group then
                local options, emitted = {}, {}
                local sifted = self:onBoard() and addon.EquipmentChoices.sifter(self.core)
                -- Every candidate of the slot first, then the best gains of
                -- them all, however each was read or reached.
                local candidates = {}
                local function gather(rows, additional, estimate)
                    for _, row in ipairs(rows) do
                        candidates[#candidates + 1] = {
                            row = row,
                            additional = additional,
                            estimate = estimate,
                            value = gainValue(row.comparison),
                            order = #candidates,
                        }
                    end
                end
                local function emit(row, additional)
                    local result = row.comparison
                    if result and listed(result, self.manualSelection) then
                        local key = personalSourceKey(result)
                        local choices, source = {}, nil
                        for _, choice in ipairs(sourceIndex[key] or {}) do
                            if not kind or choice.route.kind == kind then
                                choices[#choices + 1] = choice
                                source = source or choice.action.source
                            end
                        end
                        if
                            not emitted[key]
                            and (not additional or #choices > 0)
                            and (not sifted or sifted(result.item.id, row.sources, choices))
                        then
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
                -- A likely gain whose comparison is incomplete: a row with the
                -- item, the replaced item and the gain.
                local function emitEstimate(option)
                    local result = option.comparison
                    local routes = {}
                    for _, route in ipairs(option.routes or {}) do
                        if not kind or route.kind == kind then
                            routes[#routes + 1] = route
                        end
                    end
                    if
                        #routes > 0
                        and result
                        and result.item
                        and not emitted[personalSourceKey(result)]
                        and listed(result)
                        and (not sifted or sifted(result.item.id, routes))
                    then
                        emitted[personalSourceKey(result)] = true
                        options[#options + 1] = {
                            input = result.item.link,
                            comparisonResult = result,
                            pilotSources = routes,
                            estimate = true,
                        }
                    end
                end
                local projected = addon.RewardEquipment.project(group.cache, kind, true)
                gather(projected.slots[slot] or {})
                gather(projected.verify)
                if kind then
                    -- An actionable route from Attività, Gilda or Artigiani
                    -- may not have an equivalent route in the catalogue.
                    local all = addon.RewardEquipment.project(group.cache, nil, true)
                    gather(all.slots[slot] or {}, true)
                    gather(all.verify, true)
                end
                if verificationCurrent then
                    gather(group.verificationOptions or {}, nil, true)
                end
                table.sort(candidates, function(a, b)
                    if a.value ~= b.value then
                        return a.value > b.value
                    end
                    return a.order < b.order
                end)
                -- The board has room for the pre-raid list: those pieces first.
                if pieces then
                    local first, others = {}, {}
                    for _, candidate in ipairs(candidates) do
                        local item = candidate.row.comparison and candidate.row.comparison.item
                        table.insert(item and pieces[item.id] and first or others, candidate)
                    end
                    for _, candidate in ipairs(others) do
                        first[#first + 1] = candidate
                    end
                    candidates = first
                end
                for _, candidate in ipairs(candidates) do
                    if #options == limit then
                        break
                    elseif candidate.estimate then
                        emitEstimate(candidate.row)
                    else
                        emit(candidate.row, candidate.additional)
                    end
                end
                local equipped = group.equipped
                local current
                if equipped == false then
                    current = L.rewardEmptySlot
                elseif type(equipped) == "table" and equipped.name then
                    current = equipped.name
                end
                -- A worn item the game is still loading has no name to show.
                local heading = current
                        and L.upgradePilotCurrent:format(L.equipmentSlots[slot], Widgets.display(current))
                    or L.equipmentSlots[slot]
                if diagnostic then
                    diagnostic[slot] = {
                        options = #options,
                        current = #options > 0 and "shown" or "shown_no_options",
                    }
                end
                if #options > 0 then
                    entries[#entries + 1] = { heading = heading, rows = options }
                else
                    -- A slot with nothing better says so in full. One still
                    -- being read, or without items of the chosen source,
                    -- would look like an empty heading: it stays out.
                    local state = not kind and group.state
                    if state and state ~= "rewardComparisonIncomplete" then
                        notes[#notes + 1] = L.equipmentSlots[slot] .. " · " .. L[state]
                    end
                end
            end
        end
        local owned = projectedLegacy(saved.owned, kind, covered, pilot)
        local acquire = projectedLegacy(saved.acquire, kind, covered, pilot)
        if kind == "artisan" and not self.manualSelection then
            -- Project already measured offers even without a catalogue match or
            -- when another source won the legacy per-ID acquisition list.
            acquire = {}
            for _, group in ipairs(Suggestions.projectSources(saved.sourceGroups or {}, kind)) do
                if not artisanEmitted[group.key] and listed(group.comparison) then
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
            pooled = self:onBoard(),
            diagnostic = diagnostic,
            verificationCurrent = verificationCurrent,
            pages = (#entries > 0 or #notes > 0 or owned ~= saved.owned or acquire ~= saved.acquire)
                    and personalPages(owned, acquire, self.pageSize - 1, entries, notes)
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

-- Draws the list again at once, where it is on screen: not over the first
-- look and not while the window is closed.
function View:redrawList()
    if self.pane:IsVisible() and not self:onBoard() then
        self:refreshList()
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

local function updatingPersonalTitle(entry)
    local result = entry.comparisonResult or entry.comparison
    return L.comparisonUpdating
        .. " · "
        .. (
            result.item.name and Widgets.display(addon.GameNames.item(result.item.name))
            or L.pickerUnknownItem
        )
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

-- A group chevron: right when collapsed, down when open.
local function setChevron(texture, open)
    Theme.setIcon(texture, open and "down" or "right", colors.goldTitle)
end

local function rowActionCaption(entry, personal)
    return entry.listing and (entry.own and L.recipeCancel or L.recipeContact)
        or personal and (entry.sourceChoices and (#entry.sourceChoices > 1 and L.upgradeChooseSource or actionCaption(
            entry.sourceChoices[1].action
        )) or actionCaption(entry))
        or nil
end

-- The source a personal row is grouped under in "Per fonte": its key, its
-- caption and its kind.
local function entrySourceGroup(entry)
    if entry.cached then
        return entry.cached.groupKey, entry.cached.groupCaption, entry.cached.groupKind
    end
    local action = entry
    if entry.sourceChoices and entry.sourceChoices[1] then
        action = entry.sourceChoices[1].action or entry
    end
    if action.gearListing or entry.gearListing then
        return "guild", L.upgradeSources.guild, "guild"
    elseif action.offer or entry.offer then
        return "artisan", L.upgradeSources.artisan, "artisan"
    end
    local source = action.source or entry.source
    if type(source) == "table" and type(source.name) == "string" then
        if source.kind == "quest" then
            return "quest", L.upgradeSources.quest, "quest"
        end
        return "dungeon:" .. source.name, Widgets.display(source.name), "dungeon"
    end
    for _, route in ipairs(entry.pilotSources or {}) do
        local instance = route.kind == "dungeon"
            and type(route.data) == "table"
            and addon.DungeonData.instances[route.data.dungeon]
        if instance and instance.names[1] then
            return "dungeon:" .. instance.names[1], Widgets.display(instance.names[1]), "dungeon"
        end
    end
    local route = entry.pilotSources and entry.pilotSources[1]
    local kind = route and route.kind or entry.kind
    if kind and L.upgradeSources[kind] then
        return kind, L.upgradeSources[kind], kind
    end
    return "other", L.upgradeSources.other, "other"
end

-- The saved list as pages of read-only rows when its key still matches.
-- What the personal list of `saved` shows, as one string: rows, order and
-- the values as displayed.
function View:listSignature(saved)
    local service, selection = self.core.upgrades, self.manualSelection
    local parts = {}
    for _, page in ipairs(self:personalPilotPages(saved) or {}) do
        for _, entry in ipairs(page) do
            if entry.section then
                parts[#parts + 1] = "#" .. tostring(entry.section)
            else
                local title, detail, replaces, slot, gain = personalText(entry, service, selection)
                parts[#parts + 1] = table.concat({
                    tostring(entryIdentity(entry)),
                    tostring(title),
                    tostring(detail),
                    tostring(replaces),
                    tostring(slot),
                    tostring(gain),
                    tostring(rowActionCaption(entry, true)),
                }, "\030")
            end
        end
        parts[#parts + 1] = "|"
    end
    return table.concat(parts, "\031")
end

--- The last list of the character as plain choices, for other pages: nil once
--- the worn pieces, the build or the level changed.
function View.savedChoices(core)
    local record = core.private and core.private:record()
    local saved = record and record.upgradeSnapshot
    if type(saved) ~= "table" or type(saved.rows) ~= "table" or saved.key ~= snapshotKey(core) then
        return nil
    end
    local choices = {}
    for _, row in ipairs(saved.rows) do
        if type(row) == "table" and addon.Profile.id(row.id) and type(row.value) == "number" then
            choices[#choices + 1] = {
                id = row.id,
                link = type(row.link) == "string" and row.link or nil,
                slot = type(row.slotKey) == "string" and row.slotKey or nil,
                effort = L.equipmentEffort[row.effort] and row.effort or nil,
                place = snapshotText(row.place) or "",
                value = row.value,
            }
        end
    end
    return choices
end

function View:savedSnapshot()
    local record = self.core.private and self.core.private:record()
    local saved = record and record.upgradeSnapshot
    local key = type(saved) == "table" and snapshotKey(self.core)
    if not key or saved.key ~= key or type(saved.rows) ~= "table" or #saved.rows == 0 then
        return nil
    end
    if self.snapshotSource == saved and self.snapshotProjection then
        return self.snapshotProjection
    end
    local pages, page, heading = {}, nil, nil
    for _, row in ipairs(saved.rows) do
        if type(row) == "table" and addon.Profile.id(row.id) then
            if not page or #page >= self.pageSize or row.section ~= heading then
                if not page or #page >= self.pageSize - 1 then
                    page = {}
                    pages[#pages + 1] = page
                end
                heading = row.section
                page[#page + 1] = { section = snapshotText(heading) }
            end
            page[#page + 1] = {
                cached = {
                    id = row.id,
                    link = type(row.link) == "string" and row.link or nil,
                    name = snapshotText(row.name),
                    detail = snapshotText(row.detail),
                    replaces = snapshotText(row.replaces),
                    slot = snapshotText(row.slot),
                    gain = snapshotText(row.gain),
                    value = type(row.value) == "number" and row.value or -math.huge,
                    groupKey = snapshotText(row.groupKey),
                    groupCaption = snapshotText(row.groupCaption),
                    groupKind = snapshotText(row.groupKind),
                    slotKey = type(row.slotKey) == "string" and row.slotKey or nil,
                    effort = L.equipmentEffort[row.effort] and row.effort or nil,
                    place = snapshotText(row.place),
                    percent = type(row.percent) == "number" and row.percent or nil,
                    share = type(row.share) == "number" and row.share >= 0 and row.share <= 1 and row.share
                        or nil,
                    dungeon = addon.DungeonData.instances[row.dungeon] and row.dungeon or nil,
                },
            }
        end
    end
    self.snapshotSource, self.snapshotProjection = saved, #pages > 0 and pages or nil
    return self.snapshotProjection
end

-- Keeps the complete automatic list of all sources once the scan is done:
-- the one of the first look, which the longer list does not replace.
function View:saveSnapshot(pages, first)
    if
        self.snapshotSaved == pages
        or self.manualSelection
        or self.pilotKind and not self:onBoard()
        or self.initial
        or (self.pending or 0) > 0
        or not self.inventory
        or self.inventory.worker
    then
        return
    end
    local record = self.core.private and self.core.private:record()
    local key = record and snapshotKey(self.core)
    if not key then
        return
    end
    self.snapshotSaved = pages
    local last = record.upgradeSnapshot
    if not first and type(last) == "table" and last.first and last.key == key then
        return
    end
    local rows, service = {}, self.core.upgrades
    for _, page in ipairs(pages) do
        local heading
        for _, entry in ipairs(page) do
            if entry.section then
                heading = entry.section
            elseif #rows < snapshotLimit and not entry.cached then
                local result = entry.comparisonResult or entry.comparison
                local item = result and result.item
                if item and addon.Profile.id(item.id) and personalRowCurrent(self, entry) then
                    local name, detail, replaces, slot, gain = personalText(entry, service, nil)
                    local groupKey, groupCaption, groupKind = entrySourceGroup(entry)
                    local choice = addon.EquipmentChoices.read(self.core, entry)
                    rows[#rows + 1] = {
                        section = snapshotText(heading),
                        id = item.id,
                        link = type(item.link) == "string" and item.link:sub(1, 400) or nil,
                        name = snapshotText(name),
                        detail = snapshotText(detail),
                        replaces = snapshotText(replaces),
                        slot = snapshotText(slot),
                        gain = snapshotText(gain),
                        value = gainValue(result) > -math.huge and gainValue(result) or nil,
                        groupKey = snapshotText(groupKey),
                        groupCaption = snapshotText(groupCaption),
                        groupKind = snapshotText(groupKind),
                        slotKey = choice and choice.slot,
                        effort = choice and choice.effort,
                        place = choice and snapshotText(choice.place),
                        percent = choice and type(choice.percent) == "number" and choice.percent or nil,
                        share = choice and choice.share,
                        dungeon = choice and choice.dungeon,
                    }
                end
            end
        end
    end
    record.upgradeSnapshot = { key = key, rows = rows, first = first, at = self.core.platform:serverTime() }
end

-- The catalogue key of a dungeon from the name its group shows.
local dungeonNames
local function dungeonByName(name)
    if not dungeonNames then
        dungeonNames = {}
        for key, instance in pairs(addon.DungeonData and addon.DungeonData.instances or {}) do
            for _, alias in ipairs(instance.names or {}) do
                dungeonNames[Widgets.display(alias)] = key
            end
        end
    end
    return name and dungeonNames[name]
end

local function groupMeta(count)
    return count == 1 and L.upgradeGroupOne or L.upgradeGroupMany:format(count)
end

-- "Per fonte": the rows of the slot pages regrouped by source, best gain
-- first, a group header before each group (and again on a new page).
function View:sourcePages(pages)
    local cached = self.sourceProjection
    if cached and cached.pages == pages then
        return cached.result
    end
    local groups, index, order = {}, {}, 0
    for _, page in ipairs(pages or {}) do
        for _, entry in ipairs(page) do
            if not entry.section then
                local key, caption, kind = entrySourceGroup(entry)
                local group = index[key]
                if not group then
                    group = { key = key, caption = caption, kind = kind, rows = {}, best = -math.huge }
                    index[key], groups[#groups + 1] = group, group
                end
                order = order + 1
                local result = entry.comparisonResult or entry.comparison
                local value = entry.cached and entry.cached.value or gainValue(result)
                group.rows[#group.rows + 1] = { entry = entry, value = value, order = order }
                if value > group.best then
                    group.best, group.bestResult = value, result
                    group.bestGain = entry.cached and entry.cached.gain or nil
                end
                if not group.entry and rowActionCaption(entry, true) then
                    group.entry = entry
                end
            end
        end
    end
    table.sort(groups, function(a, b)
        if a.best ~= b.best then
            return a.best > b.best
        end
        return a.key < b.key
    end)
    local size, result, page = self.pageSize, {}, nil
    local collapsed = self.collapsed or {}
    for position, group in ipairs(groups) do
        table.sort(group.rows, function(a, b)
            if a.value ~= b.value then
                return a.value > b.value
            end
            return a.order < b.order
        end)
        group.count = #group.rows
        -- Only the group with the best item starts open; a click on a
        -- heading opens or folds it from then on.
        if collapsed[group.key] ~= nil then
            group.collapsed = collapsed[group.key]
        else
            group.collapsed = position > 1
        end
        local header = { section = group.caption, group = group }
        if not page or #page >= size - 1 then
            page = {}
            result[#result + 1] = page
        end
        page[#page + 1] = header
        if not group.collapsed then
            for _, row in ipairs(group.rows) do
                if #page == size then
                    page = { header }
                    result[#result + 1] = page
                end
                page[#page + 1] = row.entry
            end
        end
    end
    self.sourceProjection = { pages = pages, result = result }
    return result
end

-- Column offsets from the right edge of a row; columns drop out as the
-- table narrows.
local function columnLayout(width, slotInDetail)
    local layout = { gainWidth = 64, gainRight = 12 }
    local right = layout.gainRight + layout.gainWidth + 14
    layout.replacesWidth = width >= 560 and 150 or width >= 430 and 112 or 0
    layout.replacesRight = right
    if layout.replacesWidth > 0 then
        right = right + layout.replacesWidth + 10
    end
    layout.slotWidth = not slotInDetail and width >= 500 and 76 or 0
    layout.slotRight = right
    if layout.slotWidth > 0 then
        right = right + layout.slotWidth + 10
    end
    layout.nameRight = right
    return layout
end

local function placeColumn(region, owner, right, width, top, height)
    region:ClearAllPoints()
    if width <= 0 then
        region:Hide()
        return
    end
    region:SetPoint("TOPLEFT", owner, "TOPRIGHT", -right - width, top)
    region:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -right, top)
    region:SetHeight(height)
end

-- The toolbar under the sub-view strip. A narrow pane moves the grouping
-- switch next to the profile menus and the pager into the table header.
function View:layoutToolbar()
    local width = self.pane:GetWidth()
    local narrow = type(width) == "number" and width > 0 and width < 700
    if self.narrow == narrow then
        return
    end
    self.narrow = narrow
    local bar = self.groupingBar
    for _, option in pairs(bar.buttons) do
        Theme.buttonFont(option, narrow and "meta" or "body")
        option:SetHeight(narrow and 24 or 30)
    end
    bar:SetHeight(narrow and 26 or 32)
    bar.layout()
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", 0, narrow and -42 or 0)
    self.groupingLabel:SetAlpha(narrow and 0 or 1)
    if self.pilotBuildMenu then
        self.pilotBuildMenu:SetWidth(narrow and 168 or 250)
        self.menuPlace = nil
        if self.board then
            self:placeBuildMenu()
        end
        self.pilotSourceMenu:ClearAllPoints()
        self.pilotSourceMenu:SetPoint("TOPLEFT", narrow and 174 or 258, -44)
        self.pilotSourceMenu:SetWidth(narrow and 112 or 180)
    end
    self.next:ClearAllPoints()
    if narrow then
        self.next:SetPoint("RIGHT", self.tableHeader, "RIGHT", -6, 0)
    else
        self.next:SetPoint("TOPRIGHT", 0, -43)
    end
    self.next:SetSize(narrow and 22 or 26, narrow and 22 or 26)
    self.previous:SetSize(narrow and 22 or 26, narrow and 22 or 26)
end

function View:wideLayout()
    local width = self.pane:GetWidth()
    return type(width) == "number" and width >= 760
end

-- The table sits under the toolbar; on a wide pane the personal list leaves
-- the right column to the item detail panel.
function View:layoutTable(showActions)
    local personal = self.screen == "personal"
    local wide = personal and self:wideLayout()
    local detailWidth = wide and 292 or 0
    -- Grouped by source, the slot moves under the item name and its column
    -- goes, since the group header already names the source.
    local slotInDetail = personal and self.grouping == "source"
    local key = tostring(wide)
        .. ":"
        .. tostring(showActions)
        .. ":"
        .. tostring(self.pane:GetWidth())
        .. ":"
        .. tostring(slotInDetail)
        .. ":"
        .. tostring(self.screen == "offers")
    self.wide = wide
    if self.board then
        self:placeBuildMenu()
    end
    if self.layoutKey == key then
        return self.layout
    end
    self.layoutKey = key
    self:layoutToolbar()
    self.table:ClearAllPoints()
    -- The offers of the artisans have no controls over the list.
    self.table:SetPoint("TOPLEFT", 0, self.screen == "offers" and -44 or -76)
    self.table:SetPoint("BOTTOMRIGHT", wide and -(detailWidth + 14) or 0, 0)
    local paneWidth = self.pane:GetWidth()
    local width = (type(paneWidth) == "number" and paneWidth > 0 and paneWidth or 560)
        - detailWidth
        - (wide and 14 or 0)
    local rowWidth = width - 2 - (showActions and 112 or 0)
    local layout = columnLayout(rowWidth, slotInDetail)
    layout.actionWidth = showActions and 112 or 0
    self.layout = layout
    local header = self.tableHeader
    local offset = layout.actionWidth
    local best = self.columns.best
    best:ClearAllPoints()
    best:SetPoint("LEFT", header, "LEFT", 12, 0)
    best:SetPoint("RIGHT", header, "RIGHT", -(offset + layout.nameRight), 0)
    for _, column in ipairs({ "slot", "replaces", "gain" }) do
        local region = self.columns[column]
        local columnWidth = layout[column .. "Width"]
        placeColumn(region, header, offset + layout[column .. "Right"], columnWidth, -9, 12)
        region:SetShown(columnWidth > 0)
        if columnWidth > 0 and column ~= "gain" then
            -- The clickable caption ends with its text, so the pager a narrow
            -- pane puts in the header stays clear of it.
            local captionWidth = math.min(columnWidth, math.ceil(Theme.textWidth(region.label, 7)) + 18)
            region:ClearAllPoints()
            region:SetPoint(
                "TOPLEFT",
                header,
                "TOPRIGHT",
                -(offset + layout[column .. "Right"]) - columnWidth,
                -9
            )
            region:SetSize(captionWidth, 12)
        end
    end
    for _, row in ipairs(self.rows) do
        local control = row.control
        row.title:ClearAllPoints()
        row.title:SetPoint("BOTTOMLEFT", control, "LEFT", 44, 0)
        row.title:SetPoint("BOTTOMRIGHT", control, "RIGHT", -layout.nameRight, 0)
        row.detail:ClearAllPoints()
        row.detail:SetPoint("TOPLEFT", control, "LEFT", 44, -2)
        row.detail:SetPoint("TOPRIGHT", control, "RIGHT", -layout.nameRight, -2)
        for _, column in ipairs({ "slot", "replaces", "gain" }) do
            local region, columnWidth = row[column], layout[column .. "Width"]
            region:ClearAllPoints()
            if columnWidth > 0 then
                local right = layout[column .. "Right"]
                -- The replaced item's icon sits before its name.
                local indent = column == "replaces" and 20 or 0
                region:SetPoint("LEFT", control, "RIGHT", -right - columnWidth + indent, 0)
                region:SetPoint("RIGHT", control, "RIGHT", -right, 0)
            end
        end
        row.replacesIcon:ClearAllPoints()
        row.replacesIcon:SetPoint("LEFT", control, "RIGHT", -layout.replacesRight - layout.replacesWidth, 0)
        local band = row.band
        row.heading:ClearAllPoints()
        row.heading:SetPoint("LEFT", band, "LEFT", 28, 0)
        -- The list sets the indent of each heading again (a slot has none).
        row.bandAnchor = nil
        row.groupGain:ClearAllPoints()
        row.groupGain:SetPoint("RIGHT", band, "RIGHT", -(layout.actionWidth + layout.gainRight), 0)
        row.groupGain:SetWidth(layout.gainWidth)
        row.groupGainAction = nil
        row.groupMeta:ClearAllPoints()
        row.groupMeta:SetPoint("LEFT", row.heading, "RIGHT", 10, 0)
        row.groupMeta:SetPoint("RIGHT", row.groupGain, "LEFT", -8, 0)
    end
    return layout
end

-- The item detail: the right column of a wide pane, or over the list.
function View:placeDetail()
    local detail = self.itemDetail
    if not detail then
        return
    end
    local wide = self.screen == "personal" and self.wide
    if detail.wide ~= wide then
        detail.pane:ClearAllPoints()
        if wide then
            detail.pane:SetPoint("TOPLEFT", self.pane, "TOPRIGHT", -292, -76)
            detail.pane:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOMRIGHT", 0, 0)
        else
            detail.pane:SetAllPoints(self.pane)
        end
        detail:setDocked(wide)
    end
end

-- Sort keys of a row: the texts of its columns and its gain.
function View:sortKeys(entry, personal)
    local title, replaces, slot, _
    if personal then
        title, _, replaces, slot = personalText(entry, self.core.upgrades, self.manualSelection)
    else
        title, _, replaces, slot = self:entryText(entry)
    end
    local result = entry.comparisonResult or entry.comparison
    return {
        best = Catalog.key(title or ""),
        slot = Catalog.key(slot or ""),
        replaces = Catalog.key(replaces or ""),
        gain = entry.cached and entry.cached.value or gainValue(result),
    }
end

local function sortRows(rows, keys, sort)
    local field, descending = sort.field, sort.descending
    table.sort(rows, function(a, b)
        local left, right = keys[a].value[field], keys[b].value[field]
        if left ~= right then
            if descending then
                return left > right
            end
            return left < right
        end
        return keys[a].order < keys[b].order
    end)
end

-- The groups of a paged list: each heading once, with all its rows, also
-- where a page break repeated the heading.
local function segmentsOf(pages)
    local segments, current = {}, nil
    for _, page in ipairs(pages) do
        for index, entry in ipairs(page) do
            if entry.section then
                local continued = index == 1
                    and current
                    and current.header
                    and (current.header == entry or current.header.section == entry.section)
                if not continued then
                    current = { header = entry, rows = {} }
                    segments[#segments + 1] = current
                end
            else
                if not current then
                    current = { rows = {} }
                    segments[#segments + 1] = current
                end
                current.rows[#current.rows + 1] = entry
            end
        end
    end
    return segments
end

-- One scrolling list out of the pages.
function flatten(pages)
    local rows = {}
    for _, segment in ipairs(segmentsOf(pages)) do
        if segment.header then
            rows[#rows + 1] = segment.header
        end
        for _, row in ipairs(segment.rows) do
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- The slot groups in the order of their first row, once sorted: by gain, the
-- slot with the best item comes first. The sources have their own order, by
-- best gain, which only the gain column turns around. A heading without rows
-- (a slot with nothing to suggest) stays last.
local function sortSegments(segments, keys, sort)
    local places = {}
    for index, segment in ipairs(segments) do
        local first, group = segment.rows[1], segment.header and segment.header.group
        local value = first and keys[first].value[sort.field]
        if group then
            value = sort.field == "gain" and group.best or nil
        end
        places[segment] = { value = value, last = not first and not group, order = index }
    end
    table.sort(segments, function(a, b)
        local x, y = places[a], places[b]
        if x.last ~= y.last then
            return y.last
        elseif x.value ~= nil and y.value ~= nil and x.value ~= y.value then
            if sort.descending then
                return x.value > y.value
            end
            return x.value < y.value
        end
        return x.order < y.order
    end)
end

-- The list sorted by the chosen column, inside each of its groups and among
-- them.
function View:sortedPages(pages, personal)
    local sort = self.sort
    if not pages then
        return pages
    end
    local cached = self.sortProjection
    if
        cached
        and cached.pages == pages
        and cached.field == sort.field
        and cached.descending == sort.descending
    then
        return cached.result
    end
    local segments, keys, order = segmentsOf(pages), {}, 0
    for _, segment in ipairs(segments) do
        for _, entry in ipairs(segment.rows) do
            order = order + 1
            keys[entry] = { value = self:sortKeys(entry, personal), order = order }
        end
    end
    for _, segment in ipairs(segments) do
        sortRows(segment.rows, keys, sort)
    end
    sortSegments(segments, keys, sort)
    local size, result, page = self.pageSize, {}, nil
    for _, segment in ipairs(segments) do
        local header = segment.header
        if not page or (header and #page >= size - 1) or #page >= size then
            page = {}
            result[#result + 1] = page
        end
        if header then
            page[#page + 1] = header
        end
        for _, row in ipairs(segment.rows) do
            if #page == size then
                page = header and { header } or {}
                result[#result + 1] = page
            end
            page[#page + 1] = row
        end
    end
    self.sortProjection = { pages = pages, field = sort.field, descending = sort.descending, result = result }
    return result
end

-- The plain lists (offers, gear) sorted the same way.
function View:sortedEntries(entries)
    local sort = self.sort
    local cached = self.entrySort
    if
        cached
        and cached.entries == entries
        and cached.field == sort.field
        and cached.descending == sort.descending
    then
        return cached.rows
    end
    local rows, keys = {}, {}
    for index, entry in ipairs(entries) do
        rows[index] = entry
        keys[entry] = { value = self:sortKeys(entry, false), order = index }
    end
    sortRows(rows, keys, sort)
    self.entrySort = { entries = entries, field = sort.field, descending = sort.descending, rows = rows }
    return rows
end

function View:placeScrollThumb()
    local thumb, total, shown = self.scrollThumb, self.scrollRows or 0, self.scrollSize or 0
    local height = self.table:GetHeight()
    if self.initial or total <= shown or type(height) ~= "number" or height <= 40 then
        thumb:Hide()
        return
    end
    local track = height - 33
    local size = math.max(16, track * shown / total)
    local y = 31 + (track - size) * (self.page - 1) / math.max(1, total - shown)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -2, -y)
    thumb:SetHeight(size)
    thumb:Show()
end

-- Rows that fit in the table: the list scrolls under them.
function View:visibleRows()
    local height = self.table:GetHeight()
    if type(height) ~= "number" or height <= 0 then
        return self.pageSize
    end
    return math.max(1, math.min(self.maxRows, math.floor((height - 33) / 38)))
end

function View:refreshList()
    local entries, size = self.entries or {}, self:visibleRows()
    local personal = self.screen == "personal"
    local buildPending = personal and self.activeSlotPilot and self.core.profiles.buildTransition
    local pageRows = buildPending and {}
        or personal and (self.snapshotPages or self:personalPilotPages(self.personalProjection))
    -- Only a finished list is saved: a list still filling would replace the
    -- complete one of the last session with a partial one.
    if
        personal
        and pageRows
        and not self.snapshotPages
        and not buildPending
        and (self.pending or 0) == 0
        and not (self.inventory and self.inventory.worker)
    then
        self:saveSnapshot(pageRows)
    end
    local bySource = personal and pageRows and self.grouping == "source"
    -- Every listed row, folded groups included: the detail stays on an item
    -- of a folded group.
    local listedPages = pageRows
    if bySource then
        pageRows = self:sourcePages(pageRows)
    end
    if pageRows then
        pageRows = self:sortedPages(pageRows, personal)
    else
        entries = self:sortedEntries(entries)
    end
    for key, control in pairs(self.columns) do
        local sort = self.sort
        Theme.setSortCaption(control, sort.field == key and (sort.descending and "desc" or "asc") or nil)
    end
    if self.pilotSourceMenu then
        self.pilotSourceMenu:SetShown(
            personal and not buildPending and self.pilotKinds and next(self.pilotKinds) ~= nil or false
        )
        Picker.caption(
            self.pilotSourceMenu,
            L.upgradePilotSources:format(sourceKindCaption(self.pilotKind) or L.rewardEquipmentAllSources)
        )
    end
    self.groupingBar:SetShown(personal)
    self.groupingLabel:SetShown(personal)
    self.groupingBar.select(self.grouping)
    -- One list that scrolls with the mouse wheel; self.page is its top row.
    -- A list made again keeps the row the player scrolled to at the top,
    -- wherever that row went (the top stays the top).
    if pageRows then
        local cached = self.flatProjection
        if not cached or cached.pages ~= pageRows then
            cached = { pages = pageRows, rows = flatten(pageRows) }
            self.flatProjection = cached
        end
        entries = cached.rows
    end
    if personal and pageRows and self.topIdentity and self.page > 1 then
        for index, entry in ipairs(entries) do
            if entryIdentity(entry) == self.topIdentity then
                self.page = index
                break
            end
        end
    end
    if self.initial then
        entries = {}
    end
    self.page = math.max(1, math.min(self.page, #entries - size + 1))
    local offset = self.page - 1
    self.scrollRows, self.scrollSize = #entries, size
    if personal and pageRows then
        self.topIdentity = entryIdentity(entries[self.page])
    end
    self.visible, self.groupEntries = {}, {}
    local loading = (self.pending or 0) > 0
    local caption = ""
    local count = 0
    for index = 1, size do
        local entry = entries[offset + index]
        -- A source group header counts as a row: folded groups are a list.
        if entry and (not entry.section or entry.group) then
            count = count + 1
        end
    end
    -- "Cerco le migliorie…" belongs to a first open with no list at all; a
    -- pass over a list already there (a follow-up, a retry) shows nothing.
    local listed = personal and (self.personalProjection ~= nil or self.snapshotPages ~= nil)
    if buildPending then
        caption = L.upgradeActiveBuildUpdating
    elseif count == 0 and personal and self.provisional and not self.snapshotPages then
        -- The first pass is still reading: what it found so far is nothing.
        local observed = self.inventory and self.inventory.itemObservation
        caption = L.upgradePersonalPartialEmpty:format(observed and observed.read or 0)
    elseif count == 0 and loading then
        caption = not personal and L.upgradeLoading or not listed and L.upgradePersonalReading or ""
    elseif count == 0 then
        caption = personal and (self.activeSlotPilot and L.upgradePilotEmpty or L.upgradePersonalEmpty)
            or L.upgradeEmpty
    end
    if self.screen == "gear" then
        caption = not self.core.gearOffers.outbox and L.gearOffersUnavailable
            or self.gearStatus and L[self.gearStatus]
            or self.gearDraft and L.gearOfferConfirm:format(
                Widgets.display(addon.GameNames.item(self.gearDraft.name))
            )
            or count == 0 and not loading and L.gearOffersEmpty
            or caption
    end
    if personal and self.manualSelection and not buildPending and not loading then
        caption = count == 0 and L.upgradeManualNone or L.upgradeManualCaptionAll
    end
    -- Row actions belong to the rows only while the list is by slot; by
    -- source the group header carries the action.
    local showActions = false
    for index = 1, size do
        local entry = entries[offset + index]
        if entry and not entry.section and not bySource and rowActionCaption(entry, personal) then
            showActions = true
        end
    end
    local layout = self:layoutTable(showActions)
    self.table:SetShown(not self.initial)
    Theme.setText(self.tip, self.initial and "" or caption)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page + size <= #entries)
    self.previous:Hide()
    self.next:Hide()
    self.count:Hide()
    self:placeScrollThumb()
    -- Rows give up a little height before a full page would leave a short
    -- table.
    local tableHeight = self.table:GetHeight()
    local rowHeight = 38
    if type(tableHeight) == "number" and tableHeight > 0 then
        rowHeight = math.max(32, math.min(38, math.floor((tableHeight - 33) / size)))
    end
    local top, tipTop = 31, nil
    local selected = self.itemDetail and self.itemDetail.pane:IsShown() and self.itemDetail.result
    for index, row in ipairs(self.rows) do
        local entry = index <= size and entries[offset + index] or nil
        local updating = personal and not personalRowCurrent(self, entry)
        self.visible[index] = entry
        row.control.sourceDetails = nil
        local isEntry = entry ~= nil and not entry.section
        local item = isEntry and entry.cached and { id = entry.cached.id, link = entry.cached.link }
            or isEntry and (personal and (entry.comparisonResult or entry.comparison).item or self.screen == "gear" and entry.item or self.screen == "offers" and entry.comparison.item)
            or nil
        local shownLink = row.control.itemLink
        if row.iconItem ~= item then
            row.iconItem = item
            Widgets.setItem(row.control, item and item.id, item and item.link)
        end
        local group = entry and not isEntry and entry.group or nil
        local isHeading = entry ~= nil and not isEntry
        local height = isHeading and rowHeight - 2 or rowHeight
        row.heading:SetShown(isHeading)
        row.band:SetShown(isHeading)
        row.headingHit:SetShown(personal and isHeading)
        row.chevron:SetShown(group ~= nil)
        row.groupMeta:SetShown(group ~= nil)
        row.groupGain:SetShown(group ~= nil and (group.bestResult ~= nil or group.bestGain ~= nil))
        row.control:SetShown(isEntry)
        if not isEntry then
            row.replacesIcon:Hide()
        end
        -- Only a dungeon group has a picture behind its name.
        local dungeonKey = group and group.kind == "dungeon" and dungeonByName(group.caption)
        local bandFile = dungeonKey
            and addon.Art.setFirst(
                row.bandArt,
                addon.Art.dungeonFiles(self.core.platform, dungeonKey, nil, "wide")
            )
        if not dungeonKey then
            row.bandArt:SetTexture(nil)
        elseif bandFile then
            addon.Art.coverFile(row.bandArt, bandFile, 260, height)
            -- The picture fades in from the left, behind the gain and the
            -- group action, so the name and its count stay on plain ground.
            if CreateColor then
                row.bandArt:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.5))
            else
                row.bandArt:SetAlpha(0.35)
            end
        end
        row.bandArt:SetShown(bandFile and true or false)
        -- Rows are updated in place: a frame is anchored again only when its
        -- place changes, not at every refresh of a list still filling.
        if isHeading and row.bandAnchor ~= top .. ":" .. tostring(group ~= nil) then
            row.bandAnchor = top .. ":" .. tostring(group ~= nil)
            row.band:ClearAllPoints()
            row.band:SetPoint("TOPLEFT", self.table, "TOPLEFT", 1, -top)
            row.band:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -1, -top)
            row.heading:ClearAllPoints()
            row.heading:SetPoint("LEFT", row.band, "LEFT", group and 28 or 12, 0)
            if not group then
                -- A long slot heading ends inside the table (its tooltip has
                -- the whole text); a group's count follows its name instead.
                row.heading:SetPoint("RIGHT", row.band, "RIGHT", -12, 0)
            end
        end
        local action = isEntry and not bySource and rowActionCaption(entry, personal)
        row.action:SetShown(not not action)
        local groupAction = group and group.entry and rowActionCaption(group.entry, true)
        row.groupAction:SetShown(not not groupAction)
        -- The best gain of a group sits under the gain column, or before the
        -- group's button when it has one.
        if row.groupGainAction ~= (groupAction and true or false) then
            row.groupGainAction = groupAction and true or false
            row.groupGain:ClearAllPoints()
            row.groupGain:SetPoint(
                "RIGHT",
                row.band,
                "RIGHT",
                groupAction and -(12 + 120) or -(layout.actionWidth + layout.gainRight),
                0
            )
        end
        if groupAction then
            self.groupEntries[group.entry] = true
            Theme.setText(row.groupAction, groupAction)
            if not row.groupActionPlaced then
                row.groupActionPlaced = true
                row.groupAction:ClearAllPoints()
                row.groupAction:SetPoint("RIGHT", row.band, "RIGHT", -10, 0)
                row.groupAction:SetHeight(26)
            end
        end
        if isEntry then
            local anchor = top .. ":" .. height .. ":" .. layout.actionWidth
            if row.controlAnchor ~= anchor then
                row.controlAnchor = anchor
                row.control:ClearAllPoints()
                row.control:SetPoint("TOPLEFT", self.table, "TOPLEFT", 1, -top)
                row.control:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -(1 + layout.actionWidth), -top)
                row.control:SetHeight(height)
            end
            Theme.selectRow(
                row.control,
                selected and sameItem(selected, entry.comparisonResult or entry.comparison)
            )
            row.title:SetShown(true)
            row.detail:SetShown(true)
            row.slot:SetShown(layout.slotWidth > 0)
            row.replaces:SetShown(layout.replacesWidth > 0)
            row.gain:SetShown(true)
            local result = entry.comparisonResult or entry.comparison
            local resolved = result and result.item or entry.cached
            local quality = resolved and resolved.id and Theme.itemQuality(resolved.id)
            row.title:SetTextColor(unpack(quality and Theme.qualityColor(quality) or colors.text))
            local title, detail, replaces, slot, gain, sourceDetails
            if personal then
                title, detail, replaces, slot, gain, sourceDetails =
                    personalText(entry, self.core.upgrades, self.manualSelection)
                if not bySource and detail then
                    detail = table.concat({ detail, sourceBrief(self.core, entry) }, " · ")
                end
                -- An estimate says so in its meta line ("stima parziale").
                if updating then
                    title, replaces, gain = updatingPersonalTitle(entry), "", ""
                end
            else
                title, detail, replaces, slot, gain = self:entryText(entry)
            end
            row.control.sourceDetails = sourceDetails
            if shownLink ~= row.control.itemLink then
                sourceLines(row.control)
            end
            if bySource and slot and slot ~= "" then
                local labels = { slot }
                if personal then
                    labels[2] = sourceBrief(self.core, entry)
                end
                if result then
                    buildLabel(labels, result)
                end
                detail = table.concat(labels, " · ")
            end
            local old = personal
                and result
                and result.equipped
                and result.slot
                and result.equipped[result.slot]
            local api = self.core.platform.api.C_Item
            local oldIcon = old
                and old.id
                and layout.replacesWidth > 0
                and api
                and self.core.platform:read(api.GetItemIconByID, old.id)
            row.replacesIcon:SetTexture(oldIcon or nil)
            row.replacesIcon:SetShown(oldIcon ~= nil and oldIcon ~= false)
            Theme.setText(row.title, title or "")
            Theme.setText(row.detail, detail or "")
            Theme.setText(row.slot, slot or "")
            Theme.setText(row.replaces, replaces or "")
            row.replaces:SetTextColor(
                unpack(replaces == L.upgradeEmptySlot and colors.muted or colors.secondary)
            )
            Theme.setText(row.gain, gain or "")
            if action then
                Theme.setText(row.action, action)
                if row.actionAnchor ~= top then
                    row.actionAnchor = top
                    row.action:ClearAllPoints()
                    row.action:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -8, -(top + 7))
                    row.action:SetHeight(24)
                end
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
            if group then
                setChevron(row.chevron, not group.collapsed)
                Theme.setText(row.groupMeta, groupMeta(group.count))
                Theme.setText(
                    row.groupGain,
                    group.bestGain or group.bestResult and compactGain(group.bestResult) or ""
                )
            end
        end
        if entry then
            top = top + height
        end
        tipTop = top
    end
    self.tip:ClearAllPoints()
    self.tip:SetPoint("TOPLEFT", self.table, "TOPLEFT", 12, -((tipTop or 31) + 12))
    self.tip:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -12, -((tipTop or 31) + 12))
    -- On a short window the caption under a full page would fall outside the
    -- table: leave it out there rather than spill over the window edge.
    local captionRoom = self.table:GetHeight() or 0
    if captionRoom > 0 and (tipTop or 31) + 12 + 16 > captionRoom then
        self.tip:SetShown(false)
    end
    -- With no rows the caption is all there is to read: it moves to the middle.
    -- The slot headings of an empty list are rows too: it stays under them.
    local vacant = count == 0 and #entries == 0 and not self.initial and caption ~= ""
    self.vacant:say(vacant and caption or nil)
    self.tip:SetAlpha(vacant and 0 or 1)
    self:placeDetail()
    local detail = self.itemDetail
    local previous
    if detail and detail.pane:IsShown() and not detail:refresh() and personal and not self.initial then
        -- A detail that went out of date with a new reading stays on the same
        -- item (and slot) wherever the list made again has it, drawn again
        -- only when what it shows changed. An item no longer listed keeps
        -- its panel, as updating, while the pass runs; once the pass is over
        -- a docked panel goes and the first item is picked.
        previous = detail.link
        local chosen = detail.result
        local function keep(entry)
            local result = entry
                and not entry.section
                and not entry.cached
                and (entry.comparisonResult or entry.comparison)
            return result ~= nil and sameItem(result, chosen) and self:openPersonalDetail(entry)
        end
        local kept = false
        for index = 1, size do
            if keep(self.visible[index]) then
                kept = true
                break
            end
        end
        for _, page in ipairs(not kept and listedPages or {}) do
            for _, entry in ipairs(page) do
                if keep(entry) then
                    kept = true
                    break
                end
            end
            if kept then
                break
            end
        end
        local running = self.provisional or self.inventory and self.inventory.worker
        if not kept and self.wide and not running then
            detail:close()
        end
    end
    if personal and self.wide and not self.initial and not (detail and detail.pane:IsShown()) then
        -- A wide pane always shows a selected item: the same item again, or
        -- the first one that opens.
        local candidates = {}
        for index = 1, size do
            local entry = self.visible[index]
            local result = entry and not entry.section and (entry.comparisonResult or entry.comparison)
            if result and result.contractVersion == 1 and personalRowCurrent(self, entry) then
                local same = previous and result.item and result.item.link == previous
                table.insert(candidates, same and 1 or #candidates + 1, index)
            end
        end
        for _, index in ipairs(candidates) do
            if
                self.activeSlotPilot
                and self.personalProjection
                and self:openPersonalDetail(self.visible[index], true)
            then
                self:placeDetail()
                for other, row in ipairs(self.rows) do
                    if row.control:IsShown() then
                        Theme.selectRow(row.control, other == index)
                    end
                end
                break
            end
        end
    end
    if self.detailEmpty then
        self.detailEmpty:SetShown(
            personal
                and self.wide
                and not self.initial
                and not (self.itemDetail and self.itemDetail.pane:IsShown())
        )
    end
    local chosen = self.itemDetail and self.itemDetail.pane:IsShown() and self.itemDetail.result
    for index, row in ipairs(self.rows) do
        if row.control:IsShown() then
            local entry = self.visible[index]
            Theme.selectRow(
                row.control,
                chosen and entry ~= nil and sameItem(chosen, entry.comparisonResult or entry.comparison)
                    or false
            )
        end
    end
    self:coverList()
end

-- On a narrow pane the item detail is a screen of its own: the list and its
-- controls hide under it and come back with "Torna alle migliorie".
function View:coverList()
    local detail = self.itemDetail
    local covered = not self.wide and self.screen == "personal" and detail ~= nil and detail.pane:IsShown()
    if covered then
        self:hideList()
    end
    self.covered = covered or nil
end

function View:hideList()
    self.chips:Hide()
    self.groupingBar:Hide()
    self.groupingLabel:Hide()
    self.table:Hide()
    if self.pilotBuildMenu then
        if not self:onBoard() then
            self.pilotBuildMenu:Hide()
        end
        self.pilotSourceMenu:Hide()
    end
    self.previous:Hide()
    self.next:Hide()
    self.count:Hide()
    for _, row in ipairs(self.rows) do
        row.control:Hide()
        row.action:Hide()
        row.band:Hide()
        row.heading:Hide()
        row.headingHit:Hide()
        row.groupAction:Hide()
    end
end

-- The strip over the lists: every upgrade, In gilda (with a guild gear outbox)
-- and Dagli artigiani.
function View:openChip(key)
    if not self.core:verified() then
        return
    end
    if key == "gear" then
        if self.core.gearOffers.outbox and self.screen ~= "gear" then
            self:load("gear")
        end
    elseif self.screen ~= key then
        if self.board and key == "personal" then
            self.listOpen = true
        end
        self:load(key)
    end
    self:changed()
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

-- The build stands on the right of the title of the board, and over the list
-- on the left as before.
function View:placeBuildMenu()
    local menu, board = self.pilotBuildMenu, self:onBoard()
    local width = board and math.min(230, math.max(150, math.floor((self.pane:GetWidth() or 700) * 0.24)))
        or self.narrow and 168
        or 250
    if self.menuPlace == tostring(board) .. width then
        return
    end
    self.menuPlace = tostring(board) .. width
    menu:ClearAllPoints()
    if board then
        menu:SetPoint("TOPRIGHT", 0, -4)
        self.board.lists:ClearAllPoints()
        self.board.lists:SetPoint("TOPRIGHT", -(width + 10), -2)
        self.board.reserved = width + 10
    else
        menu:SetPoint("TOPLEFT", 0, -44)
    end
    menu:SetWidth(width)
end

function View:refreshChips(ready)
    local chips = self.chips
    chips:SetShown(ready and self.screen ~= "compare" and not self:onBoard() or false)
    local guild = ready and self.core.gearOffers.outbox ~= nil or false
    if chips.buttons.gear:IsShown() ~= guild then
        chips.buttons.gear:SetShown(guild)
        chips.layout()
    end
    local screen = self.screen
    chips.select((screen == "recipients" or screen == "crafts") and "offers" or screen)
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
