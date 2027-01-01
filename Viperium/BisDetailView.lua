local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Parts, Detail = Theme.colors, addon.WishParts, addon.BisDetail
-- The detail of a card of Percorso BIS › Cosa fare, over the page it was opened
-- from: the pieces and the steps on the left, why it is worth it and what to
-- know on the right (BisDetail).
local View = {}
View.__index = View
addon.BisDetailView = View

local bandHeight, twoColumns, columnGap = 92, 760, 24
local title, pad = 32, 14

--- `top` is the height of the row of the tabs.
function View.new(core, parent, top, go, onClose)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", 0, -top - 12)
    frame:SetPoint("BOTTOMRIGHT")
    frame:Hide()
    local self = setmetatable({ core = core, go = go, frame = frame, pieces = {}, notes = {} }, View)
    self.back = Theme.backLink(frame, L.calendarBack, onClose)
    self.back:SetPoint("TOPLEFT", 0, 0)
    self.scroll = Widgets.scrollFrame(frame)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -30)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.band = addon.PageParts.band(content, core, bandHeight, 0.4)
    self.band:SetPoint("TOPLEFT")
    self.name = Theme.textLine(self.band.top, "page", colors.goldBright)
    self.name:SetPoint("LEFT", 18, 13)
    self.meta = Theme.textLine(self.band.top, "body", colors.railText)
    self.meta:SetPoint("LEFT", 18, -16)
    self.piecesTitle = Theme.blockTitle(content, "")
    self.stepsTitle = Theme.blockTitle(content, L.itemGuideSteps)
    self.whyTitle = Theme.blockTitle(content, L.bis.detail.why)
    self.steps = addon.StepList.new(content)
    self.scroll:HookScript("OnSizeChanged", function()
        self:arrange()
    end)
    return self
end

function View:close()
    self.key, self.data = nil, nil
    self.frame:Hide()
end

--- Shows a card of the road by its key; false when the road does not have it
--- any more.
function View:open(key, road, facts)
    local row = Detail.find(road, key)
    if not row then
        self:close()
        return false
    end
    local again = self.key == key
    self.key = key
    local data = Detail.read({ core = self.core, road = road, go = self.go, facts = facts }, row)
    -- The client says the new size inside Show: nothing is arranged before its
    -- rows are there.
    self.frame:Show()
    self:draw(data)
    if not again then
        self.scroll:SetVerticalScroll(0)
    end
    return true
end

local function buildPiece(self)
    local row = CreateFrame("Button", nil, self.scroll.content)
    Theme.rectangle(row, Parts.ground):SetAllPoints()
    row.edges = Theme.outline(row, colors.panelEdge)
    row.icon = Parts.icon(row, 42, self.go.piece)
    row.icon:SetPoint("TOPLEFT", 12, -12)
    row.name = Theme.textLine(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 66, -11)
    row.slot = Theme.textLine(row, "meta", colors.muted)
    row.slot:SetPoint("TOPRIGHT", -34, -12)
    row.text = Theme.text(row, "meta", colors.secondary)
    row.text:SetWordWrap(true)
    row.text:SetJustifyV("TOP")
    row.text:SetPoint("TOPLEFT", 66, -32)
    Theme.icon(row, "right", 14, colors.gold):SetPoint("TOPRIGHT", -10, -12)
    row:SetScript("OnClick", function()
        self.go.piece(row.id)
    end)
    row:SetScript("OnEnter", function()
        Theme.setOutline(row.edges, colors.gold)
    end)
    row:SetScript("OnLeave", function()
        Theme.setOutline(row.edges, colors.panelEdge)
    end)
    return row
end

local function buildNote(self)
    local note = CreateFrame("Frame", nil, self.scroll.content)
    Theme.rectangle(note, colors.surface):SetAllPoints()
    note.title = Theme.text(note, "body", colors.goldTitle)
    note.title:SetWordWrap(true)
    note.title:SetPoint("TOPLEFT", pad, -11)
    note.text = Theme.text(note, "body", colors.secondary)
    note.text:SetWordWrap(true)
    note.text:SetPoint("TOPLEFT", note.title, "BOTTOMLEFT", 0, -5)
    return note
end

function View:draw(data)
    if self.subject ~= self.key then
        self.subject, self.band.file = self.key, nil
        self.band.art:set(data.subject)
    end
    Theme.setText(self.piecesTitle, data.piecesTitle)
    self.piecesTitle:SetShown(#data.pieces > 0)
    Parts.pool(self.pieces, #data.pieces, function()
        return buildPiece(self)
    end)
    for index, piece in ipairs(data.pieces) do
        local row = self.pieces[index]
        row.id, row.words = piece.id, piece.name
        row.icon:set(piece.id)
        row.name:SetTextColor(unpack(Parts.quality(piece.id)))
        Theme.setText(row.slot, piece.slot or "")
        Theme.setText(row.text, table.concat(piece.lines, "\n"))
    end
    -- Only the next step has its button, and those that are ready to be used
    -- in any order: a small one on the side.
    local seen
    for _, step in ipairs(data.steps) do
        local open = step.state ~= "done"
        step.buttons = open and not seen and step.button and { step.button } or nil
        step.side = open and seen and step.button or nil
        seen = seen or open
    end
    self.whyTitle:SetShown(#data.notes > 0)
    Parts.pool(self.notes, #data.notes, function()
        return buildNote(self)
    end)
    for index, note in ipairs(data.notes) do
        Theme.setText(self.notes[index].title, note[1])
        Theme.setText(self.notes[index].text, note[2] or "")
    end
    self.data = data
    self:arrange()
end

-- The rows of the pieces from `y`; the height reached.
function View:arrangePieces(width, y, put)
    for index, piece in ipairs(self.data.pieces) do
        local row = self.pieces[index]
        put(row, 0, y)
        local room = width - 66 - 34
        local slot = piece.slot and math.ceil(Theme.textWidth(row.slot, 7)) + 10 or 0
        Theme.fitText(row.name, row.words, "body", room - slot)
        row.text:SetWidth(room)
        local height = math.max(66, 32 + math.ceil(row.text:GetStringHeight() or 16) + 12)
        row:SetSize(width, height)
        y = y + height + 8
    end
    return y
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if not self.data or width < 100 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local function put(region, x, y)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    end
    self.band:SetWidth(width)
    Theme.fitText(self.name, self.data.title, "page", width - 36)
    Theme.fitText(self.meta, self.data.meta, "body", width - 36)
    local split = width >= twoColumns
    local side = split and math.floor(width * 0.34) or width
    local main = split and width - side - columnGap or width
    local start = bandHeight + 18
    local y = start
    local function putSteps()
        put(self.stepsTitle, 0, y)
        y = self.steps:draw(self.data.steps, main, 0, y + title) + 18
    end
    if self.data.stepsFirst then
        putSteps()
    end
    if #self.data.pieces > 0 then
        put(self.piecesTitle, 0, y)
        y = self:arrangePieces(main, y + title, put) + 10
    end
    if not self.data.stepsFirst then
        putSteps()
    end
    local x, at = split and main + columnGap or 0, split and start or y + 18
    if #self.data.notes > 0 then
        put(self.whyTitle, x, at)
        at = at + title
        for index in ipairs(self.data.notes) do
            local note = self.notes[index]
            put(note, x, at)
            note.title:SetWidth(side - 2 * pad)
            note.text:SetWidth(side - 2 * pad)
            local height = 11
                + math.ceil(note.title:GetStringHeight() or 16)
                + 5
                + math.ceil(note.text:GetStringHeight() or 16)
                + 13
            note:SetSize(side, height)
            at = at + height + 8
        end
    end
    Widgets.fitScroll(self.scroll, math.max(y, at) + 10)
end
