local _, addon = ...
-- The window of Seguimi itself: the frame with its header and its controls, the
-- place, the width and the transparency that the player gives it, and how its
-- parts are laid out one below the other.
local Theme, Window = addon.Theme, addon.GuideWindow
local colors, texts = Theme.colors, addon.L.dungeonWalk
local Hud = addon.DungeonWalkHud
local PAD, FACE = Hud.pad, Hud.face

-- The width and the height the player may give to the window, and how much of its grounds
-- may go. Without a height the window is as tall as what it shows.
local size = { default = 264, least = 232, most = 720, low = 136, high = 900 }
-- The ready shapes, in the line under the transparency.
local shapes = { tall = {}, wide = { 460, 200 }, low = { 264, 190 } }
local clear = { most = 70, step = 10 }

local function bounded(value, least, most, default)
    return type(value) == "number" and value == value and math.max(least, math.min(most, value)) or default
end

--- The width chosen, in units, how transparent the grounds are, in percent, and the
--- height that the window may not pass, if one was chosen.
function Hud:measures()
    local saved = self:saved()
    return bounded(saved.width, size.least, size.most, size.default),
        bounded(saved.clear, 0, clear.most, 0),
        bounded(saved.height, size.low, size.high, nil)
end

--- Gives it another width and height, those by default without numbers; without a height
--- alone it keeps the one it has. The side on the left and the top stay where they are.
function Hud:resize(width, height)
    local card, saved = self.card, self:saved()
    local before, _, tall = self:measures()
    saved.width = width and bounded(math.floor(width + 0.5), size.least, size.most) or nil
    if height or not width then
        saved.height = height and bounded(math.floor(height + 0.5), size.low, size.high) or nil
    end
    local now, _, limit = self:measures()
    if now == before and limit == tall then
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

--- Puts away the map of the road, or where everyone stands at a boss, or brings it back. Each
--- is remembered by itself. Where it does not fit, the window grows for that step only, and
--- closing it again changes nothing: in a larger window the map is there.
function Hud:toggleFigure()
    Theme.hideTooltip()
    local saved, key = self:saved(), self.facing and "unplaced" or "unmapped"
    local shown = self.figured
    saved[key] = shown and not self.peeked or nil
    self.grown = not shown and self.plan.step or nil
    self:refresh()
end

function Hud:fade(percent)
    local value = bounded(percent, 0, clear.most)
    self:saved().clear = value > 0 and value or nil
    self:refresh()
end

-- The line of the transparency under the header, opened by its sign. The size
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
    return self:shaping(self.tunes and y + 29 or y)
end

-- The line of the ready shapes, that of now lit: the only way to them without a mouse.
function Hud:shaping(y)
    local card = self.card
    local row = card.shapeRow
    if not row then
        row = Window.shapeRow(card, texts.shape, texts.shapes, function(id)
            Theme.hideTooltip()
            -- Each shape says where the map is: one put away before comes back.
            local saved = self:saved()
            saved.unmapped, saved.unplaced, self.grown = nil, nil, nil
            self:resize(shapes[id][1], shapes[id][2])
            self:refresh()
        end)
        card.shapeRow = row
    end
    local saved = self:saved()
    for id, control in pairs(row.shapes) do
        Window.styleTab(control, saved.width == shapes[id][1] and saved.height == shapes[id][2])
    end
    row:SetShown(self.tunes == true)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", PAD, -y)
    row:SetWidth(self.inner)
    return self.tunes and y + 30 or y
end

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
        -- The lines under the sign of the look are not part of the height chosen, and neither
        -- is that of the folded window or of a list.
        start = function()
            return card:GetWidth(), card:GetHeight() - self.tuned
        end,
        change = function(width, height)
            self:resize(width, self.sized and height or nil)
        end,
        reset = function()
            self:resize(nil)
        end,
    })
    Window.addStep(card)
    -- By default at the left, under the group's frames.
    card.place = Window.movable(card, header, {
        saved = function()
            return self:saved()
        end,
        x = -0.5,
        y = 0.12,
        side = 16,
    })
end

function Hud:build()
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    Theme.solid(card)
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
    card.map = addon.DungeonGuideDiagram.new(card)
    card.tip = Theme.text(card, "meta", colors.secondary)
    card.tip:SetWordWrap(true)
    card.ending = Theme.text(card, "meta", colors.goldTitle)
    card.ending:SetWordWrap(true)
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
    card.figure = Hud.button(card, texts.map, texts.figureTip, function()
        self:toggleFigure()
    end)
    local function list()
        self.listing = not self.listing or nil
        self:refresh()
    end
    card.list = Hud.button(card, texts.steps, texts.stepsTip, list)
    card.stepsSign = Window.signButton(card, "activities", texts.steps, texts.stepsTip, list)
    card.shut = Hud.button(card, texts.shut, texts.mapTip, list)
    -- An advice that did not fit never goes in silence.
    card.missing = Hud.button(card, "!", nil, function()
        Theme.hideTooltip()
        self.told = self.plan.step
        self:refresh()
    end)
    card.missing:SetSize(18, 18)
    card.missing.label:SetTextColor(unpack(colors.goldBright))
    Theme.hint(card.missing, function(control)
        return texts.missing, { control.words }
    end)
    card.forward = Hud.button(card, texts.forward, texts.forwardTip, function()
        self:turn(self.run.back and self.run.back.page + 1 or 1)
    end)
    card.whole = Hud.button(card, texts.whole, texts.wholeTip, function()
        self:fromEntrance()
    end)
    card.change = Hud.button(card, texts.change, texts.changeTip, function()
        self:choose(nil)
    end)
    card:Hide()
    self.card = card
    return card
end

-- Where the parts that follow go: from `left`, as wide as `inner`.
function Hud:column(left, inner)
    self.left, self.inner = left, inner
end

-- A wrapped text below what is there already; returns the space it takes.
function Hud:write(region, text, y, left)
    Theme.setText(region, text)
    region:ClearAllPoints()
    left = left or self.left
    region:SetPoint("TOPLEFT", left, -y)
    region:SetWidth(self.left + self.inner - left)
    region:Show()
    return math.max(14, math.ceil(region:GetStringHeight() or 0))
end

-- The title of the window in one line, smaller when the name is long.
function Hud:writeTitle(title, y, left, right)
    self:write(self.card.title, title, y, left)
    Theme.fitText(
        self.card.title,
        title,
        "panel",
        self.left + self.inner - (left or self.left) - (right or 0)
    )
end

-- Buttons side by side, as wide as the column.
function Hud:placeButtons(y, shown)
    local width = (self.inner - 6 * (#shown - 1)) / #shown
    for index, control in ipairs(shown) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", self.left + (index - 1) * (width + 6), -y)
        control:SetWidth(width)
        Theme.buttonFont(control, Theme.fitText(control.label, control.label:GetText(), "meta", width - 10))
        control:Show()
    end
    return y + 22
end

-- The buttons at the foot, the one to press in gold.
function Hud:placeActions(y, shown, main)
    return Window.placeActions(self.card, shown, self.left, y, self.inner, main)
end

function Hud:hideParts()
    local card = self.card
    for _, region in ipairs({
        card.kind,
        card.room,
        card.face,
        card.way,
        card.map.pane,
        card.tip,
        card.ending,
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
        card.figure,
        card.missing,
        card.stepsSign,
        -- Made with the first close view: last, so that none is lost before it.
        card.view,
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

function Hud:settle(height)
    local card = self.card
    card:SetHeight(height)
    card.place()
    card:Show()
end
