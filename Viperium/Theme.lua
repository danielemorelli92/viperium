local _, addon = ...
local Theme = {}
addon.Theme = Theme

local function hex(value, alpha)
    local r, g, b = value:match("^#?(%x%x)(%x%x)(%x%x)$")
    return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, alpha or 1 }
end
Theme.hex = hex

-- Design tokens of the owner-approved restyling mockup (restyling/
-- design-tokens.md). Emerald, gold and anthracite from SPECIFICATION S11.
Theme.colors = {
    backdrop = hex("#07090A"),
    window = hex("#141B18", 0.99), -- stone
    header = hex("#1B2A24"),
    rail = hex("#0A0F0D", 0.75),
    railHover = hex("#1E3029"),
    content = hex("#141B18"),
    surface = hex("#1B2A24", 0.85), -- panel surface rgba(27,42,36,.85)
    panelHeader = hex("#2B5642", 0.45),
    panelEdge = hex("#4E5E4C"),
    divider = hex("#2F3D34"),
    dividerStrong = hex("#3A4A3F"),
    stripe = { 1, 1, 1, 0.025 },
    frame = hex("#9C7F48"), -- window frame and strong borders
    frameOuter = hex("#C1A36A"),
    frameShadow = hex("#2A1F0E"),
    edge = hex("#9C7F48"),
    emerald = hex("#32694E"),
    selected = hex("#2B5642"),
    selectedEdge = hex("#C1A36A"),
    selectedText = hex("#FFF8E6"),
    hover = hex("#32694E", 0.35),
    text = hex("#F4EEDC"),
    secondary = hex("#C9D3C6"),
    railText = hex("#D6DDD3"),
    muted = hex("#B3BFB0"), -- never darker on a dark ground
    gold = hex("#C1A36A"),
    goldTitle = hex("#E6C98A"),
    goldBright = hex("#F7E3B5"),
    success = hex("#5FAF86"),
    successText = hex("#7FCB9E"),
    danger = hex("#C0533F"),
    dangerFill = hex("#4A1712"),
    badge = hex("#9E2B20"),
    info = hex("#6FA3BF"),
    infoFill = hex("#1C2E38"),
    shaman = hex("#5AA9FF"),
    mint = hex("#8FD9B2"),
    sky = hex("#A6CCE0"),
}
local colors = Theme.colors
local icons = {
    overview = 0,
    members = 1,
    announcements = 2,
    activities = 3,
    crafting = 4,
    upgrades = 5,
    recipeExchange = 6,
    calendar = 7,
    groups = 8,
    competitions = 9,
    tournaments = 10,
    notifications = 11,
    publicCopies = 12,
    diagnostics = 13,
    administration = 14,
    options = 15,
    close = 16,
    quest = 17,
    dungeon = 18,
    help = 19,
    left = 20,
    right = 21,
}

-- Sizes in UI units at scale 1, from the mockup (1120×720 window).
Theme.sizes = {
    window = { 1120, 720 },
    minimumWindow = { 724, 542 },
    maximumWindow = { 1440, 900 },
    frame = 4, -- outer gold line, dark line, 2px frame
    banner = 92,
    emblem = 66,
    rail = 206,
    railItem = 44,
    railGap = 6,
    railPadding = 12,
    padTop = 18,
    padX = 24,
    padBottom = 14,
    gap = 14,
    panelPadding = 12,
    panelHeader = 34,
    title = 26,
    tab = 38,
    row = 34,
    tableHeader = 30,
    button = 36,
    compactButton = 30,
    chip = 20,
    bannerButton = 40,
}
local sizes = Theme.sizes
-- Left edge of page content, and the top of a tabbed page body, measured
-- from the window corner. Views use them as fallbacks before layout.
sizes.contentLeft = sizes.frame + sizes.rail + sizes.padX
sizes.contentTop = sizes.frame + sizes.banner + sizes.padTop + sizes.title + sizes.gap + sizes.tab + sizes.gap

-- Titles use the native serif, body text the client standard font. The
-- mockup's web sizes are scaled down a step where Friz Quadrata runs wider.
Theme.fonts = {
    serif = "Fonts\\MORPHEUS.TTF",
    body = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
}
Theme.textStyles = {
    banner = { "serif", 30 },
    page = { "serif", 23 },
    panel = { "serif", 15 },
    rail = { "body", 16 },
    tab = { "body", 14 },
    body = { "body", 14 },
    button = { "body", 14 },
    meta = { "body", 12 },
    label = { "body", 11 },
    chip = { "body", 11 },
    badge = { "body", 11, "OUTLINE" },
}

function Theme.font(region, style)
    local spec = Theme.textStyles[style] or Theme.textStyles.body
    if region.SetFont then
        region:SetFont(Theme.fonts[spec[1]], spec[2], spec[3] or "")
    end
    return region
end

-- Font objects for buttons: a button applies its normal and disabled font
-- objects on state changes, which would undo a plain SetFont.
local fontObjects = {}
function Theme.fontObject(style)
    local create = _G.CreateFont
    if not create then
        return nil
    end
    local object = fontObjects[style]
    if not object then
        local spec = Theme.textStyles[style] or Theme.textStyles.body
        object = create("ViperiumFont" .. style:gsub("^%l", string.upper))
        object:SetFont(Theme.fonts[spec[1]], spec[2], spec[3] or "")
        fontObjects[style] = object
    end
    return object
end

-- Callers set the label color after SetEnabled, which reapplies the font.
function Theme.buttonFont(control, style)
    local object = Theme.fontObject(style)
    if object then
        control:SetNormalFontObject(object)
        control:SetDisabledFontObject(object)
    end
    Theme.font(control.label, style)
end

function Theme.text(parent, style, color, layer)
    local text = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
    Theme.font(text, style)
    text:SetJustifyH("LEFT")
    text:SetTextColor(unpack(color or colors.text))
    return text
end

-- Width of a font string with a fallback where the client cannot measure.
function Theme.textWidth(region, fallbackPerCharacter)
    local measure = region.GetUnboundedStringWidth or region.GetStringWidth
    local width = measure and measure(region)
    if type(width) == "number" and width > 0 then
        return width
    end
    local text = region.GetText and region:GetText() or ""
    return #text * (fallbackPerCharacter or 7)
end

function Theme.rectangle(parent, color, layer)
    local region = parent:CreateTexture(nil, layer or "BACKGROUND")
    region:SetColorTexture(unpack(color))
    return region
end

function Theme.gradient(texture, from, to, orientation)
    if CreateColor then
        texture:SetColorTexture(1, 1, 1, 1)
        texture:SetGradient(orientation or "VERTICAL", CreateColor(unpack(from)), CreateColor(unpack(to)))
    else
        texture:SetColorTexture(unpack(from))
    end
end

-- A one-unit line along one side of a frame.
function Theme.line(parent, side, color, thickness, layer, inset)
    local line = Theme.rectangle(parent, color, layer or "BORDER")
    inset = inset or 0
    if side == "TOP" or side == "BOTTOM" then
        line:SetPoint(side .. "LEFT", inset, side == "TOP" and -inset or inset)
        line:SetPoint(side .. "RIGHT", -inset, side == "TOP" and -inset or inset)
        line:SetHeight(thickness or 1)
    else
        line:SetPoint("TOP" .. side, side == "LEFT" and inset or -inset, -inset)
        line:SetPoint("BOTTOM" .. side, side == "LEFT" and inset or -inset, inset)
        line:SetWidth(thickness or 1)
    end
    return line
end

function Theme.divider(parent, strong)
    return Theme.line(parent, "BOTTOM", strong and colors.dividerStrong or colors.divider)
end

function Theme.outline(parent, color, thickness, inset, layer)
    local lines = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        lines[side] = Theme.line(parent, side, color, thickness, layer, inset)
    end
    return lines
end

function Theme.setOutline(lines, color)
    for _, line in pairs(lines) do
        line:SetColorTexture(unpack(color))
    end
end

function Theme.showOutline(lines, shown)
    for _, line in pairs(lines) do
        line:SetShown(shown)
    end
end

function Theme.plate(parent)
    local panel = CreateFrame("Frame", nil, parent)
    Theme.rectangle(panel, colors.surface):SetAllPoints()
    panel.edges = Theme.outline(panel, colors.panelEdge)
    return panel
end

-- A panel with a header strip and a gold bottom border, as in the mockup.
-- panel.body is inset by the panel padding below the header.
function Theme.panel(parent, title)
    local panel = Theme.plate(parent)
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(sizes.panelHeader)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    local caption = Theme.text(header, "panel", colors.goldTitle)
    caption:SetPoint("LEFT", sizes.panelPadding, 0)
    caption:SetText(title or "")
    local count = Theme.text(header, "body", colors.text)
    count:SetPoint("RIGHT", -sizes.panelPadding, 0)
    count:SetJustifyH("RIGHT")
    local body = CreateFrame("Frame", nil, panel)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", sizes.panelPadding - 1, -sizes.panelPadding)
    body:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, sizes.panelPadding)
    panel.header, panel.title, panel.count, panel.body = header, caption, count, body
    return panel
end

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
    chip.fill = Theme.rectangle(chip, colors.content)
    chip.fill:SetAllPoints()
    chip.edges = Theme.outline(chip, colors.gold)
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
    badge.edges = Theme.outline(badge, colors.goldTitle, 1, 0, "OVERLAY")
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

function Theme.icon(parent, name, size, color)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetTexture("Interface\\AddOns\\Viperium\\InterfaceIcons.tga")
    Theme.setIcon(icon, name, color)
    return icon
end

function Theme.setIcon(texture, name, color)
    local index = icons[name] or icons.activities
    local x, y = index % 8 * 32, math.floor(index / 8) * 32
    texture:SetTexCoord((x + 1) / 256, (x + 31) / 256, (y + 1) / 128, (y + 31) / 128)
    texture:SetVertexColor(unpack(color or colors.gold))
end

function Theme.label(parent, font, color)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    text:SetTextColor(unpack(color or Theme.colors.text))
    return text
end

function Theme.surface(parent, onClick)
    local control = CreateFrame("Button", nil, parent)
    local fill = Theme.rectangle(control, Theme.colors.surface)
    fill:SetAllPoints()
    local edge = Theme.rectangle(control, Theme.colors.divider, "BORDER")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(1)
    local lip = Theme.rectangle(control, { 0.78, 0.82, 0.60, 0.10 }, "BORDER")
    lip:SetPoint("TOPLEFT", 1, 0)
    lip:SetPoint("TOPRIGHT", -1, 0)
    lip:SetHeight(1)
    local hover = Theme.rectangle(control, Theme.colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    control:SetHighlightTexture(hover, "BLEND")
    control:SetScript("OnClick", onClick)
    control.fill, control.edge, control.lip, control.hover = fill, edge, lip, hover
    return control
end

function Theme.button(parent, label, width, height, onClick, centered)
    local control = Theme.surface(parent, onClick)
    control:SetSize(width, height)
    local text = Theme.label(control, "GameFontHighlight")
    local inset = centered and 5 or 10
    text:SetPoint("TOPLEFT", inset, 0)
    text:SetPoint("BOTTOMRIGHT", -inset, 0)
    if centered then
        text:SetJustifyH("CENTER")
    end
    text:SetWordWrap(false)
    control:SetFontString(text)
    control:SetNormalFontObject("GameFontHighlight")
    control:SetDisabledFontObject("GameFontDisable")
    control:SetText(label)
    control.label = text
    return control
end

-- Button kinds: primary (gold gradient, dark bold text), secondary (dark
-- green with a gold border) and red.
Theme.buttonStyles = {
    primary = { fill = hex("#C59A55"), top = hex("#F1D9A0"), edge = hex("#2A1F0E"), text = hex("#1A140A") },
    secondary = { fill = hex("#1B2A24"), edge = hex("#9C7F48"), text = hex("#F4EEDC") },
    red = { fill = hex("#7E2219"), edge = hex("#C0533F"), text = hex("#FFFFFF") },
}

function Theme.styleButton(control, kind, keepFont)
    local style = Theme.buttonStyles[kind] or Theme.buttonStyles.secondary
    if style.top then
        Theme.gradient(control.fill, style.fill, style.top)
    else
        control.fill:SetColorTexture(unpack(style.fill))
    end
    if control.edges then
        Theme.setOutline(control.edges, style.edge)
    else
        control.edges = Theme.outline(control, style.edge)
    end
    control.edge:Hide()
    control.lip:SetShown(style.top ~= nil)
    if not keepFont then
        Theme.buttonFont(control, "button")
    end
    control.label:SetTextColor(unpack(style.text))
    control.kind = kind
    return control
end

-- A token button: 36 high by default, compact buttons pass 28 to 32.
function Theme.actionButton(parent, kind, caption, width, onClick, height)
    local control = Theme.button(parent, caption, width, height or sizes.button, onClick, true)
    return Theme.styleButton(control, kind)
end

function Theme.primaryButton(parent, caption, width, onClick)
    local control = Theme.button(parent, caption, width, 34, onClick, true)
    Theme.styleButton(control, "primary", true)
    control:SetNormalFontObject("GameFontBlack")
    return control
end

-- Tabs: the active one has the selection fill, a gold border on three
-- sides and the gold underline; the others are bare text. Page tabs in the
-- shell are 38 high and sit on a 2px frame-gold strip line.
function Theme.tab(parent, caption, width, onClick, height)
    local control = Theme.button(parent, caption, width, height or 27, onClick, true)
    control.edge:Hide()
    control.lip:Hide()
    control.borders = {
        Theme.line(control, "TOP", colors.selectedEdge),
        Theme.line(control, "LEFT", colors.selectedEdge),
        Theme.line(control, "RIGHT", colors.selectedEdge),
    }
    local line = Theme.rectangle(control, colors.frame, "ARTWORK")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(2)
    control.underline = line
    Theme.selectTab(control, false)
    return control
end

function Theme.selectTab(control, selected)
    control.fill:SetColorTexture(unpack(selected and colors.selected or { 0, 0, 0, 0 }))
    control.label:SetTextColor(unpack(selected and colors.selectedText or colors.secondary))
    control.underline:SetShown(selected)
    for _, border in ipairs(control.borders) do
        border:SetShown(selected)
    end
end

-- Table rows: 34 high with a divider, faint striping and the selection
-- colors; the header row is 30 high on the panel header tint.
function Theme.tableHeader(parent)
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(sizes.tableHeader)
    Theme.rectangle(header, colors.panelHeader):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame)
    return header
end

function Theme.tableRow(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row:SetHeight(sizes.row)
    row.lip:Hide()
    row.edge:SetColorTexture(unpack(colors.divider))
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.selection = Theme.outline(row, colors.selectedEdge, 1, 0, "ARTWORK")
    Theme.showOutline(row.selection, false)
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
    Theme.showOutline(row.selection, selected)
end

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

function Theme.qualityColor(quality)
    return Theme.qualityColors[quality] or colors.text
end

-- A framed icon well (dark fill, one-unit border). setItemSlot shows an item
-- icon from GetItemIcon with the real item tooltip and a quality border.
function Theme.slot(parent, size)
    local slot = CreateFrame("Button", nil, parent)
    slot:SetSize(size, size)
    Theme.rectangle(slot, hex("#0E1411")):SetAllPoints()
    slot.edges = Theme.outline(slot, hex("#9FAD9C", 0.55))
    return slot
end

function Theme.itemSlot(parent, size)
    local slot = Theme.slot(parent, size)
    addon.Widgets.itemIcon(slot, size - 2, 1)
    return slot
end

function Theme.setItemSlot(slot, id, link)
    addon.Widgets.setItem(slot, id, link)
    local quality = slot.itemLink and Theme.itemQuality(id)
    local color = Theme.qualityColor(quality)
    Theme.setOutline(slot.edges, { color[1], color[2], color[3], 0.55 })
    return color
end

-- A clickable chip with the same fields as Theme.chip, for filter toggles.
function Theme.chipButton(parent, style, text, onClick)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(sizes.chip + 4)
    chip.fill = Theme.rectangle(chip, colors.content)
    chip.fill:SetAllPoints()
    chip.edges = Theme.outline(chip, colors.gold)
    chip.label = Theme.text(chip, "chip")
    chip.label:SetPoint("CENTER")
    chip.label:SetWordWrap(false)
    chip:SetFontString(chip.label)
    local hover = Theme.rectangle(chip, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    chip:SetHighlightTexture(hover, "BLEND")
    chip:SetScript("OnClick", onClick)
    Theme.setChip(chip, style, text or "")
    chip:SetText(text or "")
    return chip
end

-- A segmented control: adjacent buttons in a gold frame, the current one on
-- the selection fill. items are { key, caption } pairs; captions can change.
function Theme.segmented(parent, height, onSelect)
    local group = CreateFrame("Frame", nil, parent)
    group:SetHeight(height or 34)
    group.edges = Theme.outline(group, colors.frame, 1, 0, "OVERLAY")
    group.buttons, group.order = {}, {}
    function group.set(_, items)
        local x = 1
        for _, control in pairs(group.buttons) do
            control:Hide()
        end
        group.order = {}
        for index, item in ipairs(items) do
            local key, caption = item[1], item[2]
            local control = group.buttons[key]
            if not control then
                control = Theme.button(group, caption, 60, group:GetHeight() - 2, function()
                    onSelect(key)
                end, true)
                control.edge:Hide()
                control.lip:Hide()
                Theme.buttonFont(control, "body")
                control.separator = Theme.line(control, "RIGHT", hex("#6B5A36"))
                group.buttons[key] = control
            end
            Theme.setText(control.label, caption)
            control:SetText(caption)
            control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 26)
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", x, -1)
            control.separator:SetShown(index < #items)
            control:Show()
            x = x + control:GetWidth()
            group.order[index] = key
        end
        group:SetWidth(x + 1)
        group:select(group.current)
    end
    function group.select(_, key)
        group.current = key
        for name, control in pairs(group.buttons) do
            local selected = name == key
            control.selected = selected
            control.fill:SetColorTexture(unpack(selected and colors.selected or { 0, 0, 0, 0 }))
            control.label:SetTextColor(unpack(selected and colors.selectedText or colors.secondary))
        end
    end
    return group
end

-- A bare text button in title gold, for breadcrumbs and "open" links.
function Theme.link(parent, caption, onClick)
    local control = Theme.button(parent, caption, 80, 24, onClick)
    control.fill:SetColorTexture(0, 0, 0, 0)
    control.edge:Hide()
    control.lip:Hide()
    control.hover:SetColorTexture(0, 0, 0, 0)
    control.label:ClearAllPoints()
    control.label:SetPoint("LEFT")
    Theme.buttonFont(control, "body")
    control.label:SetTextColor(unpack(colors.goldTitle))
    control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 4)
    return control
end

function Theme.setLink(control, caption)
    control:SetText(caption)
    Theme.setText(control.label, caption)
    control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 4)
end

-- A flat dark text field with an optional placeholder.
function Theme.input(parent, width, placeholder, limit)
    local field = CreateFrame("EditBox", nil, parent)
    field:SetSize(width or 120, 34)
    field:SetAutoFocus(false)
    field:SetMaxLetters(limit or 80)
    field:SetFontObject(Theme.fontObject("body") or "GameFontHighlight")
    if field.SetTextInsets then
        field:SetTextInsets(10, 8, 0, 0)
    end
    Theme.rectangle(field, colors.content):SetAllPoints()
    field.edges = Theme.outline(field, hex("#6B5A36"))
    field.placeholder = Theme.text(field, "body", hex("#7F8A80"))
    field.placeholder:SetPoint("LEFT", 10, 0)
    field.placeholder:SetText(placeholder or "")
    field:HookScript("OnTextChanged", function(box)
        field.placeholder:SetShown((box:GetText() or "") == "")
    end)
    field:SetScript("OnEscapePressed", field.ClearFocus)
    field:SetScript("OnEnterPressed", field.ClearFocus)
    return field
end

-- A thin progress bar: dark track, colored fill sized by the caller's width.
function Theme.progress(parent, height, color)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(height or 6)
    Theme.rectangle(bar, hex("#0E1411")):SetAllPoints()
    Theme.outline(bar, colors.dividerStrong)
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

-- A member token: dark square with a class-colored border and initial, and
-- an optional presence dot.
function Theme.avatar(parent, size)
    local avatar = CreateFrame("Frame", nil, parent)
    avatar:SetSize(size, size)
    Theme.rectangle(avatar, colors.content):SetAllPoints()
    avatar.edges = Theme.outline(avatar, colors.gold, 2)
    avatar.initial = Theme.text(avatar, "panel")
    avatar.initial:SetPoint("CENTER", 0, 0)
    avatar.dot = Theme.rectangle(avatar, colors.successText, "OVERLAY")
    avatar.dot:SetSize(8, 8)
    avatar.dot:SetPoint("BOTTOMRIGHT", 2, -2)
    return avatar
end

function Theme.setAvatar(avatar, name, color, presence)
    color = color or colors.gold
    Theme.setOutline(avatar.edges, color)
    avatar.initial:SetTextColor(unpack(color))
    Theme.setText(avatar.initial, (name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
    avatar.dot:SetShown(presence ~= nil)
    if presence ~= nil then
        avatar.dot:SetColorTexture(unpack(presence and colors.successText or hex("#5B665F")))
    end
end

function Theme.iconButton(parent, name, caption, size, onClick)
    local control = Theme.button(parent, "", size, size, onClick, true)
    control.tooltip = caption
    control.icon = Theme.icon(control, name, size - 7)
    control.icon:SetPoint("CENTER")
    control:SetScript("OnEnter", function(button)
        if GameTooltip then
            GameTooltip:SetOwner(button, "ANCHOR_TOP")
            GameTooltip:SetText(button.tooltip)
            GameTooltip:Show()
        end
    end)
    control:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    return control
end

function Theme.setText(region, text)
    if region:GetText() ~= text then
        region:SetText(text)
    end
end
