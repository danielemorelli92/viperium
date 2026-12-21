local _, addon = ...
local Theme = {}
addon.Theme = Theme

-- Palette from SPECIFICATION S11: emerald #32694E, gold #C1A36A and
-- anthracite #141B18. Surfaces are tints between anthracite and emerald.
Theme.colors = {
    window = { 0.078, 0.106, 0.094, 0.99 }, -- #141B18
    header = { 0.110, 0.180, 0.149, 1 },
    rail = { 0.090, 0.133, 0.115, 1 },
    content = { 0.098, 0.141, 0.122, 1 },
    surface = { 0.133, 0.208, 0.176, 1 },
    selected = { 0.196, 0.412, 0.306, 1 }, -- #32694E
    edge = { 0.757, 0.639, 0.416, 0.85 },
    divider = { 0.22, 0.30, 0.25, 1 },
    hover = { 0.196, 0.412, 0.306, 0.35 },
    text = { 0.97, 0.94, 0.86, 1 },
    muted = { 0.70, 0.75, 0.69, 1 },
    gold = { 0.757, 0.639, 0.416, 1 }, -- #C1A36A
    mint = { 0.59, 0.88, 0.73, 1 },
    sky = { 0.65, 0.80, 0.88, 1 },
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

function Theme.rectangle(parent, color, layer)
    local region = parent:CreateTexture(nil, layer or "BACKGROUND")
    region:SetColorTexture(unpack(color))
    return region
end

function Theme.gradient(texture, bottom, top)
    if CreateColor then
        texture:SetColorTexture(1, 1, 1, 1)
        texture:SetGradient("VERTICAL", CreateColor(unpack(bottom)), CreateColor(unpack(top)))
    else
        texture:SetColorTexture(unpack(bottom))
    end
end

function Theme.plate(parent)
    local panel = CreateFrame("Frame", nil, parent)
    Theme.rectangle(panel, colors.surface):SetAllPoints()
    Theme.outline(panel, colors.divider)
    return panel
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

function Theme.outline(parent, color)
    for _, points in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
        local line = Theme.rectangle(parent, color, "BORDER")
        line:SetPoint(points[1])
        line:SetPoint(points[2])
        line:SetHeight(1)
    end
    for _, points in ipairs({ { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local line = Theme.rectangle(parent, color, "BORDER")
        line:SetPoint(points[1])
        line:SetPoint(points[2])
        line:SetWidth(1)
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
    edge:SetHeight(1)
    local lip = Theme.rectangle(control, { 0.78, 0.82, 0.60, 0.10 }, "BORDER")
    lip:SetPoint("TOPLEFT", 1, 0)
    lip:SetPoint("TOPRIGHT", -1, 0)
    lip:SetHeight(1)
    local hover = Theme.rectangle(control, Theme.colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    control:SetHighlightTexture(hover, "BLEND")
    control:SetScript("OnClick", onClick)
    control.fill = fill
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

function Theme.primaryButton(parent, caption, width, onClick)
    local control = Theme.button(parent, caption, width, 34, onClick, true)
    Theme.gradient(control.fill, { 0.80, 0.61, 0.34, 1 }, { 0.96, 0.84, 0.60, 1 })
    Theme.outline(control, colors.edge)
    control:SetNormalFontObject("GameFontBlack")
    control.label:SetTextColor(unpack(Theme.colors.window))
    return control
end

function Theme.tab(parent, caption, width, onClick)
    local control = Theme.button(parent, caption, width, 27, onClick, true)
    local line = Theme.rectangle(control, colors.gold, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", 5, 0)
    line:SetPoint("BOTTOMRIGHT", -5, 0)
    line:SetHeight(2)
    control.underline = line
    Theme.selectTab(control, false)
    return control
end

function Theme.selectTab(control, selected)
    control.fill:SetColorTexture(unpack(selected and colors.selected or colors.content))
    control.label:SetTextColor(unpack(selected and colors.gold or colors.muted))
    control.underline:SetShown(selected)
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
