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

--- One of a few ways to choose from, in a line.
function Blocks:choice(caption, list, chosen, choose)
    local row = self:block("choice", function(parent)
        local pane = CreateFrame("Frame", nil, parent)
        pane.caption = Theme.text(pane, "meta", colors.goldTitle)
        pane.caption:SetPoint("LEFT")
        pane.bar = Theme.segmentedBar(pane, 30, function(id)
            pane.choose(id)
        end)
        pane.bar:SetPoint("LEFT", pane.caption, "RIGHT", 12, 0)
        return pane
    end)
    row:SetSize(self.width, 30)
    row.choose = choose
    Theme.setText(row.caption, caption)
    local items = {}
    for index, entry in ipairs(list) do
        items[index] = { entry.id, entry.name }
    end
    row.bar.current = chosen
    row.bar:set(items)
    self.y = self.y + 38
end

local questMarks = { take = "!", hand = "?" }
--- A quest of the player on the map beside: its sign, its name and what to do there.
function Blocks:quest(platform, quest)
    local id, about, kind = unpack(quest)
    local row = self:block("quest", function(parent)
        local pane = CreateFrame("Frame", nil, parent)
        Theme.disc(pane, 22, Diagram.questColor, "BORDER", 0):SetPoint("TOPLEFT", 2, -2)
        Theme.disc(pane, 18, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("TOPLEFT", 4, -4)
        pane.sign = Theme.text(pane, "body", Diagram.questColor)
        pane.sign:SetPoint("CENTER", pane, "TOPLEFT", 13, -13)
        pane.glyph = Theme.disc(pane, 9, Diagram.questColor, "ARTWORK")
        pane.glyph:SetPoint("CENTER", pane, "TOPLEFT", 13, -13)
        pane.count = Theme.text(pane, "body", colors.secondary)
        pane.count:SetPoint("TOPRIGHT", 0, -1)
        pane.name = Theme.text(pane, "body", colors.goldTitle)
        pane.name:SetPoint("TOPLEFT", 36, -1)
        pane.about = Theme.text(pane, "body", colors.text)
        pane.about:SetPoint("TOPLEFT", 36, -18)
        pane.about:SetWordWrap(true)
        return pane
    end)
    Theme.setText(row.sign, questMarks[kind] or "")
    row.glyph:SetShown(not questMarks[kind])
    Theme.setText(row.count, quest[4] or "")
    Theme.setText(row.name, Widgets.display(addon.GameNames.quest(id, (addon.DungeonCatalogue.quest(id) or addon.DungeonData.steps[id]).name)))
    about = about or L.dungeonMapKinds[kind]
    row.about:SetWidth(self.width - 36)
    Theme.setText(row.about, (about:gsub("^%l", string.upper)))
    local height = 18 + Blocks.height(row.about, 16) + 8
    row:SetSize(self.width, height)
    self.y = self.y + height
end

--- What the signs of a map mean: only those that are on it.
function Blocks:legend(ways)
    local list, seen = {}, {}
    if #ways.roads > 0 then
        list[1] = { "dots", colors.goldBright, L.dungeonMapLegend.road }
    end
    if #ways.detours > 0 then
        list[#list + 1] = { "dots", Diagram.questColor, L.dungeonMapLegend.detour }
    end
    for _, mark in ipairs(ways.marks) do
        if not seen[mark[1]] then
            seen[mark[1]] = true
            list[#list + 1] = { mark[1], Diagram.questColor, L.dungeonMapLegend[mark[1]] }
        end
    end
    local x = self.x
    for _, entry in ipairs(list) do
        local cell = self:block("legend", function(parent)
            local pane = CreateFrame("Frame", nil, parent)
            pane.dots = {}
            for index = 1, 3 do
                pane.dots[index] = Theme.disc(pane, 6, colors.frame)
                pane.dots[index]:SetPoint("LEFT", (index - 1) * 9, 0)
            end
            pane.sign = Theme.text(pane, "body", colors.text)
            pane.sign:SetPoint("LEFT", 8, 0)
            pane.glyph = Theme.disc(pane, 9, Diagram.questColor, "ARTWORK")
            pane.glyph:SetPoint("LEFT", 8, 0)
            pane.text = Theme.text(pane, "meta", colors.secondary)
            pane.text:SetPoint("LEFT", 30, 0)
            return pane
        end)
        local kind, color = entry[1], entry[2]
        for _, dot in ipairs(cell.dots) do
            dot:SetShown(kind == "dots")
            dot:SetVertexColor(unpack(color))
        end
        cell.sign:SetTextColor(unpack(color))
        Theme.setText(cell.sign, questMarks[kind] or "")
        cell.glyph:SetShown(kind == "work")
        Theme.setText(cell.text, entry[3])
        local width = 30 + (cell.text:GetStringWidth() or 60) + 16
        if x + width > self.x + self.width + 16 then
            x, self.y = self.x, self.y + 18
        end
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", x, -self.y)
        cell:SetSize(width, 18)
        x = x + width
    end
    self.y = self.y + 24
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
    step.glyph:SetShown(glyph ~= nil and glyph ~= "dot")
    local plain = glyph == "dot"
    step.ring:SetShown(not plain)
    step.hole:SetShown(not plain)
    step.dot:SetShown(plain)
    if plain then
        step.text:SetPoint("TOPLEFT", 28, -5)
        step.text:SetWidth(width - 28)
    elseif glyph then
        Diagram.glyph(step.glyph, glyph, color or colors.goldTitle)
        step.label:SetTextColor(unpack(color or colors.goldTitle))
    end
    local height = Blocks.height(step.text, 18) + 10
    height = math.max(28, height)
    step:SetHeight(height)
    self.y = self.y + height + 2 + (own and 9 or 0)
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
