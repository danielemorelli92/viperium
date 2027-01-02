local _, addon = ...
-- How Viperium looks: the colors, the sizes, the fonts, the signs, and the few
-- shapes from which everything is drawn. The other files whose name starts with
-- Theme add to the same table: ThemeControls what the player clicks or writes
-- in, ThemeParts the small pieces of a page, ThemeSkins the look of the client's
-- own controls, ThemeTooltip the tooltips.
local Theme = {}
addon.Theme = Theme

local function hex(value, alpha)
    local r, g, b = value:match("^#?(%x%x)(%x%x)(%x%x)$")
    return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, alpha or 1 }
end
Theme.hex = hex

--- `text` in a color of its own, inside a line of another one.
function Theme.colored(text, color)
    return ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, text)
end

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
    -- Fields and scroll bars.
    well = hex("#141B18"),
    wellEdge = hex("#6B5A36"),
    placeholder = hex("#7F8A80"),
    track = hex("#0E1411"),
    thumb = hex("#6B5A36"),
    thumbEdge = hex("#C1A36A"),
}
local colors = Theme.colors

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

-- Texts --------------------------------------------------------------------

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
    tag = { "body", 10 },
    badge = { "body", 11, "OUTLINE" },
    -- On the game itself, without a ground of ours (Pointer.lua).
    afloat = { "body", 14, "OUTLINE" },
    afloatNote = { "body", 12, "OUTLINE" },
    -- On the whole screen, for who sits further away (GamepadStage.lua).
    padHero = { "body", 38 },
    padLarge = { "body", 30 },
    padTitle = { "body", 23 },
    padHead = { "body", 19 },
    padBody = { "body", 17 },
    padNote = { "body", 15 },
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

-- The font of each state brings its own color to the label: a button of
-- Theme.styleButton paints itself again, the others set it after SetEnabled.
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

--- A text that stays on one line, with its end at the edge when `right`.
function Theme.textLine(parent, style, color, right)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    if right then
        text:SetJustifyH("RIGHT")
    end
    return text
end

--- The title of a block of a page.
function Theme.blockTitle(parent, text)
    local title = Theme.textLine(parent, "bar", colors.goldTitle)
    title:SetText(text)
    return title
end

function Theme.label(parent, font, color)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    text:SetTextColor(unpack(color or colors.text))
    return text
end

-- A caption above a control: muted body text, as the mockup's form labels.
function Theme.caption(parent, text)
    local caption = Theme.textLine(parent, "meta", colors.muted)
    caption:SetText(text or "")
    return caption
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

function Theme.setText(region, text)
    if region:GetText() ~= text then
        region:SetText(text)
    end
end

-- The style a text that does not fit goes down to.
local smaller = {
    bar = "rail",
    rail = "body",
    panel = "body",
    body = "meta",
    button = "meta",
    meta = "label",
    padHero = "padLarge",
    padLarge = "padTitle",
    padHead = "padBody",
    padBody = "padNote",
}

local function cut(region, width)
    if region.CanWordWrap and region:CanWordWrap() then
        return region.IsTruncated ~= nil and region:IsTruncated() == true
    end
    return width > 0 and Theme.textWidth(region) > width
end

--- Writes a name in `style`, or in the largest smaller one that shows it whole
--- in `width` (by default the region's own) and in its lines; in the smallest it
--- can still be cut. For the names of the game in a fixed space, that have no
--- short form. Returns the style used.
function Theme.fitText(region, text, style, width)
    width = width or region:GetWidth() or 0
    local fit = region.fit
    if fit and fit.text == text and fit.width == width and fit.style == style then
        return fit.used
    end
    fit = { text = text, width = width, style = style }
    region.fit = fit
    region:SetText(text)
    repeat
        fit.used = style
        Theme.font(region, style)
        style = cut(region, width) and smaller[style] or nil
    until not style
    return fit.used
end

-- Fills and lines ----------------------------------------------------------

function Theme.rectangle(parent, color, layer)
    local region = parent:CreateTexture(nil, layer or "BACKGROUND")
    region:SetColorTexture(unpack(color))
    region.tone = color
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
function Theme.line(parent, side, color, thickness, layer, inset, around)
    local line = Theme.rectangle(parent, color, layer or "BORDER")
    inset, around = inset or 0, around or parent
    if side == "TOP" or side == "BOTTOM" then
        line:SetPoint(side .. "LEFT", around, side .. "LEFT", inset, side == "TOP" and -inset or inset)
        line:SetPoint(side .. "RIGHT", around, side .. "RIGHT", -inset, side == "TOP" and -inset or inset)
        Theme.pixelSize(line, "SetHeight", thickness or 1)
    else
        line:SetPoint("TOP" .. side, around, "TOP" .. side, side == "LEFT" and inset or -inset, -inset)
        line:SetPoint("BOTTOM" .. side, around, "BOTTOM" .. side, side == "LEFT" and inset or -inset, inset)
        Theme.pixelSize(line, "SetWidth", thickness or 1)
    end
    return line
end

function Theme.divider(parent, strong)
    return Theme.line(parent, "BOTTOM", strong and colors.dividerStrong or colors.divider)
end

function Theme.outline(parent, color, thickness, inset, layer, around)
    local lines = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        lines[side] = Theme.line(parent, side, color, thickness, layer, inset, around)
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

-- Signs --------------------------------------------------------------------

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
    better = 33,
}
-- The cells of SectionIcons.tga: the same subjects painted in gold and emerald.
-- Paintings, cut by scripts/cut_icons.py; the signs come from scripts/generate_interface_icons.py.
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
local interfaceIcons = "Interface\\AddOns\\Viperium\\InterfaceIcons.tga"
local sectionIcons = "Interface\\AddOns\\Viperium\\SectionIcons.tga"
local discTexture = "Interface\\AddOns\\Viperium\\Disc.tga"
Theme.discTexture = discTexture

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
    -- Cells of 128 in 1024x512 or of 64 in 512x512, less two pixels a side.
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

-- A round texture of one color, drawn from the antialiased Disc asset.
function Theme.disc(parent, size, color, layer, sublevel)
    local disc = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    disc:SetSize(size, size)
    disc:SetTexture(discTexture)
    disc:SetVertexColor(unpack(color or colors.gold))
    return disc
end

-- Frames -------------------------------------------------------------------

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

--- A place on the page without a look of its own: a table or a list stands
--- on the page, not in a box.
function Theme.area(parent)
    return CreateFrame("Frame", nil, parent)
end

function Theme.plate(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel.edges = select(2, Theme.roundBox(panel, colors.surface, { 0, 0, 0, 0 }))
    return panel
end

--- A window over the page: a box with a header strip and a gold border. Its
--- body is inset by the dialog padding below the header.
function Theme.dialog(parent, title)
    local panel = CreateFrame("Frame", nil, parent)
    panel.edges = select(2, Theme.raise(panel, colors.surface))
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

-- A gold title over a thin line and the body below, without a box. The body
-- stands `inset` from the edges and `gap` under the line.
local function titled(parent, title, height, inset, gap)
    local panel = CreateFrame("Frame", nil, parent)
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(height)
    Theme.line(header, "BOTTOM", colors.divider)
    local caption = Theme.text(header, "bar", colors.goldTitle)
    caption:SetPoint("LEFT")
    caption:SetWordWrap(false)
    caption:SetText(title or "")
    local count = Theme.text(header, "body", colors.muted)
    count:SetPoint("RIGHT")
    count:SetJustifyH("RIGHT")
    local body = CreateFrame("Frame", nil, panel)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", inset, -gap)
    body:SetPoint("BOTTOMRIGHT", -inset, inset)
    panel.header, panel.title, panel.count, panel.body = header, caption, count, body
    return panel
end

--- A section of a page with a fixed place. panel.body is inset by the panel
--- padding.
function Theme.panel(parent, title)
    return titled(parent, title, sizes.panelHeader, sizes.panelPadding, sizes.panelPadding)
end

--- A part of a page: it has the fields of a panel, but its body reaches the
--- edges.
function Theme.part(parent, title)
    return titled(parent, title, sizes.partHeader, 0, sizes.partGap)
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
