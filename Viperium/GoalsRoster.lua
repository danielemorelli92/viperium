local _, addon = ...
-- Gilda › Raid di gilda, the roster (RaidRoster): the evenings of the player, which
-- evening most can come and everybody who wants to raid, by role. With a raid in
-- the calendar each name has whether it can enter and its answer in place of the
-- evenings, and each role how many are missing (GoalsEntry).
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, roleColors = Theme.colors, Theme.roleColors
local Roster, Words = addon.RaidRoster, addon.CalendarWords
local text = L.roster
local Block = {}
Block.__index = Block
addon.GoalsRoster = Block

local line = Theme.textLine
local headHeight, inset, gap = 30, 14, 14
local rowHeight, rowStep, captionHeight = 27, 30, 24
local chipWidth, chipHeight, buttonHeight = 92, 28, 28
local cardHeight, boxSize, boxStep, roleGap = 86, 12, 16, 10
-- From this width the strip of the player is one line, the columns side by side.
local wide, abreast = 860, 700

local function evening(index)
    return Words.sentence(L.calendarWeekdayNames[Roster.evenings[index].weekday])
end

local function has(mask, index)
    return math.floor(mask / Roster.evenings[index].bit) % 2 == 1
end

local function width(region)
    return math.ceil(Theme.textWidth(region, 7)) + 2
end

--- go = { say(mask), edit(), member(guid) }.
function Block.new(parent, go)
    local self = setmetatable({
        frame = CreateFrame("Frame", nil, parent),
        go = go,
        draft = 0,
        cards = {},
        heads = {},
        captions = {},
        rows = {},
    }, Block)
    self:buildOwn()
    self.planTitle = Theme.blockTitle(self.frame, text.evenings)
    self.planFor = line(self.frame, "meta", colors.muted)
    self.planFor:SetJustifyH("RIGHT")
    self.title = Theme.blockTitle(self.frame, text.title)
    self.count = line(self.frame, "body", colors.muted)
    self.edit = Theme.actionButton(self.frame, "secondary", text.edit, 150, function()
        self.go.edit()
    end, buttonHeight)
    self.edit:SetWidth(width(self.edit.label) + 28)
    self.note = Theme.text(self.frame, "body", colors.muted)
    self.note:SetWordWrap(true)
    return self
end

-- The player: in or out, and the evenings.
function Block:buildOwn()
    local own = CreateFrame("Frame", nil, self.frame)
    self.own = own
    own.edges = select(2, Theme.roundBox(own, colors.surface, colors.divider))
    own.words = line(own, "body", colors.text)
    own.chips = {}
    for index = 1, #Roster.evenings do
        own.chips[index] = Theme.filterChip(own, evening(index), chipWidth, function()
            self:toggle(index)
        end, chipHeight)
    end
    own.action = Theme.actionButton(own, "secondary", "", 160, function()
        if self.inside then
            self.draft = 0
            self.go.say(0)
        else
            self.go.say(self.draft)
        end
    end, buttonHeight)
end

function Block:toggle(index)
    local bit, mask = Roster.evenings[index].bit, self.inside and self.evenings or self.draft
    mask = mask + (has(mask, index) and -bit or bit)
    if self.inside then
        self.go.say(mask)
    else
        self.draft = mask
        self:drawOwn()
    end
end

function Block:drawOwn()
    local own, mask = self.own, self.inside and self.evenings or self.draft
    local role = self.roles ~= "" and L.calendarRoles[self.roles:sub(1, 1)] or nil
    local words = text.ask
    if self.inside then
        words = mask == 0 and text.choose or role and text.insideAs:format(role) or text.inside
    end
    Theme.setText(own.words, words)
    local chosen = 0
    for index in ipairs(own.chips) do
        chosen = chosen + (has(mask, index) and 1 or 0)
    end
    for index, chip in ipairs(own.chips) do
        local on = has(mask, index)
        -- The last evening goes away with Esci.
        Theme.allow(chip, not (self.inside and on and chosen == 1), text.last)
        Theme.selectFilterChip(chip, on)
    end
    Theme.setText(own.action, self.inside and text.leave or text.enter)
    Theme.styleButton(own.action, not self.inside and self.leads and "primary" or "secondary")
    Theme.allow(own.action, self.inside or chosen > 0, text.pick)
    Theme.setOutline(own.edges, self.inside and colors.divider or colors.gold)
end

function Block:card(index)
    local card = self.cards[index]
    if not card then
        card = CreateFrame("Frame", nil, self.frame)
        card:SetHeight(cardHeight)
        card.edges = select(2, Theme.roundBox(card, colors.surface, colors.divider))
        card.name = line(card, "bar", colors.text)
        card.name:SetPoint("TOPLEFT", inset, -11)
        card.name:SetText(evening(index))
        card.total = line(card, "body", colors.text)
        card.total:SetPoint("TOPRIGHT", -inset, -12)
        card.seats = line(card, "meta", colors.secondary)
        card.seats:SetPoint("TOPLEFT", inset, -40)
        card.lacks = line(card, "meta", colors.muted)
        card.lacks:SetPoint("BOTTOMLEFT", inset, 12)
        card.lacks:SetPoint("BOTTOMRIGHT", -inset, 12)
        card.boxes = {}
        self.cards[index] = card
    end
    return card
end

local function lacking(lacks)
    local people, total = Words.people(lacks)
    if total == 0 then
        return Words.sentence(L.goalsSeatsFull)
    end
    return (total == 1 and L.calendarMissingOne or L.calendarMissing):format(people)
end
Block.lacking = lacking

function Block:drawPlan()
    local shown = self.plan ~= nil and self.best ~= nil
    self.planTitle:SetShown(shown)
    self.planFor:SetShown(shown)
    for index = 1, #Roster.evenings do
        local card = self:card(index)
        card:SetShown(shown)
        local entry = shown and self.plan[index]
        if entry then
            local best, parts = entry == self.best, {}
            card.entry = entry
            for place, role in ipairs(Roster.order) do
                parts[place] = ("%s %d/%d"):format(
                    L.calendarRoles[role],
                    entry.counts[role],
                    self.seats[role]
                )
            end
            Theme.setText(card.seats, table.concat(parts, "  "))
            Theme.setText(card.total, text.ready:format(entry.total))
            Theme.setText(card.lacks, lacking(entry.lacks))
            card.lacks:SetTextColor(unpack(best and colors.goldTitle or colors.muted))
            Theme.setOutline(card.edges, best and colors.gold or colors.divider)
        end
    end
    if shown then
        local seats = self.seats
        Theme.setText(self.planFor, text.seats:format(seats.T + seats.H + seats.D, (Words.people(seats))))
    end
end

local function member(row)
    local control = CreateFrame("Button", nil, row)
    control:SetHeight(rowHeight)
    control.fill, control.edges = Theme.roundBox(control, colors.surface, colors.divider)
    Theme.roundHover(control)
    control.name = line(control, "body", colors.text)
    control.name:SetPoint("LEFT", 10, 0)
    control.level = line(control, "meta", colors.secondary)
    control.state = line(control, "meta", colors.muted)
    control.state:SetPoint("RIGHT", -10, 0)
    control.letters = {}
    for index = 1, #Roster.evenings do
        local letter = line(control, "body", colors.text)
        letter:SetPoint("CENTER", control, "RIGHT", -16 - (#Roster.evenings - index) * 18, 0)
        letter:SetText(text.letters[index])
        control.letters[index] = letter
    end
    return control
end

function Block:row(index)
    local control = self.rows[index]
    if not control then
        control = member(self.frame)
        control:SetScript("OnClick", function()
            self.go.member(control.entry.guid)
        end)
        self.rows[index] = control
    end
    return control
end

-- A member of the roster with what there is to know before the raid, when there is one.
local function fill(control, row, found)
    control.entry = row
    Theme.setText(control.name, Widgets.memberName(row.member))
    control.name:SetTextColor(unpack(Theme.classColor(row.member.classID)))
    Theme.setText(control.level, row.ready and "" or text.level:format(row.level))
    control.fill:SetShown(row.ready)
    local answer = found and found.answers[row.guid]
    local words, color = "", colors.muted
    -- Who cannot come yet is not asked.
    if found and (answer or row.ready) then
        words, color = addon.GoalsEntry.line(found.raid, found.states[row.guid], answer, found.known)
    end
    Theme.setText(control.state, words)
    control.state:SetTextColor(unpack(color))
    for index, letter in ipairs(control.letters) do
        letter:SetShown(not found)
        letter:SetTextColor(unpack(has(row.evenings, index) and colors.goldBright or colors.placeholder))
    end
end

--- shown = { rows, own = { inside, evenings, roles }, plan, best, seats, entry, edits,
--- leads }. `entry` is what GoalsEntry.read has found of the next raid; `leads` lets the
--- gold button be the one that enters the roster.
function Block:draw(shown)
    for _, key in ipairs({ "plan", "best", "seats", "entry", "edits", "leads" }) do
        self[key] = shown[key]
    end
    local found = self.entry
    self.inside, self.evenings, self.roles = unpack(shown.own, 1, 3)
    self:drawOwn()
    self:drawPlan()
    local ready, unknown, used = 0, {}, 0
    self.groups = {}
    for _, role in ipairs(Roster.order) do
        self.groups[role] = { {}, {}, {} }
    end
    local function place(row, group)
        local answer = found and found.answers[row.guid]
        local role = answer and answer.role or row.roles:sub(1, 1)
        if not self.groups[role] then
            unknown[#unknown + 1] = Widgets.memberName(row.member)
            return
        end
        used = used + 1
        local control = self:row(used)
        fill(control, row, found)
        table.insert(self.groups[role][group], control)
    end
    for _, row in ipairs(shown.rows) do
        ready = ready + (row.ready and 1 or 0)
        place(row, row.ready and 1 or 2)
    end
    for _, row in ipairs(found and found.guests or {}) do
        place(row, 3)
    end
    self.used, self.empty = used, used == 0
    local total = #shown.rows
    -- The boxes above have already said how many they are.
    local counts = total > 0 and not (found and found.boxes)
    Theme.setText(self.count, counts and text.count:format(ready, total - ready) or "")
    local notes = {}
    if total == 0 then
        notes[1] = text.nobody
    end
    if #unknown > 0 then
        notes[#notes + 1] = text.noRole:format(table.concat(unknown, ", "))
    end
    if total > 0 then
        notes[#notes + 1] = (found and text.away or text.shared):format(Roster.away)
    end
    if found and found.known then
        notes[#notes + 1] = L.raidEntry.shared
    end
    Theme.setText(self.note, table.concat(notes, "\n"))
    self.edit:SetShown(shown.edits == true)
end

local function put(region, x, y, size)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x, -y)
    if size then
        region:SetWidth(size)
    end
    region:Show()
end

function Block:arrangeOwn(y, room)
    local own = self.own
    local words, across = width(own.words), #own.chips * (chipWidth + 6)
    own.action:SetWidth(width(own.action.label) + 28)
    local action = own.action:GetWidth()
    local single = room >= wide and words + across + action + 4 * inset <= room
    put(own, 0, y, room)
    own:SetHeight(single and 48 or 82)
    own.words:ClearAllPoints()
    own.words:SetPoint("TOPLEFT", inset, single and -17 or -12)
    own.words:SetWidth(single and words or room - 2 * inset)
    local x = single and math.max(words + 2 * inset, math.floor(room * 0.37)) or inset
    for _, chip in ipairs(own.chips) do
        chip:ClearAllPoints()
        chip:SetPoint("BOTTOMLEFT", x, 10)
        x = x + chipWidth + 6
    end
    own.action:ClearAllPoints()
    own.action:SetPoint("BOTTOMRIGHT", -12, 10)
    return y + own:GetHeight()
end

-- One square for each seat, where they stand on one line.
function Block:arrangeBoxes(card, size)
    local entry, x, used = card.entry, inset, 0
    local needed = 2 * inset - roleGap
    for _, role in ipairs(Roster.order) do
        needed = needed + math.max(self.seats[role], entry.counts[role]) * boxStep + roleGap
    end
    local fits = needed <= size
    card.seats:SetShown(not fits)
    for _, role in ipairs(fits and Roster.order or {}) do
        for place = 1, math.max(self.seats[role], entry.counts[role]) do
            used = used + 1
            local box = card.boxes[used] or Theme.swatch(card, roleColors[role], boxSize)
            card.boxes[used] = box
            Theme.setSwatch(box, roleColors[role], place > entry.counts[role])
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", x, -40)
            box:Show()
            x = x + boxStep
        end
        x = x + roleGap
    end
    for index = used + 1, #card.boxes do
        card.boxes[index]:Hide()
    end
end

function Block:arrangePlan(y, room)
    if not self.planTitle:IsShown() then
        return y
    end
    put(self.planTitle, 0, y)
    self.planFor:ClearAllPoints()
    self.planFor:SetPoint("TOPRIGHT", 0, -y - 4)
    self.planFor:SetPoint("LEFT", self.planTitle, "RIGHT", 12, 0)
    y = y + headHeight
    local across = room >= abreast
    local size = across and math.floor((room - 2 * gap) / 3) or room
    for index, card in ipairs(self.cards) do
        put(card, across and (index - 1) * (size + gap) or 0, y, size)
        self:arrangeBoxes(card, size)
        y = y + (across and 0 or cardHeight + 8)
    end
    return y + (across and cardHeight or -8) + 22
end

local captions = { [2] = text.coming, [3] = text.guests }

-- The names of a role, one under the other. Returns where they end.
function Block:arrangeRole(index, x, y, size)
    local role, head = Roster.order[index], self.heads[index]
    if not head then
        head = line(self.frame, "bar", roleColors[role])
        head:SetText(L.calendarRoles[role])
        head.count = line(self.frame, "body", colors.text)
        head.count:SetPoint("LEFT", head, "RIGHT", 12, 0)
        head.lack = line(self.frame, "body", colors.muted)
        self.heads[index] = head
    end
    put(head, x, y)
    local place = self.entry and self.entry.places[role]
    head.count:SetShown(place ~= nil)
    head.lack:SetShown(place ~= nil)
    if place then
        local count, lack = addon.GoalsEntry.place(place)
        Theme.setText(head.count, count)
        Theme.setText(head.lack, lack)
        head.lack:SetTextColor(unpack(place.lack > 0 and colors.goldTitle or colors.muted))
        head.lack:ClearAllPoints()
        head.lack:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", x + size - 2, -y - 2)
    end
    y = y + 24
    for group, list in ipairs(self.groups[role]) do
        if captions[group] and #list > 0 then
            self.captioned = self.captioned + 1
            local caption = self.captions[self.captioned] or line(self.frame, "meta", colors.muted)
            self.captions[self.captioned] = caption
            Theme.setText(caption, captions[group])
            put(caption, x + 2, y + 6)
            y = y + captionHeight
        end
        for _, control in ipairs(list) do
            put(control, x, y, size)
            local right = self.entry and width(control.state) or #Roster.evenings * 18
            local level = (control.level:GetText() or "") ~= "" and width(control.level) + 8 or 0
            local name = math.min(width(control.name), size - right - level - 28)
            control.name:SetWidth(math.max(20, name))
            control.level:ClearAllPoints()
            control.level:SetPoint("LEFT", control.name, "RIGHT", 8, 0)
            y = y + rowStep
        end
    end
    return y
end

--- Lays everything out in `room`; the height it takes. `between(y)` puts who is
--- missing from the raid after the player's strip and returns where it ends.
function Block:arrange(room, between)
    self.frame:SetWidth(room)
    local y = between(self:arrangeOwn(0, room) + 20)
    y = self:arrangePlan(y, room)
    put(self.title, 0, y)
    self.count:ClearAllPoints()
    self.count:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.edit:ClearAllPoints()
    self.edit:SetPoint("TOPRIGHT", 0, -y + 5)
    y = y + headHeight
    for index = self.used + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.captioned = 0
    for _, head in ipairs(self.heads) do
        head:Hide()
        head.count:Hide()
        head.lack:Hide()
    end
    -- With a raid to come who is missing is said also when nobody has entered yet.
    if not self.empty or self.entry then
        local across, bottom = room >= abreast, y
        local size = across and math.floor((room - 2 * gap) / 3) or room
        for index in ipairs(Roster.order) do
            local x = across and (index - 1) * (size + gap) or 0
            local stop = self:arrangeRole(index, x, across and y or bottom, size)
            bottom = across and math.max(bottom, stop) or stop + 8
        end
        y = bottom
    end
    for index = self.captioned + 1, #self.captions do
        self.captions[index]:Hide()
    end
    local noted = (self.note:GetText() or "") ~= ""
    self.note:SetShown(noted)
    if noted then
        put(self.note, 0, y + 6, room)
        y = y + 6 + math.ceil(self.note:GetStringHeight() or 16)
    end
    self.frame:SetHeight(y)
    return y
end
