local _, addon = ...
local Theme = addon.Theme
local colors = Theme.colors
-- A card on a picture: what it is, its name, how far it is and what comes
-- next, written from the bottom up so the subject stays in sight. Panoramica,
-- the reputations, the dungeon keys and the professions share it.
local Card = {}
addon.PictureCard = Card

local inset, barHeight = 14, 6
local buttonHeight = 28

local function line(parent, style, color, wrap)
    local region = Theme.text(parent, style, color)
    region.style = style
    region:SetWordWrap(wrap == true)
    if region.SetMaxLines then
        region:SetMaxLines(wrap and 2 or 1)
    end
    if region.SetShadowOffset then
        region:SetShadowColor(0, 0, 0, 1)
        region:SetShadowOffset(0, -1)
    end
    return region
end

--- click(card) opens the card; its data is in card.data.
function Card.new(parent, platform, click)
    local card = CreateFrame("Button", nil, parent)
    card.cover = addon.Art.banner(card, platform, Theme.hex("#0A0F0D"), true, 0.28)
    Theme.inside(card.cover, card)
    local top = CreateFrame("Frame", nil, card)
    top:SetAllPoints()
    top:SetFrameLevel((card:GetFrameLevel() or 1) + 4)
    card.top = top
    card.edges = Theme.roundLine(top, colors.divider)
    card.kind = line(top, "meta", colors.successText)
    card.title = line(top, "bar", colors.goldBright, true)
    card.info = line(top, "meta", colors.text)
    card.count = line(top, "meta", colors.railText)
    card.count:SetJustifyH("RIGHT")
    card.bar = Theme.progress(top, barHeight, colors.gold)
    card.text = line(top, "body", colors.text, true)
    card.foot = line(top, "meta", colors.successText)
    card.buttons = {}
    card:SetScript("OnEnter", function()
        Theme.setOutline(card.edges, colors.goldBright)
    end)
    card:SetScript("OnLeave", function()
        Card.mark(card)
    end)
    card:SetScript("OnClick", function()
        click(card)
    end)
    return card
end

--- The edge of the card: brighter when it is the chosen one.
function Card.mark(card, selected)
    if selected ~= nil then
        card.selected = selected
    end
    local edge = card.data and card.data.edge
    Theme.setOutline(card.edges, card.selected and colors.goldBright or edge or colors.divider)
end

local function button(card, index)
    local control = card.buttons[index]
    if not control then
        control = Theme.actionButton(card.top, "secondary", "", 80, function(own)
            if own.action then
                own.action()
            end
        end, buttonHeight)
        card.buttons[index] = control
    end
    return control
end

local function same(first, second)
    if first == second or not first or not second then
        return first == second
    end
    return first.file == second.file
        and first.dungeonKey == second.dungeonKey
        and first.map == second.map
        and first.zone == second.zone
end

-- A line of the card that stands `y` above the bottom; the height it takes.
local function place(region, text, width, y, fallback)
    region:SetShown(text ~= nil and text ~= "")
    if not text or text == "" then
        return 0
    end
    region:SetWidth(width)
    Theme.fitText(region, text, region.style, width)
    region:ClearAllPoints()
    region:SetPoint("BOTTOMLEFT", inset, y)
    return math.ceil(region:GetStringHeight() or fallback)
end

-- A detail made of parts gives up the last ones rather than be cut in a word.
local function whole(region, text, width)
    while text do
        Theme.fitText(region, text, region.style, width)
        local shorter = Theme.textWidth(region) > width and text:match("^(.+) · ")
        if not shorter then
            break
        end
        text = shorter
    end
    return text
end

--- data = { kind, tone, edge, title, info, count, fraction, text, foot, footTone,
--- subject, selected, buttons = { { caption, action } } }. `tone` is the color of
--- `kind`, `edge` the one of the border; `foot` is a small last line. The size is set
--- first.
function Card.set(card, data)
    card.data = data
    local width = math.max(40, (card:GetWidth() or 200) - 2 * inset)
    if not same(card.subject, data.subject) then
        card.subject = data.subject
        card.cover:set(data.subject)
    end
    local y, x = 12, inset
    for index = 1, math.max(#card.buttons, #(data.buttons or {})) do
        local entry = data.buttons and data.buttons[index]
        local control = entry and button(card, index) or card.buttons[index]
        control:SetShown(entry ~= nil)
        if entry then
            Theme.setText(control.label, entry[1])
            control.action = entry[2]
            control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 26)
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", x, 11)
            x = x + control:GetWidth() + 8
        end
    end
    if x > inset then
        y = 11 + buttonHeight + 7
    end
    card.foot:SetTextColor(unpack(data.footTone or colors.successText))
    local height = place(card.foot, data.foot, width, y, 14)
    y = y + (height > 0 and height + 6 or 0)
    height = place(card.text, data.text, width, y, 16)
    y = y + (height > 0 and height + 6 or 0)
    local measured = data.fraction ~= nil
    card.bar:SetShown(measured)
    card.count:SetShown(measured and data.count ~= nil)
    if measured then
        card.count:SetWidth(0)
        Theme.setText(card.count, data.count or "")
        local taken = data.count and math.min(width * 0.6, math.ceil(Theme.textWidth(card.count, 6)) + 2) or 0
        card.count:SetWidth(math.max(1, taken))
        card.count:ClearAllPoints()
        card.count:SetPoint("BOTTOMRIGHT", -inset, y)
        card.bar:ClearAllPoints()
        card.bar:SetPoint("BOTTOMLEFT", inset, y + 4)
        local room = math.max(20, width - taken - (taken > 0 and 12 or 0))
        card.bar:SetWidth(room)
        Theme.setProgress(card.bar, data.fraction, room, data.finished and colors.success or colors.gold)
        y = y + 19
    end
    height = place(card.info, whole(card.info, data.info, width), width, y, 14)
    y = y + (height > 0 and height + 3 or 0)
    y = y + place(card.title, data.title, width, y, 20) + 1
    card.kind:SetTextColor(unpack(data.tone or colors.successText))
    place(card.kind, data.kind, width, y, 14)
    Card.mark(card, data.selected == true)
end
