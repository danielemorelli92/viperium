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

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

function Hud:place()
    local card = self.card
    if card.dragging then
        return
    end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local saved = self:saved()
    -- By default under the race window, below the minimap.
    local x = fraction(saved and saved.x) or 0.5
    local top = fraction(saved and saved.y) or 0.5 - 340 / math.max(680, height)
    local limit = math.max(0, width / 2 - WIDTH / 2 - 16)
    card:ClearAllPoints()
    card:SetPoint("TOP", UIParent, "CENTER", math.max(-limit, math.min(limit, x * width)), top * height)
end

--- Opens the group page on a search.
function Hud:open(key)
    self.ui:navigate("groups", nil, key)
    if not self.ui.frame or not self.ui.frame:IsShown() then
        self.ui:show()
        if self.ui.groups and key then
            self.ui.groups:select(key)
        end
    end
end

local function build(self)
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetSize(WIDTH, 160)
    card:EnableMouse(true)
    Theme.rectangle(card, { 0.055, 0.078, 0.067, 0.94 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(card, colors.frame)
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:RegisterForDrag("LeftButton")
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    header:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, L.groupHudMove)
    end)
    header:SetScript("OnLeave", Theme.hideTooltip)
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
        self:toggle(false)
    end)
    card.close:SetPoint("RIGHT", -3, 0)
    card.next = Theme.iconButton(header, "right", "", 18, function()
        self.page = self.page + 1
        self:tick()
    end)
    card.next:SetPoint("RIGHT", card.close, "LEFT", -2, 0)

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

    card.slots = Parts.slots(card, 24)
    card.state = Theme.text(card, "meta", colors.successText)
    card.state:SetJustifyH("LEFT")
    card.state:SetWordWrap(true)
    card.hint = Theme.text(card, "meta", colors.muted)
    card.hint:SetWordWrap(true)
    card.hint:SetText(L.groupHudEmpty)
    card.people = {}
    for index = 1, MAX_PEOPLE do
        local row = Parts.personRow(card, self.core, function(status)
            self.message, self.messageUntil = status, (self.core.platform:time() or 0) + 5
            self:tick()
        end, true)
        row:Hide()
        card.people[index] = row
    end
    card.stop = Theme.actionButton(card, "red", L.signalWithdraw, 130, function()
        self.message = self.core.groups:withdraw(self.key)
        if self.message == "signalWithdrawn" then
            self.message = nil
            Parts.sound(self.core, "leave")
        else
            self.messageUntil = (self.core.platform:time() or 0) + 5
        end
        self:tick()
        self.ui:refresh()
    end, 24)
    card.stop:SetPoint("BOTTOMLEFT", PAD, PAD)
    card.details = Theme.actionButton(card, "secondary", L.groupHudOpen, 90, function()
        self:open(self.key)
    end, 24)
    card.details:SetPoint("BOTTOMRIGHT", -PAD, PAD)

    local function finishDrag()
        if not card.dragging then
            return
        end
        card:StopMovingOrSizing()
        card.dragging = false
        local saved, x, y = self:saved(), card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if saved and x and y and cx and cy and width > 0 and height > 0 then
            saved.x = math.max(-0.5, math.min(0.5, (x - cx) / width))
            saved.y = math.max(-0.5, math.min(0.5, (y + card:GetHeight() / 2 - cy) / height))
        end
        self:place()
    end
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    header:SetScript("OnDragStop", finishDrag)
    card:SetScript("OnHide", finishDrag)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:SetScript("OnEvent", function()
        self:place()
    end)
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
    elseif Model.joinable(row) then
        state.status = Parts.interested(#state.people)
    end
    return state
end

function Hud:present(state)
    local card = self.card
    card.band:show(state.key, Parts.subject(self.core, state.row))
    Theme.setText(card.name, Widgets.display(state.name))
    local message = self.message and L[self.message]
    Theme.setText(card.waiting, message or state.waiting)
    card.waiting:SetTextColor(unpack(message and colors.goldTitle or colors.railText))
    local y = HEADER + BAND + PAD
    card.slots:SetShown(state.seats ~= nil)
    card.state:ClearAllPoints()
    if state.seats then
        card.slots:ClearAllPoints()
        card.slots:SetPoint("TOPLEFT", PAD, -y)
        card.slots:set(state.seats)
        y = y + 24 + 7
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
    control:SetScript("OnEnter", function(owner)
        local lines = {}
        for _, state in ipairs(self.states or {}) do
            lines[#lines + 1] = { Widgets.display(state.name), state.waiting }
        end
        for _, action in ipairs(L.groupHudMinimapActions) do
            lines[#lines + 1] = action
        end
        Theme.showTooltip(owner, L.groupHudMinimap, lines)
    end)
    control:SetScript("OnLeave", Theme.hideTooltip)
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
    if #states == 0 then
        self.key, self.message = nil, nil
        self:hide()
        return
    end
    if self.message and now and now >= (self.messageUntil or 0) then
        self.message = nil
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
        self:place()
        self.card:Show()
    end
end
