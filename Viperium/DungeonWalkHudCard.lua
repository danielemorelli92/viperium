local _, addon = ...
-- The window of Seguimi itself: the frame with its header and its controls, the
-- place, the width and the transparency that the player gives it, and how its
-- parts are laid out one below the other.
local Theme, Window = addon.Theme, addon.GuideWindow
local colors, texts = Theme.colors, addon.L.dungeonWalk
local Hud = addon.DungeonWalkHud
local PAD, FACE = Hud.pad, Hud.face

-- The width the player may give to the window, and how much of its grounds may go.
local size = { default = 264, least = 232, most = 420 }
local clear = { most = 70, step = 10 }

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
    card.map = addon.DungeonGuideDiagram.new(card)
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

function Hud:settle(height)
    local card = self.card
    card:SetHeight(height)
    card.title:SetShown(self:saved().collapsed ~= true)
    self:place()
    card:Show()
end
