local _, addon = ...
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local View = {}
View.__index = View
addon.CalendarView = View

local function button(parent, label, width, x, y, handler)
    local control = Widgets.button(parent, label, width, handler)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function label(parent, y)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 0, y)
    text:SetPoint("TOPRIGHT", -4, y)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    return text
end

local function frame(parent)
    local child = CreateFrame("Frame", nil, parent)
    child:SetAllPoints()
    return child
end

local function display(text)
    return Widgets.display(text)
end

local function shortDate(at)
    return Date.format(at):sub(1, 10)
end

local function pages(page, length, size)
    local total = math.max(1, math.ceil(length / size))
    return math.min(total, math.max(1, page)), total
end

function View.new(core, parent, heading, openCompetition)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -21, 10)
    local self = setmetatable({
        core = core,
        service = core.calendar,
        parent = parent,
        openCompetition = openCompetition,
        pane = pane,
        screen = "board",
        mode = "month",
        page = 1,
        memberPage = 1,
        roleIndex = 3,
    }, View)
    self:buildBoard()
    self:buildOffline()
    self:buildDetail()
    self:buildLineup()
    self.form = addon.CalendarForm.new(self)
    self.status = label(pane, -311)
    return self
end

function View:buildBoard()
    local board = frame(self.pane)
    self.board = board
    self.modes = {}
    for index, mode in ipairs({ "month", "week", "list" }) do
        self.modes[mode] = Theme.tab(board, L.calendarModes[mode], index == 3 and 112 or 89, function()
            self.mode, self.day, self.page, self.message = mode, nil, 1, nil
            self:refresh()
        end)
        self.modes[mode]:SetPoint("TOPLEFT", (index - 1) * 94, 0)
    end
    self.create = Theme.primaryButton(board, L.calendarNew, 145, function()
        self:openForm()
    end)
    self.create:SetHeight(26)
    self.create:SetPoint("TOPRIGHT")
    self.previous = button(board, L.calendarPrev, 91, 0, -30, function()
        self:move(-1)
    end)
    self.next = button(board, L.calendarNext, 91, 96, -30, function()
        self:move(1)
    end)
    button(board, L.calendarToday, 82, 191, -30, function()
        self.focus, self.day, self.page = nil, nil, 1
        self:refresh()
    end)
    self.reminders = button(board, "", 164, 282, -30, function()
        self.service:cycleReminders()
        self:refresh()
    end)
    self.boardCaption = label(board, -65)
    self.nativeToggle = button(board, L.calendarShowGame, 186, 0, -277, function()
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
        self.nativeCache, self.message, self.page = nil, nil, 1
        self:refresh()
    end)
    board:SetScript("OnEvent", function()
        self.nativeCache = nil
        if board:IsShown() and self.pane:IsShown() then
            self:refresh()
        end
    end)
    self.grid, self.rows = frame(board), frame(board)
    self.cells, self.eventButtons, self.weekdayHeaders = {}, {}, {}
    self.agendaHeading = label(self.rows, -65)
    self.agendaStatus = label(self.rows, -106)
    self.agendaLoader = addon.LoadingView.new(self.rows)
    self.agendaLoader.pane:SetPoint("TOPLEFT", 2, -95)
    self.agendaLoader.pane:SetPoint("TOPRIGHT", -4, -95)
    self.agendaLoader.pane:SetHeight(108)
    for column, weekday in ipairs(L.calendarWeekdays) do
        local header = self.grid:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        header:SetText(weekday)
        self.weekdayHeaders[column] = header
    end
    for index = 1, 42 do
        self.cells[index] = button(
            self.grid,
            "",
            58,
            (index - 1) % 7 * 62,
            -107 - math.floor((index - 1) / 7) * 27,
            function()
                local day = self.dates[index]
                if day then
                    self.day, self.page = day, 1
                    self:refresh()
                end
            end
        )
    end
    for index = 1, 6 do
        self.eventButtons[index] = Theme.button(self.rows, "", 440, 24, function()
            local row = self.visible[index]
            if row and row.competition then
                self.openCompetition(row.key)
            elseif row and not row.native then
                self:openEvent(row.key)
            end
        end)
        self.eventButtons[index]:SetPoint("TOPLEFT", 0, -88 - (index - 1) * 27)
    end
    self.pageCaption = label(self.rows, -281)
    self.listPrev = button(self.rows, "‹", 36, 0, -276, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.listNext = button(self.rows, "›", 36, 0, -276, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.listNext:ClearAllPoints()
    self.listNext:SetPoint("TOPRIGHT", -4, -276)
    self.listPrev:ClearAllPoints()
    self.listPrev:SetPoint("RIGHT", self.listNext, "LEFT", -5, 0)
end

-- Changes made while the member was offline, listed in place of the agenda
-- until each one is opened from here or the box is dismissed.
local offlineRows = 5

function View:buildOffline()
    local box = Theme.plate(self.board)
    box:SetPoint("TOPLEFT", 0, -62)
    box:SetPoint("TOPRIGHT", -4, -62)
    box:SetHeight(64 + offlineRows * 27)
    box:EnableMouse(true)
    self.offline = box
    self.offlineTitle = Theme.label(box, "GameFontNormal", Theme.colors.gold)
    self.offlineTitle:SetPoint("TOPLEFT", 10, -10)
    self.offlineTitle:SetPoint("TOPRIGHT", -10, -10)
    self.offlineButtons = {}
    for index = 1, offlineRows do
        local control = Theme.button(box, "", 400, 24, function()
            local row = self.offlineVisible and self.offlineVisible[index]
            if row then
                self.service:dismissOffline(row.key)
                self:openEvent(row.key)
            end
        end)
        Widgets.span(control, box, 10, -30 - (index - 1) * 27, 10)
        self.offlineButtons[index] = control
    end
    self.offlineMore = Theme.label(box, "GameFontHighlightSmall", Theme.colors.muted)
    self.offlineMore:SetPoint("BOTTOMLEFT", 10, 12)
    self.offlineDismiss = button(box, L.calendarOfflineDismiss, 96, 0, 0, function()
        self.service:dismissOffline()
        self:refresh()
    end)
    self.offlineDismiss:ClearAllPoints()
    self.offlineDismiss:SetPoint("BOTTOMRIGHT", -10, 6)
end

--- Fill the offline box; returns whether it is shown.
function View:refreshOffline()
    local rows = self.service:offlineChanges()
    local shown = #rows > 0
    self.offline:SetShown(shown)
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
    self.offlineMore:SetText(rest > 0 and L.calendarOfflineMore:format(rest) or "")
    return true
end

function View:buildDetail()
    local detail = frame(self.pane)
    self.detail, self.detailText = detail, label(detail, -39)
    button(detail, L.calendarBack, 103, 0, 0, function()
        self:openBoard()
    end)
    self.edit = button(detail, L.calendarEdit, 91, 111, 0, function()
        self:openForm(self.service:get(self.key))
    end)
    self.cancel = button(detail, L.calendarCancel, 128, 209, 0, function()
        local record = self.service:get(self.key)
        if self.awaitingCancel then
            self.awaitingCancel = nil
            self:result(self.service:cancel(record))
        else
            self.awaitingCancel = true
            self:refresh()
        end
    end)
    self.cancelSeries = button(detail, L.calendarCancelSeries, 210, 0, -232, function()
        local record = self.service:get(self.key)
        if self.awaitingSeries then
            self.awaitingSeries = nil
            self:result(self.service:cancelFollowing(record))
        else
            self.awaitingSeries = true
            self:refresh()
        end
    end)
    self.cancelSeries:ClearAllPoints()
    self.cancelSeries:SetPoint("TOPRIGHT", -4, -232)
    button(detail, L.calendarParticipants, 96, 344, 0, function()
        self.screen, self.memberPage, self.selectedMember, self.message = "lineup", 1, nil, nil
        self:refresh()
    end)
    self.role = button(detail, "", 143, 0, -232, function()
        self.roleIndex = self.roleIndex % #Event.roles + 1
        self:refresh()
    end)
    self.rsvp = {}
    for index, code in ipairs(Event.rsvps) do
        self.rsvp[code] = button(detail, L.calendarStates[code], 106, (index - 1) * 111, -260, function()
            self:result(self.service:respond(self.service:get(self.key), code, Event.roles[self.roleIndex]))
        end)
    end
end

function View:buildLineup()
    local lineup = frame(self.pane)
    self.lineup, self.lineupText = lineup, label(lineup, -38)
    button(lineup, L.calendarBack, 103, 0, 0, function()
        self:openEvent(self.key)
    end)
    self.members = {}
    for index = 1, 7 do
        local control = Theme.button(lineup, "", 436, 25, function()
            local row = self.visibleMembers[index]
            if row then
                self.selectedMember, self.message = row.guid, nil
                self:refresh()
            end
        end)
        Widgets.span(control, lineup, 0, -66 - (index - 1) * 27, 0)
        self.members[index] = control
        local detail = Theme.label(control, "GameFontHighlightSmall", Theme.colors.muted)
        detail:SetPoint("RIGHT", -12, 0)
        detail:SetJustifyH("RIGHT")
        control.label:ClearAllPoints()
        control.label:SetPoint("LEFT", 10, 0)
        control.label:SetPoint("RIGHT", detail, "LEFT", -10, 0)
        control.memberDetail = detail
    end
    self.memberPrev = button(lineup, L.calendarPrev, 86, 0, -256, function()
        self.memberPage = self.memberPage - 1
        self:refresh()
    end)
    self.memberNext = button(lineup, L.calendarNext, 86, 95, -256, function()
        self.memberPage = self.memberPage + 1
        self:refresh()
    end)
    self.lineupPage = label(lineup, -261)
    self.lineupPage:SetPoint("TOPLEFT", 190, -261)
    self.lineupActions = {}
    for index, option in ipairs({
        { "P", L.calendarPromote },
        { "W", L.calendarWait },
        { "A", L.calendarAuto },
    }) do
        self.lineupActions[index] = button(lineup, option[2], 103, (index - 1) * 108, -285, function()
            self:result(self.service:decide(self.service:get(self.key), self.selectedMember, option[1]))
        end)
    end
    self.invite = Theme.primaryButton(lineup, L.calendarInvite, 142, function()
        self:result(self.service:invite(self.service:get(self.key), self.selectedMember))
    end)
    self.invite:SetPoint("TOPRIGHT", 0, -276)
end

function View:result(key)
    self.message = key
    self:refresh()
end

function View:openBoard()
    self.screen, self.message, self.awaitingCancel, self.awaitingSeries = "board", nil, nil, nil
    self:refresh()
end

function View:openEvent(key)
    self.screen, self.key, self.message, self.awaitingCancel, self.awaitingSeries =
        "detail", key, nil, nil, nil
    local record = self.service:get(key)
    local own = record and record.responses[self.core.character]
    self.roleIndex = 3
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
        self.screen, self.message, self.awaitingCancel, self.awaitingSeries = "form", nil, nil, nil
        self.form:open(record, at, self.day)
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
    self.day, self.page = nil, 1
    self:refresh()
end

function View:entries(first, finish)
    local rows = self.service:list(first, finish)
    for _, entry in ipairs(self.core.competitions:calendarRows(first, finish)) do
        rows[#rows + 1] = entry
    end
    table.sort(rows, function(a, b)
        local left, right = a.record.current.start, b.record.current.start
        return left < right or (left == right and a.key < b.key)
    end)
    return rows
end

function View:refreshGrid(at, width)
    if self.gridWidth ~= width then
        self.gridWidth = width
        local columnWidth = math.floor(width / 7)
        for column, header in ipairs(self.weekdayHeaders) do
            header:ClearAllPoints()
            header:SetPoint("TOP", self.grid, "TOPLEFT", (column - 0.5) * columnWidth - 3, -89)
        end
        for index, cell in ipairs(self.cells) do
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", (index - 1) % 7 * columnWidth, -107 - math.floor((index - 1) / 7) * 27)
            cell:SetWidth(columnWidth - 5)
        end
    end
    local first, limit = Date.month(self.focus, 0), Date.month(self.focus, 1)
    local year, month = Date.parts(first)
    self.boardCaption:SetText(L.calendarMonthHeading:format(L.calendarMonths[month], year))
    local counts, selected = {}, {}
    for _, row in ipairs(self:entries(Date.fromRome(first), limit and Date.fromRome(limit) or 4294967296)) do
        local event = row.record.current
        local day = Date.midnight(Date.toRome(event.start))
        if not event.cancelled then
            counts[day] = (counts[day] or 0) + 1
        end
        if day == self.day then
            selected[#selected + 1] = row
        end
    end
    local gridStart = Date.week(first)
    self.dates = {}
    local today = Date.midnight(Date.toRome(at))
    for index, cell in ipairs(self.cells) do
        local day = gridStart + (index - 1) * Date.day
        local inside = day >= first and (not limit or day < limit)
        cell:SetShown(inside)
        if inside then
            self.dates[index] = day
            local _, _, dayNumber = Date.parts(day)
            local count = counts[day]
            local text = count and L.calendarDayCount:format(dayNumber, count) or tostring(dayNumber)
            cell:SetText(day == today and "|cff9be3bc" .. text .. "|r" or text)
            local colors = addon.Theme.colors
            cell.fill:SetColorTexture(unpack(day == self.day and colors.selected or colors.surface))
        end
    end
    return selected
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

function View:refreshList(first, finish, month, at, selected)
    local entries = selected or self:entries(Date.fromRome(first), Date.fromRome(finish))
    local game, partial, loading
    local dayStatus
    if month then
        game, partial, loading = self:gameRows(first, at)
        self.agendaHeading:SetText(shortDate(first))
        if loading then
            dayStatus = L.calendarGameLoading
        elseif self.nativeEnabled and not game then
            dayStatus = L.calendarGameUnavailable
        elseif partial then
            dayStatus = L.calendarGamePartial
        end
        for index, row in ipairs(game or {}) do
            entries[#entries + 1] = { native = row, key = "game" .. index }
        end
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
    end
    self.agendaHeading:SetShown(month)
    local reading = loading and #entries == 0
    self.agendaLoader:set(reading and L.calendarGameLoading or nil)
    self.agendaStatus:SetText(reading and "" or dayStatus or (#entries == 0 and L.calendarEmpty or ""))
    self.agendaStatus:ClearAllPoints()
    self.agendaStatus:SetPoint("TOPLEFT", 2, dayStatus and -249 or -101)
    self.agendaStatus:SetPoint("TOPRIGHT", -4, dayStatus and -249 or -101)
    local total
    self.page, total = pages(self.page, #entries, #self.eventButtons)
    self.visible = {}
    for index, control in ipairs(self.eventButtons) do
        local row = entries[(self.page - 1) * #self.eventButtons + index]
        self.visible[index] = row
        control:SetShown(row ~= nil)
        if row and row.native then
            local gameEvent = row.native
            control:SetText(
                L.calendarGameRow:format(gameEvent.hour, gameEvent.minute, display(gameEvent.title))
            )
            control:SetEnabled(false)
        elseif row then
            local event = row.record.current
            local name = event.cancelled and L.calendarCancelledRow:format(display(event.title))
                or display(event.title)
            local _, _, day, hour, minute, weekday = Date.parts(Date.toRome(event.start))
            control:SetText(
                month and L.calendarAgendaRow:format(hour, minute, name)
                    or L.calendarListRow:format(L.calendarWeekdays[weekday], day, hour, minute, name)
            )
            control:SetEnabled(true)
        end
        if row then
            control.label:SetTextColor(
                unpack(row.native and addon.Theme.colors.muted or addon.Theme.colors.text)
            )
        end
    end
    self.pageCaption:SetText(total > 1 and ("%d / %d"):format(self.page, total) or "")
    self.listPrev:SetShown(total > 1)
    self.listNext:SetShown(total > 1)
    self.listPrev:SetEnabled(self.page > 1)
    self.listNext:SetEnabled(self.page < total)
end

function View:refreshBoard(at)
    local today = Date.midnight(Date.toRome(at))
    self.focus = math.max(Date.day * 7, math.min(self.focus or today, 4294310400))
    for mode, control in pairs(self.modes) do
        control:SetEnabled(mode ~= self.mode)
        Theme.selectTab(control, mode == self.mode)
    end
    self.create:SetShown(self.service:canCreate("dungeon", self.core.character, true))
    self.reminders:SetText(
        L.calendarReminderMode:format(L.calendarReminderLabels[self.service:reminderMode()])
    )
    self.previous:SetShown(self.mode ~= "list")
    self.next:SetShown(self.mode ~= "list")
    local offline = self:refreshOffline()
    local month = self.mode == "month"
    self.grid:SetShown(month and not offline)
    self.rows:SetShown(not offline)
    self.boardCaption:SetShown(not offline)
    self.nativeToggle:SetShown(month and not offline)
    self.nativeToggle:SetText(self.nativeEnabled and L.calendarHideGame or L.calendarShowGame)
    local width = math.floor(self.parent:GetWidth() - Theme.sizes.contentLeft - 25)
    local gridWidth = math.floor(width * 0.53)
    if self.agendaLeft ~= (month and gridWidth + 10 or 0) then
        self.agendaLeft = month and gridWidth + 10 or 0
        self.rows:ClearAllPoints()
        self.rows:SetPoint("TOPLEFT", self.agendaLeft, 0)
        self.rows:SetPoint("BOTTOMRIGHT")
        for index, row in ipairs(self.eventButtons) do
            Widgets.span(row, self.rows, 0, -90 - (index - 1) * 27, 4)
        end
    end
    if month then
        self.day = self.day or self.focus
        local selected = self:refreshGrid(at, gridWidth)
        self:refreshList(self.day, self.day + Date.day, true, at, selected)
    elseif self.mode == "week" then
        local first = Date.week(self.focus)
        self.boardCaption:SetText(
            L.calendarWeekHeading:format(shortDate(first), shortDate(first + Date.day * 6))
        )
        self:refreshList(first, first + Date.day * 7, false, at)
    else
        self.boardCaption:SetText(L.calendarUpcoming)
        self:refreshList(today, Date.toRome(at + Event.horizon + 1), false, at)
    end
end

function View:refreshDetail(record, at)
    local event = record.current
    local lineup, seated = self.service:lineup(record, at)
    local members = self.core.roster.members
    local owner, assistant = members[event.owner], event.assistant and members[event.assistant]
    local organizer = display(owner.target or L.none)
    if assistant and assistant.target then
        organizer = organizer .. " · " .. display(assistant.target)
    end
    local state = L.calendarStates.none
    for _, row in ipairs(lineup) do
        if row.guid == self.core.character then
            state = L.calendarStates[row.status]
            break
        end
    end
    local lines = {
        display(event.title) .. " · " .. L.calendarKinds[event.kind],
        L.calendarEventWhen:format(Date.formatRome(event.start), event.duration),
        L.calendarOrganizer:format(organizer),
        L.calendarEventSeats:format(seated, event.capacity, state),
    }
    if event.location ~= "" then
        lines[#lines + 1] = L.calendarEventLocation:format(display(event.location))
    end
    if event.minimum > 0 or event.maximum > 0 then
        lines[#lines + 1] = L.calendarLevelRange:format(
            event.minimum > 0 and event.minimum or L.none,
            event.maximum > 0 and event.maximum or L.none
        )
    end
    if event.tanks + event.healers + event.damage > 0 and not Event.reserving(event, at) then
        lines[#lines + 1] = L.calendarQuotaReleased
    elseif event.tanks + event.healers + event.damage > 0 then
        lines[#lines + 1] = L.calendarQuotaSummary:format(
            event.tanks > 0 and event.tanks or L.none,
            event.healers > 0 and event.healers or L.none,
            event.damage > 0 and event.damage or L.none
        )
    end
    if event.cancelled then
        lines[#lines + 1] = L.calendarCancelled
    elseif at > event.cutoff then
        lines[#lines + 1] = L.calendarClosed
    else
        lines[#lines + 1] = L.calendarEventCutoff:format(Date.formatRome(event.cutoff))
    end
    local following = self.service:following(record, at)
    if #following > 1 then
        lines[#lines + 1] = L.calendarSeriesInfo:format(#following)
    end
    if event.description ~= "" then
        lines[#lines + 1] = display(event.description)
    end
    self.detailText:SetText(table.concat(lines, "\n"))
    local active = not event.cancelled and at < event.start + event.duration * 60
    local manage = active and self.service:canAct(event, true)
    self.edit:SetShown(manage == true)
    self.cancel:SetShown(manage == true)
    self.cancel:SetText(self.awaitingCancel and L.calendarCancelConfirm or L.calendarCancel)
    local series = manage and #following > 1 and #self.service:following(record, at, true, true) or 0
    self.cancelSeries:SetShown(series > 1)
    self.cancelSeries:SetText(
        self.awaitingSeries and L.calendarCancelSeriesConfirm:format(series) or L.calendarCancelSeries
    )
    self.role:SetShown(active)
    self.role:SetEnabled(active)
    self.role:SetText(L.calendarRole:format(L.calendarRoles[Event.roles[self.roleIndex]]))
    for code, control in pairs(self.rsvp) do
        control:SetShown(active)
        control:SetEnabled(
            active
                and (
                    code == "N"
                    or (at <= event.cutoff and Event.eligible(event, members[self.core.character].level))
                )
        )
    end
end

function View:refreshLineup(record, at)
    local lineup, seats = self.service:lineup(record)
    local members = self.core.roster.members
    local total
    self.memberPage, total = pages(self.memberPage, #lineup, #self.members)
    self.visibleMembers = {}
    local selected
    for _, row in ipairs(lineup) do
        if row.guid == self.selectedMember then
            selected = row
            break
        end
    end
    self.lineupText:SetText(L.calendarLineupHeading:format(seats, record.current.capacity))
    for index, control in ipairs(self.members) do
        local row = lineup[(self.memberPage - 1) * #self.members + index]
        self.visibleMembers[index] = row
        control:SetShown(row ~= nil)
        if row then
            local name = display(members[row.guid].target or L.none)
            local chosen = selected and row.guid == selected.guid
            Theme.setText(control, name)
            Theme.setText(
                control.memberDetail,
                L.calendarRoles[row.role] .. " · " .. L.calendarStates[row.status]
            )
            control.fill:SetColorTexture(unpack(chosen and Theme.colors.selected or Theme.colors.surface))
            control.label:SetTextColor(unpack(chosen and Theme.colors.gold or Theme.colors.text))
        end
    end
    self.lineupPage:SetText(
        #lineup == 0 and L.calendarEmptyLineup or ("%d / %d"):format(self.memberPage, total)
    )
    self.memberPrev:SetEnabled(self.memberPage > 1)
    self.memberNext:SetEnabled(self.memberPage < total)
    self.memberPrev:SetShown(total > 1)
    self.memberNext:SetShown(total > 1)
    self.lineupPage:SetShown(total > 1 or #lineup == 0)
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
        end
    end
    self.board:SetShown(ready and self.screen == "board" or false)
    self.detail:SetShown(ready and self.screen == "detail" or false)
    self.lineup:SetShown(ready and self.screen == "lineup" or false)
    self.form.frame:SetShown(ready and self.screen == "form" or false)
    if not ready then
        self.status:SetText(L.unavailable)
        return
    end
    self.service:touch()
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
