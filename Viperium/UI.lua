local _, addon = ...
local L = addon.L
local button, printLine = addon.Widgets.button, addon.Widgets.printLine
local Theme, colors = addon.Theme, addon.Theme.colors
local UI = {}
UI.__index = UI
addon.UI = UI

local navigation = {
    { pages = { "overview" } },
    { label = "navigationGuild", guild = true, pages = { "members", "announcements" } },
    {
        label = "navigationActivities",
        guild = true,
        pages = {
            "activities",
            "crafting",
            "upgrades",
            "recipeExchange",
            "calendar",
            "groups",
            "competitions",
            "tournaments",
        },
    },
    {
        label = "navigationTools",
        pages = { "notifications", "publicCopies", "diagnostics", "administration" },
    },
}
local pageCount = 0
local pageAccents = { options = colors.sky }
for _, section in ipairs(navigation) do
    pageCount = pageCount + #section.pages
    for _, page in ipairs(section.pages) do
        pageAccents[page] = section.label == "navigationTools" and colors.sky
            or section.label == "navigationActivities" and colors.mint
            or colors.gold
    end
end

local pageViews = {
    members = addon.MembersView,
    crafting = addon.CraftingView,
    upgrades = addon.UpgradeView,
    recipeExchange = addon.RecipeExchangeView,
    calendar = addon.CalendarView,
    groups = addon.GroupsView,
    activities = addon.ActivitiesView,
    competitions = addon.CompetitionView,
    tournaments = addon.TournamentView,
    dashboard = addon.Dashboard,
    notifications = addon.InboxView,
    announcements = addon.AnnouncementsView,
    publicCopies = addon.PublicRelayView,
    options = addon.ReleaseView,
}

local function makePage(ui, name)
    local core, frame, heading = ui.core, ui.frame, ui.heading
    local view = pageViews[name]
    if name == "members" then
        return view.new(core, frame, heading, function(guid)
            ui:navigate("crafting")
            if ui.page == "crafting" then
                ui.crafting:forMember(guid)
            end
        end, function(guid)
            ui:openComparison(guid)
        end)
    elseif name == "crafting" then
        return view.new(core, frame, heading, function(row)
            ui:openUpgrade(row)
        end)
    elseif name == "upgrades" then
        return view.new(core, frame, heading, function(row)
            ui:navigate("crafting")
            if ui.page == "crafting" then
                ui.crafting:openForm(row, true)
            end
        end, function(source)
            ui:navigate("activities", nil, source)
        end)
    elseif name == "calendar" then
        return view.new(core, frame, heading, function(key)
            ui:navigate("competitions")
            if ui.page == "competitions" then
                ui.competitions:open(key)
            end
        end)
    elseif name == "dashboard" then
        return view.new(core, frame, heading, function(page, card, target)
            ui:navigate(page, card, target)
        end)
    elseif name == "options" then
        return view.new(core, frame, heading, function(menu)
            if not ui.dashboard then
                ui.dashboard = makePage(ui, "dashboard")
                ui.dashboard.pane:Hide()
            end
            ui.dashboard:menu(menu)
        end)
    elseif name == "notifications" then
        return view.new(core, frame, heading, function(notice)
            ui:openNotice(notice)
        end)
    elseif name == "activities" then
        return view.new(core, frame, heading, function(dungeon)
            ui:navigate("groups")
            if ui.page == "groups" then
                ui.groups:begin("dungeon", dungeon)
            end
        end, function(row, item)
            ui:navigate("upgrades", nil, { id = item.id, source = row })
        end)
    end
    return view.new(core, frame, heading)
end

local function backdrop(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(unpack(colors.window))
    frame:SetBackdropBorderColor(unpack(colors.edge))
end

local function tooltip(frame, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function UI.new(core)
    local self = setmetatable({ core = core, page = "overview", admin = addon.AdminView.new(core) }, UI)
    core.toast = function(key, subject, points)
        self:notify(key, subject, points)
    end
    return self
end

function UI:attachMinimap()
    if self.minimap or not Minimap then
        return
    end
    local map, settings = Minimap, self.core.settings
    local control = CreateFrame("Button", nil, map)
    control:SetSize(31, 31)
    control:SetFrameStrata("MEDIUM")
    control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    control:RegisterForDrag("LeftButton")
    control:SetHighlightTexture(136477) -- Blizzard minimap highlight.

    local background = control:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)
    background:SetTexture(136467) -- Blizzard minimap button background.
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", background, "CENTER")
    if not icon:SetTexture("Interface\\AddOns\\Viperium\\MinimapIcon.tga") then
        icon:SetSize(17, 17)
        icon:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    end
    local ring = control:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture(136430) -- Blizzard minimap tracking border.

    local function position(angle)
        control:ClearAllPoints()
        control:SetPoint(
            "CENTER",
            map,
            "CENTER",
            math.cos(angle) * (map:GetWidth() / 2 + 5),
            math.sin(angle) * (map:GetHeight() / 2 + 5)
        )
    end
    local angle = settings and settings.minimapAngle
    position(type(angle) == "number" and angle >= -math.pi and angle <= math.pi and angle or 2.4)

    local getCursorPosition = self.core.platform.api.GetCursorPosition
    local function followCursor()
        local centerX, centerY = map:GetCenter()
        if not centerX or not centerY then
            return
        end
        local x, y = getCursorPosition()
        local scale = map:GetEffectiveScale()
        local nextAngle = math.atan2(y / scale - centerY, x / scale - centerX)
        position(nextAngle)
        return nextAngle
    end
    if type(getCursorPosition) == "function" then
        control:SetScript("OnDragStart", function()
            GameTooltip:Hide()
            control:SetScript("OnUpdate", followCursor)
        end)
        control:SetScript("OnDragStop", function()
            control:SetScript("OnUpdate", nil)
            local nextAngle = followCursor()
            if settings and nextAngle then
                settings.minimapAngle = nextAngle
            end
        end)
        control:SetScript("OnHide", function()
            control:SetScript("OnUpdate", nil)
        end)
    end
    control:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            self.page = "notifications"
            self:show()
        else
            self:toggle()
        end
    end)
    tooltip(control, L.minimap)
    self.minimap = control
end

function UI:attachMailbox()
    local platform = self.core.platform
    local mailbox = platform.api.MailFrame
    if not mailbox or platform:inCombat() then
        return
    end
    if not self.mailOrder then
        self.mailOrder = button(mailbox, L.craftDraftMail, 145, function()
            local order = self.core.crafting:singleMailOrder()
            if order then
                printLine(L[self.core.crafting:draftMail(order)])
            end
        end)
        self.mailOrder:SetPoint("TOPLEFT", mailbox, "TOPRIGHT", 3, -28)
    end
    self.mailOrder:SetShown(self.core.crafting:singleMailOrder() ~= nil)
end

function UI:saveBounds()
    local settings = self.core.settings
    if settings then
        local x, y = self.frame:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            settings.window =
                { width = self.frame:GetWidth(), height = self.frame:GetHeight(), x = x - cx, y = y - cy }
        end
    end
end

function UI:buildNavigation(frame)
    local rail = Theme.rectangle(frame, colors.rail)
    rail:SetPoint("TOPLEFT", 1, -54)
    rail:SetPoint("BOTTOMLEFT", 1, 1)
    rail:SetWidth(172)
    local border = Theme.rectangle(frame, colors.divider)
    border:SetPoint("TOPLEFT", rail, "TOPRIGHT")
    border:SetPoint("BOTTOMLEFT", rail, "BOTTOMRIGHT")
    border:SetWidth(1)

    self.tabs, self.navigationLabels = {}, {}
    for index, group in ipairs(navigation) do
        if group.label then
            local label = Theme.label(frame, "GameFontHighlightSmall", colors.gold)
            label:SetText(L[group.label])
            self.navigationLabels[index] = label
        end
        for _, page in ipairs(group.pages) do
            local tab = Theme.button(frame, L[page], 151, 22, function()
                self:navigate(page)
            end)
            tab.icon = Theme.icon(tab, page, 17)
            tab.icon:SetPoint("LEFT", 7, 0)
            tab.label:ClearAllPoints()
            tab.label:SetPoint("TOPLEFT", 30, 0)
            tab.label:SetPoint("BOTTOMRIGHT", -5, 0)
            local marker = Theme.rectangle(tab, colors.mint, "OVERLAY")
            marker:SetWidth(2)
            marker:SetPoint("TOPLEFT", 0, -3)
            marker:SetPoint("BOTTOMLEFT", 0, 3)
            tab.marker = marker
            self.tabs[page] = tab
        end
    end
end

function UI:refreshNavigation(memberAccess, adminVisible, authority)
    local step = math.min(23, math.floor((self.frame:GetHeight() - 132) / pageCount))
    if
        self.navigationPage == self.page
        and self.navigationAccess == memberAccess
        and self.navigationAdmin == adminVisible
        and self.navigationAuthority == authority
        and self.navigationStep == step
    then
        return
    end
    local y = -63
    for index, group in ipairs(navigation) do
        local groupVisible = not group.guild or memberAccess
        local label = self.navigationLabels[index]
        if label then
            label:SetShown(groupVisible)
            if groupVisible then
                y = y - 5
                label:ClearAllPoints()
                label:SetPoint("TOPLEFT", 19, y)
                y = y - 16
            end
        end
        for _, page in ipairs(group.pages) do
            local tab = self.tabs[page]
            local visible = groupVisible
                and (page ~= "publicCopies" or memberAccess)
                and (page ~= "administration" or adminVisible)
            local selected = page == self.page
            tab:SetShown(visible)
            if visible then
                tab:ClearAllPoints()
                tab:SetPoint("TOPLEFT", 11, y)
                tab:SetHeight(step - 1)
                y = y - step
                tab:SetEnabled(not selected and (page ~= "administration" or authority ~= nil))
                tab.fill:SetColorTexture(unpack(selected and colors.selected or colors.rail))
                tab.marker:SetShown(selected)
                tab.icon:SetVertexColor(unpack(selected and colors.mint or colors.gold))
                tab.label:SetTextColor(unpack(selected and colors.text or colors.muted))
            elseif selected then
                self.page = "overview"
                return self:refreshNavigation(memberAccess, adminVisible, authority)
            end
        end
    end
    self.navigationPage, self.navigationAccess = self.page, memberAccess
    self.navigationAdmin, self.navigationAuthority = adminVisible, authority
    self.navigationStep = step
end

function UI:build()
    local frame = CreateFrame("Frame", "ViperiumMainFrame", UIParent, "BackdropTemplate")
    self.frame = frame
    -- The native Escape handler closes frames listed here.
    local special = _G.UISpecialFrames
    if type(special) == "table" then
        local listed = false
        for _, entry in ipairs(special) do
            listed = listed or entry == "ViperiumMainFrame"
        end
        if not listed then
            special[#special + 1] = "ViperiumMainFrame"
        end
    end
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(680, 440, 1100, 760)
    local bounds = self.core.settings and self.core.settings.window
    local function dimension(key, minimum, maximum, default)
        local value = type(bounds) == "table" and bounds[key]
        return type(value) == "number" and value >= minimum and value <= maximum and value or default
    end
    frame:SetSize(dimension("width", 680, 1100, 872), dimension("height", 440, 760, 520))
    frame:SetPoint(
        "CENTER",
        UIParent,
        "CENTER",
        dimension("x", -8192, 8192, 0),
        dimension("y", -8192, 8192, 0)
    )
    backdrop(frame)

    local titleBar = CreateFrame("Frame", nil, frame)
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(53)
    self.titleBar = titleBar
    local fill = Theme.rectangle(titleBar, colors.header)
    fill:SetAllPoints()
    Theme.gradient(fill, { 0.062, 0.122, 0.093, 1 }, { 0.136, 0.226, 0.167, 1 })
    local seam = Theme.rectangle(titleBar, colors.edge, "BORDER")
    seam:SetHeight(1)
    seam:SetPoint("BOTTOMLEFT")
    seam:SetPoint("BOTTOMRIGHT")
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:saveBounds()
    end)
    local emblem = titleBar:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(38, 38)
    emblem:SetPoint("LEFT", 13, 0)
    emblem:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    local title = Theme.label(titleBar, "GameFontNormalHuge", colors.gold)
    title:SetPoint("LEFT", emblem, "RIGHT", 10, 0)
    title:SetText(L.title)
    local close = Theme.iconButton(titleBar, "close", L.windowClose, 28, function()
        frame:Hide()
    end)
    close:SetPoint("RIGHT", -10, 0)
    local settings = Theme.iconButton(titleBar, "options", L.options, 28, function()
        self:navigate("options")
    end)
    settings:SetPoint("RIGHT", close, "LEFT", -7, 0)
    self.settingsButton = settings

    local content = Theme.rectangle(frame, colors.content)
    content:SetPoint("TOPLEFT", 174, -54)
    content:SetPoint("BOTTOMRIGHT", -1, 1)
    Theme.gradient(content, colors.content, { 0.092, 0.155, 0.120, 1 })
    self:buildNavigation(frame)

    local heading = Theme.label(frame, "GameFontNormalHuge", colors.text)
    heading:SetPoint("TOPLEFT", 190, -70)
    heading:SetPoint("TOPRIGHT", -66, -70)
    self.heading = heading
    local pageBand = Theme.rectangle(frame, colors.surface)
    pageBand:SetPoint("TOPLEFT", 175, -55)
    pageBand:SetPoint("BOTTOMRIGHT", heading, "BOTTOMRIGHT", 65, -7)
    local pageAccent = Theme.rectangle(frame, colors.gold, "BORDER")
    pageAccent:SetPoint("TOPLEFT", heading, "TOPLEFT", -9, 1)
    pageAccent:SetPoint("BOTTOMLEFT", heading, "BOTTOMLEFT", -9, -1)
    pageAccent:SetWidth(2)
    local pageIcon = Theme.icon(frame, "overview", 25)
    pageIcon:SetPoint("RIGHT", heading, "RIGHT", 33, 0)
    self.pageAccent, self.pageIcon = pageAccent, pageIcon
    local rule = Theme.rectangle(frame, colors.divider, "BORDER")
    rule:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -6)
    rule:SetPoint("TOPRIGHT", heading, "BOTTOMRIGHT", 44, -6)
    rule:SetHeight(1)
    local summary = Theme.plate(frame)
    summary:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -14)
    summary:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -22, 65)
    local scroll = CreateFrame("ScrollFrame", nil, summary, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -10)
    scroll:SetPoint("BOTTOMRIGHT", -25, 10)
    local scrollBody = CreateFrame("Frame", nil, scroll)
    scrollBody:SetSize(1, 1)
    scroll:SetScrollChild(scrollBody)
    local body = Theme.label(scrollBody, "GameFontHighlight")
    body:SetPoint("TOPLEFT")
    body:SetPoint("TOPRIGHT")
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetSpacing(3)
    self.body, self.summary, self.summaryScroll = body, summary, scroll
    local function arrange(_, width)
        scrollBody:SetWidth(width)
        scrollBody:SetHeight(math.max(1, body:GetStringHeight() + 4))
    end
    self.arrangeSummary = arrange
    scroll:HookScript("OnSizeChanged", arrange)
    self.loading = addon.LoadingView.new(frame)
    self.loading.pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    self.loading.pane:SetPoint("TOPRIGHT", heading, "BOTTOMRIGHT", 44, -12)
    self.loading.pane:SetHeight(108)
    self.members = makePage(self, "members")

    local action = Theme.primaryButton(frame, L.liveChecksStart, 207, function()
        local status
        if self.page == "diagnostics" and addon.LiveChecks then
            status = addon.LiveChecks.open(self.core, nil, nil, nil, true)
        elseif self.page == "administration" then
            status = self.core.policy:defaultRanks()
        end
        if status then
            printLine(L[status])
        end
        self:refresh()
    end)
    action:SetPoint("BOTTOMLEFT", 190, 20)
    self.action = action
    local discovery = button(frame, L.discover, 152, function()
        printLine(L[self.core:discover()])
        self:refresh()
    end)
    discovery:SetPoint("BOTTOMLEFT", action, "BOTTOMRIGHT", 8, 0)
    self.discovery = discovery
    local adminStatus = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    adminStatus:SetPoint("BOTTOMRIGHT", -28, 27)
    adminStatus:SetText(L.adminCheckingRoster)
    self.adminStatus = adminStatus
    local resize = CreateFrame("Button", nil, frame)
    resize:SetSize(20, 20)
    resize:SetPoint("BOTTOMRIGHT", -4, 4)
    resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resize:RegisterForDrag("LeftButton")
    resize:SetScript("OnDragStart", function()
        frame:StartSizing("BOTTOMRIGHT")
    end)
    resize:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:saveBounds()
    end)
    tooltip(resize, L.resize)
end

function UI:refresh()
    local core = self.core
    if
        self.toast
        and self.toastCategory ~= "technical"
        and self.toast:IsShown()
        and (not core:ready() or not core.identity or self.toastGuild ~= core.identity.key)
    then
        self.toast:Hide()
    end
    if not self.frame or not self.frame:IsShown() then
        return
    end
    if addon.DebugRole then
        self.debugRole = addon.DebugRole.refresh(self.debugRole, self.titleBar, core, function()
            self:refresh()
        end)
    end
    local adminVisible, authority = self.admin:refreshAccess()
    local memberAccess = core.state == "authorized"
    if not memberAccess then
        self.members:clearSelection()
    end
    self:refreshNavigation(memberAccess, adminVisible, authority)
    local settingsSelected = self.page == "options"
    if self.settingsSelected ~= settingsSelected then
        self.settingsSelected = settingsSelected
        self.settingsButton.fill:SetColorTexture(
            unpack(settingsSelected and colors.selected or colors.surface)
        )
    end
    local view = self:refreshPage()
    local waiting = self.page == "overview"
        and not core:ready()
        and (core.reason == "checking" or core.state == "authorized" and not core.roster)
    self.loading:set(waiting and L.loadingGuild or nil)
    self.body:SetShown(not view and not waiting)
    self.summary:SetShown(not view and not waiting)
    local lines, label
    if not view then
        lines, label = self:pageText(authority)
    end
    local content = lines and table.concat(lines, "\n") or ""
    if self.body:GetText() ~= content then
        self.body:SetText(content)
        self.arrangeSummary(nil, self.summaryScroll:GetWidth() or 1)
    end
    local adminWaiting = self.page == "administration" and authority == nil
    self.adminStatus:SetShown(adminWaiting)
    self.action:SetEnabled(not adminWaiting)
    self.action:SetShown(label ~= nil)
    self.discovery:SetShown(self.page == "diagnostics" and core.sync ~= nil and core:ready())
    if label then
        Theme.setText(self.action, label)
    end
end

function UI:refreshPage()
    local page = self.page
    local name = page == "overview" and self.core:ready() and "dashboard" or page
    local view
    if pageViews[name] then
        view = self[name] or makePage(self, name)
        self[name] = view
    end
    if page ~= "members" then
        Theme.setText(self.heading, L[page])
    end
    if self.styledPage ~= page then
        self.styledPage = page
        local accent = pageAccents[page] or colors.gold
        self.pageAccent:SetColorTexture(unpack(accent))
        Theme.setIcon(self.pageIcon, page, accent)
        self.summaryScroll:SetVerticalScroll(0)
    end
    if self.activeView ~= view then
        if self.activeView then
            self.activeView.pane:Hide()
            if self.activeView == self.dashboard then
                self.dashboard.order = nil
            end
        end
        self.activeView = view
        self.body:SetShown(view == nil)
        if view then
            view.pane:Show()
        end
    end
    if name == "options" then
        view:refresh(self.releaseNotes)
    elseif view then
        view:refresh()
    end
    if addon.LiveChecks and self.core:ready() then
        local report = self.core.platform.api.ViperiumTestReport
        local width = self.frame:GetWidth()
        if
            report
            and width
            and (self.testReport ~= report or self.testPage ~= page or self.testWide ~= (width >= 940))
        then
            addon.LiveChecks.observePage(report, page, width, self.core.platform:serverTime())
            self.testReport, self.testPage, self.testWide = report, page, width >= 940
        end
    end
    return view
end

function UI:pageText(authority)
    local core = self.core
    if self.page == "administration" then
        return self.admin:content(authority)
    end
    local diagnostics = self.page == "diagnostics"
    local lines = diagnostics and core:report() or { L.status:format(L[core.reason]) }
    local role = core.policy:role()
    if role then
        lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
    end
    if diagnostics and addon.LiveChecks then
        local report = _G.ViperiumTestReport
        if report then
            lines[#lines + 1] = addon.LiveChecks.status(report, core, core.platform:serverTime())
        end
        return lines, report and L.liveChecksExport or L.liveChecksStart
    elseif not diagnostics and core.reason == "needsHash" then
        lines[#lines + 1] = L.configHelp
    end
    return lines
end

function UI:navigate(page, card, target)
    self.page = page
    self:refresh()
    if page == "groups" and self.page == page then
        self.core.groups:touch()
    end
    if (not card and not target) or self.page ~= page then
        return
    end
    if page == "activities" and target then
        self.activities:showRecommendation(target)
    elseif page == "calendar" and target then
        self.calendar:openEvent(target)
    elseif page == "competitions" and target then
        self.competitions:open(target)
    elseif page == "groups" and target then
        self.groups:select(target)
    elseif page == "crafting" then
        self.crafting.filter = card == "orders" and 3 or card == "personal" and 2 or 5
        self.crafting:show("board")
    elseif page == "groups" then
        self.groups.kind = card == "help" and "help" or nil
        self.groups:open()
    elseif page == "upgrades" then
        if target then
            self.upgrades:compare(target.id, nil, nil, target.source)
        else
            self.upgrades:load("personal")
        end
    end
end

function UI:openNotice(notice)
    local category = addon.Notifications.category(notice.key)
    local page = notice.page
        or ({
            technical = "diagnostics",
            orders = "crafting",
            recipes = "recipeExchange",
            calendar = "calendar",
            upgrades = "upgrades",
            announcements = "announcements",
        })[category]
    if not page or not self.tabs[page] then
        return
    end
    self:navigate(page)
    if self.page == "upgrades" and notice.key == "noticeRecipeUpgrade" and self.upgrades then
        self.upgrades:load("offers")
    end
    if self.page ~= page or not notice.entity then
        return
    end
    if page == "calendar" then
        self.calendar:openEvent(notice.entity)
    elseif page == "crafting" then
        local owner, id = notice.entity:match("^([^/]+)/([^/]+)$")
        local row = owner and self.core.crafting:get(owner, id)
        if row then
            self.crafting:selectOrder(row)
        end
    elseif page == "groups" then
        self.groups:select(notice.entity)
    elseif page == "recipeExchange" and notice.key == "noticeRecipeWanted" then
        local at = self.core.platform:serverTime()
        local row, owner, copy = addon.RecipeDemand.wish(self.core.recipes, notice.entity, at)
        if row then
            self.recipeExchange:open(copy.item, owner, row)
        end
    elseif page == "competitions" then
        if notice.key == "noticeCompetitionResult" then
            self.competitions:show("history")
        else
            self.competitions:open(notice.entity)
        end
    elseif page == "tournaments" then
        local record = self.core.competitions.tournaments:get(notice.entity)
        if record then
            self.tournaments:select(record)
        end
    elseif page == "announcements" then
        local at = self.core.platform:serverTime()
        local row = at and self.core.announcements:get(notice.entity, at)
        if row then
            self.announcements:select(row)
        end
    end
end

function UI:openComparison(guid)
    self.page = "upgrades"
    self:refresh()
    if self.page == "upgrades" then
        local member = guid and self.core.roster and self.core.roster.members[guid]
        local recipient = member and guid ~= self.core.character and { guid = guid, member = member.target }
            or nil
        self.upgrades:compare("", nil, recipient)
    end
end

function UI:openUpgrade(row)
    self.page = "upgrades"
    self:refresh()
    if self.page == "upgrades" then
        self.upgrades:compare(tostring(row.item), row)
    end
end

function UI:show()
    if self.core.release.blocked then
        return
    end
    if not self.frame then
        self:build()
    end
    self.frame:Show()
    if self.dashboard then
        self.dashboard.order = nil
    end
    self:refresh()
end

function UI:releaseNotices()
    local core = self.core
    local release = core.release
    if not core:ready() then
        return
    end
    local latest = release.latest
    if latest and latest.code > release.current.code and self.reportedRelease ~= latest.text then
        self.reportedRelease = latest.text
        printLine(L.releaseUpdate:format(latest.text, release.current.text))
    end
    if not self.checkedReleaseNotes and release.mode == "P" and not core.platform:inCombat() then
        self.checkedReleaseNotes = true
        local settings = core.settings
        local previous = addon.Release.parse(settings.lastOperationalVersion)
        if not previous or previous.code < release.current.code then
            settings.lastOperationalVersion = release.current.text
            if settings.hideReleaseNotes ~= true then
                self.releaseNotes = release:notesSince(previous and previous.text)
                if self.releaseNotes then
                    self.page = "options"
                    self:show()
                end
            end
        end
    end
end

function UI:suspendRelease(required)
    for _, frame in pairs({
        self.frame,
        self.minimap,
        self.mailOrder,
        self.toast,
        addon.DebugLog and addon.DebugLog.window,
    }) do
        frame:Hide()
    end
    printLine(L.releaseBlocked:format(self.core.release.current.text, required))
end

function UI:toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:show()
    end
end

local toastSizes = {
    groups = { 390, 66 },
    popup = { 350, 52 },
    toast = { 310, 46 },
}

function UI:notify(key, subject, points, entry)
    local core, Notice = self.core, addon.Notifications
    local category = Notice.category(key)
    local guild = core.identity and core.identity.key
    if category ~= "technical" and not core:verified() then
        return
    end
    local presentation = Notice.presentation(core.settings, key)
    if presentation ~= "popup" and presentation ~= "toast" then
        return
    end
    local tier = Notice.tier(key)
    if
        core.platform:inCombat()
        or (
            self.toast
            and self.toast:IsShown()
            and (
                self.toastPinned
                or points
                or category == "groups"
                or category == "quests"
                or (self.toastTier == "high" and tier ~= "high")
            )
        )
    then
        local pending = self.pendingNotices or {}
        self.pendingNotices = pending
        if #pending >= 5 then
            table.remove(pending, 1)
        end
        pending[#pending + 1] =
            { key = key, subject = subject, guild = guild, points = points, entry = entry }
        return
    end
    if not self.toast then
        local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        frame:SetFrameStrata("DIALOG")
        frame:SetSize(350, 52)
        backdrop(frame)
        local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        body:SetPoint("TOPLEFT", 12, -10)
        body:SetPoint("BOTTOMRIGHT", -39, 10)
        local close = Theme.iconButton(frame, "close", L.noticeClose, 24, function()
            frame:Hide()
            self.toastMarker, self.toastPinned, self.toastTier = nil, nil, nil
            self:combatEnded()
        end)
        close:SetPoint("TOPRIGHT", -6, -6)
        self.toast, self.toastBody, self.toastClose = frame, body, close
    end
    local size = toastSizes[(category == "groups" or category == "quests") and "groups" or presentation]
    if points and presentation == "popup" then
        size = toastSizes.toast
    end
    self.toast:SetSize(size[1], size[2])
    if self.toast.SetBackdropBorderColor then
        local border = presentation == "popup" and colors.gold or colors.edge
        self.toast:SetBackdropBorderColor(unpack(border))
    end
    local prefs = core.settings and Notice.preferences(core.settings) or {}
    local anchor = prefs.bottom and "BOTTOM" or "TOP"
    if self.toast.ClearAllPoints then
        self.toast:ClearAllPoints()
    end
    self.toast:SetPoint(anchor, UIParent, anchor, 0, prefs.bottom and 170 or -132)
    if prefs.sound and core.platform.api and core.platform.api.SOUNDKIT then
        core.platform:read(
            core.platform.api.PlaySound,
            core.platform.api.SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
        )
    end
    local marker = {}
    self.toastMarker, self.toastCategory, self.toastGuild, self.toastTier = marker, category, guild, tier
    self.toastPinned = Notice.persistent[key] == true and prefs.eventPersistent ~= false
    self.toastBody:SetText(Notice.text(key, subject, points))
    self.toast:Show()
    if not self.toastPinned then
        C_Timer.After(Notice.duration(core.settings), function()
            if self.toastMarker == marker then
                self.toast:Hide()
                self.toastTier = nil
                self:combatEnded()
            end
        end)
    end
end

function UI:combatEnded()
    local core = self.core
    if core.platform:inCombat() or (self.toast and self.toast:IsShown()) then
        return
    end
    local pending = self.pendingNotices
    local Notice = addon.Notifications
    while pending and #pending > 0 do
        local notice = table.remove(pending, 1)
        local category = Notice.category(notice.key)
        local guild = core.identity and core.identity.key
        local presentation = Notice.presentation(core.settings, notice.key)
        local entry = notice.entry
        -- Skip popups read meanwhile in the center or made obsolete.
        if
            (category == "technical" or notice.guild == guild and core:verified())
            and (presentation == "popup" or presentation == "toast")
            and (not entry or not entry.read and Notice.visible(core, entry))
        then
            self:notify(notice.key, notice.subject, notice.points, entry)
            return
        end
    end
end
