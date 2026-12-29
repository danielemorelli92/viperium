local _, addon = ...
-- What the Guidami window shows of a step, from the top down: the kind, the
-- title, what is in the bags, the materials, the facts, the map, the step after
-- and the buttons. Every kind of step uses the same places for the same things.
local L, Theme, Window, Guide = addon.L, addon.Theme, addon.GuideWindow, addon.GuidamiFrame

local HEADER, PAD, ICON = Window.header, 12, 36
local MAX_LINES = 6
local BUTTON, BUTTON_GAP = 26, 6
local MAP = 104
local ROW, DETAIL_ROW, ROW_ICON = 24, 34, 20

local function measure(region, fallback)
    local value = region and type(region.GetStringHeight) == "function" and region:GetStringHeight()
    return type(value) == "number" and value > 0 and value or fallback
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

-- Puts a region at the left side of the window, `y` below its top; `across`
-- stretches it to the right side.
local function put(region, card, y, across)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
    if across then
        region:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    end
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

-- Writes these facts at the width of the window and measures them.
local function measureFacts(card, content, facts)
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
    names = math.min(names, math.floor(content.inner / 2))
    for index, fact in ipairs(facts) do
        local value = card.facts[index].value
        value:ClearAllPoints()
        value:SetWidth(type(fact) == "table" and content.inner - names or content.inner)
        heights[index] = measure(value, 14) + 4
        all = all + heights[index]
    end
    content.facts, content.factNames, content.factHeights = facts, names, heights
    content.factsHeight = all > 0 and all + 4 or 0
end

local function measureNext(card, content, state)
    content.nextLeft = PAD + math.ceil(Theme.textWidth(card.nextTag)) + 10
    content.nextText = content.nextLeft + (card.nextTexture and 22 or 0)
    content.nextHeight = 0
    if state.next then
        card.nextTitle:ClearAllPoints()
        card.nextTitle:SetWidth(content.inner + PAD - content.nextText)
        content.nextHeight = 9 + math.max(16, measure(card.nextTitle, 16)) + 6
    end
end

-- The parts under the title and the height that each one takes.
local function measureContent(card, state, inner)
    local content = { inner = inner, lines = state.lines or {}, buttons = {} }
    for _, button in ipairs(card.buttons) do
        if button.available then
            content.buttons[#content.buttons + 1] = button
        end
    end
    content.rows = buttonRows(content.buttons, inner)
    content.actionsHeight = #content.rows > 0 and #content.rows * (BUTTON + BUTTON_GAP) + 2 or 0
    content.goalHeight = state.goal and 22 + 8 or 0
    content.lineCount = math.min(MAX_LINES, #content.lines)
    -- The map says the zone: the row with its name goes.
    content.mapHeight = drawPlace(card, state, inner) and MAP + 8 or 0
    local facts = state.facts or {}
    measureFacts(card, content, content.mapHeight > 0 and withoutZone(facts) or facts)
    measureNext(card, content, state)
    return content
end

local function linesHeight(content)
    local height = content.lineCount > 0 and 18 + 4 or 0
    for index = 1, content.lineCount do
        height = height + (content.lines[index].detail and DETAIL_ROW or ROW)
    end
    return height
end

-- What does not fit the saved height drops in order: the map, the step after,
-- the last materials, the facts, then all the materials.
local function dropContent(card, content, state, room)
    local function tooTall()
        return content.mapHeight
                + content.goalHeight
                + linesHeight(content)
                + content.factsHeight
                + content.nextHeight
                + content.actionsHeight
            > room
    end
    if content.mapHeight > 0 and tooTall() then
        content.mapHeight = 0
        measureFacts(card, content, state.facts or {})
    end
    if tooTall() then
        content.nextHeight = 0
    end
    while tooTall() and content.lineCount > 1 do
        content.lineCount = content.lineCount - 1
    end
    if tooTall() then
        content.factsHeight = 0
    end
    if tooTall() then
        content.lineCount = 0
    end
end

-- One line under the header: the title beside the icon.
local function arrangeCollapsed(card, stepTop, color)
    hideDetails(card)
    card.kind:Hide()
    card.place:Hide()
    card.grip:Hide()
    for _, button in ipairs(card.buttons) do
        button:Hide()
    end
    card.iconFrame:SetSize(22, 22)
    put(card.iconFrame, card, HEADER + 13)
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + 30, -(HEADER + 16))
    card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(HEADER + 16))
    card.title:SetWordWrap(false)
    Theme.setText(card.title, card.fullTitle or "")
    Window.placeStep(card, stepTop, HEADER + 41, color)
    return HEADER + 42
end

-- The kind, the place, the icon and the title. These functions return the y
-- where the next part begins.
local function arrangeStep(card, stepTop, color)
    local y = stepTop + 9
    card.title:SetWordWrap(true)
    Theme.setText(card.title, card.fullTitle or "")
    card.grip:Show()
    put(card.kind, card, y)
    card.place:ClearAllPoints()
    card.place:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    card.place:SetPoint("LEFT", card.kind, "RIGHT", 8, 0)
    card.kind:Show()
    card.place:SetShown(card.placeWanted == true)
    y = y + 18
    card.iconFrame:SetSize(ICON, ICON)
    put(card.iconFrame, card, y)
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
    return y + 10
end

local function arrangeGoal(card, content, goal, y)
    if content.goalHeight == 0 then
        return y
    end
    put(card.goal, card, y)
    card.goal:SetWidth(content.inner)
    Theme.setText(card.goal.count, ("%d/%d"):format(goal.have, goal.need))
    Theme.setProgress(card.goal.bar, goal.need > 0 and goal.have / goal.need or 0, content.inner)
    card.goal:Show()
    return y + content.goalHeight
end

local function arrangeLines(card, content, y)
    local lines, count = content.lines, content.lineCount
    if count == 0 then
        return y
    end
    put(card.linesTitle, card, y)
    card.linesTitle:Show()
    card.linesMore:ClearAllPoints()
    card.linesMore:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    Theme.setText(card.linesMore, L.guidamiMore:format(#lines - count))
    card.linesMore:SetShown(count < #lines)
    y = y + 18
    for index = 1, count do
        local row = fillLine(card, index, lines[index])
        local height = lines[index].detail and DETAIL_ROW or ROW
        put(row, card, y)
        row:SetSize(content.inner, height)
        row:Show()
        y = y + height
    end
    return y + 4
end

local function arrangeFacts(card, content, y)
    if content.factsHeight == 0 then
        return y
    end
    for index, fact in ipairs(content.facts) do
        local row, pair = card.facts[index], type(fact) == "table"
        put(row.label, card, y)
        row.label:SetShown(pair)
        row.value:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + (pair and content.factNames or 0), -y)
        row.value:Show()
        y = y + content.factHeights[index]
    end
    return y + 4
end

local function arrangeMap(card, content, y)
    if content.mapHeight > 0 then
        put(card.band, card, y)
        card.band:Show()
    end
    return y + content.mapHeight
end

local function arrangeNext(card, content, y)
    if content.nextHeight == 0 then
        return y
    end
    put(card.divider, card, y + 1, true)
    card.divider:Show()
    local top = y + 9
    put(card.nextTag, card, top + 2)
    card.nextTag:Show()
    if card.nextTexture then
        card.nextIcon:SetTexture(card.nextTexture)
        card.nextIcon:ClearAllPoints()
        card.nextIcon:SetPoint("TOPLEFT", card, "TOPLEFT", content.nextLeft, -top)
        card.nextIcon:Show()
    end
    card.nextTitle:SetPoint("TOPLEFT", card, "TOPLEFT", content.nextText, -(top + 2))
    card.nextTitle:Show()
    return y + content.nextHeight
end

-- The buttons share the row evenly; the first one is the main one, unless only
-- the page is left to open.
local function arrangeActions(card, content, y)
    for _, button in ipairs(card.buttons) do
        button:SetShown(button.available == true)
    end
    local main = content.buttons[1]
    for line, row in ipairs(content.rows) do
        local top = y + 2 + (line - 1) * (BUTTON + BUTTON_GAP)
        Window.placeActions(card, row, PAD, top, content.inner, main ~= card.pageButton and main or nil)
    end
    return y + content.actionsHeight
end

--- Lays out the content inside the current width and, when there is a
--- `maximum`, inside that height; returns the height used.
function Guide.arrange(card, maximum)
    local width = card:GetWidth()
    width = type(width) == "number" and width > 0 and width or Guide.defaultWidth
    local state = card.state or {}
    Window.setProgress(card, card.rankFraction or 0, 1, width, true)
    Window.setPicture(card, { addon.Art.professionPicture(state.skill) }, width)
    local color = Theme.colors[card.tone] or Theme.colors.gold
    local stepTop = HEADER + 1 + Window.progress
    if Guide.collapsed(card) then
        return arrangeCollapsed(card, stepTop, color)
    end
    local y = arrangeStep(card, stepTop, color)
    hideDetails(card)
    local content = measureContent(card, state, width - 2 * PAD)
    dropContent(card, content, state, (maximum or math.huge) - y - PAD)
    y = arrangeGoal(card, content, state.goal, y)
    y = arrangeLines(card, content, y)
    y = arrangeFacts(card, content, y)
    y = arrangeMap(card, content, y)
    y = arrangeNext(card, content, y)
    return arrangeActions(card, content, y) + PAD
end
