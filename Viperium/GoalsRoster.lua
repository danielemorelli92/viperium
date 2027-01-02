local _, addon = ...
-- Gilda › Raid di gilda, who is in the roster, by role, with one thing for each name:
-- what one does on the evening chosen or, with a date, whether one can enter and the
-- answer (GoalsEntry). Each role says how many are missing.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, roleColors = Theme.colors, Theme.roleColors
local Roster, Page = addon.RaidRoster, addon.RosterPage
local text = L.roster
local Block = {}
Block.__index = Block
addon.GoalsRoster = Block

local line = Theme.textLine
local headHeight, gap = 30, 14
local rowHeight, rowStep, captionHeight, buttonHeight = 27, 30, 24, 28
-- From this width the columns are side by side.
local abreast = 700
local captions = { [2] = text.coming, [3] = text.guests }

local function width(region)
    return math.ceil(Theme.textWidth(region, 7)) + 2
end

--- go = { edit(), member(guid) }; `links` are { text, run } beside the title, each shown
--- while the page says so (Block.show).
function Block.new(parent, go, links)
    local self = setmetatable({
        frame = CreateFrame("Frame", nil, parent),
        go = go,
        heads = {},
        captions = {},
        rows = {},
        links = {},
    }, Block)
    self.title = Theme.blockTitle(self.frame, text.title)
    self.count = line(self.frame, "body", colors.muted)
    self.edit = Theme.actionButton(self.frame, "secondary", text.edit, 150, function()
        self.go.edit()
    end, buttonHeight)
    self.edit:SetWidth(width(self.edit.label) + 28)
    for index, link in ipairs(links) do
        self.links[index] = Theme.link(self.frame, link[1], link[2])
    end
    self.note = Theme.text(self.frame, "body", colors.muted)
    self.note:SetWordWrap(true)
    return self
end

-- Every day of a member, for the pointer.
local function days(row, today)
    local lines = {}
    for day = today, today + addon.RosterWeek.days - 1 do
        local state, from, till = addon.RosterWeek.read(row.week, day)
        local words = text.states[state]
        if state == "can" or state == "usual" then
            words = words .. ", " .. Page.hours(from, till)
        end
        lines[#lines + 1] = ("%s: %s"):format(Page.shortDay(day, today), words)
    end
    return lines
end

function Block:row(index)
    local control = self.rows[index]
    if not control then
        control = CreateFrame("Button", nil, self.frame)
        control:SetHeight(rowHeight)
        control.fill, control.edges = Theme.roundBox(control, colors.surface, colors.divider)
        Theme.roundHover(control)
        control.name = line(control, "body", colors.text)
        control.name:SetPoint("LEFT", 10, 0)
        control.level = line(control, "meta", colors.secondary)
        control.state = line(control, "meta", colors.muted)
        control.state:SetPoint("RIGHT", -10, 0)
        control:SetScript("OnClick", function()
            self.go.member(control.entry.guid)
        end)
        Theme.hint(control, function()
            local entry = control.entry
            if entry.week then
                return Widgets.memberName(entry.member), days(entry, self.today)
            end
        end)
        self.rows[index] = control
    end
    return control
end

-- A member with what there is to know of the evening, or of the date.
local function fill(control, row, shown)
    control.entry = row
    Theme.setText(control.name, Widgets.memberName(row.member))
    control.name:SetTextColor(unpack(Theme.classColor(row.member.classID)))
    Theme.setText(control.level, row.ready and "" or text.level:format(row.level))
    control.fill:SetShown(row.ready)
    local words, color = Block.state(row, shown)
    Theme.setText(control.state, words)
    control.state:SetTextColor(unpack(color))
end

--- The one thing to say of a member of the roster, and its color.
function Block.state(row, shown)
    local found, evening = shown.found, shown.evening
    if found then
        local answer = found.answers[row.guid]
        -- Who cannot come yet is not asked.
        if answer or row.ready then
            return addon.GoalsEntry.line(found.raid, found.states[row.guid], answer, found.known)
        end
    elseif evening and evening.states[row.guid] then
        return Page.state(evening.states[row.guid], shown.raid)
    end
    return "", colors.muted
end

-- How many come for a role and how many are missing, of the date or of the evening.
local function placeOf(shown, role)
    if shown.found then
        return shown.found.places[role]
    elseif shown.evening then
        local quota = shown.roster.seats[role]
        return {
            count = shown.evening.counts[role],
            quota = quota,
            lack = shown.evening.lacks[role],
        }
    end
end

--- shown = what RosterPage.read says.
function Block:draw(shown)
    local found, rows = shown.found, shown.rows
    local unknown, used = {}, 0
    self.shown, self.today, self.groups, self.places = shown, shown.today, {}, {}
    for _, role in ipairs(Roster.order) do
        self.groups[role], self.places[role] = { {}, {}, {} }, placeOf(shown, role)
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
        fill(control, row, shown)
        table.insert(self.groups[role][group], control)
    end
    for _, row in ipairs(rows) do
        place(row, row.ready and 1 or 2)
    end
    for _, row in ipairs(found and found.guests or {}) do
        place(row, 3)
    end
    self.used = used
    self.visible = shown.roster ~= nil or found ~= nil
    self.frame:SetShown(self.visible)
    local count = #rows > 0 and Widgets.counted(text.people, #rows) or ""
    if shown.evening then
        count = Page.summary(shown.evening)
    elseif found and found.boxes then
        -- The boxes above have already said how many they are.
        count = ""
    end
    Theme.setText(self.count, count)
    local notes = {}
    if #rows == 0 and shown.roster then
        notes[1] = text.nobody
    end
    if #unknown > 0 then
        notes[#notes + 1] = text.noRole:format(table.concat(unknown, ", "))
    end
    if #rows > 0 then
        notes[#notes + 1] = text.away:format(Roster.away)
    end
    if found and found.known then
        notes[#notes + 1] = L.raidEntry.shared
    end
    Theme.setText(self.note, table.concat(notes, "\n"))
    self.edit:SetShown(shown.edits and shown.roster ~= nil)
end

local function put(region, x, y, size)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x, -y)
    if size then
        region:SetWidth(size)
    end
    region:Show()
end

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
    local place = self.places[role]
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
            local right = width(control.state)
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

--- Lays everything out in `room`; the height it takes.
function Block:arrange(room)
    if not self.visible then
        return 0
    end
    self.frame:SetWidth(room)
    local y, edge = 0, 0
    put(self.title, 0, y)
    for _, control in ipairs({ self.edit, unpack(self.links) }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", -edge, control == self.edit and 5 or 3)
            edge = edge + control:GetWidth() + 16
        end
    end
    -- What is said of the evening stands beside the title, or under it.
    local title, words = width(self.title) + 14, width(self.count)
    local beside = title + words + edge <= room
    self.count:ClearAllPoints()
    self.count:SetPoint("TOPLEFT", beside and title or 0, beside and -4 or -headHeight)
    self.count:SetWidth(math.min(words, room))
    y = y + headHeight + ((beside or words < 4) and 0 or 20)
    for index = self.used + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.captioned = 0
    for _, head in ipairs(self.heads) do
        head:Hide()
        head.count:Hide()
        head.lack:Hide()
    end
    -- Who is missing is said also when nobody has entered yet.
    if self.used > 0 or self.places.T then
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
