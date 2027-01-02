local _, addon = ...
-- The line on top of the window: the tabs of the open entry, or the path of an
-- inner page with the places on the same step; on the right the search, the
-- notices, the options, the Scaglie and the close button.
local L = addon.L
local UI = addon.UI
local Theme = addon.Theme
local colors = addon.Theme.colors
local Shell = addon.Shell
local clear = { 0, 0, 0, 0 }

local function barButton(bar, icon, tooltip, onClick, side)
    local size = Theme.sizes.bar
    local control = Theme.iconButton(bar, icon, tooltip, size, onClick)
    control:SetWidth(42)
    control.lip:Hide()
    control.edge:Hide()
    control.fill:SetColorTexture(unpack(clear))
    control.icon:SetSize(side, side)
    control.iconName = icon
    return control
end

local function selectBarButton(control, selected)
    if control.selected ~= selected then
        control.selected = selected
        control.fill:SetColorTexture(unpack(selected and colors.selected or clear))
        Theme.setIcon(control.icon, control.iconName, selected and colors.goldTitle or colors.gold)
    end
end

-- A tab of the bar: as tall as the bar, underlined in gold when open.
local function barTab(parent, text, onClick)
    local tab = Theme.button(parent, text, 80, Theme.sizes.bar, onClick, true)
    tab.edge:Hide()
    tab.lip:Hide()
    tab.fill:SetColorTexture(unpack(clear))
    tab.marker = Theme.rectangle(tab, colors.gold, "ARTWORK")
    tab.marker:SetPoint("BOTTOMLEFT")
    tab.marker:SetPoint("BOTTOMRIGHT")
    tab.marker:SetHeight(3)
    tab.badge = Theme.countBadge(tab)
    tab.badge:SetPoint("RIGHT", -8, 0)
    return tab
end

function UI:buildBar(frame)
    local sizes = Theme.sizes
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetHeight(sizes.bar)
    self.titleBar = bar
    local ground = Theme.rectangle(bar, colors.railSolid)
    ground:SetAllPoints()
    self.barGround = { ground, Theme.line(bar, "BOTTOM", colors.barLine, 1, "ARTWORK") }
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function()
        self:startDrag()
    end)
    bar:SetScript("OnDragStop", function()
        self:finishDrag()
    end)
    local heading = Theme.text(bar, "bar", colors.goldTitle)
    heading:SetPoint("LEFT", 20, 0)
    heading:SetWordWrap(false)
    self.heading = heading
    -- A muted line beside the title (the date on Home).
    local meta = Theme.text(bar, "body", colors.muted)
    meta:SetPoint("LEFT", heading, "RIGHT", 14, -1)
    meta:SetWordWrap(false)
    self.headingMeta = meta

    local close = barButton(bar, "close", L.windowClose, function()
        frame:Hide()
    end, 22)
    close:SetPoint("RIGHT", -4, 0)
    self.closeButton = close
    -- The own balance of Scaglie: the leaf mark and the number.
    local scaglie = Theme.button(bar, "", 60, sizes.bar, function()
        if addon.pageAvailable("treasury") and self.core.state == "authorized" then
            self:navigate("treasury")
        end
    end)
    scaglie.lip:Hide()
    scaglie.edge:Hide()
    scaglie.fill:SetColorTexture(unpack(clear))
    scaglie.mark = Theme.icon(scaglie, "treasury", 25, colors.goldTitle)
    scaglie.mark:SetPoint("LEFT", 8, 0)
    scaglie.value = Theme.text(scaglie, "rail", colors.text)
    scaglie.value:SetPoint("LEFT", 39, 0)
    Theme.hint(scaglie, L.shellBalance)
    scaglie:SetPoint("RIGHT", close, "LEFT", 0, 0)
    self.scaglieBox = scaglie
    local settings = barButton(bar, "options", L.navigationNames.tools, function()
        self:navigate("options")
    end, 25)
    self.settingsButton = settings
    local notices = barButton(bar, "notifications", L.notifications, function()
        self:navigate("notifications")
    end, 26)
    notices:SetPoint("RIGHT", settings, "LEFT", 0, 0)
    self.noticeButton = notices
    local search = barButton(bar, "search", L.searchTip, function()
        self:navigate("search")
    end, 25)
    search:SetPoint("RIGHT", notices, "LEFT", 0, 0)
    self.searchButton = search
    self.noticeBadge = Theme.badge(notices)
    self.noticeBadge:SetSize(18, 18)
    self.noticeBadge:SetPoint("CENTER", notices, "CENTER", 12, 10)

    -- One tab per page; only the tabs of the current group are shown.
    local strip = CreateFrame("Frame", nil, bar)
    strip:SetHeight(sizes.bar)
    self.tabStrip, self.tabs = strip, {}
    for _, group in ipairs(Shell.groups) do
        for _, page in ipairs(group.pages) do
            self.tabs[page] = barTab(strip, Shell.tabCaption(page), function()
                if self.barLink and self.tabs[page] == self.tabs[self:currentTab()] then
                    return self:leaveInner()
                end
                self:beginAt(function()
                    self:openTab(page)
                end)
            end)
            self.tabs[page].key = page
        end
    end
    self:buildBack(bar)
    self.crumbs = {}
    for index = 1, 3 do
        self:crumb(index):Hide()
    end
    self:buildPathMenu()
end

-- Tabs share the bar with the name of the section and the buttons. When they
-- do not fit, first their padding shrinks, then the name leaves (the menu
-- still marks the section), then a caption with a shorter one takes it, then the
-- font, and only then the captions are cut.
function UI:layoutTabs(tabs)
    local strip, heading = self.tabStrip, self.heading
    local tabbed = #tabs > 1
    heading:Show()
    strip:SetShown(tabbed)
    if not tabbed then
        return
    end
    local bar = math.floor((self.frame:GetWidth() or 0) - Theme.sizes.contentLeft + Theme.sizes.padX)
    bar = bar - self:barButtonsWidth() - 12
    -- With the joystick the picture of LB stands between the name and the tabs.
    local titled = (self.barStart or self.barLead or 20)
        + math.ceil(Theme.textWidth(heading, 11))
        + 16
        + (self.stage and 34 or 0)
    local large = self.stage and "rail" or "tab"
    local function textSum(style)
        local sum = 0
        for _, tab in ipairs(tabs) do
            if tab.fontStyle ~= style then
                tab.fontStyle = style
                Theme.buttonFont(tab, style)
            end
            tab.textWidth = math.ceil(Theme.textWidth(tab.label, 8))
                + (tab.badge:IsShown() and tab.badge:GetWidth() + 6 or 0)
            sum = sum + tab.textWidth
        end
        return sum
    end
    local function captions(short)
        for _, tab in ipairs(tabs) do
            local text = L.navigationTabsShort[tab.key]
            if text and tab.short ~= short then
                tab.short = short
                Theme.setText(tab.label, short and text or Shell.tabCaption(tab.key))
            end
        end
    end
    captions(false)
    local count, left, pad = #tabs, titled, 28
    local sum = textSum(large)
    if bar > 0 and left + sum + pad * count > bar then
        pad = math.floor((bar - left - sum) / count)
        if pad < 16 then
            if not self.stage then
                heading:Hide()
                left = self.barLead or 8
            end
            pad = math.min(28, math.floor((bar - left - sum) / count))
            if pad < 12 then
                captions(true)
                sum = textSum(large)
                pad = math.min(28, math.floor((bar - left - sum) / count))
            end
            if pad < 12 then
                sum = textSum("meta")
                pad = math.max(10, math.min(28, math.floor((bar - left - sum) / count)))
            end
        end
    end
    -- When even that is too much only the longest captions are cut.
    local sorted = {}
    for index, tab in ipairs(tabs) do
        sorted[index] = tab.textWidth + pad
    end
    table.sort(sorted)
    local room, cap = bar > 0 and bar - left or math.huge, math.huge
    for index, width in ipairs(sorted) do
        local share = math.floor(room / (count - index + 1))
        if width > share then
            cap = share
            break
        end
        room = room - width
    end
    local x = 0
    for _, tab in ipairs(tabs) do
        local width = math.max(40, math.min(tab.textWidth + pad, cap))
        tab:SetWidth(width)
        tab:ClearAllPoints()
        tab:SetPoint("LEFT", x, 0)
        local badge = tab.badge:IsShown() and tab.badge:GetWidth() + 6 or 0
        tab.label:SetPoint("BOTTOMRIGHT", -5 - badge, 0)
        x = x + width
    end
    strip:ClearAllPoints()
    if self.stage then
        strip:SetPoint("RIGHT", -self:barButtonsWidth(), 0)
    else
        strip:SetPoint("LEFT", left, 0)
    end
    strip:SetWidth(math.max(1, x))
end

function UI:barButtonsWidth()
    if self.stage then
        -- None is there: the margin, and the picture of RB after the names.
        return addon.GamepadStage.margin + 34
    end
    return 4 + 4 * 42 + (self.scaglieBox:IsShown() and self.scaglieBox:GetWidth() or 0)
end

local menuWidth, menuRowHeight, moreWidth = 340, 32, 28

function UI:crumb(index)
    local crumb = self.crumbs[index]
    if crumb then
        return crumb
    end
    crumb = Theme.button(self.titleBar, "", 60, Theme.sizes.bar, function(control)
        if control.open then
            self:goUp(control.open)
        elseif control.menu then
            self:showPathMenu(control)
        end
    end)
    crumb.edge:Hide()
    crumb.lip:Hide()
    crumb.fill:SetColorTexture(unpack(clear))
    crumb.label:SetWordWrap(false)
    crumb.label:ClearAllPoints()
    crumb.label:SetPoint("LEFT", 8, 0)
    crumb.down = Theme.icon(crumb, "down", 14, colors.gold)
    crumb.down:SetPoint("RIGHT", -7, -1)
    -- Where the name leads to its page, the list opens from the arrow alone.
    crumb.more = Theme.button(crumb, "", moreWidth, Theme.sizes.bar, function()
        self:showPathMenu(crumb)
    end)
    crumb.more:SetPoint("RIGHT")
    crumb.more.edge:Hide()
    crumb.more.lip:Hide()
    crumb.more.fill:SetColorTexture(unpack(clear))
    Theme.icon(crumb.more, "down", 14, colors.gold):SetPoint("RIGHT", -7, -1)
    Theme.hint(crumb.more, L.shellPathList)
    crumb.separator = Theme.icon(crumb, "right", 11, colors.muted)
    crumb.separator:SetPoint("CENTER", crumb, "LEFT", -6, 0)
    crumb.back = Theme.icon(crumb, "left", 18, colors.gold)
    crumb.back:SetPoint("CENTER")
    Theme.hint(crumb, function(control)
        return control.back:IsShown() and control.text
    end)
    self.crumbs[index] = crumb
    return crumb
end

-- The widths of the steps of the path in a type, and their sum.
function UI:measurePath(count, widths, style)
    local sum = 0
    for index = 1, count do
        local crumb = self.crumbs[index]
        if crumb.style ~= style then
            crumb.style = style
            Theme.buttonFont(crumb, style)
        end
        -- With the mouse gold is what leads to a page; the joystick only reads the path.
        local gold = (index == count) == (self.stage ~= nil and self.stage ~= false)
        crumb.label:SetTextColor(
            unpack(gold and colors.goldTitle or self.stage and colors.railText or colors.text)
        )
        widths[index] = crumb.back:IsShown() and 34
            or math.ceil(Theme.textWidth(crumb.label, 11)) + 16 + (crumb.menu and 20 or 0)
        sum = sum + widths[index] + (index > 1 and 12 or 0)
    end
    return sum
end

-- Where the open page sits, each step leading back to it. When the bar is
-- short the type gets smaller, then the first step leaves, which the menu marks
-- too, and in the end the longest name is cut.
function UI:layoutPath(path)
    local bar = (self.frame:GetWidth() or 0) - Theme.sizes.contentLeft + Theme.sizes.padX
    local room = math.max(200, bar - self:barButtonsWidth() - 24)
    local widths, count = {}, path and #path or 0
    for index = 1, count do
        local step, crumb = path[index], self:crumb(index)
        crumb.text, crumb.open, crumb.menu = step.text, step.open, step.menu
        crumb:SetText(step.text)
        crumb:SetEnabled(step.open ~= nil or step.menu ~= nil)
        crumb.more:SetShown(step.menu ~= nil and step.open ~= nil and not self.stage)
        crumb.down:SetShown(step.menu ~= nil and not crumb.more:IsShown())
        crumb.back:Hide()
        crumb.label:Show()
        crumb.separator:SetShown(index > 1)
    end
    room = room - (self.barStart or self.barLead or 0)
    local sum = self:measurePath(count, widths, "bar")
    local first = 1
    if sum > room and count > 1 and self.barLead then
        sum = self:measurePath(count, widths, "rail")
        if sum > room then
            first = 2
            for _, style in ipairs({ "bar", "rail", "body" }) do
                sum = self:measurePath(count, widths, style) - widths[1] - 12
                if sum <= room then
                    break
                end
            end
        end
    elseif sum > room and count > 1 then
        self.crumbs[1].back:Show()
        self.crumbs[1].label:Hide()
        for _, style in ipairs({ "bar", "rail", "body" }) do
            sum = self:measurePath(count, widths, style)
            if sum <= room then
                break
            end
        end
    end
    while sum > room and count > 1 do
        local longest = 2
        for index = 3, count do
            longest = widths[index] > widths[longest] and index or longest
        end
        local cut = math.min(sum - room, math.max(8, math.floor(widths[longest] / 6)))
        widths[longest], sum = widths[longest] - cut, sum - cut
    end
    local x = (self.barStart or self.barLead or 18) - 8
    for index = 1, count do
        local crumb = self.crumbs[index]
        crumb:SetWidth(widths[index])
        crumb.label:SetWidth(widths[index] - 14 - (crumb.menu and 20 or 0))
        crumb:ClearAllPoints()
        crumb:SetPoint("LEFT", x, 0)
        crumb:SetShown(index >= first)
        if index >= first then
            crumb.separator:SetShown(index > first)
            x = x + widths[index] + 12
        end
    end
    for index = count + 1, #self.crumbs do
        self.crumbs[index]:Hide()
    end
    -- The open list stays while its step does.
    local menu = self.pathMenu
    if not menu.owner or menu.owner.text ~= menu.under or not menu.owner:IsShown() then
        menu.screen:Hide()
    end
end

function UI:buildPathMenu()
    -- A click anywhere else closes the list.
    local window = self.titleBar:GetParent()
    local screen = CreateFrame("Button", nil, window)
    screen:SetAllPoints(window)
    screen:SetFrameStrata("FULLSCREEN_DIALOG")
    screen:SetScript("OnClick", function()
        screen:Hide()
    end)
    local menu = CreateFrame("Frame", nil, screen)
    menu:SetWidth(menuWidth)
    menu:SetFrameLevel((screen:GetFrameLevel() or 1) + 5)
    menu:EnableMouse(true)
    Theme.roundBox(menu, colors.flyout, colors.frame)
    menu.scroll = addon.Widgets.scrollFrame(menu)
    Theme.styleScrollBar(menu.scroll)
    menu.rows, menu.screen = {}, screen
    screen:Hide()
    self.pathMenu = menu
end

--- The places on the same step of the path, under its name.
function UI:showPathMenu(crumb)
    local menu, places = self.pathMenu, crumb.menu()
    local content, chosen = menu.scroll.content, 0
    for index, place in ipairs(places) do
        local row = menu.rows[index]
        if not row then
            row = Shell.menuRow(content, function(control)
                menu.screen:Hide()
                self:goUp(control.open)
            end)
            row:SetHeight(menuRowHeight)
            row.info = Theme.text(row, "meta", colors.muted)
            row.info:SetPoint("RIGHT", -10, 0)
            row.info:SetWordWrap(false)
            Theme.buttonFont(row, "body")
            row.label:SetPoint("LEFT", 14, 0)
            row.label:SetPoint("RIGHT", row.info, "LEFT", -8, 0)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * menuRowHeight)
            row:SetWidth(menuWidth - 28)
            menu.rows[index] = row
        end
        row:SetText(place.text)
        Theme.setText(row.info, place.info or "")
        local taken = place.info and math.ceil(Theme.textWidth(row.info, 6)) or 0
        Theme.buttonFont(row, Theme.fitText(row.label, place.text, "body", menuWidth - 60 - taken))
        row.open = place.open
        row.label:SetTextColor(unpack(place.selected and colors.selectedText or colors.text))
        row.fill:SetColorTexture(unpack(place.selected and colors.selected or clear))
        row:Show()
        chosen = place.selected and index or chosen
    end
    for index = #places + 1, #menu.rows do
        menu.rows[index]:Hide()
    end
    local height = #places * menuRowHeight
    local visible = math.min(height, (self.frame:GetHeight() or 0) - Theme.sizes.bar - 60)
    content:SetSize(menuWidth - 28, height)
    menu:SetHeight(visible + 8)
    menu.scroll:ClearAllPoints()
    menu.scroll:SetPoint("TOPLEFT", 4, -4)
    menu.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", crumb, "BOTTOMLEFT", 0, 2)
    menu.owner, menu.under = crumb, crumb.text
    menu.screen:Show()
    menu.scroll:SetVerticalScroll(
        math.max(0, math.min(height - visible, chosen * menuRowHeight - visible / 2))
    )
end

--- Marks the open tab again, after a view changed screen by itself.
function UI:markTabs()
    local open = self:currentTab()
    for key, tab in pairs(self.tabs) do
        local selected = key == open
        local waiting = key == "administration" and self.adminWaiting
        -- With something open inside the page, its own tab leads out of it.
        tab:SetEnabled((not selected or self.barLink ~= nil) and not waiting)
        tab.fill:SetColorTexture(unpack(selected and colors.tabSelected or clear))
        tab.label:SetTextColor(
            unpack(selected and colors.selectedText or waiting and colors.muted or colors.secondary)
        )
        tab.marker:SetShown(selected)
    end
end

--- The bar starts after the menu, or takes the whole width without it.
function UI:placeBar(menu)
    local sizes = Theme.sizes
    self.titleBar:ClearAllPoints()
    if menu then
        self.titleBar:SetPoint("TOPLEFT", self.rail, "TOPRIGHT", 0, 0)
    else
        self.titleBar:SetPoint("TOPLEFT", sizes.frame, -sizes.frame)
    end
    self.titleBar:SetPoint("TOPRIGHT", -sizes.frame, -sizes.frame)
end

function UI:refreshScaglie(memberAccess)
    local standing = memberAccess and self:scaglieStanding()
    local box = self.scaglieBox
    box:SetShown(standing ~= nil and standing ~= false and not self.stage)
    self.settingsButton:ClearAllPoints()
    if standing then
        Theme.setText(box.value, addon.ScaglieUI.amount(standing.balance))
        box:SetWidth(math.ceil(Theme.textWidth(box.value, 9)) + 48)
        self.settingsButton:SetPoint("RIGHT", box, "LEFT", 0, 0)
    else
        self.settingsButton:SetPoint("RIGHT", self.titleBar, "RIGHT", -46, 0)
    end
end

--- Tabs or path, whichever the open page has.
function UI:refreshBar()
    local view = self:viewOf(self.page)
    local path = view and view.shellPath and view:shellPath()
    path = path or nil
    self:refreshBack(path, (self.frame:GetWidth() or 0) - Theme.sizes.contentLeft + Theme.sizes.padX)
    if not self.stage then
        self.heading:SetPoint("LEFT", self.barLead or 20, 0)
    end
    self:markTabs()
    self:layoutPath(path)
    if path then
        self.heading:Hide()
        self.tabStrip:Hide()
    else
        self:layoutTabs(self.shownTabs or {})
    end
end

--- Which button of the bar opened the page, and the notices to read.
function UI:refreshBarButtons(current)
    selectBarButton(self.settingsButton, current.key == "tools")
    selectBarButton(self.noticeButton, self.page == "notifications")
    selectBarButton(self.searchButton, self.page == "search")
    Theme.setBadge(self.noticeBadge, self:unreadNotices())
end
