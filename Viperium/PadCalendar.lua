local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Calendar, Parts, Words = addon.CalendarView, addon.PadParts, addon.CalendarWords
local Date, Event = addon.CalendarDate, addon.CalendarEvent

-- Eventi with the joystick: the next ones on the left, when, where and who is
-- missing on the right, and the answer at hand. There is only the agenda: month
-- and week are for who points at a day. The event, its answers and its form are
-- those of CalendarView.
local View = setmetatable({}, { __index = Calendar })
View.__index = View
addon.PadCalendar = View

local order = { "dungeon", "raid", "pvp", "progression", "social", "custom", "competition" }
local icons = { dungeon = "dungeon", raid = "dungeon", pvp = "tournaments", competition = "competitions" }
local comingShown = 4

local function moment(event, at)
    return Words.sentence(Words.shortMoment(event.start, at))
end

-- Who comes, first who leads the list, with the role of each.
local function coming(self, seats)
    local rows = {}
    for _, seat in ipairs(seats.lineup) do
        local member = seat.status == "C" and self.core.roster.members[seat.guid]
        if member and #rows < comingShown then
            rows[#rows + 1] = { "check", Widgets.memberName(member), L.calendarRoles[seat.role] }
        end
    end
    return rows[1] and { { L.padCalendar.coming, rows } } or nil
end

function View:sheetOf(row, view, at)
    local event, words = row.record.current, L.padCalendar
    local subject = addon.Art.eventSubject(event.kind, (event.location or "") .. " " .. event.title)
    if row.competition then
        return {
            title = view.title,
            text = L.calendarKinds.competition,
            subject = { file = addon.Art.competitionPicture(event.kind) },
            facts = { { L.calendarFactWhen, moment(event, at) } },
        }
    end
    local seats = self.service:seating(row.record, at)
    local facts = self:eventFacts(event)
    local own = row.record.responses[self.core.character]
    if own then
        table.insert(facts, 1, { words.answer, Words.answer(event, view.mine or own.status, own.role, true) })
    end
    facts[#facts + 1] = {
        view.missing and words.missing or words.seats,
        view.missing or L.calendarSeatsTaken:format(seats.seated, event.capacity),
    }
    return {
        title = view.title,
        text = L.calendarKinds[event.kind],
        color = Calendar.kindColors[event.kind],
        subject = subject,
        facts = facts,
        parts = coming(self, seats),
    }
end

function View:entryOf(row, at)
    local view, event = self:describe(row, at), row.record.current
    local caption = self:buttonOf(row, view, at)
    local own = not row.competition and row.record.responses[self.core.character]
    local asks = caption == L.calendarReply
    return {
        key = row.key,
        name = view.title,
        text = moment(event, at) .. (view.taken and " · " .. view.taken or ""),
        icon = icons[Calendar.ui.kindOf(row)] or "calendar",
        verb = own and L.calendarDetails or caption,
        open = function()
            self:openRow(row)
        end,
        primary = asks and Parts.coming(self.core, row.record, function(result)
            self:result(result)
        end) or nil,
        sheet = function()
            return self:sheetOf(row, view, at)
        end,
    }
end

-- What changed while the player was away: seen once opened.
function View:changedEntries(changes, at)
    local entries = {}
    for _, change in ipairs(changes) do
        local record = self.service:get(change.key)
        if record then
            local entry = self:entryOf({ key = change.key, record = record }, at)
            local open = entry.open
            entry.open = function()
                self.service:dismissOffline(change.key)
                open()
            end
            entries[#entries + 1] = entry
        end
    end
    return entries
end

function View:buildBoard()
    local board = CreateFrame("Frame", nil, self.pane)
    board:SetAllPoints()
    self.board = board
    self.list = addon.PadList.new(self.core, board, function(key)
        self.listed = key
        self:refresh()
    end)
    self.create = Parts.hidden(board, function()
        self:openForm()
    end)
    self.seen = Parts.hidden(board, function()
        self.service:dismissOffline()
        self:refresh()
    end)
end

function View:creates()
    return self.service:canCreate("dungeon", self.core.character, true)
end

function View:refreshBoard(at)
    local today = Date.midnight(Date.toRome(at))
    self.today, self.focus = today, today
    local rows = self:entries(Date.fromRome(today), at + Event.horizon + 1, true)
    local counts, words = {}, L.padCalendar
    for _, row in ipairs(rows) do
        local kind = Calendar.ui.kindOf(row)
        counts[kind] = (counts[kind] or 0) + 1
    end
    local changes = self:changedEntries(self.service:offlineChanges(), at)
    local names = { { "all", words.all, #rows } }
    for _, kind in ipairs(order) do
        if counts[kind] then
            names[#names + 1] = { kind, L.calendarKinds[kind], counts[kind] }
        end
    end
    self.changes = #changes
    if changes[1] then
        table.insert(names, 1, { "changed", words.changed, #changes })
        -- Once, before the rest.
        self.listed = self.listed or "changed"
    end
    local listed = "all"
    for _, name in ipairs(names) do
        listed = name[1] == self.listed and self.listed or listed
    end
    local entries = listed == "changed" and changes or {}
    for _, row in ipairs(listed ~= "changed" and rows or {}) do
        if listed == "all" or Calendar.ui.kindOf(row) == listed then
            entries[#entries + 1] = self:entryOf(row, at)
        end
    end
    if self:creates() then
        entries[#entries + 1] = {
            key = "new",
            extra = true,
            name = L.calendarNew,
            text = words.new,
            icon = "calendar",
            verb = L.calendarNew,
            open = function()
                self:openForm()
            end,
            sheet = function()
                return {
                    title = L.calendarNew,
                    text = not rows[1] and L.calendarEmpty or words.new,
                    subject = { file = addon.Art.picture("GuildFire") },
                }
            end,
        }
    end
    self.list:set(names, listed, entries, not entries[1] and L.calendarEmpty or nil)
end

--- What «Altro» offers over the list.
function View:more()
    local more = {}
    if self.screen == "board" then
        if self:creates() then
            more[1] = { L.calendarNew, self.create }
        end
        if (self.changes or 0) > 0 then
            more[#more + 1] = { L.padCalendar.seen, self.seen }
        end
        return more
    end
    local record, at = self.service:get(self.key), self.core.platform:serverTime()
    if record and at and self.screen == "detail" then
        return self:eventActions(record, at)
    elseif record and self.screen == "lineup" then
        return self:answerChoices(record)
    end
    return more
end

-- These draw their chapters. The reserves of an event are still of the mouse, and
-- larger than the rest: their chapters stand in the bar where the others have them.
local signed = { board = true, detail = true, lineup = true, form = true, rules = true }

function View:drawRaidTabs(record)
    local bar, stage = self.raidTabs, addon.GamepadStage
    local over = record ~= nil and not signed[self.screen]
    if over and not bar then
        local more = stage.zoom - 1
        bar = addon.PadParts.chapters(self.pane, self.core.platform, function(chapter)
            self:openChapter(chapter)
        end)
        bar:SetScale(1 / stage.zoom)
        bar:SetPoint(
            "BOTTOMRIGHT",
            self.pane,
            "TOPRIGHT",
            stage.margin * more,
            20 + addon.Theme.sizes.gap * more
        )
        self.raidTabs = bar
    end
    if over then
        bar:set(self:chaptersOf(record), self.screen)
    elseif bar then
        bar:Hide()
    end
end

-- The bar says what they are about and the way back: the line that says it with the
-- mouse stays out, over them.
local function inBar(name, build)
    return function(self)
        build(self)
        local page = self[name]
        page:SetPoint("TOPLEFT", 0, 34)
        page.back:Hide()
        page.back.trail:Hide()
    end
end
View.buildReserves = inBar("reserves", Calendar.buildReserves)
View.buildRules = inBar("rules", Calendar.buildRules)

function View:openEvent(key)
    if key ~= self.key then
        self.lineupRole = nil
    end
    Calendar.openEvent(self, key)
    if self.card then
        self.card:begin()
    end
end

function View:refresh(quiet)
    Calendar.refresh(self, quiet)
    local stage = addon.GamepadStage
    if stage.suit(self, signed[self.screen] == true) then
        addon.PadForm.over(self.pane):SetScale(stage.zoom / self.pane:GetScale())
        Calendar.refresh(self)
    end
    if self.screen == "form" or self.screen == "rules" then
        -- Said in the form, beside what it is about.
        self.status:SetText("")
    end
    if self.onTab and self.told ~= self.screen then
        self.told = self.screen
        self.onTab()
    end
end

function View.new(core, frame, heading, openCompetition, go)
    local self = Calendar.new(core, frame, heading, openCompetition, go, View)
    self.heading = heading
    addon.PadForm.over(self.pane, self.confirm)
    self.pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -addon.Theme.sizes.gap)
    self.pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
    self.status:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOM", -120, 4)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    return self
end
