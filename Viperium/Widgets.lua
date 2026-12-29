local _, addon = ...
local Widgets = {}
addon.Widgets = Widgets

function Widgets.button(parent, label, width, onClick)
    return addon.Theme.button(parent, label, width, 24, onClick, true)
end

function Widgets.checkbox(parent, caption, width, onToggle)
    local Theme = addon.Theme
    local control = Theme.checkbox(parent, 18)
    control:SetHitRectInsets(0, -width, 0, 0)
    local text = Theme.text(control, "body", Theme.colors.text)
    text:SetPoint("LEFT", control, "RIGHT", 8, 0)
    text:SetText(caption)
    control.caption = text
    control:SetScript("OnClick", function(box)
        box.mark:SetShown(box:GetChecked() and true or false)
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
        -- Upgrade rows also show the worn item beside it, as Shift does in game.
        if control.compareTooltip and type(_G.GameTooltip_ShowCompareItem) == "function" then
            pcall(_G.GameTooltip_ShowCompareItem, GameTooltip)
        end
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

--- The icon of an item, or nil. GetItemIcon is missing from Forever
--- 1.60.1.71619 (3.2.1 probe): C_Item.GetItemIconByID first, then the fifth
--- GetItemInfoInstant return.
function Widgets.itemTexture(id)
    local api = _G.C_Item
    local getIcon = api and api.GetItemIconByID or _G.GetItemIcon
    local icon = getIcon and getIcon(id)
    local instant = api and api.GetItemInfoInstant or _G.GetItemInfoInstant
    if not icon and instant then
        icon = select(5, instant(id))
    end
    return icon
end

function Widgets.setItem(control, id, link)
    local previous = control.itemLink
    if addon.Profile.id(id) then
        control.itemLink = link or "item:" .. id
        control.itemIcon:SetTexture(Widgets.itemTexture(id) or 134400)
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

-- A scroll frame that fills its parent but the bar, with a content frame.
function Widgets.scrollFrame(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -21, 1)
    scroll.content = CreateFrame("Frame", nil, scroll)
    scroll.content:SetSize(1, 1)
    scroll:SetScrollChild(scroll.content)
    return scroll
end

--- Sets the height of a scrolled content; the bar shows only when it scrolls.
function Widgets.fitScroll(scroll, height)
    scroll.content:SetHeight(math.max(1, height))
    local bar, room = scroll.ScrollBar, scroll:GetHeight() or 0
    if bar and bar.SetShown and room > 0 then
        bar:SetShown(height > room + 1)
    end
end

--- Draws the content of a scroll frame that hangs from its left side:
--- `draw(width)` places it and returns its height. The content has the whole
--- `width` when it fits, else it leaves the room of the bar.
function Widgets.fillScroll(scroll, width, draw)
    local room, inner = scroll:GetHeight() or 0, width
    local height = draw(inner)
    if room > 0 and height > room + 1 then
        inner = width - 20
        height = draw(inner)
    end
    scroll:SetWidth(inner)
    scroll.content:SetWidth(inner)
    Widgets.fitScroll(scroll, height)
end

function Widgets.printLine(message)
    print(addon.L.title .. " — " .. message)
end

function Widgets.display(text)
    return (text:gsub("%c", " "):gsub("|", "||"))
end
