local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.RehearsalView = View

local ROW = 62

-- The list of rehearsals inside Diagnostica: one row each, with what to look
-- at and the button that starts it.
function View.new(core, parent, main)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ core = core, frame = frame, main = main, group = "notices", rows = {} }, View)
    local options = {}
    for index, group in ipairs(addon.Rehearsal.groups) do
        options[index] = { group, L.rehearsalGroups[group] }
    end
    self.groups = Theme.segmented(frame, options, function(group)
        self.group, self.message = group, nil
        self.scroll:SetVerticalScroll(0)
        self:refresh()
    end, 32)
    self.groups:SetPoint("TOPLEFT")
    self.clear = Theme.actionButton(frame, "secondary", L.rehearsalClear, 160, function()
        self:remove()
    end, 32)
    self.clear:SetPoint("TOPRIGHT")
    self.note = Theme.text(frame, "meta", colors.secondary)
    self.note:SetPoint("TOPLEFT", self.groups, "BOTTOMLEFT", 0, -10)
    self.note:SetPoint("RIGHT", 0, 0)
    self.note:SetWordWrap(true)
    self.note:SetHeight(32)
    self.note:SetJustifyV("TOP")
    local panel = Theme.plate(frame)
    panel:SetPoint("TOPLEFT", self.note, "BOTTOMLEFT", 0, -6)
    panel:SetPoint("BOTTOMRIGHT")
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -24, 1)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(1, 1)
    scroll:SetScrollChild(body)
    scroll:HookScript("OnSizeChanged", function(_, width)
        body:SetWidth(math.max(1, width or 1))
    end)
    self.scroll, self.body = scroll, body
    return self
end

function View:start(id)
    self.rehearsal = self.rehearsal or addon.Rehearsal.new(self.core)
    self.rehearsal.main = self.main
    self.message = not self.rehearsal:open(id) and L.rehearsalNoGuild or nil
    self:refresh()
end

--- Throws away everything the rehearsals made, and says what it was.
function View:remove()
    local parts = {}
    for index, row in ipairs(self.rehearsal and self.rehearsal:clear() or {}) do
        parts[index] = L.rehearsalLeft[row[1]]:format(row[2])
    end
    self.message = #parts > 0 and L.rehearsalCleared:format(table.concat(parts, ", "))
        or L.rehearsalNothingLeft
    self:refresh()
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.body)
    row:SetHeight(ROW)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
    row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW)
    if index % 2 == 0 then
        Theme.rectangle(row, colors.stripe):SetAllPoints()
    end
    row.play = Theme.actionButton(row, "primary", L.rehearsalStart, 76, function()
        self:start(row.id)
    end, 30)
    row.play:SetPoint("RIGHT", -sizes.panelPadding, 0)
    row.title = Theme.text(row, "body", colors.goldTitle)
    row.title:SetPoint("TOPLEFT", sizes.panelPadding, -8)
    row.title:SetPoint("RIGHT", row.play, "LEFT", -12, 0)
    row.title:SetWordWrap(false)
    row.help = Theme.text(row, "meta", colors.secondary)
    row.help:SetPoint("TOPLEFT", sizes.panelPadding, -27)
    row.help:SetPoint("RIGHT", row.play, "LEFT", -12, 0)
    row.help:SetWordWrap(true)
    row.help:SetMaxLines(2)
    self.rows[index] = row
    return row
end

function View:refresh()
    self.groups.select(self.group)
    Theme.setText(self.note, self.message or L.rehearsalNotes[self.group])
    self.note:SetTextColor(unpack(self.message and colors.goldTitle or colors.secondary))
    local count = 0
    for _, id in ipairs(addon.Rehearsal.order) do
        local case = addon.Rehearsal.cases[id]
        if case.group == self.group then
            count = count + 1
            local row, text = self:row(count), L.rehearsalCases[case.id]
            row.id = case.id
            Theme.setText(row.title, text[1])
            Theme.setText(row.help, text[2])
            row:Show()
        end
    end
    for index = count + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.body:SetWidth(math.max(1, self.scroll:GetWidth() or 1))
    self.body:SetHeight(math.max(1, count * ROW))
end
