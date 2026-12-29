local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.dungeonWalk
local Window = addon.GuideWindow
local Walk, Guide, Diagram = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonGuideDiagram
local Return = addon.DungeonWalkReturn
-- The window that follows the group in a dungeon. It speaks with drawings and
-- captions of a few words: the way on the map from the room the player is in
-- and, at a boss, where everyone stands with the abilities to answer. The full
-- words are in the guide. It presents DungeonWalk and never acts.
local Hud = {}
Hud.__index = Hud
addon.DungeonWalkHud = Hud

local HEADER, PAD, FACE, ROW = Window.header, 12, 38, 28
-- The width the player may give to the window, and how much of its grounds may go.
local size = { default = 264, least = 232, most = 420 }
local clear = { most = 70, step = 10 }
local ABILITIES = 4

function Hud.new(ui)
    return setmetatable({ ui = ui, core = ui.core, room = "" }, Hud)
end

-- The character's private data; without it the run lasts until the reload.
function Hud:record()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    self.loose = self.loose or {}
    return record or self.loose
end

function Hud:saved()
    local record = self:record()
    if type(record.dungeonWalkHud) ~= "table" then
        record.dungeonWalkHud = {}
    end
    return record.dungeonWalkHud
end

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

function Hud:place()
    local card = self.card
    if card.dragging then
        return
    end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local saved = self:saved()
    -- By default at the left, under the group's frames.
    local x = (fraction(saved.x) or -0.5) * width
    local top = (fraction(saved.y) or 0.12) * height
    local side = math.max(0, width / 2 - self.width / 2 - 16)
    card:ClearAllPoints()
    card:SetPoint("TOP", UIParent, "CENTER", math.max(-side, math.min(side, x)), top)
end

-- The width and the transparency --------------------------------------------

local function bounded(value, least, most, default)
    return type(value) == "number" and value == value and math.max(least, math.min(most, value)) or default
end

--- The width chosen, in units, and how transparent the grounds are, in percent.
function Hud:measures()
    local saved = self:saved()
    return bounded(saved.width, size.least, size.most, size.default), bounded(saved.clear, 0, clear.most, 0)
end

--- Gives it another width, the default one without a number. The side on the
--- left and the top stay where they are.
function Hud:resize(width)
    local card, saved = self.card, self:saved()
    local before = self:measures()
    saved.width = width and bounded(math.floor(width + 0.5), size.least, size.most) or nil
    local now = self:measures()
    if now == before then
        return
    end
    local left, top = card:GetLeft(), card:GetTop()
    local cx, cy = UIParent:GetCenter()
    local wide, high = UIParent:GetWidth(), UIParent:GetHeight()
    if left and top and cx and wide > 0 and high > 0 then
        saved.x = math.max(-0.5, math.min(0.5, (left + now / 2 - cx) / wide))
        saved.y = math.max(-0.5, math.min(0.5, (top - cy) / high))
    end
    self:refresh()
end

function Hud:fade(percent)
    local value = bounded(percent, 0, clear.most)
    self:saved().clear = value > 0 and value or nil
    self:refresh()
end

-- The line of the transparency under the header, opened by its sign. The width
-- has none: it is dragged from the corner.
function Hud:tuning(y)
    local card = self.card
    local _, percent = self:measures()
    local row = card.clearRow
    if not row then
        row = Window.tuneRow(card, texts.clear, function(direction)
            local _, now = self:measures()
            self:fade(now + direction * clear.step)
        end)
        card.clearRow = row
    end
    Theme.setText(row.value, percent .. "%")
    row.less:SetEnabled(percent > 0)
    row.more:SetEnabled(percent < clear.most)
    row:SetShown(self.tunes == true)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", PAD, -(y + 5))
    row:SetWidth(self.inner)
    return self.tunes and y + 34 or y
end

-- The window ----------------------------------------------------------------

function Hud.button(card, caption, tip, action)
    local control = Theme.button(card, caption, 80, 22, action, true)
    Theme.buttonFont(control, "meta")
    Theme.styleButton(control, "secondary", true)
    Theme.hint(control, tip)
    return control
end

local function buildHeader(self, card)
    local header = Window.addHeader(card, {
        icon = "dungeon",
        move = texts.move,
        closeTip = texts.close,
        close = function()
            self:dismiss()
        end,
        collapseTip = texts.collapse,
        collapse = function()
            local saved = self:saved()
            saved.collapsed = not saved.collapsed or nil
            self:refresh()
        end,
        tuneTip = texts.tune,
        tune = function()
            self.tunes = not self.tunes or nil
            self:refresh()
        end,
    })
    Window.addGrip(card, {
        tip = texts.resize,
        lines = texts.resizeTip,
        start = function()
            return card:GetWidth(), card:GetHeight()
        end,
        change = function(width)
            self:resize(width)
        end,
        reset = function()
            self:resize(nil)
        end,
    })
    Window.addStep(card)
    local function finishDrag()
        if not card.dragging then
            return
        end
        card:StopMovingOrSizing()
        card.dragging = false
        local x = card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local top, width, height = card:GetTop(), UIParent:GetWidth(), UIParent:GetHeight()
        if x and cx and top and width > 0 and height > 0 then
            local saved = self:saved()
            saved.x = math.max(-0.5, math.min(0.5, (x - cx) / width))
            saved.y = math.max(-0.5, math.min(0.5, (top - cy) / height))
        end
        self:place()
    end
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    header:SetScript("OnDragStop", finishDrag)
    card:SetScript("OnHide", finishDrag)
end

function Hud:build()
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    Theme.solid(card)
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    Window.ground(card)
    buildHeader(self, card)
    card.kind = Theme.text(card, "label", colors.goldTitle)
    -- In the green of the ring around the same room on the map.
    card.room = Theme.text(card, "meta", colors.successText)
    card.room:SetJustifyH("RIGHT")
    card.room:SetWordWrap(false)
    card.face = addon.BossPortrait.new(card, FACE)
    card.title = Theme.text(card, "panel", colors.goldBright)
    card.title:SetWordWrap(false)
    card.way = Theme.text(card, "body", colors.text)
    card.way:SetWordWrap(true)
    card.map = Diagram.new(card)
    card.tip = Theme.text(card, "meta", colors.secondary)
    card.tip:SetWordWrap(true)
    card.phase = Theme.text(card, "meta", colors.goldTitle)
    card.phase:SetWordWrap(true)
    card.abilities, card.floors, card.quests, card.phases, card.pages = {}, {}, {}, {}, {}
    card.asides, card.routes, card.steps = {}, {}, {}
    card.back = Window.signButton(card, "left", texts.back, texts.backTip, function()
        self:back()
    end)
    card.again = Hud.button(card, texts.again, texts.againTip, function()
        self:back()
    end)
    card.guide = Window.signButton(card, "classGuide", texts.guide, texts.guideTip, function()
        self:openGuide()
    end)
    card.done = Hud.button(card, texts.done, texts.doneTip, function()
        self:finish()
    end)
    card.skip = Window.signButton(card, "right", texts.skip, texts.skipTip, function()
        self:skip()
    end)
    card.peek = Hud.button(card, texts.peek, texts.peekTip, function()
        self:preview()
    end)
    local function list()
        self.listing = not self.listing or nil
        self:refresh()
    end
    card.list = Hud.button(card, texts.steps, texts.stepsTip, list)
    card.shut = Hud.button(card, texts.map, texts.mapTip, list)
    card.forward = Hud.button(card, texts.forward, texts.forwardTip, function()
        self:turn(self.run.back and self.run.back.page + 1 or 1)
    end)
    card.whole = Hud.button(card, texts.whole, texts.wholeTip, function()
        self:fromEntrance()
    end)
    card.change = Hud.button(card, texts.change, texts.changeTip, function()
        self:choose(nil)
    end)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:SetScript("OnEvent", function()
        self:place()
    end)
    card:Hide()
    self.card = card
    return card
end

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

-- What it shows --------------------------------------------------------------

function Hud:now()
    return self.core.platform:serverTime() or 0
end

-- The quests of the player that the steps speak of, and whether they have the
-- item that opens a way.
function Hud:readOwn()
    local platform = self.core.platform
    local api, active, sign = platform.api, {}, {}
    local log = api.C_QuestLog
    for _, id in ipairs(log and Walk.questIDs(self.key) or {}) do
        if platform:read(log.IsOnQuest, id) == true then
            active[id] = platform:read(log.ReadyForTurnIn, id) == true and "ready" or "on"
            sign[#sign + 1] = id .. active[id]
        end
    end
    local count, held = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, {}
    local function read(item)
        local number = count and platform:read(count, item)
        held[item] = type(number) == "number" and number > 0
        sign[#sign + 1] = item .. tostring(held[item])
    end
    for _, route in ipairs(Walk.data(self.key).routes or {}) do
        if route.item then
            read(route.item)
        end
    end
    for _, step in ipairs(Walk.data(self.key).steps) do
        for _, boss in ipairs(step.bosses) do
            if boss.item then
                read(boss.item)
                if held[boss.item] and self.run then
                    Walk.have(self.run, boss, self:now())
                end
            end
        end
    end
    self.active, self.held = active, held
    return table.concat(sign, " ")
end

--- The journal or the bags changed: shows it again only if it matters here.
function Hud:owned()
    if self.run and not self.dismissed then
        local before = self.own
        self.own = self:readOwn()
        if self.own ~= before then
            self:refresh()
        end
    end
end

function Hud:group(creature)
    for _, group in ipairs(addon.DungeonCatalogue.lootGroups(self.key).groups) do
        if group.id == creature then
            return group
        end
    end
end

-- The entrance hall as seen coming in: from the portal or from the door the
-- group comes out of, in green, to the door to take, in gold.
local function hall(data, door, from)
    local start, goal = data.doors[from] or data.portal, data.doors[door]
    local shapes, tokens, path = addon.copy(data.shapes), addon.copy(data.doors), {}
    tokens[#tokens + 1] = data.portal
    for index = #start.path - 1, 1, -2 do
        path[#path + 1], path[#path + 2] = start.path[index], start.path[index + 1]
    end
    for _, value in ipairs(goal.path) do
        path[#path + 1] = value
    end
    shapes[#shapes + 1] = { "ring", start[2], start[3], 82, 82, "safe" }
    shapes[#shapes + 1] = { "ring", goal[2], goal[3], 82, 82, "gold" }
    local trail = { path = path, color = colors.successText }
    return { ground = data.ground, height = data.height, shapes = shapes, tokens = tokens, trail = trail }
end

-- Puts a drawing in the window; `choose` answers a click on a boss.
function Hud:draw(drawing, y, group, choose)
    local map = self.card.map
    local height = map:set(self.core.platform, drawing, self.inner, group, function(id)
        return self:group(id)
    end, choose)
    for _, pool in pairs(map.pools) do
        for _, token in ipairs(pool) do
            token:SetAlpha(1)
        end
    end
    map.pane:ClearAllPoints()
    map.pane:SetPoint("TOPLEFT", PAD, -y)
    map.pane:Show()
    return height + 8
end

local function currentFloor(plan)
    local step = plan.step
    if plan.page then
        return plan.page.level
    end
    return step.floors and step.floors[plan.room] or step.level
end

-- Whether a click on a boss of the map marks it as dead.
local function ticks(step, creature)
    for _, boss in ipairs(step.list and step.bosses or {}) do
        if boss[1] == creature then
            return true
        end
    end
    return false
end

-- Whether the map shown has a way: of another floor, only the one of the boss.
function Hud:wayHere(plan)
    local step = plan.step
    return plan.page ~= nil
        or not self.floor
        or self.floor == currentFloor(plan)
        or step.floors ~= nil and self.floor == (step.stay and step.floors[step.stay] or step.level)
end

-- The map of a level: the room in green, the way from it, the boss of the step
-- with a gold ring, the dead ones faded. In the entrance hall, its doors.
function Hud:drawMap(plan, y)
    local step, data = plan.step, Walk.data(self.key)
    if plan.door and not self.floor then
        return self:draw(hall(data.entrance, plan.door, plan.from), y)
    end
    local floor = currentFloor(plan)
    local level, room = data.levels[self.floor or floor], plan.room
    if self.floor and self.floor ~= floor then
        room = level.room
    end
    local shapes, tokens, tied = addon.copy(level.shapes), {}, {}
    local here = level.rooms[plan.room]
    if here then
        shapes[#shapes + 1] = { "ring", here[1], here[2], here[3], here[4], "safe" }
    end
    local page, way = plan.page, nil
    if page then
        way = page.path
        shapes[#shapes + 1] = { "ring", page.path[1], page.path[2], 58, 58, "safe" }
        if page.next then
            local path = page.path
            shapes[#shapes + 1] = { "ring", path[#path - 1], path[#path], 58, 58, "gold" }
        end
    elseif self:wayHere(plan) then
        local signs
        way, signs = Walk.lines(step, room or 1, self.floor or floor)
        for _, sign in ipairs(signs) do
            shapes[#shapes + 1] = sign
        end
    end
    local wanted = {}
    for _, boss in ipairs(not step.list and step.bosses or {}) do
        wanted[boss[1]] = not self.run.done[boss[1]]
    end
    for _, token in ipairs(level.tokens) do
        if wanted[token.task or token[1]] then
            shapes[#shapes + 1] = { "ring", token[2], token[3], 82, 82, "gold" }
        end
        tokens[#tokens + 1] = token
        tied[token[1]] = token.with
    end
    local height = self:draw(
        {
            ground = level.ground,
            height = level.height,
            plan = level.plan,
            room = plan.room,
            shapes = shapes,
            tokens = tokens,
            trail = way and { path = way, color = level.plan and colors.goldBright or colors.successText },
        },
        y,
        nil,
        function(group)
            if ticks(step, group.id) then
                self:tick({ group.id })
            elseif Guide.boss(self.key, group.id) then
                self.view = group.id
                self:refresh()
            end
        end
    )
    for _, pool in pairs(self.card.map.pools) do
        for _, token in ipairs(pool) do
            local id = token.group and (tied[token.group.id] or token.group.id)
            token:SetAlpha(id and self.run.done[id] and 0.3 or 1)
            token.hint = id and not ticks(step, token.group.id) and texts.bossTip or nil
        end
    end
    return height
end

-- A wrapped text below what is there already; returns the space it takes.
function Hud:write(region, text, y, left)
    Theme.setText(region, text)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", left or PAD, -y)
    region:SetWidth(self.width - PAD - (left or PAD))
    region:Show()
    return math.max(14, math.ceil(region:GetStringHeight() or 0))
end

-- Buttons side by side, as wide as the window.
function Hud:placeButtons(y, shown)
    local width = (self.inner - 6 * (#shown - 1)) / #shown
    for index, control in ipairs(shown) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", PAD + (index - 1) * (width + 6), -y)
        control:SetWidth(width)
        control:Show()
    end
    return y + 22
end

-- The buttons at the foot, the one to press in gold.
function Hud:placeActions(y, shown, main)
    return Window.placeActions(self.card, shown, PAD, y, self.inner, main)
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

function Hud:strategy(boss, y, drawn)
    local card, guide = self.card, Guide.boss(self.key, boss[1])
    if not guide then
        return y
    end
    local abilities = guide.abilities
    if drawn then
        if self.phaseOf ~= boss[1] then
            self.phaseOf, self.phase = boss[1], 1
        end
        local phase = guide.phases and guide.phases[self.phase]
        if phase then
            abilities = phaseAbilities(guide, phase)
            y = #guide.phases > 1 and self:phaseButtons(guide.phases, y) or y
        end
        local drawing = phase and phase.draw or guide.draw or Diagram.scenes[guide.plan]
        -- Taller than on the page: the labels do not shrink with the drawing.
        local least = math.max(230, 126 * 530 / self.inner)
        drawing = setmetatable({ height = math.max(least, drawing.height or 0) }, { __index = drawing })
        y = y + self:draw(drawing, y, self:group(boss[1]))
    end
    for index = 1, math.min(ABILITIES, #abilities) do
        local ability, row = abilities[index], abilityRow(card, index)
        local name, icon = Guide.spell(self.core.platform, ability)
        row.title, row.advice = Widgets.display(name), ability.advice
        Theme.setText(row.name, row.title)
        if icon then
            row.icon:SetTexture(icon)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon:SetVertexColor(1, 1, 1, 1)
        else
            Diagram.glyph(row.icon, ability.action, colors.goldTitle)
        end
        Theme.setChip(row.chip, Guide.actions[ability.action], L.dungeonGuideActions[ability.action])
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD, -y)
        row:SetWidth(self.inner)
        row:Show()
        y = y + ROW
    end
    return y + 4
end

function Hud:hideParts()
    local card = self.card
    for _, region in ipairs({
        card.face,
        card.way,
        card.map.pane,
        card.tip,
        card.phase,
        card.back,
        card.guide,
        card.done,
        card.skip,
        card.peek,
        card.list,
        card.change,
        card.again,
        card.shut,
        card.forward,
        card.whole,
    }) do
        region:Hide()
    end
    for _, list in ipairs({
        card.abilities,
        card.floors,
        card.pages,
        card.phases,
        card.quests,
        card.asides,
        card.routes,
        card.steps,
    }) do
        for _, region in ipairs(list) do
            region:Hide()
        end
    end
end

-- After a wipe: the maps from the entrance to the step, in order, the one shown
-- in evidence.
function Hud:pageButtons(plan, y)
    local card, shown = self.card, {}
    for index, page in ipairs(#plan.pages > 1 and plan.pages or {}) do
        local control = card.pages[index]
        if not control then
            control = Hud.button(card, "", texts.pageTip, function()
                self:turn(index)
            end)
            card.pages[index] = control
        end
        Theme.setText(control.label, ("%d · %s"):format(index, page.name or texts.stretch))
        Window.styleTab(control, page == plan.page)
        shown[index] = control
    end
    while #shown > 3 do
        local rows = math.ceil(#shown / 3)
        local width = math.ceil(#shown / rows)
        y = self:placeButtons(y, { unpack(shown, 1, width) }) + 4
        shown = { unpack(shown, width + 1) }
    end
    return #shown > 0 and self:placeButtons(y, shown) + 8 or y
end

--- Shows a page of the way back, also from the strategy; past the last one the
--- group has arrived.
function Hud:turn(index)
    if self.run.back and self.plan.pages then
        self.run.back.page = index
        if index > #self.plan.pages then
            self.run.back = nil
        else
            self.view = nil
        end
        self:update()
    end
end

--- The way from the entrance to the step in front, asked for by hand.
function Hud:fromEntrance()
    Theme.hideTooltip()
    self.listing, self.viewStep, self.pagesRoom = nil, nil, self.room
    self.run.back = { step = self.plan.step and self.plan.step.id, page = 1 }
    self:update()
end

-- The pages of the way from the entrance to a step, kept until something that they
-- depend on changes.
function Hud:pagesTo(step)
    local key = table.concat({ self.key, self.run.route or "", step.id, self.own }, "|")
    for creature in pairs(self.run.done) do
        key = key .. "|" .. creature
    end
    if self.pagesKey ~= key then
        self.pagesKey = key
        self.pages = Return.pages(self.run, step, self.active, self.held)
    end
    return self.pages
end

-- After a wipe: the pages of the way back and the one to show. Over once in the
-- room of the step.
function Hud:wayBack(plan)
    local back = self.run.back
    if not back or not plan.step then
        return
    end
    local pages = self:pagesTo(plan.step)
    -- The first room is that of the portal, even with the name of the boss's one.
    local moved = self.pagesRoom ~= nil and self.pagesRoom ~= self.room
    if not pages or plan.arrived and moved then
        self.run.back = nil
        return
    end
    if self.pagesRoom ~= self.room then
        self.pagesRoom = self.room
        back.page = Return.page(self.run, pages, back.page, self.room, plan.step)
    end
    plan.pages = pages
    plan.page = pages[math.min(back.page, #pages)]
    plan.last = plan.page == pages[#pages]
    plan.way = plan.page.way
        or plan.page.next and texts.onward:format(plan.page.next)
        or texts.upTo:format(plan.page.goal)
    plan.door, plan.strategy, plan.below, plan.asides = nil, false, false, {}
end

-- The floors of the dungeon, the one on the map in evidence.
function Hud:floorButtons(plan, y)
    local card, shown = self.card, {}
    local list = Walk.data(self.key).floors or {}
    local current = plan.door and "hall" or currentFloor(plan)
    for index = plan.door and 0 or 1, #list do
        local id, slot = index == 0 and "hall" or list[index][1], #shown + 1
        local control = card.floors[slot]
        if not control then
            control = Hud.button(card, "", texts.floorTip, function() end)
            card.floors[slot] = control
        end
        Theme.setText(control.label, index == 0 and texts.hall or list[index][2])
        Window.styleTab(control, (self.floor or current) == id)
        control:SetScript("OnClick", function()
            self.floor = id ~= current and id or nil
            self:refresh()
        end)
        shown[slot] = control
    end
    -- More than four do not fit in one line, in a narrow window more than three.
    if #shown > (self.width < 300 and 3 or 4) then
        local half = math.ceil(#shown / 2)
        y = self:placeButtons(y, { unpack(shown, 1, half) }) + 4
        shown = { unpack(shown, half + 1) }
    end
    return #shown > 1 and self:placeButtons(y, shown) + 8 or y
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
        row:SetPoint("TOPLEFT", PAD, -y)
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
        Theme.setText(row.name, step.title)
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
        row:SetPoint("TOPLEFT", PAD, -y)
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
        row:SetPoint("TOPLEFT", PAD, -y)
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
    self.width, self.inner = width, width - 2 * PAD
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
    Theme.setText(card.heading, Widgets.display(addon.DungeonCatalogue.name(self.core.platform, self.key)))
    Theme.setText(card.count, plan.choose and "" or ("%d/%d"):format(plan.done, plan.total))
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
    self:settle(y)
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
    Theme.setText(card.room, named and self.room or "")
    card.room:ClearAllPoints()
    card.room:SetPoint("TOPRIGHT", -PAD, -y)
    card.room:SetWidth(self.inner - kindWidth - 6)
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
        card.face:SetPoint("TOPLEFT", PAD, -y)
        addon.BossPortrait.set(card.face, self.core.platform, face)
        card.face.badge:Hide()
    end
    local title = not plan.step and self:overTitle() or face and Widgets.display(face.name) or plan.step.title
    self:write(card.title, title, y + (face and 11 or 0), face and PAD + FACE + 8 or PAD)
    y = y + (face and FACE + 8 or 22)
    local way = self:wayText(plan, subject)
    return way and y + self:write(card.way, way, y) + 6 or y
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
        return self:folded(plan, subject, top)
    end
    local y, tone = self:heading(plan, subject, top + 9)
    if subject.choosing or subject.listing then
        local route = Walk.route(self.run)
        local title = subject.choosing and texts.chooseTitle or route and route.name or texts.stepsTitle
        self:write(card.title, title, y)
        Window.placeStep(card, top, y + 25, tone)
        y = y + 33
        return self:settle(subject.choosing and self:choice(plan, y) or self:stepList(plan, y))
    end
    y = self:title(plan, subject, y)
    Window.placeStep(card, top, y + 3, tone)
    y = y + 11
    if subject.strategy then
        y = self:strategy(subject.boss, y, true)
    elseif plan.step then
        y = y + self:drawMap(plan, y)
        y = plan.page and self:pageButtons(plan, y) or self:floorButtons(plan, y)
        y = (not plan.page or plan.last) and self:notes(plan, y) or y
        y = plan.below and self:strategy(subject.boss, y) or y
    end
    if subject.fight then
        return self:settle(y + 4)
    end
    if #plan.asides > 0 then
        y = self:detours(plan, y)
    end
    self:settle(self:actions(plan, y, subject) + PAD)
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
    if ahead and self.width < 300 then
        y = self:placeActions(y, shown, card.done) + 6
        shown = {}
    end
    shown[#shown + 1] = card.list
    if plan.optional then
        shown[#shown + 1] = card.skip
    end
    if next(self.run.done) or next(self.run.skipped) then
        table.insert(shown, 1, card.back)
    end
    shown[#shown + 1] = card.guide
    return self:placeActions(y, shown, card.done)
end

function Hud:settle(height)
    local card = self.card
    card:SetHeight(height)
    card.title:SetShown(self:saved().collapsed ~= true)
    self:place()
    card:Show()
end

-- What happens ---------------------------------------------------------------

--- The group is in a room of a dungeon; the window opens if it has a walk,
--- unless the player turned that off in the options.
function Hud:arrive(key, room)
    if not Walk.data(key) then
        self:leave()
        return
    end
    local entered = self.key ~= key
    if entered then
        self.key, self.fight, self.listing = key, nil, nil
        -- With the option off it waits for the button beside the minimap.
        local settings = self.core.settings
        self.dismissed = settings ~= nil and settings.dungeonWalk == false or nil
        addon.BossPortrait.stock(self.core, key)
    end
    if self.room ~= (room or "") then
        self.floor = nil
        self.view = self.view ~= "map" and self.view or nil
    end
    self.room = room or ""
    self.run = Walk.run(self:record(), key, self:now())
    Walk.reach(self.run, self.room, self:now(), self.active)
    self.own = self:readOwn()
    self.plan = Walk.plan(self.run, self.room, self.active)
    Walk.note(self.run, self.room, self.plan.step and self.plan.step.id)
    if not self.dismissed then
        self:refresh()
    end
end

--- Every half second. Going in or out may be told before the client knows the
--- new place: it is read again. And a place that stays without a name is no
--- passage (Walk.stand).
function Hud:pass()
    if not self.inside then
        addon.DungeonLootModel.approach(self.core.platform)
    end
    if
        self.pending and self.core:ready()
        or addon.DungeonLootModel.current(self.core.platform) ~= self.inside
    then
        self:look()
    end
    if not self.run then
        return
    end
    local unnamed = self.room == ""
    Walk.stand(self.run, self.room, self:now(), unnamed and self.core.platform:inCombat())
    if unnamed and self.plan and self.plan.room ~= Walk.place(self.run, "") then
        self:arrive(self.key, "")
    end
end

-- The button beside the minimap one: it opens the window again.
local function minimapButton(self)
    local control = self.ui.createMinimapButton(self.ui.minimap:GetParent())
    local icon = Theme.icon(control, "dungeon", 17, colors.goldBright)
    icon:SetPoint("CENTER", control.background, "CENTER")
    control:SetScript("OnClick", function()
        Theme.hideTooltip()
        if self.card and self.card:IsShown() then
            self:dismiss()
        elseif self.key then
            self:open(self.key)
        end
    end)
    Theme.hint(control, function()
        local shown = self.card and self.card:IsShown()
        return texts.minimap, shown and texts.minimapHide or texts.minimapShow
    end)
    control:Hide()
    return control
end

--- Shows that button inside a dungeon with a way to follow, next to the one of
--- the group search while there is one.
function Hud:besideMinimap()
    local wanted = self.run ~= nil and self.inside == self.key and self.ui.minimap ~= nil
    if not wanted then
        if self.minimap then
            self.minimap:Hide()
        end
        return
    end
    self.minimap = self.minimap or minimapButton(self)
    local search = self.ui.groupHud and self.ui.groupHud.minimap
    local step = search and search:IsShown() and 2 or 1
    if self.minimapStep ~= step then
        self.minimapStep = step
        self.ui.positionGroupMinimap(self.minimap, step)
    end
    self.minimap:Show()
end

function Hud:leave()
    if self.run then
        -- Worked out now: a closed window keeps no plan up to date.
        local step = Walk.plan(self.run, self.room, self.active).step
        Walk.leave(self.run, step and step.id)
    end
    self.key, self.run, self.fight, self.room = nil, nil, nil, ""
    -- What was on the window stays outside: the way in starts from its map.
    self.viewStep, self.pagesRoom, self.pagesKey = nil, nil, nil
    if self.card then
        self.card:Hide()
    end
    self:besideMinimap()
end

--- Reads the dungeon and the room; called when the client says they changed.
function Hud:look()
    local platform = self.core.platform
    self.pending = not self.core:ready() or nil
    local before = self:record().dungeonWalk
    if type(before) == "table" and Walk.fresh(before, self:now()) then
        addon.DungeonLootModel.recall(platform, before.key)
    end
    self.inside = addon.DungeonLootModel.current(platform)
    if self.pending and self.key and self.key == self.inside and self.core.state ~= "denied" then
        -- The roster is only being read again: the group is still in here.
        return
    end
    local key = not self.pending and self.inside
    if not Walk.data(key) then
        if self.key then
            self:leave()
        elseif not self.key and not self.pending then
            -- Outside after a reload: the next way in is through the portal.
            local saved = self:record().dungeonWalk
            if type(saved) == "table" then
                Walk.leave(saved)
            end
        end
        return
    end
    local room = platform:read(platform.api.GetSubZoneText)
    self:arrive(key, type(room) == "string" and room or "")
end

--- Whether the group is in that dungeon and it has a way to follow: only there
--- the pages offer the window.
function Hud.offered(platform, key)
    local current = Walk.data(key) and addon.DungeonLootModel.current(platform)
    return current ~= nil and (current == key or addon.DungeonLootModel.together(current, key))
end

--- Opens it again after closing it, inside that dungeon only. Where an instance
--- has more than one, the page the player asks from says which it is.
function Hud:open(key)
    if self.key ~= key and Hud.offered(self.core.platform, key) then
        addon.DungeonLootModel.settle(key)
    end
    self:look()
    if self.key == key then
        self.dismissed = nil
        self:refresh()
    end
end

function Hud:dismiss()
    self.dismissed = true
    self.card:Hide()
end

function Hud:update()
    self.run.at = self:now()
    if not self.dismissed then
        self:refresh()
    end
end

-- The step and the boss of a fight. A boss of another part of the same instance: the
-- group is in that one. That part has no run while the roster is read again.
function Hud:meet(id, name)
    if not Walk.encounter(self.key, id, name) then
        for key in pairs(addon.DungeonWalkData) do
            if addon.DungeonLootModel.together(self.key, key) and Walk.encounter(key, id, name) then
                addon.DungeonLootModel.settle(key)
                self:look()
                break
            end
        end
    end
    if self.run then
        return Walk.encounter(self.key, id, name, self.run)
    end
end

function Hud:pulled(id, name)
    if not self.run then
        return
    end
    local step, boss = self:meet(id, name)
    if step then
        Walk.pull(self.run, id, name, self:now())
        self.fight, self.listing, self.phaseOf = boss, nil, nil
        self:update()
    end
end

function Hud:ended(id, name, won)
    if not self.run then
        return
    end
    local step, boss = self:meet(id, name)
    if not self.run then
        return
    end
    self.fight = nil
    if step and won then
        Walk.slay(self.run, step, boss[1], self:now(), self.active)
    end
    self:update()
end

--- LOOT_OPENED: the body of a boss proves that it is dead. It is the only sign
--- of those that are not an encounter for the client.
function Hud:looted()
    local platform = self.core.platform
    if not self.run then
        return
    end
    local slots, found = platform:read(platform.api.GetNumLootItems), false
    for slot = 1, addon.isInteger(slots, 1, 24) and slots or 0 do
        local source = addon.GatheringSource.read(platform, slot)
        local creature = source and source.kind == "Creature" and source.entry
        local step, boss = Walk.of(self.key, creature, self.run)
        if step and not self.run.done[boss[1]] then
            Walk.slay(self.run, step, boss[1], self:now(), self.active)
            found = true
        end
    end
    if found then
        self:update()
    end
end

--- Takes one of the ways of the dungeon, or none to be asked again.
function Hud:choose(route)
    self.listing = nil
    Walk.choose(self.run, route)
    Walk.reach(self.run, self.room, self:now(), self.active)
    self:update()
end

function Hud:tick(boss)
    Walk.tick(self.run, boss[1], self:now())
    self:update()
end

function Hud:finish()
    if self.plan.step then
        Walk.finish(self.run, self.plan.step, self:now())
        self:update()
    end
end

--- Shows the strategy of the next boss in place of the map, or the map again.
function Hud:preview()
    local plan = self.plan
    if type(self.view) == "number" or plan.strategy and self.view ~= "map" then
        self.view = "map"
    else
        self.view = not plan.strategy and plan.boss and plan.boss[1] or nil
    end
    self:refresh()
end

function Hud:skip()
    if self.plan.step then
        Walk.skip(self.run, self.plan.step, self:now())
        self:update()
    end
end

--- Reopens the last step that is over; at the end it starts from the top.
function Hud:back()
    self.run.back = nil
    if not self.plan.step then
        Walk.restart(self.run)
        self.run.route = nil
    else
        local last, at
        for _, step in ipairs(Walk.data(self.key).steps) do
            local latest = self.run.skipped[step.id]
            if latest or Walk.finished(self.run, step) then
                latest = latest or 0
                for _, boss in ipairs(step.bosses) do
                    latest = math.max(latest, self.run.done[boss[1]] or 0)
                end
                if not at or latest >= at then
                    last, at = step, latest
                end
            end
        end
        last = last or self.plan.step
        self.run.skipped[last.id] = nil
        for _, boss in ipairs(last.bosses) do
            self.run.done[boss[1]] = nil
        end
    end
    self:update()
end

function Hud:openGuide()
    local boss = type(self.view) == "number" and { self.view } or self.plan.boss
    self.ui:openFromOutside("dungeonGuide", { key = self.key, group = boss and self:group(boss[1]) })
end
