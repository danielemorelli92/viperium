local _, addon = ...
-- Gilda › Raid di gilda, the line of the player: how one stands in the roster, the next
-- seven days to click and the hours, which open under it. The evenings are of the
-- person: the same for every roster.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Week, Page = addon.RosterWeek, addon.RosterPage
local text = L.roster
local Strip = {}
Strip.__index = Strip
addon.GoalsWeek = Strip

local line = Theme.textLine
local inset, chipGap, chipHeight, buttonHeight = 14, 5, 28, 28
local widest, narrowest = 66, 46
-- From this width the words, the days and the buttons stand on one line.
local wide = 900

local function width(region, each)
    return math.ceil(Theme.textWidth(region, each or 7)) + 2
end

local function palette(state)
    local styles = Theme.chipStyles
    if state == "busy" then
        return styles.green
    elseif state == "can" then
        return styles.gold
    elseif state == "usual" then
        -- Counted, but not said for this week: the edge without the ground.
        return { colors.surface, colors.gold, colors.goldTitle }
    end
    return { colors.surface, colors.divider, colors.muted }
end

--- go = { toggle(day), confirm(), always(), hours(from, till, day), propose(), leave() }.
function Strip.new(parent, go)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ frame = frame, go = go, chips = {}, scopes = {} }, Strip)
    self.edges = select(2, Theme.roundBox(frame, colors.surface, colors.divider))
    self.words = line(frame, "body", colors.text)
    self.detail = line(frame, "meta", colors.goldTitle)
    for index = 1, Week.days do
        local chip = Theme.filterChip(frame, "", narrowest, function()
            go.toggle(self.today + index - 1)
        end, chipHeight)
        Theme.hint(chip, function()
            return chip.about, chip.more
        end)
        self.chips[index] = chip
    end
    self.hours = Theme.actionButton(frame, "secondary", "", 126, function()
        self.open = not self.open
        self.scope = nil
        self.changed()
    end, chipHeight)
    self.always = Theme.actionButton(frame, "secondary", text.always, 110, go.always, buttonHeight)
    Theme.hint(self.always, text.always, { text.alwaysAbout })
    self.confirm = Theme.actionButton(frame, "secondary", text.confirm, 100, go.confirm, buttonHeight)
    self.action = Theme.actionButton(frame, "secondary", "", 100, function()
        if self.standing == "out" then
            go.propose()
        else
            go.leave()
        end
    end, buttonHeight)
    for _, button in ipairs({ self.always, self.confirm }) do
        button:SetWidth(width(button.label) + 24)
    end
    self:buildHours()
    self.changed = function() end
    return self
end

-- The hours: for every evening or for one day, from and until.
function Strip:buildHours()
    local panel = CreateFrame("Frame", nil, self.frame)
    self.panel = panel
    Theme.line(panel, "TOP", colors.divider)
    panel.about = line(panel, "meta", colors.muted)
    panel.about:SetText(text.hoursAbout)
    for index = 0, Week.days do
        self.scopes[index] = Theme.filterChip(panel, "", narrowest, function()
            self.scope = index > 0 and self.today + index - 1 or nil
            self.changed()
        end, chipHeight)
    end
    local function stepper(caption, move)
        local control = Theme.stepper(panel, function(delta)
            local from, till = self:shownHours()
            from, till = move(from, till, delta)
            self.go.hours(from, till, self.scope)
        end, 104)
        control.caption = line(panel, "body", colors.secondary)
        control.caption:SetText(caption)
        return control
    end
    self.from = stepper(text.hoursFrom, function(from, till, delta)
        from = from + delta
        -- The evening stays as long as it was where there is room.
        return from, math.max(from + 1, till)
    end)
    self.till = stepper(text.hoursTill, function(from, till, delta)
        return from, till + delta
    end)
end

function Strip:shownHours()
    if self.scope then
        local _, from, till = Week.read(self.week, self.scope)
        return from, till
    end
    return self.week.from, self.week.till
end

function Strip:drawHours()
    local chosen = false
    for index = 0, Week.days do
        local chip, day = self.scopes[index], index > 0 and self.today + index - 1 or nil
        local free = not day or Week.free(self.week, day)
        chip:SetShown(free)
        chosen = chosen or free and day == self.scope
        Theme.setText(chip, day and Page.shortDay(day, self.today) or text.everyDay)
    end
    self.scope = chosen and self.scope or nil
    for index = 0, Week.days do
        Theme.selectFilterChip(
            self.scopes[index],
            (index > 0 and self.today + index - 1 or nil) == self.scope
        )
    end
    local from, till = self:shownHours()
    Theme.setStepper(self.from, from, Week.earliest, Week.latest)
    Theme.setStepper(self.till, till, from + 1, Week.last)
    Theme.setText(self.from.value, Week.hour(from))
    Theme.setText(self.till.value, Week.hour(till))
end

-- What is said of the player, then what there is to do.
local function said(shown)
    local words = shown.roster and text.ask or text.askNone
    if shown.standing == "in" then
        words = shown.role and text.insideAs:format(L.calendarRoles[shown.role]) or text.inside
    elseif shown.standing ~= "out" then
        words = text.sent
    elseif shown.roster and shown.roster.state ~= "o" then
        return words, text.full
    end
    local detail = text.mine
    if Week.choosing(shown.week) then
        detail = text.choose
    elseif Week.waits(shown.week, shown.today) then
        detail = text.check
    end
    return words, shown.missing or detail
end

--- shown = what RosterPage.read says, and `missing`, what the player still lacks;
--- `leads` lets the gold button be the one that asks to come in.
function Strip:draw(shown, leads)
    self.today, self.week, self.standing = shown.today, shown.week, shown.standing
    local words, detail = said(shown)
    Theme.setText(self.words, words)
    Theme.setText(self.detail, detail)
    for index, chip in ipairs(self.chips) do
        local day = self.today + index - 1
        local state, from, till = Week.read(self.week, day)
        -- Before the first confirmation the own choice shows as what it is: a choice.
        local look = shown.mine[day] and "busy"
            or state == "usual" and Week.choosing(self.week) and "can"
            or state
        local tones = palette(look)
        Theme.setText(chip, Page.shortDay(day, self.today))
        chip.fill:SetColorTexture(unpack(tones[1]))
        Theme.setOutline(chip.edges, tones[2])
        chip.label:SetTextColor(unpack(tones[3]))
        chip.selected, chip.state = state == "can" or state == "usual", look
        chip.about = addon.CalendarWords.sentence(Page.longDay(day))
        chip.more = { text.chip[look] }
        if chip.selected then
            chip.more[2] = addon.CalendarWords.sentence(Page.hours(from, till))
        end
    end
    Theme.setText(self.hours, Page.hours(self.week.from, self.week.till))
    self.hours:SetWidth(width(self.hours.label) + 18)
    local waits = Week.waits(self.week, self.today) and shown.standing ~= "out"
    local unsaid = Week.choosing(self.week) and self.week.usual == 0
    self.confirm:SetShown(waits and not unsaid)
    self.always:SetShown(not waits and not Week.choosing(self.week) and Week.differs(self.week, self.today))
    local offer = shown.role and text.offerAs:format(L.calendarRoles[shown.role]) or text.offer
    local out = shown.standing == "out"
    Theme.setText(self.action, out and offer or shown.standing == "in" and text.leave or text.takeBack)
    Theme.styleButton(self.action, out and leads and "primary" or "secondary")
    self.action:SetWidth(width(self.action.label) + 28)
    self.action:SetShown(shown.roster ~= nil and not (out and shown.roster.state ~= "o"))
    Theme.setOutline(self.edges, shown.roster and out and leads and colors.gold or colors.divider)
    self.panel:SetShown(self.open == true)
    if self.open then
        self:drawHours()
    end
end

local function put(region, parent, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

function Strip:arrangeHours(room)
    local panel, x, y = self.panel, inset, 10
    panel:SetWidth(room)
    put(panel.about, panel, x, y + 6)
    x = x + width(panel.about, 6) + 10
    for index = 0, Week.days do
        local chip = self.scopes[index]
        if chip:IsShown() then
            local size = math.max(narrowest, width(chip.label, 6) + 16)
            chip:SetWidth(size)
            if x + size > room - inset then
                x, y = inset, y + chipHeight + chipGap
            end
            put(chip, panel, x, y)
            x = x + size + chipGap
        end
    end
    local from, till = width(self.from.caption) + 8, width(self.till.caption) + 8
    if x + 10 + from + till + 2 * 104 + 14 > room - inset then
        x, y = inset, y + chipHeight + chipGap
    else
        x = x + 10
    end
    put(self.from.caption, panel, x, y + 6)
    put(self.from, panel, x + from, y - 1)
    x = x + from + 104 + 14
    put(self.till.caption, panel, x, y + 6)
    put(self.till, panel, x + till, y - 1)
    panel:SetHeight(y + chipHeight + 10)
    return panel:GetHeight()
end

--- Lays the line out in `room`; the height it takes.
function Strip:arrange(room)
    local frame = self.frame
    frame:SetWidth(room)
    local actions, across = {}, 0
    for _, button in ipairs({ self.action, self.confirm, self.always }) do
        if button:IsShown() then
            actions[#actions + 1] = button
            across = across + button:GetWidth() + 8
        end
    end
    local words = math.max(width(self.words), width(self.detail, 6))
    local left = math.max(words + 2 * inset, math.min(196, math.floor(room * 0.2)))
    local free = room - left - self.hours:GetWidth() - across - inset - 10
    local chip, least = math.floor(free / Week.days) - chipGap, narrowest
    for _, control in ipairs(self.chips) do
        least = math.max(least, width(control.label, 6) + 10)
    end
    local single = room >= wide and chip >= least
    local y = single and 10 or 52
    put(self.words, frame, inset, 8)
    put(self.detail, frame, inset, 29)
    local right = single and room - inset or room - inset - across
    self.words:SetWidth(single and left - inset or right - inset)
    self.detail:SetWidth(single and left - inset or right - inset)
    local x = single and left or inset
    if not single then
        chip = math.floor((room - 2 * inset - self.hours:GetWidth() - 8) / Week.days) - chipGap
    end
    local under = chip < least
    chip = math.min(widest, under and math.floor((room - 2 * inset) / Week.days) - chipGap or chip)
    for _, control in ipairs(self.chips) do
        control:SetWidth(chip)
        put(control, frame, x, y)
        x = x + chip + chipGap
    end
    if under then
        y = y + chipHeight + chipGap
        put(self.hours, frame, inset, y)
    else
        put(self.hours, frame, x + 4, y)
    end
    local edge = 0
    for _, button in ipairs(actions) do
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", -inset - edge, -10)
        edge = edge + button:GetWidth() + 8
    end
    local height = math.max(48, y + chipHeight + 10)
    if self.open then
        put(self.panel, frame, 0, height)
        height = height + self:arrangeHours(room)
    end
    frame:SetHeight(height)
    return height
end
