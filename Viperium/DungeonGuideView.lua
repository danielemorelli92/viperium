local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model, Guide = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonGuide
local Picker, Portrait, Strip = addon.DungeonPickerView, addon.BossPortrait, addon.DungeonStrip
local Diagram = addon.DungeonGuideDiagram
-- Avventure › Guida: how to clear a dungeon. The way through, the enemies
-- and the bosses are on the left; on the right the chosen one, with the
-- positions drawn from above and each ability as a card that says what to do.
local View = {}
View.__index = View
addon.DungeonGuideView = View

local gap = 10
local rowHeight, rowGap, captionHeight = 62, 6, 26
local headHeight, diagramHeight = 92, 190
local iconSize = 36

-- A round token with a glyph, for the rows that are not a boss.
local function newGlyph(parent, size)
    local token = CreateFrame("Frame", nil, parent)
    token:SetSize(size, size)
    token.ring = Theme.disc(token, size, colors.frame, "BORDER", 0)
    token.ring:SetPoint("CENTER")
    Theme.disc(token, size - 5, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER")
    token.glyph = token:CreateTexture(nil, "ARTWORK")
    token.glyph:SetSize(math.floor(size * 0.52), math.floor(size * 0.52))
    token.glyph:SetPoint("CENTER")
    return token
end

function View.new(core, frame, heading, openGroup, openLoot)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, rows = {}, pools = {}, used = {} }, View)
    self.page = CreateFrame("Frame", nil, pane)
    self.page:SetAllPoints()
    self.strip = Strip.new(core, self.page, L.activityOpenLoot, {
        pick = function()
            self:showPicker(true)
        end,
        group = openGroup,
        other = openLoot and function()
            openLoot(self.key, self.chosen.group)
        end,
    })
    self.list = Theme.plate(self.page)
    self.listScroll = Widgets.scrollFrame(self.list)
    self.caption = Theme.text(self.listScroll.content, "meta", colors.goldTitle)
    self.caption:SetText(L.dungeonGuideEncounters)
    self:buildPanel()
    self.picker = Picker.new(pane, core.platform, function(key)
        self:open(key)
    end, function()
        self:showPicker(false)
    end)
    pane:HookScript("OnSizeChanged", function(_, width, height)
        self:arrange(width, height)
    end)
    return self
end

function View:buildPanel()
    self.panel = Theme.plate(self.page)
    local head = CreateFrame("Frame", nil, self.panel)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(headHeight)
    Theme.rectangle(head, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(head, "BOTTOM", colors.frame, 1, "ARTWORK")
    self.face = Portrait.new(head, 74)
    self.face:SetPoint("LEFT", 14, 0)
    self.badge = newGlyph(head, 74)
    self.badge:SetPoint("LEFT", 14, 0)
    self.bossName = Theme.text(head, "page", colors.goldBright)
    self.bossName:SetPoint("TOPLEFT", 104, -22)
    self.bossName:SetPoint("RIGHT", -12, 0)
    self.bossName:SetWordWrap(false)
    self.bossMeta = Theme.text(head, "meta", colors.secondary)
    self.bossMeta:SetPoint("TOPLEFT", 104, -52)
    self.bossMeta:SetPoint("RIGHT", -12, 0)
    self.bossMeta:SetWordWrap(false)
    local body = CreateFrame("Frame", nil, self.panel)
    body:SetPoint("TOPLEFT", 0, -headHeight - 1)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    self.scroll = Widgets.scrollFrame(body)
    self.diagram = Diagram.new(self.scroll.content, diagramHeight)
end

function View:member()
    local roster = self.core.roster
    return roster and roster.members and roster.members[self.core.character]
end

function View:showPicker(shown)
    self.picking = shown
    if shown then
        local member = self:member()
        self.picker:show(self.key, member and member.level, function()
            return 0
        end)
    else
        self.picker.pane:Hide()
        self:layoutPage()
    end
    self.page:SetShown(not shown)
end

--- Opens a dungeon, on one of its encounters when it is given.
function View:open(key, group)
    local journal = Catalogue.lootGroups(key)
    if not journal then
        return
    end
    self.key, Catalogue.chosen = key, key
    self.guide = Guide.get(key)
    self.entries = { { kind = "overview", glyph = "arrow", name = L.dungeonGuideOverview } }
    if #self.guide.mobs > 0 then
        self.entries[2] = { kind = "mobs", glyph = "kill", name = L.dungeonGuideMobs }
    end
    self.chosen, self.count = self.entries[1], 0
    for _, source in ipairs(journal.groups) do
        if source.index then
            local entry = {
                kind = "boss",
                group = source,
                name = Widgets.display(Catalogue.sourceName(source)),
                guide = self.guide.bosses[source.id],
            }
            self.entries[#self.entries + 1], self.count = entry, self.count + 1
            if group == source then
                self.chosen = entry
            end
        end
    end
    self.strip:set(key, self:member())
    self.reveal = true
    self.scroll:SetVerticalScroll(0)
    self:showPicker(false)
end

function View:choose(entry)
    self.chosen = entry
    self.scroll:SetVerticalScroll(0)
    self:layoutList()
    self:layoutPanel()
end

function View:arrange(width, height)
    width, height = width or self.pane:GetWidth() or 0, height or self.pane:GetHeight() or 0
    if width <= 0 or (self.width == width and self.height == height) then
        return
    end
    self.width, self.height = width, height
    self.picker:arrange(width, height)
    self:layoutPage()
end

function View:layoutPage()
    if not self.width or not self.key then
        return
    end
    -- A small window keeps only the portraits, as in Bottini.
    self.compact = self.width < 720
    local left, top = self.compact and 92 or 276, Strip.height + gap
    self.strip:arrange(self.width)
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", 0, -top)
    self.list:SetPoint("BOTTOMLEFT", 0, 0)
    self.list:SetWidth(left)
    self.rowWidth = left - 28
    self.panel:ClearAllPoints()
    self.panel:SetPoint("TOPLEFT", left + gap, -top)
    self.panel:SetPoint("BOTTOMRIGHT", 0, 0)
    self.bodyWidth = self.width - left - gap - 48
    self:layoutList()
    self:layoutPanel()
end

function View:listRow(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.surface(self.listScroll.content, function(control)
        self:choose(control.entry)
    end)
    row:SetHeight(rowHeight)
    row.edge:Hide()
    row.lip:Hide()
    row.edges = Theme.outline(row, colors.divider)
    row.face = Portrait.new(row, 50)
    row.face:SetPoint("LEFT", 8, 0)
    row.badge = newGlyph(row, 50)
    row.badge:SetPoint("LEFT", 8, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 68, -13)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.info = Theme.text(row, "meta", colors.muted)
    row.info:SetPoint("TOPLEFT", 68, -34)
    row.info:SetPoint("RIGHT", -8, 0)
    row.info:SetWordWrap(false)
    row:HookScript("OnEnter", function(control)
        if self.compact then
            Theme.showTooltip(control, control.name:GetText())
        end
    end)
    row:HookScript("OnLeave", Theme.hideTooltip)
    self.rows[index] = row
    return row
end

-- The plan of an encounter in two words.
local function planName(entry)
    return entry.guide and L.dungeonGuidePlans[entry.guide.plan][1] or L.dungeonGuideMissing
end

-- Shows an entry on a pair of tokens: portrait for a boss, glyph otherwise.
function View:setToken(face, badge, entry)
    face:SetShown(entry.kind == "boss")
    badge:SetShown(entry.kind ~= "boss")
    if entry.kind == "boss" then
        Portrait.set(face, self.core.platform, entry.group)
    else
        Diagram.glyph(badge.glyph, entry.glyph, colors.goldTitle)
    end
end

function View:layoutList()
    local y = 6
    self.caption:Hide()
    for index, entry in ipairs(self.entries) do
        if entry.kind == "boss" and not self.caption:IsShown() then
            self.caption:ClearAllPoints()
            self.caption:SetPoint("TOPLEFT", 8, -y - 7)
            self.caption:Show()
            y = y + captionHeight
        end
        local row, chosen = self:listRow(index), entry == self.chosen
        row.entry = entry
        row:SetWidth(self.rowWidth)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -y)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
        self:setToken(row.face, row.badge, entry)
        Theme.setText(row.name, entry.name)
        row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
        local info = entry.kind == "overview" and L.dungeonGuideOverviewInfo
            or entry.kind == "mobs" and L.dungeonGuideMobsInfo
            or planName(entry)
        local rare = entry.group and entry.group.rare
        Theme.setText(row.info, rare and L.dungeonLootRare .. " · " .. info or info)
        row.info:SetTextColor(unpack(rare and colors.sky or chosen and colors.secondary or colors.muted))
        row.name:SetShown(not self.compact)
        row.info:SetShown(not self.compact)
        row:Show()
        -- A boss chosen in Bottini may be below the visible rows.
        if self.reveal and chosen then
            local visible = self.height - Strip.height - gap
            self.listScroll:SetVerticalScroll(math.max(0, y + rowHeight + rowGap - visible))
        end
        y = y + rowHeight + rowGap
    end
    self.reveal = nil
    for index = #self.entries + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.listScroll.content:SetSize(self.rowWidth + 6, y)
end

-- The body is a column of blocks; each kind keeps the widgets it made.
function View:block(kind, create)
    local pool = self.pools[kind] or {}
    self.pools[kind] = pool
    local index = (self.used[kind] or 0) + 1
    self.used[kind] = index
    local block = pool[index]
    if not block then
        block = create(self.scroll.content)
        pool[index] = block
    end
    block:ClearAllPoints()
    block:SetPoint("TOPLEFT", 12, -self.y)
    block:Show()
    return block
end

local function textHeight(region, least)
    return math.max(least, math.ceil(region:GetStringHeight() or 0))
end

function View:addTitle(text)
    self.y = self.y + 4
    local title = self:block("title", function(parent)
        return Theme.text(parent, "meta", colors.goldTitle)
    end)
    Theme.setText(title, text)
    self.y = self.y + 21
end

function View:addText(text, muted)
    local line = self:block("text", function(parent)
        local region = Theme.text(parent, "body", colors.text)
        region:SetWordWrap(true)
        return region
    end)
    Theme.font(line, muted and "meta" or "body")
    line:SetTextColor(unpack(muted and colors.muted or colors.text))
    line:SetWidth(self.bodyWidth)
    Theme.setText(line, text)
    self.y = self.y + textHeight(line, 14) + 10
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
function View:addStep(text, number, glyph, color, label)
    local step = self:block("step", newStep)
    local left = label and 98 or 36
    step:SetWidth(self.bodyWidth)
    step.text:ClearAllPoints()
    step.text:SetPoint("TOPLEFT", left, -5)
    step.text:SetWidth(self.bodyWidth - left)
    Theme.setText(step.text, text)
    Theme.setText(step.number, number and tostring(number) or "")
    Theme.setText(step.label, label or "")
    step.glyph:SetShown(glyph ~= nil)
    if glyph then
        Diagram.glyph(step.glyph, glyph, color or colors.goldTitle)
        step.label:SetTextColor(unpack(color or colors.goldTitle))
    end
    local height = textHeight(step.text, 18) + 10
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

function View:addCard(ability)
    local card = self:block("card", newCard)
    local name, icon = Guide.spell(self.core.platform, ability, self.core.fieldData)
    card:SetWidth(self.bodyWidth)
    Theme.setChip(card.chip, Guide.actions[ability.action], L.dungeonGuideActions[ability.action])
    Theme.setText(card.name, Widgets.display(name))
    card.text:SetWidth(self.bodyWidth - 68)
    Theme.setText(card.text, ability.advice)
    if icon then
        card.icon:SetTexture(icon)
        card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.icon:SetVertexColor(1, 1, 1, 1)
        card.icon:SetSize(iconSize, iconSize)
    else
        -- No spell to show: the glyph of what to do.
        Diagram.glyph(card.icon, ability.action, Theme.chipStyles[Guide.actions[ability.action]][3])
        card.icon:SetSize(24, 24)
    end
    local height = math.max(iconSize + 20, 30 + textHeight(card.text, 16) + 10)
    card:SetHeight(height)
    self.y = self.y + height + 6
end

function View:layoutOverview()
    self:addTitle(L.dungeonGuideRoute)
    for index, step in ipairs(self.guide.route) do
        self:addStep(step, index)
    end
    if #self.guide.tips > 0 then
        self:addTitle(L.dungeonGuideTips)
        for _, tip in ipairs(self.guide.tips) do
            self:addStep(tip, nil, "watch")
        end
    end
    self:addText(L.dungeonGuideSource, true)
end

local roles = {
    { "tank", "tank", "TANK" },
    { "healer", "heal", "HEALER" },
    { "damage", "melee", "DAMAGER" },
}

function View:layoutBoss(entry)
    local boss = entry.guide
    if not boss then
        self:addText(L.dungeonGuideMissingText)
        return
    end
    self:addText(boss.summary)
    self:addTitle(L.dungeonGuidePositions)
    local pane = self.diagram.pane
    pane:ClearAllPoints()
    pane:SetPoint("TOPLEFT", 12, -self.y)
    pane:Show()
    self.diagram:set(self.core.platform, boss.plan, entry.group, self.bodyWidth)
    self.y = self.y + diagramHeight + 8
    if #boss.abilities > 0 then
        self:addTitle(L.dungeonGuideAbilities)
        for _, ability in ipairs(boss.abilities) do
            self:addCard(ability)
        end
    end
    self:addTitle(L.dungeonGuideRoleTitle)
    for index, role in ipairs(roles) do
        local text = boss.roles[role[1]] or L.dungeonGuidePlans[boss.plan][index + 1]
        self:addStep(text, nil, role[2], Theme.roleColors[role[3]], L.dungeonGuideRoleNames[role[1]])
    end
    self:addText(boss.classic and L.dungeonGuideClassic or L.dungeonGuideSource, true)
end

function View:layoutPanel()
    local entry = self.chosen
    self:setToken(self.face, self.badge, entry)
    Theme.setText(self.bossName, entry.name)
    local meta = entry.kind == "overview" and L.dungeonGuideOverviewInfo or L.dungeonGuideMobsInfo
    if entry.group then
        meta = L.dungeonLootPosition:format(entry.group.index, self.count)
        if entry.group.rare then
            meta = meta .. " · " .. L.dungeonLootRare
        end
        meta = meta .. " · " .. planName(entry)
    end
    Theme.setText(self.bossMeta, meta)
    self.used, self.y = {}, 10
    self.diagram.pane:Hide()
    if entry.kind == "overview" then
        self:layoutOverview()
    elseif entry.kind == "mobs" then
        for _, mob in ipairs(self.guide.mobs) do
            self:addCard(mob)
        end
        self:addText(L.dungeonGuideSource, true)
    else
        self:layoutBoss(entry)
    end
    for kind, pool in pairs(self.pools) do
        for index = (self.used[kind] or 0) + 1, #pool do
            pool[index]:Hide()
        end
    end
    self.scroll.content:SetSize(self.bodyWidth + 24, self.y + 6)
end

function View:refresh()
    local platform = self.core.platform
    -- Entering a dungeon opens its guide; otherwise it follows Bottini.
    local current = Model.current(platform)
    local entered = current ~= self.current and current
    self.current = current
    local wanted = entered or Catalogue.chosen or not self.key and Model.start(self.core, self:member())
    if wanted and wanted ~= self.key then
        self:open(wanted)
    end
    self:arrange()
    Portrait.settle(platform)
end
