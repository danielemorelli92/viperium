local _, addon = ...
-- The small pieces of a page: chips, counts, table rows, item icons, progress
-- bars and the tokens of the members.
local Theme = addon.Theme
local hex, colors, sizes = Theme.hex, Theme.colors, Theme.sizes

-- Chips and counts ---------------------------------------------------------

-- Chips: dark fill, solid border, light text.
Theme.chipStyles = {
    gold = { hex("#3A3018"), hex("#C1A36A"), hex("#F1DDA8") },
    green = { hex("#1F3D2F"), hex("#5FAF86"), hex("#BDF0D4") },
    red = { hex("#4A1712"), hex("#C0533F"), hex("#FFD2C8") },
    grey = { hex("#242B28"), hex("#5B665F"), hex("#D0D6CF") },
    sky = { hex("#1C2E38"), hex("#6FA3BF"), hex("#CFE8F5") },
}

function Theme.setChip(chip, style, text)
    local palette = Theme.chipStyles[style] or Theme.chipStyles.grey
    chip.fill:SetColorTexture(unpack(palette[1]))
    Theme.setOutline(chip.edges, palette[2])
    chip.label:SetTextColor(unpack(palette[3]))
    if text then
        Theme.setText(chip.label, text)
    end
    chip:SetWidth(math.ceil(Theme.textWidth(chip.label, 6)) + 16)
    chip.style = style
end

function Theme.chip(parent, style, text)
    local chip = CreateFrame("Frame", nil, parent)
    chip:SetHeight(sizes.chip)
    chip.fill, chip.edges = Theme.roundBox(chip, colors.content, colors.gold, sizes.chip)
    chip.label = Theme.text(chip, "chip")
    chip.label:SetPoint("CENTER")
    chip.label:SetWordWrap(false)
    Theme.setChip(chip, style, text or "")
    return chip
end

-- A small count on a notification or rail item.
function Theme.badge(parent, color)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(20, 20)
    badge.fill = Theme.rectangle(badge, color or colors.badge, "ARTWORK")
    badge.fill:SetAllPoints()
    Theme.roundFill(badge.fill)
    badge.edges = Theme.roundLine(badge, colors.goldTitle, nil, "OVERLAY")
    badge.label = Theme.text(badge, "badge", { 1, 1, 1, 1 })
    badge.label:SetPoint("CENTER", 0, 0)
    badge:Hide()
    return badge
end

function Theme.setBadge(badge, count)
    local visible = type(count) == "number" and count > 0
    badge:SetShown(visible)
    if visible then
        Theme.setText(badge.label, count > 9 and "9+" or tostring(count))
        badge:SetWidth(count > 9 and 26 or 20)
    end
end

--- A gold count pill, as on the rail items.
function Theme.countBadge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(22, 22)
    -- A pill: two round ends and the band between them.
    badge.fill = Theme.rectangle(badge, colors.gold, "ARTWORK")
    badge.fill:SetPoint("TOPLEFT", 11, 0)
    badge.fill:SetPoint("BOTTOMRIGHT", -11, 0)
    badge.left = Theme.icon(badge, "dot", 22, colors.gold)
    badge.left:SetPoint("LEFT")
    badge.right = Theme.icon(badge, "dot", 22, colors.gold)
    badge.right:SetPoint("RIGHT")
    badge.label = Theme.text(badge, "badge", hex("#141B18"))
    Theme.font(badge.label, "chip")
    badge.label:SetPoint("CENTER", 0, 0)
    badge:Hide()
    return badge
end

function Theme.setCountBadge(badge, count)
    local visible = type(count) == "number" and count > 0
    badge:SetShown(visible)
    if visible then
        Theme.setText(badge.label, count > 99 and "99+" or tostring(count))
        badge:SetWidth(math.max(22, math.ceil(Theme.textWidth(badge.label, 7)) + 12))
    end
end

-- Tables -------------------------------------------------------------------

-- Table rows: 34 high with a divider, faint striping and the selection
-- colors; the header row is 30 high on the panel header tint.
function Theme.tableHeader(parent)
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(sizes.tableHeader)
    Theme.line(header, "BOTTOM", colors.divider)
    return header
end

-- A column caption that sorts its list: the first click sorts by the column,
-- the next one reverses; the sorted column shows an arrow and a brighter
-- caption. Theme.setSortCaption marks the state ("asc", "desc" or nil).
-- A "RIGHT" column keeps its caption on the right edge, the arrow before it.
function Theme.sortCaption(header, caption, onClick, justify)
    local control = CreateFrame("Button", nil, header)
    control:SetHeight(sizes.tableHeader)
    local label = Theme.text(control, "label", colors.muted)
    label:SetWordWrap(false)
    control:SetFontString(label)
    control:SetText(caption)
    local arrow = Theme.icon(control, "down", 10, colors.gold)
    label:ClearAllPoints()
    if justify == "RIGHT" then
        label:SetPoint("RIGHT")
        arrow:SetPoint("RIGHT", label, "LEFT", -4, 0)
    else
        label:SetPoint("LEFT")
        arrow:SetPoint("LEFT", label, "RIGHT", 4, 0)
    end
    arrow:Hide()
    control.label, control.arrow = label, arrow
    control:SetScript("OnClick", onClick)
    control:SetScript("OnEnter", function()
        label:SetTextColor(unpack(colors.text))
    end)
    control:SetScript("OnLeave", function()
        label:SetTextColor(unpack(control.sorted and colors.goldTitle or colors.muted))
    end)
    control:SetWidth(math.ceil(Theme.textWidth(label, 0)) + 16)
    return control
end

function Theme.setSortCaption(control, state)
    control.sorted = state ~= nil
    control.label:SetTextColor(unpack(state and colors.goldTitle or colors.muted))
    control.arrow:SetShown(state ~= nil)
    if state then
        -- Ascending shows the "down" glyph turned upside down.
        Theme.setIcon(control.arrow, "down", colors.gold, state == "asc")
    end
end

function Theme.tableRow(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row:SetHeight(sizes.row)
    row.lip:Hide()
    row.edge:SetColorTexture(unpack(colors.divider))
    -- The shape first: a color given before it would be lost.
    Theme.shape(row.fill, "straight")
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.mark = Theme.rectangle(row, colors.selectedEdge, "ARTWORK")
    row.mark:SetPoint("TOPLEFT")
    row.mark:SetPoint("BOTTOMLEFT")
    row.mark:SetWidth(2)
    row.mark:Hide()
    Theme.shape(row.hover, "right")
    return row
end

function Theme.stripeRow(row, index)
    row.striped = index % 2 == 0
    if not row.selected then
        row.fill:SetColorTexture(unpack(row.striped and colors.stripe or { 0, 0, 0, 0 }))
    end
end

function Theme.selectRow(row, selected)
    row.selected = selected
    row.fill:SetColorTexture(
        unpack(selected and colors.selected or row.striped and colors.stripe or { 0, 0, 0, 0 })
    )
    -- Straight where the mark is, rounded on the right, without the line that
    -- would stick out under the corner.
    Theme.shape(row.fill, selected and "right" or "straight")
    row.edge:SetShown(not selected)
    row.mark:SetShown(selected)
end

-- Items --------------------------------------------------------------------

-- Standard item quality and class colors; rare items and the Shaman use the
-- legible blue of the mockup instead of #0070DD.
Theme.qualityColors = {
    [0] = hex("#9D9D9D"),
    [1] = hex("#F4EEDC"),
    [2] = hex("#1EFF00"),
    [3] = hex("#5AA9FF"),
    [4] = hex("#A335EE"),
    [5] = hex("#FF8000"),
    [6] = hex("#E6CC80"),
    [7] = hex("#00CCFF"),
}

function Theme.qualityColor(quality)
    return Theme.qualityColors[quality] or colors.text
end

-- Quality of a cached item, or nil while the client has not loaded it.
function Theme.itemQuality(id)
    local items = _G.C_Item
    local read = items and items.GetItemQualityByID
    local ok, quality = false, nil
    if type(read) == "function" then
        ok, quality = pcall(read, id)
    end
    if not ok or type(quality) ~= "number" then
        local info = items and items.GetItemInfo or _G.GetItemInfo
        if type(info) == "function" then
            ok, quality = pcall(function()
                return select(3, info(id))
            end)
        end
    end
    return ok and type(quality) == "number" and quality or nil
end

-- A framed icon well (dark fill, one-unit border). setItemSlot shows an item
-- icon from GetItemIcon with the real item tooltip and a quality border.
function Theme.slot(parent, size)
    local slot = CreateFrame("Button", nil, parent)
    slot:SetSize(size, size)
    -- The line goes over the picture and hides its straight corners.
    slot.edges = select(2, Theme.roundBox(slot, hex("#0E1411"), hex("#9FAD9C", 0.55), size, "OVERLAY"))
    return slot
end

function Theme.itemSlot(parent, size)
    local slot = Theme.slot(parent, size)
    local inset = Theme.pictureInset(size)
    addon.Widgets.itemIcon(slot, size - 2 * inset, inset)
    return slot
end

function Theme.setItemSlot(slot, id, link)
    addon.Widgets.setItem(slot, id, link)
    local quality = slot.itemLink and Theme.itemQuality(id)
    local color = Theme.qualityColor(quality)
    Theme.setOutline(slot.edges, { color[1], color[2], color[3], 0.55 })
    return color
end

--- The green arrow of a piece better than the worn one, in the corner of its
--- picture. It takes no click. Created outside the client's windows, like all that
--- goes in them, by who calls it.
function Theme.betterMark(parent, size)
    local mark = CreateFrame("Frame", nil, parent)
    mark:SetSize(size, size)
    -- The dark edge keeps it apart from any picture.
    local under = Theme.icon(mark, "better", size, hex("#08130D"))
    under:SetPoint("CENTER")
    under:SetDrawLayer("ARTWORK", 0)
    mark.icon = Theme.icon(mark, "better", size - 4, colors.successText)
    mark.icon:SetPoint("CENTER")
    mark.icon:SetDrawLayer("ARTWORK", 1)
    return mark
end

-- Members ------------------------------------------------------------------

Theme.classColors = {
    [1] = hex("#C69B6D"),
    [2] = hex("#F48CBA"),
    [3] = hex("#AAD372"),
    [4] = hex("#FFF468"),
    [5] = hex("#FFFFFF"),
    [6] = hex("#C41E3A"),
    [7] = hex("#5AA9FF"),
    [8] = hex("#3FC7EB"),
    [9] = hex("#8788EE"),
    [10] = hex("#00FF98"),
    [11] = hex("#FF7C0A"),
}

function Theme.classColor(classID)
    return Theme.classColors[classID] or colors.text
end

-- Combat role tag colors from the members board.
Theme.roleColors = { TANK = hex("#6FA3BF"), HEALER = hex("#7FCB9E"), DAMAGER = hex("#E08A6A") }
-- The groups and the calendar name a role with a letter.
for letter, role in pairs({ T = "TANK", H = "HEALER", D = "DAMAGER" }) do
    Theme.roleColors[letter] = Theme.roleColors[role]
end

-- A round member token as in the mockup: dark disc in a class-colored ring,
-- the initial in the class color and a presence dot at the lower right.
function Theme.roundAvatar(parent, size)
    local avatar = CreateFrame("Frame", nil, parent)
    avatar:SetSize(size, size)
    avatar.ring = Theme.disc(avatar, size, colors.gold, "BORDER", 0)
    avatar.ring:SetPoint("CENTER")
    avatar.fill = Theme.disc(avatar, size - 4, colors.content, "BORDER", 1)
    avatar.fill:SetPoint("CENTER")
    avatar.initial = Theme.text(avatar, "body")
    avatar.initial:SetPoint("CENTER", 0, 0)
    avatar.dotEdge = Theme.disc(avatar, 12, colors.content, "OVERLAY", 0)
    avatar.dotEdge:SetPoint("CENTER", avatar, "BOTTOMRIGHT", -3, 3)
    avatar.dot = Theme.disc(avatar, 8, colors.successText, "OVERLAY", 1)
    avatar.dot:SetPoint("CENTER", avatar.dotEdge)
    return avatar
end

-- presence: true online, false offline, nil hides the dot.
function Theme.setRoundAvatar(avatar, name, color, presence)
    color = color or colors.gold
    avatar.ring:SetVertexColor(unpack(color))
    avatar.initial:SetTextColor(unpack(color))
    Theme.setText(avatar.initial, (name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
    avatar.dot:SetShown(presence ~= nil)
    avatar.dotEdge:SetShown(presence ~= nil)
    if presence ~= nil then
        avatar.dot:SetVertexColor(unpack(presence and hex("#5FCB8E") or hex("#5B665F")))
    end
end

-- Figures ------------------------------------------------------------------

-- A thin progress bar: dark track, colored fill sized by the caller's width.
function Theme.progress(parent, height, color)
    local bar = CreateFrame("Frame", nil, parent)
    height = height or 6
    bar:SetHeight(height)
    if height < 6 then
        -- Too low for two corners.
        Theme.rectangle(bar, hex("#0E1411")):SetAllPoints()
        Theme.outline(bar, colors.dividerStrong)
    else
        -- The line goes over the fill and hides its straight corners.
        Theme.roundBox(bar, hex("#0E1411"), colors.dividerStrong, height, "OVERLAY")
    end
    bar.fill = Theme.rectangle(bar, color or colors.gold, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    return bar
end

function Theme.setProgress(bar, fraction, width, color)
    fraction = math.max(0, math.min(1, fraction or 0))
    bar.fill:SetWidth(math.max(1, ((width or 100) - 2) * fraction))
    bar.fill:SetShown(fraction > 0)
    if color then
        bar.fill:SetColorTexture(unpack(color))
    end
end

-- A figure tile: an uppercase caption, a large value and one meta line.
function Theme.stat(parent, caption)
    local tile = Theme.plate(parent)
    tile:SetHeight(76)
    tile.caption = Theme.text(tile, "label", colors.muted)
    tile.caption:SetPoint("TOPLEFT", 12, -10)
    tile.caption:SetText(caption or "")
    tile.value = Theme.text(tile, "panel", colors.goldBright)
    Theme.font(tile.value, "page")
    tile.value:SetPoint("TOPLEFT", 12, -26)
    tile.value:SetPoint("RIGHT", -10, 0)
    tile.value:SetWordWrap(false)
    tile.meta = Theme.text(tile, "meta", colors.secondary)
    tile.meta:SetPoint("TOPLEFT", 12, -54)
    tile.meta:SetPoint("RIGHT", -10, 0)
    tile.meta:SetWordWrap(false)
    return tile
end

-- A small colored square, as the calendar legend and role seats use.
function Theme.swatch(parent, color, size, hollow)
    local swatch = CreateFrame("Frame", nil, parent)
    swatch:SetSize(size or 10, size or 10)
    swatch.fill = Theme.rectangle(swatch, color, "ARTWORK")
    swatch.fill:SetAllPoints()
    swatch.edges = Theme.outline(swatch, color, 1, 0, "OVERLAY")
    swatch.fill:SetShown(not hollow)
    return swatch
end

function Theme.setSwatch(swatch, color, hollow)
    swatch.fill:SetColorTexture(unpack(color))
    Theme.setOutline(swatch.edges, color)
    swatch.fill:SetShown(not hollow)
end
