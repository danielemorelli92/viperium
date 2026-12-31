local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Service, Numbers = addon.Recruiting, addon.RecruitNumbers
-- Quadro › Reclutamento › Rendimento (owner, 2026-12-31): where, at what hour and on
-- which day the messages are answered, to choose the next campaigns. The rows are
-- compared on the answers: who comes in is too few to tell them apart. A click on a
-- row keeps the other two tables to it, a second click lets it go.
local View = {}
View.__index = View
addon.RecruitYieldView = View

local TILE, HEAD, ROW, GAP, TIP = 78, 22, 28, 32, 40
local kinds = { "zone", "band", "day" }

local function line(parent, style, color, right)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    text:SetJustifyH(right and "RIGHT" or "LEFT")
    return text
end

local function hundred(value)
    return tostring(math.floor(value + 0.5))
end

function View.new(core, parent)
    local self = setmetatable({ core = core, tiles = {}, tables = {}, chosen = {} }, View)
    self.scroll = Widgets.scrollFrame(parent)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content, texts = self.scroll.content, L.recruit
    self.tip = CreateFrame("Frame", nil, content)
    self.tip:SetHeight(TIP)
    Theme.rectangle(self.tip, colors.selected):SetAllPoints()
    self.tip.text = line(self.tip, "body", colors.goldBright)
    self.tip.text:SetPoint("LEFT", 14, 0)
    self.tip.text:SetPoint("RIGHT", -10, 0)
    for index, name in ipairs(texts.yieldTiles) do
        local tile = CreateFrame("Frame", nil, content)
        tile:SetHeight(TILE)
        Theme.rectangle(tile, colors.surface):SetAllPoints()
        tile.value = line(tile, "banner", colors.goldBright)
        tile.value:SetPoint("TOPLEFT", 14, -6)
        tile.name = line(tile, "body", colors.text)
        tile.name:SetPoint("TOPLEFT", 14, -37)
        tile.name:SetPoint("RIGHT", -8, 0)
        tile.name:SetText(name)
        tile.note = line(tile, "meta", colors.muted)
        tile.note:SetPoint("TOPLEFT", 14, -56)
        tile.note:SetPoint("RIGHT", -8, 0)
        self.tiles[index] = tile
    end
    for _, kind in ipairs(kinds) do
        local block = { kind = kind, rows = {}, heads = {}, count = 0 }
        block.title = line(content, "bar", colors.goldTitle)
        block.title:SetText(texts.yieldTitles[kind])
        for _, key in ipairs({ "name", "rate", "sent", "entered", "level" }) do
            local caption = key == "name" and texts.yieldNames[kind] or texts.yieldColumns[key]
            block.heads[key] = line(content, "meta", colors.muted, key ~= "name" and key ~= "rate")
            block.heads[key]:SetText(caption)
        end
        self.tables[kind] = block
    end
    self.hint = Theme.text(content, "meta", colors.muted)
    self.hint:SetWordWrap(true)
    self.hint:SetText(texts.yieldHint)
    self.scroll:HookScript("OnSizeChanged", function()
        if self.data and self.scroll:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

local function rowOf(self, block, index)
    local row = block.rows[index]
    if not row then
        row = CreateFrame("Button", nil, self.scroll.content)
        row:SetHeight(ROW)
        row.fill = Theme.rectangle(row, { 0, 0, 0, 0 })
        row.fill:SetAllPoints()
        Theme.rectangle(row, colors.hover, "HIGHLIGHT"):SetAllPoints()
        Theme.line(row, "BOTTOM", colors.divider)
        row.name = line(row, "body", colors.text)
        row.rate = line(row, "body", colors.text, true)
        row.few = line(row, "meta", colors.muted, true)
        row.few:SetText(L.recruit.yieldFew)
        for _, key in ipairs({ "sent", "entered", "level" }) do
            row[key] = line(row, "body", colors.text, true)
        end
        row.track = Theme.rectangle(row, colors.divider, "BORDER")
        row.track:SetHeight(8)
        row.bar = Theme.rectangle(row, colors.success, "ARTWORK")
        row.bar:SetHeight(8)
        row:SetScript("OnClick", function()
            local key = row.entry.key
            self.chosen[block.kind] = self.chosen[block.kind] ~= key and key or nil
            self:show(self.span)
        end)
        block.rows[index] = row
    end
    return row
end

--- The name of a row: a zone, three hours of the day or a weekday.
function View:name(kind, key)
    if kind == "zone" then
        return Widgets.display(self.core.recruiting:zoneName(key))
    elseif kind == "band" then
        local hours = addon.RecruitWire.band
        return L.recruit.yieldBand:format(key * hours, (key + 1) * hours)
    end
    local name = L.calendarWeekdayNames[key]
    -- The first letter of every weekday is a plain one.
    return name:sub(1, 1):upper() .. name:sub(2)
end

--- Shows the last `span` days, nil for all of them. Returns whether there is any.
function View:show(span)
    local texts, service = L.recruit, self.core.recruiting
    self.span = span
    local data = service:yieldTotals(span, self.chosen)
    if data.total.sent + data.total.replies + data.total.entered == 0 and next(self.chosen) then
        -- What was chosen is not in these days.
        self.chosen = {}
        data = service:yieldTotals(span, self.chosen)
    end
    self.data = data
    local total = data.total
    local figures = {
        { total.sent, Numbers.plural(texts.tileZones, #data.zone) },
        { total.replies, total.rate and texts.yieldRate:format(hundred(total.rate)) or "" },
        {
            total.entered,
            total.entered > 0 and total.sent >= Service.enough and texts.yieldEach:format(
                hundred(total.sent / total.entered)
            ) or "",
        },
        { total.level or "–", texts.yieldLevelAbout },
    }
    for index, figure in ipairs(figures) do
        Theme.setText(self.tiles[index].value, tostring(figure[1]))
        Theme.setText(self.tiles[index].note, figure[2])
    end
    local tips = {}
    for _, kind in ipairs(kinds) do
        local block, best = self.tables[kind], Service.bestYield(data[kind])
        block.count = #data[kind]
        if best and not self.chosen[kind] then
            local name = self:name(kind, best.key)
            tips[#tips + 1] = kind == "zone" and name
                or kind == "band" and texts.yieldHours:format(name)
                or L.calendarWeekdayNames[best.key]
        end
        for index, entry in ipairs(data[kind]) do
            local row, chosen = rowOf(self, block, index), self.chosen[kind] == entry.key
            row.entry = entry
            row.share = entry.rate and best and entry.rate / best.rate or entry.rate and entry.rate / 100
            Theme.setText(row.name, self:name(kind, entry.key))
            row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
            row.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
            Theme.setText(row.rate, entry.rate and hundred(entry.rate) or "")
            row.bar:SetColorTexture(unpack(entry == best and colors.goldTitle or colors.success))
            Theme.setText(row.sent, tostring(entry.sent))
            Theme.setText(row.entered, tostring(entry.entered))
            row.entered:SetTextColor(unpack(entry.entered > 0 and colors.successText or colors.muted))
            Theme.setText(row.level, entry.level and tostring(entry.level) or "")
            row:Show()
        end
        for index = block.count + 1, #block.rows do
            block.rows[index]:Hide()
        end
    end
    Theme.setText(
        self.tip.text,
        #tips > 0 and texts.yieldBest:format(table.concat(tips, "  ·  "))
            or texts.yieldSoon:format(Service.enough)
    )
    local any = total.sent + total.replies + total.entered > 0
    self.scroll:SetShown(any)
    if any then
        self:arrange()
    end
    return any
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local function put(region, x, y, size)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
        if size then
            region:SetWidth(size)
        end
    end
    local wide = width >= 700
    put(self.tip, 0, 0, width)
    local columns = wide and 4 or 2
    local size = math.floor((width - (columns - 1) * 2) / columns)
    local top = TIP + 8
    for index, tile in ipairs(self.tiles) do
        local step = math.floor((index - 1) / columns)
        put(tile, (index - 1) % columns * (size + 2), top + step * (TILE + 2), size)
    end
    top = top + 4 / columns * (TILE + 2) + 14
    local half = wide and math.floor((width - GAP) / 2) or width
    local name = math.min(150, math.floor(half * 0.32))
    local cell = { rate = 34, sent = 56, entered = 60, level = 80 }
    local track = math.max(16, half - name - 8 - cell.rate - cell.sent - cell.entered - cell.level - 4)
    local function draw(block, x, y)
        put(block.title, x, y)
        y = y + 24
        put(block.heads.name, x + 4, y + 3, name)
        put(block.heads.rate, x + name + 8, y + 3, track + cell.rate)
        local at = name + 8 + track + cell.rate
        for _, key in ipairs({ "sent", "entered", "level" }) do
            put(block.heads[key], x + at, y + 3, cell[key])
            at = at + cell[key]
        end
        y = y + HEAD
        for index = 1, block.count do
            local row = block.rows[index]
            put(row, x, y, half)
            local function place(region, from, room)
                region:ClearAllPoints()
                region:SetPoint("LEFT", from, 0)
                region:SetWidth(math.max(1, room))
            end
            place(row.name, 4, name)
            place(row.track, name + 8, track)
            place(row.bar, name + 8, track * (row.share or 0))
            row.track:SetShown(row.share ~= nil)
            row.bar:SetShown((row.share or 0) > 0)
            row.few:SetShown(row.share == nil)
            place(row.few, name + 8, track + cell.rate)
            place(row.rate, name + 8 + track, cell.rate)
            local from = name + 8 + track + cell.rate
            for _, key in ipairs({ "sent", "entered", "level" }) do
                place(row[key], from, cell[key])
                from = from + cell[key]
            end
            y = y + ROW
        end
        return y + 18
    end
    local left = draw(self.tables.zone, 0, top)
    left = draw(self.tables.band, 0, left)
    local right = draw(self.tables.day, wide and half + GAP or 0, wide and top or left)
    put(self.hint, wide and half + GAP or 0, right, half)
    right = right + math.ceil(self.hint:GetStringHeight() or 30)
    Widgets.fitScroll(self.scroll, math.max(left, right) + 8)
end
