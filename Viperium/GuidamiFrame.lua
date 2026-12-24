local _, addon = ...
local L, Theme = addon.L, addon.Theme

-- Guidami: the follow-along window of a profession path, shown while the
-- guide runs and the Professioni page is closed. One step at a time, like a
-- guide addon's step window: the profession and its rank, the current step
-- (kind, place, icon, title, material counts with bars), the step after and
-- compact actions (map, profession window, full path). The player moves it
-- by its header, resizes it from the corner and collapses it to one line;
-- placement, size and state are saved per character (private record).
-- The window only presents RewardRecipeMaterialsView's plan (guidamiState
-- and the step card), it never plans or acts on its own.
local Guide = {}
addon.GuidamiFrame = Guide

local HEADER, PAD, ICON = 26, 10, 30
Guide.bounds = { minWidth = 240, maxWidth = 460, minHeight = 96, maxHeight = 420 }
Guide.defaultWidth, Guide.defaultHeight = 290, 300
local MAX_LINES = 3

local function number(value, low, high)
    return type(value) == "number" and value >= low and value <= high and value or nil
end

-- The saved state of the current character: { x, y, width, height, collapsed }.
-- x is the window center and y its top, as fractions of the screen from its
-- center, so the place survives resolution and UI scale changes.
function Guide.saved(ui)
    local private = ui.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.guidami) ~= "table" then
        record.guidami = {}
    end
    return record.guidami
end

local function sizeOf(saved)
    local bounds = Guide.bounds
    local width = number(saved and saved.width, bounds.minWidth, bounds.maxWidth) or Guide.defaultWidth
    local height = number(saved and saved.height, bounds.minHeight, bounds.maxHeight) or Guide.defaultHeight
    return width, height
end

local function measure(region, fallback)
    local value = region and type(region.GetStringHeight) == "function" and region:GetStringHeight()
    return type(value) == "number" and value > 0 and value or fallback
end

local function secondary(control)
    if type(Theme.buttonFont) == "function" then
        Theme.buttonFont(control, "meta")
    end
    Theme.styleButton(control, "secondary", true)
    if type(control.label) == "table" and control.label.SetJustifyH then
        control.label:SetJustifyH("CENTER")
    end
    return control
end

local function tip(control, title)
    control:SetScript("OnEnter", function(self)
        Theme.showTooltip(self, title)
    end)
    control:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
end

local function lineRow(card, index)
    local row = card.lines[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, card)
    row.name = Theme.text(row, "meta", Theme.colors.secondary)
    row.name:SetPoint("TOPLEFT", 0, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.count = Theme.text(row, "meta", Theme.colors.text)
    row.count:SetPoint("TOPRIGHT", 0, 0)
    row.count:SetJustifyH("RIGHT")
    row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
    row.bar = Theme.progress(row, 4, Theme.colors.gold)
    row.bar:SetPoint("BOTTOMLEFT", 0, 0)
    row.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    card.lines[index] = row
    return row
end

-- Builds the window once. `actions` = { stop, map, profession, page }.
function Guide.create(ui, actions)
    local card = CreateFrame("Frame", nil, UIParent)
    card.ui, card.actions, card.lines = ui, actions, {}
    card.dragging, card.sizing = false, false
    card:SetFrameStrata("MEDIUM")
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetResizable(true)
    local bounds = Guide.bounds
    if type(card.SetResizeBounds) == "function" then
        card:SetResizeBounds(bounds.minWidth, bounds.minHeight, bounds.maxWidth, bounds.maxHeight)
    elseif type(card.SetMinResize) == "function" then
        card:SetMinResize(bounds.minWidth, bounds.minHeight)
        card:SetMaxResize(bounds.maxWidth, bounds.maxHeight)
    end
    card:EnableMouse(true)
    local fill = Theme.rectangle(card, { 0.055, 0.078, 0.067, 0.94 }, "BACKGROUND")
    fill:SetAllPoints()
    card.edges = Theme.outline(card, Theme.colors.frame)

    -- Header: the drag handle, with the profession, its rank and the controls.
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    Theme.rectangle(header, Theme.colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", Theme.colors.frame, 1, "ARTWORK")
    tip(header, L.guidamiMove)
    card.header = header
    card.badge = Theme.icon(header, "crafting", 14, Theme.colors.goldTitle)
    card.badge:SetPoint("LEFT", 8, 0)
    card.heading = Theme.text(header, "panel", Theme.colors.goldTitle)
    card.heading:SetPoint("LEFT", card.badge, "RIGHT", 6, 0)
    card.heading:SetWordWrap(false)
    card.close = Theme.iconButton(header, "close", L.guidamiStop, 20, function()
        actions.stop()
    end)
    card.close:SetPoint("RIGHT", -4, 0)
    card.collapse = Theme.iconButton(header, "down", L.guidamiCollapse, 20, function()
        Guide.toggleCollapsed(card)
    end)
    card.collapse:SetPoint("RIGHT", card.close, "LEFT", -2, 0)
    card.rank = Theme.text(header, "meta", Theme.colors.text)
    card.rank:SetPoint("RIGHT", card.collapse, "LEFT", -6, 0)
    card.rank:SetJustifyH("RIGHT")
    card.heading:SetPoint("RIGHT", card.rank, "LEFT", -6, 0)
    card.rankBar = Theme.progress(card, 3, Theme.colors.success)

    -- The current step.
    card.kind = Theme.text(card, "label", Theme.colors.success)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetJustifyH("RIGHT")
    card.place:SetWordWrap(false)
    card.iconFrame = CreateFrame("Frame", nil, card)
    card.iconFrame:SetSize(ICON, ICON)
    card.iconEdges = Theme.outline(card.iconFrame, Theme.colors.frame)
    card.icon = card.iconFrame:CreateTexture(nil, "ARTWORK")
    card.icon:SetPoint("TOPLEFT", 1, -1)
    card.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    card.title = Theme.text(card, "body", Theme.colors.text)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(true)
    card.progress = Theme.text(card, "meta", Theme.colors.muted)
    card.progress:SetJustifyH("LEFT")
    card.progress:SetWordWrap(true)

    -- Where to learn a recipe, and its price when known.
    card.facts = Theme.text(card, "meta", Theme.colors.secondary)
    card.facts:SetJustifyH("LEFT")
    card.facts:SetWordWrap(true)

    -- The step after.
    card.divider = Theme.rectangle(card, Theme.colors.divider, "ARTWORK")
    card.divider:SetHeight(1)
    card.nextTag = Theme.text(card, "label", Theme.colors.gold)
    Theme.setText(card.nextTag, L.guidamiNext)
    card.nextTitle = Theme.text(card, "meta", Theme.colors.secondary)
    card.nextTitle:SetJustifyH("LEFT")
    card.nextTitle:SetWordWrap(false)

    -- Actions.
    card.buttons = {
        secondary(Theme.button(card, L.guidamiMap, 80, 22, function()
            actions.map()
        end, true)),
        secondary(Theme.button(card, L.guidamiProfession, 80, 22, function()
            actions.profession()
        end, true)),
        secondary(Theme.button(card, L.guidamiOpenPage, 80, 22, function()
            actions.page()
        end, true)),
    }
    card.mapButton, card.professionButton, card.pageButton = unpack(card.buttons)
    tip(card.mapButton, L.guidamiMapTip)
    tip(card.professionButton, L.guidamiProfessionTip)
    tip(card.pageButton, L.guidamiOpenPageTip)

    -- Resize grip in the lower right corner.
    local grip = CreateFrame("Button", nil, card)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:EnableMouse(true)
    local mark = Theme.rectangle(grip, Theme.colors.gold, "OVERLAY")
    mark:SetSize(6, 2)
    mark:SetPoint("BOTTOMRIGHT", -2, 3)
    local markSide = Theme.rectangle(grip, Theme.colors.gold, "OVERLAY")
    markSide:SetSize(2, 6)
    markSide:SetPoint("BOTTOMRIGHT", -3, 2)
    tip(grip, L.guidamiResize)
    card.grip = grip

    local function savePlace()
        local saved = Guide.saved(ui)
        local x, centerY = card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if not saved or not x or not centerY or not cx or not cy or width <= 0 or height <= 0 then
            return
        end
        local top = card.GetTop and card:GetTop()
        if type(top) ~= "number" then
            top = centerY + (card.shownHeight or 0) / 2
        end
        saved.x = math.max(-0.5, math.min(0.5, (x - cx) / width))
        saved.y = math.max(-0.5, math.min(0.5, (top - cy) / height))
    end
    local function finishDrag()
        if card.dragging then
            card:StopMovingOrSizing()
            card.dragging = false
            savePlace()
            Guide.layout(card)
        end
    end
    local function finishSizing()
        if card.sizing then
            card:StopMovingOrSizing()
            card.sizing = false
            local saved = Guide.saved(ui)
            local width, height = card:GetWidth(), card:GetHeight()
            if saved and type(width) == "number" and type(height) == "number" then
                saved.width = math.floor(math.max(bounds.minWidth, math.min(bounds.maxWidth, width)) + 0.5)
                saved.height =
                    math.floor(math.max(bounds.minHeight, math.min(bounds.maxHeight, height)) + 0.5)
            end
            savePlace()
            Guide.layout(card)
        end
    end
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    header:SetScript("OnDragStop", finishDrag)
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" or button == nil then
            Theme.hideTooltip()
            card.sizing = true
            card:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", finishSizing)
    card:SetScript("OnSizeChanged", function()
        if card.sizing then
            Guide.arrange(card)
        end
    end)
    card:SetScript("OnHide", function()
        finishDrag()
        finishSizing()
    end)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:RegisterEvent("PLAYER_REGEN_DISABLED")
    card:RegisterEvent("PLAYER_REGEN_ENABLED")
    card:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            -- Fights while farming are constant: fade instead of hiding.
            card:SetAlpha(0.45)
        elseif event == "PLAYER_REGEN_ENABLED" then
            card:SetAlpha(1)
        else
            Guide.layout(card)
        end
    end)
    card:Hide()
    return card
end

function Guide.toggleCollapsed(card)
    local saved = Guide.saved(card.ui)
    if saved then
        saved.collapsed = not saved.collapsed or nil
    end
    card.collapsedSession = not card.collapsedSession
    Guide.layout(card)
end

local function collapsed(card)
    local saved = Guide.saved(card.ui)
    if saved then
        return saved.collapsed == true
    end
    return card.collapsedSession == true
end

local function offset(value, extent, size, fallback)
    local limit = math.max(0, (extent - size) / 2)
    local result = number(value, -0.5, 0.5) and value * extent or fallback
    return math.max(-limit, math.min(limit, result))
end

-- Places the window: the saved place, or the default one at the right of
-- the screen, left of the minimap and objective tracker column and below
-- the buffs, where the default interface leaves room.
function Guide.place(card, width, height)
    if card.dragging or card.sizing then
        return
    end
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    width = math.min(width, math.max(1, screenWidth - 16))
    local saved = Guide.saved(card.ui)
    local x = offset(saved and saved.x, screenWidth, width, (screenWidth - width) / 2 - 250)
    local limitTop = screenHeight / 2
    local top = number(saved and saved.y, -0.5, 0.5) and saved.y * screenHeight or limitTop - 230
    top = math.max(-limitTop + height, math.min(limitTop, top))
    card.anchorX, card.anchorY = x, top
    card:ClearAllPoints()
    card:SetPoint("TOP", UIParent, "CENTER", x, top)
end

-- Lays out the content inside the current width; returns the height used.
-- Sections that do not fit the saved height drop in order: the step after,
-- the detail line, then the extra material lines.
function Guide.arrange(card, maximum)
    local width = card:GetWidth()
    width = type(width) == "number" and width > 0 and width or Guide.defaultWidth
    local inner = width - 2 * PAD
    local small = collapsed(card)
    local state = card.state or {}
    card.rankBar:ClearAllPoints()
    card.rankBar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -(HEADER + 1))
    card.rankBar:SetWidth(width - 2)
    Theme.setProgress(card.rankBar, card.rankFraction or 0, width - 2)
    local y = HEADER + 4 + PAD
    if small then
        -- One line: the title beside the icon.
        for _, region in ipairs({
            card.kind,
            card.place,
            card.progress,
            card.facts,
            card.divider,
            card.nextTag,
            card.nextTitle,
            card.grip,
        }) do
            region:Hide()
        end
        for _, row in ipairs(card.lines) do
            row:Hide()
        end
        for _, button in ipairs(card.buttons) do
            button:Hide()
        end
        card.iconFrame:SetSize(22, 22)
        card.iconFrame:ClearAllPoints()
        card.iconFrame:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(HEADER + 8))
        card.title:ClearAllPoints()
        card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + 30, -(HEADER + 11))
        card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(HEADER + 11))
        card.title:SetWordWrap(false)
        Theme.setText(card.title, card.compactTitle or card.fullTitle or "")
        return HEADER + 38
    end
    card.title:SetWordWrap(true)
    Theme.setText(card.title, card.fullTitle or "")
    card.grip:Show()
    -- Kind and place.
    card.kind:ClearAllPoints()
    card.kind:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
    card.place:ClearAllPoints()
    card.place:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    card.place:SetPoint("LEFT", card.kind, "RIGHT", 8, 0)
    card.kind:Show()
    card.place:SetShown(state.place ~= nil and state.place ~= "")
    y = y + 18
    -- Icon and title.
    card.iconFrame:SetSize(ICON, ICON)
    card.iconFrame:ClearAllPoints()
    card.iconFrame:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + ICON + 8, -y)
    card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    local titleHeight = measure(card.title, 16)
    y = y + math.max(ICON, titleHeight) + 8

    local lines, buttons = state.lines or {}, {}
    for _, button in ipairs(card.buttons) do
        if button.available then
            buttons[#buttons + 1] = button
        end
    end
    local actionsHeight = #buttons > 0 and 22 + 8 or 0
    local progressHeight = card.progress.wanted and measure(card.progress, 14) + 6 or 0
    local factsHeight = state.facts and measure(card.facts, 42) + 6 or 0
    local nextHeight = state.next and 1 + 8 + 16 + 6 or 0
    local lineCount = math.min(MAX_LINES, #lines)
    local function total()
        return y + factsHeight + lineCount * 22 + progressHeight + nextHeight + actionsHeight + PAD
    end
    maximum = maximum or math.huge
    if total() > maximum then
        nextHeight = 0
    end
    if total() > maximum then
        progressHeight = 0
    end
    while total() > maximum and lineCount > 1 do
        lineCount = lineCount - 1
    end
    if total() > maximum then
        factsHeight = 0
    end

    card.facts:SetShown(factsHeight > 0)
    if factsHeight > 0 then
        card.facts:ClearAllPoints()
        card.facts:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        card.facts:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
        y = y + factsHeight
    end
    -- Material counts, one bar each.
    for index, row in ipairs(card.lines) do
        row:SetShown(index <= lineCount)
    end
    for index = 1, lineCount do
        local line = lines[index]
        local row = lineRow(card, index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        row:SetWidth(inner)
        row:SetHeight(18)
        Theme.setText(row.name, line.name)
        Theme.setText(row.count, ("%d/%d"):format(line.have, line.need))
        Theme.setProgress(row.bar, line.need > 0 and line.have / line.need or 0, inner)
        row:Show()
        y = y + 22
    end
    card.progress:SetShown(progressHeight > 0)
    if progressHeight > 0 then
        card.progress:ClearAllPoints()
        card.progress:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        card.progress:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
        y = y + progressHeight
    end
    local hasNext = nextHeight > 0
    card.divider:SetShown(hasNext)
    card.nextTag:SetShown(hasNext)
    card.nextTitle:SetShown(hasNext)
    if hasNext then
        card.divider:ClearAllPoints()
        card.divider:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(y + 2))
        card.divider:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(y + 2))
        y = y + 9
        card.nextTag:ClearAllPoints()
        card.nextTag:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(y + 2))
        card.nextTitle:ClearAllPoints()
        card.nextTitle:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + 34, -y)
        card.nextTitle:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
        y = y + 16 + 6
    end
    -- Actions share the row evenly.
    for _, button in ipairs(card.buttons) do
        button:SetShown(button.available == true)
    end
    if #buttons > 0 then
        local gap = 6
        local each = math.floor((inner - gap * (#buttons - 1)) / #buttons)
        for index, button in ipairs(buttons) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + (index - 1) * (each + gap), -(y + 2))
            button:SetSize(each, 22)
        end
        y = y + actionsHeight
    end
    return y + PAD
end

-- Size, place and content together.
function Guide.layout(card)
    if card.sizing then
        return
    end
    local saved = Guide.saved(card.ui)
    local width, height = sizeOf(saved)
    local screenWidth = UIParent:GetWidth()
    if type(screenWidth) == "number" and screenWidth > 0 then
        width = math.min(width, math.max(Guide.bounds.minWidth, screenWidth - 16))
    end
    card:SetWidth(width)
    local arrow = rawget(card.collapse, "icon")
    if type(arrow) == "table" and type(arrow.SetRotation) == "function" then
        arrow:SetRotation(collapsed(card) and 0 or math.pi)
    end
    card.collapse.tooltip = collapsed(card) and L.guidamiExpand or L.guidamiCollapse
    local used = Guide.arrange(card, height)
    card.shownHeight = used
    card:SetHeight(used)
    Guide.place(card, width, used)
end

-- Fills the window from the page's plan and, for the guided Leatherworking
-- batch, its step card (`action`).
function Guide.present(card, state, action, progress)
    card.state = state
    local rank, maximum = state.rank, state.maximum
    Theme.setText(card.heading, state.profession or L.guidamiTitle)
    local hasRank = addon.isInteger(rank, 0, 1000) and addon.isInteger(maximum, 1, 1000)
    Theme.setText(card.rank, hasRank and ("%d/%d"):format(rank, maximum) or "")
    card.rankFraction = hasRank and rank / maximum or 0
    Theme.setText(card.kind, state.kind or "")
    Theme.setText(card.place, state.place or "")
    card.icon:SetTexture(state.icon or action and action.itemIcon:GetTexture())
    local title = state.title or action and action.label:GetText()
    if state.counted then
        progress = nil
    end
    card.fullTitle = title
    Theme.setText(card.title, title)
    local first = state.lines and state.lines[1]
    card.compactTitle = first and ("%s · %d/%d"):format(first.name, first.have, first.need) or title
    Theme.setText(card.progress, progress or "")
    card.progress.wanted = progress ~= nil
    card.progress:SetShown(progress ~= nil)
    Theme.setText(card.facts, state.facts or "")
    local after = state.next
    Theme.setText(
        card.nextTitle,
        after
                and (after.place and after.place ~= "" and ("%s · %s"):format(after.title, after.place) or after.title)
            or ""
    )
    card.mapButton.available = state.map ~= nil and card.actions.canMap()
    card.professionButton.available = state.openProfession == true and card.actions.canOpenProfession()
    card.pageButton.available = true
    Guide.layout(card)
end
