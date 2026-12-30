local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Parts = addon.SignalModel, addon.GroupParts

-- The search window: while the player looks for companions a button beside
-- the minimap one says so, with the number of members still to invite, and
-- opens this small window: what is searched, for how long, the places taken
-- in the group, who wants to join and the way to stop. Moving it saves its
-- place per character; hiding it never stops the search.
local Hud = {}
Hud.__index = Hud
addon.GroupHud = Hud

local WIDTH, HEADER, BAND, PAD, ROW, MAX_PEOPLE = 270, 24, 46, 10, 26, 4
local TOKEN = 42
local colors = Theme.colors

function Hud.new(ui)
    return setmetatable({ ui = ui, core = ui.core, hidden = {}, page = 1 }, Hud)
end

-- { x, y } like the race window, and nothing else.
function Hud:saved()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.groupHud) ~= "table" then
        record.groupHud = {}
    end
    return record.groupHud
end

--- Opens the group page on a search.
function Hud:open(key)
    self.ui:openFromOutside("groups", key)
end

--- Shows what a step answered, for five seconds.
function Hud:say(status)
    self.message, self.messageUntil = status, (self.core.platform:time() or 0) + 5
    self:tick()
end

local function buildHeader(self, card)
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    Theme.hint(header, L.groupHudMove)
    header:SetScript("OnClick", function()
        self:open(self.key)
    end)
    card.header = header
    card.badge = Theme.icon(header, "groups", 14, colors.goldTitle)
    card.badge:SetPoint("LEFT", 8, 0)
    card.title = Theme.text(header, "panel", colors.goldTitle)
    card.title:SetPoint("LEFT", card.badge, "RIGHT", 6, 0)
    card.title:SetText(L.groupHudTitle)
    card.close = Theme.iconButton(header, "close", L.groupHudHide, 18, function()
        if self.finishedShown then
            self.core.outside:dismiss()
            self:tick()
            return
        end
        self:toggle(false)
    end)
    card.close:SetPoint("RIGHT", -3, 0)
    card.next = Theme.iconButton(header, "right", "", 18, function()
        self.page = self.page + 1
        self:tick()
    end)
    card.next:SetPoint("RIGHT", card.close, "LEFT", -2, 0)
end

-- What is searched, the places of the group and who wants to join.
local function buildSearch(self, card)
    card.band = Parts.band(card, self.core, 0.2)
    card.band:SetPoint("TOPLEFT", 0, -(HEADER + 1))
    card.band:SetPoint("TOPRIGHT", 0, -(HEADER + 1))
    card.band:SetHeight(BAND)
    card.name = Theme.text(card.band.top, "panel", colors.goldBright)
    card.name:SetPoint("TOPLEFT", PAD, -7)
    card.name:SetPoint("TOPRIGHT", -PAD, -7)
    card.name:SetWordWrap(false)
    card.waiting = Theme.text(card.band.top, "meta", colors.railText)
    card.waiting:SetPoint("TOPLEFT", PAD, -26)
    card.waiting:SetPoint("TOPRIGHT", -PAD, -26)
    card.waiting:SetWordWrap(false)

    card.tokens = {}
    for index = 1, #Parts.places do
        card.tokens[index] = Parts.medallion(card, TOKEN)
    end
    card.state = Theme.text(card, "meta", colors.successText)
    card.state:SetJustifyH("LEFT")
    card.state:SetWordWrap(true)
    card.hint = Theme.text(card, "meta", colors.muted)
    card.hint:SetWordWrap(true)
    card.hint:SetText(L.groupHudEmpty)
    card.people = {}
    for index = 1, MAX_PEOPLE do
        local row = Parts.personRow(card, self.core, function(status)
            self:say(status)
        end, true)
        row:Hide()
        card.people[index] = row
    end
end

local function buildActions(self, card)
    card.stop = Theme.actionButton(card, "red", L.signalWithdraw, 130, function()
        local status, listing = self.core.outside:stop(self.key)
        if status == "signalWithdrawn" then
            Parts.sound(self.core, "leave")
            status = listing
        end
        self:say(status)
        self.ui:refresh()
    end, 24)
    card.stop:SetPoint("BOTTOMLEFT", PAD, PAD)
    card.guide = Theme.actionButton(card, "secondary", L.outsideDungeonGuide, 160, function()
        self.ui:openFromOutside("dungeonGuide", { key = self.guideKey })
    end, 24)
    card.guide:SetPoint("BOTTOMLEFT", PAD, PAD)
    -- The next step, over the two buttons: outside the guild when places stay
    -- free, the listing to take away when the group is full.
    card.proceed = Theme.actionButton(card, "primary", "", WIDTH - 2 * PAD, function()
        if self.finishedShown then
            self:say(self.core.outside:unlist())
        else
            self:open(self.key)
        end
    end, 30)
    card.proceed:SetPoint("BOTTOMLEFT", PAD, PAD + 24 + 8)
    card.details = Theme.actionButton(card, "secondary", L.groupHudOpen, 90, function()
        self:open(self.key)
    end, 24)
    card.details:SetPoint("BOTTOMRIGHT", -PAD, PAD)
end

local function build(self)
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    card:SetSize(WIDTH, 160)
    card:EnableMouse(true)
    Theme.rectangle(card, { 0.055, 0.078, 0.067, 0.94 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(card, colors.frame)
    buildHeader(self, card)
    buildSearch(self, card)
    buildActions(self, card)
    -- By default under the race window, below the minimap.
    card.place = addon.GuideWindow.movable(card, card.header, {
        saved = function()
            return self:saved()
        end,
        x = 0.5,
        below = 340,
        side = 16,
    })
    card:Hide()
    self.card = card
    return card
end

--- What the window shows for one of the player's searches.
function Hud.read(service, entry, at)
    local row = entry.row
    local people = service:people(entry.key)
    local state = {
        key = entry.key,
        row = row,
        name = service:label(row),
        waiting = Parts.waiting(service, row, at),
        people = {},
        toInvite = 0,
    }
    for index = 2, #people do
        local person = people[index]
        -- Who only came with the party is among the places, not in the list.
        if person.unit then
            break
        end
        state.people[#state.people + 1] = person
        if not service.core.platform:inOwnGroup(person.guid) then
            state.toInvite = state.toInvite + 1
        end
    end
    if row.kind == "dungeon" then
        local seats, _, free = Model.seat(people)
        state.seats, state.roles = seats, {}
        for role, seated in pairs(seats) do
            for _, person in ipairs(seated) do
                state.roles[person.guid] = role
            end
        end
        state.status = Parts.missing(free)
        local outside = service.core.outside
        if outside and outside:own(entry.key, at) then
            state.outside = true
            state.due = outside:due(entry.key, row, at)
            state.unread = outside.key == entry.key and outside:unreadCount() or 0
        end
    elseif Model.joinable(row) then
        state.status = Parts.interested(#state.people)
    end
    return state
end

--- The state of a group that just filled up: the search is already closed.
function Hud.complete(service, finished)
    local outsiders, people = 0, finished.people
    for _, person in ipairs(people) do
        outsiders = outsiders + (person.outsider and 1 or 0)
    end
    local listed = service.core.outside:listed()
    return {
        key = finished.key,
        row = finished.row,
        name = finished.name,
        waiting = L.outsideReady,
        people = {},
        toInvite = 0,
        seats = (Model.seat(people)),
        status = outsiders > 0 and L.outsideMix:format(#people - outsiders, outsiders) or L.groupsComplete,
        hint = listed and L.outsideClosedListed or L.outsideClosed,
        finished = true,
        listed = listed,
    }
end

local function setButton(button, caption)
    if button:GetText() ~= caption then
        button:SetText(caption)
        Theme.setText(button.label, caption)
    end
end

function Hud:present(state)
    local card = self.card
    card.band:show(state.key, Parts.subject(self.core, state.row))
    Theme.setText(card.name, Widgets.display(state.name))
    local message = self.message and L[self.message]
    Theme.setText(card.waiting, message or state.waiting)
    card.waiting:SetTextColor(unpack(message and colors.goldTitle or colors.railText))
    local y = HEADER + BAND + PAD
    for _, token in ipairs(card.tokens) do
        token:SetShown(state.seats ~= nil)
    end
    card.state:ClearAllPoints()
    if state.seats then
        local step = (WIDTH - 2 * PAD - TOKEN) / (#card.tokens - 1)
        for index, seat in ipairs(Parts.seated(state.seats)) do
            local token, person = card.tokens[index], seat.person
            token:ClearAllPoints()
            token:SetPoint("TOPLEFT", PAD + (index - 1) * step, -y)
            if person then
                local waiting = not state.finished
                    and not person.own
                    and not person.outsider
                    and not self.core.platform:inOwnGroup(person.guid)
                token:set(person, seat.role, waiting)
            else
                token:vacant(seat.role)
            end
        end
        y = y + TOKEN + 9
    end
    card.state:SetPoint("TOPLEFT", PAD, -y)
    card.state:SetPoint("TOPRIGHT", -PAD, -y)
    y = y + (state.status and 20 or 0)
    Theme.setText(card.state, state.status or "")
    for index, line in ipairs(card.people) do
        local person = state.people[index]
        line:SetShown(person ~= nil)
        if person then
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", PAD, -y)
            line:SetPoint("TOPRIGHT", -PAD, -y)
            line:set(person, state.roles and state.roles[person.guid], true)
            y = y + ROW
        end
    end
    local quiet = #state.people == 0
    card.hint:SetShown(quiet)
    if quiet then
        card.hint:ClearAllPoints()
        card.hint:SetPoint("TOPLEFT", PAD, -y)
        card.hint:SetPoint("TOPRIGHT", -PAD, -y)
        y = y + 32
    end
    Theme.setText(card.hint, state.hint or state.due and L.outsideHudDue or L.groupHudEmpty)
    self.finishedShown = state.finished
    local step = state.finished and state.listed and L.outsideUnlist or state.due and L.outsideSearch or nil
    card.proceed:SetShown(step ~= nil)
    if step then
        setButton(card.proceed, step)
        y = y + 30 + 8
    end
    card.stop:SetShown(not state.finished)
    setButton(card.stop, state.outside and L.outsideStop or L.signalWithdraw)
    card.stop:SetWidth(state.outside and 70 or 130)
    self.guideKey = state.finished and Parts.subject(self.core, state.row).dungeonKey or nil
    card.guide:SetShown(self.guideKey ~= nil)
    card.details:SetShown(not state.finished)
    setButton(
        card.details,
        (state.unread or 0) > 0 and L.outsideMessagesCount:format(state.unread)
            or state.outside and not state.due and L.outsideSearch
            or L.groupHudOpen
    )
    card.details:SetWidth(math.max(90, math.ceil(Theme.textWidth(card.details.label, 7)) + 20))
    card:SetHeight(y + 6 + 24 + PAD)
end

-- The button beside the minimap one, on the other side from Guidami.
function Hud:button()
    if self.minimap or not self.ui.minimap then
        return self.minimap
    end
    local control = self.ui.createMinimapButton(self.ui.minimap:GetParent())
    self.ui.positionGroupMinimap(control)
    local halo = Theme.disc(control, 26, colors.gold, "BACKGROUND", 1)
    halo:SetPoint("CENTER", control.background, "CENTER")
    control.halo = halo
    control.icon = Theme.icon(control, "groups", 17, colors.goldBright)
    control.icon:SetPoint("CENTER", control.background, "CENTER")
    control.count = Theme.badge(control)
    control.count:SetPoint("TOPRIGHT", 4, 4)
    control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    control:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            self:open(self.key)
        else
            self:toggle(not (self.card and self.card:IsShown()))
        end
    end)
    Theme.hint(control, function()
        local lines = {}
        for _, state in ipairs(self.states or {}) do
            lines[#lines + 1] = { Widgets.display(state.name), state.waiting }
        end
        for _, action in ipairs(L.groupHudMinimapActions) do
            lines[#lines + 1] = action
        end
        return L.groupHudMinimap, lines
    end)
    -- A slow breath of light says the search is on.
    control:SetScript("OnUpdate", function(_, elapsed)
        self.phase = ((self.phase or 0) + elapsed) % 2.4
        halo:SetAlpha(0.15 + 0.35 * (0.5 - 0.5 * math.cos(self.phase / 2.4 * 2 * math.pi)))
    end)
    control:Hide()
    self.minimap = control
    return control
end

--- Shows or hides the window; the choice holds for the current searches.
function Hud:toggle(shown)
    for _, state in ipairs(self.states or {}) do
        self.hidden[state.key] = not shown or nil
    end
    self:tick()
end

function Hud:hide()
    for _, frame in pairs({ self.card, self.minimap }) do
        frame:Hide()
    end
end

-- Every half second from the addon ticker, whatever page is open.
function Hud:tick()
    local core = self.core
    local at, now = core.platform:serverTime(), core.platform:time()
    if self.character ~= core.character then
        self.character, self.known, self.hidden, self.page = core.character, nil, {}, 1
    end
    if not at or not core.groups:ready() then
        self.states = nil
        self:hide()
        return
    end
    local states, known = {}, {}
    for index, entry in ipairs(core.groups:own(at)) do
        states[index] = Hud.read(core.groups, entry, at)
        known[entry.key] = true
        -- A search started now, not one found at login.
        if self.known and not self.known[entry.key] then
            self.page = index
            Parts.sound(core, "queue")
        end
    end
    self.states, self.known = states, known
    for key in pairs(self.hidden) do
        self.hidden[key] = known[key] and self.hidden[key]
    end
    if self.message and now and now >= (self.messageUntil or 0) then
        self.message = nil
    end
    local finished = core.outside and core.outside.finished
    if finished then
        if not self.card then
            build(self)
        end
        self.card.next:Hide()
        self:present(Hud.complete(core.groups, finished))
        if self.minimap then
            self.minimap:Hide()
        end
        if not self.card:IsShown() then
            self.card.place()
            self.card:Show()
        end
        return
    end
    if #states == 0 then
        self.key, self.message = nil, nil
        self:hide()
        return
    end
    self.page = (self.page - 1) % #states + 1
    local state = states[self.page]
    self.key = state.key
    local button = self:button()
    if button then
        local waiting = 0
        for _, each in ipairs(states) do
            waiting = waiting + each.toInvite
        end
        Theme.setBadge(button.count, waiting)
        button:Show()
    end
    if self.hidden[state.key] then
        if self.card then
            self.card:Hide()
        end
        return
    end
    if not self.card then
        build(self)
    end
    self.card.next:SetShown(#states > 1)
    self.card.next.tooltip = L.groupHudNext:format(self.page, #states)
    self:present(state)
    if not self.card:IsShown() then
        self.card.place()
        self.card:Show()
    end
end
