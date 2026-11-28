local _, addon = ...
local Widgets = {}
addon.Widgets = Widgets

function Widgets.button(parent, label, width, onClick)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 24)
    control:SetText(label)
    control:SetScript("OnClick", onClick)
    return control
end

function Widgets.printLine(message)
    print(addon.L.title .. " — " .. message)
end

function Widgets.display(text)
    return (text:gsub("%c", " "):gsub("|", "||"))
end
