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
        pages = { "notifications", "publicCopies", "diagnostics", "administration", "options" },
    },
}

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
    local step = math.min(23, math.floor((self.frame:GetHeight() - 132) / 15))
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
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    self.frame = frame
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
    local title = Theme.label(titleBar, "GameFontNormalLarge", colors.gold)
    title:SetPoint("LEFT", emblem, "RIGHT", 10, 0)
    title:SetText(L.title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("RIGHT", titleBar, "RIGHT", -10, 0)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    local content = Theme.rectangle(frame, colors.content)
    content:SetPoint("TOPLEFT", 174, -54)
    content:SetPoint("BOTTOMRIGHT", -1, 1)
    self:buildNavigation(frame)

    local heading = Theme.label(frame, "GameFontNormalLarge", colors.gold)
    heading:SetPoint("TOPLEFT", 190, -70)
    self.heading = heading
    local body = Theme.label(frame, "GameFontHighlight")
    body:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 56)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetSpacing(3)
    self.body = body
    self.members = addon.MembersView.new(self.core, frame, heading, function(guid)
        self.page = "crafting"
        self:refresh()
        if self.page == "crafting" then
            self.crafting:forMember(guid)
        end
    end, function(guid)
        self:openComparison(guid)
    end)

    local action = Theme.button(frame, L.liveChecksStart, 234, 24, function()
        local status
        if self.page == "diagnostics" and addon.LiveChecks then
            status = addon.LiveChecks.open(self.core)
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
    if self.page == "options" and not self.releaseView then
        self.releaseView = addon.ReleaseView.new(core, self.frame, self.heading)
    end
    if self.releaseView then
        self.releaseView.panel:SetShown(self.page == "options")
    end
    local lines, label
    local showMembers = self.page == "members"
    if not showMembers then
        Theme.setText(self.heading, L[self.page])
    end
    self.members:setShown(showMembers)
    local showCrafting = self.page == "crafting"
    if showCrafting and not self.crafting then
        self.crafting = addon.CraftingView.new(core, self.frame, self.heading, function(row)
            self:openUpgrade(row)
        end)
    end
    if self.crafting then
        self.crafting.pane:SetShown(showCrafting)
    end
    local showUpgrades = self.page == "upgrades"
    if showUpgrades and not self.upgrades then
        self.upgrades = addon.UpgradeView.new(core, self.frame, self.heading, function(row)
            self.page = "crafting"
            self:refresh()
            self.crafting:openForm(row, true)
        end)
    end
    if self.upgrades then
        self.upgrades.pane:SetShown(showUpgrades)
    end
    local showRecipes = self.page == "recipeExchange"
    if showRecipes and not self.recipes then
        self.recipes = addon.RecipeExchangeView.new(core, self.frame, self.heading)
    end
    if self.recipes then
        self.recipes.pane:SetShown(showRecipes)
    end
    local showCalendar = self.page == "calendar"
    if showCalendar and not self.calendar then
        self.calendar = addon.CalendarView.new(core, self.frame, self.heading, function(key)
            self.page = "competitions"
            self:refresh()
            if self.page == "competitions" then
                self.competitions:open(key)
            end
        end)
    end
    if self.calendar then
        self.calendar.pane:SetShown(showCalendar)
    end
    local showGroups = self.page == "groups"
    if showGroups and not self.groups then
        self.groups = addon.GroupsView.new(core, self.frame, self.heading)
    end
    if self.groups then
        self.groups.pane:SetShown(showGroups)
    end
    local showCompetitions = self.page == "competitions"
    if showCompetitions and not self.competitions then
        self.competitions = addon.CompetitionView.new(core, self.frame, self.heading)
    end
    if self.competitions then
        self.competitions.pane:SetShown(showCompetitions)
    end
    local showTournaments = self.page == "tournaments"
    if showTournaments and not self.tournaments then
        self.tournaments = addon.TournamentView.new(core, self.frame, self.heading)
    end
    if self.tournaments then
        self.tournaments.pane:SetShown(showTournaments)
    end
    local showDashboard = self.page == "overview" and core:ready()
    local showInbox = self.page == "notifications"
    local showAnnouncements = self.page == "announcements"
    local showRelay = self.page == "publicCopies"
    if showDashboard and not self.dashboard then
        self.dashboard = addon.Dashboard.new(core, self.frame, self.heading, function(page, card)
            self:navigate(page, card)
        end)
    end
    if self.dashboard then
        self.dashboard.pane:SetShown(showDashboard)
        if showDashboard then
            self.dashboard:refresh()
        else
            self.dashboard.order = nil
        end
    end
    if showInbox and not self.inbox then
        self.inbox = addon.InboxView.new(core, self.frame, self.heading, function(notice)
            self:openNotice(notice)
        end)
    end
    if self.inbox then
        self.inbox.pane:SetShown(showInbox)
    end
    if showAnnouncements and not self.announcements then
        self.announcements = addon.AnnouncementsView.new(core, self.frame, self.heading)
    end
    if self.announcements then
        self.announcements.pane:SetShown(showAnnouncements)
    end
    if showRelay and not self.publicCopies then
        self.publicCopies = addon.PublicRelayView.new(core, self.frame, self.heading)
    end
    if self.publicCopies then
        self.publicCopies.pane:SetShown(showRelay)
    end
    self.body:SetShown(
        not showRelay
            and not showDashboard
            and not showInbox
            and not showAnnouncements
            and not showCompetitions
            and not showTournaments
            and not showGroups
            and (
                not showMembers
                and not showCrafting
                and not showUpgrades
                and not showRecipes
                and not showCalendar
            )
    )
    if showMembers then
        self.members:refresh()
        lines = {}
    elseif showCrafting then
        self.crafting:refresh()
        lines = {}
    elseif showUpgrades then
        self.upgrades:refresh()
        lines = {}
    elseif showRecipes then
        self.recipes:refresh()
        lines = {}
    elseif showCalendar then
        self.calendar:refresh()
        lines = {}
    elseif showGroups then
        self.groups:refresh()
        lines = {}
    elseif showCompetitions then
        self.competitions:refresh()
        lines = {}
    elseif showTournaments then
        self.tournaments:refresh()
        lines = {}
    elseif self.page == "options" then
        self.releaseView:refresh(self.releaseNotes)
        lines = {}
    elseif self.page == "diagnostics" then
        lines = core:report()
        local role = core.policy:role()
        if role then
            lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
        end
        if addon.LiveChecks then
            local report = _G.ViperiumTestReport
            label = report and L.liveChecksExport or L.liveChecksStart
            if report then
                lines[#lines + 1] = addon.LiveChecks.status(report, core, core.platform:serverTime())
            end
        end
    elseif self.page == "administration" then
        lines, label = self.admin:content(authority)
    elseif showRelay then
        self.publicCopies:refresh()
        lines = {}
    elseif showAnnouncements then
        self.announcements:refresh()
        lines = {}
    elseif showInbox then
        self.inbox:refresh()
        lines = {}
    elseif showDashboard then
        lines = {}
    else
        lines = { L.status:format(L[core.reason]) }
        local role = core.policy:role()
        if role then
            lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
        end
        if core.reason == "needsHash" then
            lines[#lines + 1] = L.configHelp
        end
    end
    local content = table.concat(lines, "\n")
    if self.body:GetText() ~= content then
        self.body:SetText(content)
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

function UI:navigate(page, card)
    self.page = page
    self:refresh()
    if page == "groups" and self.page == page then
        self.core.groups:touch()
    end
    if not card or self.page ~= page then
        return
    end
    if page == "crafting" then
        self.crafting.filter = card == "orders" and 3 or card == "personal" and 4 or 5
        self.crafting:show("board")
    elseif page == "groups" then
        self.groups.kind = card == "help" and "help" or nil
        self.groups:open()
    elseif page == "upgrades" then
        self.upgrades:load("offers")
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
    elseif page == "competitions" then
        if notice.key == "noticeCompetitionResult" then
            self.competitions:show("history")
        else
            self.competitions:open(notice.entity)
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

function UI:notify(key, subject, points)
    local core, Notice = self.core, addon.Notifications
    local category = Notice.category(key)
    local guild = core.identity and core.identity.key
    if category ~= "technical" and not core:verified() then
        return
    end
    if Notice.categoryMode(core.settings, category) ~= "popup" then
        return
    end
    if
        core.platform:inCombat() or ((points or category == "groups") and self.toast and self.toast:IsShown())
    then
        local pending = self.pendingNotices or {}
        self.pendingNotices = pending
        if #pending >= 5 then
            table.remove(pending, 1)
        end
        pending[#pending + 1] = { key = key, subject = subject, guild = guild, points = points }
        return
    end
    if not self.toast then
        local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        frame:SetFrameStrata("DIALOG")
        frame:SetSize(350, 52)
        backdrop(frame)
        local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        body:SetPoint("TOPLEFT", 12, -10)
        body:SetPoint("BOTTOMRIGHT", -12, 10)
        self.toast, self.toastBody = frame, body
    end
    local medium = category == "groups"
        or category == "competitions"
        or points
        or key == "noticeCompatibleOrder"
    if category == "groups" then
        self.toast:SetSize(390, 66)
    else
        self.toast:SetSize(medium and 310 or 350, medium and 46 or 52)
    end
    local prefs = core.settings and Notice.preferences(core.settings) or {}
    local anchor = prefs.bottom and "BOTTOM" or "TOP"
    if self.toast.ClearAllPoints then
        self.toast:ClearAllPoints()
    end
    self.toast:SetPoint(anchor, UIParent, anchor, 0, prefs.bottom and 170 or -132)
    if prefs.sound and core.platform.api.SOUNDKIT then
        core.platform:read(
            core.platform.api.PlaySound,
            core.platform.api.SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
        )
    end
    local marker = {}
    self.toastMarker, self.toastCategory, self.toastGuild = marker, category, guild
    self.toastBody:SetText(Notice.text(key, subject, points))
    self.toast:Show()
    local duration = prefs.duration == 3 and 3 or prefs.duration == 8 and 8 or 5
    C_Timer.After(duration, function()
        if self.toastMarker == marker then
            self.toast:Hide()
            self:combatEnded()
        end
    end)
end

function UI:combatEnded()
    if self.core.platform:inCombat() or (self.toast and self.toast:IsShown()) then
        return
    end
    local pending = self.pendingNotices
    while pending and #pending > 0 do
        local notice = table.remove(pending, 1)
        local category = addon.Notifications.category(notice.key)
        local guild = self.core.identity and self.core.identity.key
        if
            (category == "technical" or notice.guild == guild and self.core:verified())
            and addon.Notifications.categoryMode(self.core.settings, category) == "popup"
        then
            self:notify(notice.key, notice.subject, notice.points)
            return
        end
    end
end
