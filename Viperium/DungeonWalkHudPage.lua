local _, addon = ...
-- What the window of Seguimi shows now: the way to the next boss with its map, the
-- strategy of a boss, the ways to choose from or the list of the steps, and the
-- buttons at the foot.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.dungeonWalk
local Window = addon.GuideWindow
local Walk, Guide, Diagram = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonGuideDiagram
local Hud = addon.DungeonWalkHud
local PAD, FACE = Hud.pad, Hud.face
local HEADER, ROW = Window.header, 28
local ABILITIES = 4
-- Between the map and the words beside it.
local GUTTER = 14

local function abilityRow(card, index)
    local row = card.abilities[index]
    if not row then
        row = CreateFrame("Frame", nil, card)
        row:SetHeight(ROW)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT")
        row.chip = Theme.chip(row, "grey")
        row.chip:SetPoint("RIGHT")
        row.name = Theme.text(row, "meta", colors.text)
        row.name:SetPoint("LEFT", 28, 0)
        row.name:SetPoint("RIGHT", row.chip, "LEFT", -6, 0)
        row.name:SetWordWrap(false)
        Theme.hint(row, function(control)
            return control.title, { control.advice }
        end)
        card.abilities[index] = row
    end
    return row
end

-- A row that can be clicked: a name, what is on its right and, in the choice of
-- the way, a line below.
local function choiceRow(list, card, index)
    local row = list[index]
    if not row then
        row = Theme.surface(card, function(control)
            control.action()
        end)
        Theme.roundSurface(row)
        row.sign = Theme.icon(row, "check", 12, colors.successText)
        row.sign:SetPoint("LEFT", 6, 0)
        row.name = Theme.text(row, "meta", colors.text)
        row.name:SetWordWrap(false)
        row.right = Theme.text(row, "meta", colors.goldTitle)
        row.right:SetPoint("RIGHT", -8, 0)
        row.right:SetJustifyH("RIGHT")
        row.about = Theme.text(row, "meta", colors.secondary)
        row.about:SetWordWrap(true)
        Theme.hint(row, function(control)
            return control.tooltip
        end)
        list[index] = row
    end
    row.sign:Hide()
    row.about:Hide()
    row.tooltip = nil
    Theme.setText(row.right, "")
    row.name:ClearAllPoints()
    row:Show()
    return row
end

-- The phases of a boss, the one shown in evidence, with its name below. The
-- client does not say which one the fight is in: a click chooses it.
function Hud:phaseButtons(phases, y)
    local card, shown = self.card, {}
    for index in ipairs(phases) do
        local control = card.phases[index]
        if not control then
            control = Hud.button(card, texts.phase:format(index), texts.phaseTip, function()
                self.phase = index
                self:refresh()
            end)
            card.phases[index] = control
        end
        Window.styleTab(control, self.phase == index)
        shown[index] = control
    end
    y = self:placeButtons(y, shown) + 6
    return y + self:write(card.phase, phases[self.phase].title, y) + 6
end

-- What to look out for in a phase: its own abilities, then those of the whole
-- fight.
local function phaseAbilities(guide, phase)
    local list = addon.copy(phase.abilities)
    for _, ability in ipairs(guide.common) do
        list[#list + 1] = ability
    end
    return list
end

-- The phase of the fight shown and what to look out for in it; nil without a guide.
local function stage(self, boss)
    local guide = Guide.boss(self.key, boss[1])
    if guide and self.phaseOf ~= boss[1] then
        self.phaseOf, self.phase = boss[1], 1
    end
    return guide, guide and guide.phases and guide.phases[self.phase]
end

-- Where everyone stands; returns the height it takes.
function Hud:sketch(boss, y)
    local guide, phase = stage(self, boss)
    if not guide then
        return 0
    end
    local drawing = phase and phase.draw or guide.draw or Diagram.scenes[guide.plan]
    -- Taller than on the page: the labels do not shrink with the drawing.
    local least = math.max(230, 126 * 530 / self.inner)
    drawing = setmetatable({ height = math.max(least, drawing.height or 0) }, { __index = drawing })
    return self:draw(drawing, y, self:group(boss[1]))
end

-- What to answer, no more than `most`; of a boss in front also the phase, to choose.
function Hud:abilityRows(boss, y, most)
    local card, guide, phase = self.card, stage(self, boss)
    if not guide then
        return y
    end
    local abilities = guide.abilities
    if phase and not self.plan.below then
        abilities = phaseAbilities(guide, phase)
        y = #guide.phases > 1 and self:phaseButtons(guide.phases, y) or y
    end
    for index = 1, math.min(most, #abilities) do
        local ability, row = abilities[index], abilityRow(card, index)
        local name, icon = Guide.spell(self.core.platform, ability)
        row.title, row.advice = Widgets.display(name), ability.advice
        if icon then
            row.icon:SetTexture(icon)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon:SetVertexColor(1, 1, 1, 1)
        else
            Diagram.glyph(row.icon, ability.action, colors.goldTitle)
        end
        Theme.setChip(row.chip, Guide.actions[ability.action], L.dungeonGuideActions[ability.action])
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.left, -y)
        row:SetWidth(self.inner)
        Theme.fitText(row.name, row.title, "meta", self.inner - 34 - (row.chip:GetWidth() or 0))
        row:Show()
        y = y + ROW
    end
    return y + 4
end

-- The ways to choose from: what each one does and why it suits the player.
function Hud:choice(plan, y)
    local card = self.card
    for index, route in ipairs(plan.choose) do
        local row = choiceRow(card.routes, card, index)
        local suits = route.item and self.held[route.item] and route.itemText
            or route.quest and self.active[route.quest] and route.questText
        Theme.setText(row.name, route.name)
        row.name:SetPoint("TOPLEFT", 8, -6)
        row.name:SetTextColor(unpack(colors.goldBright))
        Theme.setText(row.right, suits or "")
        row.right:ClearAllPoints()
        row.right:SetPoint("TOPRIGHT", -8, -6)
        Theme.setText(row.about, route.about)
        row.about:ClearAllPoints()
        row.about:SetPoint("TOPLEFT", 8, -22)
        row.about:SetWidth(self.inner - 16)
        row.about:Show()
        row.action = function()
            self:choose(route.id)
        end
        local height = 30 + math.max(14, math.ceil(row.about:GetStringHeight() or 0))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.left, -y)
        row:SetSize(self.inner, height)
        y = y + height + 4
    end
    return y + 6
end

-- Every step of the way, to go to any of them.
function Hud:stepList(plan, y)
    local card = self.card
    for index, entry in ipairs(plan.steps) do
        local step, row = entry.step, choiceRow(card.steps, card, index)
        local over = Walk.finished(self.run, step)
        local current = step == plan.step
        row.sign:SetShown(over)
        row.name:SetPoint("LEFT", 24, 0)
        row.name:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
        row.name:SetTextColor(
            unpack(current and colors.goldBright or over and colors.secondary or colors.text)
        )
        local quests = #Walk.quests(step, self.active) > 0 and not over
        Theme.setText(
            row.right,
            current and texts.now
                or quests and texts.quest
                or self.run.skipped[step.id] and texts.skipped
                or entry.optional and texts.detour
                or ""
        )
        row.right:ClearAllPoints()
        row.right:SetPoint("RIGHT", -8, 0)
        row.right:SetTextColor(unpack((current or quests) and colors.goldTitle or colors.secondary))
        Theme.fitText(row.name, step.title, "meta", self.inner - 38 - Theme.textWidth(row.right, 6))
        row.tooltip = over and texts.reopen or texts.goThere
        row.action = function()
            Theme.hideTooltip()
            self.listing = nil
            if step ~= plan.step then
                Walk.go(self.run, step)
            end
            self:update()
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.left, -y)
        row:SetSize(self.inner, 22)
        y = y + 23
    end
    y = y + 7
    local shown = { card.shut }
    if plan.step and self:pagesTo(plan.step) then
        shown[2] = card.whole
    end
    if Walk.data(self.key).routes then
        shown[#shown + 1] = card.change
    end
    return self:placeActions(y, shown, card.shut) + PAD
end

-- What the step gives to the quests of the player, and one advice.
function Hud:notes(plan, y)
    local card = self.card
    for index, caption in ipairs(Walk.quests(plan.step, self.active)) do
        local line = card.quests[index]
        if not line then
            line = Theme.text(card, "meta", colors.goldTitle)
            line:SetWordWrap(true)
            card.quests[index] = line
        end
        y = y + self:write(line, texts.questLine:format(caption), y) + 4
    end
    local tip = plan.step.tips and plan.step.tips[plan.room] or plan.step.tip
    if tip then
        y = y + self:write(card.tip, tip, y) + 4
    end
    -- What the window cannot see by itself is said, or it looks stuck.
    local ending = not plan.page and Walk.ending(plan.step)
    if ending and not (tip and tip:find(texts.done, 1, true)) then
        y = y + self:write(card.ending, texts.endings[ending], y) + 4
    end
    return y + 4
end

-- The detours open now: a click goes there.
function Hud:detours(plan, y)
    local card = self.card
    for index, step in ipairs(plan.asides) do
        local row = choiceRow(card.asides, card, index)
        Theme.setText(row.name, texts.aside:format(step.aside))
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetWidth(self.inner - 16)
        row.name:SetWordWrap(true)
        row.name:SetTextColor(unpack(colors.sky))
        row.tooltip = texts.asideTip
        row.action = function()
            Theme.hideTooltip()
            Walk.go(self.run, step)
            self:update()
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.left, -y)
        local height = 8 + math.max(14, math.ceil(row.name:GetStringHeight() or 0))
        row:SetSize(self.inner, height)
        y = y + height + 2
    end
    return y + 6
end

function Hud:overTitle()
    if Walk.route(self.run) then
        return texts.routeOver
    end
    return addon.DungeonData.instances[self.key].raid and texts.raidOver or texts.overTitle
end

-- The width, the transparency and the header with the dungeon and its progress.
function Hud:dress(plan, collapsed)
    local card = self.card
    local width, percent = self:measures()
    self.width = width
    self:column(PAD, width - 2 * PAD)
    card:SetWidth(width)
    Window.setBadge(card, width >= 300)
    Window.setOpacity(card, 1 - percent / 100)
    card.map.opacity = 1 - percent / 100
    -- Grey words get lost on the game behind a clear ground.
    card.tip:SetTextColor(unpack(percent > 30 and colors.text or colors.secondary))
    card.collapse.tooltip = collapsed and texts.expand or texts.collapse
    if card.collapse.icon then
        card.collapse.icon:SetRotation(collapsed and 0 or math.pi)
    end
    Theme.setText(card.count, plan.choose and "" or ("%d/%d"):format(plan.done, plan.total))
    local name = Widgets.display(addon.DungeonCatalogue.name(self.core.platform, self.key))
    Theme.fitText(card.heading, name, "rail")
    Window.setProgress(card, plan.done, plan.total, width)
    local files = addon.Art.dungeonFiles(self.core.platform, self.key, nil, "wide")
    Window.setPicture(card, files, width)
end

-- What the window speaks of now: the boss of the fight, the one asked for with a
-- click or the one of the step, with its strategy or on the map.
function Hud:subject(plan)
    -- A fight without a strategy, as the ring with its champion drawn by lot,
    -- keeps the map.
    local fight = self.fight and Guide.boss(self.key, self.fight[1]) and self.fight or nil
    if fight and not plan.step then
        plan.step = Walk.of(self.key, fight[1], self.run)
    end
    local step = plan.step
    if self.viewStep ~= step then
        self.viewStep, self.view, self.floor = step, nil, nil
    end
    -- What was asked for: the strategy of a boss, or the map on arrival.
    local asked = step and not fight and type(self.view) == "number" and { self.view }
    local boss = fight or asked or plan.boss
    local strategy = step and (fight ~= nil or asked or plan.strategy and self.view ~= "map")
    local ahead = step and not fight and (strategy or boss and not step.list and not plan.below)
    local choosing = plan.choose and not step
    return {
        fight = fight,
        asked = asked,
        boss = boss,
        group = boss and self:group(boss[1]),
        strategy = strategy,
        -- Whether a button shows how to face the boss before the group is there.
        ahead = ahead and Guide.boss(self.key, boss[1]) ~= nil,
        choosing = choosing,
        listing = self.listing and not fight and not choosing,
    }
end

-- The window folded, one line: the name of the boss in a fight or on arrival,
-- else the way.
function Hud:folded(plan, subject, top)
    local card, step, y = self.card, plan.step, top + 9
    local line = plan.choose and not step and texts.chooseTitle
        or not step and self:overTitle()
        or subject.fight == nil and plan.way
        or subject.group and subject.group.name
        or step.title
    y = y + self:write(card.way, line, y) + 10
    Window.placeStep(card, top, y - 1, self.fight and colors.danger or colors.gold)
    card.kind:Hide()
    card.room:Hide()
    card.title:Hide()
    return y
end

-- What there is to do, in a word with its colour, and the room of the group.
function Hud:heading(plan, subject, y)
    local card, step = self.card, plan.step
    local kind = subject.choosing and texts.choose
        or subject.listing and texts.steps:upper()
        or not step and texts.over
        or self.fight and texts.fight
        or subject.asked and texts.ahead
        or plan.page and texts.returning
        or step.list and plan.arrived and texts.kill
        or plan.way and (plan.optional and texts.optional or texts.go)
        or texts.here
    self:write(card.kind, kind, y)
    local kindWidth = math.min(130, math.ceil(Theme.textWidth(card.kind, 8)) + 2)
    card.kind:SetWidth(kindWidth)
    local tone = self.fight and colors.danger or kind == texts.optional and colors.sky or colors.goldTitle
    card.kind:SetTextColor(unpack(tone))
    -- Where the client names no room it may give the name of the dungeon.
    local named = self.room ~= addon.DungeonCatalogue.name(self.core.platform, self.key)
    card.room:ClearAllPoints()
    card.room:SetPoint("TOPRIGHT", card, "TOPLEFT", self.left + self.inner, -y)
    card.room:SetWidth(self.inner - kindWidth - 6)
    Theme.fitText(card.room, named and self.room or "", "meta", self.inner - kindWidth - 6)
    card.room:Show()
    return y + 18, tone
end

-- The words of the way; with every step over, what to do next.
function Hud:wayText(plan, subject)
    local step, data = plan.step, Walk.data(self.key)
    if not step then
        local route = Walk.route(self.run)
        return route and route.ending or data.ending
    end
    local way = not subject.fight and not subject.asked and self:wayHere(plan) and plan.way
    if way and self.floor and step.floors then
        way = step.way[data.levels[self.floor].room or 1] or step.way[1]
    end
    return way
end

-- The boss with its face before its strategy, else the title of the step, and the
-- way.
function Hud:title(plan, subject, y)
    local card, face = self.card, subject.strategy and subject.group
    if face then
        card.face:Show()
        card.face:ClearAllPoints()
        card.face:SetPoint("TOPLEFT", self.left, -y)
        addon.BossPortrait.set(card.face, self.core.platform, face)
        card.face.badge:Hide()
    end
    local title = not plan.step and self:overTitle() or face and Widgets.display(face.name) or plan.step.title
    self:writeTitle(title, y + (face and 11 or 0), face and self.left + FACE + 8 or self.left)
    y = y + (face and FACE + 8 or 22)
    local way = self:wayText(plan, subject)
    return way and y + self:write(card.way, way, y) + 6 or y
end

-- The map or the drawing of a fight, above the words or, in a wide window, beside them: then
-- the words go on in what is left. Returns where the words start and where the map ends.
function Hud:illustrate(plan, subject, top)
    local wide, drawn = self.inner
    if self.aside then
        self:column(PAD, math.max(150, math.floor((wide - GUTTER) * 0.52)))
    end
    if subject.strategy then
        drawn = self:sketch(subject.boss, top)
    else
        drawn = self:drawMap(plan, top)
    end
    if not self.aside then
        return top + drawn, top + drawn
    end
    local taken = drawn > 0 and self.mapWidth + GUTTER or 0
    self:column(PAD + taken, wide - taken)
    return top, top + drawn
end

-- How much the window shows, from everything to one line, when the player made it low.
-- 1: without advice and detours; 2: without quests, floors and the lesser buttons;
-- 3: without the map, only the step and what to press; 4: one line.
local levels = 4

function Hud:compose(plan, subject, top, level, limit)
    local card, step = self.card, plan.step
    self:hideParts()
    self:column(PAD, self.width - 2 * PAD)
    self.level, self.mapHeight = level, nil
    if level == levels then
        return self:folded(plan, subject, top)
    end
    local _, _, ceiling = self:measures()
    local map = step ~= nil and level < 3 and not self:saved().unmapped
    self.aside = map and Window.beside(self.width, ceiling)
    self.mapLimit = limit
    if self.aside then
        self.mapLimit = ceiling and math.max(Window.leastMap, ceiling - top - 2 * PAD) or nil
    end
    local y, bottom, strip = top + 9, 0, nil
    if self.aside then
        y, bottom = self:illustrate(plan, subject, y)
        strip = self.left - 9
    end
    local tone
    y, tone = self:heading(plan, subject, y)
    y = self:title(plan, subject, y)
    Window.placeStep(card, top, y + 3, tone, strip)
    y = y + 11
    if map and not self.aside then
        y = self:illustrate(plan, subject, y)
    end
    if subject.strategy then
        y = self:abilityRows(subject.boss, y, level < 2 and ABILITIES or 2)
    elseif step then
        if level < 2 and map then
            y = plan.page and self:pageButtons(plan, y) or self:floorButtons(plan, y)
        end
        if level < 2 and (not plan.page or plan.last) then
            y = self:notes(plan, y)
        end
        if level < 2 and plan.below then
            y = self:abilityRows(subject.boss, y, ABILITIES)
        end
    end
    if not subject.fight then
        if level == 0 and #plan.asides > 0 then
            y = self:detours(plan, y)
        end
        y = self:actions(plan, y, subject) + PAD
    else
        y = y + 4
    end
    -- Beside the words the map has its own height.
    return math.max(y, bottom), not self.aside and not subject.strategy and self.mapHeight or nil
end

function Hud:refresh()
    if not self.run then
        return
    end
    local card = self.card or self:build()
    self.own = self:readOwn()
    local plan = Walk.plan(self.run, self.room, self.active)
    local collapsed = self:saved().collapsed == true
    self.plan = plan
    if not self.fight then
        self:wayBack(plan)
    end
    self:hideParts()
    self:dress(plan, collapsed)
    local subject = self:subject(plan)
    local top = self:tuning(HEADER + 1 + Window.progress)
    if collapsed then
        return self:settle(self:folded(plan, subject, top))
    end
    if subject.choosing or subject.listing then
        -- What there is to choose from is never cut.
        self.aside, self.mapLimit = nil, nil
        local y, tone = self:heading(plan, subject, top + 9)
        local route = Walk.route(self.run)
        local title = subject.choosing and texts.chooseTitle or route and route.name or texts.stepsTitle
        self:writeTitle(title, y)
        Window.placeStep(card, top, y + 25, tone)
        y = y + 33
        return self:settle(subject.choosing and self:choice(plan, self:overview(y)) or self:stepList(plan, y))
    end
    local _, _, ceiling = self:measures()
    self:settle(Window.fit(ceiling, levels, function(level, limit)
        return self:compose(plan, subject, top, level, limit)
    end))
end

-- One row: what to press when the step is over, in gold, how to face the boss,
-- and the rest as signs.
function Hud:actions(plan, y, subject)
    local card, shown, ahead = self.card, {}, subject.ahead
    if not plan.step then
        shown[1] = card.again
        if Walk.route(self.run) then
            shown[2] = card.change
        end
        shown[#shown + 1] = card.list
        return self:placeActions(y, shown, card.again)
    end
    if plan.page then
        Theme.setText(card.forward.label, plan.last and texts.there or texts.forward)
        shown[1] = card.forward
        if ahead then
            Theme.setText(card.peek.label, subject.strategy and texts.toMap or texts.peek)
            shown[2] = card.peek
        end
        shown[#shown + 1] = card.list
        return self:placeActions(y, shown, card.forward)
    end
    shown[1] = card.done
    if ahead then
        Theme.setText(card.peek.label, subject.strategy and texts.toMap or texts.peek)
        shown[2] = card.peek
    end
    -- Three words and the signs do not fit in a narrow window: two rows.
    if ahead and self.inner < 276 and self.level < 2 then
        y = self:placeActions(y, shown, card.done) + 6
        shown = {}
    end
    if self.level < 2 then
        shown[#shown + 1] = card.list
    end
    if plan.optional then
        shown[#shown + 1] = card.skip
    end
    if next(self.run.done) or next(self.run.skipped) then
        table.insert(shown, 1, card.back)
    end
    if self.level > 2 or self:saved().unmapped then
        shown[#shown + 1] = card.show
    end
    shown[#shown + 1] = card.guide
    return self:placeActions(y, shown, card.done)
end
