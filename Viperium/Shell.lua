local _, addon = ...
local L = addon.L
local UI = addon.UI
local Theme, colors = addon.Theme, addon.Theme.colors

-- The shell around every page: the menu on the left and the one-line bar on
-- top. The menu shows only signs until the player widens it; each entry names
-- one thing a member looks for, and its pages are tabs in the bar.

-- `section` starts a new block of the menu under that title. `icon` is a cell
-- of the painted icons, chosen for its drawing. A page whose view holds more
-- than one tab lists them as "page#screen": the view says which one is open
-- with shellTab(), opens one with openShellTab(screen) and calls onTab() when
-- it changes by itself. `inner` pages have no tab: they open from another page
-- and their view gives the way back with shellPath(), a list of
-- { text, open, menu } where menu() lists the places on the same step.
local navigation = {
    { key = "home", label = "overview", emblem = true, pages = { "overview" } },
    { key = "equipment", section = "improve", icon = "members", guild = true, pages = { "upgrades" } },
    {
        key = "class",
        section = "improve",
        icon = "classGuide",
        guild = true,
        pages = { "classGuide", "classGuide#pvp", "classGuide#quests" },
    },
    {
        key = "professions",
        section = "improve",
        icon = "upgrades",
        guild = true,
        pages = { "rewardRecipeMaterials", "recipeExchange" },
    },
    {
        key = "reputations",
        section = "improve",
        icon = "administration",
        guild = true,
        pages = { "reputations" },
    },
    { key = "quests", section = "explore", icon = "quest", guild = true, pages = { "rewardExperience" } },
    {
        key = "dungeons",
        section = "explore",
        icon = "dungeon",
        guild = true,
        pages = { "dungeonLoot", "rewardAccess" },
        inner = { "activities", "dungeonGuide", "dungeonQuests" },
        opensFirst = true,
        -- Inside a dungeon the menu opens that one.
        start = function(ui)
            local key = addon.DungeonLootModel.current(ui.core.platform)
            return key and "activities", key and { dungeonKey = key }
        end,
    },
    {
        key = "discoveries",
        section = "explore",
        icon = "activities",
        guild = true,
        pages = { "collection", "worldEvents" },
        -- The menu always opens the special items; Home links to a holiday.
        opensFirst = true,
    },
    {
        key = "help",
        section = "together",
        icon = "groups",
        guild = true,
        pages = { "groups#help", "groups" },
    },
    {
        key = "crafting",
        section = "together",
        icon = "crafting",
        guild = true,
        pages = { "crafting", "crafting#catalog", "crafting#registration" },
    },
    { key = "goals", section = "guild", icon = "competitions", guild = true, pages = { "goals" } },
    {
        key = "events",
        section = "guild",
        icon = "calendar",
        guild = true,
        pages = { "calendar", "competitions", "tournaments" },
    },
    {
        key = "guild",
        section = "guild",
        icon = "guild",
        guild = true,
        pages = { "members", "announcements", "treasury", "discord", "guildBoard" },
    },
    -- Opened from the bar: no entry in the menu.
    {
        key = "tools",
        hidden = true,
        pages = {
            "options",
            "notificationSettings",
            "diagnostics",
            "publicCopies",
            "administration",
            "awardLog",
        },
    },
    { key = "inbox", hidden = true, label = "notifications", pages = { "notifications" } },
    { key = "find", hidden = true, label = "search", pages = { "search" } },
}
local sections = { "improve", "explore", "together", "guild" }
local pageGroups = {}

--- The page of a tab, and its screen when the page has more than one.
local function split(key)
    local page, screen = key:match("^([^#]+)#(.+)$")
    return page or key, screen
end

for _, group in ipairs(navigation) do
    for _, key in ipairs(group.pages) do
        pageGroups[split(key)] = group
    end
    for _, key in ipairs(group.inner or {}) do
        pageGroups[key] = group
    end
end

function UI:hasPage(page) -- luacheck: ignore 212
    return pageGroups[page] ~= nil
end

-- Below this width the names would take the room of the page: the menu stays
-- narrow whatever the player chose.
local wideMinimum = 880
local headHeight, footHeight = 58, 44
local flyoutWidth, flyoutRow = 292, 32
-- How long the flyout waits for the mouse on its way from the menu.
local flyoutGrace = 0.16
local clear = { 0, 0, 0, 0 }

local function caption(group)
    return group.label and L[group.label] or L.navigationNames[group.key]
end

local function tabCaption(page)
    return L.navigationTabs[page] or L[page]
end

--- Opens the tab of a page, as a click on it.
function UI:openTab(key)
    local page, screen = split(key)
    self:navigate(page)
    local view = self.page == page and self[page]
    if view and view.openShellTab and self.activeView == view then
        view:openShellTab(screen)
    end
end

--- The pages open to the player, for the search: { key, name, section, icon }.
function UI:searchPages()
    local pages = {}
    for _, group in ipairs(navigation) do
        for _, key in ipairs(group.pages) do
            if self.tabs[key].available and key ~= "search" then
                local name, section = tabCaption(key), caption(group)
                pages[#pages + 1] = {
                    key = key,
                    name = name,
                    section = section ~= name and section or L.searchPage,
                    icon = group.icon or key == "notifications" and "notifications" or "options",
                }
            end
        end
    end
    return pages
end

--- The key of the tab on screen.
function UI:currentTab()
    local view = self[self.page]
    local screen = view and view.shellTab and view:shellTab()
    return screen and self.page .. "#" .. screen or self.page
end

--- Marks the open tab again, after a view changed screen by itself.
function UI:markTabs()
    local open = self:currentTab()
    for key, tab in pairs(self.tabs) do
        local selected = key == open
        local waiting = key == "administration" and self.adminWaiting
        tab:SetEnabled(not selected and not waiting)
        tab.fill:SetColorTexture(unpack(selected and colors.tabSelected or clear))
        tab.label:SetTextColor(
            unpack(selected and colors.selectedText or waiting and colors.muted or colors.secondary)
        )
        tab.marker:SetShown(selected)
    end
end

function UI:openGroup(group)
    if group.start and self.core:ready() then
        local page, target = group.start(self)
        if page then
            return self:navigate(page, nil, target)
        end
    end
    local remembered = not group.opensFirst and self.groupPages[group.key]
    if remembered and self.tabs[remembered] and self.tabs[remembered].available then
        return self:navigate(remembered)
    end
    for _, page in ipairs(group.pages) do
        if self.tabs[page].available then
            return self:openTab(page)
        end
    end
end

-- The menu -------------------------------------------------------------------

local function menuRow(parent, onClick)
    local row = CreateFrame("Button", nil, parent)
    row.fill = Theme.rectangle(row, clear)
    row.fill:SetAllPoints()
    local hover = Theme.rectangle(row, colors.railHover, "HIGHLIGHT")
    hover:SetAllPoints()
    row:SetHighlightTexture(hover, "BLEND")
    row.label = Theme.text(row, "rail", colors.railText)
    row.label:SetWordWrap(false)
    row:SetFontString(row.label)
    row:SetScript("OnClick", onClick)
    return row
end

function UI:menuItem(rail, group)
    local item = menuRow(rail, function()
        self:hideFlyout()
        self:openGroup(group)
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
    item:SetText(caption(group))
    item.badge = Theme.countBadge(item)
    item:SetScript("OnEnter", function()
        self:showFlyout(item, caption(group), L.navigationAbout[group.key], group)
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
    for _, group in ipairs(navigation) do
        if not group.hidden then
            self.railItems[group.key] = self:menuItem(rail, group)
        end
    end
    for _, key in ipairs(sections) do
        local block = CreateFrame("Frame", nil, rail)
        block.line = Theme.rectangle(block, colors.barLine, "ARTWORK")
        block.line:SetHeight(1)
        block.title = Theme.text(block, "label", colors.gold)
        block.title:SetPoint("BOTTOMLEFT", 16, 3)
        block.title:SetText(L.navigationSections[key]:upper())
        self.railSections[key] = block
    end
    local toggle = menuRow(rail, function()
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
    Theme.rectangle(flyout, colors.flyout):SetAllPoints()
    Theme.outline(flyout, colors.frame)
    flyout.title = Theme.text(flyout, "bar", colors.goldTitle)
    flyout.title:SetPoint("TOPLEFT", 16, -12)
    flyout.about = Theme.text(flyout, "body", colors.secondary)
    flyout.about:SetPoint("TOPLEFT", 16, -38)
    flyout.about:SetWidth(flyoutWidth - 32)
    flyout.about:SetWordWrap(true)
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
    for index = 1, math.max(#pages, #flyout.rows) do
        local page, row = pages[index], flyout.rows[index]
        if page and not row then
            row = menuRow(flyout, function(control)
                local target = control.page
                self:hideFlyout()
                self:openTab(target)
            end)
            row:SetHeight(flyoutRow)
            row.label:SetPoint("LEFT", 16, 0)
            row.label:SetPoint("RIGHT", -44, 0)
            Theme.buttonFont(row, "body")
            row.badge = Theme.countBadge(row)
            row.badge:SetPoint("RIGHT", -14, 0)
            flyout.rows[index] = row
        end
        if row then
            row:SetShown(page ~= nil)
            row.page = page
        end
        if page then
            row:SetText(tabCaption(page))
            row.fill:SetColorTexture(unpack(page == self:currentTab() and colors.selected or clear))
            Theme.setCountBadge(row.badge, self.pageCounts and self.pageCounts[page])
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 1, -y)
            row:SetPoint("TOPRIGHT", -1, -y)
            y = y + flyoutRow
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

--- Narrow or wide menu; the choice is saved, narrow until the player asks.
--- Page content starts after the menu, so the shared content edge moves too.
function UI:applyRail()
    local sizes, settings = Theme.sizes, self.core.settings
    local room = (self.frame:GetWidth() or 0) >= wideMinimum
    local wide = room and type(settings) == "table" and settings.railWide == true
    self.railCollapsed, self.railRoom, self.menuState = not wide, room, nil
    local width = wide and sizes.rail or sizes.railCollapsed
    self.rail:SetWidth(width)
    sizes.contentLeft = sizes.frame + width + sizes.padX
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
    for _, group in ipairs(navigation) do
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
    for _, key in ipairs(sections) do
        local block = self.railSections[key]
        block:SetShown(blocks[key] == true)
        block.title:SetShown(titled)
        block:SetHeight(heading)
    end
    local y, section = -headHeight, nil
    for _, group in ipairs(navigation) do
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

-- The bar --------------------------------------------------------------------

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
    Theme.rectangle(bar, colors.railSolid):SetAllPoints()
    Theme.line(bar, "BOTTOM", colors.barLine, 1, "ARTWORK")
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
    scaglie:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, L.shellBalance)
    end)
    scaglie:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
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
    for _, group in ipairs(navigation) do
        for _, page in ipairs(group.pages) do
            self.tabs[page] = barTab(strip, tabCaption(page), function()
                self:openTab(page)
            end)
        end
    end
    self.crumbs = {}
    for index = 1, 3 do
        self:crumb(index):Hide()
    end
    self:buildPathMenu()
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

--- The bar and the menu, before any page is drawn.
function UI:buildNavigation(frame)
    self:buildMenu(frame)
    self:buildBar(frame)
end

--- While the loading board covers the page the menu has nothing to open.
function UI:showMenu(shown)
    if self.rail:IsShown() ~= shown then
        self.rail:SetShown(shown)
        self:hideFlyout()
        self:placeBar(shown)
    end
end

local function pageVisible(ui, page, group, memberAccess, adminVisible)
    if page == "classGuide#quests" then
        -- Some classes have no quests of their own for a race.
        local view = ui.classGuide
        if view and view.classID and not view:hasQuests() then
            return false
        end
    end
    page = split(page)
    if page == "rewardExperience" then
        -- Nothing to earn at the last level; a link to a quest still opens it.
        local platform = ui.core.platform
        local level = platform:read(platform.api.UnitLevel, "player")
        local linked = ui.rewardExperience and ui.rewardExperience.questLink
        if addon.isInteger(level, 60, 65535) and not linked then
            return false
        end
    end
    return (not group.guild or memberAccess)
        and addon.pageAvailable(page)
        and (page ~= "publicCopies" or memberAccess)
        and (page ~= "guildBoard" or ui.core.policy:displayModerates())
        and (page ~= "administration" and page ~= "awardLog" or adminVisible)
end

-- Tabs share the bar with the name of the section and the buttons. When they
-- do not fit, first their padding shrinks, then the name leaves (the menu
-- still marks the section), then the font, and only then the captions are cut.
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
    local titled = 20 + math.ceil(Theme.textWidth(heading, 11)) + 16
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
    local count, left, pad = #tabs, titled, 28
    local sum = textSum("tab")
    if bar > 0 and left + sum + pad * count > bar then
        pad = math.floor((bar - left - sum) / count)
        if pad < 16 then
            heading:Hide()
            left = 8
            pad = math.min(28, math.floor((bar - left - sum) / count))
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
    strip:SetPoint("LEFT", left, 0)
    strip:SetWidth(math.max(1, x))
end

function UI:barButtonsWidth()
    return 4 + 4 * 42 + (self.scaglieBox:IsShown() and self.scaglieBox:GetWidth() or 0)
end

-- The counts of each page and entry: orders I can craft, events within a day
-- and group requests that suit me. Read at most every 5 s.
function UI:menuCounts(memberAccess)
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not memberAccess or not core:ready() then
        return {}
    end
    local cache = self.railCountCache
    if cache and cache.expires > at and cache.character == core.character then
        return cache.values
    end
    local values = {}
    if core.crafting and addon.pageAvailable("crafting") then
        values.crafting = core.crafting:availableCount()
    end
    local events = 0
    for _, row in ipairs(core.calendar and core.calendar:list(at, at + 86400) or {}) do
        if not row.record.current.cancelled then
            events = events + 1
        end
    end
    values.calendar = events
    if core.groups and core.groups:ready() then
        local signals = 0
        for _, entry in ipairs(core.groups:list(nil, at)) do
            if entry.dashboard and not entry.own then
                signals = signals + 1
            end
        end
        values.groups = signals
    end
    self.railCountCache = { expires = at + 5, character = core.character, values = values }
    return values
end

function UI:refreshScaglie(memberAccess)
    local standing = memberAccess and self:scaglieStanding()
    local box = self.scaglieBox
    box:SetShown(standing ~= nil and standing ~= false)
    self.settingsButton:ClearAllPoints()
    if standing then
        Theme.setText(box.value, addon.ScaglieUI.amount(standing.balance))
        box:SetWidth(math.ceil(Theme.textWidth(box.value, 9)) + 48)
        self.settingsButton:SetPoint("RIGHT", box, "LEFT", 0, 0)
    else
        self.settingsButton:SetPoint("RIGHT", self.titleBar, "RIGHT", -46, 0)
    end
end

-- The path of an inner page --------------------------------------------------

local menuWidth, menuRowHeight = 300, 32

function UI:crumb(index)
    local crumb = self.crumbs[index]
    if crumb then
        return crumb
    end
    crumb = Theme.button(self.titleBar, "", 60, Theme.sizes.bar, function(control)
        if control.menu then
            self:showPathMenu(control)
        elseif control.open then
            control.open()
        end
    end)
    crumb.edge:Hide()
    crumb.lip:Hide()
    crumb.fill:SetColorTexture(unpack(clear))
    Theme.buttonFont(crumb, "bar")
    crumb.label:SetWordWrap(false)
    crumb.label:ClearAllPoints()
    crumb.label:SetPoint("LEFT", 8, 0)
    crumb.down = Theme.icon(crumb, "down", 14, colors.gold)
    crumb.down:SetPoint("RIGHT", -7, -1)
    crumb.separator = Theme.icon(crumb, "right", 11, colors.muted)
    crumb.separator:SetPoint("CENTER", crumb, "LEFT", -6, 0)
    crumb.back = Theme.icon(crumb, "left", 18, colors.gold)
    crumb.back:SetPoint("CENTER")
    crumb:SetScript("OnEnter", function(control)
        if control.back:IsShown() then
            Theme.showTooltip(control, control.text)
        end
    end)
    crumb:SetScript("OnLeave", Theme.hideTooltip)
    self.crumbs[index] = crumb
    return crumb
end

-- Where the open page sits, each step leading back to it. When the bar is
-- short the first step becomes an arrow, then the longest name is cut.
function UI:layoutPath(path)
    local bar = (self.frame:GetWidth() or 0) - Theme.sizes.contentLeft + Theme.sizes.padX
    local room = math.max(200, bar - self:barButtonsWidth() - 24)
    local widths, sum, count = {}, 0, path and #path or 0
    for index = 1, count do
        local step, crumb = path[index], self:crumb(index)
        crumb.text, crumb.open, crumb.menu = step.text, step.open, step.menu
        crumb:SetText(step.text)
        crumb:SetEnabled(step.open ~= nil or step.menu ~= nil)
        crumb.label:SetTextColor(unpack(index == count and colors.goldTitle or colors.railText))
        crumb.down:SetShown(step.menu ~= nil)
        crumb.back:Hide()
        crumb.label:Show()
        crumb.separator:SetShown(index > 1)
        widths[index] = math.ceil(Theme.textWidth(crumb.label, 11)) + 16 + (step.menu and 20 or 0)
        sum = sum + widths[index] + (index > 1 and 12 or 0)
    end
    if sum > room and count > 1 then
        sum = sum - widths[1] + 34
        widths[1] = 34
        self.crumbs[1].back:Show()
        self.crumbs[1].label:Hide()
        while sum > room do
            local longest = 2
            for index = 3, count do
                longest = widths[index] > widths[longest] and index or longest
            end
            local cut = math.min(sum - room, math.max(8, math.floor(widths[longest] / 6)))
            widths[longest], sum = widths[longest] - cut, sum - cut
        end
    end
    local x = 10
    for index = 1, count do
        local crumb = self.crumbs[index]
        crumb:SetWidth(widths[index])
        crumb.label:SetWidth(widths[index] - 14 - (crumb.menu and 20 or 0))
        crumb:ClearAllPoints()
        crumb:SetPoint("LEFT", x, 0)
        crumb:Show()
        x = x + widths[index] + 12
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
    Theme.rectangle(menu, colors.flyout):SetAllPoints()
    Theme.outline(menu, colors.frame)
    menu.scroll = addon.Widgets.scrollFrame(menu)
    Theme.styleScrollBar(menu.scroll)
    menu.rows, menu.screen = {}, screen
    screen:Hide()
    self.pathMenu = menu
end

--- The places on the same step of the path, under its name.
function UI:showPathMenu(crumb)
    local menu, places = self.pathMenu, crumb.menu()
    -- The dungeon itself comes first when the page is one of its parts.
    if crumb.open then
        table.insert(
            places,
            1,
            { text = L.shellPathOpen:format(crumb.text), open = crumb.open, first = true }
        )
    end
    local content, chosen = menu.scroll.content, 0
    for index, place in ipairs(places) do
        local row = menu.rows[index]
        if not row then
            row = menuRow(content, function(control)
                menu.screen:Hide()
                control.open()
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
        row.open = place.open
        row.label:SetTextColor(
            unpack(place.first and colors.goldTitle or place.selected and colors.selectedText or colors.text)
        )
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

--- Tabs or path, whichever the open page has.
function UI:refreshBar()
    self:markTabs()
    local view = self[self.page]
    local path = view and view.shellPath and view:shellPath()
    self:layoutPath(path)
    if path then
        self.heading:Hide()
        self.tabStrip:Hide()
    else
        self:layoutTabs(self.shownTabs or {})
    end
    self.path = path or nil
end

function UI:refreshNavigation(memberAccess, adminVisible, authority)
    local current = pageGroups[self.page]
    if not current or not pageVisible(self, self.page, current, memberAccess, adminVisible) then
        self.page, current = "overview", pageGroups.overview
    end
    self.groupPages[current.key] = self.page
    self.managesLinks = adminVisible and authority ~= nil
    local settings = self.core.settings
    local room = (self.frame:GetWidth() or 0) >= wideMinimum
    local wide = room and type(settings) == "table" and settings.railWide == true
    if room ~= self.railRoom or wide == self.railCollapsed then
        self:applyRail()
    end

    local pageCounts, counts = self:menuCounts(memberAccess), {}
    self.pageCounts = pageCounts
    local shownTabs = {}
    for _, group in ipairs(navigation) do
        local visible = false
        for _, page in ipairs(group.pages) do
            local tab = self.tabs[page]
            tab.available = pageVisible(self, page, group, memberAccess, adminVisible) and true or false
            visible = visible or tab.available
            local open = group == current and tab.available
            tab:SetShown(open)
            if open then
                shownTabs[#shownTabs + 1] = tab
            end
            if tab.available and pageCounts[page] then
                counts[group.key] = (counts[group.key] or 0) + pageCounts[page]
            end
            Theme.setCountBadge(tab.badge, pageCounts[page])
        end
        local item = self.railItems[group.key]
        if item then
            item:SetShown(visible)
        end
    end
    self.adminWaiting = authority == nil
    self.shownTabs = shownTabs
    self:layoutMenu(current, counts)
    Theme.setText(self.heading, caption(current))
    self:refreshScaglie(memberAccess)
    self:refreshBar()
    selectBarButton(self.settingsButton, current.key == "tools")
    selectBarButton(self.noticeButton, self.page == "notifications")
    selectBarButton(self.searchButton, self.page == "search")
    Theme.setBadge(self.noticeBadge, self:unreadNotices())
end
