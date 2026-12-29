local _, addon = ...
-- The parts every profession guide is drawn with: the two panels ("Il tuo
-- percorso" and "Materiali"), the card of the current step, those of the later
-- ones and the material rows. All the guides use these and nothing of their own,
-- so that they cannot drift apart (DECISIONS.md, "One look for every guide").
local L, Theme = addon.L, addon.Theme
local Board = {}
addon.ProfessionBoard = Board

local function paragraph(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    text:SetSpacing(3)
    return text
end

-- A part of the guide: a title over a thin line and a meta text. It sits at the guide's frame level, so the
-- widgets placed over it draw above.
function Board.box(parent, title)
    local box = CreateFrame("Frame", nil, parent)
    local level = parent.GetFrameLevel and parent:GetFrameLevel()
    if type(level) == "number" then
        box:SetFrameLevel(level)
    end
    local strip = CreateFrame("Frame", nil, box)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    strip:SetHeight(34)
    Theme.line(strip, "BOTTOM", Theme.colors.divider)
    box.title = Theme.text(strip, "bar", Theme.colors.goldTitle)
    box.title:SetPoint("LEFT", 12, 0)
    box.title:SetText(title)
    box.meta = Theme.text(strip, "body", Theme.colors.text)
    box.meta:SetPoint("RIGHT", -12, 0)
    box.meta:SetJustifyH("RIGHT")
    box:Hide()
    return box
end

--- The title and the text at its right in a box of `width`; where they would
--- touch, the text goes under the title, in the same strip.
function Board.placeHeading(box, width)
    local title, meta = box.title, box.meta
    Theme.font(meta, "body")
    local touching = (meta:GetText() or "") ~= ""
        and Theme.textWidth(title, 9) + Theme.textWidth(meta, 7) + 36 > width
    title:ClearAllPoints()
    meta:ClearAllPoints()
    if touching then
        Theme.font(meta, "label")
        title:SetPoint("TOPLEFT", 12, -2)
        meta:SetPoint("BOTTOMLEFT", 12, 4)
    else
        title:SetPoint("LEFT", 12, 0)
        meta:SetPoint("RIGHT", -12, 0)
    end
end

function Board.line(card, index)
    local line = card.lines[index]
    if line then
        return line
    end
    line = CreateFrame("Frame", nil, card)
    line:SetHeight(24)
    line:EnableMouse(true)
    addon.Widgets.itemIcon(line, 22, 0)
    line.dot = Theme.rectangle(line, Theme.colors.gold, "ARTWORK")
    line.dot:SetSize(6, 6)
    line.dot:SetPoint("LEFT", 8, 0)
    line.count = Theme.text(line, "body", Theme.colors.text)
    line.count:SetPoint("RIGHT")
    line.count:SetJustifyH("RIGHT")
    line.name = Theme.text(line, "body", Theme.colors.text)
    line.name:SetPoint("LEFT", 30, 0)
    line.name:SetPoint("RIGHT", line.count, "LEFT", -8, 0)
    line.name:SetWordWrap(false)
    card.lines[index] = line
    return line
end

function Board.laterCard(parent)
    local card = CreateFrame("Frame", nil, parent)
    card.edges = Theme.outline(card, Theme.colors.dividerStrong)
    card.number = Theme.text(card, "panel", Theme.colors.muted)
    -- One line, whatever the size of each text.
    card.number:SetPoint("LEFT", card, "TOPLEFT", 12, -18)
    card.tag = Theme.text(card, "label", Theme.colors.gold)
    card.tag:SetPoint("LEFT", card.number, "RIGHT", 8, 0)
    card.title = Theme.text(card, "body", Theme.colors.secondary)
    card.title:SetPoint("LEFT", card.tag, "RIGHT", 8, 0)
    card.title:SetWordWrap(false)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetPoint("RIGHT", card, "TOPRIGHT", -12, -18)
    card.place:SetJustifyH("RIGHT")
    card.title:SetPoint("RIGHT", card.place, "LEFT", -8, 0)
    card.lines = {}
    return card
end

Board.tagColors = {
    gather = "success",
    purchase = "info",
    craft = "gold",
    withdraw = "goldTitle",
    verify_reserve = "goldTitle",
    convert = "goldTitle",
}

-- The card of the current step: number, kind, place, picture, title, a remark
-- when one is needed, then the facts and the material lines.
function Board.currentCard(parent)
    local card = Theme.plate(parent)
    Theme.rectangle(card, Theme.hex("#3A3018", 0.35), "BORDER"):SetAllPoints()
    Theme.outline(card, Theme.colors.gold, 1, 0, "ARTWORK")
    addon.Widgets.itemIcon(card, 26, 12)
    card.itemIcon:ClearAllPoints()
    card.itemIcon:SetPoint("TOPLEFT", 12, -30)
    card.number = Theme.text(card, "panel", Theme.colors.goldTitle)
    card.number:SetPoint("LEFT", card, "TOPLEFT", 12, -18)
    Theme.setText(card.number, "1")
    card.heading = Theme.text(card, "label", Theme.colors.success)
    card.heading:SetPoint("LEFT", card.number, "RIGHT", 8, 0)
    Theme.setText(card.heading, L.professionStepKinds.next)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetPoint("RIGHT", card, "TOPRIGHT", -12, -18)
    card.place:SetJustifyH("RIGHT")
    card.label = paragraph(card, "body", Theme.colors.text)
    card.remark = paragraph(card, "meta", Theme.colors.secondary)
    card.facts = addon.Facts.new(card)
    card.lines = {}
    return card
end

--- Sets the kind of the current step, in the colour of its kind.
function Board.setKind(card, kind, text)
    Theme.setText(card.heading, text or L.professionStepKinds[kind] or L.professionStepKinds.next)
    card.heading:SetTextColor(unpack(Theme.colors[Board.tagColors[kind] or "success"] or {}))
end

--- One material line of a step card: { id, name, count }, or a dot without id.
function Board.setLine(card, index, entry)
    local line = Board.line(card, index)
    addon.Widgets.setItem(line, entry.id)
    line.dot:SetShown(entry.id == nil)
    Theme.setText(line.name, entry.name)
    Theme.setText(line.count, entry.count or "")
    line:Show()
end

function Board.hideLines(card, from)
    for index = from, #card.lines do
        card.lines[index]:Hide()
    end
end

-- A row of "Materiali": picture, name above, counts and unit price below, and
-- on the right the Raccogli/Asta switch or the "Venditore" chip.
function Board.materialRow(parent, choose)
    local row = Theme.tableRow(parent)
    addon.Widgets.itemIcon(row, 24, 10)
    row.name = Theme.text(row, "body", Theme.colors.text)
    row.name:SetPoint("TOPLEFT", 42, -6)
    row.name:SetWordWrap(false)
    row.count = Theme.text(row, "meta", Theme.colors.secondary)
    row.count:SetPoint("BOTTOMLEFT", 42, 6)
    row.count:SetJustifyH("LEFT")
    row.count:SetWordWrap(false)
    row.source = Theme.segmented(
        row,
        { { "gather", L.farmSourceGather }, { "auction", L.farmSourceAuction } },
        function(key)
            choose(row.materialID, key)
        end,
        26
    )
    row.source:SetPoint("RIGHT", -8, 0)
    row.vendor = Theme.chip(row, "sky", L.farmSourceVendor)
    row.vendor:SetPoint("RIGHT", -8, 0)
    return row
end

--- Shows `source` ("gather" or "auction") on the switch, or the chip of a
--- merchant, or nothing, and leaves the rest of the row to the texts.
function Board.setSource(row, source, vendor)
    row.source:SetShown(source ~= nil)
    row.vendor:SetShown(source == nil and vendor == true)
    if source then
        row.source.select(source)
    end
    local right = source and row.source or vendor and row.vendor or nil
    for _, text in ipairs({ row.name, row.count }) do
        if right then
            text:SetPoint("RIGHT", right, "LEFT", -8, 0)
        else
            text:SetPoint("RIGHT", row, "RIGHT", -12, 0)
        end
    end
    Theme.fitText(row.name, row.name:GetText() or "", "body")
end

--- "Compra tutto ciò che manca", with its price when every price is known.
function Board.buyAll(parent, click)
    local button = Theme.button(parent, L.farmBuyAll, 234, 30, click)
    Board.button(button, "primary")
    return button
end

--- `rows`: { id, quantity } of the materials whose source can be switched.
function Board.presentBuyAll(button, prices, rows, chosen)
    local price, priced, pending = 0, prices ~= nil and rows[1] ~= nil, false
    for _, row in ipairs(rows) do
        local unit = priced and prices:unit(row[1])
        priced = unit and true or false
        price = price + (unit and unit.price * row[2] or 0)
        pending = pending or chosen[row[1]] ~= "auction"
    end
    Theme.setText(button, priced and L.farmBuyAllPrice:format(prices:money(price)) or L.farmBuyAll)
    button:SetShown(rows[1] ~= nil)
    button:SetEnabled(pending)
    -- SetEnabled gives the caption back the colour of its font.
    Theme.styleButton(button, pending and "primary" or "secondary", true)
end

--- The look of every button of the board: token colours, centred caption.
function Board.button(control, kind)
    Theme.buttonFont(control, "meta")
    Theme.styleButton(control, kind, true)
    if type(control.label) == "table" then
        control.label:SetJustifyH("CENTER")
    end
    return control
end
