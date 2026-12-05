local _, addon = ...
local Widgets = {}
addon.Widgets = Widgets

function Widgets.button(parent, label, width, onClick)
    return addon.Theme.button(parent, label, width, 24, onClick, true)
end

function Widgets.checkbox(parent, caption, width, onToggle)
    local control = CreateFrame("CheckButton", nil, parent, "UICheckButtonArtTemplate")
    control:SetSize(23, 23)
    control:SetHitRectInsets(0, -width, 0, 0)
    local text = addon.Theme.label(control, "GameFontHighlight")
    text:SetPoint("LEFT", control, "RIGHT", 2, 0)
    text:SetText(caption)
    control:SetScript("OnClick", function(box)
        onToggle(box:GetChecked())
    end)
    return control
end

function Widgets.span(control, parent, left, top, right)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", parent, "TOPLEFT", left, top)
    control:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -right, top)
end

function Widgets.printLine(message)
    print(addon.L.title .. " — " .. message)
end

function Widgets.display(text)
    return (text:gsub("%c", " "):gsub("|", "||"))
end
