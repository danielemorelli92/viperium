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

-- As in the group finder of the game: the roles on top, the dungeons in a list
-- that scrolls and the large button at the foot.
local WIDTH, HEADER, PAD, ROW = 420, 32, 14, 46
local ROLES, FOOT, OTHERS, SLOT = 74, 38, 160, 20
-- The dungeons in sight, with none, one or two searches of the guild over them.
local SIGHT = { [0] = 5, 4, 3 }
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
    Theme.icon(header, "groups", 17, colors.goldTitle):SetPoint("LEFT", 11, 0)
    local title = Theme.text(header, "panel", colors.goldTitle)
    title:SetPoint("LEFT", 35, 0)
    title:SetText(texts.title)
    card.close = Theme.iconButton(header, "close", texts.close, 22, function()
        self:close()
    end)
    card.close:SetPoint("RIGHT", -4, 0)
    card.header = header
end

-- One thing to choose: a dungeon with its picture, or a search of the guild with
-- the places that are taken.
local function buildRow(self, parent)
    local control = CreateFrame("Button", nil, parent)
    control:SetHeight(ROW)
    control:SetScript("OnClick", function()
        self.chosen, self.message = control.entry, nil
        self:refresh()
    end)
    control.band = Parts.band(control, self.core)
    control.band:SetPoint("TOPLEFT", 0, 0)
    control.band:SetPoint("BOTTOMRIGHT", 0, 1)
    local top = control.band.top
    -- Behind the words, as far as they go: the pictures are bright there.
    local dark = Theme.hex("#0A0F0D", 0.82)
    local calm = top:CreateTexture(nil, "BACKGROUND", nil, -2)
    calm:SetPoint("TOPLEFT")
    calm:SetPoint("BOTTOMLEFT")
    calm:SetWidth(ROW * 4)
    calm:SetColorTexture(unpack(dark))
    local fade = top:CreateTexture(nil, "BACKGROUND", nil, -2)
    fade:SetPoint("TOPLEFT", calm, "TOPRIGHT")
    fade:SetPoint("BOTTOMLEFT", calm, "BOTTOMRIGHT")
    fade:SetWidth(ROW * 2.8)
    Theme.gradient(fade, dark, { dark[1], dark[2], dark[3], 0 }, "HORIZONTAL")
    control.shade = Theme.roundGround(top, colors.selected, nil, "BACKGROUND")
    control.shade:SetAlpha(0.5)
    control.edges = Theme.roundLine(top, colors.goldTitle)
    control.hover = Theme.roundGround(top, colors.hover, nil, "ARTWORK")
    control.hover:Hide()
    control:SetScript("OnEnter", function()
        control.hover:Show()
    end)
    control:SetScript("OnLeave", function()
        control.hover:Hide()
    end)
    -- The round mark of a choice among many.
    control.ring = Theme.icon(top, "ring", 16, colors.frame)
    control.ring:SetPoint("LEFT", 11, 0)
    control.dot = Theme.icon(top, "dot", 16, colors.goldBright)
    control.dot:SetPoint("CENTER", control.ring, "CENTER")
    control.tag = Theme.text(top, "meta", colors.railText)
    control.tag:SetPoint("TOPRIGHT", -10, -9)
    control.slots = Parts.slots(top, SLOT)
    control.slots:SetPoint("RIGHT", -10, 0)
    control.label = Theme.text(top, "body", colors.text)
    control.label:SetWordWrap(false)
    control.line = Theme.text(top, "meta", colors.successText)
    control.line:SetWordWrap(false)
    -- For the joystick, which starts from the first thing with a name.
    function control.GetText()
        return control.label:GetText()
    end
    control.verb = L.gamepadBoards.choose
    return control
end

-- The searches of the guild, then the dungeons, those of the level or all of
-- them, in a box that scrolls.
local function buildLists(self, card)
    card.now = Theme.caption(card, texts.now)
    card.calling = {}
    for index = 1, #SIGHT do
        card.calling[index] = buildRow(self, card)
    end
    card.which = Theme.caption(card, texts.which)
    card.levels = Theme.segmented(card, { { "near", texts.near }, { "all", texts.all } }, function(key)
        self.everything, self.message = key == "all", nil
        card.scroll:SetVerticalScroll(0)
        self:refresh()
    end, 26)
    card.levels.layout()
    local shell = CreateFrame("Frame", nil, card)
    Theme.roundBox(shell, colors.content, colors.panelEdge)
    local scroll = CreateFrame("ScrollFrame", nil, shell, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -21, 1)
    Theme.styleScrollBar(scroll)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 2 * PAD - 22, 1)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnVerticalScroll", function()
        self:drawRows()
    end)
    card.shell, card.scroll, card.content, card.rows = shell, scroll, content, {}
    card.empty = Theme.text(shell, "body", colors.secondary)
    card.empty:SetPoint("TOPLEFT", 12, -14)
    card.empty:SetPoint("TOPRIGHT", -12, -14)
    card.empty:SetWordWrap(true)
    card.empty:SetText(texts.empty)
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
    card:SetSize(WIDTH, 440)
    card:EnableMouse(true)
    Theme.raise(card, { 0.055, 0.078, 0.067, 0.96 })
    buildHeader(self, card)
    card.asked = Theme.caption(card, texts.role)
    card.roles = Parts.roleChoice(card, ROLES, function(mask)
        self.core.groups:chooseRoles(mask)
        self:refresh()
    end, true)
    buildLists(self, card)
    card.others = Theme.actionButton(card, "secondary", texts.others, OTHERS, function()
        self:openPage()
    end, FOOT)
    Theme.hint(card.others, texts.others, { texts.othersHint })
    card.sign = Theme.icon(card, "notifications", 14, colors.gold)
    card.told = Theme.text(card, "meta", colors.secondary)
    card.told:SetWidth(WIDTH - 2 * PAD - 21)
    card.told:SetWordWrap(false)
    card.go = Theme.actionButton(card, "primary", "", WIDTH - 2 * PAD - OTHERS - 8, function()
        self:go()
    end, FOOT)
    card.silence = Theme.text(card, "meta", colors.muted)
    card.silence:SetText(texts.muted)
    card.wake = Theme.actionButton(card, "secondary", texts.wake, 96, function()
        self.core.groups:unmute()
        self:refresh()
    end, 26)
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
    self.chosen, self.message, self.apart, self.known = nil, nil, nil, {}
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

--- Opens the board of the page Compagni. The panel closes over the open window, so
--- that the joystick passes to it: only then the page is the one that the player
--- uses.
function Quick:openPage()
    self.ui:openFromOutside("groups")
    self:close()
    local view = self.ui:viewOf("groups")
    if view then
        view:open()
    end
end

-- What is still offered stays in the table of before, which is how the joystick
-- finds again the row it stands on, also when that one has moved.
local function keep(self, rows)
    for index, row in ipairs(rows) do
        local known = self.known[row.id]
        if known then
            known.key, known.row, known.own, known.activity = row.key, row.row, row.own, row.activity
            rows[index] = known
        else
            self.known[row.id] = row
        end
    end
end

-- The rows now, with the chosen one still among them: nothing may change under
-- the pointer, so the searches that come find their place once it is away.
local function read(self, at)
    local card, chosen = self.card, self.chosen
    if not (card:IsShown() and card:IsMouseOver()) then
        self.apart = nil
    end
    self.calling, self.list = self.core.groups:quickRows(at, self.everything, self.apart)
    keep(self, self.calling)
    keep(self, self.list)
    if not self.apart then
        self.apart, self.places = {}, #self.calling
        for _, row in ipairs(self.calling) do
            self.apart[row.key] = true
        end
    end
    self.chosen = nil
    for _, rows in ipairs({ self.calling, self.list }) do
        for _, row in ipairs(rows) do
            if chosen and row.id == chosen.id then
                self.chosen = row
            end
        end
    end
    self.chosen = self.chosen or self.calling[1] or self.list[1]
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
    return texts.company:format(name), true
end

-- What stands on the right of a row: the places of a dungeon already searched,
-- what else a search is for, or the levels of a dungeon.
local function drawEnd(self, control, entry)
    local row, activity, tag, color = entry.row, entry.activity, "", colors.railText
    local seats = row and row.kind == "dungeon" and Model.seat(self.core.groups:people(entry.key)) or nil
    if seats then
        control.slots:set(seats)
    elseif row then
        tag = texts.kinds[row.kind] or ""
    elseif activity.low > 0 then
        local level = self.core.groups:level() or activity.low
        tag = texts.levels:format(activity.low, math.min(activity.high, 60))
        color = level < activity.low and colors.dangerText or level > activity.high and colors.muted or color
    end
    control.slots:SetShown(seats ~= nil)
    Theme.setText(control.tag, tag)
    control.tag:SetTextColor(unpack(color))
    return seats and #Parts.places * (SLOT + 4) + 14 or math.ceil(Theme.textWidth(control.tag, 7)) + 20, seats
end

local function drawRow(self, control, entry, at, width)
    local service, chosen = self.core.groups, entry == self.chosen
    control.entry = entry
    local subject = entry.row
        or { kind = "dungeon", activity = entry.activity.id, activityName = entry.activity.name }
    control.band:show(entry.id, Parts.subject(self.core, subject))
    local right, seats = drawEnd(self, control, entry)
    local line, looking = describe(self, entry, at)
    for index, text in ipairs({ control.label, control.line }) do
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", 37, index == 1 and -7 or -26)
        text:SetWidth(width - 37 - (index == 2 and not seats and 10 or right))
    end
    Theme.setText(
        control.label,
        Widgets.display(entry.activity and entry.activity.name or service:label(entry.row))
    )
    control.label:SetTextColor(unpack(chosen and colors.goldBright or colors.text))
    Theme.fitText(control.line, line, "meta")
    control.line:SetTextColor(unpack(looking and colors.goldTitle or colors.successText))
    control.shade:SetShown(chosen)
    control.dot:SetShown(chosen)
    Theme.showOutline(control.edges, chosen)
end

function Quick:drawRows()
    local card, rows = self.card, self.list
    local at = self.core.platform:serverTime()
    if not rows or not at then
        return
    end
    local first = math.floor((card.scroll:GetVerticalScroll() or 0) / ROW)
    for index = 1, SIGHT[0] + 1 do
        local entry, control = rows[first + index], card.rows[index]
        if entry and not control then
            control = buildRow(self, card.content)
            card.rows[index] = control
        end
        if control then
            control:SetShown(entry ~= nil)
        end
        if entry then
            Widgets.span(control, card.content, 0, -(first + index - 1) * ROW, 0)
            drawRow(self, control, entry, at, card.content:GetWidth())
        end
    end
end

--- The row on screen of what is chosen, if it is in sight.
function Quick:chosenRow()
    for _, rows in ipairs({ self.card.calling, self.card.rows }) do
        for _, control in ipairs(rows) do
            if control:IsShown() and control.entry == self.chosen then
                return control
            end
        end
    end
end

-- What the gold button does for the chosen row, and the line over it.
local function offer(self)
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
    read(self, at)
    local y = HEADER + 10
    card.asked:SetPoint("TOPLEFT", PAD, -y)
    y = y + 18
    Widgets.span(card.roles, card, PAD, -y, PAD)
    card.roles:set(service:myRoles())
    y = y + ROLES + 12
    local calling = self.places
    card.now:SetShown(calling > 0)
    if calling > 0 then
        card.now:SetPoint("TOPLEFT", PAD, -y)
        y = y + 18
    end
    for index, control in ipairs(card.calling) do
        local entry = self.calling[index]
        control:SetShown(entry ~= nil)
        if entry then
            Widgets.span(control, card, PAD, -y, PAD)
            drawRow(self, control, entry, at, WIDTH - 2 * PAD)
        end
        y = y + (index <= calling and ROW or 0)
    end
    y = y + (calling > 0 and 9 or 0)
    card.which:SetPoint("TOPLEFT", PAD, -(y + 8))
    card.levels:SetPoint("TOPRIGHT", -PAD, -y)
    card.levels.select(self.everything and "all" or "near")
    y = y + 32
    Widgets.span(card.shell, card, PAD, -y, PAD)
    local sight = SIGHT[calling]
    card.shell:SetHeight(sight * ROW + 2)
    y = y + sight * ROW + 2 + 10
    card.empty:SetShown(#self.list == 0)
    -- The bar takes its place only when there is something to scroll.
    local bar = #self.list > sight and 21 or 1
    card.scroll:SetPoint("BOTTOMRIGHT", -bar, 1)
    card.content:SetSize(WIDTH - 2 * PAD - 1 - bar, math.max(1, #self.list * ROW))
    if card.scroll.ScrollBar then
        card.scroll.ScrollBar:SetShown(bar > 1)
    end
    self:drawRows()
    local does = self.chosen and offer(self)
    for _, part in ipairs({ card.sign, card.told, card.go }) do
        part:SetShown(does and true or false)
    end
    if does then
        card.sign:SetPoint("TOPLEFT", PAD + 1, -(y + 1))
        card.told:SetPoint("TOPLEFT", PAD + 21, -(y + 2))
        Theme.setIcon(card.sign, does.icon, colors.gold)
        Theme.fitText(card.told, self.message and L[self.message] or does.line, "meta")
        card.told:SetTextColor(unpack(self.message and colors.goldTitle or colors.secondary))
        if card.go.kind ~= does.kind then
            Theme.styleButton(card.go, does.kind)
        end
        Theme.setText(card.go, does.caption)
    end
    y = y + 26
    card.others:SetPoint("TOPLEFT", PAD, -y)
    card.go:SetPoint("TOPRIGHT", -PAD, -y)
    y = y + FOOT + PAD
    local muted = service:muted(at)
    card.silence:SetShown(muted)
    card.wake:SetShown(muted)
    if muted then
        card.silence:SetPoint("TOPLEFT", PAD + 1, -(y + 2))
        card.wake:SetPoint("TOPRIGHT", -PAD, -(y - 4))
        y = y + 22 + PAD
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
