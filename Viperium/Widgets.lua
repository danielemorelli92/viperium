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

local function showItemTooltip(control)
    if GameTooltip and control.itemLink then
        GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(control.itemLink)
        GameTooltip:Show()
    end
end

local function hideItemTooltip(control)
    if GameTooltip and GameTooltip:IsOwned(control) then
        GameTooltip:Hide()
    end
end

function Widgets.itemIcon(control, size, inset)
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetPoint("LEFT", inset, 0)
    control.itemIcon = icon
    control:HookScript("OnEnter", showItemTooltip)
    control:HookScript("OnLeave", hideItemTooltip)
    control:HookScript("OnHide", hideItemTooltip)
end

function Widgets.setItem(control, id, link)
    local previous = control.itemLink
    if addon.Profile.id(id) then
        local api = _G.C_Item
        local getIcon = api and api.GetItemIconByID or _G.GetItemIcon
        local icon = getIcon and getIcon(id)
        control.itemLink = link or "item:" .. id
        control.itemIcon:SetTexture(icon or 134400)
        control.itemIcon:Show()
    else
        control.itemLink = nil
        control.itemIcon:Hide()
    end
    if previous and previous ~= control.itemLink and GameTooltip and GameTooltip:IsOwned(control) then
        if control.itemLink then
            showItemTooltip(control)
        else
            GameTooltip:Hide()
        end
    end
end

function Widgets.printLine(message)
    print(addon.L.title .. " — " .. message)
end

function Widgets.display(text)
    return (text:gsub("%c", " "):gsub("|", "||"))
end
