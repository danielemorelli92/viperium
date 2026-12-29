local _, addon = ...
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, sizes, hex = Theme.colors, Theme.sizes, Theme.hex
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local View = {}
View.__index = View
addon.CalendarView = View

-- One color per event kind, as the mockup's legend; game events are sky.
View.kindColors = {
    dungeon = hex("#3FA373"),
    raid = hex("#D0533F"),
    pvp = hex("#9B7BE0"),
    progression = hex("#D9A441"),
    social = hex("#5AA9FF"),
    custom = hex("#9AA59C"),
    competition = hex("#E08A3F"),
}
local gameColor = hex("#5AA9FF")
local warning = hex("#E6A090")
local dimmed = hex("#9AA59C")
local roleColors = { T = colors.info, H = colors.success, D = hex("#D0533F") }
local statusChips = { C = "green", W = "gold", R = "gold", U = "gold", N = "red", I = "grey" }
local roleIndexes = { TANK = 1, HEALER = 2, DAMAGER = 3 }

local function display(text)
    return Widgets.display(text)
end

local function frame(parent)
    local child = CreateFrame("Frame", nil, parent)
    child:SetAllPoints()
    return child
end

local function bold(region, size)
    if region.SetFont then
        region:SetFont(Theme.fonts.body, size or 14, "")
    end
    return region
end

local function pages(page, length, size)
    local total = math.max(1, math.ceil(length / math.max(1, size)))
    return math.min(total, math.max(1, page)), total
end

local function kindOf(row)
    return row.competition and "competition" or row.record.current.kind
end

local function buildPips(parent)
    local pips = CreateFrame("Frame", nil, parent)
    pips:SetSize(250, 12)
    pips.groups = {}
    for _, role in ipairs(Event.roles) do
        local group = { label = Theme.text(pips, "label", colors.secondary), boxes = {} }
        group.label:SetText(L.calendarRoleShort[role])
        for box = 1, 6 do
            group.boxes[box] = Theme.swatch(pips, roleColors[role], 8, true)
        end
        pips.groups[role] = group
    end
    return pips
end

function View.new(core, parent, heading, openCompetition)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint(
        "BOTTOMRIGHT",
        parent,
        "BOTTOMRIGHT",
        -(sizes.padX + sizes.frame),
        sizes.padBottom + sizes.frame
    )
    local self = setmetatable({
        core = core,
        service = core.calendar,
        parent = parent,
        openCompetition = openCompetition,
        pane = pane,
        screen = "board",
        mode = "month",
        page = 1,
        sidePage = 1,
        memberPage = 1,
        roleIndex = 3,
        hiddenKinds = {},
    }, View)
    self:buildBoard()
    self.confirm = addon.PageParts.confirm(pane)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 0)
    self.status:SetPoint("BOTTOMRIGHT", 0, 0)
    self.status:SetWordWrap(false)
    pane:HookScript("OnSizeChanged", function()
        self.layoutKey = nil
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

addon.PageParts.lazy(View, { detail = "buildDetail", lineup = "buildLineup", form = "buildForm" })

function View:buildForm()
    self.form = addon.CalendarForm.new(self)
end

--- The pane size, with a fallback from the window before the first layout.
function View:size()
    local width, height = self.pane:GetWidth(), self.pane:GetHeight()
    if type(width) ~= "number" or width <= 0 then
        width = (self.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    if type(height) ~= "number" or height <= 0 then
        height = (self.parent:GetHeight() or sizes.window[2])
            - sizes.contentTop
            - sizes.padBottom
            - sizes.frame
            + sizes.gap
            - 10
    end
    return math.floor(width), math.floor(height)
end

-- Board ---------------------------------------------------------------------

function View:buildToolbar(board)
    self.todayButton = Theme.actionButton(board, "secondary", L.calendarToday, 64, function()
        self.focus, self.day, self.page, self.sidePage = nil, nil, 1, 1
        self:refresh()
    end, 32)
    self.previous = Theme.actionButton(board, "secondary", "‹", 34, function()
        self:move(-1)
    end, 32)
    self.next = Theme.actionButton(board, "secondary", "›", 34, function()
        self:move(1)
    end, 32)
    self.boardCaption = bold(Theme.text(board, "page", colors.goldBright), 18)
    self.boardCaption:SetWordWrap(false)
    local captions = {}
    self.modeOrder = { "month", "week", "list" }
    for index, mode in ipairs(self.modeOrder) do
        captions[index] = L.calendarModes[mode]
    end
    self.modes = Theme.choices(board, captions, function(index)
        self.mode, self.day, self.page, self.sidePage, self.message = self.modeOrder[index], nil, 1, 1, nil
        self:refresh()
    end, true)
    self.create = Theme.actionButton(board, "primary", L.calendarNew, 136, function()
        self:openForm()
    end, 32)
end

function View:buildLegend(board)
    self.legend = {}
    local function chip(key, caption, color, onClick)
        local control = Theme.button(board, caption, 80, 24, onClick)
        control.lip:Hide()
        control.edge:Hide()
        control.fill:SetColorTexture(0, 0, 0, 0.3)
        Theme.outline(control, colors.dividerStrong)
        control.swatch = Theme.swatch(control, color, 10, key == "game")
        if key == "game" then
            control.swatch.fill:SetColorTexture(gameColor[1], gameColor[2], gameColor[3], 0.35)
            control.swatch.fill:Show()
        end
        control.swatch:SetPoint("LEFT", 8, 0)
        Theme.buttonFont(control, "meta")
        control.label:ClearAllPoints()
        control.label:SetPoint("LEFT", 24, 0)
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 6)) + 34)
        control.key, control.caption = key, caption
        control:SetScript("OnEnter", function(anchor)
            if anchor.compact and GameTooltip then
                GameTooltip:SetOwner(anchor, "ANCHOR_TOP")
                GameTooltip:SetText(anchor.caption)
                GameTooltip:Show()
            end
        end)
        control:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)
        self.legend[#self.legend + 1] = control
        return control
    end
    for _, kind in ipairs(Event.kindOrder) do
        chip(kind, L.calendarKinds[kind], View.kindColors[kind], function()
            self.hiddenKinds[kind] = not self.hiddenKinds[kind] or nil
            self.sidePage, self.page = 1, 1
            self:refresh()
        end)
    end
    self.nativeToggle = chip("game", L.calendarGameEvents, gameColor, function()
        self:toggleNative()
    end)
    -- Reminders: a bell in the toolbar; the tooltip names the mode.
    self.reminders = Theme.iconButton(board, "notifications", "", 32, function()
        self.service:cycleReminders()
        self:refresh()
    end)
    Theme.styleButton(self.reminders, "secondary", true)
end

-- Legend chips show their caption when the whole legend fits on one row,
-- otherwise only the swatch, with the caption as tooltip.
local function setLegendCompact(chip, compact)
    chip.compact = compact
    chip.label:SetShown(not compact)
    chip.swatch:ClearAllPoints()
    if compact then
        chip.swatch:SetPoint("CENTER")
        chip:SetWidth(26)
    else
        chip.swatch:SetPoint("LEFT", 8, 0)
        chip:SetWidth(math.ceil(Theme.textWidth(chip.label, 6)) + 34)
    end
end

function View:toggleNative()
    local board = self.board
    if self.nativeEnabled then
        self.nativeEnabled = false
        board:UnregisterEvent("CALENDAR_UPDATE_EVENT_LIST")
    elseif addon.CalendarNative.open(self.core.platform) then
        self.nativeEnabled = true
        pcall(board.RegisterEvent, board, "CALENDAR_UPDATE_EVENT_LIST")
    else
        self.message = "calendarGameUnavailable"
        self:refresh()
        return
    end
    self.nativeCache, self.message, self.sidePage = nil, nil, 1
    self:refresh()
end

local cellLines = 4

local function buildLine(cell, line)
    local row = CreateFrame("Frame", nil, cell)
    row:SetHeight(16)
    row:SetPoint("TOPLEFT", 4, -20 - (line - 1) * 18)
    row:SetPoint("TOPRIGHT", -4, -20 - (line - 1) * 18)
    Theme.rectangle(row, { 0, 0, 0, 0.35 }):SetAllPoints()
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(3)
    row.time = Theme.text(row, "label", colors.gold)
    row.time:SetPoint("LEFT", 6, 0)
    row.title = Theme.text(row, "label", colors.text)
    row.title:SetPoint("LEFT", row.time, "RIGHT", 4, 0)
    row.title:SetPoint("RIGHT", -2, 0)
    row.title:SetWordWrap(false)
    cell.lines[line] = row
    return row
end

function View:buildCell(index)
    local cell = CreateFrame("Button", nil, self.grid)
    cell.fill = Theme.rectangle(cell, colors.surface)
    cell.fill:SetAllPoints()
    cell.edges = Theme.outline(cell, colors.divider)
    local hover = Theme.rectangle(cell, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    cell:SetHighlightTexture(hover, "BLEND")
    cell.number = bold(Theme.text(cell, "body", colors.text), 13)
    cell.number:SetPoint("TOPLEFT", 6, -4)
    cell.badge = Theme.rectangle(cell, colors.goldTitle, "ARTWORK")
    cell.badge:SetPoint("TOPLEFT", cell.number, "TOPLEFT", -4, 2)
    cell.badge:SetPoint("BOTTOMRIGHT", cell.number, "BOTTOMRIGHT", 4, -2)
    cell.lines = {}
    cell.more = Theme.text(cell, "label", colors.muted)
    cell.more:SetPoint("BOTTOMRIGHT", -5, 3)
    cell.more:SetJustifyH("RIGHT")
    cell:SetScript("OnClick", function()
        local day = self.dates[index]
        if day then
            local first = Date.month(self.focus, 0)
            if day < first or day >= (Date.month(self.focus, 1) or math.huge) then
                self.focus = Date.month(day, 0)
            end
            self.day, self.sidePage = day, 1
            self:refresh()
        end
    end)
    return cell
end

function View:buildSide(board)
    local side = Theme.area(board)
    self.side = side
    local header = CreateFrame("Frame", nil, side)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(64)
    Theme.line(header, "BOTTOM", colors.divider)
    self.sideKicker = Theme.text(header, "label", colors.mint)
    self.sideKicker:SetPoint("TOPLEFT", 14, -10)
    self.sideTitle = bold(Theme.text(header, "panel", colors.goldBright), 16)
    self.sideTitle:SetPoint("TOPLEFT", 14, -24)
    self.sideTitle:SetPoint("RIGHT", -64, 0)
    self.sideTitle:SetWordWrap(false)
    self.sideSub = Theme.text(header, "meta", hex("#BFE0FF"))
    self.sideSub:SetPoint("TOPLEFT", 14, -45)
    self.sideSub:SetPoint("RIGHT", -10, 0)
    self.sideSub:SetWordWrap(false)
    self.sideNext = Widgets.button(header, "›", 24, function()
        self.sidePage = self.sidePage + 1
        self:refresh()
    end)
    self.sideNext:SetPoint("TOPRIGHT", -8, -8)
    self.sidePrev = Widgets.button(header, "‹", 24, function()
        self.sidePage = math.max(1, self.sidePage - 1)
        self:refresh()
    end)
    self.sidePrev:SetPoint("RIGHT", self.sideNext, "LEFT", -4, 0)
    self.sideBody = CreateFrame("Frame", nil, side)
    self.sideBody:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 13, 0)
    self.sideBody:SetPoint("BOTTOMRIGHT", -14, 8)
    self.agendaStatus = Theme.text(self.sideBody, "meta", colors.muted)
    self.agendaStatus:SetPoint("TOPLEFT", 0, -12)
    self.agendaStatus:SetPoint("TOPRIGHT", 0, -12)
    self.agendaLoader = addon.LoadingView.new(self.sideBody)
    self.agendaLoader.pane:SetPoint("TOPLEFT", 0, -12)
    self.agendaLoader.pane:SetPoint("TOPRIGHT", 0, -12)
    self.agendaLoader.pane:SetHeight(90)
    self.agendaEntries = {}
    self.upcomingTitle = Theme.text(self.sideBody, "label", colors.muted)
    self.upcomingTitle:SetText(L.calendarUpcomingShort)
    self.upcoming = {}
    for index = 1, 2 do
        local line = Theme.text(self.sideBody, "meta", colors.muted)
        line:SetPoint("BOTTOMLEFT", 0, (2 - index) * 18)
        line:SetPoint("BOTTOMRIGHT", 0, (2 - index) * 18)
        line:SetWordWrap(false)
        self.upcoming[index] = line
    end
    self.upcomingTitle:SetPoint("BOTTOMLEFT", self.upcoming[1], "TOPLEFT", 0, 4)
    self.upcomingRule = Theme.rectangle(self.sideBody, colors.divider, "BORDER")
    self.upcomingRule:SetHeight(1)
    self.upcomingRule:SetPoint("BOTTOMLEFT", self.upcomingTitle, "TOPLEFT", 0, 8)
    self.upcomingRule:SetPoint("RIGHT", self.sideBody, "RIGHT")
end

function View:buildEntry(index)
    local entry = CreateFrame("Button", nil, self.sideBody)
    entry:SetHeight(60)
    local hover = Theme.rectangle(entry, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    entry:SetHighlightTexture(hover, "BLEND")
    entry.rule = Theme.line(entry, "BOTTOM", colors.divider)
    entry.time = bold(Theme.text(entry, "body", colors.text), 14)
    entry.time:SetPoint("TOPLEFT", 0, -10)
    entry.bar = Theme.rectangle(entry, colors.gold, "ARTWORK")
    entry.bar:SetPoint("TOPLEFT", 46, -10)
    entry.bar:SetPoint("BOTTOMLEFT", 46, 10)
    entry.bar:SetWidth(3)
    entry.title = bold(Theme.text(entry, "body", colors.text), 14)
    entry.title:SetPoint("TOPLEFT", 59, -10)
    entry.title:SetWordWrap(false)
    entry.chip = Theme.chip(entry, "green", "")
    entry.chip:SetPoint("LEFT", entry.title, "RIGHT", 6, 0)
    entry.meta = Theme.text(entry, "meta", colors.muted)
    entry.meta:SetPoint("TOPLEFT", 59, -30)
    entry.meta:SetPoint("RIGHT", 0, 0)
    entry.meta:SetWordWrap(false)
    entry.warn = Theme.text(entry, "meta", warning)
    entry.warn:SetWordWrap(false)
    entry.action = Theme.actionButton(entry, "secondary", L.calendarDetails, 90, function()
        local row = self.sideVisible and self.sideVisible[index]
        if row and row.join then
            self:result(self.service:respond(row.record, "C", row.join))
        elseif row then
            self:openRow(row)
        end
    end, 28)
    entry:SetScript("OnClick", function()
        local row = self.sideVisible and self.sideVisible[index]
        if row then
            self:openRow(row)
        end
    end)
    return entry
end

function View:openRow(row)
    if row.competition then
        self.openCompetition(row.key)
    elseif not row.native then
        self:openEvent(row.key)
    end
end

local listRows = 12

function View:buildRow(index)
    local row = Theme.tableRow(self.rows, function()
        local entry = self.visible and self.visible[index]
        if entry then
            self:openRow(entry)
        end
    end)
    row.when = bold(Theme.text(row, "body", colors.text), 13)
    row.when:SetPoint("LEFT", 10, 0)
    row.when:SetWidth(104)
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", 118, -7)
    row.bar:SetPoint("BOTTOMLEFT", 118, 7)
    row.bar:SetWidth(3)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("LEFT", 130, 0)
    row.title:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("RIGHT", -10, 0)
    row.meta:SetJustifyH("RIGHT")
    row.title:SetPoint("RIGHT", row.meta, "LEFT", -10, 0)
    self.eventButtons[index] = row
    return row
end

function View:buildBoard()
    local board = frame(self.pane)
    self.board = board
    self:buildToolbar(board)
    self:buildLegend(board)
    board:SetScript("OnEvent", function()
        self.nativeCache = nil
        if board:IsShown() and self.pane:IsShown() then
            self:refresh()
        end
    end)
    self.grid, self.rows = CreateFrame("Frame", nil, board), Theme.area(board)
    self.cells, self.weekdayHeaders = {}, {}
    for column, weekday in ipairs(L.calendarWeekdays) do
        local header = Theme.text(self.grid, "label", column >= 6 and hex("#C9B58A") or colors.muted)
        header:SetText(weekday)
        self.weekdayHeaders[column] = header
    end
    for index = 1, 42 do
        self.cells[index] = self:buildCell(index)
    end
    self:buildSide(board)
    -- Week and agenda: one table of events.
    self.listHeading = Theme.text(self.rows, "panel", colors.goldTitle)
    self.listHeading:SetPoint("TOPLEFT", sizes.panelPadding, -10)
    self.listEmpty = addon.PageParts.notice(self.rows, "calendar", 40)
    self.eventButtons = {}
    self.pageCaption = Theme.text(self.rows, "meta", colors.muted)
    self.pageCaption:SetPoint("BOTTOMLEFT", sizes.panelPadding, 12)
    self.listNext = Widgets.button(self.rows, "›", 30, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.listNext:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, 8)
    self.listPrev = Widgets.button(self.rows, "‹", 30, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.listPrev:SetPoint("RIGHT", self.listNext, "LEFT", -4, 0)
end

-- Changes made while the member was offline, listed in place of the agenda
-- until each one is opened from here or the box is dismissed.
local offlineRows = 5

function View:buildOffline()
    local box = Theme.panel(self.board, "")
    box:SetHeight(sizes.panelHeader + 30 + offlineRows * 30)
    box:EnableMouse(true)
    self.offline = box
    self.offlineTitle = box.title
    self.offlineButtons = {}
    for index = 1, offlineRows do
        local control = Theme.button(box.body, "", 400, 28, function()
            local row = self.offlineVisible and self.offlineVisible[index]
            if row then
                self.service:dismissOffline(row.key)
                self:openEvent(row.key)
            end
        end)
        control.label:SetJustifyH("LEFT")
        Widgets.span(control, box.body, 0, -(index - 1) * 30, 0)
        self.offlineButtons[index] = control
    end
    self.offlineMore = Theme.text(box.body, "meta", colors.muted)
    self.offlineMore:SetPoint("BOTTOMLEFT", 0, 6)
    self.offlineDismiss = Theme.actionButton(box.header, "secondary", L.calendarOfflineDismiss, 80, function()
        self.service:dismissOffline()
        self:refresh()
    end, 24)
    self.offlineDismiss:SetPoint("RIGHT", -8, 0)
end

--- Fill the offline box; returns whether it is shown.
function View:refreshOffline()
    local rows = self.service:offlineChanges()
    local shown = #rows > 0
    if shown and not self.offline then
        self:buildOffline()
    end
    if self.offline then
        self.offline:SetShown(shown)
    end
    self.offlineVisible = {}
    if not shown then
        return false
    end
    self.offlineTitle:SetText(#rows == 1 and L.calendarOfflineOne or L.calendarOfflineMany:format(#rows))
    for index, control in ipairs(self.offlineButtons) do
        local row = rows[index]
        self.offlineVisible[index] = row
        control:SetShown(row ~= nil)
        if row then
            local event = row.event
            local name = event.cancelled and L.calendarCancelledRow:format(display(event.title))
                or display(event.title)
            local _, _, day, hour, minute, weekday = Date.parts(Date.toRome(event.start))
            control:SetText(L.calendarListRow:format(L.calendarWeekdays[weekday], day, hour, minute, name))
        end
    end
    local rest = #rows - #self.offlineButtons
    self.offlineMore:SetText(
        rest == 1 and L.calendarOfflineMoreOne or rest > 1 and L.calendarOfflineMore:format(rest) or ""
    )
    return true
end

-- Detail and lineup ---------------------------------------------------------

-- A caption and its value on one line. Both hang from the parent's top so
-- the value keeps its row (a RIGHT anchor on the parent would center it).
local function factLine(parent, y)
    local key = Theme.text(parent, "label", colors.muted)
    key:SetWidth(110)
    key:SetPoint("TOPLEFT", 0, y)
    key:SetWordWrap(false)
    local value = Theme.text(parent, "body", colors.text)
    value:SetPoint("TOPLEFT", 118, y + 2)
    value:SetPoint("TOPRIGHT", 0, y + 2)
    value:SetWordWrap(false)
    return { key = key, value = value }
end

function View:buildDetail()
    local detail = frame(self.pane)
    self.detail = detail
    self.detailBack = Theme.backLink(detail, L.calendarBack, function()
        self:openBoard()
    end)
    self.detailBack:SetPoint("TOPLEFT")
    local card = Theme.panel(detail, "")
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMLEFT", 0, 22)
    self.detailCard = card
    -- A picture on top: the dungeon named in the place or the title, or one
    -- that fits the kind of event.
    self.detailCover = addon.Art.banner(card, self.core.platform, Theme.hex("#19261F"), true)
    self.detailCover:SetPoint("TOPLEFT", card.header, "BOTTOMLEFT", 0, -1)
    self.detailCover:SetPoint("TOPRIGHT", card.header, "BOTTOMRIGHT", 0, -1)
    self.detailCover:SetHeight(96)
    local info = CreateFrame("Frame", nil, card.body)
    info:SetPoint("BOTTOMRIGHT")
    -- A short window keeps the room for the facts and drops the picture.
    local function fitCover(height)
        local shown = (height or 0) >= 400
        self.detailCover:SetShown(shown)
        info:SetPoint("TOPLEFT", 0, shown and -(96 - sizes.panelPadding + 8) or 0)
    end
    fitCover(card:GetHeight())
    card:HookScript("OnSizeChanged", function(_, _, height)
        fitCover(height)
    end)
    self.detailChips = {}
    for index = 1, 3 do
        self.detailChips[index] = Theme.chip(info, "grey", "")
    end
    self.detailChips[1]:SetPoint("TOPLEFT")
    self.detailChips[2]:SetPoint("LEFT", self.detailChips[1], "RIGHT", 6, 0)
    self.detailChips[3]:SetPoint("LEFT", self.detailChips[2], "RIGHT", 6, 0)
    self.facts = {}
    for index = 1, 7 do
        self.facts[index] = factLine(info, -34 - (index - 1) * 26)
    end
    self.detailText = Theme.text(info, "body", colors.secondary)
    self.detailText:SetPoint("TOPLEFT", 0, -34 - 7 * 26 - 6)
    self.detailText:SetPoint("RIGHT", 0, 0)
    self.detailText:SetJustifyV("TOP")
    self.detailText:SetSpacing(4)
    self.discordFacts = addon.Facts.new(info)
    -- A low window cuts the last notes instead of writing over its edge.
    if info.SetClipsChildren then
        info:SetClipsChildren(true)
    end
    -- Signup panel: seats, role, answer and the organizer's actions.
    local signup = Theme.panel(detail, L.calendarSignup)
    signup:SetPoint("TOPRIGHT", 0, -34)
    signup:SetPoint("BOTTOMRIGHT", 0, 22)
    signup:SetWidth(280)
    card:SetPoint("RIGHT", signup, "LEFT", -sizes.gap, 0)
    self.signup = signup
    -- Seats, role and answer scroll above the action buttons when short.
    local upper = CreateFrame("ScrollFrame", nil, signup.body, "UIPanelScrollFrameTemplate")
    upper:SetPoint("TOPLEFT")
    upper:SetPoint("BOTTOMRIGHT", -20, 0)
    local body = CreateFrame("Frame", nil, upper)
    body:SetSize(236, 176)
    upper:SetScrollChild(body)
    self.signupScroll, self.signupContent = upper, body
    self.seats = bold(Theme.text(body, "page", colors.goldBright), 24)
    self.seats:SetPoint("TOPLEFT", 0, -2)
    self.seatsCaption = Theme.text(body, "meta", colors.muted)
    self.seatsCaption:SetPoint("BOTTOMLEFT", self.seats, "BOTTOMRIGHT", 8, 3)
    self.detailPips = buildPips(body)
    self.detailPips:SetPoint("TOPLEFT", 0, -38)
    self.roleCaption = Theme.caption(body, L.calendarRoleCaption)
    self.roleCaption:SetPoint("TOPLEFT", 0, -64)
    local roles = {}
    for index, role in ipairs(Event.roles) do
        roles[index] = L.calendarRoles[role]
    end
    self.role = Theme.choices(body, roles, function(index)
        self.roleIndex = index
        self:refresh()
    end, true, 30)
    self.role:SetPoint("TOPLEFT", 0, -82)
    self.rsvpCaption = Theme.caption(body, L.calendarAnswerCaption)
    self.rsvpCaption:SetPoint("TOPLEFT", 0, -124)
    local answers = {}
    for index, code in ipairs(Event.rsvps) do
        answers[index] = L.calendarStates[code]
    end
    self.rsvp = Theme.choices(body, answers, function(index)
        local code = Event.rsvps[index]
        self:result(self.service:respond(self.service:get(self.key), code, Event.roles[self.roleIndex]))
    end, false, 28)
    self.rsvp:SetPoint("TOPLEFT", 0, -142)
    body = signup.body
    self.participants = Theme.actionButton(body, "secondary", L.calendarParticipants, 120, function()
        self.screen, self.memberPage, self.selectedMember, self.message = "lineup", 1, nil, nil
        self:refresh()
    end, 30)
    self.edit = Theme.actionButton(body, "secondary", L.calendarEdit, 120, function()
        self:openForm(self.service:get(self.key))
    end, 30)
    self.endNow = Theme.actionButton(body, "secondary", L.eventEndNow, 120, function()
        self:askEnd()
    end, 30)
    self.cancel = Theme.actionButton(body, "red", L.eventRemove, 120, function()
        self:askRemove(false)
    end, 30)
    self.cancelSeries = Theme.actionButton(body, "red", L.calendarRemoveSeries, 248, function()
        self:askRemove(true)
    end, 30)
    self.cancelSeries:SetPoint("BOTTOMLEFT")
    self.cancelSeries:SetPoint("BOTTOMRIGHT")
    self.cancel:SetPoint("BOTTOMLEFT", self.cancelSeries, "TOPLEFT", 0, 8)
    self.edit:SetPoint("LEFT", self.cancel, "RIGHT", 8, 0)
    self.participants:SetPoint("BOTTOMLEFT", self.cancel, "TOPLEFT", 0, 8)
end

function View:askEnd()
    local record = self.service:get(self.key)
    if record then
        self.confirm:ask({
            title = L.eventEndTitle:format(display(record.current.title)),
            text = L.calendarEndHelp,
            actions = {
                {
                    L.eventEndNow,
                    "primary",
                    function()
                        self:result(self.service:endNow(self.service:get(self.key)))
                    end,
                },
            },
        })
    end
end

--- Asks how to call off an event, or with `following` this and the later ones
--- of its series: cancelled events stay in the calendar, deleted ones do not.
function View:askRemove(following)
    local record, at = self.service:get(self.key), self.core.platform:serverTime()
    if not record or not at then
        return
    end
    local event = record.current
    local count = following and #self.service:following(record, at, true, true) or 1
    local text, actions = { L.eventRemoveHelp }, {}
    if not event.cancelled and at < event.start + event.duration * 60 then
        text[2] = L.calendarCancelHelp
        actions[1] = {
            following and L.calendarCancelAll:format(count) or L.calendarCancel,
            "secondary",
            function()
                local current = self.service:get(self.key)
                self:result(
                    following and self.service:cancelFollowing(current) or self.service:cancel(current)
                )
            end,
        }
    end
    if self.service:canRemove(event) then
        actions[#actions + 1] = {
            following and L.calendarRemoveAll:format(count) or L.eventRemove,
            "red",
            function()
                local status = self.service:remove(self.service:get(self.key), following)
                if status == "calendarRemoved" then
                    self:openBoard()
                end
                self:result(status)
            end,
        }
    end
    self.confirm:ask({
        title = L.eventRemoveTitle:format(display(event.title)),
        text = table.concat(text, "\n\n"),
        actions = actions,
    })
end

--- Lay out the role seat markers: one square per reserved seat, filled
--- when taken. Returns whether any role has a reservation.
local function setPips(pips, event, counts)
    local x, any = 0, false
    for _, role in ipairs(Event.roles) do
        local group, quota = pips.groups[role], event[({ T = "tanks", H = "healers", D = "damage" })[role]]
        local shown = quota > 0
        group.label:SetShown(shown)
        for box, swatch in ipairs(group.boxes) do
            swatch:SetShown(shown and box <= math.min(quota, #group.boxes))
        end
        if shown then
            any = true
            group.label:ClearAllPoints()
            group.label:SetPoint("LEFT", x, 0)
            x = x + 12
            for box = 1, math.min(quota, #group.boxes) do
                local swatch = group.boxes[box]
                swatch:ClearAllPoints()
                swatch:SetPoint("LEFT", x, 0)
                Theme.setSwatch(swatch, roleColors[role], box > (counts[role] or 0))
                x = x + 11
            end
            x = x + 10
        end
    end
    pips:SetShown(any)
    return any
end

function View:buildLineup()
    local lineup = frame(self.pane)
    self.lineup = lineup
    self.lineupBack = Theme.backLink(lineup, L.calendarBack, function()
        self:openEvent(self.key)
    end)
    self.lineupBack:SetPoint("TOPLEFT")
    local panel = Theme.panel(lineup, L.calendarParticipants)
    panel:SetPoint("TOPLEFT", 0, -34)
    panel:SetPoint("BOTTOMRIGHT", 0, 22)
    self.lineupPanel = panel
    self.lineupText = panel.count
    local body = panel.body
    self.members = {}
    for index = 1, 10 do
        local control = Theme.tableRow(body, function()
            local row = self.visibleMembers[index]
            if row then
                self.selectedMember, self.message = row.guid, nil
                self:refresh()
            end
        end)
        Widgets.span(control, body, 0, -(index - 1) * sizes.row, 0)
        control.label = Theme.text(control, "body", colors.text)
        control.label:SetPoint("LEFT", 10, 0)
        control.label:SetWordWrap(false)
        control.SetText = function(row, text)
            row.label:SetText(text)
            row.text = text
        end
        control.role = Theme.chip(control, "sky", "")
        control.state = Theme.chip(control, "green", "")
        control.state:SetPoint("RIGHT", -10, 0)
        control.role:SetPoint("RIGHT", control.state, "LEFT", -6, 0)
        self.members[index] = control
    end
    self.lineupEmpty = Theme.text(body, "body", colors.muted)
    self.lineupEmpty:SetPoint("TOPLEFT", 0, -6)
    self.lineupPage = Theme.text(body, "meta", colors.muted)
    self.lineupPage:SetPoint("BOTTOMLEFT", 0, 44)
    self.memberNext = Widgets.button(body, "›", 30, function()
        self.memberPage = self.memberPage + 1
        self:refresh()
    end)
    self.memberNext:SetPoint("BOTTOMRIGHT", 0, 40)
    self.memberPrev = Widgets.button(body, "‹", 30, function()
        self.memberPage = self.memberPage - 1
        self:refresh()
    end)
    self.memberPrev:SetPoint("RIGHT", self.memberNext, "LEFT", -4, 0)
    self.lineupActions = {}
    local previous
    for index, option in ipairs({
        { "P", L.calendarPromote },
        { "W", L.calendarWait },
        { "A", L.calendarAuto },
    }) do
        local control = Theme.actionButton(body, "secondary", option[2], 128, function()
            self:result(self.service:decide(self.service:get(self.key), self.selectedMember, option[1]))
        end, 30)
        if previous then
            control:SetPoint("LEFT", previous, "RIGHT", 8, 0)
        else
            control:SetPoint("BOTTOMLEFT")
        end
        previous = control
        self.lineupActions[index] = control
    end
    self.invite = Theme.actionButton(body, "primary", L.calendarInvite, 120, function()
        self:result(self.service:invite(self.service:get(self.key), self.selectedMember))
    end, 30)
    self.invite:SetPoint("BOTTOMRIGHT")
end

-- Navigation ----------------------------------------------------------------

function View:result(key)
    self.message = key
    self:refresh()
end

function View:openBoard()
    self.screen, self.message = "board", nil
    self.confirm:Hide()
    self:refresh()
end

function View:openEvent(key)
    self.screen, self.key, self.message = "detail", key, nil
    self.confirm:Hide()
    local record = self.service:get(key)
    local own = record and record.responses[self.core.character]
    -- Before an answer: the role the player declared or plays.
    local profile = self.core.profiles and self.core.profiles:localProfile(self.core.character)
    local combat = profile and type(profile.combat) == "table" and profile.combat or {}
    self.roleIndex = roleIndexes[addon.Profile.playedRole(combat) or combat.role] or 3
    for i, role in ipairs(Event.roles) do
        if own and own.role == role then
            self.roleIndex = i
        end
    end
    self:refresh()
end

function View:openForm(record)
    local at = self.core.platform:serverTime()
    if at and self.service:ready() then
        self.screen, self.message = "form", nil
        self.confirm:Hide()
        self:need("form")
        self.form:open(record, at, self.day)
        self:refresh()
    end
end

--- A new raid event with its name and place already written, for the squad
--- of Obiettivi.
function View:planRaid(key)
    if not self.service:canCreate("raid", self.core.character, true) then
        return
    end
    self:openForm()
    if self.screen == "form" then
        local name = addon.DungeonCatalogue.name(self.core.platform, key) or ""
        self.form:chooseKind("raid")
        self.form.fields.title:SetText(name)
        self.form.fields.location:SetText(name)
        self:refresh()
    end
end

function View:returnFromForm()
    if self.form.record and self.key then
        self:openEvent(self.key)
    else
        self:openBoard()
    end
end

function View:move(direction)
    if self.mode == "month" then
        self.focus = Date.month(self.focus, direction) or self.focus
    elseif self.mode == "week" then
        self.focus = math.max(Date.day * 7, self.focus + direction * Date.day * 7)
    end
    self.day, self.page, self.sidePage = nil, 1, 1
    self:refresh()
end

function View:entries(first, finish, everyKind)
    local rows = {}
    for _, row in ipairs(self.service:list(first, finish)) do
        rows[#rows + 1] = row
    end
    for _, entry in ipairs(self.core.competitions:calendarRows(first, finish)) do
        rows[#rows + 1] = entry
    end
    if not everyKind then
        local kept = {}
        for _, row in ipairs(rows) do
            if not self.hiddenKinds[kindOf(row)] then
                kept[#kept + 1] = row
            end
        end
        rows = kept
    end
    table.sort(rows, function(a, b)
        local left, right = a.record.current.start, b.record.current.start
        return left < right or (left == right and a.key < b.key)
    end)
    return rows
end

-- Board refresh -------------------------------------------------------------

--- Toolbar and legend placement; returns the top of the area below them.
function View:layoutBoard(width)
    local key = width .. ":" .. (self.create:IsShown() and 1 or 0)
    if self.layoutKey == key then
        return self.boardTop
    end
    self.layoutKey = key
    self.todayButton:SetPoint("TOPLEFT", 0, 0)
    self.previous:SetPoint("TOPLEFT", 70, 0)
    self.next:SetPoint("TOPLEFT", 108, 0)
    self.boardCaption:ClearAllPoints()
    self.boardCaption:SetPoint("LEFT", self.next, "RIGHT", 12, 0)
    local modes = Theme.layoutChoices(self.modes, nil) and self.modes:GetWidth()
    local right = modes + 40 + (self.create:IsShown() and self.create:GetWidth() + 8 or 0)
    -- Narrow windows move the mode strip and the new button to a second row.
    local stacked = width - right < 300
    local top
    self.create:ClearAllPoints()
    self.modes:ClearAllPoints()
    if stacked then
        self.create:SetPoint("TOPRIGHT", 0, -40)
        if self.create:IsShown() then
            self.modes:SetPoint("RIGHT", self.create, "LEFT", -8, 0)
        else
            self.modes:SetPoint("TOPRIGHT", 0, -40)
        end
        top = -80
    else
        self.create:SetPoint("TOPRIGHT")
        if self.create:IsShown() then
            self.modes:SetPoint("RIGHT", self.create, "LEFT", -8, 0)
        else
            self.modes:SetPoint("TOPRIGHT")
        end
        top = -42
    end
    self.reminders:ClearAllPoints()
    self.reminders:SetPoint("RIGHT", self.modes, "LEFT", -8, 0)
    self.boardCaption:SetPoint("RIGHT", self.board, "TOPRIGHT", stacked and 0 or -right - 12, -16)
    -- The legend is one row: full chips when they fit, swatches otherwise.
    local total = 0
    for _, chip in ipairs(self.legend) do
        setLegendCompact(chip, false)
        total = total + chip:GetWidth() + 6
    end
    local compact = total - 6 > width
    local x = 0
    for _, chip in ipairs(self.legend) do
        setLegendCompact(chip, compact)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", x, top)
        x = x + chip:GetWidth() + 6
    end
    self.boardTop = top - 32
    return self.boardTop
end

function View:refreshLegend()
    for _, chip in ipairs(self.legend) do
        local off
        if chip.key == "game" then
            off = not self.nativeEnabled
        else
            off = self.hiddenKinds[chip.key]
        end
        chip.swatch:SetAlpha(off and 0.35 or 1)
        chip.label:SetTextColor(unpack(off and colors.placeholder or colors.railText))
    end
    local mode = self.service:reminderMode()
    self.reminders.tooltip = L.calendarReminderMode:format(L.calendarReminderLabels[mode])
    self.reminders.icon:SetAlpha(mode == "off" and 0.4 or 1)
end

function View:refreshGrid(at, width, height)
    local first, limit = Date.month(self.focus, 0), Date.month(self.focus, 1)
    local year, month = Date.parts(first)
    self.boardCaption:SetText(L.calendarMonthHeading:format(L.calendarMonths[month], year))
    local gridStart = Date.week(first)
    local length = Date.days(year, month)
    local rows = math.ceil(((first - gridStart) / Date.day + length) / 7)
    local gap = 3
    local columnWidth = math.floor((width - 6 * gap) / 7)
    local cellHeight = math.max(20, math.floor((height - 18 - (rows - 1) * gap) / rows))
    local lines = math.max(0, math.min(cellLines, math.floor((cellHeight - 24) / 18)))
    local finish = gridStart + rows * 7 * Date.day
    local byDay = {}
    for _, row in ipairs(self:entries(Date.fromRome(gridStart), Date.fromRome(finish) or 4294967296)) do
        local day = Date.midnight(Date.toRome(row.record.current.start))
        byDay[day] = byDay[day] or {}
        table.insert(byDay[day], row)
    end
    for column, header in ipairs(self.weekdayHeaders) do
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", (column - 1) * (columnWidth + gap) + 6, 0)
    end
    self.dates = {}
    local today = Date.midnight(Date.toRome(at))
    local me = self.core.character
    for index, cell in ipairs(self.cells) do
        local day = gridStart + (index - 1) * Date.day
        local shown = index <= rows * 7
        cell:SetShown(shown)
        if shown then
            self.dates[index] = day
            local inside = day >= first and (not limit or day < limit)
            cell:ClearAllPoints()
            cell:SetPoint(
                "TOPLEFT",
                ((index - 1) % 7) * (columnWidth + gap),
                -18 - math.floor((index - 1) / 7) * (cellHeight + gap)
            )
            cell:SetSize(columnWidth, cellHeight)
            local _, _, dayNumber, _, _, weekday = Date.parts(day)
            local isToday, chosen = day == today, day == self.day
            Theme.setText(cell.number, tostring(dayNumber))
            cell.badge:SetShown(isToday)
            cell.number:SetTextColor(
                unpack(
                    isToday and hex("#1A140A")
                        or not inside and hex("#5B665F")
                        or day < today and hex("#8A948A")
                        or hex("#E8EDE6")
                )
            )
            cell.fill:SetColorTexture(
                unpack(
                    chosen and { colors.selected[1], colors.selected[2], colors.selected[3], 0.6 }
                        or not inside and { 0.055, 0.078, 0.067, 0.55 }
                        or weekday >= 6 and { 0.118, 0.173, 0.149, 0.85 }
                        or { 0.094, 0.141, 0.122, 0.85 }
                )
            )
            Theme.setOutline(cell.edges, (isToday or chosen) and colors.goldTitle or colors.divider)
            local events = byDay[day] or {}
            local past = day < today
            for line = 1, math.max(#cell.lines, math.min(lines, #events)) do
                local entry = line <= lines and events[line]
                local row = cell.lines[line] or buildLine(cell, line)
                row:SetShown(entry ~= nil and entry ~= false)
                if entry then
                    local event = entry.record.current
                    local color = View.kindColors[kindOf(entry)] or colors.gold
                    local _, _, _, hour, minute = Date.parts(Date.toRome(event.start))
                    row.bar:SetColorTexture(unpack(color))
                    Theme.setText(row.time, ("%02d:%02d"):format(hour, minute))
                    local name = display(event.title)
                    if event.cancelled then
                        name = L.calendarCancelledRow:format(name)
                    end
                    Theme.setText(row.title, name)
                    local joined = not entry.competition
                        and entry.record.responses
                        and entry.record.responses[me]
                        and entry.record.responses[me].status ~= "N"
                    row.time:SetTextColor(unpack((past or event.cancelled) and dimmed or color))
                    row.title:SetTextColor(
                        unpack((past or event.cancelled) and dimmed or joined and colors.mint or colors.text)
                    )
                end
            end
            local rest = #events - lines
            Theme.setText(cell.more, rest > 0 and ("+%d"):format(rest) or "")
        end
    end
end

function View:gameRows(day, at)
    if not self.nativeEnabled then
        return {}
    end
    local cache = self.nativeCache
    if not cache or cache.day ~= day or cache.untilAt <= at then
        local rows, partial, loading = addon.CalendarNative.day(self.core.platform, day)
        cache = {
            day = day,
            untilAt = at + (loading and 2 or 15),
            rows = rows,
            partial = partial,
            loading = loading,
        }
        self.nativeCache = cache
    end
    return cache.rows, cache.partial, cache.loading
end

--- Seats per role and the member's own lineup status for one event.
function View:seating(record, at)
    local lineup, seated = self.service:lineup(record, at)
    local counts, mine = { T = 0, H = 0, D = 0 }, nil
    for _, row in ipairs(lineup) do
        if row.status == "C" and counts[row.role] then
            counts[row.role] = counts[row.role] + 1
        end
        if row.guid == self.core.character then
            mine = row.status
        end
    end
    return counts, seated, mine
end

local roleBits = { T = 1, H = 2, D = 4 }

--- The first role still short of its reserved seats, and how many; only among
--- `roles` (a mask, as in Groups:myRoles) when it is given.
local function missingRole(event, counts, at, roles)
    if not Event.reserving(event, at) then
        return nil
    end
    for _, role in ipairs({ "H", "T", "D" }) do
        local quota = event[({ T = "tanks", H = "healers", D = "damage" })[role]]
        if counts[role] < quota and (not roles or addon.SignalModel.hasRole(roles, roleBits[role])) then
            return role, quota - counts[role]
        end
    end
end

function View:describe(row, at)
    local view = { row = row, competition = row.competition, key = row.key, native = row.native }
    if row.native then
        view.time = ("%02d:%02d"):format(row.native.hour, row.native.minute)
        view.title = display(row.native.title)
        view.meta = L.calendarGameEvents
        view.color = gameColor
        return view
    end
    local event = row.record.current
    local kind = kindOf(row)
    local _, _, _, hour, minute = Date.parts(Date.toRome(event.start))
    view.time = ("%02d:%02d"):format(hour, minute)
    view.title = event.cancelled and L.calendarCancelledRow:format(display(event.title))
        or display(event.title)
    view.color = View.kindColors[kind] or colors.gold
    local kindName = ("|cff%02x%02x%02x%s|r"):format(
        view.color[1] * 255,
        view.color[2] * 255,
        view.color[3] * 255,
        L.calendarKinds[kind]
    )
    if row.competition then
        view.meta = kindName
        return view
    end
    view.record = row.record
    local parts = { kindName }
    if event.location ~= "" then
        parts[#parts + 1] = display(event.location)
    end
    local owner = self.core.roster.members[event.owner]
    if owner and owner.target then
        parts[#parts + 1] = display(owner.target)
    end
    view.meta = table.concat(parts, " · ")
    local counts, seated, mine = self:seating(row.record, at)
    view.counts, view.event, view.mine = counts, event, mine
    view.seats = ("%d/%d"):format(seated, event.capacity)
    local role, short = missingRole(event, counts, at)
    if role and not event.cancelled then
        view.warn = short == 1 and L.calendarMissingOne[role] or L.calendarMissingMany[role]:format(short)
        local member = self.core.roster.members[self.core.character]
        if
            not mine
            and at <= event.cutoff
            and member
            and Event.eligible(event, member.level)
            and self.service:canAct(event, true) ~= nil
        then
            view.join = missingRole(event, counts, at, self.core.groups:myRoles())
        end
    end
    return view
end

function View:refreshSide(day, at, height)
    local today = Date.midnight(Date.toRome(at))
    local _, month, dayOfMonth, _, _, weekday = Date.parts(day)
    Theme.setText(self.sideKicker, day == today and L.calendarTodayKicker or L.calendarWeekdays[weekday])
    Theme.setText(
        self.sideTitle,
        L.calendarDayTitle:format(
            (L.calendarWeekdayNames[weekday]:gsub("^%l", string.upper)),
            dayOfMonth,
            L.calendarMonths[month]:lower()
        )
    )
    local entries = self:entries(Date.fromRome(day), Date.fromRome(day + Date.day) or 4294967296)
    local game, partial, loading = self:gameRows(day, at)
    local dayStatus
    if loading then
        dayStatus = L.calendarGameLoading
    elseif self.nativeEnabled and not game then
        dayStatus = L.calendarGameUnavailable
    elseif partial then
        dayStatus = L.calendarGamePartial
    end
    local names = {}
    for index, row in ipairs(game or {}) do
        entries[#entries + 1] = { native = row, key = "game" .. index }
        names[#names + 1] = display(row.title)
    end
    Theme.setText(self.sideSub, table.concat(names, " · "))
    local function clock(row)
        if row.native then
            return row.native.hour * 60 + row.native.minute
        end
        local _, _, _, hour, minute = Date.parts(Date.toRome(row.record.current.start))
        return hour * 60 + minute
    end
    table.sort(entries, function(a, b)
        local left, right = clock(a), clock(b)
        return left < right or (left == right and a.key < b.key)
    end)
    local reading = loading and #entries == 0
    self.agendaLoader:set(reading and L.calendarGameLoading or nil)
    Theme.setText(self.agendaStatus, reading and "" or dayStatus or (#entries == 0 and L.calendarEmpty or ""))
    -- Entries fill the panel above the upcoming footer, page by page.
    -- A short panel drops the upcoming footer before it squeezes an entry.
    local footer = height - 64 - 8 >= 70 + 120
    local available = height - 64 - 8 - (footer and 70 or 0)
    local views, pagesList, used = {}, { 1 }, 0
    for index, row in ipairs(entries) do
        local view = self:describe(row, at)
        view.height = 50
            + (view.counts and view.event.tanks + view.event.healers + view.event.damage > 0 and 18 or 0)
            + (view.warn and 18 or 0)
            + (view.native and 0 or 34)
        if used > 0 and used + view.height > available then
            pagesList[#pagesList + 1], used = index, 0
        end
        used = used + view.height
        views[index] = view
    end
    self.sidePage = math.max(1, math.min(self.sidePage, #pagesList))
    local start = pagesList[self.sidePage]
    local stop = (pagesList[self.sidePage + 1] or #views + 1) - 1
    self.sidePrev:SetShown(#pagesList > 1)
    self.sideNext:SetShown(#pagesList > 1)
    self.sidePrev:SetEnabled(self.sidePage > 1)
    self.sideNext:SetEnabled(self.sidePage < #pagesList)
    if dayStatus then
        self.agendaStatus:ClearAllPoints()
        self.agendaStatus:SetPoint("BOTTOMLEFT", self.upcomingRule, "TOPLEFT", 0, 8)
        self.agendaStatus:SetPoint("RIGHT", self.sideBody, "RIGHT")
    else
        self.agendaStatus:ClearAllPoints()
        self.agendaStatus:SetPoint("TOPLEFT", 0, -12)
        self.agendaStatus:SetPoint("TOPRIGHT", 0, -12)
    end
    self.sideVisible = {}
    local y = 0
    for index = 1, math.max(#self.agendaEntries, stop - start + 1) do
        local entry = self.agendaEntries[index] or self:buildEntry(index)
        self.agendaEntries[index] = entry
        local view = views[start + index - 1]
        if start + index - 1 > stop then
            view = nil
        end
        self.sideVisible[index] = view
        entry:SetShown(view ~= nil)
        if view then
            entry:ClearAllPoints()
            entry:SetPoint("TOPLEFT", 0, y)
            entry:SetPoint("TOPRIGHT", 0, y)
            entry:SetHeight(view.height)
            y = y - view.height
            Theme.setText(entry.time, view.time)
            entry.time:SetTextColor(unpack(view.native and gameColor or colors.text))
            entry.bar:SetColorTexture(unpack(view.color))
            Theme.setText(entry.title, view.title)
            entry.title:SetTextColor(unpack(view.native and hex("#BFE0FF") or colors.text))
            entry.chip:SetShown(view.mine ~= nil)
            if view.mine then
                Theme.setChip(entry.chip, statusChips[view.mine] or "grey", L.calendarStates[view.mine])
            end
            local chipWidth = view.mine and entry.chip:GetWidth() + 6 or 0
            entry.title:SetWidth(
                math.max(
                    40,
                    math.min(
                        Theme.textWidth(entry.title, 7) + 2,
                        (self.side:GetWidth() or 250) - 27 - 59 - chipWidth
                    )
                )
            )
            Theme.setText(entry.meta, view.meta)
            local lineY = -48
            if
                not entry.pips
                and view.counts
                and view.event.tanks + view.event.healers + view.event.damage > 0
            then
                entry.pips = buildPips(entry)
            end
            local pips = entry.pips and view.counts and setPips(entry.pips, view.event, view.counts)
            if entry.pips then
                entry.pips:SetShown(pips == true)
            end
            if pips then
                entry.pips:ClearAllPoints()
                entry.pips:SetPoint("TOPLEFT", 59, lineY - 2)
                lineY = lineY - 18
            end
            entry.warn:SetShown(view.warn ~= nil)
            if view.warn then
                entry.warn:ClearAllPoints()
                entry.warn:SetPoint("TOPLEFT", 59, lineY)
                Theme.setText(entry.warn, view.warn)
                lineY = lineY - 18
            end
            entry.action:SetShown(not view.native)
            if not view.native then
                entry.action:ClearAllPoints()
                entry.action:SetPoint("TOPLEFT", 59, lineY - 2)
                Theme.styleButton(entry.action, view.join and "primary" or "secondary")
                Theme.setText(
                    entry.action,
                    view.join and L.calendarJoinAs:format(L.calendarRoles[view.join]:lower())
                        or L.calendarDetails
                )
                entry.action:SetWidth(math.ceil(Theme.textWidth(entry.action.label, 7)) + 24)
            end
            entry.bar:ClearAllPoints()
            entry.bar:SetPoint("TOPLEFT", 46, -10)
            entry.bar:SetPoint("BOTTOMLEFT", 46, 10)
        end
    end
    -- Upcoming: the next events after this day.
    local nextRows = self:entries(Date.fromRome(day + Date.day) or 4294967296, at + Event.horizon + 1)
    local shownUpcoming = 0
    for index, line in ipairs(self.upcoming) do
        local row = nextRows[index]
        line:SetShown(row ~= nil)
        if row then
            shownUpcoming = shownUpcoming + 1
            local event = row.record.current
            local _, _, nextDay, hour, minute, nextWeekday = Date.parts(Date.toRome(event.start))
            line:SetText(
                L.calendarUpcomingRow:format(
                    L.calendarWeekdays[nextWeekday],
                    nextDay,
                    hour,
                    minute,
                    display(event.title)
                )
            )
        end
    end
    for _, line in ipairs(self.upcoming) do
        line:SetShown(footer and line:IsShown())
    end
    self.upcomingTitle:SetShown(footer and shownUpcoming > 0)
    self.upcomingRule:SetShown(footer and shownUpcoming > 0)
end

function View:refreshList(first, finish, width, height)
    local entries = self:entries(Date.fromRome(first), Date.fromRome(finish) or 4294967296)
    local size = math.max(1, math.min(listRows, math.floor((height - 40 - 44) / sizes.row)))
    local total
    self.page, total = pages(self.page, #entries, size)
    self.visible = {}
    local at = self.core.platform:serverTime()
    for index = 1, math.max(#self.eventButtons, math.min(size, #entries)) do
        local row = index <= size and entries[(self.page - 1) * size + index]
        local control = self.eventButtons[index] or self:buildRow(index)
        self.visible[index] = row or nil
        control:SetShown(row ~= nil and row ~= false)
        if row then
            Widgets.span(control, self.rows, 1, -40 - (index - 1) * sizes.row, 1)
            Theme.stripeRow(control, index)
            local view = self:describe(row, at)
            local event = row.record.current
            local _, _, day, _, _, weekday = Date.parts(Date.toRome(event.start))
            Theme.setText(control.when, ("%s %02d · %s"):format(L.calendarWeekdays[weekday], day, view.time))
            control.bar:SetColorTexture(unpack(view.color))
            Theme.setText(control.title, view.title)
            control.title:SetTextColor(unpack(event.cancelled and dimmed or colors.text))
            Theme.setText(
                control.meta,
                width > 560 and (view.seats and view.seats .. " · " or "") .. view.meta or view.seats or ""
            )
        end
    end
    self.listEmpty:say(#entries == 0 and L.calendarEmpty or nil)
    self.pageCaption:SetText(total > 1 and ("%d / %d"):format(self.page, total) or "")
    self.listPrev:SetShown(total > 1)
    self.listNext:SetShown(total > 1)
    self.listPrev:SetEnabled(self.page > 1)
    self.listNext:SetEnabled(self.page < total)
end

function View:refreshBoard(at)
    local today = Date.midnight(Date.toRome(at))
    -- Who was looking at today keeps looking at today after midnight.
    if self.today and self.today ~= today and (self.day or self.focus) == self.today then
        self.focus, self.day = today, nil
    end
    self.today = today
    self.focus = math.max(Date.day * 7, math.min(self.focus or today, 4294310400))
    for index, mode in ipairs(self.modeOrder) do
        if mode == self.mode then
            Theme.selectChoice(self.modes, index)
        end
    end
    self.create:SetShown(self.service:canCreate("dungeon", self.core.character, true))
    local width, height = self:size()
    local top = self:layoutBoard(width)
    self:refreshLegend()
    self.previous:SetShown(self.mode ~= "list")
    self.next:SetShown(self.mode ~= "list")
    local offline = self:refreshOffline()
    local month = self.mode == "month"
    local bodyHeight = height + top - 22
    if self.offline then
        self.offline:ClearAllPoints()
        self.offline:SetPoint("TOPLEFT", 0, top)
        self.offline:SetPoint("TOPRIGHT", 0, top)
    end
    self.grid:SetShown(month and not offline)
    self.side:SetShown(month and not offline)
    self.rows:SetShown(not month and not offline)
    if offline then
        return
    end
    if month then
        local sideWidth = width >= 760 and 250 or 196
        self.side:ClearAllPoints()
        self.side:SetPoint("TOPRIGHT", 0, top)
        self.side:SetSize(sideWidth, bodyHeight)
        self.grid:ClearAllPoints()
        self.grid:SetPoint("TOPLEFT", 0, top)
        self.grid:SetSize(width - sideWidth - 12, bodyHeight)
        self.day = self.day or self.focus
        self:refreshGrid(at, width - sideWidth - 12, bodyHeight)
        self:refreshSide(self.day, at, bodyHeight)
        return
    end
    self.rows:ClearAllPoints()
    self.rows:SetPoint("TOPLEFT", 0, top)
    self.rows:SetSize(width, bodyHeight)
    if self.mode == "week" then
        local first = Date.week(self.focus)
        local caption = L.calendarWeekHeading:format(
            addon.DatePicker.label(first, at),
            addon.DatePicker.label(first + Date.day * 6, at)
        )
        self.boardCaption:SetText(caption)
        Theme.setText(self.listHeading, L.calendarModes.week)
        self:refreshList(first, first + Date.day * 7, width, bodyHeight)
    else
        self.boardCaption:SetText(L.calendarUpcoming)
        Theme.setText(self.listHeading, L.calendarModes.list)
        self:refreshList(today, Date.toRome(at + Event.horizon + 1), width, bodyHeight)
    end
end

-- Detail refresh ------------------------------------------------------------

function View:refreshDetail(record, at)
    local event = record.current
    local counts, seated, mine = self:seating(record, at)
    local members = self.core.roster.members
    local owner, assistant = members[event.owner], event.assistant and members[event.assistant]
    local organizer = display(owner.target or L.none)
    if assistant and assistant.target then
        organizer = organizer .. " · " .. display(assistant.target)
    end
    Theme.setText(self.detailCard.title, display(event.title))
    self.detailCover:set(
        addon.Art.eventSubject(event.kind, (event.location or "") .. " " .. (event.title or ""))
    )
    Theme.setTrail(self.detailBack, display(event.title))
    local color = View.kindColors[event.kind] or colors.gold
    Theme.setChip(self.detailChips[1], "gold", L.calendarKinds[event.kind])
    self.detailChips[1].label:SetTextColor(unpack(color))
    local state, style
    if event.cancelled then
        state, style = L.calendarStateCancelled, "red"
    elseif at > event.cutoff then
        state, style = L.calendarStateClosed, "grey"
    else
        state, style = L.calendarStateOpen, "green"
    end
    Theme.setChip(self.detailChips[2], style, state)
    local following = self.service:following(record, at)
    self.detailChips[3]:SetShown(#following > 1)
    if #following > 1 then
        Theme.setChip(self.detailChips[3], "sky", L.calendarSeriesChip:format(#following))
        -- In a narrow window the series is told by its own button.
        local used = 12
        for _, chip in ipairs(self.detailChips) do
            used = used + chip:GetWidth()
        end
        local room = self.detailCard:GetWidth() or 0
        self.detailChips[3]:SetShown(room == 0 or used <= room - 2 * sizes.panelPadding)
    end
    local facts = {
        { L.calendarFactWhen, Date.formatRome(event.start) },
        { L.calendarFactDuration, L.calendarMinutes:format(event.duration) },
        { L.calendarFactOrganizer, organizer },
    }
    if event.location ~= "" then
        facts[#facts + 1] = { L.calendarLocation, display(event.location) }
    end
    if event.minimum > 0 or event.maximum > 0 then
        facts[#facts + 1] = {
            L.calendarFactLevel,
            ("%s–%s"):format(
                event.minimum > 0 and event.minimum or "1",
                event.maximum > 0 and event.maximum or "—"
            ),
        }
    end
    if not event.cancelled and at <= event.cutoff then
        facts[#facts + 1] = { L.calendarFactCutoff, Date.formatRome(event.cutoff) }
    end
    for index, fact in ipairs(self.facts) do
        local value = facts[index]
        fact.key:SetShown(value ~= nil)
        fact.value:SetShown(value ~= nil)
        if value then
            Theme.setText(fact.key, value[1])
            Theme.setText(fact.value, value[2])
        end
    end
    local notes = {}
    if event.tanks + event.healers + event.damage > 0 and not Event.reserving(event, at) then
        notes[#notes + 1] = L.calendarQuotaReleased
    end
    if event.description ~= "" then
        notes[#notes + 1] = display(event.description)
    end
    local answers = self:discordNotes(record, notes)
    local info = self.detailText:GetParent()
    local top = 34 + #facts * 26 + 6
    self.detailText:ClearAllPoints()
    self.detailText:SetPoint("TOPLEFT", 0, -top)
    self.detailText:SetPoint("RIGHT")
    self.detailText:SetText(table.concat(notes, "\n"))
    local block = self.discordFacts
    block:setFacts(answers)
    if #notes > 0 then
        top = top + math.ceil(self.detailText:GetStringHeight() or 0) + 12
    end
    block:SetPoint("TOPLEFT", 0, -top)
    -- Without the room for all of them the answers would be cut halfway.
    local bottom, space = top + block:arrange(math.max(1, info:GetWidth() or 1)), info:GetHeight() or 0
    if space > 0 and bottom > space then
        block:Hide()
        self.detailText:SetPoint("BOTTOM")
    end
    -- Signup panel.
    Theme.setText(self.seats, ("%d/%d"):format(seated, event.capacity))
    Theme.setText(self.seatsCaption, L.calendarSeatsCaption)
    setPips(self.detailPips, event, counts)
    local active = not event.cancelled and at < event.start + event.duration * 60
    local manage = active and self.service:canAct(event, true)
    self.signup.count:SetText(mine and L.calendarStates[mine] or "")
    self.role:SetShown(active)
    self.roleCaption:SetShown(active)
    local inner = (self:size() >= 700 and 280 or 240) - 2 * sizes.panelPadding - 20
    self.signupContent:SetWidth(inner)
    Theme.layoutChoices(self.role, inner)
    Theme.selectChoice(self.role, self.roleIndex)
    for _, control in ipairs(self.role.buttons) do
        control:SetEnabled(active)
    end
    self.rsvp:SetShown(active)
    self.rsvpCaption:SetShown(active)
    local own = record.responses[self.core.character]
    local level = members[self.core.character] and members[self.core.character].level
    for index, code in ipairs(Event.rsvps) do
        -- After the deadline the answer already given may still change its role.
        local open = at <= event.cutoff or (own ~= nil and own.status == code)
        self.rsvp.buttons[index]:SetEnabled(
            active and (code == "N" or (open and Event.eligible(event, level))) or false
        )
    end
    Theme.layoutChoices(self.rsvp, inner)
    local selected
    for index, code in ipairs(Event.rsvps) do
        if own and own.status == code then
            selected = index
        end
    end
    Theme.selectChoice(self.rsvp, selected)
    self.edit:SetShown(manage == true)
    self.endNow:SetShown(self.service:canEndNow(event, at, true) == true)
    -- An event that is over or cancelled can still be deleted.
    local removable = manage or self.service:canRemove(event)
    self.cancel:SetShown(removable == true)
    local series = manage and #following > 1 and #self.service:following(record, at, true, true) or 0
    self.cancelSeries:SetShown(series > 1)
    -- Stack the action buttons from the bottom, skipping hidden ones.
    self.cancel:ClearAllPoints()
    if series > 1 then
        self.cancel:SetPoint("BOTTOMLEFT", self.cancelSeries, "TOPLEFT", 0, 8)
    else
        self.cancel:SetPoint("BOTTOMLEFT")
    end
    self.participants:ClearAllPoints()
    self.endNow:ClearAllPoints()
    self.endNow:SetPoint("LEFT", self.participants, "RIGHT", 8, 0)
    if removable then
        self.participants:SetPoint("BOTTOMLEFT", self.cancel, "TOPLEFT", 0, 8)
    elseif series > 1 then
        self.participants:SetPoint("BOTTOMLEFT", self.cancelSeries, "TOPLEFT", 0, 8)
    else
        self.participants:SetPoint("BOTTOMLEFT")
    end
    local width = self:size()
    local signupWidth = width >= 700 and 280 or 240
    self.signup:SetWidth(signupWidth)
    local half = math.floor((signupWidth - 2 * sizes.panelPadding - 8) / 2)
    for _, control in ipairs({ self.participants, self.endNow, self.cancel, self.edit }) do
        control:SetWidth(half)
    end
    local rows = 1 + (removable and 1 or 0) + (series > 1 and 1 or 0)
    local upper = self.signupScroll
    upper:SetPoint("BOTTOMRIGHT", -20, rows * 38 + 4)
    local room = upper:GetHeight() or 0
    local bar = upper.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(room > 0 and room < 176)
    end
end

--- Who answered on Discord, by answer (list of Facts). The answers count only
--- once confirmed in game: a remark for the player's own goes to `notes`.
function View:discordNotes(record, notes)
    local event, names, order, own = record.current, {}, {}, nil
    self.core.discord:touch()
    for _, row in ipairs(self.core.discord:answers(event.owner .. ":" .. event.id)) do
        local member = row.member
        if not names[row.state] then
            names[row.state] = {}
            order[#order + 1] = row.state
        end
        table.insert(names[row.state], display(member and member.target or row.name))
        if member and member.guid == self.core.character then
            own = row.state
        end
    end
    local facts = { #order > 0 and { title = L.discordAnswers } or nil }
    for _, state in ipairs(order) do
        facts[#facts + 1] = { L.calendarStates[state], table.concat(names[state], ", ") }
    end
    if own and not record.responses[self.core.character] and not event.cancelled then
        table.insert(notes, 1, L.discordConfirm:format(L.calendarStates[own]))
    end
    return facts
end

function View:refreshLineup(record, at)
    local lineup, seats = self.service:lineup(record)
    local members = self.core.roster.members
    local _, height = self:size()
    local size =
        math.max(1, math.min(#self.members, math.floor((height - 34 - 22 - 34 - 24 - 84) / sizes.row)))
    local total
    self.memberPage, total = pages(self.memberPage, #lineup, size)
    self.visibleMembers = {}
    local selected
    for _, row in ipairs(lineup) do
        if row.guid == self.selectedMember then
            selected = row
            break
        end
    end
    Theme.setTrail(self.lineupBack, display(record.current.title))
    self.lineupText:SetText(L.calendarLineupHeading:format(seats, record.current.capacity))
    for index, control in ipairs(self.members) do
        local row = index <= size and lineup[(self.memberPage - 1) * size + index] or nil
        self.visibleMembers[index] = row
        control:SetShown(row ~= nil)
        if row then
            local member = members[row.guid]
            local name = display(member.target or L.none)
            control:SetText(name)
            control.label:SetTextColor(unpack(colors.text))
            Theme.setChip(control.role, "sky", L.calendarRoles[row.role])
            Theme.setChip(control.state, statusChips[row.status] or "grey", L.calendarStates[row.status])
            Theme.stripeRow(control, index)
            Theme.selectRow(control, selected ~= nil and row.guid == selected.guid)
        end
    end
    Theme.setText(self.lineupEmpty, #lineup == 0 and L.calendarEmptyLineup or "")
    self.lineupPage:SetText(total > 1 and ("%d / %d"):format(self.memberPage, total) or "")
    self.memberPrev:SetEnabled(self.memberPage > 1)
    self.memberNext:SetEnabled(self.memberPage < total)
    self.memberPrev:SetShown(total > 1)
    self.memberNext:SetShown(total > 1)
    local event = record.current
    local canManage = not event.cancelled
        and at < event.start + event.duration * 60
        and self.service:canAct(event, true)
    local response = selected and record.responses[selected.guid]
    for _, control in ipairs(self.lineupActions) do
        control:SetShown(canManage == true and selected ~= nil)
        control:SetEnabled(response ~= nil and (response.status == "C" or response.status == "R"))
    end
    self.invite:SetShown(canManage == true and selected ~= nil and selected.guid ~= self.core.character)
    self.invite:SetEnabled(selected ~= nil and selected.status == "C" and not self.core.platform:inCombat())
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at and self.service:ready()
    if self.character ~= self.core.character or self.core.state == "denied" then
        self.screen, self.key, self.message, self.character = "board", nil, nil, self.core.character
    end
    local record
    if ready and (self.screen == "detail" or self.screen == "lineup") then
        record = self.service:get(self.key)
        if not record then
            self.screen = "board"
            self.confirm:Hide()
        end
    end
    self.board:SetShown(ready and self.screen == "board" or false)
    self:showBuilt(ready and self.screen or nil)
    if not ready then
        self.status:SetText(L.unavailable)
        return
    end
    -- Changes arrive by themselves: the page only asks for what was missed.
    local now = self.core.platform:time()
    if now and now >= (self.nextAsk or 0) then
        self.nextAsk = now + 300
        self.service:touch()
    end
    if self.screen == "board" then
        self:refreshBoard(at)
    elseif self.screen == "detail" then
        self:refreshDetail(record, at)
    elseif self.screen == "lineup" then
        self:refreshLineup(record, at)
    else
        self.form:refresh()
    end
    self.status:SetText(self.message and L[self.message] or "")
end
