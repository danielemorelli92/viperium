local _, addon = ...
-- The agenda of the calendar, and the week: a row for each event with when it
-- is, who is missing and the answer of the player on a button that opens it.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, hex = Theme.colors, Theme.hex
local Date, Event, Words = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWords
local View = addon.CalendarView
local bold = View.ui.bold
local dimmed = hex("#9AA59C")

local mostRows, rowHeight, pagerHeight = 12, 52, 44
local whenLeft, barLeft, titleLeft, buttonWidth, inset = 10, 118, 130, 146, 10
local upper, lower = -9, -29
-- With less room who is missing takes the line of the place.
local wideFrom = 760

function View:buildAgenda(board)
    self.rows = Theme.area(board)
    self.listEmpty = addon.PageParts.notice(self.rows, "calendar", 40)
    self.eventButtons = {}
    self.listPager = addon.PageParts.pager(self.rows, function(step)
        self.page = self.page + step
        self:refresh()
    end)
    self.listPager.next:SetPoint("BOTTOMRIGHT", -Theme.sizes.panelPadding, 8)
    self.listPager.count:ClearAllPoints()
    self.listPager.count:SetPoint("BOTTOMLEFT", Theme.sizes.panelPadding, 12)
end

function View:buildRow(index)
    local function open()
        local entry = self.visible and self.visible[index]
        if entry then
            self:openRow(entry)
        end
    end
    local row = Theme.tableRow(self.rows, open)
    row:SetHeight(rowHeight)
    local function line(style, color, left, top)
        local text = Theme.text(row, style, color)
        text:SetWordWrap(false)
        text:SetPoint("TOPLEFT", left, top)
        return text
    end
    row.when = bold(line("body", colors.text, whenLeft, upper), 13)
    row.hour = line("meta", colors.muted, whenLeft, lower)
    row.when:SetWidth(barLeft - whenLeft - 4)
    row.hour:SetWidth(barLeft - whenLeft - 4)
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", barLeft, -7)
    row.bar:SetPoint("BOTTOMLEFT", barLeft, 7)
    row.bar:SetWidth(3)
    row.title = line("body", colors.text, titleLeft, upper)
    row.meta = line("meta", colors.muted, titleLeft, lower)
    row.answer = Theme.actionButton(row, "secondary", "", buttonWidth, open, 28)
    row.answer:SetPoint("RIGHT", -inset, 0)
    row.seats = Theme.text(row, "body", colors.muted)
    row.seats:SetPoint("RIGHT", row.answer, "LEFT", -10, 0)
    row.seats:SetWordWrap(false)
    self.eventButtons[index] = row
    return row
end

-- The words under the day and their color: the hour, or what became of it.
local function hourOf(event, at)
    if event.cancelled then
        return L.calendarStateCancelled:lower(), colors.dangerText
    elseif at >= (event.finish or Event.finish(event)) then
        return L.calendarStateOver:lower(), colors.muted
    elseif at >= event.start then
        return L.calendarStateRunning:lower(), colors.mint
    end
    return L.calendarAtHour:format(Words.hour(event.start)), colors.muted
end

-- What the button of a row says and how it looks.
function View:buttonOf(row, view, at)
    if row.competition then
        return L.calendarOpenRace, "secondary"
    end
    local event, own = row.record.current, row.record.responses[self.core.character]
    if own then
        local style = view.mine == "C" and "chosen" or view.mine == "W" and "waiting" or "secondary"
        return Words.answer(event, view.mine or own.status, own.role, true), style
    end
    local member = self.core.roster.members[self.core.character]
    local asks = Event.live(event, at)
        and at <= event.cutoff
        and member
        and Event.eligible(event, member.level)
    return asks and L.calendarReply or L.calendarDetails, "secondary"
end

function View:drawRow(control, row, at, width)
    local view, event = self:describe(row, at), row.record.current
    local gone = event.cancelled or at >= (event.finish or Event.finish(event))
    local hour, color = hourOf(event, at)
    Theme.setText(control.when, Words.sentence(Words.shortDay(event.start)))
    Theme.setText(control.hour, hour)
    control.hour:SetTextColor(unpack(color))
    control.bar:SetColorTexture(unpack(view.color))
    Theme.setText(control.title, view.title)
    control.title:SetTextColor(unpack(gone and dimmed or colors.text))
    local caption, style = self:buttonOf(row, view, at)
    Theme.setText(control.answer.label, caption)
    Theme.styleButton(control.answer, style)
    local wide = width > wideFrom
    local missing = not gone and view.missing
    Theme.setText(control.meta, missing and not wide and missing or view.meta)
    control.meta:SetTextColor(unpack(missing and not wide and colors.goldTitle or colors.muted))
    control.seats:SetShown(wide)
    if wide then
        Theme.setText(control.seats, missing or not gone and view.taken or "")
        control.seats:SetTextColor(unpack(missing and colors.goldTitle or colors.muted))
    end
    for _, text in ipairs({ control.title, control.meta }) do
        text:SetPoint("RIGHT", wide and control.seats or control.answer, "LEFT", -6, 0)
    end
    Theme.fitText(control.meta, control.meta:GetText(), "meta")
end

function View:refreshList(first, finish, width, height)
    local entries = self:entries(Date.fromRome(first), Date.fromRome(finish) or 4294967296)
    local size = math.max(1, math.min(mostRows, math.floor((height - pagerHeight) / rowHeight)))
    local before
    self.page, before = self.listPager:set(self.page, #entries, size)
    self.visible = {}
    local at = self.core.platform:serverTime()
    for index = 1, math.max(#self.eventButtons, math.min(size, #entries)) do
        local row = index <= size and entries[before + index]
        local control = self.eventButtons[index] or self:buildRow(index)
        self.visible[index] = row or nil
        control:SetShown(row ~= nil and row ~= false)
        if row then
            Widgets.span(control, self.rows, 1, -4 - (index - 1) * rowHeight, 1)
            Theme.stripeRow(control, index)
            self:drawRow(control, row, at, width)
        end
    end
    self.listEmpty:say(#entries == 0 and L.calendarEmpty or nil)
end
