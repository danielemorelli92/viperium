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
    railSolid = hex("#0A0F0D"),
    barLine = hex("#6D5A35"),
    flyout = hex("#0D1311"),
    tabSelected = hex("#2B5642", 0.55),
    -- Hover tints draw in the HIGHLIGHT layer, above text: keep them translucent.
    railHover = hex("#32694E", 0.30),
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
    dangerText = hex("#F0A08F"),
    badge = hex("#9E2B20"),
    info = hex("#6FA3BF"),
    infoFill = hex("#1C2E38"),
    shaman = hex("#5AA9FF"),
    mint = hex("#8FD9B2"),
    sky = hex("#A6CCE0"),
}
local colors = Theme.colors
-- The cells of InterfaceIcons.tga: white signs, tinted by each use.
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
    treasury = 22,
    down = 23,
    diamond = 24,
    crest = 25,
    check = 26,
    search = 27,
    dot = 28,
    ring = 29,
    guild = 30,
    discoveries = 31,
    classGuide = 32,
}
-- The cells of SectionIcons.tga: the same subjects painted in gold and emerald.
-- Both files come from scripts/generate_interface_icons.py.
local painted = {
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
    guild = 20,
    discoveries = 21,
    treasury = 22,
    classGuide = 23,
    search = 24,
}
-- Below this size the painted details blur and the plain sign reads better.
local paintedSize = 18
-- How bright a painted icon is for the gold asked: resting or in evidence.
local paintedLight = { [colors.gold] = 0.9, [colors.goldTitle] = 1, [colors.goldBright] = 1 }

--- A window or card that the game must not see through: clicks and the
--- mouse wheel over any part of it, its empty stone included, stay with
--- Viperium instead of reaching the action bars or the camera below. Only
--- for opaque frames; transparent overlays stay click-through.
function Theme.solid(frame)
    frame:EnableMouse(true)
    if frame.EnableMouseWheel then
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function() end)
    end
    return frame
end

-- Sizes in UI units at scale 1, from the mockup (1120×720 window).
Theme.sizes = {
    window = { 1120, 720 },
    minimumWindow = { 724, 542 },
    maximumWindow = { 1440, 900 },
    frame = 4, -- outer gold line, dark line, 2px frame
    bar = 44, -- the one line on top: section, tabs and window buttons
    rail = 206, -- the menu with names
    railCollapsed = 60, -- the menu with signs only
    padTop = 16,
    padX = 24,
    padBottom = 14,
    gap = 14,
    panelPadding = 4,
    dialogPadding = 12,
    panelHeader = 34,
    partHeader = 30, -- a part of a page has a title and no box
    partGap = 8,
    row = 34,
    tableHeader = 30,
    button = 36,
    compactButton = 30,
    chip = 20,
}
local sizes = Theme.sizes
-- Left edge of page content, and the top of a page body, measured
-- from the window corner. Views use them as fallbacks before layout.
sizes.contentLeft = sizes.frame + sizes.railCollapsed + sizes.padX
sizes.contentTop = sizes.frame + sizes.bar + sizes.padTop

-- One font everywhere, the client standard one: the ornate font of the client
-- (Morpheus) was hard to read in the titles. Titles stand out by size and color.
Theme.fonts = {
    body = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
}
Theme.textStyles = {
    banner = { "body", 27 },
    bar = { "body", 18 },
    page = { "body", 21 },
    panel = { "body", 15 },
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

-- Sizes a line in whole screen pixels, never under one, so thin edges do not
-- vanish when the UI scale puts them between pixels. The size is worked out
-- for the scale at that moment, so every line is remembered and sized again
-- by Theme.refreshLines when the UI scale or the window changes; pixel-grid
-- snapping is off on lines, because it rounds a line that sits between
-- pixels down to nothing (the bottom edge of buttons went missing in game).
local pixelLines = setmetatable({}, { __mode = "k" })

function Theme.pixelSize(region, method, size)
    local util = PixelUtil
    if region.SetSnapToPixelGrid then
        region:SetSnapToPixelGrid(false)
    end
    if region.SetTexelSnappingBias then
        region:SetTexelSnappingBias(0)
    end
    local entry = { method, size }
    pixelLines[region] = entry
    if util and util[method] and region.GetEffectiveScale then
        entry.scale = region:GetEffectiveScale()
        util[method](region, size, 1)
    else
        region[method](region, size)
    end
end

-- Thousands of lines after a few pages: only those whose scale is not the one
-- they were sized for, or all of them when the screen itself has changed.
local screenHeight
function Theme.refreshLines()
    local util = PixelUtil
    if not util then
        return
    end
    local height = _G.GetPhysicalScreenSize and select(2, _G.GetPhysicalScreenSize())
    local all = height ~= screenHeight
    screenHeight = height
    for region, entry in pairs(pixelLines) do
        if util[entry[1]] and region.GetEffectiveScale then
            local scale = region:GetEffectiveScale()
            if all or entry.scale ~= scale then
                entry.scale = scale
                util[entry[1]](region, entry[2], 1)
            end
        end
    end
end

-- A one-unit line along one side of a frame.
function Theme.line(parent, side, color, thickness, layer, inset)
    local line = Theme.rectangle(parent, color, layer or "BORDER")
    inset = inset or 0
    if side == "TOP" or side == "BOTTOM" then
        line:SetPoint(side .. "LEFT", inset, side == "TOP" and -inset or inset)
        line:SetPoint(side .. "RIGHT", -inset, side == "TOP" and -inset or inset)
        Theme.pixelSize(line, "SetHeight", thickness or 1)
    else
        line:SetPoint("TOP" .. side, side == "LEFT" and inset or -inset, -inset)
        line:SetPoint("BOTTOM" .. side, side == "LEFT" and inset or -inset, inset)
        Theme.pixelSize(line, "SetWidth", thickness or 1)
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

--- A place on the page without a look of its own: a table or a list stands
--- on the page, not in a box.
function Theme.area(parent)
    return CreateFrame("Frame", nil, parent)
end

function Theme.plate(parent)
    local panel = CreateFrame("Frame", nil, parent)
    Theme.rectangle(panel, colors.surface):SetAllPoints()
    panel.edges = Theme.outline(panel, { 0, 0, 0, 0 })
    return panel
end

--- A window over the page: a box with a header strip and a gold border. Its
--- body is inset by the dialog padding below the header.
function Theme.dialog(parent, title)
    local panel = CreateFrame("Frame", nil, parent)
    Theme.rectangle(panel, colors.surface):SetAllPoints()
    panel.edges = Theme.outline(panel, colors.panelEdge)
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(sizes.panelHeader)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    local caption = Theme.text(header, "panel", colors.goldTitle)
    caption:SetPoint("LEFT", sizes.dialogPadding, 0)
    caption:SetText(title or "")
    local count = Theme.text(header, "body", colors.text)
    count:SetPoint("RIGHT", -sizes.dialogPadding, 0)
    count:SetJustifyH("RIGHT")
    local body = CreateFrame("Frame", nil, panel)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", sizes.dialogPadding - 1, -sizes.dialogPadding)
    body:SetPoint("BOTTOMRIGHT", -sizes.dialogPadding, sizes.dialogPadding)
    panel.header, panel.title, panel.count, panel.body = header, caption, count, body
    return panel
end

--- A section of a page with a fixed place: a gold title over a thin line and
--- its content below, without a box. panel.body is inset by the panel padding.
function Theme.panel(parent, title)
    local panel = CreateFrame("Frame", nil, parent)
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(sizes.panelHeader)
    Theme.line(header, "BOTTOM", colors.divider)
    local caption = Theme.text(header, "bar", colors.goldTitle)
    caption:SetPoint("LEFT")
    caption:SetWordWrap(false)
    caption:SetText(title or "")
    local count = Theme.text(header, "body", colors.muted)
    count:SetPoint("RIGHT")
    count:SetJustifyH("RIGHT")
    local body = CreateFrame("Frame", nil, panel)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", sizes.panelPadding, -sizes.panelPadding)
    body:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, sizes.panelPadding)
    panel.header, panel.title, panel.count, panel.body = header, caption, count, body
    return panel
end

--- A part of a page: a gold title over a thin line, without a box. It has the
--- fields of a panel; its body reaches the edges and starts below the title.
function Theme.part(parent, title)
    local part = CreateFrame("Frame", nil, parent)
    local header = CreateFrame("Frame", nil, part)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(sizes.partHeader)
    Theme.line(header, "BOTTOM", colors.divider)
    local caption = Theme.text(header, "bar", colors.goldTitle)
    caption:SetPoint("LEFT")
    caption:SetWordWrap(false)
    caption:SetText(title or "")
    local count = Theme.text(header, "body", colors.muted)
    count:SetPoint("RIGHT")
    count:SetJustifyH("RIGHT")
    local body = CreateFrame("Frame", nil, part)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -sizes.partGap)
    body:SetPoint("BOTTOMRIGHT")
    part.header, part.title, part.count, part.body = header, caption, count, body
    return part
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

local interfaceIcons = "Interface\\AddOns\\Viperium\\InterfaceIcons.tga"
local sectionIcons = "Interface\\AddOns\\Viperium\\SectionIcons.tga"

function Theme.icon(parent, name, size, color)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon.paintable = size >= paintedSize
    Theme.setIcon(icon, name, color)
    return icon
end

--- Shows an icon by name. A gold one of enough size is the painted picture;
--- a small one, or one whose color has a meaning (green, muted, the text of a
--- button), is the plain sign in that color.
function Theme.setIcon(texture, name, color, flipped)
    color = color or colors.gold
    name = icons[name] and name or "activities"
    local light = texture.paintable and painted[name] and paintedLight[color]
    local index = light and painted[name] or icons[name]
    local column, row = index % 8, math.floor(index / 8)
    -- Cells of 64 in 512x256 or of 32 in 256x256, less one pixel a side.
    local rows, inset = light and 4 or 8, light and 1 / 64 or 1 / 32
    local top, bottom = (row + inset) / rows, (row + 1 - inset) / rows
    if flipped then
        top, bottom = bottom, top
    end
    texture:SetTexture(light and sectionIcons or interfaceIcons)
    texture:SetTexCoord((column + inset) / 8, (column + 1 - inset) / 8, top, bottom)
    if light then
        texture:SetVertexColor(light, light, light, 1)
    else
        texture:SetVertexColor(unpack(color))
    end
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
    Theme.pixelSize(edge, "SetHeight", 1)
    local lip = Theme.rectangle(control, { 0.78, 0.82, 0.60, 0.10 }, "BORDER")
    lip:SetPoint("TOPLEFT", 1, 0)
    lip:SetPoint("TOPRIGHT", -1, 0)
    Theme.pixelSize(lip, "SetHeight", 1)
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
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.mark = Theme.rectangle(row, colors.selectedEdge, "ARTWORK")
    row.mark:SetPoint("TOPLEFT")
    row.mark:SetPoint("BOTTOMLEFT")
    row.mark:SetWidth(2)
    row.mark:Hide()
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
    row.mark:SetShown(selected)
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
function Theme.segmentedBar(parent, height, onSelect)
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

-- A letter with an accent takes two bytes: the services count bytes, and a
-- field that counts only letters would accept a text they refuse. One byte
-- more, because the client may count the end of the text too.
local function limitBytes(field, limit)
    if field.SetMaxBytes then
        field:SetMaxBytes(limit + 1)
    end
end
Theme.limitBytes = limitBytes

-- A flat dark text field with an optional placeholder.
function Theme.textField(parent, width, placeholder, limit)
    local field = CreateFrame("EditBox", nil, parent)
    field:SetSize(width or 120, 34)
    field:SetAutoFocus(false)
    field:SetMaxLetters(limit or 80)
    limitBytes(field, limit or 80)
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
        Theme.showTooltip(button, button.tooltip)
    end)
    control:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
    return control
end

function Theme.setText(region, text)
    if region:GetText() ~= text then
        region:SetText(text)
    end
end

-- A filter toggle drawn as a chip: gold when selected, grey otherwise.
function Theme.filterChip(parent, caption, width, onClick, height)
    local control = Theme.button(parent, caption, width, height or 26, onClick, true)
    control.lip:Hide()
    control.edge:Hide()
    control.edges = Theme.outline(control, colors.gold)
    Theme.buttonFont(control, "meta")
    Theme.selectFilterChip(control, false)
    return control
end

function Theme.selectFilterChip(control, selected)
    local palette = Theme.chipStyles[selected and "gold" or "grey"]
    control.fill:SetColorTexture(unpack(palette[1]))
    Theme.setOutline(control.edges, palette[2])
    control.label:SetTextColor(unpack(palette[3]))
    control.selected = selected
end

-- Form controls of the restyled pages: a dark input well, choice groups
-- (separate chips that wrap, or a joined segmented strip) and a stepper.
colors.well = hex("#141B18")
colors.wellEdge = hex("#6B5A36")
colors.placeholder = hex("#7F8A80")

function Theme.input(parent, width, limit, height)
    local input = CreateFrame("EditBox", nil, parent)
    input:SetSize(width or 120, height or 30)
    input.fill = Theme.rectangle(input, colors.well)
    input.fill:SetAllPoints()
    input.edges = Theme.outline(input, colors.wellEdge)
    input:SetFontObject(Theme.fontObject("body") or "ChatFontNormal")
    input:SetTextColor(unpack(colors.text))
    if input.SetTextInsets then
        input:SetTextInsets(9, 9, 0, 0)
    end
    input:SetAutoFocus(false)
    input:SetMaxLetters(limit or 80)
    limitBytes(input, limit or 80)
    input:EnableMouse(true)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEditFocusGained", function()
        Theme.setOutline(input.edges, colors.selectedEdge)
    end)
    input:SetScript("OnEditFocusLost", function()
        Theme.setOutline(input.edges, colors.wellEdge)
    end)
    return input
end

-- A caption above a control: muted body text, as the mockup's form labels.
function Theme.caption(parent, text)
    local caption = Theme.text(parent, "meta", colors.muted)
    caption:SetText(text or "")
    caption:SetWordWrap(false)
    return caption
end

local choicePalette = {
    chip = {
        on = { hex("#3A3018"), hex("#C1A36A"), hex("#F1DDA8") },
        off = { colors.well, hex("#4E5E4C"), colors.secondary },
    },
    joined = {
        on = { colors.selected, colors.selected, colors.selectedText },
        off = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, colors.secondary },
    },
}

--- A group of choices. `joined` draws the segmented strip of the mockup
--- (one gold frame, thin separators) and shrinks the segments to fit;
--- otherwise each choice is a chip and the chips wrap to new rows.
function Theme.choices(parent, captions, onSelect, joined, height)
    local group = CreateFrame("Frame", nil, parent)
    group.joined, group.buttons = joined == true, {}
    group.rowHeight = height or (joined and 32 or 30)
    group:SetHeight(group.rowHeight)
    if group.joined then
        group.frame = Theme.outline(group, colors.frame)
    end
    for index, caption in ipairs(captions) do
        local control = Theme.button(group, caption, 60, group.rowHeight, function()
            onSelect(index)
        end, true)
        control.edge:Hide()
        control.lip:Hide()
        control.edges = Theme.outline(control, colors.divider)
        if group.joined and index > 1 then
            control.separator = Theme.line(control, "LEFT", colors.wellEdge, 1, "ARTWORK")
            Theme.showOutline(control.edges, false)
        end
        Theme.buttonFont(control, "body")
        group.buttons[index] = control
    end
    Theme.selectChoice(group, nil)
    return group
end

function Theme.selectChoice(group, selected)
    group.selected = selected
    local palette = group.joined and choicePalette.joined or choicePalette.chip
    for index, control in ipairs(group.buttons) do
        local style = index == selected and palette.on or palette.off
        control.fill:SetColorTexture(unpack(style[1]))
        if not group.joined then
            Theme.setOutline(control.edges, style[2])
        end
        control.label:SetTextColor(unpack(control:IsEnabled() and style[3] or colors.placeholder))
    end
end

--- Places the choices within `width`; returns the height used.
function Theme.layoutChoices(group, width)
    local natural, shown = {}, {}
    for _, control in ipairs(group.buttons) do
        if control:IsShown() then
            shown[#shown + 1] = control
            natural[#shown] = math.ceil(Theme.textWidth(control.label, 7)) + (group.joined and 26 or 22)
        end
    end
    local gap, x, y, rows = group.joined and 0 or 6, 0, 0, 1
    local total = 0
    for _, value in ipairs(natural) do
        total = total + value
    end
    total = total + gap * math.max(0, #natural - 1)
    local scale = group.joined and width and total > width and width / total or 1
    for index, control in ipairs(shown) do
        local size = math.max(28, math.floor(natural[index] * scale))
        if not group.joined and width then
            size = math.max(28, math.min(size, math.floor(width)))
        end
        if not group.joined and width and x > 0 and x + size > width then
            x, y, rows = 0, y - group.rowHeight - 6, rows + 1
        end
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y)
        control:SetWidth(size)
        x = x + size + gap
    end
    local height = rows * group.rowHeight + (rows - 1) * 6
    group:SetSize(group.joined and math.max(1, x) or (width or x), height)
    return height
end

--- A - value + stepper. `onStep(delta)` receives -1 or 1.
function Theme.stepper(parent, onStep, width)
    local stepper = CreateFrame("Frame", nil, parent)
    stepper:SetSize(width or 96, 30)
    Theme.rectangle(stepper, colors.well):SetAllPoints()
    Theme.outline(stepper, colors.wellEdge)
    local function side(caption, delta, point)
        local control = Theme.button(stepper, caption, 30, 30, function()
            onStep(delta)
        end, true)
        control.edge:Hide()
        control.lip:Hide()
        control.fill:SetColorTexture(unpack(colors.header))
        control.label:SetTextColor(unpack(colors.goldTitle))
        control:SetPoint(point)
        return control
    end
    stepper.less = side("-", -1, "LEFT")
    stepper.more = side("+", 1, "RIGHT")
    stepper.value = Theme.text(stepper, "body", colors.text)
    stepper.value:SetPoint("CENTER")
    stepper.value:SetJustifyH("CENTER")
    return stepper
end

function Theme.setStepper(stepper, value, minimum, maximum)
    local function allow(side, allowed)
        side:SetEnabled(allowed)
        if allowed then
            side.label:SetTextColor(unpack(colors.goldTitle))
        end
    end
    Theme.setText(stepper.value, tostring(value))
    allow(stepper.less, minimum == nil or value > minimum)
    allow(stepper.more, maximum == nil or value < maximum)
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

--- A breadcrumb: a gold back link with an arrow glyph, then "/ title".
--- The link keeps `caption` as its text; set the trail with setText.
function Theme.backLink(parent, caption, onClick)
    local link = Theme.button(parent, caption, 90, 24, onClick)
    link.fill:SetColorTexture(0, 0, 0, 0)
    link.edge:Hide()
    link.lip:Hide()
    link.glyph = Theme.icon(link, "left", 12, colors.goldTitle)
    link.glyph:SetPoint("LEFT", 0, 0)
    link.label:ClearAllPoints()
    link.label:SetPoint("LEFT", 15, 0)
    Theme.buttonFont(link, "body")
    link.label:SetTextColor(unpack(colors.goldTitle))
    link:SetWidth(math.ceil(Theme.textWidth(link.label, 7)) + 20)
    link.trail = Theme.text(parent, "body", colors.text)
    link.trail:SetPoint("LEFT", link, "RIGHT", 6, 0)
    link.trail:SetWordWrap(false)
    return link
end

function Theme.setTrail(link, title)
    Theme.setText(link.trail, title and title ~= "" and "|cffb3bfb0/|r  " .. title or "")
end

--- A panel whose body scrolls: panel.content is the scroll child, sized by
--- the caller after layout.
function Theme.scrollPanel(parent, title)
    local panel = Theme.panel(parent, title)
    local scroll = CreateFrame("ScrollFrame", nil, panel.body, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(300, 400)
    scroll:SetScrollChild(content)
    panel.scroll, panel.content = scroll, content
    return panel, content
end

-- A segmented control: adjacent options in one gold outline, the chosen one
-- on the selection fill. items = { { key, caption }, ... }.
function Theme.segmented(parent, items, onSelect, height)
    local control = CreateFrame("Frame", nil, parent)
    control:SetHeight(height or 34)
    control.edges = Theme.outline(control, colors.frame, 1, 0, "OVERLAY")
    control.buttons, control.order = {}, {}
    local left = 1
    for _, item in ipairs(items) do
        local key = item[1]
        local option = Theme.button(control, item[2], 60, (height or 34) - 2, function()
            onSelect(key)
        end, true)
        option.edge:Hide()
        option.lip:Hide()
        option.fill:SetColorTexture(0, 0, 0, 0)
        option.key = key
        Theme.buttonFont(option, "body")
        control.buttons[key] = option
        control.order[#control.order + 1] = option
    end
    function control.layout()
        left = 1
        for _, option in ipairs(control.order) do
            if option:IsShown() then
                option:SetWidth(math.max(44, math.ceil(Theme.textWidth(option.label, 7)) + 26))
                option:ClearAllPoints()
                option:SetPoint("TOPLEFT", left, -1)
                left = left + option:GetWidth()
            end
        end
        control:SetWidth(left + 1)
    end
    function control.select(key)
        control.selected = key
        for optionKey, option in pairs(control.buttons) do
            local chosen = optionKey == key
            option.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
            option.label:SetTextColor(unpack(chosen and colors.selectedText or colors.secondary))
        end
    end
    function control.rename(key, text)
        local option = control.buttons[key]
        if option and option:GetText() ~= text then
            option:SetText(text)
            control.layout()
        end
    end
    control.layout()
    return control
end

-- An on/off switch, 40 by 22: green with the knob right when on.
function Theme.toggle(parent, onToggle)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(40, 22)
    control.fill = Theme.rectangle(control, colors.content, "BORDER")
    control.fill:SetAllPoints()
    control.edges = Theme.outline(control, colors.frame, 1, 0, "ARTWORK")
    control.knob = Theme.rectangle(control, colors.muted, "OVERLAY")
    control.knob:SetSize(16, 16)
    function control.SetChecked(self, checked)
        self.checked = checked and true or false
        local palette = Theme.chipStyles[self.checked and "green" or "grey"]
        self.fill:SetColorTexture(unpack(palette[1]))
        Theme.setOutline(self.edges, self.checked and colors.success or hex("#6B5A36"))
        self.knob:SetColorTexture(unpack(self.checked and colors.successText or hex("#6B7A70")))
        self.knob:ClearAllPoints()
        self.knob:SetPoint(self.checked and "RIGHT" or "LEFT", self.checked and -3 or 3, 0)
    end
    function control.GetChecked(self)
        return self.checked
    end
    control:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if onToggle then
            onToggle(self.checked)
        end
    end)
    control:SetChecked(false)
    return control
end

-- A section caption inside a panel or a list: gold on a thin line.
function Theme.section(parent, caption)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(28)
    Theme.line(strip, "BOTTOM", colors.divider)
    strip.label = Theme.text(strip, "panel", colors.goldTitle)
    strip.label:SetPoint("LEFT")
    strip.label:SetText(caption or "")
    strip.meta = Theme.text(strip, "meta", colors.muted)
    strip.meta:SetPoint("LEFT", strip.label, "RIGHT", 8, 0)
    return strip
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

-- Shell: global components ---------------------------------------------------
-- The shell restyles the client templates the pages use (scroll bars,
-- dropdowns, input boxes) to the mockup's field style. Pages may call these
-- directly; the shell also applies them to every visible control of the
-- window (Theme.skinTree).
colors.track = hex("#0E1411")
colors.thumb = hex("#6B5A36")
colors.thumbEdge = hex("#C1A36A")

local function textures(frame)
    local list = {}
    if frame.GetRegions then
        for _, region in ipairs({ frame:GetRegions() }) do
            if region.GetObjectType and region:GetObjectType() == "Texture" then
                list[#list + 1] = region
            end
        end
    end
    return list
end

-- Hides the template art of a control without touching its text.
function Theme.hideArt(frame)
    for _, region in ipairs(textures(frame)) do
        region:SetAlpha(0)
    end
end

--- A thin dark track with a gold-edged thumb and no arrow buttons.
function Theme.styleScrollBar(scroll)
    local bar = type(scroll) == "table" and scroll.ScrollBar
    if type(bar) ~= "table" or bar.viperiumStyled or not bar.CreateTexture then
        return bar
    end
    bar.viperiumStyled = true
    Theme.hideArt(bar)
    if bar.GetChildren then
        for _, child in ipairs({ bar:GetChildren() }) do
            child:SetAlpha(0)
            child:Hide()
        end
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 8, 0)
    bar:SetWidth(8)
    Theme.rectangle(bar, colors.track):SetAllPoints()
    Theme.outline(bar, colors.divider)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(8, 40)
    thumb:SetColorTexture(unpack(colors.thumbEdge))
    thumb:SetPoint("TOP")
    if bar.SetThumbTexture then
        bar:SetThumbTexture(thumb)
    end
    local core = bar:CreateTexture(nil, "OVERLAY", nil, 1)
    core:SetPoint("TOPLEFT", thumb, "TOPLEFT", 1, -1)
    core:SetPoint("BOTTOMRIGHT", thumb, "BOTTOMRIGHT", -1, 1)
    core:SetColorTexture(unpack(colors.thumb))
    bar.thumb, bar.thumbCore = thumb, core
    -- Nothing to scroll: no bar.
    if scroll.HookScript then
        scroll:HookScript("OnScrollRangeChanged", function(_, _, range)
            bar:SetShown((range or 0) > 0.5)
        end)
    end
    return bar
end

--- Insets of a dropdown's text and chevron for a control width: the left
--- margin, the chevron's right margin and the gap between them. A narrow field
--- (hours and minutes) has tighter ones, because the client replaces with "..."
--- a number even slightly wider than its room.
function Theme.dropdownInsets(width)
    if type(width) == "number" and width > 0 and width < 80 then
        return 7, 5, 2
    end
    return 10, 8, 6
end

Theme.chevronSize = 12

--- The mockup's field: a dark well, a bronze border, the text and a gold
--- chevron on the right.
function Theme.styleDropdown(control)
    if control.viperiumStyled or not control.CreateTexture then
        return control
    end
    control.viperiumStyled = true
    Theme.hideArt(control)
    local fill = control:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(unpack(colors.well))
    control.fieldEdges = Theme.outline(control, colors.wellEdge)
    local hover = control:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(unpack(colors.railHover))
    local left, right, gap = Theme.dropdownInsets(control:GetWidth())
    local chevron = Theme.icon(control, "down", Theme.chevronSize, colors.gold)
    chevron:SetPoint("RIGHT", -right, 0)
    control.chevron = chevron
    local text = control.Text
    if type(text) == "table" and text.SetFont then
        Theme.font(text, "body")
        text:SetTextColor(unpack(colors.text))
        text:ClearAllPoints()
        text:SetPoint("LEFT", left, 0)
        text:SetPoint("RIGHT", chevron, "LEFT", -gap, 0)
        text:SetJustifyH("LEFT")
    end
    return control
end

--- The template input box (InputBoxTemplate) as the mockup's search field.
function Theme.styleInputBox(box)
    if box.viperiumStyled or not box.CreateTexture then
        return box
    end
    box.viperiumStyled = true
    Theme.hideArt(box)
    local fill = box:CreateTexture(nil, "BACKGROUND")
    fill:SetPoint("TOPLEFT", -6, 2)
    fill:SetPoint("BOTTOMRIGHT", 2, -2)
    fill:SetColorTexture(unpack(colors.well))
    local edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local line = Theme.rectangle(box, colors.wellEdge, "BORDER")
        if side == "TOP" or side == "BOTTOM" then
            line:SetPoint(side .. "LEFT", fill, side .. "LEFT")
            line:SetPoint(side .. "RIGHT", fill, side .. "RIGHT")
            line:SetHeight(1)
        else
            line:SetPoint("TOP" .. side, fill, "TOP" .. side)
            line:SetPoint("BOTTOM" .. side, fill, "BOTTOM" .. side)
            line:SetWidth(1)
        end
        edges[side] = line
    end
    box.fieldEdges = edges
    if box.HookScript then
        box:HookScript("OnEditFocusGained", function()
            Theme.setOutline(edges, colors.selectedEdge)
        end)
        box:HookScript("OnEditFocusLost", function()
            Theme.setOutline(edges, colors.wellEdge)
        end)
    end
    return box
end

local function isDropdown(frame, kind)
    return kind == "DropdownButton"
        or (type(frame.SetupMenu) == "function" and frame.Text ~= nil and frame.Arrow ~= nil)
end

--- Applies the global components to the visible controls under `root`.
function Theme.skinTree(root)
    local stack = { root }
    while #stack > 0 do
        local frame = table.remove(stack)
        if frame.GetChildren then
            for _, child in ipairs({ frame:GetChildren() }) do
                if child.IsShown and child:IsShown() and not child.viperiumStyled then
                    local kind = child.GetObjectType and child:GetObjectType()
                    if kind == "ScrollFrame" and child.ScrollBar then
                        Theme.styleScrollBar(child)
                    elseif isDropdown(child, kind) then
                        Theme.styleDropdown(child)
                    elseif kind == "EditBox" and child.Left and child.Right and child.Middle then
                        Theme.styleInputBox(child)
                    end
                end
                if child.IsShown and child:IsShown() then
                    stack[#stack + 1] = child
                end
            end
        end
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

--- A themed check box: a dark well with a gold check mark. The control is a
--- CheckButton; SetChecked and clicks keep the mark in step.
function Theme.checkbox(parent, size)
    local control = CreateFrame("CheckButton", nil, parent)
    size = size or 18
    control:SetSize(size, size)
    Theme.hideArt(control)
    control.well = Theme.rectangle(control, colors.well, "BORDER")
    control.well:SetAllPoints()
    control.edges = Theme.outline(control, colors.frame, 1, 0, "ARTWORK")
    control.mark = control:CreateTexture(nil, "OVERLAY")
    control.mark:SetSize(size - 4, size - 4)
    Theme.setIcon(control.mark, "check", colors.goldTitle)
    control.mark:SetPoint("CENTER")
    control.mark:Hide()
    local hover = control:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(unpack(colors.railHover))
    local base = control.SetChecked
    function control.SetChecked(self, checked)
        base(self, checked)
        self.mark:SetShown(checked and true or false)
    end
    if control.HookScript then
        control:HookScript("OnClick", function(self)
            self.mark:SetShown(self:GetChecked() and true or false)
        end)
    end
    return control
end

-- The rounded border of the client's tooltips in the colors of the addon; false
-- where the client has no such frame. The client paints it anew when shown.
local function roundedTooltip(tip)
    local slice = tip.NineSlice
    if not slice or not slice.SetCenterColor or not slice.SetBorderColor or not tip.HookScript then
        return false
    end
    local fill, edge = hex("#0E1411", 0.96), colors.frame
    local function paint()
        slice:SetCenterColor(unpack(fill))
        slice:SetBorderColor(edge[1], edge[2], edge[3], 1)
    end
    paint()
    tip:HookScript("OnShow", paint)
    return true
end

-- The same colors on a square frame, for a client without that border.
local function squareTooltip(tip)
    if tip.NineSlice and tip.NineSlice.SetAlpha then
        tip.NineSlice:SetAlpha(0)
    end
    local function clearBackdrop()
        if tip.SetBackdropColor then
            tip:SetBackdropColor(0, 0, 0, 0)
            tip:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end
    clearBackdrop()
    if tip.HookScript then
        tip:HookScript("OnShow", clearBackdrop)
    end
    local fill = tip:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(unpack(hex("#0E1411", 0.96)))
    Theme.outline(tip, colors.frame, 1, 0, "BORDER")
end

--- The addon's own tooltip for its texts (item tooltips stay on the real
--- GameTooltip): a dark well with a rounded gold frame. Falls back to
--- GameTooltip where the client cannot create one.
function Theme.tooltip()
    if Theme.ownTooltip == nil then
        local ok, tip = pcall(CreateFrame, "GameTooltip", "ViperiumTooltip", UIParent, "GameTooltipTemplate")
        if ok and type(tip) == "table" and type(tip.SetOwner) == "function" and tip.CreateTexture then
            if not roundedTooltip(tip) then
                squareTooltip(tip)
            end
            Theme.ownTooltip = tip
        else
            Theme.ownTooltip = false
        end
    end
    return Theme.ownTooltip or _G.GameTooltip
end

--- `lines` holds sentences and { name, value } rows, as a click and what it
--- does; a sentence alone will do.
function Theme.showTooltip(owner, title, lines, anchor)
    local tip = Theme.tooltip()
    if not tip or not title then
        return
    end
    if type(lines) == "string" then
        lines = { lines }
    end
    tip:SetOwner(owner, anchor or "ANCHOR_TOP")
    tip:SetText(title, colors.goldTitle[1], colors.goldTitle[2], colors.goldTitle[3])
    if type(tip.AddLine) == "function" then
        local text, gold = colors.text, colors.gold
        for _, line in ipairs(lines or {}) do
            if type(line) == "string" then
                tip:AddLine(line, text[1], text[2], text[3], true)
            elseif type(tip.AddDoubleLine) == "function" then
                tip:AddDoubleLine(line[1], line[2], gold[1], gold[2], gold[3], text[1], text[2], text[3])
            else
                tip:AddLine(line[1] .. ": " .. line[2], text[1], text[2], text[3], true)
            end
        end
    end
    tip:Show()
end

function Theme.hideTooltip()
    local tip = Theme.ownTooltip or _G.GameTooltip
    if tip then
        tip:Hide()
    end
end

--- Shows this tooltip while the pointer is on a control. `lines` is the list of
--- Theme.showTooltip, or a function that returns it.
function Theme.hint(control, title, lines)
    control:SetScript("OnEnter", function(self)
        Theme.showTooltip(self, title, type(lines) == "function" and lines() or lines)
    end)
    control:SetScript("OnLeave", Theme.hideTooltip)
end

-- Gilda and Artigianato ------------------------------------------------------

local discTexture = "Interface\\AddOns\\Viperium\\Disc.tga"

-- A round texture of one color, drawn from the antialiased Disc asset.
function Theme.disc(parent, size, color, layer, sublevel)
    local disc = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    disc:SetSize(size, size)
    disc:SetTexture(discTexture)
    disc:SetVertexColor(unpack(color or colors.gold))
    return disc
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

-- A compact outlined tag (combat role, status): colored border and text, no fill.
function Theme.tag(parent)
    local tag = CreateFrame("Frame", nil, parent)
    tag:SetHeight(sizes.chip - 2)
    tag.edges = Theme.outline(tag, colors.gold)
    tag.label = Theme.text(tag, "chip")
    tag.label:SetPoint("CENTER")
    tag.label:SetWordWrap(false)
    return tag
end

function Theme.setTag(tag, color, text)
    Theme.setOutline(tag.edges, color)
    tag.label:SetTextColor(unpack(color))
    Theme.setText(tag.label, text or "")
    tag:SetWidth(math.ceil(Theme.textWidth(tag.label, 6)) + 12)
end

-- Combat role tag colors from the members board.
Theme.roleColors = { TANK = hex("#6FA3BF"), HEALER = hex("#7FCB9E"), DAMAGER = hex("#E08A6A") }

Theme.markRow = Theme.selectRow
