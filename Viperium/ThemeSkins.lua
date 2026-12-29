local _, addon = ...
-- The client's own controls (scroll bars, dropdowns, input boxes) with the look
-- of Viperium. A page may call these on one control; the window applies them to
-- every visible one (Theme.skinTree).
local Theme = addon.Theme
local colors = Theme.colors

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
    -- Nothing to scroll: no bar. The client tells the range only when it
    -- changes, so a page that fits from the start would keep an empty one.
    local function fit(_, _, range)
        bar:SetShown((range or 0) > 0.5)
    end
    if scroll.HookScript then
        scroll:HookScript("OnScrollRangeChanged", fit)
        fit(nil, nil, scroll.GetVerticalScrollRange and scroll:GetVerticalScrollRange())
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
