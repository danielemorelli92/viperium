local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Blocks, Diagram = Theme.colors, addon.GuideBlocks, addon.DungeonGuideDiagram
-- The blocks of the class guides that explain with pictures: icons in a row
-- with arrows, cards with a large icon, what comes at each level, what to do
-- instead of a mistake. They go in the column of GuideBlocks; every spell is
-- { name, texture }.
local Pictures = {}
addon.GuidePictures = Pictures

local function picture(parent, size)
    local icon = CreateFrame("Frame", nil, parent)
    icon:SetSize(size, size)
    icon.edge = Theme.rectangle(icon, colors.frame, "BORDER")
    icon.edge:SetPoint("TOPLEFT", -2, 2)
    icon.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetAllPoints()
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:EnableMouse(true)
    icon:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, control.name)
    end)
    icon:SetScript("OnLeave", Theme.hideTooltip)
    return icon
end
Pictures.picture = picture

local function show(icon, spell, x, y)
    icon.name = spell.name
    icon.texture:SetTexture(spell.texture)
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", x, -y)
    icon:Show()
end

local function hideFrom(list, index)
    for position = index, #list do
        list[position]:Hide()
    end
end

local function newFlow(parent)
    local pane = CreateFrame("Frame", nil, parent)
    Theme.rectangle(pane, colors.well):SetAllPoints()
    Theme.outline(pane, colors.divider)
    pane.icons, pane.arrows, pane.captions = {}, {}, {}
    return pane
end

--- Abilities in a row, each with its caption: { spells, caption }. Two
--- abilities of one step stand side by side.
function Pictures.flow(blocks, steps)
    local pane, width = blocks:block("flow", newFlow), blocks.width
    -- A small window has two rows.
    local columns = #steps
    if width / columns < 92 then
        columns = math.ceil(columns / 2)
    end
    -- A column with two pictures is wider by one, so its arrows stay free.
    local size, wide, spare = 46, {}, width - 16
    for index, step in ipairs(steps) do
        local column = (index - 1) % columns
        wide[column] = math.max(wide[column] or 0, (#step[1] - 1) * (size + 8))
    end
    for column = 0, columns - 1 do
        spare = spare - wide[column]
    end
    local base = math.floor(spare / columns)
    local used, y, tallest, left = 0, 14, 0, 8
    for index, step in ipairs(steps) do
        local column = (index - 1) % columns
        if column == 0 and index > 1 then
            y, tallest, left = y + tallest + 12, 0, 8
        end
        local cell, count = base + wide[column], #step[1]
        local x = left + (cell - count * size - (count - 1) * 8) / 2
        for position, spell in ipairs(step[1]) do
            used = used + 1
            pane.icons[used] = pane.icons[used] or picture(pane, size)
            show(pane.icons[used], spell, x + (position - 1) * (size + 8), y)
        end
        local caption = pane.captions[index]
        if not caption then
            caption = Theme.text(pane, "meta", colors.text)
            caption:SetJustifyH("CENTER")
            caption:SetWordWrap(true)
            pane.captions[index] = caption
        end
        caption:ClearAllPoints()
        caption:SetPoint("TOPLEFT", left + 4, -y - size - 8)
        caption:SetWidth(cell - 8)
        Theme.setText(caption, step[2])
        caption:Show()
        tallest = math.max(tallest, size + 8 + Blocks.height(caption, 13))
        local arrow = pane.arrows[index]
        if not arrow then
            arrow = pane:CreateTexture(nil, "ARTWORK")
            arrow:SetSize(20, 20)
            pane.arrows[index] = arrow
        end
        arrow:ClearAllPoints()
        arrow:SetPoint("CENTER", pane, "TOPLEFT", left, -y - size / 2)
        Diagram.glyph(arrow, "arrow", colors.gold)
        arrow:SetShown(column > 0)
        left = left + cell
    end
    hideFrom(pane.icons, used + 1)
    hideFrom(pane.captions, #steps + 1)
    hideFrom(pane.arrows, #steps + 1)
    local height = y + tallest + 12
    pane:SetSize(width, height)
    blocks.y = blocks.y + height + 8
end

local function newCards(parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane.cards = {}
    return pane
end

local function newCard(parent)
    local card = CreateFrame("Frame", nil, parent)
    Theme.rectangle(card, colors.surface):SetAllPoints()
    Theme.outline(card, colors.divider)
    Theme.line(card, "TOP", colors.gold, 2, "ARTWORK")
    card.icon = picture(card, 48)
    card.title = Theme.text(card, "body", colors.goldBright)
    card.title:SetWordWrap(true)
    card.text = Theme.text(card, "body", colors.text)
    card.text:SetWordWrap(true)
    return card
end

--- Rules side by side: { spell, title, text }; one below the other in a
--- small window.
function Pictures.cards(blocks, rows)
    local pane, width = blocks:block("cards", newCards), blocks.width
    local across = width >= 540
    local cell = across and math.floor((width - 8 * (#rows - 1)) / #rows) or width
    local y, tallest = 0, 0
    for index, row in ipairs(rows) do
        local card = pane.cards[index] or newCard(pane)
        pane.cards[index] = card
        local left, top = across and 12 or 74, across and 72 or 12
        show(card.icon, row[1], across and (cell - 48) / 2 or 12, 12)
        for _, region in ipairs({ card.title, card.text }) do
            region:SetJustifyH(across and "CENTER" or "LEFT")
            region:SetWidth(cell - left - 12)
            region:ClearAllPoints()
        end
        card.title:SetPoint("TOPLEFT", left, -top)
        Theme.setText(card.title, row[2])
        top = top + Blocks.height(card.title, 15) + 5
        card.text:SetPoint("TOPLEFT", left, -top)
        Theme.setText(card.text, row[3])
        local height = math.max(72, top + Blocks.height(card.text, 15) + 12)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", across and (index - 1) * (cell + 8) or 0, -y)
        card:SetSize(cell, height)
        card:Show()
        if not across then
            y = y + height + 6
        end
        tallest = math.max(tallest, height)
    end
    hideFrom(pane.cards, #rows + 1)
    if across then
        for index = 1, #rows do
            pane.cards[index]:SetHeight(tallest)
        end
        y = tallest + 6
    end
    pane:SetSize(width, y)
    blocks.y = blocks.y + y + 4
end

--- What comes at each level: { level, spell }. What the character already
--- has is lit, the next one has a gold frame.
function Pictures.ladder(blocks, rows, level)
    local pane, width = blocks:block("ladder", newFlow), blocks.width
    local columns = math.min(#rows, math.max(1, math.floor((width - 16) / 86)))
    local cell = math.floor((width - 16) / columns)
    local size, following = 40, nil
    for index, row in ipairs(rows) do
        local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
        local x, y = 8 + column * cell, 12 + line * 92
        local icon = pane.icons[index] or picture(pane, size)
        pane.icons[index] = icon
        show(icon, row[2], x + (cell - size) / 2, y)
        local has = level >= row[1]
        following = following or not has and index or nil
        icon:SetAlpha((has or index == following) and 1 or 0.35)
        icon.edge:SetColorTexture(unpack(index == following and colors.goldBright or colors.frame))
        local caption = pane.captions[index]
        if not caption then
            caption = Theme.text(pane, "meta", colors.text)
            caption:SetJustifyH("CENTER")
            pane.captions[index] = caption
        end
        caption:ClearAllPoints()
        caption:SetPoint("TOPLEFT", x + 3, -y - size - 6)
        caption:SetWidth(cell - 6)
        caption:SetTextColor(
            unpack(index == following and colors.goldBright or has and colors.text or colors.muted)
        )
        Theme.setText(caption, L.classGuideLevel:format(row[1], row[2].name))
        caption:Show()
    end
    hideFrom(pane.icons, #rows + 1)
    hideFrom(pane.captions, #rows + 1)
    local height = 12 + math.ceil(#rows / columns) * 92
    pane:SetSize(width, height)
    blocks.y = blocks.y + height + 8
end

local function newMistake(parent)
    local row = CreateFrame("Frame", nil, parent)
    Theme.rectangle(row, colors.surface):SetAllPoints()
    Theme.outline(row, colors.divider)
    row.icon = picture(row, 44)
    row.icon.edge:SetColorTexture(unpack(colors.danger))
    -- On a frame of its own, above the icon.
    row.badge = CreateFrame("Frame", nil, row.icon)
    row.badge:SetSize(20, 20)
    row.badge:SetPoint("CENTER", row.icon, "BOTTOMRIGHT", -1, 1)
    Theme.disc(row.badge, 20, colors.badge, "BORDER", 0):SetPoint("CENTER")
    Theme.icon(row.badge, "close", 12, colors.text):SetPoint("CENTER")
    row.wrong = Theme.text(row, "body", colors.text)
    row.wrong:SetPoint("TOPLEFT", 74, -12)
    row.wrong:SetWordWrap(true)
    row.check = Theme.icon(row, "check", 16, colors.successText)
    row.instead = Theme.text(row, "body", colors.successText)
    row.instead:SetWordWrap(true)
    return row
end

--- A mistake crossed out and, in green, what to do instead.
function Pictures.mistake(blocks, spell, wrong, instead)
    local row, width = blocks:block("mistake", newMistake), blocks.width
    show(row.icon, spell, 14, 12)
    row.wrong:SetWidth(width - 86)
    Theme.setText(row.wrong, wrong)
    local y = 12 + Blocks.height(row.wrong, 15) + 8
    row.check:ClearAllPoints()
    row.check:SetPoint("TOPLEFT", 74, -y + 1)
    row.instead:ClearAllPoints()
    row.instead:SetPoint("TOPLEFT", 96, -y)
    row.instead:SetWidth(width - 108)
    Theme.setText(row.instead, instead)
    local height = math.max(70, y + Blocks.height(row.instead, 15) + 12)
    row:SetSize(width, height)
    blocks.y = blocks.y + height + 6
end
