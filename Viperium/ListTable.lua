local _, addon = ...
local Theme, Widgets = addon.Theme, addon.Widgets
local colors = Theme.colors

-- The one table of the pages: captions on top, rows on a thin line, no box
-- around. It takes the whole width it is given, drops the columns a narrow
-- page has no room for and builds only the rows in sight, so a list of three
-- hundred recipes costs like one of ten. A row can open in place.
local Table = {}
Table.__index = Table
addon.ListTable = Table

local headerHeight, spare = 28, 14

local function number(value)
    return type(value) == "number" and value or 0
end

--- options:
---   columns = { { key, caption, share | width, from, right, meta, style, color } }:
---     `share` splits what the fixed widths leave, `from` is the page width a
---     column needs, `meta` gives the cell a second, smaller line;
---   rowHeight; lead and trail, the room kept free on both sides of the cells
---     for a picture and for buttons;
---   build(row) once for each row, draw(row, entry, index) at every use;
---   onClick(entry, row); headless hides the captions;
---   detail, a frame shown under the open row, and openDetail(entry, width),
---     which fills it and returns its height.
--- An entry with `heading` is a title between the rows.
function Table.new(parent, options)
    local self = setmetatable({
        options = options,
        rows = {},
        entries = {},
        offsets = {},
        total = 0,
        rowHeight = options.rowHeight or 48,
        lead = options.lead or 0,
        trail = options.trail or 0,
    }, Table)
    local frame = CreateFrame("Frame", nil, parent)
    self.frame = frame
    self.captions = {}
    if not options.headless then
        for _, column in ipairs(options.columns) do
            local caption = Theme.text(frame, "meta", colors.muted)
            caption:SetWordWrap(false)
            caption:SetJustifyH(column.right and "RIGHT" or "LEFT")
            caption:SetText(column.caption or "")
            self.captions[column.key] = caption
        end
    end
    self.scroll = Widgets.scrollFrame(frame)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, options.headless and 0 or -headerHeight)
    self.scroll:SetPoint("BOTTOMRIGHT", -spare, 0)
    if options.detail then
        options.detail:SetParent(self.scroll.content)
        options.detail:Hide()
    end
    self.scroll:HookScript("OnVerticalScroll", function()
        self:place()
    end)
    self.scroll:HookScript("OnSizeChanged", function()
        if frame:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

--- The places of the columns in a table `width` wide.
function Table.arrange(columns, width, lead, trail)
    local fixed, shares, shown = 0, 0, {}
    for _, column in ipairs(columns) do
        if width >= (column.from or 0) then
            shown[#shown + 1] = column
            fixed = fixed + (column.width or 0)
            shares = shares + (column.share or 0)
        end
    end
    local gap = 12
    local room = math.max(0, width - lead - trail - fixed - gap * math.max(0, #shown - 1))
    local places, x = {}, lead
    for _, column in ipairs(shown) do
        local size = column.width or math.floor(room * column.share / math.max(1, shares))
        places[column.key] = { x = x, width = size }
        x = x + size + gap
    end
    return places
end

local function cell(row, column)
    local text = Theme.text(row, column.style or "body", column.color or colors.text)
    text.style = column.style or "body"
    text:SetWordWrap(false)
    text:SetJustifyH(column.right and "RIGHT" or "LEFT")
    return text
end

function Table:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    local options = self.options
    row = CreateFrame("Button", nil, self.scroll.content)
    row.fill = Theme.rectangle(row, { 0, 0, 0, 0 })
    row.fill:SetAllPoints()
    Theme.roundFill(row.fill)
    row.rule = Theme.line(row, "BOTTOM", colors.divider)
    row.hover = Theme.rectangle(row, colors.hover, "HIGHLIGHT")
    row.hover:SetAllPoints()
    Theme.roundFill(row.hover)
    row.heading = Theme.text(row, "bar", colors.goldTitle)
    row.heading:SetPoint("BOTTOMLEFT", 0, 7)
    row.cells, row.metas = {}, {}
    for _, column in ipairs(options.columns) do
        row.cells[column.key] = cell(row, column)
        if column.meta then
            row.metas[column.key] = cell(row, { style = "meta", color = colors.muted, right = column.right })
        end
    end
    --- Writes a cell and, where the column has one, its second line.
    function row.put(_, key, text, color, meta)
        local main, second = row.cells[key], row.metas[key]
        local place = self.places[key]
        local width = place and place.width or 0
        Theme.fitText(main, text or "", main.style, width)
        if color then
            main:SetTextColor(unpack(color))
        end
        if second then
            Theme.fitText(second, meta or "", second.style, width)
        end
        if place then
            local two = second and meta and meta ~= ""
            main:SetPoint("LEFT", row, "TOPLEFT", place.x, -self.rowHeight / 2 + (two and 8 or 0))
            if second then
                second:SetPoint("LEFT", row, "TOPLEFT", place.x, -self.rowHeight / 2 - 10)
            end
        end
    end
    row:SetScript("OnClick", function()
        if row.entry and not row.entry.heading and options.onClick then
            options.onClick(row.entry, row)
        end
    end)
    if options.build then
        options.build(row)
    end
    self.rows[index] = row
    return row
end

local function heightOf(self, entry)
    return entry.heading and 40 or self.rowHeight
end

--- Shows `entries`. `opened(entry)` tells the row open in place.
function Table:set(entries, opened)
    self.entries, self.opened = entries, opened
    self:refresh()
    -- Rows may have come and gone: the joystick reads them at its next look.
    addon.GamepadPage.settling = true
end

function Table:refresh()
    local width = number(self.scroll:GetWidth())
    if width <= 0 then
        width = 700
    end
    self.width = width
    self.places = Table.arrange(self.options.columns, width, self.lead, self.trail)
    self.scroll.content:SetWidth(width)
    for _, column in ipairs(self.options.columns) do
        local caption, place = self.captions[column.key], self.places[column.key]
        if caption then
            caption:SetShown(place ~= nil and #self.entries > 0)
            if place then
                caption:ClearAllPoints()
                caption:SetPoint("LEFT", self.frame, "TOPLEFT", place.x, -headerHeight / 2)
                caption:SetWidth(place.width)
            end
        end
    end
    local detail = self.options.detail
    local y, openIndex = 0, nil
    for index, entry in ipairs(self.entries) do
        self.offsets[index] = y
        y = y + heightOf(self, entry)
        if detail and not openIndex and self.opened and self.opened(entry) then
            openIndex = index
            detail:ClearAllPoints()
            detail:SetPoint("TOPLEFT", 0, -y)
            detail:SetWidth(width)
            local height = self.options.openDetail(entry, width)
            detail:SetHeight(height)
            y = y + height
        end
    end
    if detail then
        detail:SetShown(openIndex ~= nil)
    end
    self.openIndex, self.total = openIndex, y
    Widgets.fitScroll(self.scroll, y)
    self:place()
end

-- The first entry that reaches below `top`.
local function firstVisible(self, top)
    local low, high = 1, #self.entries
    while low < high do
        local middle = math.floor((low + high + 1) / 2)
        if self.offsets[middle] <= top then
            low = middle
        else
            high = middle - 1
        end
    end
    return low
end

--- Puts the rows in sight on the entries in sight.
function Table:place()
    if not self.places then
        return
    end
    local top = number(self.scroll:GetVerticalScroll())
    local room = number(self.scroll:GetHeight())
    if room <= 0 then
        room = 600
    end
    local used = 0
    if #self.entries > 0 then
        for index = firstVisible(self, top), #self.entries do
            local entry, y = self.entries[index], self.offsets[index]
            if y > top + room then
                break
            end
            used = used + 1
            self:draw(self:row(used), entry, index, y)
        end
    end
    for index = used + 1, #self.rows do
        self.rows[index]:Hide()
        self.rows[index].entry = nil
    end
end

function Table:draw(row, entry, index, y)
    row.entry, row.index = entry, index
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row:SetSize(self.width, heightOf(self, entry))
    local heading = entry.heading
    row.heading:SetShown(heading ~= nil)
    row:EnableMouse(heading == nil)
    if heading then
        Theme.setText(row.heading, heading)
    end
    local open = index == self.openIndex
    row.fill:SetColorTexture(unpack(open and colors.surface or { 0, 0, 0, 0 }))
    row.rule:SetShown(not open)
    for key, text in pairs(row.cells) do
        local place, second = self.places[key], row.metas[key]
        local shown = place ~= nil and not heading
        text:SetShown(shown)
        if shown then
            text:ClearAllPoints()
            text:SetWidth(place.width)
            text:SetPoint("LEFT", row, "TOPLEFT", place.x, -self.rowHeight / 2)
        end
        if second then
            second:SetShown(shown)
            if shown then
                second:ClearAllPoints()
                second:SetWidth(place.width)
            end
        end
    end
    row:Show()
    self.options.draw(row, entry, index)
end

--- Brings a row into sight, or the open one with what it shows.
function Table:reveal(index)
    index = index or self.openIndex
    if not index then
        return
    end
    local top = self.offsets[index]
    -- After the last row an offset may be left of a longer list.
    local bottom = index < #self.entries and self.offsets[index + 1] or self.total
    local room, at = number(self.scroll:GetHeight()), number(self.scroll:GetVerticalScroll())
    if room > 0 and bottom > at + room then
        at = math.min(top, bottom - room)
    end
    self.scroll:SetVerticalScroll(math.min(at, top))
end
