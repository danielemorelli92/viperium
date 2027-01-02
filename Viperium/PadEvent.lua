local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Event, Words = addon.CalendarEvent, addon.CalendarWords
local View, Mouse, Parts = addon.PadCalendar, addon.CalendarView, addon.PadParts
local display = Widgets.display

-- The page of an event with the joystick (PadCard.lua): when it is, what the
-- organizer wrote and who comes on the left, the answers on the right. A second
-- chapter has everybody who answered, one role at a time. What an answer does, and
-- who may do the rest, is as with the mouse.

local others = { "U", "R", "N" }

function View:buildDetail()
    self.card = addon.PadCard.new(self.core, self.pane, self.parent, self.heading, function(chapter)
        self:openChapter(chapter)
    end)
    self.detail = self.card.pane
    local function hidden(run)
        return Parts.hidden(self.detail, run)
    end
    self.edit = hidden(function()
        self:openForm(self.service:get(self.key))
    end)
    self.endNow = hidden(function()
        self:askEnd()
    end)
    self.cancel = hidden(function()
        self:askRemove(false)
    end)
    self.cancelSeries = hidden(function()
        self:askRemove(true)
    end)
end

--- The chapters of an event.
function View:chaptersOf(record)
    local words = L.padEvent
    local list = { { "detail", words.event }, { "lineup", words.answers } }
    for index, tab in ipairs(record.current.kind == "raid" and self:raidTabsOf(record) or {}) do
        -- The first is the event itself.
        list[#list + 1] = index > 1 and tab or nil
    end
    return list
end

function View:openChapter(chapter)
    if chapter == "lineup" then
        self:openLineup()
    else
        self:openRaidTab(chapter)
        if chapter == "report" then
            self.evening:begin()
        end
    end
end

-- The people with a seat and the free places, by role when some are reserved.
local function comingParts(self, event, seats, at)
    local parts, live = {}, Event.live(event, at)
    for _, group in ipairs(Mouse.ui.groupsOf(event, seats, live)) do
        local rows = {}
        for _, seat in ipairs(group.people) do
            local member = self.core.roster.members[seat.guid]
            rows[#rows + 1] = {
                "check",
                Widgets.memberName(member),
                not group.role and Event.asksRole(event) and L.calendarRoles[seat.role] or nil,
                Theme.classColor(member and member.classID),
            }
        end
        for _, caption in ipairs(group.free) do
            rows[#rows + 1] = { "ring", caption, nil, Theme.colors.muted }
        end
        local taken = #group.people
        local title = group.role
                and L.calendarComingRoles[group.role] .. "  " .. L.calendarComingCount:format(
                    taken,
                    group.quota
                )
            or L.calendarComing .. "  " .. L.calendarComingCount:format(seats.seated, event.capacity)
        rows[1] = rows[1] or { "ring", L.calendarComingNone, nil, Theme.colors.muted }
        parts[#parts + 1] = { title, rows, #rows > 1 and 2 or 1 }
    end
    return parts
end

-- The answers of the player, the golden one being the next thing to do.
function View:answerActions(record, seats, at, ready)
    local event, own = record.current, record.responses[self.core.character]
    local live = Event.live(event, at)
    local member = self.core.roster.members[self.core.character]
    local eligible = Event.eligible(event, member and member.level)
    local actions = {
        { title = live and L.calendarQuestion or L.calendarSignup },
        {
            text = Words.missing(event, seats, at)
                or L.calendarSeatsTaken:format(seats.seated, event.capacity),
        },
    }
    local function put(action)
        actions[#actions + 1] = action
    end
    if live then
        if Event.asksRole(event) then
            put({
                choices = { L.calendarRoles.T, L.calendarRoles.H, L.calendarRoles.D },
                at = self.roleIndex,
                pick = function(index)
                    self:chooseRole(index)
                end,
            })
        end
        local function answer(code, caption)
            local given = own ~= nil and own.status == code
            return {
                caption or L.calendarAnswers[code],
                function()
                    self:answer(code)
                end,
                chosen = given,
                off = not (code == "N" or eligible and (given or at <= event.cutoff))
                        and (eligible and L.calendarClosed or L.calendarLevelDenied)
                    or nil,
            }
        end
        local waits = false
        for _, row in ipairs(ready) do
            waits = waits or row.gold == true
        end
        local coming = own ~= nil and own.status == "C"
        local yes = answer("C", coming and Words.answer(event, seats.mine, own.role) or nil)
        yes.gold = not coming and not waits
        put(yes)
        for _, code in ipairs(others) do
            local row = answer(code)
            row.share = code ~= "N" and 0.5 or nil
            put(row)
        end
    end
    local free, open = Event.freeSeats(event, seats)
    local room = open > 0 or Event.reserved(event) > 0 and free[Event.roles[self.roleIndex]] > 0
    local notes = self:noteLines(event, at, own, seats, room)
    if notes[1] then
        put({ text = table.concat(notes, "\n") })
    end
    for _, row in ipairs(ready) do
        if row.button and row.open then
            put({ L.padEvent.ready:format(row.name, row.button:lower()), row.open, gold = row.gold })
        end
    end
    return actions
end

function View:refreshDetail(record, at)
    local event, seats = record.current, self.service:seating(record, at)
    local board = event.kind == "raid" and addon.RaidReserves.read(self.core, record, at) or nil
    local ready = board and self:readyRows(record, board, at) or {}
    local notes = {}
    if Event.live(event, at) and Event.reserved(event) > 0 and not Event.reserving(event, at) then
        notes[1] = L.calendarQuotaReleased
    end
    if board then
        self:reserveNotes(record, board, notes, #ready > 0)
    end
    if event.description ~= "" then
        notes[#notes + 1] = display(event.description)
    end
    local facts, discord = self:eventFacts(event), {}
    for _, fact in ipairs(self:discordNotes(record, notes)) do
        if not fact.title then
            discord[#discord + 1] = { "members", fact[2], fact[1] }
        end
    end
    local parts = {}
    if ready[1] then
        local rows = {}
        for index, row in ipairs(ready) do
            rows[index] = { row.icon, row.name, (row.text:gsub("\n", " · ")) }
        end
        parts[1] = { L.raidReady.title, rows, 2 }
    end
    for _, part in ipairs(comingParts(self, event, seats, at)) do
        parts[#parts + 1] = part
    end
    if discord[1] then
        parts[#parts + 1] = { L.discordAnswers, discord }
    end
    -- When it is stands under the name already.
    table.remove(facts, 1)
    local _, state = Mouse.ui.stateChip(event, at)
    self.card:draw({
        title = display(event.title),
        text = Words.sentence(Words.moment(event.start)) .. " · " .. state,
        subject = self:subjectOf(event),
        chapters = self:chaptersOf(record),
        chapter = "detail",
        note = notes[1] and table.concat(notes, "\n") or nil,
        facts = facts,
        parts = parts,
        actions = self:answerActions(record, seats, at, ready),
    })
end

-- The same table for the same event, so that its picture is drawn once.
function View:subjectOf(event)
    local key = event.kind .. (event.location or "") .. (event.title or "")
    if self.subjectKey ~= key then
        self.subjectKey = key
        self.subject = addon.Art.eventSubject(event.kind, (event.location or "") .. " " .. event.title)
    end
    return self.subject
end

-- What the player may do with the event, for «Altro».
function View:eventActions(record, at)
    local event, more = record.current, {}
    local manage = Event.live(event, at) and self.service:canAct(event, true)
    local function put(caption, control, allowed)
        if allowed then
            more[#more + 1] = { caption, control }
        end
    end
    put(L.calendarEdit, self.edit, manage)
    put(L.eventEndNow, self.endNow, self.service:canEndNow(event, at, true))
    put(L.eventRemove, self.cancel, manage or self.service:canRemove(event))
    put(
        L.calendarRemoveSeries,
        self.cancelSeries,
        manage and #self.service:following(record, at, true, true) > 1
    )
    return more
end

-- Who answered ------------------------------------------------------------------------

local decisions = { { "P", "calendarPromote" }, { "W", "calendarWait" }, { "A", "calendarAuto" } }

function View:buildLineup()
    local lineup = CreateFrame("Frame", nil, self.pane)
    lineup:SetAllPoints()
    self.lineup = lineup
    self.lineupChapters = Parts.chapters(lineup, self.core.platform, function(chapter)
        self:openChapter(chapter)
    end)
    self.answered = addon.PadList.new(self.core, lineup, function(key)
        self.lineupRole = key
        self:refresh()
    end)
    -- How many have everything, in the hour before a raid.
    self.checked = Parts.line(lineup, "padNote", Theme.colors.goldTitle)
    self.checked:SetPoint("TOPLEFT", self.answered.table.frame, "BOTTOMLEFT", 2, -4)
    self.decide = {}
    for index, decision in ipairs(decisions) do
        self.decide[index] = Parts.hidden(lineup, function()
            local entry = self.answered.shown
            if entry and entry.guid then
                self:result(self.service:decide(self.service:get(self.key), entry.guid, decision[1]))
            end
        end)
    end
end

function View:lineupEntry(record, row, manage, lacks)
    local member = self.core.roster.members[row.guid]
    local seated = row.status == "C"
    return {
        key = row.guid,
        guid = row.guid,
        name = Widgets.memberName(member),
        color = Theme.classColor(member and member.classID),
        classID = member and member.classID,
        online = member and member.presence == "memberStatusOnline",
        text = L.calendarRoles[row.role] .. (lacks and " · " .. lacks or ""),
        value = L.calendarStates[row.status],
        primary = manage
                and seated
                and row.guid ~= self.core.character
                and not self.core.platform:inCombat()
                and {
                    L.calendarInvite,
                    function()
                        self:result(self.service:invite(self.service:get(self.key), row.guid))
                    end,
                }
            or nil,
        sheet = function()
            return {
                title = Widgets.memberName(member),
                color = Theme.classColor(member and member.classID),
                text = L.calendarStates[row.status],
                subject = self:subjectOf(record.current),
                facts = {
                    { L.padEvent.role, L.calendarRoles[row.role] },
                    member and member.level and { L.padEvent.level, tostring(member.level) } or nil,
                },
                note = lacks and Words.sentence(lacks) or nil,
            }
        end,
    }
end

function View:refreshLineup(record, at)
    local rows, seats = self.service:lineup(record)
    local event, counts = record.current, { all = #rows }
    for _, row in ipairs(rows) do
        counts[row.role] = (counts[row.role] or 0) + 1
    end
    local names = { { "all", L.padCalendar.all, counts.all } }
    if Event.asksRole(event) then
        for _, role in ipairs(Event.roles) do
            names[#names + 1] = { role, L.calendarRoles[role], counts[role] or 0 }
        end
    end
    local manage = Event.live(event, at) and self.service:canAct(event, true)
    local listed = #names > 1 and self.lineupRole or "all"
    local checked, lacks = self:checkOf(record, rows, at)
    local entries = {}
    for _, row in ipairs(rows) do
        if listed == "all" or row.role == listed then
            entries[#entries + 1] = self:lineupEntry(record, row, manage, lacks(row.guid))
        end
    end
    Theme.setText(self.checked, checked and Words.sentence(checked) or "")
    self.managed, self.seats = manage, seats
    self.lineupChapters:set(self:chaptersOf(record), "lineup")
    self.answered:set(names, listed, entries, not entries[1] and L.calendarEmptyLineup or nil)
end

--- What «Altro» offers about the chosen answer, to who organizes.
function View:answerChoices(record)
    local entry, more = self.answered.shown, {}
    local response = entry and entry.guid and record.responses[entry.guid]
    if self.managed and response and (response.status == "C" or response.status == "R") then
        for index, decision in ipairs(decisions) do
            more[index] = { L[decision[2]], self.decide[index], own = true }
        end
    end
    return more
end

--- The path in the bar, whose place the chapters take.
function View:shellPath()
    local form = self.screen == "form" and self.form
    local record = form and form.record or self.screen ~= "board" and not form and self.service:get(self.key)
    if not record and not form then
        return nil
    end
    local other = self.screen == "reserves" and self.reserveFor
    local event = {
        text = record and display(record.current.title) or L.calendarNew,
        open = other and function()
            self:openReserves(self.key)
        end or nil,
    }
    return {
        {
            text = L.navigationNames.events,
            open = function()
                if form then
                    self:returnFromForm()
                else
                    self:openBoard()
                end
            end,
        },
        event,
        other and { text = L.reserves.of:format(self.reserveWho or "") } or nil,
    }
end
