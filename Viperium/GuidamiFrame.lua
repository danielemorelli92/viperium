local _, addon = ...
local L, Theme, Window = addon.L, addon.Theme, addon.GuideWindow

-- Guidami: the follow-along window of a profession path, shown while the
-- guide runs and the Professioni page is closed. One step at a time, like a
-- guide addon's step window: the profession and its rank, the current step
-- (kind, place, icon, a short title, what is already in the bags, the
-- materials with their icons, seller or zone or price in two columns), the
-- step after and compact actions (map, profession window, full path). Every
-- kind of step uses the same places for the same things. The player moves it
-- by its header, resizes it from the corner and collapses it to one line;
-- placement, size and state are saved per character (private record).
-- The window only presents RewardRecipeMaterialsView's plan (guidamiState
-- and the step card), it never plans or acts on its own.
local Guide = {}
addon.GuidamiFrame = Guide

local HEADER, PAD, ICON = Window.header, 12, 36
Guide.bounds = { minWidth = 240, maxWidth = 460, minHeight = 96, maxHeight = 560 }
Guide.defaultWidth, Guide.defaultHeight = 290, 420
local MAX_LINES = 6
local BUTTON_GAP = 6
local MAP = 104
local ROW, DETAIL_ROW, ROW_ICON = 24, 34, 20
-- The colour of the kind of step; gold for the ones not listed.
local tones = { gather = "successText", skinning_skillup = "successText", purchase = "sky" }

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

-- The buttons of the window in rows: side by side, the last one below when
-- their captions do not fit.
local function buttonRows(buttons, inner)
    local widest = 0
    for _, button in ipairs(buttons) do
        widest = math.max(widest, math.ceil(Theme.textWidth(button.label)) + 10)
    end
    if #buttons > 1 and widest * #buttons + BUTTON_GAP * (#buttons - 1) > inner then
        return { { unpack(buttons, 1, #buttons - 1) }, { buttons[#buttons] } }
    end
    return #buttons > 0 and { buttons } or {}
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

-- A material: icon with the tooltip of the item, name, bags/needed.
local function lineRow(card, index)
    local row = card.lines[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, card)
    row:EnableMouse(true)
    addon.Widgets.itemIcon(row, ROW_ICON, 0)
    row.count = Theme.text(row, "body", Theme.colors.text)
    row.count:SetPoint("TOPRIGHT", 0, -3)
    row.count:SetJustifyH("RIGHT")
    row.name = Theme.text(row, "body", Theme.colors.text)
    row.name:SetPoint("TOPLEFT", ROW_ICON + 8, -3)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
    row.name:SetWordWrap(false)
    row.detail = Theme.text(row, "meta", Theme.colors.muted)
    row.detail:SetPoint("TOPLEFT", ROW_ICON + 8, -19)
    row.detail:SetPoint("RIGHT", 0, 0)
    row.detail:SetWordWrap(false)
    card.lines[index] = row
    return row
end

-- A fact: its name on the left and the value beside it, or a sentence.
local function factRow(card, index)
    local row = card.facts[index]
    if row then
        return row
    end
    row = { label = Theme.text(card, "meta", Theme.colors.muted) }
    row.value = Theme.text(card, "meta", Theme.colors.text)
    row.value:SetWordWrap(true)
    card.facts[index] = row
    return row
end

-- Builds the window once. `actions` = { stop, map, profession, page }.
function Guide.create(ui, actions)
    local card = CreateFrame("Frame", nil, UIParent)
    card.ui, card.actions, card.lines, card.facts = ui, actions, {}, {}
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
    Window.ground(card)
    -- Header: the drag handle, with the profession, its rank and the controls.
    local header = Window.addHeader(card, {
        icon = "crafting",
        move = L.guidamiMove,
        closeTip = L.guidamiStop,
        close = function()
            actions.stop()
        end,
        collapseTip = L.guidamiCollapse,
        collapse = function()
            Guide.toggleCollapsed(card)
        end,
    })
    card.rank = card.count
    Window.addStep(card)
    Window.addMap(card)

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
    card.title = Theme.text(card, "panel", Theme.colors.goldBright)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(true)

    -- How much of the item of the step is in the bags.
    card.goal = CreateFrame("Frame", nil, card)
    card.goal:SetHeight(22)
    card.goal.name = Theme.text(card.goal, "meta", Theme.colors.muted)
    card.goal.name:SetPoint("TOPLEFT", 0, 0)
    Theme.setText(card.goal.name, L.guidamiBags)
    card.goal.count = Theme.text(card.goal, "meta", Theme.colors.text)
    card.goal.count:SetPoint("TOPRIGHT", 0, 0)
    card.goal.count:SetJustifyH("RIGHT")
    card.goal.bar = Theme.progress(card.goal, 6, Theme.colors.gold)
    card.goal.bar:SetPoint("BOTTOMLEFT", 0, 0)
    card.goal.bar:SetPoint("BOTTOMRIGHT", 0, 0)

    -- The materials.
    card.linesTitle = Theme.text(card, "label", Theme.colors.gold)
    card.linesMore = Theme.text(card, "label", Theme.colors.muted)
    card.linesMore:SetJustifyH("RIGHT")

    -- The step after.
    card.divider = Theme.rectangle(card, Theme.colors.divider, "ARTWORK")
    card.divider:SetHeight(1)
    card.nextTag = Theme.text(card, "label", Theme.colors.gold)
    Theme.setText(card.nextTag, L.guidamiNext)
    card.nextIcon = card:CreateTexture(nil, "ARTWORK")
    card.nextIcon:SetSize(16, 16)
    card.nextTitle = Theme.text(card, "meta", Theme.colors.secondary)
    card.nextTitle:SetJustifyH("LEFT")
    card.nextTitle:SetWordWrap(true)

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
    card.mapButton:SetScript("OnEnter", function(self)
        Theme.showTooltip(self, card.exact and L.guidamiGoTip or L.guidamiMapTip)
    end)
    card.mapButton:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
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

-- Hides everything below the title.
local function hideDetails(card)
    for _, region in ipairs({
        card.band,
        card.goal,
        card.linesTitle,
        card.linesMore,
        card.divider,
        card.nextTag,
        card.nextIcon,
        card.nextTitle,
    }) do
        region:Hide()
    end
    for _, row in ipairs(card.lines) do
        row:Hide()
    end
    for _, row in ipairs(card.facts) do
        row.label:Hide()
        row.value:Hide()
    end
end

-- Writes the facts at the width of the window; returns the width of their
-- names, the height of each one and that of all.
local function measureFacts(card, facts, inner)
    local names, heights, all = 0, {}, 0
    for index, fact in ipairs(facts) do
        local row = factRow(card, index)
        local pair = type(fact) == "table"
        Theme.setText(row.label, pair and fact[1] or "")
        Theme.setText(row.value, pair and fact[2] or fact)
        row.value:SetTextColor(unpack(pair and Theme.colors.text or Theme.colors.secondary))
        if pair then
            names = math.max(names, math.ceil(Theme.textWidth(row.label)) + 12)
        end
    end
    names = math.min(names, math.floor(inner / 2))
    for index, fact in ipairs(facts) do
        local value = card.facts[index].value
        value:ClearAllPoints()
        value:SetWidth(type(fact) == "table" and inner - names or inner)
        heights[index] = measure(value, 14) + 4
        all = all + heights[index]
    end
    return names, heights, all > 0 and all + 4 or 0
end

-- The exact place of the step on its zone, when the client draws it.
local function drawPlace(card, state, inner)
    local map = state.map
    if not (map and map.map and map.x and map.y) then
        return false
    end
    return Window.drawMap(card, card.ui.core.platform, map, state.place, inner, MAP)
end

local function withoutZone(facts)
    local result = {}
    for _, fact in ipairs(facts) do
        if type(fact) ~= "table" or fact[1] ~= L.guidamiFacts.zone then
            result[#result + 1] = fact
        end
    end
    return result
end

local function fillLine(card, index, line)
    local row = lineRow(card, index)
    addon.Widgets.setItem(row, line.id)
    row.itemIcon:ClearAllPoints()
    row.itemIcon:SetPoint("TOPLEFT", 0, line.detail and -5 or -1)
    Theme.setText(row.name, line.name)
    local known = type(line.have) == "number"
    local enough = known and line.have >= line.need
    Theme.setText(
        row.count,
        known and ("%d/%d"):format(math.min(line.have, line.need), line.need) or ("× %d"):format(line.need)
    )
    row.count:SetTextColor(unpack(enough and Theme.colors.successText or Theme.colors.text))
    Theme.setText(row.detail, line.detail or "")
    row.detail:SetShown(line.detail ~= nil)
    return row
end

-- Lays out the content inside the current width; returns the height used.
-- Sections that do not fit the saved height drop in order: the map, the step after,
-- the last materials, the facts, then all the materials.
function Guide.arrange(card, maximum)
    local width = card:GetWidth()
    width = type(width) == "number" and width > 0 and width or Guide.defaultWidth
    local inner = width - 2 * PAD
    local small = collapsed(card)
    local state = card.state or {}
    Window.setProgress(card, card.rankFraction or 0, 1, width, true)
    Window.setPicture(card, { addon.Art.professionPicture(state.skill) }, width)
    local color = Theme.colors[tones[state.action]] or Theme.colors.gold
    local stepTop = HEADER + 1 + Window.progress
    local y = stepTop + 9
    if small then
        -- One line: the title beside the icon.
        hideDetails(card)
        card.kind:Hide()
        card.place:Hide()
        card.grip:Hide()
        for _, button in ipairs(card.buttons) do
            button:Hide()
        end
        card.iconFrame:SetSize(22, 22)
        card.iconFrame:ClearAllPoints()
        card.iconFrame:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(HEADER + 13))
        card.title:ClearAllPoints()
        card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + 30, -(HEADER + 16))
        card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(HEADER + 16))
        card.title:SetWordWrap(false)
        Theme.setText(card.title, card.fullTitle or "")
        Window.placeStep(card, stepTop, HEADER + 41, color)
        return HEADER + 42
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
    card.place:SetShown(card.placeWanted == true)
    y = y + 18
    -- Icon and title.
    card.iconFrame:SetSize(ICON, ICON)
    card.iconFrame:ClearAllPoints()
    card.iconFrame:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + ICON + 8, -y)
    card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    local titleHeight = measure(card.title, 16)
    -- A title of one line stands in the middle of its icon.
    if titleHeight < ICON - 8 then
        local drop = y + math.floor((ICON - titleHeight) / 2)
        card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + ICON + 8, -drop)
        card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -drop)
    end
    y = y + math.max(ICON, titleHeight) + 10
    Window.placeStep(card, stepTop, y, color)
    y = y + 10

    hideDetails(card)
    local lines, facts, buttons = state.lines or {}, state.facts or {}, {}
    for _, button in ipairs(card.buttons) do
        if button.available then
            buttons[#buttons + 1] = button
        end
    end
    local rows = buttonRows(buttons, inner)
    local actionsHeight = #rows > 0 and #rows * (26 + BUTTON_GAP) + 2 or 0
    local goalHeight = state.goal and 22 + 8 or 0
    -- The map says the zone: the row with its name goes.
    local mapHeight = drawPlace(card, state, inner) and MAP + 8 or 0
    local allFacts = facts
    if mapHeight > 0 then
        facts = withoutZone(facts)
    end
    local names, factHeights, factsHeight = measureFacts(card, facts, inner)
    local nextLeft = PAD + math.ceil(Theme.textWidth(card.nextTag)) + 10
    local nextText = nextLeft + (card.nextTexture and 22 or 0)
    local nextHeight = 0
    if state.next then
        card.nextTitle:ClearAllPoints()
        card.nextTitle:SetWidth(width - PAD - nextText)
        nextHeight = 9 + math.max(16, measure(card.nextTitle, 16)) + 6
    end
    local lineCount = math.min(MAX_LINES, #lines)
    local function linesHeight()
        local height = lineCount > 0 and 18 + 4 or 0
        for index = 1, lineCount do
            height = height + (lines[index].detail and DETAIL_ROW or ROW)
        end
        return height
    end
    local function tooTall()
        return y + mapHeight + goalHeight + linesHeight() + factsHeight + nextHeight + actionsHeight + PAD
            > (maximum or math.huge)
    end
    if mapHeight > 0 and tooTall() then
        mapHeight, facts = 0, allFacts
        names, factHeights, factsHeight = measureFacts(card, facts, inner)
    end
    if tooTall() then
        nextHeight = 0
    end
    while tooTall() and lineCount > 1 do
        lineCount = lineCount - 1
    end
    if tooTall() then
        factsHeight = 0
    end
    if tooTall() then
        lineCount = 0
    end

    if goalHeight > 0 then
        local goal = state.goal
        card.goal:ClearAllPoints()
        card.goal:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        card.goal:SetWidth(inner)
        Theme.setText(card.goal.count, ("%d/%d"):format(goal.have, goal.need))
        Theme.setProgress(card.goal.bar, goal.need > 0 and goal.have / goal.need or 0, inner)
        card.goal:Show()
        y = y + goalHeight
    end
    if lineCount > 0 then
        card.linesTitle:ClearAllPoints()
        card.linesTitle:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        card.linesTitle:Show()
        card.linesMore:ClearAllPoints()
        card.linesMore:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
        Theme.setText(card.linesMore, L.guidamiMore:format(#lines - lineCount))
        card.linesMore:SetShown(lineCount < #lines)
        y = y + 18
        for index = 1, lineCount do
            local row = fillLine(card, index, lines[index])
            local height = lines[index].detail and DETAIL_ROW or ROW
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
            row:SetSize(inner, height)
            row:Show()
            y = y + height
        end
        y = y + 4
    end
    if factsHeight > 0 then
        for index, fact in ipairs(facts) do
            local row, pair = card.facts[index], type(fact) == "table"
            row.label:ClearAllPoints()
            row.label:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
            row.label:SetShown(pair)
            row.value:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + (pair and names or 0), -y)
            row.value:Show()
            y = y + factHeights[index]
        end
        y = y + 4
    end
    if mapHeight > 0 then
        card.band:ClearAllPoints()
        card.band:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        card.band:Show()
        y = y + mapHeight
    end
    if nextHeight > 0 then
        card.divider:ClearAllPoints()
        card.divider:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(y + 1))
        card.divider:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(y + 1))
        card.divider:Show()
        local top = y + 9
        card.nextTag:ClearAllPoints()
        card.nextTag:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(top + 2))
        card.nextTag:Show()
        if card.nextTexture then
            card.nextIcon:SetTexture(card.nextTexture)
            card.nextIcon:ClearAllPoints()
            card.nextIcon:SetPoint("TOPLEFT", card, "TOPLEFT", nextLeft, -top)
            card.nextIcon:Show()
        end
        card.nextTitle:SetPoint("TOPLEFT", card, "TOPLEFT", nextText, -(top + 2))
        card.nextTitle:Show()
        y = y + nextHeight
    end
    -- Actions share the row evenly.
    for _, button in ipairs(card.buttons) do
        button:SetShown(button.available == true)
    end
    for line, row in ipairs(rows) do
        local top = y + 2 + (line - 1) * (26 + BUTTON_GAP)
        Window.placeActions(card, row, PAD, top, inner, buttons[1] ~= card.pageButton and buttons[1] or nil)
    end
    y = y + actionsHeight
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
-- batch, its step card (`action`). `state` has the `kind` of step and its `action`,
-- `title`, `place`, `goal` { have, need }, `lines` { id, name, have, need,
-- detail } under `linesTitle`, `facts` ({ name, value } or sentences) and
-- `next` { title, item }.
function Guide.present(card, state, action)
    card.state = state
    local rank, maximum = state.rank, state.maximum
    Theme.setText(card.heading, state.profession or L.guidamiTitle)
    local hasRank = addon.isInteger(rank, 0, 1000) and addon.isInteger(maximum, 1, 1000)
    Theme.setText(card.rank, hasRank and ("%d/%d"):format(rank, maximum) or "")
    card.rankFraction = hasRank and rank / maximum or 0
    Theme.setText(card.kind, state.kind or "")
    card.kind:SetTextColor(unpack(Theme.colors[tones[state.action]] or Theme.colors.goldTitle))
    card.icon:SetTexture(state.icon or action and action.itemIcon:GetTexture())
    local title = state.title or action and action.label:GetText() or ""
    card.fullTitle = title
    Theme.setText(card.title, title)
    -- The place is written once: beside the kind only when nothing else says it.
    local place = state.place or ""
    local told = place == "" or title:find(place, 1, true)
    for _, fact in ipairs(state.facts or {}) do
        told = told or (type(fact) == "table" and fact[2] or fact):find(place, 1, true)
    end
    card.placeWanted = not told
    Theme.setText(card.place, place)
    Theme.setText(card.linesTitle, state.linesTitle or L.guidamiMaterials)
    local after = state.next
    card.nextTexture = after and after.item and addon.Widgets.itemTexture(after.item) or nil
    Theme.setText(card.nextTitle, after and after.title or "")
    card.mapButton.available = state.map ~= nil and card.actions.canMap()
    -- An exact place gets the arrow too, a zone only its map.
    card.exact = state.map ~= nil and (state.map.x ~= nil or state.map.quest ~= nil)
    card.mapButton:SetText(card.exact and L.guidamiGo or L.guidamiMap)
    card.professionButton.available = state.openProfession == true and card.actions.canOpenProfession()
    card.pageButton.available = true
    Guide.layout(card)
end
