local _, addon = ...
-- The panel beside the month: the events of the chosen day, those of the game
-- too, with the role that is missing, and the next ones after it.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, hex = Theme.colors, Theme.hex
local display = Widgets.display
local Date, Event, Words = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWords
local View = addon.CalendarView
local bold, kindOf, listed = View.ui.bold, View.ui.kindOf, View.ui.listed
local buildPips, setPips, statusChips = View.ui.buildPips, View.ui.setPips, View.ui.statusChips
local pipsLayout = View.ui.pipsLayout
local gameColor = View.gameColor
local warning = hex("#E6A090")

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

local roleBits = { T = 1, H = 2, D = 4 }

--- The first role still short of its reserved seats, and how many; only among
--- `roles` (a mask, as in Groups:myRoles) when it is given.
local function missingRole(event, counts, at, roles)
    if not Event.reserving(event, at) then
        return nil
    end
    local quotas = Event.quotas(event)
    for _, role in ipairs({ "H", "T", "D" }) do
        local quota = quotas[role]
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
    view.title = listed(event)
    view.color = View.kindColors[kind] or colors.gold
    local kindName = Theme.colored(L.calendarKinds[kind], view.color)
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
    local seats = self.service:seating(row.record, at)
    view.counts, view.event, view.mine = seats.counts, event, seats.mine
    view.missing = Words.missing(event, seats, at)
    view.taken = L.calendarSeatsShort:format(seats.seated, event.capacity)
    local role, short = missingRole(event, seats.counts, at)
    if role and not event.cancelled then
        view.warn = (short == 1 and L.calendarMissingOne or L.calendarMissing):format(
            (Words.people({ [role] = short }))
        )
        local member = self.core.roster.members[self.core.character]
        if not seats.mine and at <= event.cutoff and member and Event.eligible(event, member.level) then
            view.join = missingRole(event, seats.counts, at, self.core.groups:myRoles())
        end
    end
    return view
end

-- The hour of a row in the day, in minutes: the events of the game only have that.
local function minuteOf(row)
    if row.native then
        return row.native.hour * 60 + row.native.minute
    end
    local _, _, _, hour, minute = Date.parts(Date.toRome(row.record.current.start))
    return hour * 60 + minute
end

--- The events of the guild and of the game on one day, by the clock; then the
--- names of the latter, what to say about them and whether the client is still
--- reading them.
function View:dayRows(day, at)
    local rows = self:entries(Date.fromRome(day), Date.fromRome(day + Date.day) or 4294967296)
    local game, partial, loading = self:gameRows(day, at)
    local remark
    if loading then
        remark = L.calendarGameLoading
    elseif self.nativeEnabled and not game then
        remark = L.calendarGameUnavailable
    elseif partial then
        remark = L.calendarGamePartial
    end
    local names = {}
    for index, row in ipairs(game or {}) do
        rows[#rows + 1] = { native = row, key = "game" .. index }
        names[#names + 1] = display(row.title)
    end
    table.sort(rows, function(a, b)
        local left, right = minuteOf(a), minuteOf(b)
        return left < right or (left == right and a.key < b.key)
    end)
    return rows, table.concat(names, " · "), remark, loading
end

-- The width of the texts of an event, after its hour.
function View:roomOfEntry()
    return (self.side:GetWidth() or 250) - 27 - 59
end

--- What the panel shows of each row, with its height, and the first row of
--- each page: as many as fit in `room`.
function View:dayPages(rows, at, room)
    local views, starts, used = {}, { 1 }, 0
    for index, row in ipairs(rows) do
        local view = self:describe(row, at)
        local squares = view.counts and select(3, pipsLayout(view.event, self:roomOfEntry()))
        view.pips = squares and squares + 6 or 0
        view.height = 50 + view.pips + (view.warn and 18 or 0) + (view.native and 0 or 34)
        if used > 0 and used + view.height > room then
            starts[#starts + 1], used = index, 0
        end
        used = used + view.height
        views[index] = view
    end
    return views, starts
end

--- What there is to say about the day: alone in an empty panel, or a remark on
--- the events of the game above the next ones.
function View:drawDayStatus(remark, reading, empty)
    self.agendaLoader:set(reading and L.calendarGameLoading or nil)
    local status = self.agendaStatus
    Theme.setText(status, reading and "" or remark or (empty and L.calendarEmpty or ""))
    status:ClearAllPoints()
    if remark then
        status:SetPoint("BOTTOMLEFT", self.upcomingRule, "TOPLEFT", 0, 8)
        status:SetPoint("RIGHT", self.sideBody, "RIGHT")
    else
        status:SetPoint("TOPLEFT", 0, -12)
        status:SetPoint("TOPRIGHT", 0, -12)
    end
end

--- One event of the day: hour, title with the player's own state, kind and
--- place, seats, the missing role and the button.
function View:drawEntry(entry, view)
    Theme.setText(entry.time, view.time)
    entry.time:SetTextColor(unpack(view.native and gameColor or colors.text))
    entry.bar:SetColorTexture(unpack(view.color))
    Theme.setText(entry.title, view.title)
    entry.title:SetTextColor(unpack(view.native and hex("#BFE0FF") or colors.text))
    entry.chip:SetShown(view.mine ~= nil)
    if view.mine then
        Theme.setChip(entry.chip, statusChips[view.mine] or "grey", L.calendarOwn[view.mine])
    end
    local chipWidth = view.mine and entry.chip:GetWidth() + 6 or 0
    local room = self:roomOfEntry() - chipWidth
    Theme.fitText(entry.title, view.title, "body", room)
    entry.title:SetWidth(math.max(40, math.min(Theme.textWidth(entry.title, 7) + 2, room)))
    Theme.setText(entry.meta, view.meta)
    -- The lines under the first two, each only when there is something to say.
    local y = -48
    if not entry.pips and view.counts and Event.reserved(view.event) > 0 then
        entry.pips = buildPips(entry)
    end
    if entry.pips then
        entry.pips:SetShown(view.pips > 0)
        if view.pips > 0 then
            setPips(entry.pips, view.event, view.counts, self:roomOfEntry())
            entry.pips:ClearAllPoints()
            entry.pips:SetPoint("TOPLEFT", 59, y - 2)
            y = y - view.pips
        end
    end
    entry.warn:SetShown(view.warn ~= nil)
    if view.warn then
        entry.warn:ClearAllPoints()
        entry.warn:SetPoint("TOPLEFT", 59, y)
        Theme.setText(entry.warn, view.warn)
        y = y - 18
    end
    entry.action:SetShown(not view.native)
    if not view.native then
        entry.action:ClearAllPoints()
        entry.action:SetPoint("TOPLEFT", 59, y - 2)
        Theme.styleButton(entry.action, view.join and "primary" or "secondary")
        local caption = view.join and L.calendarJoinAs:format(L.calendarRoles[view.join]) or L.calendarDetails
        Theme.setText(entry.action, caption)
        -- Up to the edge of the panel, past the margin of the texts.
        local most = self:roomOfEntry() + 12
        Theme.buttonFont(entry.action, Theme.fitText(entry.action.label, caption, "button", most - 12))
        entry.action:SetWidth(math.min(most, math.ceil(Theme.textWidth(entry.action.label, 7)) + 24))
    end
end

--- The rows from `first` to `last`, one under the other.
function View:drawEntries(views, first, last)
    self.sideVisible = {}
    local y = 0
    for index = 1, math.max(#self.agendaEntries, last - first + 1) do
        local entry = self.agendaEntries[index] or self:buildEntry(index)
        self.agendaEntries[index] = entry
        local view = first + index - 1 <= last and views[first + index - 1] or nil
        self.sideVisible[index] = view
        entry:SetShown(view ~= nil)
        if view then
            entry:ClearAllPoints()
            entry:SetPoint("TOPLEFT", 0, y)
            entry:SetPoint("TOPRIGHT", 0, y)
            entry:SetHeight(view.height)
            y = y - view.height
            self:drawEntry(entry, view)
        end
    end
end

--- The next events after this day, where the panel has room for them.
function View:refreshUpcoming(day, at, room)
    local rows = {}
    if room then
        rows = self:entries(Date.fromRome(day + Date.day) or 4294967296, at + Event.horizon + 1)
    end
    self.upcomingTitle:SetShown(#rows > 0)
    self.upcomingRule:SetShown(#rows > 0)
    for index, line in ipairs(self.upcoming) do
        local row = rows[index]
        line:SetShown(row ~= nil)
        if row then
            local event = row.record.current
            local moment = Words.sentence(Words.shortMoment(event.start, at))
            Theme.fitText(line, L.calendarUpcomingRow:format(moment, listed(event)), "meta")
        end
    end
end

function View:refreshSide(day, at, height)
    local today = Date.midnight(Date.toRome(at))
    local _, _, _, _, _, weekday = Date.parts(day)
    Theme.setText(self.sideKicker, day == today and L.calendarTodayKicker or L.calendarWeekdays[weekday])
    Theme.setText(self.sideTitle, Words.sentence(Words.date(day)))
    local rows, game, remark, loading = self:dayRows(day, at)
    Theme.setText(self.sideSub, game)
    self:drawDayStatus(remark, loading and #rows == 0, #rows == 0)
    -- Entries fill the panel above the upcoming footer, page by page.
    -- A short panel drops the upcoming footer before it squeezes an entry.
    local footer = height - 64 - 8 >= 70 + 120
    local views, starts = self:dayPages(rows, at, height - 64 - 8 - (footer and 70 or 0))
    self.sidePage = math.max(1, math.min(self.sidePage, #starts))
    self.sidePrev:SetShown(#starts > 1)
    self.sideNext:SetShown(#starts > 1)
    self.sideTitle:SetPoint("RIGHT", #starts > 1 and -64 or -10, 0)
    -- Beside the two arrows a narrow panel has room for the short date only.
    local room = (self.side:GetWidth() or 0) - 14 - (#starts > 1 and 64 or 10)
    if room > 0 and Theme.textWidth(self.sideTitle, 9) > room then
        Theme.setText(self.sideTitle, Words.sentence(Words.shortDate(day, at)))
    end
    self.sidePrev:SetEnabled(self.sidePage > 1)
    self.sideNext:SetEnabled(self.sidePage < #starts)
    self:drawEntries(views, starts[self.sidePage], (starts[self.sidePage + 1] or #views + 1) - 1)
    self:refreshUpcoming(day, at, footer)
end
