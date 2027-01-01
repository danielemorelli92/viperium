local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Parts, Ways, Diagram = addon.PadParts, addon.DungeonMapWays, addon.DungeonGuideDiagram
local colors, line = Theme.colors, Parts.line
local View, words = addon.PadGuide, L.padGuide

-- The way through a dungeon with the joystick, in two chapters of PadGuide.lua: in
-- words, with the ways to choose from; and on its maps, one at a time and as large as
-- the page, with the stop that LT and RT choose beside it. The stops go on from one
-- map to the next in the order they are walked.

local between, padding, zoom = 28, 22, addon.PadSheet.zoom

-- In words ---------------------------------------------------------------------------

function View:layoutOverview()
    local blocks, guide = self.blocks, self.guide
    if guide.about then
        blocks:text(guide.about)
    end
    if self.active then
        local chosen, routes = self:route()
        if routes then
            blocks:title(L.dungeonMap.route)
            blocks:ways(self:routeCards(routes), chosen, 2, function(id)
                self.routes[self.key], self.place = id, nil
                self:layoutPage()
            end)
        end
    end
    for _, part in ipairs(guide.parts or {}) do
        if part[1] and part[2] then
            blocks:title(part[1])
        end
        for index = 2, #part do
            blocks:step(part[index], index - 1)
        end
    end
    local function list(title, steps, glyph)
        return #steps > 0
                and function()
                    blocks:title(title)
                    for index, step in ipairs(steps) do
                        blocks:step(step, not glyph and index or nil, glyph)
                    end
                end
            or nil
    end
    self:pair(list(L.dungeonGuideRoute, guide.route), list(L.dungeonGuideTips, guide.tips, "watch"))
    blocks:text(L.dungeonGuideSource, true)
end

-- On the maps --------------------------------------------------------------------------

local function partsOf(self)
    local parts = self.guide.parts or {}
    if self.active and #parts == 0 then
        return Ways.maps(self.key), true
    end
    return parts, false
end

function View:hasMaps()
    return partsOf(self)[1] ~= nil
end

local function sentence(text)
    return text and (text:gsub("^%l", string.upper)) or nil
end

-- What a stop says: how to get there, what to mind and the quests that are done there.
local function pointOf(self, part, stop)
    local step, quests, boss = stop.step, {}, nil
    for token in pairs(stop.tokens) do
        boss = boss or type(token) == "number" and select(2, self:source(token)) or nil
    end
    for _, quest in ipairs(part.ways.quests) do
        for _, own in ipairs(step.quests or {}) do
            if own[1] == quest.id then
                quest.told, quests[#quests + 1] = true, quest
            end
        end
    end
    return {
        part = part,
        at = stop.at,
        caption = stop.number and words.stop:format(stop.number)
            or stop.detour and words.detour
            or words.several,
        name = step.title,
        text = sentence(step.way and step.way[1]),
        tip = step.tip,
        quests = quests,
        focus = stop.tokens,
        boss = boss,
    }
end

-- What the guide says of a map without the steps of Seguimi, or where no stop is: its
-- numbers are on the drawing.
local function numbered(part)
    local lines = {}
    for index = 2, #part do
        lines[index - 1] = ("%d. %s"):format(index - 1, part[index])
    end
    return lines[1] and table.concat(lines, "\n") or nil
end

-- Without the steps of Seguimi: what the guide says of the map, then its bosses in the
-- order of the guide.
local function plainPoints(self, part, points, text)
    local own = {
        text and {
            part = part,
            caption = words.map:format(part.index),
            name = part.name or words.chapters.maps,
            text = text,
            quests = {},
        },
    }
    for _, token in ipairs(part.draw.tokens) do
        local group, boss = nil, nil
        if type(token[1]) == "number" then
            group, boss = self:source(token[1])
        end
        if group then
            own[#own + 1] = {
                part = part,
                caption = boss.position and words.plain:format(boss.position) or nil,
                name = boss.name,
                text = addon.DungeonHead.about(boss),
                quests = {},
                focus = { [token[1]] = true },
                boss = boss,
            }
        end
    end
    local function place(point)
        return point.boss and point.boss.position or 0
    end
    table.sort(own, function(a, b)
        return place(a) < place(b)
    end)
    for _, point in ipairs(own) do
        point.at = #points
        points[#points + 1] = point
    end
end

-- Everything that LT and RT go through, each stop once: on the first map that has it.
local function pointsOf(self)
    local points, seen, parts, walk = {}, {}, partsOf(self)
    -- Where the map before this one ends: what has no place of its own follows it.
    local last = 0
    for index, entry in ipairs(parts) do
        -- Its number is said under the name.
        local name = entry[1] and entry[1]:gsub("^%d+ · ", "")
        local part = { index = index, name = name, draw = entry.draw, walk = walk }
        part.ways = self:waysOf(entry.draw)
        local before = #points
        for _, stop in ipairs(part.ways and part.ways.stops or {}) do
            if not seen[stop.at] then
                seen[stop.at], points[#points + 1] = true, pointOf(self, part, stop)
            end
        end
        if not part.ways then
            plainPoints(self, part, points, numbered(entry))
        end
        for position = before + 1, #points do
            last = math.max(last, points[position].at)
        end
        local rest = {}
        for _, quest in ipairs(part.ways and part.ways.quests or {}) do
            rest[#rest + 1] = not quest.told and quest or nil
        end
        if #rest > 0 or #points == before then
            points[#points + 1] = {
                part = part,
                at = last + 0.5,
                caption = #rest > 0 and words.quests or words.map:format(index),
                text = #rest == 0 and numbered(entry) or nil,
                name = part.name or words.chapters.maps,
                quests = rest,
            }
        end
    end
    for index, point in ipairs(points) do
        point.order = index
    end
    table.sort(points, function(a, b)
        return a.at == b.at and a.order < b.order or a.at < b.at
    end)
    return points, #parts
end

local function build(self)
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetPoint("BOTTOMRIGHT")
    self.mapPane = pane
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetScale(zoom)
    holder:SetPoint("TOPLEFT")
    holder:SetSize(1, 1)
    self.diagram = Diagram.new(holder)
    self.diagram.pane:SetPoint("TOPLEFT")
    -- Its blocks are only the meaning of the signs, under the map.
    self.signs = addon.GuideBlocks.new(self.core, holder)
    local panel = CreateFrame("Frame", nil, pane)
    Theme.roundGround(panel, colors.surface)
    panel:SetPoint("TOPRIGHT")
    self.panel = panel
    self.bar = Parts.names(panel, self.core.platform, 46, function(index)
        self.place = index
        self:layoutPage()
    end)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPLEFT", padding, -10)
    panel.name = line(panel, "padHead", colors.goldTitle)
    panel.name:SetPoint("TOPLEFT", padding, -66)
    panel.text = line(panel, "padBody", colors.text)
    panel.text:SetPoint("TOPLEFT", padding, -98)
    panel.text:SetWordWrap(true)
    panel.text:SetSpacing(3)
    self.fight = Theme.actionButton(panel, "secondary", words.boss, 100, function()
        self.chapter, self.from = "do", self.chosen
        self:choose(self.point.boss)
    end, Parts.button)
    Theme.buttonFont(self.fight, "padBody")
    self.lead = Parts.signed(panel, "primary", "PAD3", function()
        self.sheet.onGold()
    end)
    self.lead:SetPoint("BOTTOMLEFT", padding, padding)
    self.light = {}
end

function View:showMaps(shown)
    if shown and not self.mapPane then
        build(self)
    end
    if self.mapPane then
        self.mapPane:SetShown(shown)
    end
    self.sheet.scroll:SetShown(not shown)
    if shown then
        self.sheet.fade:Hide()
    end
end

local function said(point)
    local lines = { point.text, point.tip }
    if not point.text then
        lines = { point.tip }
    end
    if point.quests[1] then
        lines[#lines + 1] = Theme.colored(words.here, colors.goldTitle)
        for _, quest in ipairs(point.quests) do
            lines[#lines + 1] = quest.title
                .. ": "
                .. quest.about
                .. (quest.count and " · " .. quest.count or "")
        end
    end
    -- A stop whose place is clear from the drawing alone.
    return lines[1] and table.concat(lines, "\n\n") or words.marked
end

-- A light under the tokens of the chosen stop, and the other bosses stand back.
local function light(self, draw, focus)
    local count = 0
    for _, token in ipairs(draw.tokens) do
        if focus[token.task or token[1]] then
            count = count + 1
            local disc = self.light[count]
                or Theme.disc(self.diagram.middle, 74, colors.goldBright, "ARTWORK", 7)
            self.light[count] = disc
            disc:SetAlpha(0.3)
            self.diagram:place(disc, token[2], token[3])
            disc:Show()
        end
    end
    for index = count + 1, #self.light do
        self.light[index]:Hide()
    end
end

function View:layoutMaps()
    local sheet, points, many = self.sheet, pointsOf(self)
    self.place = math.max(1, math.min(self.place or 1, #points))
    local point = points[self.place]
    local part, pane, panel = point.part, self.mapPane, self.panel
    self.point = point
    local top = sheet:head({
        title = part.name or words.chapters.maps,
        text = many > 1 and words.of:format(part.index, many) or self.chosen.name,
        subject = addon.Art.dungeonSubject(self.key),
    })
    -- What X does stands in the panel: the map has the whole height.
    self:answer(self.chosen)
    local gold = sheet.gold:IsShown() and sheet.gold.label:GetText() or nil
    sheet.gold:Hide()
    pane:SetPoint("TOPLEFT", 0, -top)
    local room = sheet.height - top - 12
    pane:SetHeight(room)
    -- As large as the height leaves, with its words under it.
    local drawing = setmetatable(
        { ways = part.ways or nil, walk = part.walk or nil },
        { __index = part.draw }
    )
    drawing.focus = point.focus
    local wide = sheet.width * 0.62 / zoom
    local tall = (room - 34) / zoom
    local width =
        math.floor(math.min(wide, tall * Diagram.canvas[1] / (part.draw.height or Diagram.canvas[2])))
    local height = self.diagram:set(self.core.platform, drawing, width, nil, function(id)
        return (self:source(id))
    end)
    light(self, part.draw, point.focus or {})
    self.signs:begin(width, 0)
    self.signs.y = height + 8
    if part.ways then
        self.signs:legend(part.ways)
    end
    self.signs:finish()
    local side = math.floor(sheet.width - width * zoom - between)
    panel:SetSize(side, room)
    local names = {}
    for index, entry in ipairs(points) do
        names[index] = { index, entry.caption or entry.name }
    end
    self.bar:set(names, self.place, side - 2 * padding)
    addon.PadFacts.fit(panel.name, point.name, side - 2 * padding)
    Parts.write(self.core.platform, self.lead, gold)
    self.lead:SetWidth(side - 2 * padding)
    local low = padding + (gold and Parts.button + 10 or 0)
    self.fight:SetPoint("BOTTOMLEFT", padding, low)
    self.fight:SetWidth(side - 2 * padding)
    self.fight:SetShown(point.boss ~= nil)
    low = low + (point.boss and Parts.button + 10 or 0)
    -- The words go down to the buttons: smaller when they are many.
    panel.text:SetWidth(side - 2 * padding)
    Theme.font(panel.text, "padBody")
    Theme.setText(panel.text, said(point))
    if (panel.text:GetStringHeight() or 0) > room - 98 - low then
        Theme.font(panel.text, "padNote")
    end
end
