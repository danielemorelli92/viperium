local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, texts = Theme.colors, L.tours
-- The window of a round while playing: the stop to do now, what to do
-- meanwhile, what comes after and, at the end, what gives too little and where
-- to go next. QuestTours decides what it shows; the arrow goes on by itself, so
-- its only button is "Salta".
local Card = {}
Card.__index = Card
addon.QuestTourCard = Card

local Window, Words = addon.GuideWindow, addon.QuestTourWords
local WIDTH, PAD, LINE = 320, 12, 20
local INNER = WIDTH - 2 * PAD
-- Quests better left named at most, before "e altre N".
local NAMED = 2
-- Seconds before "Abbandona" takes its confirmation: a second press in a row is
-- not an answer.
Card.pause = 0.5
local display = addon.Widgets.display

function Card.new(ui)
    return setmetatable({ ui = ui, core = ui.core, lines = {} }, Card)
end

function Card:saved()
    local record = self.core.tours:record()
    if not record then
        return nil
    end
    if type(record.questTourCard) ~= "table" then
        record.questTourCard = {}
    end
    return record.questTourCard
end

local function build(self)
    local tours = self.core.tours
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("MEDIUM")
    Theme.solid(frame)
    frame:SetWidth(WIDTH)
    Window.ground(frame)
    local header = Window.addHeader(frame, {
        icon = "quest",
        move = texts.move,
        closeTip = texts.close,
        close = function()
            tours:stop()
            self:close()
        end,
        collapseTip = texts.collapse,
        collapse = function()
            local saved = self:saved()
            if saved then
                saved.small = not saved.small or nil
                self.drawn = nil
                self:tick()
            end
        end,
    })
    Window.setBadge(frame, false)
    -- The zone behind the name, under the shade of the header.
    frame.headerGround:Hide()
    local cut = CreateFrame("Frame", nil, frame)
    cut:SetAllPoints(header)
    cut:SetClipsChildren(true)
    cut:SetFrameLevel(math.max(0, (header:GetFrameLevel() or 1) - 1))
    frame.zone = CreateFrame("Frame", nil, cut)
    frame.zone:SetSize(WIDTH - 2, Window.header)
    frame.zone:SetPoint("CENTER")
    frame.tiles = {}
    Window.addStep(frame)
    frame.place = Window.movable(frame, header, {
        saved = function()
            return self:saved()
        end,
        x = 0.34,
        y = 0.2,
    })
    local function button(caption, action)
        local control = Theme.button(frame, caption, 120, 26, action, true)
        Theme.buttonFont(control, "meta")
        return control
    end
    frame.skip = button(texts.skip, function()
        tours:skip()
        self:tick()
    end)
    Theme.hint(frame.skip, texts.skip, { texts.skipTip })
    frame.abandon = button(texts.abandon, function()
        self:answer()
    end)
    frame.keep = button(texts.keep, function()
        local state = self.state
        if self.asked then
            self.asked = nil
        elseif state and state.mission then
            tours:keep(state.mission.id)
        end
        self.drawn = nil
        self:tick()
    end)
    Theme.hint(frame.keep, texts.keep, { texts.keepTip })
    frame.go = button("", function()
        local state = self.state
        if state and state.row then
            tours:start(state.row.id)
            self:tick()
        end
    end)
    frame.other = button(texts.other, function()
        self.ui:openFromOutside("rewardExperience", { kind = "zones" })
    end)
    frame:Hide()
    self.frame = frame
    return frame
end

function Card:small()
    local saved = self:saved()
    return saved ~= nil and saved.small == true
end

-- "Abbandona" asks first, in the window itself, and says what goes with it.
function Card:answer()
    local state, tours = self.state, self.core.tours
    local mission = state and state.mission
    if not mission then
        return
    end
    if self.asked ~= mission.id then
        self.asked, self.items = mission.id, tours:lost(mission.id)
        self.askedAt = self.core.platform:time()
        -- The joystick goes to the button that keeps it (GamepadPage.read).
        self.frame.begin = self.frame.keep
    elseif (self.core.platform:time() or 0) - (self.askedAt or 0) < Card.pause then
        return
    else
        self.asked = nil
        local name = display(mission.name)
        if self.core.platform:inCombat() then
            addon.Widgets.printLine(L.why.combat)
        elseif tours:canAbandon(mission.id) and tours:abandon(mission.id) then
            addon.Widgets.printLine(texts.abandoned:format(name))
        else
            addon.Widgets.printLine(texts.abandonFailed:format(name))
            tours:keep(mission.id)
        end
    end
    self.drawn = nil
    self:tick()
end

-- Drawing -----------------------------------------------------------------------

-- A line of the window: a sign or a word in gold, the text and a count.
local function lineOf(self, index)
    local line = self.lines[index]
    if not line then
        local frame = self.frame
        line = {
            sign = frame:CreateTexture(nil, "ARTWORK"),
            lead = Theme.text(frame, "body", colors.goldTitle),
            text = Theme.text(frame, "body", colors.text),
            count = Theme.text(frame, "body", colors.successText),
        }
        line.sign:SetSize(16, 16)
        line.lead:SetWordWrap(false)
        line.text:SetWordWrap(false)
        self.lines[index] = line
    end
    return line
end

-- Adds a line at `y`: { sign?, lead?, leadColor?, text, color?, count?, title? }.
local function add(self, y, data)
    self.used = self.used + 1
    local line, frame, x = lineOf(self, self.used), self.frame, PAD
    line.sign:SetShown(data.sign ~= nil)
    if data.sign then
        line.sign:SetTexture(data.sign)
        line.sign:ClearAllPoints()
        line.sign:SetPoint("TOPLEFT", frame, "TOPLEFT", x - 2, -y - 1)
        x = x + 18
    end
    line.lead:SetShown(data.lead ~= nil)
    if data.lead then
        Theme.setText(line.lead, data.lead)
        line.lead:SetTextColor(unpack(data.leadColor or colors.goldTitle))
        line.lead:ClearAllPoints()
        line.lead:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y - 2)
        x = x + math.ceil(Theme.textWidth(line.lead, 7)) + 7
    end
    line.count:SetShown(data.count ~= nil)
    Theme.setText(line.count, data.count or "")
    local room = WIDTH - PAD - x - (data.count and math.ceil(Theme.textWidth(line.count, 7)) + 7 or 0)
    Theme.font(line.text, data.title and "panel" or "body")
    line.text:SetTextColor(unpack(data.color or colors.text))
    line.text:ClearAllPoints()
    line.text:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y - (data.title and 0 or 2))
    line.text:SetWidth(0)
    Theme.fitText(line.text, data.text, data.title and "panel" or "body", math.max(20, room))
    line.text:SetWidth(math.min(math.max(20, room), math.ceil(Theme.textWidth(line.text, 7)) + 2))
    line.text:Show()
    line.count:ClearAllPoints()
    line.count:SetPoint("LEFT", line.text, "RIGHT", 5, 0)
    return y + (data.title and LINE + 4 or LINE)
end

local draw = {}

-- Out of the zone: what to take to get there, then the stop that waits.
function draw.travel(self, state, y)
    local platform = self.core.platform
    local name = addon.NameCatalog.zoneName(platform, state.zone) or state.round.name
    y = add(self, y, { text = texts.reach:format(display(name)), title = true })
    for _, row in ipairs(Words.way(platform, state.way)) do
        y = add(self, y, {
            lead = row.lead,
            leadColor = colors.muted,
            text = row.text,
            color = row.muted and colors.secondary or colors.text,
        })
    end
    Window.placeStep(self.frame, self.top, y + 4, colors.success)
    y = add(self, y + 12, { lead = texts.next, text = display(state.stop.title), color = colors.secondary })
    if state.stop.zone then
        y = Window.placeActions(self.frame, { self.frame.skip }, WIDTH - PAD - 84, y + 6, 84)
    end
    return y
end

function draw.stop(self, state, y)
    local stop, round = state.stop, state.round
    y = add(self, y, { text = display(stop.title), title = true })
    for _, row in ipairs(Words.words(stop, 3)) do
        y = add(self, y, {
            sign = row.sign,
            lead = row.lead,
            leadColor = colors.muted,
            text = row.text,
            count = row.count,
            color = row.kind == "work" and colors.secondary or colors.text,
        })
    end
    Window.placeStep(self.frame, self.top, y + 4, colors.success)
    y = y + 12
    local refused = Words.refusedAt(round, stop)
    if #refused > 0 then
        y = add(self, y, { text = texts.notTake, color = colors.dangerText })
        for index, mission in ipairs(refused) do
            if index > NAMED and #refused > NAMED + 1 then
                local rest = #refused - NAMED
                y = add(self, y, { text = texts.others:format(rest), color = colors.muted })
                break
            end
            y = add(self, y, {
                lead = "×",
                leadColor = colors.dangerText,
                text = ("%s  %s"):format(
                    display(mission.name),
                    Theme.colored(Words.reason(self.core.platform, mission) or "", colors.muted)
                ),
            })
        end
    end
    for index, row in ipairs(round.meanwhile) do
        if index > 2 then
            break
        end
        y = add(self, y, {
            lead = texts.meanwhile,
            text = display(row.target and addon.GameNames.npc(row.target, true) or row.mission.name),
            count = addon.QuestTourStops.progress(row.objective),
        })
    end
    local piece, number, here = Words.prize(round, stop)
    if piece then
        local name = Theme.colored(display(piece.name), Theme.qualityColor(Theme.itemQuality(piece.id)))
        y = add(self, y, {
            lead = texts.reward,
            text = here and name or texts.rewardAt:format(name, number),
        })
    end
    if state.following then
        y = add(
            self,
            y,
            { lead = texts.next, text = display(state.following.title), color = colors.secondary }
        )
    end
    local news = self.core.tours:news()
    if news then
        y = add(self, y, { text = texts.added:format(display(news)), color = colors.successText })
    end
    if addon.QuestTours.skippable(stop) then
        y = Window.placeActions(self.frame, { self.frame.skip }, WIDTH - PAD - 84, y + 6, 84)
    end
    return y
end

function draw.leave(self, state, y)
    local mission, frame = state.mission, self.frame
    local asking = self.asked == mission.id
    if asking then
        y = add(self, y, { text = texts.confirm:format(display(mission.name)), title = true })
        y = add(self, y, {
            text = self.items and self.items[1] and texts.confirmItems:format(table.concat(self.items, ", "))
                or texts.confirmNone,
            color = colors.secondary,
        })
    else
        local worth = math.floor((mission.share or 0) * 100 + 0.5)
        y = add(
            self,
            y,
            { text = state.count > 1 and texts.leaveTitle or texts.leaveOne, color = colors.muted }
        )
        y = add(self, y, { text = display(mission.name), title = true })
        y = add(self, y, {
            text = texts.leaveXP:format(worth, addon.grouped(mission.xp), addon.grouped(mission.full)),
        })
        local part = math.floor((mission.part or 0) * 100 + 0.5)
        y = add(self, y, {
            text = part > 0 and texts.leavePart:format(part) or texts.leaveNone,
            color = colors.secondary,
        })
    end
    Window.placeStep(frame, self.top, y + 4, colors.danger)
    y = y + 12
    if state.following and not asking then
        y = add(
            self,
            y,
            { lead = texts.next, text = display(state.following.name), color = colors.secondary }
        )
    end
    Theme.setText(frame.keep, asking and L.eventKeep or texts.keep)
    y = Window.placeActions(frame, { frame.abandon, frame.keep }, PAD, y + 4, INNER)
    Theme.styleButton(frame.abandon, "red", true)
    return y
end

function draw.next(self, state, y)
    local row, frame = state.row, self.frame
    local same = row.id == state.round.zone
    local name = display(row.name)
    y = add(self, y, { text = texts.over, color = colors.muted })
    y = add(self, y, { text = (same and texts.again or texts.now):format(name), title = true })
    y = add(self, y, { text = Words.counts(row) })
    Window.placeStep(frame, self.top, y + 4, colors.success)
    Theme.setText(frame.go, same and texts.goOn or texts.go:format(name))
    return Window.placeActions(frame, { frame.go, frame.other }, PAD, y + 14, INNER, frame.go)
end

function draw.wait(self, _, y)
    y = add(self, y, { text = texts.over, title = true })
    y = add(self, y, { text = texts.wait, color = colors.secondary })
    Window.placeStep(self.frame, self.top, y + 4, colors.success)
    return y + 4
end

function draw.over(self, _, y)
    y = add(self, y, { text = texts.over, title = true })
    y = add(self, y, { text = texts.overText, color = colors.secondary })
    y = add(self, y, { text = texts.overGroup, color = colors.secondary })
    Window.placeStep(self.frame, self.top, y + 4, colors.success)
    return y + 4
end

-- What the window says, as text: drawn again only when it is another one.
local function sign(self, state)
    return table.concat({
        state.kind,
        self.core.tours.version,
        tostring(self.core.tours:news()),
        tostring(self.asked),
        tostring(self:small()),
        state.mission and state.mission.id or state.row and state.row.id or "",
        state.count or "",
        state.way and (state.way.flying and "flying" or state.way.id) or "",
    }, "|")
end

function Card:close()
    self.drawn, self.asked = nil, nil
    if self.frame then
        self.frame:Hide()
    end
end

function Card:show(state)
    local frame = self.frame or build(self)
    self.state = state
    if state.kind ~= "leave" or state.mission.id ~= self.asked then
        self.asked, frame.begin = nil, nil
    end
    local said = sign(self, state)
    if self.drawn == said and frame:IsShown() then
        return
    end
    self.drawn = said
    local round, small = state.round, self:small()
    Theme.setText(frame.heading, display(round.name))
    local stop = state.stop
    Theme.setText(frame.count, stop and stop.number and texts.of:format(stop.number, round.total) or "")
    if frame.collapse.icon then
        frame.collapse.icon:SetRotation(small and 0 or math.pi)
    end
    addon.Art.drawMap(frame.zone, self.core.platform, round.zone, WIDTH - 2, Window.header, frame.tiles, 0.9)
    Window.setProgress(
        frame,
        stop and stop.number and round.done or 1,
        stop and stop.number and round.total or 1,
        WIDTH,
        true
    )
    for _, control in ipairs({ frame.skip, frame.abandon, frame.keep, frame.go, frame.other }) do
        control:Hide()
    end
    self.used, self.top = 0, Window.header + Window.progress + 1
    local bottom = self.top
    if small then
        frame.step:Hide()
        frame.strip:Hide()
    else
        frame.step:Show()
        frame.strip:Show()
        bottom = draw[state.kind](self, state, self.top + 9) + PAD
    end
    for index = self.used + 1, #self.lines do
        for _, region in pairs(self.lines[index]) do
            region:Hide()
        end
    end
    frame:SetHeight(bottom)
    frame.place()
    frame:Show()
end

--- Every half second while Viperium runs.
function Card:tick()
    local state = self.core.tours:tick()
    if state then
        self:show(state)
    else
        self:close()
    end
end
