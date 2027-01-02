local _, addon = ...
-- Gilda › Raid di gilda, who asks to come into the roster, for who decides: one line
-- that opens. Above those who can come in now, below those who have to wait.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, text = Theme.colors, L.roster
local Page = addon.RosterPage
local Block = {}
Block.__index = Block
addon.GoalsProposals = Block

local line = Theme.textLine
local inset, headHeight, rowHeight, buttonHeight, captionHeight = 14, 44, 39, 28, 40
-- From this width a proposal stands on one line.
local wide = 820

local function width(region, each)
    return math.ceil(Theme.textWidth(region, each or 7)) + 2
end

local function button(parent, caption, onClick)
    local control = Theme.actionButton(parent, "secondary", caption, 90, onClick, buttonHeight)
    control:SetWidth(width(control.label) + 28)
    return control
end

--- go = { decide(rows, inside), member(guid) }.
function Block.new(parent, go)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ frame = frame, go = go, rows = {} }, Block)
    self.edges = select(2, Theme.roundBox(frame, colors.surface, colors.divider))
    self.title = line(frame, "body", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", inset, -14)
    self.about = line(frame, "meta", colors.secondary)
    self.toggle = button(frame, text.look, function()
        self.open = not self.open
        self.changed()
    end)
    self.toggle:SetPoint("TOPRIGHT", -12, -8)
    self.ready = button(frame, "", function()
        go.decide(self.able, true)
    end)
    self.ready:SetPoint("TOPRIGHT", self.toggle, "TOPLEFT", -8, 0)
    self.later = line(frame, "body", colors.goldTitle)
    self.later:SetText(text.wait)
    self.laterAbout = line(frame, "meta", colors.muted)
    self.laterAbout:SetText(text.waitAbout)
    self.changed = function() end
    return self
end

function Block:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, self.frame)
    Theme.line(row, "TOP", colors.divider)
    Theme.roundHover(row)
    row:SetScript("OnClick", function()
        self.go.member(row.entry.guid)
    end)
    row.name = line(row, "body", colors.text)
    row.role = line(row, "meta", colors.text)
    row.state = line(row, "meta", colors.secondary)
    row.nights = line(row, "meta", colors.secondary)
    row.accept = button(row, text.accept, function()
        self.go.decide({ row.entry }, true)
    end)
    row.accept:SetPoint("TOPRIGHT", 2, -6)
    row.wait = button(row, text.wait, function()
        self.go.decide({ row.entry }, false)
    end)
    row.wait:SetPoint("TOPRIGHT", row.accept, "TOPLEFT", -8, 0)
    self.rows[index] = row
    return row
end

--- shown = what RosterPage.read says; nothing to draw without proposals.
function Block:draw(core, shown)
    local now, later = shown.now, shown.later
    local total = #now + #later
    self.total, self.split = total, #now
    self.frame:SetShown(total > 0)
    if total == 0 then
        self.open = nil
        return
    end
    self.able = Page.ready(shown.roster, now)
    local measures = addon.RaidRoster.measures(shown.roster)
    Theme.setText(self.title, Widgets.counted(text.proposals, total))
    local parts = {}
    if #now > 0 then
        -- Where nobody measures it, they are only the ones to look at.
        local able = measures and #self.able == #now
        parts[1] = Widgets.counted(able and text.now or text.some, #now)
    end
    if #later > 0 then
        parts[#parts + 1] = Widgets.counted(text.later, #later)
    end
    Theme.setText(self.about, self.open and "" or table.concat(parts, ", "))
    self.ready:SetShown(#self.able > 0)
    Theme.setText(self.ready, Widgets.counted(text.acceptReady, #self.able))
    self.ready:SetWidth(width(self.ready.label) + 28)
    Theme.setText(self.toggle, self.open and text.hide or text.look)
    Theme.setOutline(self.edges, #now > 0 and colors.goldTitle or colors.divider)
    for index = 1, self.open and total or 0 do
        local row, entry = self:row(index), now[index] or later[index - #now]
        row.entry = entry
        Theme.setText(row.name, Widgets.memberName(entry.member))
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        local role = entry.roles:sub(1, 1)
        Theme.setText(row.role, L.calendarRoles[role] or "")
        row.role:SetTextColor(unpack(Theme.roleColors[role] or colors.muted))
        local words, color = Page.entrance(core, shown.roster, entry)
        Theme.setText(row.state, words)
        row.state:SetTextColor(unpack(color))
        Theme.setText(row.nights, Page.nights(entry.week, shown.today))
        row.wait:SetShown(index <= #now)
    end
end

local function put(region, x, y, size)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x, -y)
    region:SetWidth(math.max(20, size))
end

local function arrangeRow(row, room)
    local single = room >= wide
    local buttons = row.accept:GetWidth()
        + ((single or row.wait:IsShown()) and row.wait:GetWidth() + 8 or 0)
        + 12
    local free = room - buttons
    row:SetHeight(single and rowHeight or rowHeight + 18)
    if single then
        local name = math.floor(free * 0.22)
        put(row.name, 0, 11, name - 8)
        put(row.role, name, 12, 62)
        local rest = free - name - 70
        put(row.state, name + 70, 12, rest * 0.52 - 8)
        put(row.nights, name + 70 + rest * 0.52, 12, rest * 0.48)
    else
        local name = math.min(width(row.name), free - 66)
        put(row.name, 0, 9, name)
        put(row.role, name + 8, 10, 62)
        local state = math.min(width(row.state, 6), room * 0.5)
        put(row.state, 0, 35, state)
        put(row.nights, state + 12, 35, room - state - 12)
    end
    return row:GetHeight()
end

--- Lays it out in `room`; the height it takes, nothing without proposals.
function Block:arrange(room)
    local count = self.open and self.total or 0
    for index = count + 1, #self.rows do
        self.rows[index]:Hide()
    end
    if self.total == 0 then
        return 0
    end
    self.frame:SetWidth(room)
    local x = inset + width(self.title) + 24
    local taken = self.toggle:GetWidth() + (self.ready:IsShown() and self.ready:GetWidth() + 8 or 0) + 24
    local beside = x + width(self.about, 6) + taken <= room
    put(
        self.about,
        beside and x or inset,
        beside and 15 or 46,
        beside and room - x - taken or room - 2 * inset
    )
    local y = (beside or self.open) and headHeight or headHeight + 20
    local inner, split = room - 2 * inset, self.split
    local waits = count > split
    self.later:SetShown(waits)
    self.laterAbout:SetShown(waits)
    for index = 1, count do
        if index == split + 1 then
            put(self.later, inset, y + 12, width(self.later))
            local after = inset + width(self.later) + 14
            put(self.laterAbout, after, y + 13, room - after - inset)
            y = y + captionHeight
        end
        local row = self.rows[index]
        row:Show()
        put(row, inset, y, inner)
        y = y + arrangeRow(row, inner)
    end
    y = y + (count > 0 and 4 or 0)
    self.frame:SetHeight(y)
    return y
end
