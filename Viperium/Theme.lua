local _, addon = ...
local Theme = {}
addon.Theme = Theme

Theme.colors = {
    window = { 0.045, 0.074, 0.065, 0.98 },
    header = { 0.067, 0.145, 0.109, 1 },
    rail = { 0.054, 0.097, 0.079, 1 },
    content = { 0.074, 0.115, 0.099, 1 },
    surface = { 0.105, 0.171, 0.143, 1 },
    selected = { 0.147, 0.277, 0.214, 1 },
    edge = { 0.42, 0.38, 0.255, 1 },
    divider = { 0.19, 0.275, 0.221, 1 },
    hover = { 0.44, 0.75, 0.58, 0.15 },
    text = { 0.91, 0.93, 0.89, 1 },
    muted = { 0.65, 0.73, 0.68, 1 },
    gold = { 0.88, 0.75, 0.50, 1 },
    mint = { 0.53, 0.85, 0.69, 1 },
}

function Theme.rectangle(parent, color, layer)
    local region = parent:CreateTexture(nil, layer or "BACKGROUND")
    region:SetColorTexture(unpack(color))
    return region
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
    control.fill:SetColorTexture(unpack(Theme.colors.gold))
    control:SetNormalFontObject("GameFontBlack")
    control.label:SetTextColor(unpack(Theme.colors.window))
    return control
end

function Theme.setText(region, text)
    if region:GetText() ~= text then
        region:SetText(text)
    end
end
