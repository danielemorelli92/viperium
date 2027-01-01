local _, addon = ...
-- "Alla tua portata": what Panoramica proposes to get (HomeFinds), a card for
-- each with the item, what it gives and where it comes from.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Dashboard = addon.Dashboard

local cardHeight, cardGap, iconSize, textLeft = 76, 12, 42, 66

local line = Theme.textLine

function Dashboard:findCard(index)
    local card = self.finds[index]
    if card then
        return card
    end
    card = Theme.surface(self.content, function(control)
        local find = control.find
        self.open(find.page, nil, find.target)
    end)
    card:SetHeight(cardHeight)
    Theme.roundSurface(card)
    card.icon = CreateFrame("Button", nil, card)
    card.icon:SetSize(iconSize, iconSize)
    card.icon:SetPoint("LEFT", 12, 0)
    Widgets.itemIcon(card.icon, iconSize, 0)
    Theme.pictureEdge(card.icon, card.icon.itemIcon, colors.frame, iconSize)
    Widgets.setItemClick(card.icon)
    card.effort = line(card, "meta", colors.muted)
    card.effort:SetPoint("TOPRIGHT", -10, -12)
    card.name = line(card, "body", colors.text)
    card.name:SetPoint("TOPLEFT", textLeft, -10)
    card.gain = line(card, "meta", colors.successText)
    card.gain:SetPoint("TOPLEFT", textLeft, -31)
    card.source = line(card, "meta", colors.secondary)
    card.source:SetPoint("TOPLEFT", textLeft, -50)
    self.finds[index] = card
    return card
end

local function writeCard(card, find, width)
    card.find = find
    Widgets.setItem(card.icon, find.id, find.link)
    local room = width - textLeft - 10
    Theme.setText(card.effort, L.equipmentEffortShort[find.effort] or "")
    local effort = math.ceil(Theme.textWidth(card.effort, 6)) + 10
    card.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(find.link or find.id)) or colors.text))
    local parts = { find.detail }
    parts[2] = addon.ComparisonPresentation.percent(find.percent) or find.gain
    for region, text in pairs({
        [card.name] = find.name,
        [card.gain] = table.concat(parts, " · "),
        [card.source] = find.source or "",
    }) do
        -- The last line has nothing beside it: it goes nearer to the edge.
        local space =
            math.max(1, region == card.name and room - effort or region == card.source and room + 6 or room)
        region:SetWidth(space)
        Theme.fitText(region, text, region == card.name and "body" or "meta", space)
    end
end

--- Draws them from `top`: one row, two while the guild has nothing going on.
--- Returns where the rest of the page begins and the items shown.
function Dashboard:drawFinds(width, top, snapshot, quiet)
    self.finds = self.finds or {}
    local columns = width >= 800 and 3 or 2
    local rows = addon.HomeFinds.current(self.core, snapshot, columns * (quiet and 2 or 1))
    local cardWidth, shown = math.floor((width - (columns - 1) * cardGap) / columns), {}
    self.findsHead:SetShown(#rows > 0)
    if #rows > 0 then
        top = Dashboard.placeHead(self.findsHead, top + 4)
    end
    for index = 1, math.max(#rows, #self.finds) do
        local find, card = rows[index], self:findCard(index)
        card:SetShown(find ~= nil)
        if find then
            shown[find.id] = true
            card:SetWidth(cardWidth)
            card:ClearAllPoints()
            card:SetPoint(
                "TOPLEFT",
                (index - 1) % columns * (cardWidth + cardGap),
                -top - math.floor((index - 1) / columns) * (cardHeight + cardGap)
            )
            writeCard(card, find, cardWidth)
        end
    end
    return top + math.ceil(#rows / columns) * (cardHeight + cardGap), shown
end
