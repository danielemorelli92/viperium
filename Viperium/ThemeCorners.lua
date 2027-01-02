local _, addon = ...
-- The rounded boxes: one white picture, tinted, whose corners the client keeps
-- while it stretches the rest (scripts/generate_corners.py). A window over the
-- game has a raised frame, a box inside a page a thin line. Without the nine
-- parts of the client the boxes keep their straight corners.
local Theme = addon.Theme
local colors = Theme.colors

local folder = "Interface\\AddOns\\Viperium\\"
-- The file and the corner that is kept, in its texels.
local shapes = {
    fill = { folder .. "CornerFill.tga", 10 },
    left = { folder .. "CornerFillLeft.tga", 10 },
    right = { folder .. "CornerFillRight.tga", 10 },
    top = { folder .. "CornerFillTop.tga", 10 },
    straight = { "Interface\\Buttons\\WHITE8X8", 0 },
    line = { folder .. "CornerLine.tga", 10 },
    glow = { folder .. "CornerGlow.tga", 10 },
    smallFill = { folder .. "CornerFillSmall.tga", 6 },
    smallLine = { folder .. "CornerLineSmall.tga", 6 },
    frame = { folder .. "CornerFrame.tga", 20 },
    window = { folder .. "CornerWindow.tga", 24 },
}
-- The pictures are twice as large as they are shown.
local SHOWN = 0.5

--- A rounded region counts its own sizes and offsets in halves of a unit:
--- whoever gives it one multiplies by this.
Theme.cornerUnit = 1 / SHOWN

local function tint(region, r, g, b, a)
    region:SetVertexColor(r, g, b, a or 1)
end

--- Gives a texture of ours a shape and says whether it has it. From then on a
--- color given to it is a tint: SetColorTexture would take the picture away.
function Theme.shape(region, name)
    if not region.SetTextureSliceMargins or not region.SetScale then
        return false
    end
    if region.corners == name then
        return true
    end
    local file, kept = shapes[name][1], shapes[name][2]
    local r, g, b, a = 1, 1, 1, 1
    if region.corners then
        r, g, b, a = region:GetVertexColor()
    elseif region.tone then
        r, g, b, a = unpack(region.tone)
    end
    region.corners = name
    region:SetScale(SHOWN)
    region:SetTexture(file)
    if kept > 0 then
        region:SetTextureSliceMargins(kept, kept, kept, kept)
    else
        region:ClearTextureSlice()
    end
    if region.SetSnapToPixelGrid then
        region:SetSnapToPixelGrid(false)
        region:SetTexelSnappingBias(0)
    end
    region.SetColorTexture = tint
    region:SetVertexColor(r, g, b, a or 1)
    return true
end

-- A low box has smaller corners.
local function small(height)
    return height ~= nil and height > 0 and height < 24
end

--- The ground of a box with the height given: a texture that covers its frame.
function Theme.roundFill(region, height)
    return Theme.shape(region, small(height) and "smallFill" or "fill")
end

--- The thin line around a box, or around its ground when `ground` is not as
--- large as it, with the fields of Theme.outline.
function Theme.roundLine(parent, color, height, layer, ground)
    local line = parent:CreateTexture(nil, layer or "BORDER")
    if not Theme.shape(line, small(height) and "smallLine" or "line") then
        line:Hide()
        return Theme.outline(parent, color, 1, 0, layer, ground)
    end
    line:SetAllPoints(ground or parent)
    line:SetColorTexture(unpack(color))
    return { TOP = line }
end

--- The ground and the line of a box inside a page.
function Theme.roundBox(parent, fill, edge, height, layer)
    local ground = Theme.rectangle(parent, fill)
    ground:SetAllPoints()
    Theme.roundFill(ground, height)
    return ground, Theme.roundLine(parent, edge, height, layer)
end

--- A ground alone: a box told from the page by its color.
function Theme.roundGround(parent, color, height, layer)
    local ground = Theme.rectangle(parent, color, layer)
    ground:SetAllPoints()
    Theme.roundFill(ground, height)
    return ground
end

--- What the pointer lights of a rounded box.
function Theme.roundHover(parent, height)
    return Theme.roundGround(parent, colors.hover, height, "HIGHLIGHT")
end

--- Turns a button of Theme.surface into a rounded box: the line takes the place
--- of its lip and its divider. Without a line it is a ground alone.
function Theme.roundSurface(control, edge, height)
    height = height or control:GetHeight()
    Theme.roundFill(control.fill, height)
    Theme.roundFill(control.hover, height)
    control.lip:Hide()
    control.edge:Hide()
    control.edges = edge and Theme.roundLine(control, edge, height)
    return control
end

--- The line of two units around what is chosen or lit.
function Theme.roundGlow(parent, color)
    local line = parent:CreateTexture(nil, "OVERLAY")
    if not Theme.shape(line, "glow") then
        line:Hide()
        return Theme.outline(parent, color, 2, 0, "OVERLAY")
    end
    line:SetAllPoints()
    line:SetColorTexture(unpack(color))
    return { TOP = line }
end

-- Seconds of a breath of the edge below.
local BREATH = 1.6

--- Makes the edge of a control blink, slowly, or stop: its texts stay still. It
--- stands over the line that a card draws above its picture.
function Theme.blink(control, on)
    local light = control.blinking
    if on and not light then
        light = CreateFrame("Frame", nil, control)
        light:SetAllPoints()
        light:SetFrameLevel((control:GetFrameLevel() or 1) + 6)
        Theme.roundGlow(light, colors.goldBright)
        local phase = 0
        light:SetScript("OnUpdate", function(_, elapsed)
            phase = (phase + elapsed) % BREATH
            light:SetAlpha(0.55 + 0.45 * math.cos(phase / BREATH * 2 * math.pi))
        end)
        control.blinking = light
    end
    if light then
        light:SetShown(on == true)
    end
end

--- The border of a picture of this size, as one region over it.
function Theme.pictureEdge(parent, picture, color, size)
    local edge = Theme.rectangle(parent, color, "BORDER")
    local out = Theme.pictureInset(size)
    if Theme.shape(edge, size < 28 and "smallLine" or "line") then
        edge:SetDrawLayer("OVERLAY")
        out = out * Theme.cornerUnit
    end
    edge:SetPoint("TOPLEFT", picture, "TOPLEFT", -out, out)
    edge:SetPoint("BOTTOMRIGHT", picture, "BOTTOMRIGHT", out, -out)
    return edge
end

--- The ground and the line of a map, out of it by as much: the line, on `marks`
--- above the pieces of the map, hides their straight corners.
function Theme.roundMap(canvas, marks)
    local around, out = CreateFrame("Frame", nil, marks), Theme.pictureInset()
    around:SetPoint("TOPLEFT", canvas, "TOPLEFT", -out, out)
    around:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", out, -out)
    local ground = Theme.rectangle(canvas, colors.well)
    ground:SetAllPoints(around)
    Theme.roundFill(ground)
    Theme.roundLine(around, colors.frame)
end

--- Puts a picture inside a box of this height, under its line.
function Theme.inside(region, parent, height)
    local inset = Theme.pictureInset(height)
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
    region:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
end

--- Puts the mark of a chosen box on its left side, between the two corners.
function Theme.sideMark(mark, parent)
    mark:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -5)
    mark:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 5)
end

--- How far inside a box of this height a picture stands, so that the line over
--- it hides the straight corners.
function Theme.pictureInset(height)
    return small(height) and 1 or 1.5
end

--- Adjacent buttons in one frame: only the two ends are rounded.
function Theme.roundEnds(controls)
    for index, control in ipairs(controls) do
        local first, last = index == 1, index == #controls
        local name = first and last and "fill" or first and "left" or last and "right" or "straight"
        Theme.shape(control.fill, name)
        Theme.shape(control.hover, name)
    end
end

--- The ground and the raised frame of a window over the game. The frame goes two
--- units out and one in, over whatever stands one unit from the edge.
function Theme.raise(parent, fill, edge)
    local ground = Theme.rectangle(parent, fill, "BACKGROUND")
    ground:SetAllPoints()
    if not Theme.roundFill(ground) then
        return ground, Theme.outline(parent, edge or colors.frame)
    end
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", -2, 2)
    holder:SetPoint("BOTTOMRIGHT", 2, -2)
    holder:SetFrameLevel((parent:GetFrameLevel() or 1) + 20)
    local line = holder:CreateTexture(nil, "OVERLAY")
    Theme.shape(line, "frame")
    line:SetAllPoints()
    line:SetColorTexture(unpack(edge or colors.frameOuter))
    parent.raised = holder
    return ground, { TOP = line }
end

--- The ground of a window with Theme.windowLine around it: its corners are
--- tighter than those of the line, so it ends under it and not outside.
function Theme.windowGround(ground)
    local inset = Theme.roundFill(ground) and 2 * Theme.cornerUnit or 0
    ground:SetPoint("TOPLEFT", inset, -inset)
    ground:SetPoint("BOTTOMRIGHT", -inset, inset)
end

--- The wide frame, as wide as sizes.frame, drawn in the frame it is given.
function Theme.windowLine(holder, layer)
    local line = holder:CreateTexture(nil, layer)
    line:SetAllPoints()
    if Theme.shape(line, "window") then
        line:SetColorTexture(unpack(colors.frameOuter))
        return
    end
    line:Hide()
    Theme.outline(holder, colors.frameOuter, 1, 0, "BORDER")
    Theme.outline(holder, colors.frameShadow, 1, 1, "BORDER")
    Theme.outline(holder, colors.frame, 2, 2, "BORDER")
end

--- The ground and the frame of the main window. The frame stands over
--- everything, so that the straight corners of the menu, of the bar and of the
--- pages end under it.
function Theme.frameWindow(frame, fill)
    Theme.windowGround(Theme.rectangle(frame, fill, "BACKGROUND"))
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetAllPoints()
    holder:SetFrameLevel((frame:GetFrameLevel() or 1) + 45)
    Theme.windowLine(holder, "OVERLAY")
    frame.raised = holder
end

--- The dark sheet over the main window while a board of its own is open: it
--- ends at the frame, whose round corners would show its straight ones.
function Theme.shadeWindow(shade)
    local dark = Theme.rectangle(shade, { 0.02, 0.031, 0.027, 0.72 })
    local inset = Theme.sizes.frame * (Theme.roundFill(dark) and Theme.cornerUnit or 1)
    dark:SetPoint("TOPLEFT", inset, -inset)
    dark:SetPoint("BOTTOMRIGHT", -inset, inset)
end

--- A small board of its own over the game.
function Theme.raisedPlate(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel.edges = select(2, Theme.raise(panel, colors.surface))
    return panel
end
