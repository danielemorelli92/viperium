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
        and Theme.textWidth(title, 9) + Theme.textWidth(meta, 7) + 60 > width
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

-- The place of a step in the row, in a ring at the left of its title.
local function numbered(card, y)
    local ring = Theme.disc(card, 24, Theme.colors.frame, "BORDER", 0)
    ring:SetPoint("CENTER", card, "TOPLEFT", 24, y)
    Theme.disc(card, 21, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER", ring)
    card.number = Theme.text(card, "meta", Theme.colors.goldTitle)
    card.number:SetPoint("CENTER", ring)
end

--- A later step in one line: number, title, place and count. A click opens its
--- materials; `toggled` places the page again.
function Board.laterCard(parent, toggled)
    local card = CreateFrame("Button", nil, parent)
    card.edges = Theme.outline(card, Theme.colors.dividerStrong)
    numbered(card, -20)
    card.title = Theme.text(card, "body", Theme.colors.text)
    card.title:SetPoint("LEFT", card, "TOPLEFT", 46, -20)
    card.title:SetWordWrap(false)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetPoint("LEFT", card.title, "RIGHT", 10, 0)
    card.place:SetWordWrap(false)
    card.arrow = Theme.icon(card, "right", 13)
    card.arrow:SetPoint("RIGHT", card, "TOPRIGHT", -10, -20)
    card.count = Theme.text(card, "body", Theme.colors.text)
    card.count:SetPoint("RIGHT", card, "TOPRIGHT", -30, -20)
    card.lines, card.filled = {}, 0
    card.open, card.opens = false, false
    card:SetScript("OnClick", function()
        if card.opens then
            card.open = not card.open
            toggled()
        end
    end)
    card:SetScript("OnEnter", function()
        Theme.setOutline(card.edges, card.opens and Theme.colors.gold or Theme.colors.dividerStrong)
    end)
    card:SetScript("OnLeave", function()
        Theme.setOutline(card.edges, Theme.colors.dividerStrong)
    end)
    return card
end

--- What a later step says: its number, title and place. A new step is closed.
function Board.setLater(card, number, title, place)
    if card.title:GetText() ~= title then
        card.open = false
    end
    Theme.setText(card.number, tostring(number))
    Theme.setText(card.title, title)
    Theme.setText(card.place, place or "")
end

--- Shows the lines of a card, or none, and what the closed card counts.
function Board.showLines(card, shown)
    for index, line in ipairs(card.lines) do
        line:SetShown(shown and index <= card.filled)
    end
    if not card.arrow then
        return
    end
    local filled = card.filled
    card.opens = filled > 0 and not card.lines[1].dot:IsShown()
    card.arrow:SetShown(card.opens)
    Theme.setIcon(card.arrow, shown and card.opens and "down" or "right")
    Theme.setText(
        card.count,
        filled == 1 and card.lines[1].count:GetText()
            or filled > 1 and L.professionStepMaterials:format(filled)
            or ""
    )
end

--- Title, place and count of a later step in a card of `width`.
function Board.placeLater(card, width)
    local count = math.ceil(Theme.textWidth(card.count, 7))
    local place = math.ceil(Theme.textWidth(card.place, 6))
    local room = width - 46 - 30 - count - 12
    local title = math.min(math.ceil(Theme.textWidth(card.title, 7)) + 2, room)
    card.title:SetWidth(math.max(1, title))
    card.place:SetShown(place > 0 and title + 10 + place <= room)
end

-- The card of the current step: number, picture, title, place, how and where in
-- a sentence, then a remark. The materials are in their own panel.
function Board.currentCard(parent)
    local card = Theme.plate(parent)
    Theme.rectangle(card, Theme.hex("#3A3018", 0.35), "BORDER"):SetAllPoints()
    Theme.outline(card, Theme.colors.gold, 1, 0, "ARTWORK")
    addon.Widgets.itemIcon(card, 26, 12)
    card.itemIcon:ClearAllPoints()
    card.itemIcon:SetPoint("TOPLEFT", 46, -11)
    numbered(card, -24)
    Theme.setText(card.number, "1")
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetPoint("RIGHT", card, "TOPRIGHT", -12, -24)
    card.place:SetJustifyH("RIGHT")
    card.label = paragraph(card, "body", Theme.colors.text)
    card.remark = paragraph(card, "meta", Theme.colors.secondary)
    card.facts = addon.Facts.new(card)
    -- Always open: no arrow.
    card.lines, card.filled, card.arrow = {}, 0, false
    return card
end

--- The title of the path, with the rank it leads to.
function Board.setTarget(board, target)
    Theme.setText(
        board.pathBox.title,
        target and L.professionPathTarget:format(target) or L.professionPathTitle
    )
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
    card.filled = from - 1
    for index = from, #card.lines do
        card.lines[index]:Hide()
    end
end

-- Where a material comes from, one word: a click takes the other source.
local function newSource(row, choose)
    local source = Theme.link(row, "", function()
        choose(row.materialID, row.source.key == "gather" and "auction" or "gather")
    end)
    Theme.buttonFont(source, "meta")
    source.label:SetPoint("LEFT")
    source.arrow = Theme.icon(source, "down", 11, Theme.colors.successText)
    source.arrow:SetPoint("RIGHT", 0, -1)
    source:SetPoint("RIGHT", -8, 0)
    Theme.hint(source, function()
        return L.farmSourceHints[source.key]
    end)
    function source.select(key)
        source.key = key
        Theme.setLink(source, L.farmSources[key])
        source.label:SetTextColor(unpack(Theme.colors.successText))
        source:SetWidth(math.ceil(Theme.textWidth(source.label, 6)) + 18)
    end
    return source
end

-- A row of "Materiali": picture, name above, counts and unit price below, and
-- on the right where it comes from.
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
    row.source = newSource(row, choose)
    row.only = Theme.text(row, "meta", Theme.colors.secondary)
    row.only:SetPoint("RIGHT", -8, 0)
    return row
end

--- Shows `source` ("gather" or "auction") as a word to click, or the `only`
--- place it comes from ("vendor" or "auction") as a text, or nothing, and leaves
--- the rest of the row to the texts.
function Board.setSource(row, source, only)
    row.source:SetShown(source ~= nil)
    row.only:SetShown(source == nil and only ~= nil)
    Theme.setText(row.only, only and L.farmSources[only] or "")
    if source then
        row.source.select(source)
    end
    local right = source and row.source or only and row.only or nil
    for _, text in ipairs({ row.name, row.count }) do
        if right then
            text:SetPoint("RIGHT", right, "LEFT", -8, 0)
        else
            text:SetPoint("RIGHT", row, "RIGHT", -12, 0)
        end
    end
    Theme.fitText(row.name, row.name:GetText() or "", "body")
end

--- The notes under the materials: what is left to spend, always there, and why
--- this recipe, behind a click.
function Board.addNotes(board, toggled)
    board.whyOpen = false
    board.priceNote = addon.Facts.new(board.materialsBox)
    board.whyNote = addon.Facts.new(board.materialsBox)
    board.why = Theme.link(board.frame, L.priceWhy, function()
        board.whyOpen = not board.whyOpen
        toggled()
    end)
    board.why:Hide()
end

--- `costs` and `reasons` are lists of Facts.
function Board.setNotes(board, costs, reasons)
    board.priceNote:setFacts(costs)
    board.whyNote:setFacts(reasons or {})
end

--- "Mostra tutte le tappe", at the bottom of the path.
function Board.routeToggle(board, toggled)
    board.routeExpanded = false
    board.routeToggle = Theme.link(board.frame, L.farmRouteExpand, function()
        board.routeExpanded = not board.routeExpanded
        toggled()
    end)
end

function Board.presentRouteToggle(board, more)
    board.routeToggle:SetShown(more)
    Theme.setLink(board.routeToggle, board.routeExpanded and L.farmRouteCollapse or L.farmRouteExpand)
end

--- "Compra tutto ciò che manca", with its price when every price is known.
function Board.buyAll(parent, click)
    local button = Theme.button(parent, L.farmBuyAll, 234, 30, click)
    Board.button(button, "secondary")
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
    Theme.styleButton(button, "secondary", true)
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
