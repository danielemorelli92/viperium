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

--- A row of a page that opens something: onClick(row.entry).
function Widgets.openingRow(parent, height, onClick)
    local Theme = addon.Theme
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    Theme.line(row, "BOTTOM", Theme.colors.divider)
    Theme.roundHover(row)
    row:SetScript("OnClick", function()
        onClick(row.entry)
    end)
    return row
end

--- The line that opens and closes a part of a page: an arrow, `title`, `note`
--- and, as `onClick`, what a click does.
function Widgets.fold(parent)
    local Theme = addon.Theme
    local colors = Theme.colors
    local fold = CreateFrame("Button", nil, parent)
    fold:SetHeight(34)
    local line = Theme.rectangle(fold, colors.divider)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1)
    fold.arrow = Theme.icon(fold, "right", 14)
    fold.arrow:SetPoint("LEFT", 6, -1)
    fold.title = Theme.text(fold, "body", colors.goldTitle)
    fold.title:SetPoint("LEFT", 28, -1)
    fold.title:SetWordWrap(false)
    fold.note = Theme.text(fold, "meta", colors.secondary)
    fold.note:SetPoint("RIGHT", -4, -1)
    fold.note:SetWordWrap(false)
    fold:SetScript("OnEnter", function(control)
        control.title:SetTextColor(unpack(colors.goldBright))
    end)
    fold:SetScript("OnLeave", function(control)
        control.title:SetTextColor(unpack(colors.goldTitle))
    end)
    fold:SetScript("OnClick", function(control)
        control.onClick()
    end)
    return fold
end

-- Items ---------------------------------------------------------------------

local function showItemTooltip(control)
    if GameTooltip and control.itemLink then
        GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(control.itemLink)
        -- What the page adds to the words of the game.
        if control.itemNote then
            local text = addon.Theme.colors.text
            GameTooltip:AddLine(control.itemNote, text[1], text[2], text[3], true)
        end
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

-- The whole link of an item, the one a chat line takes. The client has it once
-- it has read the item, which the tooltip already asks for.
local function wholeLink(link)
    if link:find("|H", 1, true) then
        return link
    end
    local api = _G.C_Item
    local ok, _, whole = pcall(api and api.GetItemInfo or _G.GetItemInfo, link)
    return ok and type(whole) == "string" and whole or nil
end

-- The dressing room of the game, or the narrow one beside the auction house.
local function dressingRoom()
    for _, name in ipairs({ "DressUpFrame", "SideDressUpFrame" }) do
        local room = _G[name]
        if type(room) == "table" and room:IsShown() then
            return room
        end
    end
end

-- The layer each dressing room had before it came in front of ours.
local layers = {}

-- The dressing room opens under our window, which covers the middle of the
-- screen: it stays in front until it is closed. A panel of the game does not
-- open from an addon in a fight.
local function tryOn(link)
    local fighting = _G.InCombatLockdown
    if not dressingRoom() and fighting and fighting() then
        return Widgets.printLine(addon.L.why.combat)
    end
    _G.HandleModifiedItemClick(wholeLink(link) or link)
    if addon.GameWindows.core then
        addon.GameWindows.did(addon.GameWindows.core.platform, "dressing")
    end
    local room = dressingRoom()
    if room and not layers[room] then
        room:HookScript("OnHide", function()
            room:SetFrameStrata(layers[room])
        end)
        layers[room] = room:GetFrameStrata()
    end
    if room then
        room:SetFrameStrata("FULLSCREEN")
    end
end

--- What the game does with a click on an item: with Shift its link goes in the
--- open chat line, with Ctrl the piece is tried on (the keys are those of the
--- game). True when the click was one of these and has nothing else to do.
function Widgets.itemClick(control)
    local link, modified = control.itemLink, _G.IsModifiedClick
    if not (link and modified and _G.HandleModifiedItemClick) then
        return false
    elseif modified("CHATLINK") then
        local whole = wholeLink(link)
        if whole then
            _G.HandleModifiedItemClick(whole)
        end
        return true
    elseif modified("DRESSUP") then
        tryOn(link)
        return true
    end
    return false
end

-- The button a picture stands on: its row, or the card around it.
local function buttonUnder(control)
    local parent = control:GetParent()
    while parent and not parent:HasScript("OnClick") do
        parent = parent:GetParent()
    end
    return parent and parent:IsEnabled() and parent or nil
end

--- The other clicks on the picture of an item: `onClick` of the page or, without
--- one, the click of the button it stands on.
function Widgets.setItemClick(control, onClick)
    -- Whether a plain click does nothing, which the joystick says.
    function control.idle()
        return not onClick and not buttonUnder(control)
    end
    control:SetScript("OnClick", function(_, mouse)
        if Widgets.itemClick(control) then
            return
        elseif onClick then
            return onClick(control, mouse)
        end
        local under = buttonUnder(control)
        local click = under and under:GetScript("OnClick")
        if click then
            click(under, mouse)
        end
    end)
end

--- The picture of an item, with its tooltip and its clicks, on a button or on a
--- plain frame. A button that gets its own click later sets it with setItemClick.
--- `edged` rounds it with a thin line, where it stands in no box of its own.
function Widgets.itemIcon(control, size, inset, edged)
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetPoint("LEFT", inset, 0)
    control.itemIcon = icon
    if edged then
        control.itemEdge = addon.Theme.pictureEdge(control, icon, addon.Theme.colors.dividerStrong, size)
    end
    control:HookScript("OnEnter", showItemTooltip)
    control:HookScript("OnLeave", hideItemTooltip)
    control:HookScript("OnHide", hideItemTooltip)
    if control:HasScript("OnClick") then
        Widgets.setItemClick(control, control:GetScript("OnClick"))
    else
        control:EnableMouse(true)
        control:HookScript("OnMouseUp", Widgets.itemClick)
    end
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
    if control.itemEdge then
        control.itemEdge:SetShown(control.itemLink ~= nil)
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

--- For a page that places its parts in a scrolled content: its width, the one of the
--- scroll frame, and put(region, x, y, width). Nothing while the frame has no width.
function Widgets.layScroll(scroll)
    local width, content = scroll:GetWidth() or 0, scroll.content
    if width <= 0 then
        return nil
    end
    content:SetWidth(width)
    return width,
        function(region, x, y, size)
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
            if size then
                region:SetWidth(size)
            end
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

--- Says something in chat and, when a page of the joystick covers it, also at its foot.
function Widgets.printLine(message)
    addon.GamepadPage.say(message)
    print(addon.L.title .. " — " .. message)
end

function Widgets.display(text)
    return (text:gsub("%c", " "):gsub("|", "||"))
end

--- A count in words: `forms` = { the one for 1, the one for the others }.
function Widgets.counted(forms, count)
    return (count == 1 and forms[1] or forms[2]):format(count)
end

--- The name of a member of the guild (RosterReader), or the word for nobody.
function Widgets.memberName(member)
    return Widgets.display(member and member.target or addon.L.none)
end
