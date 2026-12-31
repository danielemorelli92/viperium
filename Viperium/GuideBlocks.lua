local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Diagram = Theme.colors, addon.DungeonGuideDiagram
-- The text column of the guides (dungeons, world events): titles, lines,
-- numbered steps and ability cards, one below the other.
local Blocks = {}
Blocks.__index = Blocks
addon.GuideBlocks = Blocks

local iconSize = 36

function Blocks.new(core, parent)
    return setmetatable(
        { core = core, parent = parent, pools = {}, used = {}, x = 12, y = 0, width = 0 },
        Blocks
    )
end

--- Starts a new column of this width, 12 from the left unless told.
function Blocks:begin(width, left)
    self.used, self.y, self.width, self.x = {}, 10, width, left or 12
end

--- Two columns side by side, the left one taking `share` of the width; what
--- follows starts under the longer one.
function Blocks:split(share, gap, left, right)
    local x, y, width = self.x, self.y, self.width
    self.width = math.floor((width - gap) * share)
    local column = self.width + gap
    left()
    local bottom = self.y
    self.x, self.y, self.width = x + column, y, width - column
    right()
    self.x, self.y, self.width = x, math.max(bottom, self.y), width
end

--- The rows of a list side by side, each row as tall as its longest.
function Blocks:grid(list, columns, gap, draw)
    local x, width = self.x, self.width
    self.width = math.floor((width - (columns - 1) * gap) / columns)
    for index = 1, #list, columns do
        local y, bottom = self.y, self.y
        for column = 0, columns - 1 do
            if list[index + column] then
                self.x, self.y = x + column * (self.width + gap), y
                draw(list[index + column])
                bottom = math.max(bottom, self.y)
            end
        end
        self.y = bottom
    end
    self.x, self.width = x, width
end

--- Hides what the new column left unused and sizes the parent.
function Blocks:finish()
    for kind, pool in pairs(self.pools) do
        for index = (self.used[kind] or 0) + 1, #pool do
            pool[index]:Hide()
        end
    end
    self.parent:SetSize(self.width + 2 * self.x, self.y + 6)
end

-- The body is a column of blocks; each kind keeps the widgets it made.
function Blocks:block(kind, create)
    local pool = self.pools[kind] or {}
    self.pools[kind] = pool
    local index = (self.used[kind] or 0) + 1
    self.used[kind] = index
    local block = pool[index]
    if not block then
        block = create(self.parent)
        pool[index] = block
    end
    block:ClearAllPoints()
    block:SetPoint("TOPLEFT", self.x, -self.y)
    block:Show()
    return block
end

function Blocks.height(region, least)
    return math.max(least, math.ceil(region:GetStringHeight() or 0))
end

function Blocks:title(text)
    self.y = self.y + 4
    local title = self:block("title", function(parent)
        return Theme.text(parent, "meta", colors.goldTitle)
    end)
    Theme.setText(title, text)
    self.y = self.y + 21
end

function Blocks:text(text, muted)
    local line = self:block("text", function(parent)
        local region = Theme.text(parent, "body", colors.text)
        region:SetWordWrap(true)
        return region
    end)
    Theme.font(line, muted and "meta" or "body")
    line:SetTextColor(unpack(muted and colors.muted or colors.text))
    line:SetWidth(self.width)
    Theme.setText(line, text)
    self.y = self.y + Blocks.height(line, 14) + 10
end

--- A drawing (DungeonGuideDiagram); the other arguments go to Diagram:set.
function Blocks:drawing(drawing, ...)
    local pane = self:block("drawing", function(parent)
        local diagram = Diagram.new(parent)
        diagram.pane.diagram = diagram
        return diagram.pane
    end)
    self.y = self.y + pane.diagram:set(self.core.platform, drawing, self.width, ...) + 8
end

local function newStep(parent)
    local step = CreateFrame("Frame", nil, parent)
    -- What is for the player stands on a panel (`tone` "own").
    step.panel = Theme.rectangle(step, colors.surface)
    step.panel:SetPoint("TOPLEFT", -12, 7)
    step.panel:SetPoint("BOTTOMRIGHT", 12, -5)
    step.bar = Theme.rectangle(step, colors.gold, "BORDER")
    step.bar:SetPoint("TOPLEFT", step.panel)
    step.bar:SetPoint("BOTTOMLEFT", step.panel)
    step.bar:SetWidth(3)
    Theme.disc(step, 26, colors.frame, "BORDER", 0):SetPoint("TOPLEFT")
    Theme.disc(step, 22, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("TOPLEFT", 2, -2)
    step.number = Theme.text(step, "meta", colors.goldTitle)
    step.number:SetPoint("CENTER", step, "TOPLEFT", 13, -13)
    step.glyph = step:CreateTexture(nil, "ARTWORK")
    step.glyph:SetSize(16, 16)
    step.glyph:SetPoint("CENTER", step, "TOPLEFT", 13, -13)
    step.label = Theme.text(step, "meta", colors.goldTitle)
    step.label:SetPoint("TOPLEFT", 36, -6)
    step.text = Theme.text(step, "body", colors.text)
    step.text:SetWordWrap(true)
    return step
end

-- A numbered step, or a line with a glyph and maybe a name before it. The `tone`
-- is "own" for what the player does, "other" for what somebody else does.
function Blocks:step(text, number, glyph, color, label, tone)
    local own = tone == "own"
    self.y = self.y + (own and 7 or 0)
    local step = self:block("step", newStep)
    local left, width = label and 98 or 36, self.width - (own and 24 or 0)
    step:SetPoint("TOPLEFT", self.x + (own and 12 or 0), -self.y)
    step:SetWidth(width)
    step.panel:SetShown(own)
    step.bar:SetShown(own)
    step.bar:SetColorTexture(unpack(color or colors.gold))
    step.text:ClearAllPoints()
    step.text:SetPoint("TOPLEFT", left, -5)
    step.text:SetWidth(width - left)
    step.text:SetTextColor(unpack(tone == "other" and colors.secondary or colors.text))
    Theme.setText(step.text, text)
    Theme.setText(step.number, number and tostring(number) or "")
    Theme.setText(step.label, label or "")
    step.glyph:SetShown(glyph ~= nil)
    if glyph then
        Diagram.glyph(step.glyph, glyph, color or colors.goldTitle)
        step.label:SetTextColor(unpack(color or colors.goldTitle))
    end
    local height = Blocks.height(step.text, 18) + 10
    height = math.max(28, height)
    step:SetHeight(height)
    self.y = self.y + height + 2 + (own and 9 or 0)
end

local function newFold(parent)
    local fold = CreateFrame("Button", nil, parent)
    fold:SetHeight(34)
    local line = Theme.rectangle(fold, colors.divider)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1)
    fold.arrow = Theme.icon(fold, "right", 14)
    fold.arrow:SetPoint("LEFT", 6, -1)
    fold.title = Theme.text(fold, "body", colors.goldTitle)
    fold.title:SetPoint("LEFT", 28, -1)
    fold.title:SetWordWrap(false)
    fold.note = Theme.text(fold, "meta", colors.secondary)
    fold.note:SetPoint("RIGHT", -4, -1)
    fold.note:SetWordWrap(false)
    fold:SetScript("OnEnter", function(control)
        control.title:SetTextColor(unpack(colors.goldBright))
    end)
    fold:SetScript("OnLeave", function(control)
        control.title:SetTextColor(unpack(colors.goldTitle))
    end)
    fold:SetScript("OnClick", function(control)
        control.onClick()
    end)
    return fold
end

--- One line for what is not needed now: a click opens it (`open`) or closes it.
function Blocks:fold(text, note, open, onClick)
    self.y = self.y + 4
    local fold = self:block("fold", newFold)
    fold:SetWidth(self.width)
    fold.onClick = onClick
    Theme.setText(fold.title, text)
    Theme.setText(fold.note, note or "")
    Theme.setIcon(fold.arrow, open and "down" or "right")
    self.y = self.y + 34 + (open and 6 or 0)
end

local function newCard(parent)
    local card = CreateFrame("Frame", nil, parent)
    Theme.rectangle(card, colors.surface):SetAllPoints()
    Theme.outline(card, colors.divider)
    card.back = Theme.rectangle(card, colors.frame, "BORDER")
    card.back:SetSize(iconSize + 4, iconSize + 4)
    card.back:SetPoint("TOPLEFT", 8, -8)
    card.well = Theme.rectangle(card, Theme.hex("#0E1713"), "ARTWORK")
    card.well:SetSize(iconSize, iconSize)
    card.well:SetPoint("CENTER", card.back)
    card.icon = card:CreateTexture(nil, "OVERLAY")
    card.icon:SetPoint("CENTER", card.back)
    card.chip = Theme.chip(card, "grey")
    card.chip:SetPoint("TOPRIGHT", -8, -8)
    card.name = Theme.text(card, "body", colors.goldTitle)
    card.name:SetPoint("TOPLEFT", 58, -10)
    card.name:SetPoint("RIGHT", card.chip, "LEFT", -8, 0)
    card.name:SetWordWrap(false)
    card.text = Theme.text(card, "body", colors.text)
    card.text:SetPoint("TOPLEFT", 58, -30)
    card.text:SetWordWrap(true)
    return card
end

function Blocks:card(ability)
    local card = self:block("card", newCard)
    local name, icon = addon.DungeonGuide.spell(self.core.platform, ability)
    card:SetWidth(self.width)
    Theme.setChip(
        card.chip,
        addon.DungeonGuide.actions[ability.action],
        L.dungeonGuideActions[ability.action]
    )
    Theme.fitText(card.name, Widgets.display(name), "body", self.width - 74 - (card.chip:GetWidth() or 0))
    card.text:SetWidth(self.width - 68)
    Theme.setText(card.text, ability.advice)
    if icon then
        card.icon:SetTexture(icon)
        card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.icon:SetVertexColor(1, 1, 1, 1)
        card.icon:SetSize(iconSize, iconSize)
    else
        -- No spell to show: the glyph of what to do.
        Diagram.glyph(
            card.icon,
            ability.action,
            Theme.chipStyles[addon.DungeonGuide.actions[ability.action]][3]
        )
        card.icon:SetSize(24, 24)
    end
    local height = math.max(iconSize + 20, 30 + Blocks.height(card.text, 16) + 10)
    card:SetHeight(height)
    self.y = self.y + height + 6
end
