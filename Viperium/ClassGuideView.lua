local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Guide = Theme.colors, addon.ClassGuide
local Blocks, Diagram = addon.GuideBlocks, addon.DungeonGuideDiagram
-- Progressione › Classe: how to play one's class better. The builds are on
-- top, on the player's own at first; on the left the chapters of the guide,
-- on the right the chosen one.
local View = {}
View.__index = View
addon.ClassGuideView = View

local gap, bandHeight, headHeight = 10, 78, 58
local rowHeight, rowGap = 46, 5
local iconSize = 36

-- The chapters: key and glyph. Names and captions are in L.classGuideSections.
local sections = {
    { "overview", "arrow" },
    { "talents", "stairs" },
    { "stats", "face" },
    { "rotation", "melee" },
    { "play", "stack" },
    { "kit", "totem" },
    { "mistakes", "watch" },
}

local function number(value)
    return (("%.1f"):format(value):gsub("%.0$", ""):gsub("%.", ","))
end

local function glyphOn(parent, x)
    local glyph = parent:CreateTexture(nil, "ARTWORK")
    glyph:SetSize(22, 22)
    glyph:SetPoint("LEFT", x, 0)
    return glyph
end

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, rows = {}, section = "overview" }, View)
    self.band = addon.PageParts.band(pane, core, bandHeight)
    self.band:SetPoint("TOPLEFT")
    self.band:SetPoint("TOPRIGHT")
    self.className = Theme.text(self.band.top, "page", colors.goldBright)
    self.className:SetWordWrap(false)
    self.builds = Theme.segmentedBar(self.band.top, 32, function(id)
        self:chooseBuild(id)
    end)
    -- The band is a picture: the bar needs a ground of its own.
    Theme.rectangle(self.builds, colors.content):SetAllPoints()
    self.list = Theme.plate(pane)
    self.listScroll = Widgets.scrollFrame(self.list)
    self.panel = Theme.plate(pane)
    local head = CreateFrame("Frame", nil, self.panel)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(headHeight)
    Theme.rectangle(head, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(head, "BOTTOM", colors.frame, 1, "ARTWORK")
    self.title = Theme.text(head, "panel", colors.goldBright)
    self.title:SetPoint("TOPLEFT", 14, -10)
    self.title:SetPoint("RIGHT", -12, 0)
    self.title:SetWordWrap(false)
    self.meta = Theme.text(head, "meta", colors.secondary)
    self.meta:SetPoint("TOPLEFT", 14, -34)
    self.meta:SetPoint("RIGHT", -12, 0)
    self.meta:SetWordWrap(false)
    local body = CreateFrame("Frame", nil, self.panel)
    body:SetPoint("TOPLEFT", 0, -headHeight - 1)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    self.scroll = Widgets.scrollFrame(body)
    self.blocks = Blocks.new(core, self.scroll.content)
    pane:HookScript("OnSizeChanged", function(_, width, height)
        self:arrange(width, height)
    end)
    return self
end

-- The player ---------------------------------------------------------------

function View:member()
    local roster = self.core.roster
    return roster and roster.members and roster.members[self.core.character]
end

-- The player's profile as Equipaggiamento reads it, or nil.
function View:profile()
    local profiles = self.core.profiles
    local profile = profiles and profiles:localProfile(self.core.character)
    return profile and profiles:scoringProfile(self.core.character, profile)
end

-- The ranks the player has in this class, by spell ID; nil until known.
function View:ownRanks()
    local talents = self.talents
    if not talents or self.classID ~= self.ownClass then
        return nil
    end
    local ranks = {}
    for _, talent in ipairs(talents.values) do
        ranks[talent.spellID] = talent.rank
    end
    return ranks
end

-- The build the player plays, among those of the guide.
function View:ownBuild(member, profile)
    local variant = profile and addon.Upgrade.resolveBuild(member, profile).variant
    return Guide.build(self.classID, variant).id
end

-- Choices --------------------------------------------------------------------

function View:chooseBuild(id)
    self.build, self.layout = Guide.build(self.classID, id), nil
    -- Under a certain level the way up comes before the final talents.
    for index, layout in ipairs(self.build.layouts) do
        if not self.layout and self.level < (layout.below or 61) then
            self.layout = index
        end
    end
    self.builds:select(id)
    self.scroll:SetVerticalScroll(0)
    self:layoutPanel()
end

function View:choose(section)
    self.section = section
    self.scroll:SetVerticalScroll(0)
    self:layoutList()
    self:layoutPanel()
end

--- Opens a chapter, for a build when it is given.
function View:open(section, build)
    if build then
        self:chooseBuild(build)
    end
    self:choose(section)
end

-- Layout ---------------------------------------------------------------------

function View:arrange(width, height)
    width, height = width or self.pane:GetWidth() or 0, height or self.pane:GetHeight() or 0
    if width <= 0 or not self.build or (self.width == width and self.height == height) then
        return
    end
    self.width, self.height = width, height
    -- A small window keeps the glyphs of the chapters.
    self.compact = width < 720
    local left, top = self.compact and 74 or 232, bandHeight + gap
    self.className:ClearAllPoints()
    self.builds:ClearAllPoints()
    if width >= 640 then
        self.className:SetPoint("LEFT", 16, 0)
        self.builds:SetPoint("RIGHT", -14, 0)
    else
        self.className:SetPoint("TOPLEFT", 14, -9)
        self.builds:SetPoint("BOTTOMLEFT", 12, 8)
    end
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", 0, -top)
    self.list:SetPoint("BOTTOMLEFT", 0, 0)
    self.list:SetWidth(left)
    self.rowWidth = left - 28
    self.panel:ClearAllPoints()
    self.panel:SetPoint("TOPLEFT", left + gap, -top)
    self.panel:SetPoint("BOTTOMRIGHT", 0, 0)
    self.bodyWidth = width - left - gap - 48
    self:layoutList()
    self:layoutPanel()
end

function View:listRow(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.surface(self.listScroll.content, function(control)
        self:choose(control.section)
    end)
    row:SetHeight(rowHeight)
    row.edge:Hide()
    row.lip:Hide()
    row.edges = Theme.outline(row, colors.divider)
    row.glyph = glyphOn(row, 12)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("LEFT", 44, 0)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row:HookScript("OnEnter", function(control)
        if self.compact then
            Theme.showTooltip(control, control.name:GetText())
        end
    end)
    row:HookScript("OnLeave", Theme.hideTooltip)
    self.rows[index] = row
    return row
end

function View:layoutList()
    local y = 6
    for index, section in ipairs(sections) do
        local row, chosen = self:listRow(index), section[1] == self.section
        row.section = section[1]
        row:SetWidth(self.rowWidth)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -y)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
        Diagram.glyph(row.glyph, section[2], chosen and colors.goldBright or colors.goldTitle)
        Theme.setText(row.name, L.classGuideSections[section[1]][1])
        row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
        row.name:SetShown(not self.compact)
        y = y + rowHeight + rowGap
    end
    self.listScroll.content:SetSize(self.rowWidth + 6, y)
end

-- Blocks of this page ----------------------------------------------------------

local function newEntry(parent)
    local entry = CreateFrame("Button", nil, parent)
    Theme.rectangle(entry, colors.surface):SetAllPoints()
    Theme.outline(entry, colors.divider)
    entry.number = Theme.text(entry, "panel", colors.goldTitle)
    entry.number:SetPoint("CENTER", entry, "TOPLEFT", 20, -27)
    entry.back = Theme.rectangle(entry, colors.frame, "BORDER")
    entry.back:SetSize(iconSize + 4, iconSize + 4)
    Widgets.itemIcon(entry, iconSize, 0)
    entry.itemIcon:ClearAllPoints()
    entry.itemIcon:SetPoint("CENTER", entry.back)
    entry.itemIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    entry.chip = Theme.chip(entry, "grey")
    entry.chip:SetPoint("TOPRIGHT", -8, -8)
    entry.name = Theme.text(entry, "body", colors.goldTitle)
    entry.name:SetPoint("RIGHT", entry.chip, "LEFT", -8, 0)
    entry.name:SetWordWrap(false)
    entry.text = Theme.text(entry, "body", colors.text)
    entry.text:SetWordWrap(true)
    return entry
end

-- An icon with a name and what to know about it: a spell, a talent or an
-- item. `place` is its number in a list, `chip` a short label on the right.
function View:entry(name, text, place, chip, style)
    local entry = self.blocks:block("entry", newEntry)
    local left, width = place and 40 or 8, self.blocks.width
    entry:SetWidth(width)
    Theme.setText(entry.number, place and tostring(place) or "")
    entry.back:ClearAllPoints()
    entry.back:SetPoint("TOPLEFT", left, -8)
    entry.name:SetPoint("TOPLEFT", left + 50, -10)
    entry.text:SetPoint("TOPLEFT", left + 50, -30)
    entry.text:SetWidth(width - left - 60)
    entry.chip:SetShown(chip ~= nil)
    Theme.setChip(entry.chip, style or "grey", chip or "")
    Theme.setText(entry.name, name)
    Theme.setText(entry.text, text)
    local height = math.max(iconSize + 20, 30 + Blocks.height(entry.text, 16) + 10)
    entry:SetHeight(height)
    self.blocks.y = self.blocks.y + height + 6
    return entry
end

-- `from` is the level at which the spell is learned.
function View:spell(id, text, place, chip, from)
    local name, texture = Guide.spell(self.core.platform, id)
    local locked = from and self.level < from
    local entry = self:entry(
        name,
        text,
        place,
        locked and L.classGuideFrom:format(from) or chip,
        locked and "grey" or "gold"
    )
    entry.itemLink = nil
    entry.itemIcon:SetTexture(texture)
end

function View:item(id, text)
    local name = addon.NameCatalog.itemName(self.core.platform, id)
    -- The name arrives a moment later: itemInfoUpdated draws again.
    self.missing = self.missing or {}
    self.missing[id] = not name or nil
    Widgets.setItem(self:entry(Widgets.display(name or L.classGuideItemLoading), text), id)
end

local function newStat(parent)
    local row = CreateFrame("Frame", nil, parent)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 0, -2)
    row.name:SetWordWrap(false)
    row.bar = Theme.progress(row, 12)
    row.value = Theme.text(row, "body", colors.goldTitle)
    row.note = Theme.text(row, "meta", colors.secondary)
    row.note:SetWordWrap(true)
    return row
end

function View:stat(name, share, note)
    local row = self.blocks:block("stat", newStat)
    local width = self.blocks.width
    local left = math.min(180, math.floor(width * 0.4))
    local bar = width - left - 56
    row:SetWidth(width)
    row.name:SetWidth(left - 10)
    Theme.setText(row.name, name)
    row.bar:SetPoint("TOPLEFT", left, -4)
    row.bar:SetWidth(bar)
    Theme.setProgress(row.bar, share, bar, share >= 0.5 and colors.goldBright or colors.gold)
    row.value:SetPoint("TOPLEFT", left + bar + 10, -2)
    Theme.setText(row.value, ("%d"):format(share * 100 + 0.5))
    row.note:SetPoint("TOPLEFT", left, -22)
    row.note:SetWidth(width - left)
    Theme.setText(row.note, note or "")
    local height = note and 26 + Blocks.height(row.note, 13) or 24
    row:SetHeight(height)
    self.blocks.y = self.blocks.y + height + 4
end

-- Chapters ---------------------------------------------------------------------

local draw = {}

function draw.overview(self, build)
    local blocks = self.blocks
    blocks:text(build.about)
    blocks:title(L.classGuideRules)
    for index, rule in ipairs(build.rules) do
        blocks:step(rule, index)
    end
    blocks:title(L.classGuideSpells)
    for _, spell in ipairs(build.spells) do
        self:spell(spell[1], spell[3], nil, spell[2], spell.from)
    end
end

function View:layoutBar()
    local layouts = self.build.layouts
    if #layouts < 2 then
        return
    end
    local bar = self.blocks:block("layouts", function(parent)
        return Theme.segmentedBar(parent, 30, function(index)
            self.layout = index
            self:layoutPanel()
        end)
    end)
    local items = {}
    for index, layout in ipairs(layouts) do
        items[index] = { index, layout[1] }
    end
    bar:set(items)
    bar:select(self.layout)
    self.blocks.y = self.blocks.y + 40
end

-- What separates the player from the talents of the guide, in a sentence.
function View:talentAdvice(layout, target, own)
    local lines = {}
    if layout.order then
        local points = Guide.points(self.level)
        lines[1] = points > 0 and L.classGuidePointsAt:format(self.level, points) or L.classGuideNoPoints
        local following = Guide.nextTalent(layout, self.level)
        if following then
            lines[2] = L.classGuideNextTalent:format((Guide.spell(self.core.platform, following)))
        end
    end
    if own and next(own) then
        local right, missing, elsewhere = Guide.compare(target, own)
        lines[#lines + 1] = missing == 0 and elsewhere == 0 and L.classGuideSame
            or L.classGuideCompare:format(right, missing, elsewhere)
    end
    return table.concat(lines, " ")
end

function draw.talents(self, build)
    local blocks, layout = self.blocks, build.layouts[self.layout]
    self:layoutBar()
    local target, own = Guide.ranks(self.classID, layout, self.level), self:ownRanks()
    if own and not next(own) then
        own = nil
    end
    local advice = self:talentAdvice(layout, target, own)
    if advice ~= "" then
        blocks:text(advice)
    end
    local pane = blocks:block("trees", function(parent)
        local trees = addon.TalentTrees.new(parent)
        trees.pane.trees = trees
        return trees.pane
    end)
    blocks.y = blocks.y + pane.trees:set(self.core.platform, self.classID, target, own, blocks.width) + 8
    blocks:text(own and L.classGuideLegendOwn or L.classGuideLegend, true)
    blocks:title(L.classGuideWhy)
    for _, reason in ipairs(build.why) do
        self:spell(reason[1], reason[2])
    end
end

function draw.stats(self, build)
    local blocks = self.blocks
    local rows, weapon, caps = Guide.stats(self.classID, build.id)
    local notes = build.statNotes
    blocks:text(L.classGuideStatsIntro:format(L.upgradeStats[rows[1].stat]))
    if weapon then
        blocks:title(L.upgradeStats.weaponDps)
        blocks:text(L.classGuideWeapon:format(number(weapon), L.upgradeStats[rows[1].stat]))
        if notes.weaponDps then
            blocks:text(notes.weaponDps)
        end
    end
    blocks:title(L.classGuideStatsTitle)
    for _, row in ipairs(rows) do
        self:stat(L.classGuideStatNames[row.stat] or L.upgradeStats[row.stat], row.share, notes[row.stat])
    end
    if caps.hit or caps.expertise then
        blocks:title(L.classGuideCaps)
        local state = self.classID == self.ownClass and addon.UpgradeReader.combatState(self.core.platform)
            or { hit = {} }
        for _, cap in ipairs({
            { caps.hit, L.classGuideHitCap, state.hit[caps.kind] },
            { caps.expertise, L.classGuideExpertiseCap, state.expertise },
        }) do
            if cap[1] then
                local text = cap[2]:format(number(cap[1]))
                if cap[3] then
                    local reached = cap[3] >= cap[1]
                    text = text
                        .. " "
                        .. (reached and L.classGuideReached or L.classGuideNow):format(number(cap[3]))
                end
                blocks:step(text, nil, "melee")
            end
        end
    end
    blocks:text(L.classGuideStatsSource, true)
end

function draw.rotation(self, build)
    local blocks = self.blocks
    local pane = blocks:block("player", function(parent)
        local player = addon.RotationPlayer.new(parent)
        player.pane.player = player
        return player.pane
    end)
    self.player = pane.player
    blocks.y = blocks.y + pane.player:set(self.core.platform, build.rotation, blocks.width) + 8
    blocks:title(L.classGuidePriority)
    blocks:text(L.classGuidePriorityHint)
    for index, row in ipairs(build.priority) do
        self:spell(row[1], row[2], index, nil, row.from)
    end
end

function draw.play(self, build)
    for _, part in ipairs(build.play) do
        self.blocks:title(part[1])
        if part.draw then
            self.blocks:drawing(part.draw)
        end
        for index = 2, #part do
            self.blocks:step(part[index], index - 1)
        end
    end
end

function draw.kit(self, build)
    self.blocks:text(L.classGuideKitIntro)
    for _, row in ipairs(build.kit) do
        self:item(row[1], row[2])
    end
end

function draw.mistakes(self, build)
    for _, mistake in ipairs(build.mistakes) do
        self.blocks:step(mistake, nil, "watch", colors.danger)
    end
end

function View:layoutPanel()
    if not self.width then
        return
    end
    local names = L.classGuideSections[self.section]
    Theme.setText(self.title, names[1])
    Theme.setText(self.meta, L.upgradeManualModelNames[self.build.id] .. " · " .. names[2])
    self.missing = nil
    self.blocks:begin(self.bodyWidth)
    draw[self.section](self, self.build)
    self.blocks:text(L.classGuideSource, true)
    self.blocks:finish()
end

-- The name of an item of the list arrived.
function View:itemInfoUpdated(id)
    if self.missing and self.missing[id] and self.pane:IsVisible() then
        self:layoutPanel()
    end
end

function View:refresh()
    local member = self:member()
    if not member then
        return
    end
    local profile = self:profile()
    local talents, level = profile and profile.talents, member.level or 1
    local changed = talents ~= self.talents or level ~= self.level
    self.talents, self.level, self.ownClass = talents, level, member.classID
    if not self.classID then
        self.classID = Guide.get(member.classID) and member.classID or Guide.classes()[1]
        local guide, items = Guide.get(self.classID), {}
        self.band:show(addon.Art.addonFile(guide.cover))
        Theme.setText(self.className, L.classGuideClassNames[self.classID])
        for index, build in ipairs(guide.builds) do
            items[index] = { build.id, L.upgradeManualModelNames[build.id] }
        end
        self.builds:set(items)
    end
    if not self.build or (talents and not self.settled) then
        -- The talents may be read after the page opens.
        self.settled = talents ~= nil
        self:chooseBuild(self:ownBuild(member, profile))
    elseif changed then
        self:layoutPanel()
    end
    self:arrange()
end
