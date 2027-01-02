local _, addon = ...
local Theme = addon.Theme
local colors = Theme.colors

-- The one look of the windows that follow step by step: Guidami of the
-- professions, Seguimi in a dungeon and the arrow. From the top: the header
-- with the picture of the place or of the profession, the progress, the card
-- of the step with a strip in the color of its kind, then what the window
-- shows of its own and one row of actions where a single button is gold.
local Window = {}
addon.GuideWindow = Window

Window.header = 40
Window.strip = 3
Window.progress = 5
local GAP = 6

--- The ground and the edge of a window.
function Window.ground(card, alpha)
    card.base, card.edges = Theme.raise(card, { 0.043, 0.063, 0.055, alpha or 0.95 })
    card.pieces = {}
end

--- The header: the handle to drag, the picture, the name and the controls.
--- `options` = { icon, move, close, closeTip }, for a window that can be
--- reduced to one line { collapse, collapseTip } and, for one whose look the
--- player chooses, { tune, tuneTip }.
function Window.addHeader(card, options)
    card.headerHeight, card.progressHeight = Window.header, Window.progress
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(Window.header)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    card.headerGround = Theme.rectangle(header, colors.header, "BACKGROUND")
    card.headerGround:SetAllPoints()
    card.picture = header:CreateTexture(nil, "BORDER")
    card.picture:SetAllPoints()
    -- Dark on the left, under the name; the subject stays in sight.
    local dark = colors.railSolid
    local shade = header:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints()
    Theme.gradient(
        shade,
        { dark[1], dark[2], dark[3], 0.9 },
        { dark[1], dark[2], dark[3], 0.35 },
        "HORIZONTAL"
    )
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    Theme.hint(header, options.move)
    card.header = header
    card.badge = Theme.icon(header, options.icon, 20, colors.goldTitle)
    card.badge:SetPoint("LEFT", 9, 0)
    card.close = Theme.iconButton(header, "close", options.closeTip, 20, options.close)
    card.close:SetPoint("RIGHT", -6, 0)
    if options.collapse then
        card.collapse = Theme.iconButton(header, "down", options.collapseTip, 20, options.collapse)
        card.collapse:SetPoint("RIGHT", card.close, "LEFT", -4, 0)
    end
    if options.tune then
        card.tune = Theme.iconButton(header, "options", options.tuneTip, 20, options.tune)
        card.tune:SetPoint("RIGHT", card.collapse or card.close, "LEFT", -4, 0)
    end
    card.count = Theme.text(header, "body", colors.goldBright)
    card.count:SetPoint("RIGHT", card.tune or card.collapse or card.close, "LEFT", -8, 0)
    card.count:SetJustifyH("RIGHT")
    card.heading = Theme.text(header, "rail", colors.goldTitle)
    card.heading:SetPoint("LEFT", card.badge, "RIGHT", 7, 0)
    card.heading:SetPoint("RIGHT", card.count, "LEFT", -6, 0)
    card.heading:SetWordWrap(false)
    return header
end

--- A narrow window gives the place of its sign to the name.
function Window.setBadge(card, shown)
    card.badge:SetShown(shown)
    card.heading:ClearAllPoints()
    if shown then
        card.heading:SetPoint("LEFT", card.badge, "RIGHT", 7, 0)
    else
        card.heading:SetPoint("LEFT", card.header, "LEFT", 10, 0)
    end
    card.heading:SetPoint("RIGHT", card.count, "LEFT", -6, 0)
end

--- How solid the grounds are, from 0 to 1. The header and the step keep more of
--- theirs, because words are read on them; texts, signs and edges stay whole.
function Window.setOpacity(card, opacity)
    card.base:SetAlpha(opacity)
    local under = math.max(0.6, opacity)
    card.headerGround:SetAlpha(under)
    card.picture:SetAlpha(opacity)
    if card.step then
        card.step:SetAlpha(under)
    end
end

--- The corner to drag for the width and the height.
--- `options` = { tip, start, change(width, height), reset }: `start` returns the width
--- and the height now, `change` gets those asked for, `reset` answers a double click.
--- The height is nil until the hand goes up or down: who only wants a wider window
--- does not fix its height.
function Window.addGrip(card, options)
    local grip = CreateFrame("Button", nil, card)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", 0, 0)
    grip:SetFrameLevel((card:GetFrameLevel() or 1) + 8)
    for index = 1, 3 do
        local side = 1 + index * 3
        local mark = Theme.rectangle(grip, colors.gold, "OVERLAY")
        mark:SetSize(side, 1)
        mark:SetPoint("BOTTOMRIGHT", -2, side - 1)
    end
    local function cursor()
        local x, y = GetCursorPosition()
        local scale = card:GetEffectiveScale()
        return x / scale, y / scale
    end
    local function stop()
        grip:SetScript("OnUpdate", nil)
    end
    grip:SetScript("OnMouseDown", function(_, mouse)
        if mouse ~= "LeftButton" then
            return
        end
        Theme.hideTooltip()
        local x, y = cursor()
        local width, height = options.start()
        local before, tall = width, nil
        grip:SetScript("OnUpdate", function()
            local nowX, nowY = cursor()
            local wide, high = math.floor(width + nowX - x + 0.5), math.floor(height + y - nowY + 0.5)
            high = (tall or math.abs(high - height) >= 10) and high or nil
            if math.abs(wide - before) >= 3 or high and math.abs(high - (tall or 0)) >= 3 then
                before, tall = wide, high
                options.change(wide, high)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", stop)
    grip:SetScript("OnHide", stop)
    grip:SetScript("OnDoubleClick", options.reset)
    Theme.hint(grip, options.tip, options.lines)
    card.grip = grip
    return grip
end

--- Whether the figure (a map, a drawing, a face) goes beside the words instead of above them: a
--- window wide enough for two columns, sooner when the player made it low. The words keep at
--- least `Window.words`.
function Window.beside(width, height)
    return width >= 460 or height ~= nil and width >= 380 and height < width
end
Window.words = 200

--- What a window with a height chosen by the player shows. `parts` are { key, height, must?,
--- needs? } in order of importance and `room` is what the header leaves. What must be there
--- is, then each part that still fits; one that `needs` another only with it. Returns
--- { [key] = true } and what is left, for the figure.
function Window.choose(room, parts)
    local shown = {}
    for _, part in ipairs(parts) do
        if part.must then
            room, shown[part[1]] = room - part[2], true
        end
    end
    for _, part in ipairs(parts) do
        local key, height = part[1], part[2]
        if not shown[key] and height > 0 and height <= room and (not part.needs or shown[part.needs]) then
            room, shown[key] = room - height, true
        end
    end
    return shown, room
end

--- The header of a low window is lower, with the name in smaller letters. It follows the size
--- that the player chose and never the step, or it would jump from one to the next. Returns
--- where the content starts.
function Window.setHeader(card, low)
    card.low = low
    card.headerHeight = low and 28 or Window.header
    card.progressHeight = low and 3 or Window.progress
    card.header:SetHeight(card.headerHeight)
    return card.headerHeight + 1 + card.progressHeight
end

--- A line to choose a measure of the window: its name, less, the value, more.
--- `change(direction)` gets -1 or 1.
function Window.tuneRow(card, name, change)
    local row = CreateFrame("Frame", nil, card)
    row:SetHeight(24)
    row.name = Theme.text(row, "meta", colors.text)
    row.name:SetPoint("LEFT")
    Theme.setText(row.name, name)
    local function key(caption, direction)
        local control = Theme.button(row, caption, 24, 20, function()
            change(direction)
        end, true)
        Theme.styleButton(control, "secondary", true)
        return control
    end
    row.more = key("+", 1)
    row.more:SetPoint("RIGHT")
    row.value = Theme.text(row, "meta", colors.goldBright)
    row.value:SetPoint("RIGHT", row.more, "LEFT", -4, 0)
    row.value:SetWidth(44)
    row.value:SetJustifyH("CENTER")
    row.less = key("-", -1)
    row.less:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
    return row
end

--- Puts a wide picture behind the header; the first the client holds.
function Window.setPicture(card, files, width)
    local key = files and files[1]
    if card.pictured == key and card.picturedWidth == width and card.picturedLow == card.low then
        return
    end
    card.pictured, card.picturedWidth, card.picturedLow = key, width, card.low
    local file = files and addon.Art.setFirst(card.picture, files)
    if file then
        addon.Art.coverFile(card.picture, file, width - 2, card.headerHeight)
    end
    card.picture:SetShown(file ~= nil)
end

--- The progress under the header: one piece for each step, or one bar.
function Window.setProgress(card, done, total, width, whole, lit)
    local count = whole and 1 or math.max(1, total)
    local each = (width - 2 - (count - 1) * 2) / count
    for index = 1, math.max(count, #card.pieces) do
        local piece = card.pieces[index]
        if not piece then
            piece = { ground = Theme.rectangle(card, colors.dividerStrong, "ARTWORK") }
            piece.fill = Theme.rectangle(card, colors.success, "OVERLAY")
            card.pieces[index] = piece
        end
        local fraction = whole and total > 0 and done / total or index <= done and 1 or 0
        for _, region in pairs(piece) do
            region:ClearAllPoints()
            region:SetPoint(
                "TOPLEFT",
                card,
                "TOPLEFT",
                1 + (index - 1) * (each + 2),
                -(card.headerHeight + 1)
            )
            region:SetHeight(card.progressHeight)
            region:SetShown(index <= count)
        end
        piece.ground:SetColorTexture(
            unpack(lit and not whole and index == done + 1 and colors.gold or colors.dividerStrong)
        )
        piece.ground:SetWidth(math.max(1, each))
        piece.fill:SetWidth(math.max(1, each * math.min(1, fraction)))
        piece.fill:SetShown(index <= count and fraction > 0)
    end
end

--- The ground behind the step, lighter, with a strip on the left. Textures of
--- the window itself, so that they stay below its texts.
function Window.addStep(card)
    card.step = Theme.rectangle(card, colors.surface, "BACKGROUND")
    card.step:SetDrawLayer("BACKGROUND", 1)
    card.strip = Theme.rectangle(card, colors.gold, "BORDER")
end

--- From `left` where a map stands beside it.
function Window.placeStep(card, top, bottom, color, left)
    local height = math.max(1, bottom - top)
    for _, region in ipairs({ card.step, card.strip }) do
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", card, "TOPLEFT", left or 1, -top)
        region:SetHeight(height)
    end
    card.step:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -top)
    card.strip:SetWidth(Window.strip)
    card.strip:SetColorTexture(unpack(color or colors.gold))
end

--- The place of the step on the picture of its zone: a band as wide as the
--- window, cut around the point, with the name of the zone in the corner.
function Window.addMap(card)
    local band = CreateFrame("Frame", nil, card)
    -- Cut a little inside the line, whose corners are round.
    local cut = CreateFrame("Frame", nil, band)
    Theme.inside(cut, band)
    cut:SetClipsChildren(true)
    band.canvas = CreateFrame("Frame", nil, cut)
    band.tiles = {}
    band.marks = CreateFrame("Frame", nil, cut)
    band.marks:SetAllPoints(band)
    local over = CreateFrame("Frame", nil, band)
    over:SetAllPoints()
    over:SetFrameLevel((band.marks:GetFrameLevel() or 1) + 1)
    Theme.roundLine(over, colors.dividerStrong)
    band.halo = Theme.disc(band.marks, 18, colors.backdrop, "ARTWORK", 1)
    band.dot = Theme.disc(band.marks, 12, colors.goldBright, "ARTWORK", 2)
    local shade = band.marks:CreateTexture(nil, "ARTWORK")
    shade:SetPoint("BOTTOMLEFT")
    shade:SetPoint("BOTTOMRIGHT")
    shade:SetHeight(24)
    local dark = colors.railSolid
    Theme.gradient(shade, { dark[1], dark[2], dark[3], 0.9 }, { dark[1], dark[2], dark[3], 0 })
    band.zone = Theme.text(band.marks, "meta", colors.goldBright)
    band.zone:SetPoint("BOTTOMLEFT", 7, 5)
    band:Hide()
    card.band = band
    return band
end

-- A creature stands in many places: a small point for each instead of one.
local function drawArea(band, place, width, down, top, height)
    local points = place.area and addon.ItemSources.points(place.area, place.map) or {}
    band.halo:SetShown(#points == 0)
    band.dot:SetShown(#points == 0)
    band.spots = band.spots or {}
    for index = 1, math.max(#points, #band.spots) do
        local point, spot = points[index], band.spots[index]
        if point and not spot then
            spot = Theme.disc(band.marks, 6, colors.goldBright, "ARTWORK", 2)
            band.spots[index] = spot
        end
        local y = point and point[2] * down - top
        spot:SetShown(point ~= nil and y > 0 and y < height)
        if point then
            spot:ClearAllPoints()
            spot:SetPoint("CENTER", band.marks, "TOPLEFT", point[1] * width, -y)
        end
    end
end

--- Draws it for `place` { map, x, y, area? }; false when the client has no picture.
function Window.drawMap(card, platform, place, zone, width, height)
    local band = card.band
    local down = width * 2 / 3
    band:SetSize(width, height)
    band.canvas:SetSize(width, down)
    if not addon.MapArt.paint(platform, place.map, band.canvas, band.tiles, width, down, "BACKGROUND") then
        return false
    end
    local x, y = place.x / 100 * width, place.y / 100 * down
    local top = math.max(0, math.min(down - height, y - height / 2))
    band.canvas:ClearAllPoints()
    band.canvas:SetPoint("TOPLEFT", band, "TOPLEFT", 0, top)
    for _, mark in ipairs({ band.halo, band.dot }) do
        mark:ClearAllPoints()
        mark:SetPoint("CENTER", band.marks, "TOPLEFT", x, top - y)
    end
    drawArea(band, place, width, down, top, height)
    Theme.setText(band.zone, zone or "")
    return true
end

--- A line with the ready shapes of the window: `shapes` = { { id, name, tip } }, and `choose(id)`.
function Window.shapeRow(card, name, shapes, choose)
    local row = CreateFrame("Frame", nil, card)
    row:SetHeight(24)
    row.name = Theme.text(row, "meta", colors.text)
    row.name:SetPoint("LEFT")
    Theme.setText(row.name, name)
    row.shapes = {}
    for index = #shapes, 1, -1 do
        local id, caption, tip = unpack(shapes[index])
        local control = Theme.button(row, caption, 50, 20, function()
            choose(id)
        end, true)
        Theme.buttonFont(control, "meta")
        Theme.hint(control, caption, { tip })
        control:SetPoint("RIGHT", -(#shapes - index) * 54, 0)
        row.shapes[id] = control
    end
    return row
end

--- One row of tabs, for floors and phases: the chosen one is green with a gold
--- line, so that gold stays the color of the main action.
function Window.styleTab(control, selected)
    Theme.styleButton(control, "secondary", true)
    control.fill:SetColorTexture(unpack(selected and colors.selected or colors.surface))
    Theme.setOutline(control.edges, selected and colors.selectedEdge or colors.divider)
    control.label:SetTextColor(unpack(selected and colors.selectedText or colors.secondary))
end

--- A square action with a sign; its tooltip says the name and what it does.
function Window.signButton(card, icon, name, tip, action)
    local control = Theme.iconButton(card, icon, name, 26, action)
    Theme.styleButton(control, "secondary", true)
    control.square = true
    Theme.hint(control, name, { tip })
    return control
end

--- Places the actions in one row: the squares keep their size, the others
--- share the rest. `primary` is the one in gold. Returns the bottom.
function Window.placeActions(card, controls, left, top, width, primary)
    local squares = 0
    for _, control in ipairs(controls) do
        squares = squares + (control.square and 1 or 0)
    end
    local wide = #controls - squares
    local rest = width - squares * 26 - (#controls - 1) * GAP
    local each = wide > 0 and math.floor(rest / wide) or 0
    -- The same for all or, where a long word would be cut, what each word needs and a part of
    -- what is left.
    local words, longest = 0, 0
    for _, control in ipairs(controls) do
        if not control.square then
            Theme.buttonFont(control, "meta")
            control.need = Theme.textWidth(control.label, 10) + 12
            words, longest = words + control.need, math.max(longest, control.need)
        end
    end
    -- Where not even that is there, each gives up the same part of its own.
    local own = longest > each
    local x = left
    for _, control in ipairs(controls) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", card, "TOPLEFT", x, -top)
        local size = control.square and 26
            or own and math.floor(
                words <= rest and control.need + (rest - words) / wide or control.need * rest / words
            )
            or each
        control:SetSize(size, 26)
        if not control.square then
            Theme.styleButton(control, control == primary and "primary" or "secondary", true)
            Theme.buttonFont(control, Theme.fitText(control.label, control.label:GetText(), "meta", size - 6))
        end
        control:Show()
        x = x + size + GAP
    end
    return top + 26
end

local function share(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

--- Lets the player drag a floating window by `handle` and keeps it where it was
--- left, as shares of the screen: another resolution or scale finds it there.
--- `options` = { saved(create), x, y or below, side }: `saved` returns the table
--- that keeps { x, y }, or nil; `x` and `y` are the place by default from the
--- middle of the screen, `below` one in units under its upper edge; `side` are
--- the units to leave free on the left and on the right. Returns the function
--- that puts the window in its place.
function Window.movable(card, handle, options)
    local function place()
        if card.dragging then
            return
        end
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        local saved = options.saved()
        local x = (share(saved and saved.x) or options.x) * width
        local top = share(saved and saved.y) or options.y
        if not top then
            top = 0.5 - options.below / math.max(2 * options.below, height)
        end
        if options.side then
            local limit = math.max(0, width / 2 - card:GetWidth() / 2 - options.side)
            x = math.max(-limit, math.min(limit, x))
        end
        card:ClearAllPoints()
        card:SetPoint("TOP", UIParent, "CENTER", x, top * height)
    end
    -- Keeps the place where it stands, moved by some units when asked.
    local function keep(right, up)
        local x, y = card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        local saved = x and y and cx and cy and width > 0 and height > 0 and options.saved(true)
        if saved then
            saved.x = math.max(-0.5, math.min(0.5, (x + (right or 0) - cx) / width))
            saved.y = math.max(-0.5, math.min(0.5, (y + (up or 0) + card:GetHeight() / 2 - cy) / height))
        end
        place()
    end
    local function stop()
        if card.dragging then
            card:StopMovingOrSizing()
            card.dragging = false
            keep()
        end
    end
    -- For who has no mouse (GamepadBoards.lua).
    function card.nudge(right, up)
        card.moved = true
        keep(right, up)
    end
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging, card.moved = true, true
        card:StartMoving()
    end)
    handle:SetScript("OnDragStop", stop)
    card:SetScript("OnHide", stop)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:SetScript("OnEvent", place)
    return place
end
