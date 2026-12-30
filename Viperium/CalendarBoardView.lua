local _, addon = ...
-- The board of the calendar: toolbar, legend, the days of the month and the
-- changes made while the player was away. The rows of the week and of the agenda
-- are in CalendarAgendaView.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, sizes, hex = Theme.colors, Theme.sizes, Theme.hex
local Date, Event, Words = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWords
local View = addon.CalendarView
local frame, bold = View.ui.frame, View.ui.bold
local kindOf, listed = View.ui.kindOf, View.ui.listed
local gameColor = View.gameColor
local dimmed = hex("#9AA59C")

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
        -- The calendar opens again as it was last looked at.
        self.mode = self.modeOrder[index]
        self.core.settings.calendarMode = self.mode
        self.day, self.page, self.sidePage, self.message = nil, 1, 1, nil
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
        Theme.hint(control, function(button)
            return button.compact and button.caption or nil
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
-- The titles of a day: on the line of the hour, or below it on two lines when
-- there is the room. A narrow day has the hour alone.
local lineTop, lineStep, tallStep, tallest, narrowDay = 20, 18, 38, 44, 80

local function buildLine(cell, line)
    local row = CreateFrame("Frame", nil, cell)
    Theme.rectangle(row, { 0, 0, 0, 0.35 }):SetAllPoints()
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(3)
    row.time = Theme.text(row, "label", colors.gold)
    row.title = Theme.text(row, "label", colors.text)
    cell.lines[line] = row
    return row
end

-- Places the first `count` lines of a day in its cell.
local function placeLines(cell, count, width, height)
    local room = count > 0 and math.floor((height - lineTop) / count) or 0
    local narrow = width < narrowDay
    local tall = room >= tallStep and not narrow
    local step = tall and math.min(room, tallest) or lineStep
    if cell.placed == count and cell.step == step and cell.narrow == narrow then
        return
    end
    cell.placed, cell.step, cell.narrow = count, step, narrow
    for line = 1, count do
        local row = cell.lines[line]
        local top = -lineTop - (line - 1) * step
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 4, top)
        row:SetPoint("TOPRIGHT", -4, top)
        row:SetHeight(step - 2)
        row.time:ClearAllPoints()
        row.title:ClearAllPoints()
        if tall then
            row.time:SetPoint("TOPLEFT", 6, -1)
            row.title:SetPoint("TOPLEFT", 6, -13)
            row.title:SetPoint("BOTTOMRIGHT", -2, 1)
        else
            row.time:SetPoint("LEFT", 6, 0)
            row.title:SetPoint("LEFT", row.time, "RIGHT", 4, 0)
            row.title:SetPoint("RIGHT", -2, 0)
        end
        row.title:SetShown(not narrow)
        row.title:SetWordWrap(tall)
        row.title:SetJustifyV(tall and "TOP" or "MIDDLE")
    end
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
    self.grid = CreateFrame("Frame", nil, board)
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
    self:buildAgenda(board)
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
            control:SetText(
                L.calendarListRow:format(
                    Words.sentence(Words.shortDay(event.start)),
                    Words.hour(event.start),
                    listed(event)
                )
            )
        end
    end
    local rest = #rows - #self.offlineButtons
    self.offlineMore:SetText(
        rest == 1 and L.calendarOfflineMoreOne or rest > 1 and L.calendarOfflineMore:format(rest) or ""
    )
    return true
end

function View:entries(first, finish, everyKind)
    -- In order of time already: only the competitions have to find their place.
    local rows = self.service:list(first, finish)
    local races = self.core.competitions:calendarRows(first, finish)
    for _, entry in ipairs(races) do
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
    if #races > 0 then
        table.sort(rows, function(a, b)
            local left, right = a.record.current.start, b.record.current.start
            return left < right or (left == right and a.key < b.key)
        end)
    end
    return rows
end

--- Toolbar and legend placement; returns the top of the area below them.
function View:layoutBoard(width)
    local key = width .. ":" .. (self.create:IsShown() and 1 or 0) .. ":" .. self.mode
    if self.layoutKey == key then
        return self.boardTop
    end
    self.layoutKey = key
    self.todayButton:SetPoint("TOPLEFT", 0, 0)
    self.previous:SetPoint("TOPLEFT", 70, 0)
    self.next:SetPoint("TOPLEFT", 108, 0)
    self.boardCaption:ClearAllPoints()
    -- The agenda always starts today: it has nothing to turn.
    if self.mode == "list" then
        self.boardCaption:SetPoint("TOPLEFT", 0, -7)
    else
        self.boardCaption:SetPoint("LEFT", self.next, "RIGHT", 12, 0)
    end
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
    -- The legend is one row: full chips when they fit, swatches otherwise. The
    -- events of the game are beside the month alone.
    local chips, total = {}, 0
    for _, chip in ipairs(self.legend) do
        local shown = chip.key ~= "game" or self.mode == "month"
        chip:SetShown(shown)
        if shown then
            chips[#chips + 1] = chip
            setLegendCompact(chip, false)
            total = total + chip:GetWidth() + 6
        end
    end
    local compact = total - 6 > width
    local x = 0
    for _, chip in ipairs(chips) do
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
                    Theme.setText(row.title, listed(event))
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
            placeLines(cell, math.min(lines, #events), columnWidth, cellHeight)
            local rest = #events - lines
            Theme.setText(cell.more, rest > 0 and ("+%d"):format(rest) or "")
        end
    end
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
    for _, control in ipairs({ self.todayButton, self.previous, self.next }) do
        control:SetShown(self.mode ~= "list")
    end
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
            Words.shortDate(first, at),
            Words.shortDate(first + Date.day * 6, at)
        )
        self.boardCaption:SetText(Words.sentence(caption))
        self:refreshList(first, first + Date.day * 7, width, bodyHeight)
    else
        self.boardCaption:SetText(L.calendarUpcoming)
        self:refreshList(today, Date.toRome(at + Event.horizon + 1), width, bodyHeight)
    end
end
