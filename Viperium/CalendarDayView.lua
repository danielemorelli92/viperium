local _, addon = ...
-- The panel beside the month: the events of the chosen day, those of the game
-- too, with the role that is missing, and the next ones after it.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, sizes, hex = Theme.colors, Theme.sizes, Theme.hex
local display = Widgets.display
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local View = addon.CalendarView
local bold, kindOf, listed = View.ui.bold, View.ui.kindOf, View.ui.listed
local buildPips, setPips, statusChips = View.ui.buildPips, View.ui.setPips, View.ui.statusChips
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
        if not mine and at <= event.cutoff and member and Event.eligible(event, member.level) then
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
            + (view.counts and Event.reserved(view.event) > 0 and 18 or 0)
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
            if not entry.pips and view.counts and Event.reserved(view.event) > 0 then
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
                    listed(event)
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
