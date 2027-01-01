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
    local unit = Theme.shape(step.panel, "right") and Theme.cornerUnit or 1
    step.panel:SetPoint("TOPLEFT", -12 * unit, 7 * unit)
    step.panel:SetPoint("BOTTOMRIGHT", 12 * unit, -5 * unit)
    step.bar = Theme.rectangle(step, colors.gold, "BORDER")
    step.bar:SetPoint("TOPLEFT", step.panel)
    step.bar:SetPoint("BOTTOMLEFT", step.panel)
    step.bar:SetWidth(3)
    step.ring = Theme.disc(step, 26, colors.frame, "BORDER", 0)
    step.ring:SetPoint("TOPLEFT")
    step.hole = Theme.disc(step, 22, Theme.hex("#0E1713"), "BORDER", 1)
    step.hole:SetPoint("TOPLEFT", 2, -2)
    step.dot = Theme.disc(step, 6, colors.goldTitle, "BORDER", 1)
    step.dot:SetPoint("CENTER", step, "TOPLEFT", 13, -13)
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
-- is "own" for what the player does, "other" for what somebody else does. With neither
-- number nor glyph it is a point of a list.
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
    local plain = number == nil and glyph == nil
    step.ring:SetShown(not plain)
    step.hole:SetShown(not plain)
    step.dot:SetShown(plain)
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

local function newWay(parent)
    local card = CreateFrame("Button", nil, parent)
    Theme.roundBox(card, colors.surface, colors.divider)
    card.chosen = CreateFrame("Frame", nil, card)
    card.chosen:SetAllPoints()
    Theme.roundLine(card.chosen, colors.goldTitle, nil, "OVERLAY")
    card.disc = Theme.disc(card, 14, colors.goldTitle, "ARTWORK", 0)
    card.disc:SetPoint("TOPLEFT", 12, -11)
    card.hole = Theme.disc(card, 10, Theme.hex("#0E1713"), "ARTWORK", 1)
    card.hole:SetPoint("CENTER", card.disc)
    card.dot = Theme.disc(card, 6, colors.goldTitle, "ARTWORK", 2)
    card.dot:SetPoint("CENTER", card.disc)
    card.time = Theme.text(card, "body", colors.secondary)
    card.time:SetPoint("TOPRIGHT", -12, -10)
    card.name = Theme.text(card, "body", colors.goldTitle)
    card.name:SetPoint("TOPLEFT", 34, -10)
    card.name:SetWordWrap(false)
    card.rows = {}
    card:SetScript("OnClick", function(control)
        control.choose()
    end)
    return card
end

--- The ways to choose from, side by side to compare them: { id, name, time?, rows },
--- each row { caption, text, color? }. The cards of a line are equally tall.
function Blocks:ways(list, chosen, columns, choose)
    local gap, captions = 12, 78
    local width = math.floor((self.width - (columns - 1) * gap) / columns)
    for first = 1, #list, columns do
        local cards, tallest = {}, 0
        for index = first, math.min(first + columns - 1, #list) do
            local way, card = list[index], self:block("way", newWay)
            card:SetPoint("TOPLEFT", self.x + (index - first) * (width + gap), -self.y)
            card.choose = function()
                choose(way.id)
            end
            local selected = way.id == chosen
            card.chosen:SetShown(selected)
            card.dot:SetShown(selected)
            Theme.setText(card.time, way.time or "")
            Theme.fitText(card.name, way.name, "body", width - 56 - (card.time:GetStringWidth() or 0))
            local y = 34
            for number, row in ipairs(way.rows) do
                local line = card.rows[number]
                if not line then
                    line =
                        { Theme.text(card, "meta", colors.secondary), Theme.text(card, "body", colors.text) }
                    line[2]:SetWordWrap(true)
                    card.rows[number] = line
                end
                line[1]:SetPoint("TOPLEFT", 12, -y - 1)
                line[2]:SetPoint("TOPLEFT", 12 + captions, -y)
                line[2]:SetWidth(width - captions - 24)
                line[2]:SetTextColor(unpack(row[3] or colors.text))
                Theme.setText(line[1], row[1])
                Theme.setText(line[2], row[2])
                line[1]:Show()
                line[2]:Show()
                y = y + Blocks.height(line[2], 14) + 6
            end
            for number = #way.rows + 1, #card.rows do
                card.rows[number][1]:Hide()
                card.rows[number][2]:Hide()
            end
            cards[#cards + 1], tallest = card, math.max(tallest, y + 6)
        end
        for _, card in ipairs(cards) do
            card:SetSize(width, tallest)
        end
        self.y = self.y + tallest + gap
    end
end

--- A quest of the player on the map beside: { kind, title, about, count? }. A click
--- opens its page.
function Blocks:quest(quest, open)
    local row = self:block("quest", function(parent)
        local pane = CreateFrame("Button", nil, parent)
        pane.light = Theme.rectangle(pane, colors.surface)
        pane.light:SetAllPoints()
        pane.light:Hide()
        pane:SetScript("OnEnter", function(control)
            control.light:Show()
        end)
        pane:SetScript("OnLeave", function(control)
            control.light:Hide()
        end)
        pane.sign = Diagram.questSign(pane, 22)
        pane.sign:SetPoint("TOPLEFT", 2, -4)
        pane.count = Theme.text(pane, "body", colors.secondary)
        pane.count:SetPoint("TOPRIGHT", -4, -3)
        pane.title = Theme.text(pane, "body", colors.goldTitle)
        pane.title:SetPoint("TOPLEFT", 36, -3)
        pane.title:SetWordWrap(false)
        pane.about = Theme.text(pane, "body", colors.text)
        pane.about:SetPoint("TOPLEFT", 36, -20)
        pane.about:SetWordWrap(true)
        return pane
    end)
    row:SetScript("OnClick", open)
    Diagram.setQuestSign(row.sign, quest.kind)
    Theme.setText(row.count, quest.count or "")
    Theme.fitText(row.title, quest.title, "body", self.width - 44 - (row.count:GetStringWidth() or 0))
    row.about:SetWidth(self.width - 40)
    Theme.setText(row.about, quest.about)
    local height = 20 + Blocks.height(row.about, 16) + 6
    row:SetSize(self.width, height)
    self.y = self.y + height + 2
end

local function newLegend(parent)
    local cell = CreateFrame("Frame", nil, parent)
    cell.arrows = {}
    for index = 1, 2 do
        local arrow = Diagram.arrow(cell, 12)
        for _, part in ipairs(arrow) do
            part:SetPoint("CENTER", cell, "LEFT", 6 + (index - 1) * 13, 0)
            part:SetRotation(-math.pi / 2)
        end
        cell.arrows[index] = arrow
    end
    cell.sign = Diagram.questSign(cell, 18)
    cell.sign:SetPoint("LEFT", 4, 0)
    cell.text = Theme.text(cell, "meta", colors.secondary)
    cell.text:SetPoint("LEFT", 30, 0)
    return cell
end

--- What the signs of a map mean (DungeonMapWays.of): only those that are on it.
function Blocks:legend(ways)
    local texts, list, seen = L.dungeonMap.legend, {}, {}
    if ways.road then
        list[1] = { text = texts.road, color = colors.goldBright }
    end
    if ways.detours then
        list[#list + 1] = { text = texts.detour, color = Diagram.questColor }
    end
    for _, sign in ipairs(ways.signs) do
        if not seen[sign.kind] then
            seen[sign.kind], list[#list + 1] = true, { text = texts[sign.kind], kind = sign.kind }
        end
    end
    if #list == 0 then
        return
    end
    local left, start = 0, self.x
    for _, entry in ipairs(list) do
        local cell = self:block("legend", newLegend)
        Theme.setText(cell.text, entry.text)
        for _, arrow in ipairs(cell.arrows) do
            arrow:show(entry.color ~= nil)
            arrow[2]:SetVertexColor(unpack(entry.color or colors.goldBright))
        end
        cell.sign:SetShown(entry.kind ~= nil)
        Diagram.setQuestSign(cell.sign, entry.kind)
        local width = 30 + math.ceil(cell.text:GetStringWidth() or 60)
        if left > 0 and left + width > self.width then
            left, self.y = 0, self.y + 20
        end
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", start + left, -self.y)
        cell:SetSize(width, 18)
        left = left + width + 16
    end
    self.y = self.y + 26
end

--- One line for what is not needed now: a click opens it (`open`) or closes it.
function Blocks:fold(text, note, open, onClick)
    self.y = self.y + 4
    local fold = self:block("fold", Widgets.fold)
    fold:SetWidth(self.width)
    fold.onClick = onClick
    Theme.setText(fold.title, text)
    Theme.setText(fold.note, note or "")
    Theme.setIcon(fold.arrow, open and "down" or "right")
    self.y = self.y + 34 + (open and 6 or 0)
end

local function newCard(parent)
    local card = CreateFrame("Frame", nil, parent)
    Theme.roundBox(card, colors.surface, colors.divider)
    card.back = CreateFrame("Frame", nil, card)
    card.back:SetSize(iconSize + 4, iconSize + 4)
    card.back:SetPoint("TOPLEFT", 8, -8)
    Theme.roundBox(card.back, Theme.hex("#0E1713"), colors.frame, nil, "OVERLAY")
    card.icon = card.back:CreateTexture(nil, "ARTWORK")
    card.icon:SetPoint("CENTER")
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
