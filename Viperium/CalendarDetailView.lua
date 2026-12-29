local _, addon = ...
-- One event: its facts and notes, the answer of the player with the seats of
-- each role, and what the organizer can do.
local L, Theme = addon.L, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local View = addon.CalendarView
local frame, bold = View.ui.frame, View.ui.bold
local buildPips, setPips = View.ui.buildPips, View.ui.setPips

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
    local card = self:buildFacts(detail)
    -- Seats, role, answer and the organizer's actions.
    local signup = Theme.panel(detail, L.calendarSignup)
    signup:SetPoint("TOPRIGHT", 0, -34)
    signup:SetPoint("BOTTOMRIGHT", 0, 22)
    signup:SetWidth(280)
    card:SetPoint("RIGHT", signup, "LEFT", -sizes.gap, 0)
    self.signup = signup
    self:buildAnswer(signup.body)
    self:buildActions(signup.body)
end

-- The picture, the facts and the notes.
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
    return card
end

-- Seats, role and answer scroll above the action buttons when short.
function View:buildAnswer(panel)
    local upper = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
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
end

function View:buildActions(body)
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

--- Title, picture and chips: the kind, whether one can still sign up and how
--- many dates of the series follow.
function View:drawDetailHead(event, at, dates)
    Theme.setText(self.detailCard.title, display(event.title))
    self.detailCover:set(
        addon.Art.eventSubject(event.kind, (event.location or "") .. " " .. (event.title or ""))
    )
    Theme.setTrail(self.detailBack, display(event.title))
    local kind, state, series = unpack(self.detailChips)
    Theme.setChip(kind, "gold", L.calendarKinds[event.kind])
    kind.label:SetTextColor(unpack(View.kindColors[event.kind] or colors.gold))
    if event.cancelled then
        Theme.setChip(state, "red", L.calendarStateCancelled)
    elseif at > event.cutoff then
        Theme.setChip(state, "grey", L.calendarStateClosed)
    else
        Theme.setChip(state, "green", L.calendarStateOpen)
    end
    series:SetShown(dates > 1)
    if dates > 1 then
        Theme.setChip(series, "sky", L.calendarSeriesChip:format(dates))
        -- In a narrow window the series is told by its own button.
        local used = 12
        for _, chip in ipairs(self.detailChips) do
            used = used + chip:GetWidth()
        end
        local room = self.detailCard:GetWidth() or 0
        series:SetShown(room == 0 or used <= room - 2 * sizes.panelPadding)
    end
end

--- The facts of an event that apply, as { name, value }.
function View:eventFacts(event, at)
    local members = self.core.roster.members
    local owner, assistant = members[event.owner], event.assistant and members[event.assistant]
    local organizer = display(owner.target or L.none)
    if assistant and assistant.target then
        organizer = organizer .. " · " .. display(assistant.target)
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
    return facts
end

--- The facts, then the notes of the organizer and the answers of Discord in
--- the room left under them.
function View:drawDetailFacts(record, at)
    local event = record.current
    local facts = self:eventFacts(event, at)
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
    if Event.reserved(event) > 0 and not Event.reserving(event, at) then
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
end

--- The panel of the answer is narrower in a narrow window; returns the width of
--- what scrolls in it.
function View:layoutSignup()
    local width = self:size() >= 700 and 280 or 240
    local inner = width - 2 * sizes.panelPadding
    self.signup:SetWidth(width)
    self.signupContent:SetWidth(inner - 20)
    for _, control in ipairs({ self.participants, self.endNow, self.cancel, self.edit }) do
        control:SetWidth(math.floor((inner - 8) / 2))
    end
    return inner - 20
end

--- The seats, the role and the answer of the player, in a column `inner` wide.
function View:drawSignup(record, at, active, inner)
    local event = record.current
    local counts, seated, mine = self:seating(record, at)
    Theme.setText(self.seats, ("%d/%d"):format(seated, event.capacity))
    Theme.setText(self.seatsCaption, L.calendarSeatsCaption)
    setPips(self.detailPips, event, counts)
    self.signup.count:SetText(mine and L.calendarStates[mine] or "")
    self.roleCaption:SetShown(active)
    self.role:SetShown(active)
    Theme.layoutChoices(self.role, inner)
    Theme.selectChoice(self.role, self.roleIndex)
    for _, control in ipairs(self.role.buttons) do
        control:SetEnabled(active)
    end
    self.rsvpCaption:SetShown(active)
    self.rsvp:SetShown(active)
    local own, member = record.responses[self.core.character], self.core.roster.members[self.core.character]
    local eligible, selected = Event.eligible(event, member and member.level), nil
    for index, code in ipairs(Event.rsvps) do
        -- After the deadline the answer already given may still change its role.
        local given = own ~= nil and own.status == code
        self.rsvp.buttons[index]:SetEnabled(
            active and (code == "N" or (eligible and (given or at <= event.cutoff)))
        )
        selected = given and index or selected
    end
    Theme.layoutChoices(self.rsvp, inner)
    Theme.selectChoice(self.rsvp, selected)
end

--- The buttons this player may use, stacked from the bottom, and the rest of
--- the panel for the answer. `dates` counts the series from this event on.
function View:placeActions(record, at, active, dates)
    local event = record.current
    local manage = active and self.service:canAct(event, true)
    -- An event that is over or cancelled can still be deleted.
    local removable = manage or self.service:canRemove(event)
    local series = manage and dates > 1 and #self.service:following(record, at, true, true) > 1
    self.edit:SetShown(manage == true)
    self.endNow:SetShown(self.service:canEndNow(event, at, true) == true)
    self.cancel:SetShown(removable == true)
    self.cancelSeries:SetShown(series == true)
    self.cancel:ClearAllPoints()
    if series then
        self.cancel:SetPoint("BOTTOMLEFT", self.cancelSeries, "TOPLEFT", 0, 8)
    else
        self.cancel:SetPoint("BOTTOMLEFT")
    end
    self.participants:ClearAllPoints()
    self.endNow:ClearAllPoints()
    self.endNow:SetPoint("LEFT", self.participants, "RIGHT", 8, 0)
    if removable then
        self.participants:SetPoint("BOTTOMLEFT", self.cancel, "TOPLEFT", 0, 8)
    elseif series then
        self.participants:SetPoint("BOTTOMLEFT", self.cancelSeries, "TOPLEFT", 0, 8)
    else
        self.participants:SetPoint("BOTTOMLEFT")
    end
    local rows = 1 + (removable and 1 or 0) + (series and 1 or 0)
    local upper = self.signupScroll
    upper:SetPoint("BOTTOMRIGHT", -20, rows * 38 + 4)
    local room = upper:GetHeight() or 0
    local bar = upper.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(room > 0 and room < 176)
    end
end

function View:refreshDetail(record, at)
    local event = record.current
    local dates = #self.service:following(record, at)
    local active = not event.cancelled and at < Event.finish(event)
    local inner = self:layoutSignup()
    self:drawDetailHead(event, at, dates)
    self:drawDetailFacts(record, at)
    self:drawSignup(record, at, active, inner)
    self:placeActions(record, at, active, dates)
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
