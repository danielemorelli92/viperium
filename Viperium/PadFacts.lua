local _, addon = ...
local Theme, Parts = addon.Theme, addon.PadParts
local colors, line = Theme.colors, Parts.line

-- What the pages of the joystick say of one thing, under its name: a note, the
-- facts by name and the parts, each a title with its rows. The sheet of a list
-- (PadList.lua) writes what has room, a page of its own (PadCard.lua) all of it.
--
-- data = { note, facts = { { name, value } }, parts = { { title, { { icon, title,
-- text, color } }, columns } } }; an icon that is a number is an item, and one with a
-- path is a picture of the game. A part may have no title.
local Facts = {}
Facts.__index = Facts
addon.PadFacts = Facts

local factHeight, rowHeight, titleHeight, nameShare, gap = 42, 53, 52, 0.32, 20

local function take(pool, index, make)
    pool[index] = pool[index] or make()
    pool[index]:Show()
    return pool[index]
end

local function factRow(front)
    local row = CreateFrame("Frame", nil, front)
    row:SetHeight(factHeight)
    row.name = line(row, "padBody", colors.secondary)
    row.name:SetPoint("LEFT")
    row.value = line(row, "padBody", colors.text)
    Theme.line(row, "BOTTOM", colors.divider)
    return row
end

local function partRow(front)
    local row = CreateFrame("Frame", nil, front)
    row:SetHeight(rowHeight)
    row.icon = Theme.icon(row, "quest", 28, colors.goldTitle)
    row.icon:SetPoint("LEFT", 2, 0)
    row.picture = row:CreateTexture(nil, "ARTWORK")
    row.picture:SetSize(32, 32)
    row.picture:SetPoint("LEFT")
    row.around = Theme.pictureEdge(row, row.picture, colors.frame, 32)
    row.title = line(row, "padBody", colors.text)
    row.text = line(row, "padNote", colors.secondary)
    row.text:SetPoint("TOPLEFT", 42, -29)
    return row
end

--- Writes a line in the room it has.
function Facts.fit(region, text, room)
    region:SetWidth(room)
    Theme.fitText(region, text or "", region.style, room)
end
local fit = Facts.fit

local function writeRow(row, item, width)
    row:SetWidth(width)
    row.title:SetPoint("LEFT", 42, item[3] and 11 or 0)
    local piece = type(item[1]) == "number"
    local file = not piece and item[1]:find("\\", 1, true) ~= nil
    row.icon:SetShown(not piece and not file)
    row.picture:SetShown(piece or file)
    row.around:SetShown(piece)
    if piece or file then
        row.picture:SetTexture(file and item[1] or addon.Widgets.itemTexture(item[1]) or 134400)
    else
        Theme.setIcon(row.icon, item[1], colors.goldTitle)
    end
    row.title:SetTextColor(unpack(item[4] or colors.text))
    fit(row.title, item[2], width - 42)
    fit(row.text, item[3], width - 42)
end

--- Writes `data` from `x`, `y` down to `floor`: what has no room is left out.
--- Returns where it ends.
function Facts:write(data, x, y, width, floor)
    self.note:SetShown(data.note ~= nil)
    if data.note then
        self.note:SetPoint("TOPLEFT", x, -y)
        self.note:SetWidth(width)
        Theme.setText(self.note, data.note)
        y = y + math.ceil(self.note:GetStringHeight() or 20) + 12
    end
    local front, facts, titles, rows = self.front, 0, 0, 0
    for _, fact in ipairs(data.facts or {}) do
        if y + factHeight <= floor then
            facts = facts + 1
            local row = take(self.facts, facts, function()
                return factRow(front)
            end)
            local name = math.floor(width * nameShare)
            row:SetPoint("TOPLEFT", x, -y)
            row:SetWidth(width)
            row.value:SetPoint("LEFT", name, 0)
            fit(row.name, fact[1], name - 10)
            fit(row.value, fact[2], width - name)
            y = y + factHeight
        end
    end
    for _, part in ipairs(data.parts or {}) do
        if y + (part[1] and titleHeight or 0) + rowHeight <= floor then
            if part[1] then
                titles = titles + 1
                local title = take(self.titles, titles, function()
                    return line(front, "padHead", colors.goldTitle)
                end)
                title:SetPoint("TOPLEFT", x, -y - 16)
                fit(title, part[1], width)
                y = y + titleHeight
            end
            local columns = part[3] or 1
            local wide = math.floor((width - (columns - 1) * gap) / columns)
            for index, item in ipairs(part[2]) do
                local column = (index - 1) % columns
                if y + rowHeight <= floor then
                    rows = rows + 1
                    local row = take(self.rows, rows, function()
                        return partRow(front)
                    end)
                    row:SetPoint("TOPLEFT", x + column * (wide + gap), -y)
                    writeRow(row, item, wide)
                    if column == columns - 1 or index == #part[2] then
                        y = y + rowHeight
                    end
                end
            end
        end
    end
    for pool, used in pairs({ [self.facts] = facts, [self.titles] = titles, [self.rows] = rows }) do
        for index = used + 1, #pool do
            pool[index]:Hide()
        end
    end
    return y
end

function Facts.new(front)
    local self = setmetatable({ front = front, facts = {}, titles = {}, rows = {} }, Facts)
    self.note = line(front, "padBody", colors.text)
    self.note:SetWordWrap(true)
    self.note:SetSpacing(3)
    return self
end
