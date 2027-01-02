local _, addon = ...
-- One event: its facts and notes with who comes (CalendarComingView), the
-- answer of the player and what the organizer can do.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, sizes = Theme.colors, Theme.sizes
local display = Widgets.display
local Event, Words = addon.CalendarEvent, addon.CalendarWords
local View = addon.CalendarView
local frame = View.ui.frame

local coverHeight, factHeight, factsTop, factName = 96, 26, 34, 70
local actionHeight, actionStep = 30, 38

-- A caption and its value on one line. Both hang from the parent's top so
-- the value keeps its row (a RIGHT anchor on the parent would center it).
local function factLine(parent, y)
    local key = Theme.text(parent, "label", colors.muted)
    key:SetWidth(factName)
    key:SetPoint("TOPLEFT", 0, y)
    key:SetWordWrap(false)
    local value = Theme.text(parent, "body", colors.text)
    value:SetPoint("TOPLEFT", factName + 8, y + 2)
    value:SetPoint("TOPRIGHT", 0, y + 2)
    value:SetWordWrap(false)
    return { key = key, value = value }
end

function View:buildDetail()
    local detail = frame(self.pane)
    self.detail = detail
    self.detailBack = Theme.pageBack(detail, L.calendarBack, function()
        self:openBoard()
    end, 34)
    self.detailBack:SetPoint("TOPLEFT")
    local card = self:buildFacts(detail)
    local signup = Theme.panel(detail, "")
    signup:SetPoint("TOPRIGHT", 0, -34)
    signup:SetPoint("BOTTOMRIGHT", 0, 22)
    signup:SetWidth(280)
    card:SetPoint("RIGHT", signup, "LEFT", -sizes.gap, 0)
    self.signup = signup
    self:buildAnswer(signup.body)
    self:buildActions(signup.body)
end

-- The picture, the facts, the notes and who comes: what does not fit scrolls.
function View:buildFacts(detail)
    local card = Theme.panel(detail, "")
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMLEFT", 0, 22)
    self.detailCard = card
    -- A picture on top: the dungeon named in the place or the title, or one
    -- that fits the kind of event.
    self.detailCover = addon.Art.banner(card, self.core.platform, Theme.hex("#19261F"), true)
    self.detailCover:SetPoint("TOPLEFT", card.header, "BOTTOMLEFT", 0, -1)
    self.detailCover:SetPoint("TOPRIGHT", card.header, "BOTTOMRIGHT", 0, -1)
    self.detailCover:SetHeight(coverHeight)
    local scroll = Widgets.scrollFrame(card.body)
    scroll:ClearAllPoints()
    scroll:SetPoint("BOTTOMLEFT")
    self.detailScroll = scroll
    -- A short window keeps the room for the facts and drops the picture.
    local function fitCover(height)
        local shown = (height or 0) >= 480
        self.detailCover:SetShown(shown)
        scroll:SetPoint("TOPLEFT", 0, shown and -(coverHeight - sizes.panelPadding + 8) or 0)
    end
    fitCover(card:GetHeight())
    card:HookScript("OnSizeChanged", function(_, _, height)
        fitCover(height)
    end)
    local info = scroll.content
    self.detailChips = {}
    for index = 1, 4 do
        self.detailChips[index] = Theme.chip(info, "grey", "")
    end
    self.facts = {}
    for index = 1, 5 do
        self.facts[index] = factLine(info, -factsTop - (index - 1) * factHeight)
    end
    self.detailText = Theme.text(info, "body", colors.secondary)
    self.detailText:SetJustifyV("TOP")
    self.detailText:SetSpacing(4)
    self:buildComing(info)
    self.discordFacts = addon.Facts.new(info)
    return card
end

-- Who is missing, the role, one big button to come and the other answers. They
-- scroll above the buttons of the organizer when the window is low.
function View:buildAnswer(panel)
    local scroll = Widgets.scrollFrame(panel)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT")
    self.answerScroll = scroll
    local body = scroll.content
    self.needs = Theme.text(body, "body", colors.goldTitle)
    self.roleCaption = Theme.caption(body, L.calendarAsRole)
    local roles = {}
    for index, role in ipairs(Event.roles) do
        roles[index] = L.calendarRoles[role]
    end
    self.role = Theme.choices(body, roles, function(index)
        self:chooseRole(index)
    end, true, 30)
    self.answers = {}
    self.answers.C = Theme.actionButton(body, "primary", L.calendarAnswers.C, 200, function()
        self:answer("C")
    end, 40)
    local others, captions = { "U", "R", "N" }, {}
    for index, code in ipairs(others) do
        captions[index] = L.calendarAnswers[code]
    end
    self.others = Theme.choices(body, captions, function(index)
        self:answer(others[index])
    end, false, 32)
    -- Each one answers the event: with the joystick they are pressed, not turned.
    self.others.turn = nil
    for index, code in ipairs(others) do
        self.answers[code] = self.others.buttons[index]
    end
    self.answerNote = Theme.text(body, "meta", colors.muted)
    self.answerNote:SetSpacing(2)
end

function View:buildActions(body)
    self.edit = Theme.actionButton(body, "secondary", L.calendarEdit, 120, function()
        self:openForm(self.service:get(self.key))
    end, actionHeight)
    self.endNow = Theme.actionButton(body, "secondary", L.eventEndNow, 120, function()
        self:askEnd()
    end, actionHeight)
    self.cancel = Theme.actionButton(body, "remove", L.eventRemove, 120, function()
        self:askRemove(false)
    end, actionHeight)
    self.cancelSeries = Theme.actionButton(body, "remove", L.calendarRemoveSeries, 248, function()
        self:askRemove(true)
    end, actionHeight)
    self.cancelSeries:SetPoint("BOTTOMLEFT")
    self.cancelSeries:SetPoint("BOTTOMRIGHT")
end

function View:answer(status)
    self:result(self.service:respond(self.service:get(self.key), status, Event.roles[self.roleIndex]))
end

--- The role to come with. Who has already answered changes it at once.
function View:chooseRole(index)
    self.roleIndex = index
    local record = self.service:get(self.key)
    local own = record and record.responses[self.core.character]
    if own and own.status ~= "N" and own.role ~= Event.roles[index] then
        self:answer(own.status)
    else
        self:refresh()
    end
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
    if not event.cancelled and at < Event.finish(event) then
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

-- Whether an event can still be answered, in a chip.
local function stateChip(event, at)
    if event.cancelled then
        return "red", L.calendarStateCancelled
    elseif at >= Event.finish(event) then
        return "grey", L.calendarStateOver
    elseif at >= event.start then
        return "gold", L.calendarStateRunning
    elseif at > event.cutoff then
        return "grey", L.calendarStateClosed
    end
    return "green", L.calendarStateOpen
end
View.ui.stateChip = stateChip

--- Title, picture and chips: the kind, whether one can still answer, how far
--- the day is and how many dates of the series follow.
function View:drawDetailHead(event, at, dates, width)
    Theme.setText(self.detailCard.title, display(event.title))
    self.detailCover:set(
        addon.Art.eventSubject(event.kind, (event.location or "") .. " " .. (event.title or ""))
    )
    -- The tabs of a raid stand beside the title.
    Theme.liftBack(self.detailBack, event.kind ~= "raid" and 34 or nil)
    Theme.setTrail(self.detailBack, display(event.title))
    local kind, state, away, series = unpack(self.detailChips)
    Theme.setChip(kind, "gold", L.calendarKinds[event.kind])
    kind.label:SetTextColor(unpack(View.kindColors[event.kind] or colors.gold))
    Theme.setChip(state, stateChip(event, at))
    local days = at < event.start and not event.cancelled and Words.away(event.start, at)
    Theme.setChip(away, "grey", days and Words.sentence(days) or "")
    Theme.setChip(series, "sky", L.calendarSeriesChip:format(dates))
    -- What does not fit in a narrow window is told elsewhere on the page.
    local wanted, x = { true, true, days, dates > 1 }, 0
    for index, chip in ipairs(self.detailChips) do
        local shown = wanted[index] and (index <= 2 or x + chip:GetWidth() <= width)
        chip:SetShown(shown and true or false)
        if shown then
            chip:SetPoint("TOPLEFT", x, 0)
            x = x + chip:GetWidth() + 6
        end
    end
end

--- The facts of an event that apply, as { name, value }.
function View:eventFacts(event)
    local members = self.core.roster.members
    local owner, assistant = members[event.owner], event.assistant and members[event.assistant]
    local organizer = Widgets.memberName(owner)
    if assistant and assistant.target then
        organizer = organizer .. " · " .. display(assistant.target)
    end
    local facts = {
        { L.calendarFactWhen, Words.sentence(Words.moment(event.start)) },
        { L.calendarFactDuration, Words.lasting(event.duration) },
        { L.calendarFactOrganizer, organizer },
    }
    if event.location ~= "" then
        facts[#facts + 1] = { L.calendarLocation, display(event.location) }
    end
    local levels = Words.levels(event)
    if levels then
        facts[#facts + 1] = { L.calendarFactLevel, levels }
    end
    return facts
end

--- The facts, the notes of the organizer, who comes and the answers of
--- Discord, one under the other. Returns their height.
function View:drawDetailFacts(record, seats, at, width, board, counted)
    local event = record.current
    local facts = self:eventFacts(event)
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
    if Event.live(event, at) and Event.reserved(event) > 0 and not Event.reserving(event, at) then
        notes[#notes + 1] = L.calendarQuotaReleased
    end
    if board then
        self:reserveNotes(record, board, notes, counted)
    end
    if event.description ~= "" then
        notes[#notes + 1] = display(event.description)
    end
    local answers = self:discordNotes(record, notes)
    local top, text = factsTop + #facts * factHeight + 6, self.detailText
    text:SetShown(#notes > 0)
    if #notes > 0 then
        text:SetPoint("TOPLEFT", 0, -top)
        text:SetWidth(width)
        Theme.setText(text, table.concat(notes, "\n"))
        top = top + math.ceil(text:GetStringHeight() or 0) + 16
    end
    top = top + 6 + self:drawComing(event, seats, at, top + 6, width)
    local block = self.discordFacts
    block:setFacts(answers)
    if #answers > 0 then
        block:SetPoint("TOPLEFT", 0, -top - 12)
        top = top + 12 + block:arrange(width)
    end
    return top + 4
end

--- The panel of the answer is narrower in a narrow window. Returns the room
--- inside it, then inside the panel of the facts.
function View:layoutDetail()
    local pane = self:size()
    local width = pane >= 700 and 280 or 240
    local inner = width - 2 * sizes.panelPadding
    self.signup:SetWidth(width)
    for _, control in ipairs({ self.endNow, self.cancel, self.edit }) do
        control:SetWidth(math.floor((inner - 8) / 2))
    end
    return inner, pane - width - sizes.gap - 2 * sizes.panelPadding
end

--- What the player should know before answering, or about the answer given.
--- `room` says whether a seat is free for the role chosen.
function View:noteLines(event, at, own, seats, room)
    local me, lines = self.core.roster.members[self.core.character], {}
    if not Event.live(event, at) then
        return { own and L.calendarNoteWas:format(L.calendarAnswers[own.status]) or nil }
    elseif not Event.eligible(event, me and me.level) then
        return { me and me.level and L.calendarNoteLevel:format(me.level, Words.levels(event)) or nil }
    elseif at > event.cutoff then
        return { own and own.status ~= "N" and L.calendarNoteClosedIn or L.calendarClosed }
    end
    if seats.mine == "W" then
        lines[1] = L.calendarNoteWaiting
    elseif seats.mine ~= "C" and not room then
        lines[1] = Event.reserved(event) > 0
                and L.calendarNoteFullRole:format(L.calendarRoles[Event.roles[self.roleIndex]])
            or L.calendarNoteFull
    end
    lines[#lines + 1] = (own and L.calendarNoteChange or L.calendarNoteOpen):format(
        Words.moment(event.cutoff)
    )
    return lines
end

--- Who is missing, the role and the answer of the player, in a column `inner`
--- wide, and under them what comes before a raid (`ready`). Returns its height.
function View:drawAnswer(record, seats, at, inner, ready)
    local event, own = record.current, record.responses[self.core.character]
    local live, y = Event.live(event, at), 4
    local member = self.core.roster.members[self.core.character]
    local eligible = Event.eligible(event, member and member.level)
    local function put(region, height, space)
        region:SetPoint("TOPLEFT", 0, -y)
        y = y + height + space
    end
    Theme.setText(self.signup.title, live and L.calendarQuestion or L.calendarSignup)
    local missing = Words.missing(event, seats, at)
    self.needs:SetWidth(inner)
    self.needs:SetTextColor(unpack(missing and colors.goldTitle or colors.secondary))
    Theme.setText(self.needs, missing or L.calendarSeatsTaken:format(seats.seated, event.capacity))
    put(self.needs, math.ceil(self.needs:GetStringHeight() or 16), 14)
    local asks = live and Event.asksRole(event)
    self.roleCaption:SetShown(asks)
    self.role:SetShown(asks)
    if asks then
        put(self.roleCaption, 14, 4)
        put(self.role, Theme.fillChoices(self.role, inner), 14)
        Theme.selectChoice(self.role, self.roleIndex)
    end
    self.others:SetShown(live)
    self.answers.C:SetShown(live)
    if live then
        -- After the deadline the answer given may still change its role.
        for code, control in pairs(self.answers) do
            local given = own ~= nil and own.status == code
            Theme.allow(
                control,
                code == "N" or eligible and (given or at <= event.cutoff),
                not eligible and L.calendarLevelDenied or L.calendarClosed
            )
        end
        local yes, coming = self.answers.C, own ~= nil and own.status == "C"
        -- One gold button at a time: who sits on the bench has the reserves to choose.
        local next = false
        for _, row in ipairs(ready) do
            next = next or row.gold == true
        end
        Theme.styleButton(
            yes,
            coming and (seats.mine == "C" and "chosen" or "waiting") or next and "secondary" or "primary"
        )
        Theme.setText(yes.label, coming and Words.answer(event, seats.mine, own.role) or L.calendarAnswers.C)
        yes:SetWidth(inner)
        put(yes, 40, 8)
        put(self.others, Theme.fillChoices(self.others, inner), 12)
        local selected
        for index, code in ipairs(Event.rsvps) do
            selected = index > 1 and own and own.status == code and index - 1 or selected
        end
        Theme.selectChoice(self.others, selected)
    end
    local free, open = Event.freeSeats(event, seats)
    local room = open > 0 or Event.reserved(event) > 0 and free[Event.roles[self.roleIndex]] > 0
    self.answerNote:SetWidth(inner)
    Theme.setText(self.answerNote, table.concat(self:noteLines(event, at, own, seats, room), "\n"))
    put(self.answerNote, math.ceil(self.answerNote:GetStringHeight() or 0), 4)
    return self:drawReady(ready, y, inner)
end

--- The buttons this player may use, two on a line from the bottom up; the
--- answer has the rest of the panel. `dates` counts the series from this event
--- on.
function View:placeActions(record, at, dates)
    local event = record.current
    local manage = Event.live(event, at) and self.service:canAct(event, true)
    local series = manage and dates > 1 and #self.service:following(record, at, true, true) > 1
    self.cancelSeries:SetShown(series == true)
    local height, count = series and actionStep or 0, 0
    for _, action in ipairs({
        -- An event that is over or cancelled can still be deleted.
        { self.cancel, manage or self.service:canRemove(event) },
        { self.edit, manage },
        { self.endNow, self.service:canEndNow(event, at, true) },
    }) do
        local control, shown = action[1], action[2] == true
        control:SetShown(shown)
        if shown then
            control:ClearAllPoints()
            control:SetPoint(
                count % 2 == 0 and "BOTTOMLEFT" or "BOTTOMRIGHT",
                0,
                height + math.floor(count / 2) * actionStep
            )
            count = count + 1
        end
    end
    height = height + math.ceil(count / 2) * actionStep
    self.answerScroll:SetPoint("BOTTOMLEFT", 0, height > 0 and height + 4 or 0)
end

function View:refreshDetail(record, at)
    local event = record.current
    local dates, seats = #self.service:following(record, at), self.service:seating(record, at)
    local inner, facts = self:layoutDetail()
    local board = event.kind == "raid" and addon.RaidReserves.read(self.core, record, at) or nil
    local ready = board and self:readyRows(record, board, at) or {}
    self:drawDetailHead(event, at, dates, facts)
    Widgets.fillScroll(self.detailScroll, facts, function(width)
        return self:drawDetailFacts(record, seats, at, width, board, #ready > 0)
    end)
    self:placeActions(record, at, dates)
    Widgets.fillScroll(self.answerScroll, inner, function(width)
        return self:drawAnswer(record, seats, at, width, ready)
    end)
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
        facts[#facts + 1] = { L.calendarAnswers[state], table.concat(names[state], ", ") }
    end
    if own and not record.responses[self.core.character] and not event.cancelled then
        table.insert(notes, 1, L.discordConfirm:format(L.calendarAnswers[own]))
    end
    return facts
end
