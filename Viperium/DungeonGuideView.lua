local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model, Guide = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonGuide
local Picker, Portrait, Strip = addon.DungeonPickerView, addon.BossPortrait, addon.DungeonStrip
local Diagram = addon.DungeonGuideDiagram
-- Dungeon & Raid › Guida: how to clear a dungeon. The way through, the enemies
-- and the bosses are on the left; on the right the chosen one, with the
-- positions drawn from above and each ability as a card that says what to do.
local View = {}
View.__index = View
addon.DungeonGuideView = View

local gap = 10
local rowHeight, rowGap, captionHeight = 62, 6, 26
local headHeight = 92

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

function View.new(core, frame, heading, openGroup, openLoot, follow)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, rows = {}, follow = follow }, View)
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
    self.face = Portrait.new(head, 74, true)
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
    self.walk = Theme.actionButton(head, "primary", L.dungeonWalk.open, 100, function()
        self.follow(self.key)
    end, 32)
    self.walk:SetPoint("RIGHT", -14, 0)
    self.walk:HookScript("OnEnter", function(control)
        Theme.showTooltip(control, L.dungeonWalk.openTip)
    end)
    self.walk:HookScript("OnLeave", Theme.hideTooltip)
    local body = CreateFrame("Frame", nil, self.panel)
    body:SetPoint("TOPLEFT", 0, -headHeight - 1)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    self.scroll = Widgets.scrollFrame(body)
    self.blocks = addon.GuideBlocks.new(self.core, self.scroll.content)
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
    Portrait.stock(self.core, key)
    self.guide = Guide.get(key)
    self.entries = { { kind = "overview", glyph = "arrow", name = L.dungeonGuideOverview } }
    if #self.guide.mobs > 0 then
        self.entries[2] = { kind = "mobs", glyph = "kill", name = L.dungeonGuideMobs }
    end
    self.chosen, self.count = self.entries[1], 0
    -- In the order of the way through, when the guide has it.
    local rank, sources = {}, {}
    for index, id in ipairs(self.guide.order or {}) do
        rank[id] = index
    end
    for _, source in ipairs(journal.groups) do
        if source.index then
            sources[#sources + 1] = source
            rank[source.id] = rank[source.id] or 100 + source.index
        end
    end
    table.sort(sources, function(a, b)
        return rank[a.id] < rank[b.id]
    end)
    for _, source in ipairs(sources) do
        local entry = {
            kind = "boss",
            group = source,
            name = Widgets.display(Catalogue.sourceName(source)),
            guide = self.guide.bosses[source.id],
        }
        self.entries[#self.entries + 1], self.count = entry, self.count + 1
        entry.position = self.count
        if group == source then
            self.chosen = entry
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
    row.face = Portrait.new(row, 50, true)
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

-- The encounter with this ID in the list, for the drawings.
function View:source(id)
    for _, entry in ipairs(self.entries) do
        if entry.group and entry.group.id == id then
            return entry.group, entry
        end
    end
end

function View:drawing(drawing, group)
    self.blocks:drawing(drawing, group, function(id)
        return (self:source(id))
    end, group == nil and function(source)
        self:choose(select(2, self:source(source.id)))
    end or nil)
end

function View:layoutOverview()
    local blocks, guide = self.blocks, self.guide
    if guide.about then
        blocks:text(guide.about)
    end
    for _, part in ipairs(guide.parts or {}) do
        blocks:title(part[1])
        self:drawing(part.draw)
        for index, step in ipairs(part) do
            if index > 1 then
                blocks:step(step, index - 1)
            end
        end
    end
    if #guide.route > 0 then
        blocks:title(L.dungeonGuideRoute)
        for index, step in ipairs(guide.route) do
            blocks:step(step, index)
        end
    end
    if #guide.tips > 0 then
        blocks:title(L.dungeonGuideTips)
        for _, tip in ipairs(guide.tips) do
            blocks:step(tip, nil, "watch")
        end
    end
    blocks:text(L.dungeonGuideSource, true)
end

local roles = {
    { "tank", "tank", "TANK" },
    { "healer", "heal", "HEALER" },
    { "damage", "melee", "DAMAGER" },
}

function View:layoutBoss(entry)
    local boss = entry.guide
    if not boss then
        self.blocks:text(L.dungeonGuideMissingText)
        return
    end
    self.blocks:text(boss.summary)
    local blocks = self.blocks
    local function cards(list)
        for _, ability in ipairs(list) do
            blocks:card(ability)
        end
    end
    if boss.steps then
        blocks:title(L.dungeonGuideSteps)
        for index, step in ipairs(boss.steps) do
            blocks:step(step, index)
        end
    end
    -- Each phase has its drawing and its abilities together.
    for _, phase in ipairs(boss.phases or {}) do
        blocks:title(phase.title)
        self:drawing(phase.draw, entry.group)
        blocks:text(phase.text)
        cards(phase.abilities)
    end
    if not boss.phases then
        blocks:title(L.dungeonGuidePositions)
        self:drawing(boss.draw or Diagram.scenes[boss.plan], entry.group)
    end
    if #boss.common > 0 then
        blocks:title(boss.phases and L.dungeonGuideAlways or L.dungeonGuideAbilities)
        cards(boss.common)
    end
    if boss.mistakes then
        blocks:title(L.dungeonGuideMistakes)
        for _, mistake in ipairs(boss.mistakes) do
            blocks:step(mistake, nil, "watch", colors.danger)
        end
    end
    self.blocks:title(L.dungeonGuideRoleTitle)
    for index, role in ipairs(roles) do
        local text = boss.roles[role[1]] or L.dungeonGuidePlans[boss.plan][index + 1]
        self.blocks:step(text, nil, role[2], Theme.roleColors[role[3]], L.dungeonGuideRoleNames[role[1]])
    end
    self.blocks:text(L.dungeonGuideSource, true)
end

function View:layoutPanel()
    local entry = self.chosen
    self:setToken(self.face, self.badge, entry)
    Theme.setText(self.bossName, entry.name)
    local meta = entry.kind == "overview" and L.dungeonGuideOverviewInfo or L.dungeonGuideMobsInfo
    if entry.group then
        meta = L.dungeonLootPosition:format(entry.position, self.count)
        if entry.group.rare then
            meta = meta .. " · " .. L.dungeonLootRare
        end
        meta = meta .. " · " .. planName(entry)
    end
    Theme.setText(self.bossMeta, meta)
    self.walk:SetShown(
        self.follow ~= nil and entry.kind == "overview" and addon.DungeonWalk.data(self.key) ~= nil
    )
    self.blocks:begin(self.bodyWidth)
    if entry.kind == "overview" then
        self:layoutOverview()
    elseif entry.kind == "mobs" then
        for _, mob in ipairs(self.guide.mobs) do
            self.blocks:card(mob)
        end
        self.blocks:text(L.dungeonGuideSource, true)
    else
        self:layoutBoss(entry)
    end
    self.blocks:finish()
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
