local _, addon = ...
local L = addon.L
local button, printLine = addon.Widgets.button, addon.Widgets.printLine
local UI = {}
UI.__index = UI
addon.UI = UI

local function backdrop(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.078, 0.106, 0.094, 0.98)
    frame:SetBackdropBorderColor(0.76, 0.64, 0.42, 0.9)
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
    core.toast = function(key, subject)
        self:notify(key, subject)
    end
    return self
end

function UI:attachMinimap()
    if self.minimap or not Minimap then
        return
    end
    local control = button(Minimap, L.title:sub(1, 1), 28, function()
        self:toggle()
    end)
    control:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 4, -1)
    control:SetFrameStrata("MEDIUM")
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
    frame:SetSize(dimension("width", 680, 1100, 740), dimension("height", 440, 760, 480))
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
    local fill = titleBar:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.196, 0.412, 0.306, 1)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:saveBounds()
    end)
    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", 18, 0)
    title:SetText(L.title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("RIGHT", titleBar, "RIGHT", -10, 0)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    local navigation = {
        "overview",
        "members",
        "crafting",
        "upgrades",
        "recipeExchange",
        "calendar",
        "groups",
        "competitions",
        "notifications",
        "diagnostics",
        "administration",
    }
    self.tabs = {}
    for index, page in ipairs(navigation) do
        local tab = button(frame, L[page], 148, function()
            self.page = page
            self:refresh()
        end)
        tab:SetPoint("TOPLEFT", 16, -62 - 30 * index)
        self.tabs[page] = tab
    end

    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 190, -70)
    self.heading = heading
    local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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

    self.upgradeShortcut = button(frame, L.upgrades, 122, function()
        self:openComparison()
    end)
    self.upgradeShortcut:SetPoint("BOTTOMRIGHT", -27, 20)

    local action = button(frame, L.discover, 234, function()
        local status
        if self.page == "notifications" then
            local settings = self.core.settings
            local current = addon.Notifications.mode(settings)
            settings.noticeMode = ({ popup = "center", center = "off", off = "popup" })[current]
            if settings.noticeMode ~= "popup" then
                self.pendingToast = nil
                if self.toast then
                    self.toast:Hide()
                end
            end
        elseif self.page == "diagnostics" and addon.LiveChecks then
            status = addon.LiveChecks.open(self.core)
        elseif self.page == "administration" then
            status = self.core.policy:defaultRanks()
        else
            status = self.core:discover()
        end
        if status then
            printLine(L[status])
        end
        self:refresh()
    end)
    action:SetPoint("BOTTOMLEFT", 190, 20)
    self.action = action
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
    if self.toast and self.toastCalendar and self.toast:IsShown() and not core:verified() then
        self.toast:Hide()
    end
    if not self.frame or not self.frame:IsShown() then
        return
    end
    local adminVisible, authority = self.admin:refreshAccess()
    self.tabs.administration:SetShown(adminVisible)
    local memberAccess = core.state == "authorized"
    if not memberAccess then
        self.members:clearSelection()
    end
    self.tabs.members:SetShown(memberAccess)
    self.tabs.crafting:SetShown(memberAccess)
    self.tabs.upgrades:SetShown(memberAccess)
    self.tabs.recipeExchange:SetShown(memberAccess)
    self.tabs.calendar:SetShown(memberAccess)
    self.tabs.groups:SetShown(memberAccess)
    self.tabs.competitions:SetShown(memberAccess)
    local memberPage = self.page == "members"
        or self.page == "crafting"
        or self.page == "upgrades"
        or self.page == "recipeExchange"
        or self.page == "calendar"
        or self.page == "groups"
        or self.page == "competitions"
    if (self.page == "administration" and not adminVisible) or (memberPage and not memberAccess) then
        self.page = "overview"
    end
    for page, tab in pairs(self.tabs) do
        tab:SetEnabled(page ~= self.page and (page ~= "administration" or authority ~= nil))
    end
    local lines, label
    local showMembers = self.page == "members"
    if not showMembers then
        self.heading:SetText(L[self.page])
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
    self.body:SetShown(
        not showCompetitions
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
    elseif self.page == "diagnostics" then
        lines = core:report()
        if addon.LiveChecks then
            local report = _G.ViperiumTestReport
            label = report and L.liveChecksExport or L.liveChecksStart
            if report then
                lines[#lines + 1] = addon.LiveChecks.networkStatus(report, core, core.platform:serverTime())
            end
        end
    elseif self.page == "administration" then
        lines, label = self.admin:content(authority)
    elseif self.page == "notifications" then
        lines = {}
        local items = addon.Notifications.list(core.settings, core.character, core.platform:serverTime())
        local verified = core:verified()
        for i = #items, 1, -1 do
            if verified or not addon.Notifications.isCalendar(items[i].key) then
                lines[#lines + 1] = addon.Notifications.text(items[i].key, items[i].subject)
                if #lines == 9 then
                    break
                end
            end
        end
        if #lines == 0 then
            lines[1] = L.noNotifications
        end
        if core.settings then
            label = L.notificationMode:format(L[addon.Notifications.mode(core.settings)])
        end
    else
        lines = { L.status:format(L[core.reason]) }
        local role = core.policy:role()
        if role then
            lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
        end
        if core.reason == "needsHash" then
            lines[#lines + 1] = L.configHelp
        elseif core:ready() and core.sync then
            lines[#lines + 1] = L.reportPeers:format(core.sync.peerCount)
            if core.sync.peerCount == 0 then
                lines[#lines + 1] = L.noPeers
            end
            local orders = core.crafting:availableCount()
            if orders > 0 then
                lines[#lines + 1] = L.craftAvailable:format(orders)
            end
            label = L.discover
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
    self.upgradeShortcut:SetShown(self.page == "overview" and core:ready())
    if label then
        self.action:SetText(label)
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
    if not self.frame then
        self:build()
    end
    self.frame:Show()
    self:refresh()
end

function UI:toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:show()
    end
end

function UI:notify(key, subject)
    local calendar = addon.Notifications.isCalendar(key)
    if calendar and not self.core:verified() then
        return
    end
    if self.core.platform:inCombat() then
        self.pendingToast = { key = key, subject = subject }
        return
    end
    if not self.toast then
        local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        frame:SetFrameStrata("DIALOG")
        frame:SetSize(350, 52)
        frame:SetPoint("TOP", UIParent, "TOP", 0, -132)
        backdrop(frame)
        local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        body:SetPoint("TOPLEFT", 12, -10)
        body:SetPoint("BOTTOMRIGHT", -12, 10)
        self.toast, self.toastBody = frame, body
    end
    local marker = {}
    self.toastMarker, self.toastCalendar = marker, calendar
    self.toastBody:SetText(addon.Notifications.text(key, subject))
    self.toast:Show()
    C_Timer.After(5, function()
        if self.toastMarker == marker then
            self.toast:Hide()
        end
    end)
end

function UI:combatEnded()
    local notice = self.pendingToast
    self.pendingToast = nil
    if notice and addon.Notifications.mode(self.core.settings) == "popup" then
        self:notify(notice.key, notice.subject)
    end
end
