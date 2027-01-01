local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Parts = addon.SignalModel, addon.GroupParts

-- The quick panel of the group search, one click from the button beside the
-- minimap: the searches of the guild that wait for an answer, the last dungeon
-- searched and those with something for the player, the role and one gold button
-- that searches or joins. The rows come from GroupOffers; the page Compagni keeps
-- everything else.
local Quick = {}
Quick.__index = Quick
addon.GroupQuick = Quick

local WIDTH, HEADER, PAD, ROW, ROWS = 300, 26, 10, 42, 3
local colors, texts = Theme.colors, L.groupQuick

function Quick.new(ui)
    return setmetatable({ ui = ui, core = ui.core }, Quick)
end

-- { x, y } like the search window, and nothing else.
local function saved(self)
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.groupQuick) ~= "table" then
        record.groupQuick = {}
    end
    return record.groupQuick
end

local function buildHeader(self, card)
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    Theme.hint(header, texts.move)
    Theme.icon(header, "groups", 15, colors.goldTitle):SetPoint("LEFT", 8, 0)
    local title = Theme.text(header, "panel", colors.goldTitle)
    title:SetPoint("LEFT", 29, 0)
    title:SetText(texts.title)
    card.close = Theme.iconButton(header, "close", texts.close, 18, function()
        self:close()
    end)
    card.close:SetPoint("RIGHT", -4, 0)
    card.header = header
end

-- One thing to choose: a dungeon with its picture, or a search of the guild.
local function buildRow(self, card)
    local control = CreateFrame("Button", nil, card)
    control:SetHeight(ROW)
    control:SetScript("OnClick", function()
        self.chosen, self.message = control.entry, nil
        self:refresh()
    end)
    control.band = Parts.band(control, self.core)
    control.band:SetAllPoints()
    local top = control.band.top
    control.shade = Theme.roundGround(top, colors.selected, nil, "BACKGROUND")
    control.shade:SetAlpha(0.45)
    control.edges = Theme.roundLine(top, colors.goldTitle)
    control.mark = Theme.rectangle(top, colors.goldTitle, "ARTWORK")
    Theme.sideMark(control.mark, top)
    control.mark:SetWidth(4)
    control.tag = Theme.text(top, "meta", colors.railText)
    control.tag:SetPoint("TOPRIGHT", -9, -7)
    control.label = Theme.text(top, "body", colors.text)
    control.label:SetPoint("TOPLEFT", 13, -6)
    control.label:SetPoint("RIGHT", control.tag, "LEFT", -6, 0)
    control.label:SetWordWrap(false)
    control.line = Theme.text(top, "meta", colors.successText)
    control.line:SetPoint("TOPLEFT", 13, -24)
    control.line:SetPoint("RIGHT", -9, 0)
    control.line:SetWordWrap(false)
    -- For the joystick, which starts from the first thing with a name.
    function control.GetText()
        return control.label:GetText()
    end
    control.verb = L.gamepadBoards.choose
    return control
end

local function build(self)
    -- The panel of a rehearsal is another one: the name, for Escape, stays with
    -- the real.
    local name = not self.core.rehearsal and "ViperiumGroupQuickFrame" or nil
    local card = CreateFrame("Frame", name, UIParent)
    local special = _G.UISpecialFrames
    if name and type(special) == "table" then
        special[#special + 1] = name
    end
    card:Hide()
    card:SetFrameStrata("HIGH")
    card:SetSize(WIDTH, 260)
    card:EnableMouse(true)
    Theme.raise(card, { 0.055, 0.078, 0.067, 0.96 })
    buildHeader(self, card)
    card.rows = {}
    for index = 1, ROWS do
        card.rows[index] = buildRow(self, card)
    end
    card.empty = Theme.text(card, "body", colors.secondary)
    card.empty:SetWidth(WIDTH - 2 * PAD)
    card.empty:SetWordWrap(true)
    card.empty:SetText(texts.empty)
    card.all = Theme.link(card, texts.all, function()
        self:openPage(true)
    end)
    card.others = Theme.link(card, texts.others, function()
        self:openPage(false)
    end)
    card.roles = Parts.roleChoice(card, 30, function(mask)
        self.core.groups:chooseRoles(mask)
        self:refresh()
    end)
    card.sign = Theme.icon(card, "notifications", 14, colors.gold)
    card.told = Theme.text(card, "meta", colors.secondary)
    card.told:SetWidth(WIDTH - 2 * PAD - 21)
    card.told:SetWordWrap(false)
    card.go = Theme.actionButton(card, "primary", "", WIDTH - 2 * PAD, function()
        self:go()
    end, 30)
    card.silence = Theme.text(card, "meta", colors.muted)
    card.silence:SetText(texts.muted)
    card.wake = Theme.link(card, texts.wake, function()
        self.core.groups:unmute()
        self:refresh()
    end)
    self.options = {
        saved = function()
            return saved(self)
        end,
    }
    card.place = addon.GuideWindow.movable(card, card.header, self.options)
    self.card = card
    return card
end

-- Where it opens until the player moves it: beside its button, towards the middle
-- of the screen.
local function beside(self)
    local options, button = self.options, self.ui.groupHud and self.ui.groupHud.minimap
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local x, y
    if button and button:IsVisible() then
        x, y = button:GetCenter()
    end
    if x and y and width > 0 and height > 0 then
        local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local away = WIDTH / 2 + 26
        x, y = x * scale, y * scale
        options.x = (x + (x > width / 2 and -away or away)) / width - 0.5
        options.y = (y + 14) / height - 0.5
    else
        options.x, options.y = 0.28, 0.32
    end
end

function Quick:shown()
    return self.card ~= nil and self.card:IsShown()
end

--- Opens the panel. Returns false when the searches are not ready.
function Quick:open()
    if not self.core.platform:serverTime() or not self.core.groups:ready() then
        Widgets.printLine(L.signalUnavailable)
        return false
    end
    local card = self.card or build(self)
    self.chosen, self.message = nil, nil
    self.core.groups:touch()
    self:refresh()
    beside(self)
    card.place()
    card:Show()
    return true
end

function Quick:close()
    if self.card then
        self.card:Hide()
    end
end

function Quick:toggle()
    if self:shown() then
        self:close()
    else
        self:open()
    end
end

--- Opens the page Compagni: the form with every dungeon, or the board. The panel
--- closes over the open window, so that the joystick passes to it: only then the
--- page is the one that the player uses.
function Quick:openPage(form)
    local chosen = self.chosen
    self.ui:openFromOutside("groups")
    self:close()
    local view = self.ui:viewOf("groups")
    if view and form then
        view:begin("dungeon", chosen and chosen.activity)
    elseif view then
        view:open()
    end
end

-- The rows now, with the chosen one still among them: nothing may change under
-- the pointer.
local function read(self, at)
    local service = self.core.groups
    local rows, chosen = service:quickRows(at), self.chosen
    if not chosen then
        self.chosen = rows[1]
        return rows
    end
    for _, row in ipairs(rows) do
        if row.id == chosen.id then
            self.chosen = row
            return rows
        end
    end
    if chosen.activity then
        local entry = service:openFor(chosen.activity.id, at)
        chosen.key, chosen.row = entry and entry.key, entry and entry.row
        chosen.own = entry and entry.own or nil
        rows[math.min(#rows + 1, ROWS)] = chosen
    else
        self.chosen = rows[1]
    end
    return rows
end

-- What a row says under its name, and whether somebody is looking there.
local function describe(self, entry, at)
    local service = self.core.groups
    local row = entry.row
    if not row then
        local activity = entry.activity
        local line = Parts.needsLine(service.needs:dungeon(activity, at))
        return line or L.signalLevelRange:format(activity.low, math.min(activity.high, 60)), false
    elseif entry.own then
        return texts.own, true
    end
    local member = self.core.roster.members[row.owner]
    local name = Parts.classed(member and member.target, member and member.classID)
    if service:wants(entry.key, self.core.character) then
        return texts.answered:format(name), true
    elseif row.kind ~= "dungeon" then
        return (row.kind == "help" and texts.helping or texts.company):format(name), true
    end
    local _, _, free = Model.seat(service:people(entry.key))
    return texts.seeking:format(name, #Parts.places - free.T - free.H - free.D, #Parts.places), true
end

local function drawRow(self, control, entry, at)
    local service, chosen = self.core.groups, entry == self.chosen
    control.entry = entry
    local subject = entry.row
        or { kind = "dungeon", activity = entry.activity.id, activityName = entry.activity.name }
    control.band:show(entry.id, Parts.subject(self.core, subject))
    Theme.setText(
        control.label,
        Widgets.display(entry.activity and entry.activity.name or service:label(entry.row))
    )
    control.label:SetTextColor(unpack(chosen and colors.goldBright or colors.text))
    local line, looking = describe(self, entry, at)
    Theme.setText(control.line, line)
    control.line:SetTextColor(unpack(looking and colors.goldTitle or colors.successText))
    Theme.setText(control.tag, entry.last and texts.last or "")
    control.shade:SetShown(chosen)
    control.mark:SetShown(chosen)
    Theme.showOutline(control.edges, chosen)
end

-- What the gold button does for the chosen row, and the line over it.
local function offer(self, at)
    local service, entry = self.core.groups, self.chosen
    local row = entry.row
    if entry.own then
        return { caption = texts.open, kind = "secondary", icon = "groups", line = texts.ownHint }
    elseif row then
        local people = service:people(entry.key)
        local _, _, free = Model.seat(people)
        local line = row.kind == "dungeon" and Parts.missing(free) or Parts.interested(#people - 1)
        local answered = service:wants(entry.key, self.core.character)
        return {
            caption = answered and L.signalInterestCancel or L.signalInterested,
            kind = answered and "secondary" or "primary",
            icon = "groups",
            line = line,
            roles = row.kind == "dungeon" and not answered,
        }
    end
    local activity = entry.activity
    local count = service:audience({
        kind = "dungeon",
        minimum = activity.minimum,
        low = activity.low,
        high = activity.high,
    })
    return {
        caption = texts.search,
        kind = "primary",
        icon = "notifications",
        line = count == 0 and L.groupsAudienceNone
            or count == 1 and L.groupsAudienceOne
            or L.groupsAudience:format(count),
        roles = true,
    }
end

function Quick:refresh()
    local card, service = self.card, self.core.groups
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    local rows = read(self, at)
    local y = HEADER + 8
    for index, control in ipairs(card.rows) do
        local entry = rows[index]
        control:SetShown(entry ~= nil)
        if entry then
            control:SetPoint("TOPLEFT", PAD, -y)
            control:SetPoint("TOPRIGHT", -PAD, -y)
            drawRow(self, control, entry, at)
            y = y + ROW + 4
        end
    end
    card.empty:SetShown(#rows == 0)
    if #rows == 0 then
        card.empty:SetPoint("TOPLEFT", PAD + 2, -y)
        y = y + 38
    end
    card.all:SetPoint("TOPLEFT", PAD + 2, -(y + 2))
    card.others:SetPoint("TOPRIGHT", -PAD - 2, -(y + 2))
    y = y + 32
    local does = self.chosen and offer(self, at)
    card.roles:SetShown(does and does.roles or false)
    if does and does.roles then
        card.roles:SetPoint("TOPLEFT", PAD, -y)
        card.roles:SetPoint("TOPRIGHT", -PAD, -y)
        card.roles:set(service:myRoles())
        y = y + 38
    end
    for _, part in ipairs({ card.sign, card.told, card.go }) do
        part:SetShown(does and true or false)
    end
    if does then
        card.sign:SetPoint("TOPLEFT", PAD + 1, -(y + 1))
        card.told:SetPoint("TOPLEFT", PAD + 21, -(y + 2))
        Theme.setIcon(card.sign, does.icon, colors.gold)
        Theme.fitText(card.told, self.message and L[self.message] or does.line, "meta")
        card.told:SetTextColor(unpack(self.message and colors.goldTitle or colors.secondary))
        y = y + 24
        card.go:SetPoint("TOPLEFT", PAD, -y)
        if card.go.kind ~= does.kind then
            Theme.styleButton(card.go, does.kind)
        end
        Theme.setText(card.go, does.caption)
        y = y + 30 + PAD
    end
    local muted = service:muted(at)
    card.silence:SetShown(muted)
    card.wake:SetShown(muted)
    if muted then
        card.silence:SetPoint("TOPLEFT", PAD + 2, -(y + 2))
        card.wake:SetPoint("TOPRIGHT", -PAD - 2, -(y - 4))
        y = y + 24
    end
    card:SetHeight(y)
end

--- The gold button: opens the player's own search, answers that of another or
--- starts a new one. The panel closes when it worked; the window of the search
--- takes its place.
function Quick:go()
    local service, entry = self.core.groups, self.chosen
    local at = self.core.platform:serverTime()
    if not entry or not at then
        return
    end
    local status, done
    if entry.own then
        self.ui.groupHud:open(entry.key)
        self:close()
        return
    elseif entry.key then
        if service:wants(entry.key, self.core.character) then
            status = service:setInterest(entry.key, false)
        else
            status = service:join(entry.key)
        end
        done = status == "signalInterestAdded" or status == "signalInterestRemoved"
        if done then
            Widgets.printLine(L[status])
        end
    else
        status, done = service:publish(service:dungeonInput(entry.activity, at))
    end
    if done then
        self:close()
        self.ui:refreshFloating()
        self.ui:refresh()
        return
    end
    self.message = status
    self:refresh()
end

--- Every half second while it is open. What is on it was looked at.
function Quick:tick()
    if not self:shown() then
        return
    end
    local at = self.core.platform:serverTime()
    if not at or not self.core.groups:ready() then
        self:close()
        return
    end
    self.core.groups:seeOffers(at)
    self:refresh()
end
