local _, addon = ...
-- Gilda › Raid di gilda, «Quando ci siamo»: the three evenings of the next seven days
-- when most of the roster is there, counted from what each one said, and the others one
-- click away. The one chosen is what the names below speak of and what the gold button
-- puts in the calendar.
local L, Theme = addon.L, addon.Theme
local colors, roleColors, text = Theme.colors, Theme.roleColors, L.roster
local Roster, Week, Page, Words = addon.RaidRoster, addon.RosterWeek, addon.RosterPage, addon.CalendarWords
local Block = {}
Block.__index = Block
addon.GoalsEvenings = Block

local line = Theme.textLine
local inset, gap = 14, 14
local cardHeight, boxStep, roleGap = 74, 16, 10
local abreast, chipWidth, chipHeight, buttonHeight = 700, 66, 26, 30
local chosenGround = Theme.hex("#22301F")

local function width(region, each)
    return math.ceil(Theme.textWidth(region, each or 7)) + 2
end

--- go = { choose(day), plan(evening), back() }.
function Block.new(parent, go)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ frame = frame, go = go, cards = {}, chips = {} }, Block)
    self.title = Theme.blockTitle(frame, text.evenings)
    self.about = Theme.text(frame, "meta", colors.secondary)
    self.about:SetWordWrap(true)
    self.plan = Theme.actionButton(frame, "primary", "", 190, function()
        go.plan(self.evening)
    end, buttonHeight)
    self.back = Theme.actionButton(frame, "secondary", text.back, 120, go.back, buttonHeight)
    self.back:SetWidth(width(self.back.label) + 28)
    self.another = line(frame, "meta", colors.muted)
    self.another:SetText(text.another)
    for index = 1, Week.days do
        self.chips[index] = Theme.filterChip(frame, "", chipWidth, function()
            go.choose(self.chips[index].day)
        end, chipHeight)
    end
    return self
end

function Block:card(index)
    local card = self.cards[index]
    if not card then
        card = CreateFrame("Button", nil, self.frame)
        card:SetHeight(cardHeight)
        card.ground, card.edges = Theme.roundBox(card, colors.surface, colors.divider)
        Theme.roundHover(card)
        card:SetScript("OnClick", function()
            self.go.choose(card.evening.day)
        end)
        card.name = line(card, "bar", colors.text)
        card.name:SetPoint("TOPLEFT", inset, -9)
        card.from = line(card, "meta", colors.secondary)
        card.from:SetPoint("LEFT", card.name, "RIGHT", 10, -1)
        card.total = line(card, "body", colors.text)
        card.total:SetPoint("TOPRIGHT", -inset, -10)
        card.seats = line(card, "meta", colors.secondary)
        card.seats:SetPoint("TOPLEFT", inset, -33)
        card.lacks = line(card, "meta", colors.muted)
        card.lacks:SetPoint("BOTTOMLEFT", inset, 8)
        card.lacks:SetPoint("BOTTOMRIGHT", -inset, 8)
        card.boxes = {}
        self.cards[index] = card
    end
    return card
end

--- shown = what RosterPage.read says; `dated` when the roster has a date already.
function Block:draw(shown)
    self.shown = shown.byDay ~= nil
    self.frame:SetShown(self.shown)
    if not self.shown then
        return
    end
    self.evening, self.seats, self.many = shown.evening, shown.roster.seats, #shown.best
    local listed = {}
    for index = 1, math.max(3, #self.cards) do
        local evening = shown.best[index]
        local card = evening and self:card(index) or self.cards[index]
        if card then
            card:SetShown(evening ~= nil)
        end
        if evening then
            local chosen = evening == self.evening
            listed[evening.day], card.evening, card.chosen = true, evening, chosen
            Theme.setText(card.name, Words.sentence(Page.longDay(evening.day)))
            Theme.setText(card.from, text.from:format(Week.hour(evening.start)))
            Theme.setText(card.total, Page.can(evening.total))
            local parts = {}
            for place, role in ipairs(Roster.order) do
                parts[place] = ("%s %d/%d"):format(
                    L.calendarRoles[role],
                    evening.counts[role],
                    self.seats[role]
                )
            end
            Theme.setText(card.seats, table.concat(parts, "  "))
            Theme.setText(card.lacks, Page.lacking(evening.lacks))
            card.lacks:SetTextColor(unpack(chosen and colors.goldTitle or colors.muted))
            card.ground:SetColorTexture(unpack(chosen and chosenGround or colors.surface))
            Theme.setOutline(card.edges, chosen and colors.goldTitle or colors.divider)
        end
    end
    local some = self.many > 0
    Theme.setText(
        self.about,
        some and text.eveningsAbout or shown.rows[1] and text.eveningsNone or text.eveningsEmpty
    )
    self.another:SetShown(some)
    for index, chip in ipairs(self.chips) do
        local day = shown.today + index - 1
        chip.day = day
        -- Late in the evening today is no choice any more.
        chip:SetShown(some and not listed[day] and shown.byDay[day] ~= nil)
        Theme.setText(chip, Page.shortDay(day, shown.today))
        Theme.selectFilterChip(chip, self.evening ~= nil and self.evening.day == day)
    end
    self.plan:SetShown(shown.edits and self.evening ~= nil)
    if self.evening then
        local weekday = L.calendarWeekdayNames[Week.weekday(self.evening.day)]
        Theme.setText(self.plan, text.plan:format(weekday))
        self.plan:SetWidth(width(self.plan.label) + 30)
    end
    self.back:SetShown(shown.date ~= nil)
end

-- One square for each seat, where they stand on one line; the numbers otherwise.
function Block:arrangeBoxes(card, size)
    local evening, used, needed = card.evening, 0, 2 * inset - roleGap
    for _, role in ipairs(Roster.order) do
        needed = needed + math.max(self.seats[role], evening.counts[role]) * boxStep + roleGap
    end
    -- A raid of twenty fits with thinner squares.
    local step = needed <= size and boxStep or 11
    local thin = 2 * inset
        - roleGap
        + (needed - 2 * inset + roleGap - 3 * roleGap) / boxStep * step
        + 3 * roleGap
    local fits, x = thin <= size, inset
    card.seats:SetShown(not fits)
    for _, role in ipairs(fits and Roster.order or {}) do
        for place = 1, math.max(self.seats[role], evening.counts[role]) do
            used = used + 1
            local box = card.boxes[used] or Theme.swatch(card, roleColors[role], 12)
            card.boxes[used] = box
            box:SetSize(step - 4, 12)
            Theme.setSwatch(box, roleColors[role], place > evening.counts[role])
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", x, -34)
            box:Show()
            x = x + step
        end
        x = x + roleGap
    end
    for index = used + 1, #card.boxes do
        card.boxes[index]:Hide()
    end
end

--- Lays everything out in `room`; the height it takes.
function Block:arrange(room)
    if not self.shown then
        return 0
    end
    local frame = self.frame
    frame:SetWidth(room)
    self.title:SetPoint("TOPLEFT")
    local edge = 0
    for _, button in ipairs({ self.plan, self.back }) do
        if button:IsShown() then
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", -edge, 5)
            edge = edge + button:GetWidth() + 8
        end
    end
    self.about:ClearAllPoints()
    self.about:SetPoint("TOPLEFT", 0, -28)
    self.about:SetWidth(room)
    local y = 28 + math.ceil(self.about:GetStringHeight() or 14) + 10
    if self.many == 0 then
        frame:SetHeight(y)
        return y
    end
    local across = room >= abreast
    local size = across and math.floor((room - 2 * gap) / 3) or room
    for index = 1, self.many do
        local card = self.cards[index]
        card:SetWidth(size)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", across and (index - 1) * (size + gap) or 0, -y)
        self:arrangeBoxes(card, size)
        y = y + (across and 0 or cardHeight + 8)
    end
    y = y + (across and cardHeight + 10 or 2)
    self.another:ClearAllPoints()
    self.another:SetPoint("TOPLEFT", 0, -y - 6)
    local left = width(self.another, 6) + 10
    local x = left
    for _, chip in ipairs(self.chips) do
        if chip:IsShown() then
            if x + chipWidth > room then
                x, y = left, y + chipHeight + 6
            end
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", x, -y)
            x = x + chipWidth + 6
        end
    end
    y = y + chipHeight
    frame:SetHeight(y)
    return y
end
