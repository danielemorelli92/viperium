local _, addon = ...
-- The menu on the left, one entry for each thing a member looks for: with the
-- names at the first installation, only signs once the player narrows it.
-- Pointing at an entry opens the flyout with its name and its pages.
local L = addon.L
local UI = addon.UI
local Theme = addon.Theme
local colors = addon.Theme.colors
local Shell = addon.Shell
local clear = { 0, 0, 0, 0 }

-- Below this width the names would take the room of the page: the menu stays
-- narrow whatever the player chose.
local wideMinimum = 880
local headHeight, footHeight = 58, 44
local flyoutWidth, flyoutRow, flyoutGap = 292, 32, 4
-- How long the flyout waits for the mouse on its way from the menu.
local flyoutGrace = 0.16

--- A line of the flyout, and of the menus of the path in the bar.
function Shell.menuRow(parent, onClick)
    local row = CreateFrame("Button", nil, parent)
    row.fill = Theme.rectangle(row, clear)
    row.fill:SetAllPoints()
    local hover = Theme.rectangle(row, colors.railHover, "HIGHLIGHT")
    hover:SetAllPoints()
    row:SetHighlightTexture(hover, "BLEND")
    row.hover = hover
    row.label = Theme.text(row, "rail", colors.railText)
    row.label:SetWordWrap(false)
    row:SetFontString(row.label)
    row:SetScript("OnClick", onClick)
    return row
end

function UI:menuItem(rail, group)
    local item = Shell.menuRow(rail, function()
        self:hideFlyout()
        self:beginAt(function()
            self:openGroup(group)
        end)
    end)
    item.marker = Theme.rectangle(item, colors.goldTitle, "ARTWORK")
    item.marker:SetPoint("TOPLEFT")
    item.marker:SetPoint("BOTTOMLEFT")
    item.marker:SetWidth(3)
    local middle = Theme.sizes.railCollapsed / 2
    if group.emblem then
        item.icon = item:CreateTexture(nil, "ARTWORK")
        item.icon:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
        item.icon:SetSize(42, 42)
        Theme.font(item.label, "bar")
        item.label:SetTextColor(unpack(colors.goldTitle))
    else
        item.icon = Theme.icon(item, group.icon, 30)
    end
    item.icon:SetPoint("CENTER", item, "LEFT", middle, 0)
    item.label:SetPoint("LEFT", Theme.sizes.railCollapsed, 0)
    item.label:SetPoint("RIGHT", -8, 0)
    item:SetText(Shell.caption(group))
    item.badge = Theme.countBadge(item)
    item:SetScript("OnEnter", function()
        self:showFlyout(item, Shell.caption(group), L.navigationAbout[group.key], group)
    end)
    item.group = group
    return item
end

function UI:buildMenu(frame)
    local sizes = Theme.sizes
    local rail = CreateFrame("Frame", nil, frame)
    rail:SetPoint("TOPLEFT", sizes.frame, -sizes.frame)
    rail:SetPoint("BOTTOMLEFT", sizes.frame, sizes.frame)
    rail:SetWidth(sizes.railCollapsed)
    Theme.rectangle(rail, colors.railSolid):SetAllPoints()
    Theme.line(rail, "RIGHT", colors.barLine)
    self.rail, self.railItems, self.railSections, self.groupPages = rail, {}, {}, {}
    for _, group in ipairs(Shell.groups) do
        if not group.hidden then
            self.railItems[group.key] = self:menuItem(rail, group)
        end
    end
    for _, key in ipairs(Shell.sections) do
        local block = CreateFrame("Frame", nil, rail)
        block.line = Theme.rectangle(block, colors.barLine, "ARTWORK")
        block.line:SetHeight(1)
        block.title = Theme.text(block, "label", colors.gold)
        block.title:SetPoint("BOTTOMLEFT", 16, 3)
        block.title:SetText(L.navigationSections[key]:upper())
        self.railSections[key] = block
    end
    local toggle = Shell.menuRow(rail, function()
        local settings = self.core.settings
        if settings then
            settings.railWide = not settings.railWide or nil
        end
        self:hideFlyout()
        self:applyRail()
        self:refresh()
    end)
    toggle:SetHeight(footHeight)
    toggle:SetPoint("BOTTOMLEFT")
    toggle:SetPoint("BOTTOMRIGHT", -1, 0)
    Theme.line(toggle, "TOP", colors.divider)
    toggle.glyph = Theme.icon(toggle, "right", 14, colors.gold)
    toggle.glyph:SetPoint("CENTER", toggle, "LEFT", sizes.railCollapsed / 2, 0)
    toggle.label:SetPoint("LEFT", sizes.railCollapsed, 0)
    Theme.buttonFont(toggle, "tab")
    toggle.label:SetTextColor(unpack(colors.muted))
    toggle:SetText(L.shellCollapse)
    toggle:SetScript("OnEnter", function(control)
        local wide = not self.railCollapsed
        self:showFlyout(
            control,
            wide and L.shellCollapse or L.shellExpand,
            wide and L.shellCollapseAbout or L.shellExpandAbout
        )
    end)
    self.railToggle = toggle
    self:buildFlyout(frame)
end

--- The card beside a menu entry: its name, what it is for and its pages.
function UI:buildFlyout(frame)
    local flyout = CreateFrame("Frame", nil, frame)
    flyout:SetWidth(flyoutWidth)
    flyout:SetFrameStrata("FULLSCREEN_DIALOG")
    flyout:EnableMouse(true)
    Theme.roundBox(flyout, colors.flyout, colors.frame)
    flyout.title = Theme.text(flyout, "bar", colors.goldTitle)
    flyout.title:SetPoint("TOPLEFT", 16, -12)
    -- What is read and what is clicked look different: the description is small
    -- and dim, then a line, then the pages as buttons.
    flyout.about = Theme.text(flyout, "meta", colors.muted)
    flyout.about:SetPoint("TOPLEFT", 16, -38)
    flyout.about:SetWidth(flyoutWidth - 32)
    flyout.about:SetWordWrap(true)
    flyout.line = Theme.rectangle(flyout, colors.barLine, "BORDER")
    Theme.pixelSize(flyout.line, "SetHeight", 1)
    flyout.rows = {}
    -- The card stays while the mouse is on it or on the entry it belongs to.
    flyout:SetScript("OnUpdate", function(card, elapsed)
        local owner = card.owner
        local over = card:IsMouseOver() or owner and owner:IsMouseOver()
        card.away = over and 0 or (card.away or 0) + (elapsed or 0)
        if card.away > flyoutGrace then
            card:Hide()
        end
    end)
    flyout:SetScript("OnHide", function(card)
        if card.owner then
            card.owner:UnlockHighlight()
            card.owner = nil
        end
    end)
    flyout:Hide()
    self.flyout = flyout
end

function UI:hideFlyout()
    if self.flyout then
        self.flyout:Hide()
    end
end

local function flyoutButton(flyout, onClick)
    local row = Shell.menuRow(flyout, onClick)
    row:SetHeight(flyoutRow)
    Theme.roundFill(row.fill)
    Theme.roundFill(row.hover)
    row.edges = Theme.roundLine(row, colors.panelEdge)
    row.marker = Theme.rectangle(row, colors.goldTitle, "ARTWORK")
    Theme.sideMark(row.marker, row)
    row.marker:SetWidth(3)
    row.label:SetPoint("LEFT", 12, 0)
    row.label:SetPoint("RIGHT", -58, 0)
    Theme.buttonFont(row, "body")
    row.sign = Theme.icon(row, "right", 10, colors.gold)
    row.sign:SetPoint("RIGHT", -10, 0)
    row.badge = Theme.countBadge(row)
    row.badge:SetPoint("RIGHT", -28, 0)
    return row
end

--- Closes what the menu and the bar opened over the page: with the window
--- closed they would be there again at the next opening.
function UI:closeMenus()
    self:hideFlyout()
    if self.pathMenu then
        self.pathMenu.screen:Hide()
    end
end

function UI:showFlyout(owner, title, about, group)
    local flyout = self.flyout
    flyout:Hide()
    flyout.owner, flyout.away = owner, 0
    owner:LockHighlight()
    flyout.title:SetText(title)
    flyout.about:SetText(about or "")
    local pages = {}
    for _, page in ipairs(group and group.pages or {}) do
        if self.tabs[page].available then
            pages[#pages + 1] = page
        end
    end
    -- One page is the entry itself.
    if #pages < 2 then
        pages = {}
    end
    local y = 38 + math.ceil(flyout.about:GetStringHeight() or 16) + 10
    flyout.line:SetShown(#pages > 0)
    if #pages > 0 then
        flyout.line:SetPoint("TOPLEFT", 16, -y)
        flyout.line:SetPoint("TOPRIGHT", -16, -y)
        y = y + 11
    end
    for index = 1, math.max(#pages, #flyout.rows) do
        local page, row = pages[index], flyout.rows[index]
        if page and not row then
            row = flyoutButton(flyout, function(control)
                local target = control.page
                self:hideFlyout()
                self:beginAt(function()
                    self:openTab(target)
                end)
            end)
            flyout.rows[index] = row
        end
        if row then
            row:SetShown(page ~= nil)
            row.page = page
        end
        if page then
            row:SetText(Shell.tabCaption(page))
            local open = page == self:currentTab()
            row.fill:SetColorTexture(unpack(open and colors.selected or colors.header))
            Theme.setOutline(row.edges, open and colors.selectedEdge or colors.panelEdge)
            row.marker:SetShown(open)
            Theme.setCountBadge(row.badge, self.pageCounts and self.pageCounts[page])
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 12, -y)
            row:SetPoint("TOPRIGHT", -12, -y)
            y = y + flyoutRow + flyoutGap
        end
    end
    flyout:SetHeight(y + 6)
    -- Beside its entry, kept inside the window.
    local top = (self.rail:GetTop() or 0) - (owner:GetTop() or 0)
    local lowest = (self.rail:GetHeight() or 0) - flyout:GetHeight() - 4
    flyout:ClearAllPoints()
    flyout:SetPoint("TOPLEFT", self.rail, "TOPRIGHT", 0, -math.max(0, math.min(top, lowest)))
    flyout:Show()
end

-- One size for every name: a step smaller when the longest would be cut.
local function fitNames(items)
    local room, style = Theme.sizes.rail - Theme.sizes.railCollapsed - 8, "rail"
    for _, item in pairs(items) do
        if not item.group.emblem then
            Theme.font(item.label, "rail")
            if Theme.textWidth(item.label, 9) > room then
                style = "tab"
            end
        end
    end
    for _, item in pairs(items) do
        if not item.group.emblem then
            Theme.font(item.label, style)
        end
    end
end

-- Whether the window has room for the names, and whether they are shown: the
-- choice is saved, wide at the first installation (Store.open).
local function railState(self)
    local settings = self.core.settings
    local room = (self.frame:GetWidth() or 0) >= wideMinimum
    return room, room and type(settings) == "table" and settings.railWide == true
end

--- Draws the menu again when the window or the choice has changed.
function UI:refreshRail()
    local room, wide = railState(self)
    if room ~= self.railRoom or wide == self.railCollapsed then
        self:applyRail()
    end
end

--- Narrow or wide menu. Page content starts after it, so the shared content
--- edge moves too.
function UI:applyRail()
    local sizes = Theme.sizes
    local room, wide = railState(self)
    self.railCollapsed, self.railRoom, self.menuState = not wide, room, nil
    local width = wide and sizes.rail or sizes.railCollapsed
    self.rail:SetWidth(width)
    sizes.contentLeft = self.stage and addon.GamepadStage.margin or sizes.frame + width + sizes.padX
    self:placeBar(self.rail:IsShown())
    self.contentAnchor:ClearAllPoints()
    -- Views hang one gap below this line.
    local top = sizes.contentTop - sizes.gap - 1
    self.contentAnchor:SetPoint("TOPLEFT", sizes.contentLeft, -top)
    self.contentAnchor:SetPoint("TOPRIGHT", -sizes.padX, -top)
    if self.action then
        self.action:ClearAllPoints()
        self.action:SetPoint("BOTTOMLEFT", sizes.contentLeft, 18)
    end
    if self.footerSync then
        self.footerSync:ClearAllPoints()
        self.footerSync:SetPoint("BOTTOMLEFT", sizes.contentLeft, sizes.padBottom + 2)
    end
    self.railToggle:SetShown(room)
    self.railToggle.label:SetShown(wide)
    fitNames(self.railItems)
    Theme.setIcon(self.railToggle.glyph, wide and "left" or "right", colors.gold)
    for _, item in pairs(self.railItems) do
        item.label:SetShown(wide)
        item.badge:ClearAllPoints()
        if wide then
            item.badge:SetPoint("RIGHT", -10, 0)
        else
            item.badge:SetPoint("CENTER", item.icon, "TOPRIGHT", 0, -3)
        end
    end
    for _, block in pairs(self.railSections) do
        block.line:ClearAllPoints()
        block.line:SetPoint("LEFT", block, "TOPLEFT", 13, -5)
        block.line:SetPoint("RIGHT", block, "TOPRIGHT", -13, -5)
    end
end

-- Entries and section titles from the top; in a low window the titles go
-- first, then the entries shrink. Asked every half second, so it draws again
-- only when something it depends on has changed.
function UI:layoutMenu(current, counts)
    local shown, blocks = 0, {}
    local state =
        { current.key, tostring(self.railCollapsed), tostring(self.railRoom), self.rail:GetHeight() or 0 }
    for _, group in ipairs(Shell.groups) do
        local item = self.railItems[group.key]
        local visible = item and item:IsShown()
        if visible and group.section then
            shown = shown + 1
            blocks[group.section] = true
        end
        state[#state + 1] = visible and (counts[group.key] or 0) or "-"
    end
    state = table.concat(state, " ")
    if self.menuState == state then
        return
    end
    self.menuState = state
    local count = 0
    for _ in pairs(blocks) do
        count = count + 1
    end
    local wide = not self.railCollapsed
    local foot = self.railRoom and footHeight or 0
    local space = (self.rail:GetHeight() or 0) - headHeight - foot - 6
    local heading = wide and 28 or 11
    local function rowHeight()
        local limit = wide and 38 or 42
        return shown > 0 and math.max(24, math.min(limit, math.floor((space - count * heading) / shown)))
            or limit
    end
    local height = rowHeight()
    local titled = wide
    if wide and height < 30 then
        heading, titled = 11, false
        height = rowHeight()
    end
    for _, key in ipairs(Shell.sections) do
        local block = self.railSections[key]
        block:SetShown(blocks[key] == true)
        block.title:SetShown(titled)
        block:SetHeight(heading)
    end
    local y, section = -headHeight, nil
    for _, group in ipairs(Shell.groups) do
        local item = self.railItems[group.key]
        if item and item:IsShown() then
            local selected = group == current
            item.fill:SetColorTexture(unpack(selected and colors.selected or clear))
            item.marker:SetShown(selected)
            item:ClearAllPoints()
            if group.emblem then
                item:SetHeight(headHeight)
                item:SetPoint("TOPLEFT")
                item:SetPoint("TOPRIGHT", -1, 0)
            else
                if group.section ~= section then
                    section = group.section
                    local block = self.railSections[section]
                    block:ClearAllPoints()
                    block:SetPoint("TOPLEFT", 0, y)
                    block:SetPoint("TOPRIGHT", 0, y)
                    y = y - heading
                end
                item.label:SetTextColor(unpack(selected and colors.selectedText or colors.railText))
                Theme.setIcon(item.icon, group.icon, selected and colors.goldTitle or colors.gold)
                local side = math.min(30, height - 2)
                item.icon:SetSize(side, side)
                Theme.setCountBadge(item.badge, counts[group.key])
                item.label:SetPoint("RIGHT", item.badge:IsShown() and -(item.badge:GetWidth() + 14) or -8, 0)
                item:SetHeight(height)
                item:SetPoint("TOPLEFT", 0, y)
                item:SetPoint("TOPRIGHT", -1, y)
                y = y - height
            end
        end
    end
end
