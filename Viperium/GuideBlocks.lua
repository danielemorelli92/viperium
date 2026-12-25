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
    return setmetatable({ core = core, parent = parent, pools = {}, used = {}, y = 0, width = 0 }, Blocks)
end

--- Starts a new column of this width.
function Blocks:begin(width)
    self.used, self.y, self.width = {}, 10, width
end

--- Hides what the new column left unused and sizes the parent.
function Blocks:finish()
    for kind, pool in pairs(self.pools) do
        for index = (self.used[kind] or 0) + 1, #pool do
            pool[index]:Hide()
        end
    end
    self.parent:SetSize(self.width + 24, self.y + 6)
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
    block:SetPoint("TOPLEFT", 12, -self.y)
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

-- A numbered step, or a line with a glyph and maybe a name before it.
function Blocks:step(text, number, glyph, color, label)
    local step = self:block("step", newStep)
    local left = label and 98 or 36
    step:SetWidth(self.width)
    step.text:ClearAllPoints()
    step.text:SetPoint("TOPLEFT", left, -5)
    step.text:SetWidth(self.width - left)
    Theme.setText(step.text, text)
    Theme.setText(step.number, number and tostring(number) or "")
    Theme.setText(step.label, label or "")
    step.glyph:SetShown(glyph ~= nil)
    if glyph then
        Diagram.glyph(step.glyph, glyph, color or colors.goldTitle)
        step.label:SetTextColor(unpack(color or colors.goldTitle))
    end
    local height = Blocks.height(step.text, 18) + 10
    step:SetHeight(height)
    self.y = self.y + math.max(28, height) + 2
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
    local name, icon = addon.DungeonGuide.spell(self.core.platform, ability, self.core.fieldData)
    card:SetWidth(self.width)
    Theme.setChip(
        card.chip,
        addon.DungeonGuide.actions[ability.action],
        L.dungeonGuideActions[ability.action]
    )
    Theme.setText(card.name, Widgets.display(name))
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
