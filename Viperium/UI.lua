local _, addon = ...
local L = addon.L
local commands = L.commands
local MEMBERS_PER_PAGE = 10
local UI = {}
UI.__index = UI
addon.UI = UI

local function button(parent, label, width, onClick)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 24)
    control:SetText(label)
    control:SetScript("OnClick", onClick)
    return control
end

local function backdrop(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.078, 0.106, 0.094, 0.98)
    frame:SetBackdropBorderColor(0.76, 0.64, 0.42, 0.9)
end

local function printLine(message)
    print(L.title .. " — " .. message)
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
    local self = setmetatable({ core = core, page = "overview" }, UI)
    core.toast = function(key)
        self:notify(key)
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

    local navigation = { "overview", "members", "notifications", "diagnostics", "administration" }
    self.tabs = {}
    for index, page in ipairs(navigation) do
        local tab = button(frame, L[page], 148, function()
            self.page = page
            self:refresh()
        end)
        tab:SetPoint("TOPLEFT", 16, -62 - 32 * index)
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
    self:buildMembers(frame, heading)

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
        elseif self.page == "administration" then
            status = self.core:defaultRanks()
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

local function display(text)
    return (text:gsub("|", "||"))
end

function UI:buildMembers(frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 20)
    pane:Hide()
    self.membersPane, self.membersPage = pane, 1

    local summary = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    summary:SetPoint("TOPLEFT")
    self.membersSummary = summary

    local columns = {
        { offset = 0, width = 185, heading = L.memberName },
        { offset = 196, width = 115, heading = L.memberRank },
        { offset = 323, width = 132, heading = L.memberPresence },
    }
    self.membersRows = {}
    for row = 0, MEMBERS_PER_PAGE do
        local cells = {}
        self.membersRows[row] = cells
        for index, column in ipairs(columns) do
            local cell =
                pane:CreateFontString(nil, "OVERLAY", row == 0 and "GameFontNormal" or "GameFontHighlight")
            cell:SetPoint("TOPLEFT", column.offset, -25 - row * 21)
            cell:SetWidth(column.width)
            cell:SetWordWrap(false)
            cell:SetJustifyH("LEFT")
            if row == 0 then
                cell:SetText(column.heading)
            end
            cells[index] = cell
        end
    end

    self.membersPrevious = button(pane, L.membersPrevious, 94, function()
        self.membersPage = self.membersPage - 1
        self:refresh()
    end)
    self.membersPrevious:SetPoint("BOTTOMLEFT")
    self.membersNext = button(pane, L.membersNext, 94, function()
        self.membersPage = self.membersPage + 1
        self:refresh()
    end)
    self.membersNext:SetPoint("BOTTOMLEFT", 174, 0)
    self.membersPageText = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.membersPageText:SetPoint("CENTER", self.membersPrevious, "RIGHT", 40, 0)
end

local function memberStatus(member)
    local age = member.lastOnline
    if not age then
        return L[member.presence]
    end
    if age.unit == "recent" then
        return L.memberOfflineRecent
    end
    return L.memberOfflineAge[age.unit][age.value == 1 and 1 or 2]:format(age.value)
end

function UI:refreshMembers(members, full)
    local count = members and #members or 0
    local pages = math.max(1, math.ceil(count / MEMBERS_PER_PAGE))
    if members then
        self.membersPage = math.max(1, math.min(self.membersPage, pages))
    end
    local summary
    if not members then
        summary = L.membersPending
    elseif count == 0 then
        summary = L.membersEmpty
    else
        summary = (full and L.membersFull or L.membersLimited):format(count)
    end
    self.membersSummary:SetText(summary)
    local start = (self.membersPage - 1) * MEMBERS_PER_PAGE
    for index, cells in ipairs(self.membersRows) do
        local member = members and members[start + index]
        cells[1]:SetText(member and display(member.target) or "")
        cells[2]:SetText(
            member and (member.rankLabel and display(member.rankLabel) or L.memberRankUnknown) or ""
        )
        cells[3]:SetText(member and memberStatus(member) or "")
    end
    self.membersPrevious:SetShown(pages > 1)
    self.membersNext:SetShown(pages > 1)
    self.membersPageText:SetShown(pages > 1)
    self.membersPrevious:SetEnabled(self.membersPage > 1)
    self.membersNext:SetEnabled(self.membersPage < pages)
    self.membersPageText:SetText(L.membersPage:format(self.membersPage, pages))
end

function UI:adminLines(authority)
    local core = self.core
    local master = core.master
    local lines = {}
    if authority == "master" then
        local mapping = addon.Permissions.rankMapping(core.roster, master)
        lines = {
            master and L.rankMappingSaved or mapping and L.rankMappingAutomatic or L.rankMappingUnavailable,
            L.mapCommand,
            L.delegateCommand,
        }
        local native, byKey = {}, {}
        for order = 2, 32 do
            local rank = core.roster.ranks[order]
            if rank then
                local label = display(rank.label)
                native[#native + 1] = ("%d %s"):format(order, label)
                byKey[rank.key] = label
            end
        end
        lines[#lines + 1] = L.nativeRanks:format(#native > 0 and table.concat(native, ", ") or L.none)
        for role = 2, 6 do
            local key = mapping and mapping[role - 1]
            lines[#lines + 1] = L.mapLine:format(role, L.rankNames[role], key and byKey[key] or L.none)
        end
        local member = master and master.delegate and core.roster.members[master.delegate]
        local active = member and addon.Permissions.canManage(core.roster, master, member.guid) == "deputy"
        lines[#lines + 1] =
            L.delegateStatus:format(active and member.target and display(member.target) or L.none)
    end
    lines[#lines + 1] = L.capCommand
    local caps = core.deputy and core.deputy.caps or master and master.caps or addon.Permissions.defaultCaps
    for i, definition in ipairs(addon.Permissions.capabilities) do
        local level = tonumber(caps:sub(i, i))
        lines[#lines + 1] = L.capLine:format(
            L[definition.label],
            L.capabilityCodes[definition.key],
            L.rankNames[level] or L.off
        )
    end
    return lines
end

function UI:refresh()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    local core = self.core
    local authority = core:manage()
    local identity, previous = core.identity, self.adminIdentity
    local sameIdentity = identity
        and previous
        and identity.key == previous.key
        and identity.guid == previous.guid
    if not sameIdentity then
        self.adminDetails = nil
    end
    -- Retain the last verified display during refreshes. The core still
    -- requires fresh authority for edits.
    local awaitingRoster = not authority
        and core.state == "authorized"
        and not core.roster
        and sameIdentity
        and core.platform:matches(identity)
    if authority then
        self.adminIdentity = identity
    elseif not awaitingRoster then
        self.adminIdentity, self.adminDetails = nil, nil
    end
    self.tabs.administration:SetShown(self.adminIdentity ~= nil)
    local memberAccess = core.state == "authorized"
    self.tabs.members:SetShown(memberAccess)
    if
        (self.page == "administration" and not self.adminIdentity)
        or (self.page == "members" and not memberAccess)
    then
        self.page = "overview"
    end
    for page, tab in pairs(self.tabs) do
        tab:SetEnabled(page ~= self.page and (page ~= "administration" or authority ~= nil))
    end
    self.heading:SetText(L[self.page])
    local lines, label
    local showMembers = self.page == "members"
    self.membersPane:SetShown(showMembers)
    self.body:SetShown(not showMembers)
    if showMembers then
        self:refreshMembers(core:visibleMembers())
        lines = {}
    elseif self.page == "diagnostics" then
        lines = core:report()
    elseif self.page == "administration" then
        if authority then
            lines = self:adminLines(authority)
            local automatic = core.roster.automaticRanks
            if
                authority == "master"
                and automatic
                and core.master
                and table.concat(core.master.ranks, ",") ~= table.concat(automatic, ",")
            then
                label = L.defaultRanks
            end
            self.adminDetails = { lines = lines, label = label }
        elseif self.adminDetails then
            lines, label = self.adminDetails.lines, self.adminDetails.label
        else
            lines = {}
        end
    elseif self.page == "notifications" then
        lines = {}
        local items = addon.Notifications.list(core.settings, core.character, core.platform:serverTime())
        for i = #items, math.max(1, #items - 8), -1 do
            lines[#lines + 1] = L[items[i].key]
        end
        if #lines == 0 then
            lines[1] = L.noNotifications
        end
        if core.settings then
            label = L.notificationMode:format(L[addon.Notifications.mode(core.settings)])
        end
    else
        lines = { L.status:format(L[core.reason]) }
        local role = core:role()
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
    if label then
        self.action:SetText(label)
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

function UI:notify(key)
    if self.core.platform:inCombat() then
        self.pendingToast = key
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
    self.toastMarker = marker
    self.toastBody:SetText(L[key])
    self.toast:Show()
    C_Timer.After(5, function()
        if self.toastMarker == marker then
            self.toast:Hide()
        end
    end)
end

function UI:combatEnded()
    local key = self.pendingToast
    self.pendingToast = nil
    if key and addon.Notifications.mode(self.core.settings) == "popup" then
        self:notify(key)
    end
end

function UI:command(input)
    local command, args = addon.trim(input):match("^(%S+)%s*(.*)$")
    command = command and addon.asciiLower(command)
    local core, status = self.core
    if not command then
        self:toggle()
    elseif command == commands.diagnostics then
        self.page = "diagnostics"
        self:show()
        for _, line in ipairs(core:report()) do
            printLine(line)
        end
    elseif command == commands.hash then
        local digest = core:hash()
        printLine(digest and L.hashOutput:format(digest) or L.hashHelp)
    elseif command == commands.authorize then
        status = core:setHash(args)
    elseif command == commands.discover then
        status = core:discover()
    elseif command == commands.mapRank then
        local role, order = args:match("^(%d+)%s+(%d+)$")
        status = core:mapRank(tonumber(role), tonumber(order))
    elseif command == commands.delegate then
        status = core:delegate(args)
    elseif command == commands.capability then
        local token, level = args:match("^([a-z]+)%s+(%d+)$")
        status = "policyInvalid"
        for key, localized in pairs(L.capabilityCodes) do
            if localized == token then
                status = core:changeCapability(key, tonumber(level))
                break
            end
        end
    else
        status = "help"
    end
    if status then
        printLine(L[status])
    end
    self:refresh()
end
