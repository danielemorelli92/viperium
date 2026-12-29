local _, addon = ...
-- The main window: its frame and what surrounds the pages, its size and its
-- place on the screen.
local L = addon.L
local button = addon.Widgets.button
local printLine = addon.Widgets.printLine
local Theme = addon.Theme
local colors = addon.Theme.colors
local UI = addon.UI

-- Larger window minimums for pages that need them (content size plus the
-- shell around it).
local pageMinimums = { rewardRecipeMaterials = { 884, 622 } }

function UI:applyWindowBounds(useCurrentSize)
    local frame = self.frame
    local sizes = Theme.sizes
    local minimum = pageMinimums[self.page] or sizes.minimumWindow
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    local parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or scale
    local function limit(size, maximum)
        return size and size > 1 and math.min(maximum, math.max(1, math.floor(size * parentScale / scale)))
            or maximum
    end
    local maximumWidth = limit(UIParent:GetWidth(), sizes.maximumWindow[1])
    local maximumHeight = limit(UIParent:GetHeight(), sizes.maximumWindow[2])
    local minimumWidth = math.min(minimum[1], maximumWidth)
    local minimumHeight = math.min(minimum[2], maximumHeight)
    frame:SetResizeBounds(minimumWidth, minimumHeight, maximumWidth, maximumHeight)
    local width = useCurrentSize and frame:GetWidth() or self.preferredWidth
    local height = useCurrentSize and frame:GetHeight() or self.preferredHeight
    width = math.max(minimumWidth, math.min(maximumWidth, width))
    height = math.max(minimumHeight, math.min(maximumHeight, height))
    if frame:GetWidth() ~= width or frame:GetHeight() ~= height then
        frame:SetSize(width, height)
    end
    self.windowPage = self.page
end

function UI:saveBounds()
    local settings = self.core.settings
    if settings then
        local x, y = self.frame:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            settings.window = {
                width = self.preferredWidth,
                height = self.preferredHeight,
                x = x - cx,
                y = y - cy,
                shell = 2,
            }
        end
    end
end

--- The player moves the window, or changes its size by the corner.
function UI:startDrag(sizing)
    local frame = self.frame
    if sizing then
        self.dragged = { width = frame:GetWidth(), height = frame:GetHeight() }
        frame:StartSizing("BOTTOMRIGHT")
    else
        self.dragged = {}
        frame:StartMoving()
    end
end

--- Ends it and saves where the window stands. The window can also close while
--- the button is held (Escape, a map button): without this it would come back
--- stuck to the pointer.
function UI:finishDrag()
    local frame, from = self.frame, self.dragged
    if not from then
        return
    end
    self.dragged = nil
    frame:StopMovingOrSizing()
    if from.width then
        local minimum = Theme.sizes.minimumWindow
        self:applyWindowBounds(true)
        if frame:GetWidth() ~= from.width then
            self.preferredWidth = math.max(minimum[1], frame:GetWidth())
        end
        if frame:GetHeight() ~= from.height then
            self.preferredHeight = math.max(minimum[2], frame:GetHeight())
        end
    end
    self:saveBounds()
end

-- The frame itself: its size, its place and what it does when it opens, closes
-- or finds another screen.
local function buildFrame(self)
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
    frame:HookScript("OnHide", function()
        if self.linkWindow then
            self.linkWindow.frame:Hide()
        end
        self:finishDrag()
        self:closeMenus()
        self:refreshGuidamiObjective(self.rewardRecipeMaterials)
    end)
    -- Every map button closes the window, or the map would open behind it.
    -- Guidami's own window stays.
    addon.WorldMap.beforeOpen = function()
        if frame:IsShown() then
            frame:Hide()
        end
    end
    frame:SetFrameStrata("DIALOG")
    Theme.solid(frame)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    local bounds = self.core.settings and self.core.settings.window
    local function dimension(key, minimum, maximum, default)
        local value = type(bounds) == "table" and bounds[key]
        return type(value) == "number" and value >= minimum and value <= maximum and value or default
    end
    -- Sizes saved without the restyled shell's marker (shell = 2) belong to
    -- the old layout: keep only the position.
    local sizes = Theme.sizes
    local current = type(bounds) == "table" and bounds.shell == 2
    local minimum, maximum = sizes.minimumWindow, sizes.maximumWindow
    self.preferredWidth = current and dimension("width", minimum[1], maximum[1], sizes.window[1])
        or sizes.window[1]
    self.preferredHeight = current and dimension("height", minimum[2], maximum[2], sizes.window[2])
        or sizes.window[2]
    self:applyWindowBounds()
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:SetScript("OnEvent", function()
        self:applyWindowBounds()
        Theme.refreshLines()
    end)
    -- The UI scale is often applied after the window is built: size the
    -- one-pixel edges again whenever the window opens.
    frame:HookScript("OnShow", Theme.refreshLines)
    frame:SetPoint(
        "CENTER",
        UIParent,
        "CENTER",
        dimension("x", -8192, 8192, 0),
        dimension("y", -8192, 8192, 0)
    )
    return frame
end

-- The stone with its scales, the gold frame and the four gems.
local function buildStone(frame)
    local sizes = Theme.sizes
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    frame:SetBackdropColor(unpack(colors.window))
    -- A faint viper-scale pattern over the stone, tiled at its own size.
    local scales = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    scales:SetPoint("TOPLEFT", sizes.frame, -sizes.frame)
    scales:SetPoint("BOTTOMRIGHT", -sizes.frame, sizes.frame)
    scales:SetTexture(addon.Art.addonFile("Scales"), "REPEAT", "REPEAT")
    frame:HookScript("OnSizeChanged", function(_, width, height)
        scales:SetTexCoord(0, (width or 256) / 256, 0, (height or 256) / 256)
    end)
    -- Gold frame: an outer light line, a dark seam and the 2px frame.
    Theme.outline(frame, colors.frameOuter, 1, 0, "BORDER")
    Theme.outline(frame, colors.frameShadow, 1, 1, "BORDER")
    Theme.outline(frame, colors.frame, 2, 2, "BORDER")

    -- Diamond ornaments on the four corners of the gold frame.
    local ornaments = CreateFrame("Frame", nil, frame)
    ornaments:SetAllPoints()
    if ornaments.SetFrameLevel and frame.GetFrameLevel then
        ornaments:SetFrameLevel((frame:GetFrameLevel() or 0) + 40)
    end
    for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local x = corner:find("LEFT") and 1 or -1
        local y = corner:find("TOP") and -1 or 1
        local shadow = Theme.icon(ornaments, "diamond", 24, colors.frameShadow)
        shadow:SetPoint("CENTER", frame, corner, x, y)
        local gem = Theme.icon(ornaments, "diamond", 20, colors.frameOuter)
        gem:SetPoint("CENTER", shadow, "CENTER")
        local core = Theme.icon(ornaments, "diamond", 10, colors.emerald)
        core:SetPoint("CENTER", shadow, "CENTER")
        if gem.SetDrawLayer then
            gem:SetDrawLayer("OVERLAY", 1)
            core:SetDrawLayer("OVERLAY", 2)
            shadow:SetDrawLayer("OVERLAY", 0)
        end
    end
end

-- Home footer: last sync on the left, the version on the right.
local function buildFooter(self, frame)
    local sizes = Theme.sizes
    local footerSync = Theme.text(frame, "meta", Theme.hex("#9FAD9C"))
    footerSync:SetPoint("BOTTOMLEFT", sizes.contentLeft, sizes.padBottom + 2)
    local footerVersion = Theme.text(frame, "meta", Theme.hex("#9FAD9C"))
    footerVersion:SetPoint("BOTTOMRIGHT", -sizes.padX, sizes.padBottom + 2)
    footerVersion:SetJustifyH("RIGHT")
    self.footerSync, self.footerVersion = footerSync, footerVersion
end

-- The plain text shown when no page is: the state of the access, and what
-- Diagnostica and Amministrazione write under their page.
local function buildSummary(self, frame)
    local summary = Theme.plate(frame)
    summary:SetPoint("TOPLEFT", self.contentAnchor, "BOTTOMLEFT", 0, -14)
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
        local extra = self.equipCheckButton and self.equipCheckButton:IsShown() and 34 or 0
        scrollBody:SetHeight(math.max(1, body:GetStringHeight() + 4 + extra))
    end
    self.arrangeSummary = arrange
    scroll:HookScript("OnSizeChanged", arrange)
end

-- The loading board covers everything under the bar and takes the clicks;
-- the menu leaves meanwhile.
local function buildLoading(self, frame)
    local sizes = Theme.sizes
    self.loading = addon.LoadingView.screen(frame, function()
        -- "Entra subito": the page now, with what is ready; the preload
        -- goes on in the background.
        self:leavePreloadScreen()
        self:refresh()
    end)
    local loadingPane = self.loading.pane
    loadingPane:SetPoint("TOPLEFT", frame, "TOPLEFT", sizes.frame, -(sizes.frame + sizes.bar))
    loadingPane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.frame, sizes.frame)
    loadingPane:SetFrameLevel(frame:GetFrameLevel() + 40)
    loadingPane:EnableMouse(true)
    Theme.rectangle(loadingPane, colors.window, "BACKGROUND"):SetAllPoints()
    local glow = loadingPane:CreateTexture(nil, "BORDER")
    glow:SetAllPoints()
    Theme.gradient(glow, Theme.hex("#0A0F0D", 0.6), Theme.hex("#2B5642", 0.35), "VERTICAL")
end

-- The buttons under Diagnostica and in the banner of Amministrazione.
local function buildActions(self, frame)
    local left = Theme.sizes.contentLeft
    local report = Theme.button(frame, L.diagnosticsCollect, 180, 36, function()
        if self.page == "diagnostics" and self:reportAvailable() then
            addon.DiagnosticsReport.show(self)
        end
    end)
    report:SetPoint("BOTTOMLEFT", left, 18)
    Theme.styleButton(report, "secondary")
    report.label:ClearAllPoints()
    report.label:SetPoint("TOPLEFT", 5, 0)
    report.label:SetPoint("BOTTOMRIGHT", -5, 0)
    report.label:SetJustifyH("CENTER")
    report:SetEnabled(false)
    report:Hide()
    self.equipCheckButton = report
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
    action:SetPoint("BOTTOMLEFT", left, 18)
    self.action = action
    local discovery = button(frame, L.discover, 152, function()
        printLine(L[self.core:discover()])
        self:refresh()
    end)
    discovery:SetPoint("BOTTOMLEFT", action, "BOTTOMRIGHT", 8, 0)
    discovery:SetHeight(34)
    Theme.styleButton(discovery, "secondary")
    self.discovery = discovery
    local adminStatus = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    adminStatus:SetPoint("BOTTOMRIGHT", -28, 27)
    adminStatus:SetText(L.adminCheckingRoster)
    self.adminStatus = adminStatus
end

-- The corner that changes the size of the window.
local function buildCorner(self, frame)
    local resize = CreateFrame("Button", nil, frame)
    self.resizeHandle = resize
    resize:SetSize(16, 16)
    resize:SetPoint("BOTTOMRIGHT", -5, 5)
    resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resize:RegisterForDrag("LeftButton")
    resize:SetScript("OnDragStart", function()
        self:startDrag(true)
    end)
    resize:SetScript("OnDragStop", function()
        self:finishDrag()
    end)
    Theme.hint(resize, L.resize)
end

function UI:build()
    local frame = buildFrame(self)
    buildStone(frame)
    buildFooter(self, frame)
    local anchor = CreateFrame("Frame", nil, frame)
    anchor:SetHeight(1)
    self.contentAnchor = anchor
    self:buildNavigation(frame)
    buildSummary(self, frame)
    buildLoading(self, frame)
    buildActions(self, frame)
    buildCorner(self, frame)
    self:applyRail()
end

--- The report of Diagnostica exists only in a debug build, for a member whose
--- guild was read.
function UI:reportAvailable()
    return addon.debugBuild == true
        and addon.DiagnosticsReport ~= nil
        and addon.LiveChecks ~= nil
        and addon.DebugLog ~= nil
        and type(addon.DebugLog.showReport) == "function"
        and not addon.releaseBlocked
        and self.core:ready() == true
end

-- Page actions: in the Amministrazione banner, or one row under the page
-- (Diagnostica), each button as wide as its caption.
function UI:layoutPageActions(view)
    if not self.headingMeta then
        return -- the shell is not built
    end
    local sizes = Theme.sizes
    local controls = { self.action, self.discovery, self.equipCheckButton }
    for _, control in ipairs(controls) do
        control:ClearAllPoints()
    end
    self.adminStatus:ClearAllPoints()
    local banner = self.page == "administration" and view and view.banner
    local shown = {}
    for _, control in ipairs(controls) do
        if control:IsShown() and not (banner and control == self.action) then
            shown[#shown + 1] = control
        else
            control:SetPoint("BOTTOMLEFT", sizes.contentLeft, 18)
        end
    end
    if banner then
        self.action:ClearAllPoints()
        self.action:SetHeight(30)
        self.action:SetWidth(math.ceil(Theme.textWidth(self.action.label, 8)) + 32)
        self.action:SetPoint("RIGHT", banner, "RIGHT", -10, 0)
        self.adminStatus:SetPoint("RIGHT", banner, "RIGHT", -14, 0)
        local reserve = self.action:IsShown() and self.action:GetWidth() + 24
            or self.adminStatus:IsShown() and Theme.textWidth(self.adminStatus, 7) + 28
            or 12
        view.bannerText:SetPoint("RIGHT", banner, "RIGHT", -reserve, 0)
        return
    end
    self.action:SetHeight(34)
    self.adminStatus:SetPoint("BOTTOMRIGHT", -28, 27)
    local available = (self.frame:GetWidth() or 0) - sizes.contentLeft - sizes.padX - 20
    local total = 8 * math.max(0, #shown - 1)
    for _, control in ipairs(shown) do
        total = total + math.ceil(Theme.textWidth(control.label, 8)) + 36
    end
    local pad = total > available and 20 or 36
    local x = sizes.contentLeft
    for _, control in ipairs(shown) do
        local width = math.ceil(Theme.textWidth(control.label, 8)) + pad
        control:SetWidth(width)
        control:SetPoint("BOTTOMLEFT", x, 18)
        x = x + width + 8
    end
end

-- Home date and footer, and the global component styles on the
-- controls shown since the last pass (at most once a second).
function UI:refreshChrome(view)
    if not self.headingMeta then
        return -- the shell is not built
    end
    local core = self.core
    local at = core.platform:serverTime()
    local home = self.page == "overview" and view ~= nil and view == self.dashboard
    local meta = ""
    if home and at then
        local Date = addon.CalendarDate
        local _, month, day, _, _, weekday = Date.parts(Date.toRome(at))
        meta = L.dashboardDate:format(L.dashboardWeekdays[weekday], day, L.calendarMonths[month]:lower())
    end
    Theme.setText(self.headingMeta, meta)
    local heardAt = home and core.sync and core.sync.heardAt
    local clock = core.platform:time()
    local synced = ""
    if type(heardAt) == "number" and type(clock) == "number" then
        local minutes = math.max(0, math.floor((clock - heardAt) / 60))
        synced = minutes < 1 and L.shellSyncedNow
            or minutes == 1 and L.shellSyncedMinute
            or minutes < 60 and L.shellSyncedMinutes:format(minutes)
            or minutes < 120 and L.shellSyncedHour
            or L.shellSyncedHours:format(math.floor(minutes / 60))
    end
    Theme.setText(self.footerSync, synced)
    self.footerSync:SetShown(home)
    local version = type(addon.version) == "string" and addon.version or nil
    Theme.setText(self.footerVersion, home and version and L.shellVersion:format(version) or "")
    self.footerVersion:SetShown(home)
    local now = at or 0
    if self.skinnedPage ~= self.page or now >= (self.skinnedAt or 0) then
        self.skinnedPage, self.skinnedAt = self.page, now + 1
        Theme.skinTree(self.frame)
    end
end
