local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Guide = Theme.colors, addon.ClassGuide
local Blocks, Diagram, Pictures = addon.GuideBlocks, addon.DungeonGuideDiagram, addon.GuidePictures
-- Progressione › Classe: how to play one's class better. On top the choice
-- between normal play and play against others and the builds, each with a
-- guide of its own, on the player's at first; on the left the chapters of the guide,
-- on the right the chosen one. The third choice, Missioni, is in
-- ClassGuideQuestsView.lua: the class quests on the left, their guide on the right.
local View = {}
View.__index = View
addon.ClassGuideView = View

local gap, bandHeight, headHeight = 10, 98, 58
local rowHeight, rowGap = 46, 5
local iconSize = 36

-- The chapters: key, glyph and the only mode that has it. Names and captions are in L.classGuideSections.
local sections = {
    { "overview", "arrow" },
    { "talents", "stairs" },
    { "stats", "face" },
    { "rotation", "melee" },
    { "play", "stack" },
    { "versus", "kill", "pvp" },
    { "kit", "totem" },
    { "mistakes", "watch" },
}

-- Icons of the client for the statistics.
local statIcons = {
    strength = "Spell_Nature_Strength",
    agility = "Spell_Holy_BlessingOfAgility",
    stamina = "Spell_Holy_WordFortitude",
    intellect = "Spell_Holy_MagicalSentry",
    spirit = "Spell_Holy_DivineSpirit",
    attackPower = "Ability_Warrior_BattleShout",
    rangedAttackPower = "Ability_TrueShot",
    feralAttackPower = "Ability_Druid_CatForm",
    spellPower = "Spell_Fire_FlameBolt",
    spellDamage = "Spell_Fire_FlameBolt",
    healing = "Spell_Holy_FlashHeal",
    crit = "Ability_CriticalStrike",
    hit = "Ability_Marksmanship",
    expertise = "Ability_Parry",
    haste = "Ability_Rogue_Sprint",
    defense = "Ability_Defend",
    dodge = "Spell_Nature_Invisibilty",
    parry = "Ability_Parry",
    blockRating = "Ability_Defend",
    blockValue = "INV_Shield_05",
    mana = "Spell_Nature_ManaRegenTotem",
    armor = "INV_Shield_06",
    weaponDps = "INV_Sword_04",
}

local function statIcon(stat)
    return "Interface\\Icons\\" .. (statIcons[stat] or "INV_Misc_QuestionMark")
end

local function statName(stat)
    return L.classGuideStatNames[stat] or L.upgradeStats[stat]
end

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
    self.buildIcon = Pictures.picture(self.band.top, 58)
    self.buildIcon:SetPoint("LEFT", 18, 0)
    self.className = Theme.text(self.band.top, "page", colors.goldBright)
    self.className:SetWordWrap(false)
    self.questCount = Theme.text(self.band.top, "body", colors.goldTitle)
    self.questCount:SetWordWrap(false)
    self.buildButtons = {}
    self.list = Theme.area(pane)
    self.listScroll = Widgets.scrollFrame(self.list)
    self.panel = Theme.area(pane)
    local head = CreateFrame("Frame", nil, self.panel)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(headHeight)
    Theme.line(head, "BOTTOM", colors.divider)
    self.title = Theme.text(head, "bar", colors.goldTitle)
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

function View:faction()
    local platform = self.core.platform
    return platform:read(platform.api.UnitFactionGroup, "player") == "Alliance" and "Alliance" or "Horde"
end

-- Choices --------------------------------------------------------------------

function View:chooseBuild(id)
    local build = Guide.build(self.classID, id)
    self.build, self.layout, self.rotation = build, 1, 1
    self:tabChanged()
    self.buildIcon.name, self.buildIcon.spell = build.name, build.icon
    self.buildIcon.texture:SetTexture((select(2, Guide.spell(self.core.platform, build.icon))))
    self.scroll:SetVerticalScroll(0)
    self:layoutBuilds()
    for _, section in ipairs(sections) do
        if section[1] == self.section and section[3] and section[3] ~= build.mode then
            self.section = "overview"
        end
    end
    if self.width then
        self:layoutList()
    end
    self:layoutPanel()
end

--- The tabs of the shell: PvE, PvP and the class quests.
function View:shellTab()
    return self.questMode and "quests" or self.build and self.build.mode == "pvp" and "pvp" or nil
end

function View:openShellTab(screen)
    if self.build then
        self:chooseMode(screen or "pve")
    end
end

function View:tabChanged()
    if self.onTab then
        self.onTab()
    end
end

--- The build of the other mode most like the one on screen.
function View:chooseMode(mode)
    if mode == "quests" then
        return self:showQuests()
    end
    local leaving = self.questMode
    self.questMode = false
    if leaving then
        self:tabChanged()
        self:hideQuestList()
        self.scroll:SetVerticalScroll(0)
        self:rearrange()
    end
    if self.build.mode == mode then
        return
    end
    local like, first = self.build.model or self.build.suits, nil
    local builds = Guide.get(self.classID).builds
    for _, build in ipairs(builds) do
        if build.mode == mode then
            first = first or build.id
            if (build.model or build.suits) == like then
                self:chooseBuild(build.id)
                return
            end
        end
    end
    self:chooseBuild(first)
end

function View:choose(section)
    self.section = section
    self.scroll:SetVerticalScroll(0)
    self:layoutList()
    self:layoutPanel()
end

--- Opens a chapter, for a build when it is given.
function View:open(section, build)
    if self.questMode then
        self:chooseMode(self.build.mode)
    end
    if build then
        self:chooseBuild(build)
    end
    self:choose(section)
end

-- Layout ---------------------------------------------------------------------

function View:buildButton(index)
    local button = self.buildButtons[index]
    if not button then
        button = Theme.surface(self.band.top, function(control)
            self:chooseBuild(control.build)
        end)
        button:SetHeight(34)
        button.edge:Hide()
        button.lip:Hide()
        button.edges = Theme.outline(button, colors.divider)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetSize(26, 26)
        button.icon:SetPoint("LEFT", 4, 0)
        button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button.name = Theme.text(button, "body", colors.text)
        button.name:SetPoint("LEFT", 37, 0)
        button.name:SetWordWrap(false)
        button:HookScript("OnEnter", function(control)
            if not control.name:IsShown() then
                Theme.showTooltip(control, control.name:GetText())
            end
        end)
        button:HookScript("OnLeave", Theme.hideTooltip)
        self.buildButtons[index] = button
    end
    return button
end

-- The builds of the mode, with icon and name. Where they do not fit only
-- the chosen one keeps its name.
function View:layoutBuilds()
    if not self.width then
        return
    end
    local questLeft = self.wide and 94 or 14
    self.questCount:SetShown(self.questMode == true)
    if self.questMode then
        self.questCount:ClearAllPoints()
        self.questCount:SetPoint("BOTTOMLEFT", questLeft, 18)
        Theme.setText(self.questCount, self:questSummary())
        for _, button in ipairs(self.buildButtons) do
            button:Hide()
        end
        return
    end
    local used, total = 0, 0
    for _, build in ipairs(Guide.get(self.classID).builds) do
        if build.mode == self.build.mode then
            used = used + 1
            local button = self:buildButton(used)
            button.build = build.id
            button.icon:SetTexture((select(2, Guide.spell(self.core.platform, build.icon))))
            Theme.setText(button.name, build.name)
            button.full = 37 + math.ceil(Theme.textWidth(button.name, 7)) + 10
            total = total + button.full + 5
        end
    end
    local left = self.wide and 94 or 12
    local tight = total > self.width - left - 12
    local x = left
    for index, button in ipairs(self.buildButtons) do
        local chosen = button.build == self.build.id
        button:SetShown(index <= used)
        button.fill:SetColorTexture(unpack(chosen and colors.selected or colors.content))
        Theme.setOutline(button.edges, chosen and colors.selectedEdge or colors.divider)
        button.name:SetTextColor(unpack(chosen and colors.selectedText or colors.secondary))
        button.name:SetShown(chosen or not tight)
        button:SetWidth((chosen or not tight) and button.full or 34)
        button:ClearAllPoints()
        button:SetPoint("BOTTOMLEFT", x, 10)
        x = x + button:GetWidth() + 5
    end
end

--- Places everything again: the two kinds of list have their own width.
function View:rearrange()
    local width, height = self.width, self.height
    self.width = nil
    self:arrange(width, height)
end

function View:arrange(width, height)
    width, height = width or self.pane:GetWidth() or 0, height or self.pane:GetHeight() or 0
    if width <= 0 or not self.build or (self.width == width and self.height == height) then
        return
    end
    self.width, self.height = width, height
    -- A small window keeps the glyphs of the chapters.
    self.compact, self.wide = width < 720, width >= 560
    local left, top = self.compact and 74 or self.questMode and 262 or 232, bandHeight + gap
    self.buildIcon:SetShown(self.wide)
    self.className:ClearAllPoints()
    self.className:SetPoint("TOPLEFT", self.wide and 94 or 14, -14)
    self:layoutBuilds()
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
    if self.questMode then
        for _, row in ipairs(self.rows) do
            row:Hide()
        end
        return self:layoutQuestList()
    end
    local y, used = 6, 0
    for _, section in ipairs(sections) do
        if not section[3] or section[3] == self.build.mode then
            used = used + 1
            local row, chosen = self:listRow(used), section[1] == self.section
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
            row:Show()
            y = y + rowHeight + rowGap
        end
    end
    for index = used + 1, #self.rows do
        self.rows[index]:Hide()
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
    entry.name:SetTextColor(unpack(colors.goldTitle))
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

-- The name of an item; itemInfoUpdated draws again when it arrives.
function View:itemName(id)
    local name = addon.NameCatalog.itemName(self.core.platform, id)
    self.missing = self.missing or {}
    self.missing[id] = not name or nil
    return name or L.classGuideItemLoading
end

function View:item(id, text)
    Widgets.setItem(self:entry(Widgets.display(self:itemName(id)), text), id)
end

local function newStat(parent)
    local row = CreateFrame("Frame", nil, parent)
    row.name = Theme.text(row, "body", colors.text)
    row.icon = Pictures.picture(row, 26)
    row.icon:SetPoint("TOPLEFT", 2, -2)
    row.name:SetPoint("TOPLEFT", 40, -7)
    row.name:SetWordWrap(false)
    row.bar = Theme.progress(row, 12)
    row.value = Theme.text(row, "body", colors.goldTitle)
    row.note = Theme.text(row, "meta", colors.secondary)
    row.note:SetWordWrap(true)
    return row
end

function View:stat(stat, share, note)
    local row = self.blocks:block("stat", newStat)
    local width = self.blocks.width
    local name = statName(stat)
    local left = math.min(200, math.floor(width * 0.45))
    local bar = width - left - 56
    row:SetWidth(width)
    row.name:SetWidth(left - 50)
    row.icon.name = name
    row.icon.texture:SetTexture(statIcon(stat))
    Theme.setText(row.name, name)
    row.bar:SetPoint("TOPLEFT", left, -9)
    row.bar:SetWidth(bar)
    Theme.setProgress(row.bar, share, bar, share >= 0.5 and colors.goldBright or colors.gold)
    row.value:SetPoint("TOPLEFT", left + bar + 10, -7)
    Theme.setText(row.value, ("%d"):format(share * 100 + 0.5))
    row.note:SetPoint("TOPLEFT", 40, -30)
    row.note:SetWidth(width - 40)
    Theme.setText(row.note, note or "")
    local height = note and 36 + Blocks.height(row.note, 13) or 30
    row:SetHeight(height)
    self.blocks.y = self.blocks.y + height + 4
end

-- Chapters ---------------------------------------------------------------------

local draw = {}

-- { name, texture } of the spells, or items, of a step of a flow.
function View:pictures(step)
    local platform, list = self.core.platform, {}
    for index, id in ipairs(type(step[1]) == "table" and step[1] or { step[1] }) do
        if step.item then
            list[index] = { name = self:itemName(id), texture = Widgets.itemTexture(id) }
        else
            local name, texture = Guide.spell(platform, id)
            list[index] = { name = name, texture = texture }
        end
    end
    return list
end

function View:flow(steps)
    local list = {}
    for index, step in ipairs(steps) do
        list[index] = { self:pictures(step), step[2] }
    end
    Pictures.flow(self.blocks, list)
end

function draw.overview(self, build)
    local blocks = self.blocks
    blocks:text(build.about)
    self:flow(build.flow)
    blocks:title(L.classGuideRules)
    local rules = {}
    for index, rule in ipairs(build.rules) do
        rules[index] = { self:pictures(rule)[1], rule[2], rule[3] }
    end
    Pictures.cards(blocks, rules)
    if build.ladder then
        blocks:title(L.classGuideLadder)
        local ladder = {}
        for index, row in ipairs(build.ladder) do
            ladder[index] = { row[1], self:pictures({ row[2] })[1] }
        end
        Pictures.ladder(blocks, ladder, self.level)
    end
    if build.spells then
        blocks:title(L.classGuideSpells)
        for _, spell in ipairs(build.spells) do
            self:spell(spell[1], spell[3], nil, spell[2], spell.from)
        end
    end
end

-- A choice inside a chapter, when there is more than one: `field` keeps it.
function View:choiceBar(rows, field)
    if #rows < 2 then
        return
    end
    local bar = self.blocks:block(field .. "Bar", function(parent)
        return Theme.segmentedBar(parent, 30, function(index)
            self[field] = index
            self:layoutPanel()
        end)
    end)
    local items = {}
    for index, row in ipairs(rows) do
        items[index] = { index, row[1] }
    end
    bar:set(items)
    bar:select(self[field])
    self.blocks.y = self.blocks.y + 40
end

-- What separates the player from the talents of the guide, in a sentence.
function View:talentAdvice(layout, target, own)
    local lines = {}
    if layout.order then
        local points = Guide.points(self.level)
        lines[1] = points > 1 and L.classGuidePointsAt:format(self.level, points)
            or points == 1 and L.classGuidePointsAtOne:format(self.level)
            or L.classGuideNoPoints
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
    self:choiceBar(build.layouts, "layout")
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

-- What the player has now of hit, of the `kind` the build needs, and of expertise.
function View:ownCaps(kind)
    if self.classID ~= self.ownClass then
        return nil
    end
    local state = addon.UpgradeReader.combatState(self.core.platform)
    return state.hit[kind], state.expertise
end

function View:caps(caps, texts)
    if not caps.hit and not caps.expertise then
        return
    end
    self.blocks:title(L.classGuideCaps)
    local hit, expertise = self:ownCaps(caps.kind)
    self.shownCaps = { kind = caps.kind, hit = hit, expertise = expertise }
    for _, cap in ipairs({
        { caps.hit, texts.hit, hit, "hit" },
        { caps.expertise, texts.expertise or L.classGuideExpertiseCap, expertise, "expertise" },
    }) do
        if cap[1] then
            local text = cap[2]:format(number(cap[1]))
            local chip, reached
            if cap[3] then
                reached = cap[3] >= cap[1]
                chip = L.classGuideNow:format(number(cap[3]))
            end
            local entry = self:entry(statName(cap[4]), text, nil, chip, reached and "green" or "gold")
            entry.itemLink = nil
            entry.itemIcon:SetTexture(statIcon(cap[4]))
        end
    end
end

-- Against players the weights are estimates: the order, with the reason, says
-- more than their numbers. The items scored with them are in Equipaggiamento.
local function statOrder(self, build)
    self.blocks:text(L.classGuideStatsOrder)
    for index, row in ipairs(build.stats) do
        local entry = self:entry(statName(row[1]), row[2], index)
        entry.itemLink = nil
        entry.itemIcon:SetTexture(statIcon(row[1]))
    end
    self:caps(build.caps, { hit = L.classGuideHitCapPlayers })
    self.blocks:text(L.classGuideStatsPvp:format(L.upgradeManualModelNames[build.id]), true)
end

function draw.stats(self, build)
    if not build.model then
        return statOrder(self, build)
    end
    local blocks = self.blocks
    local rows, weapon, caps = Guide.stats(self.classID, build.model, self.level)
    local notes = build.statNotes
    if weapon then
        local entry = self:entry(L.upgradeStats.weaponDps, notes.weaponDps or L.classGuideWeaponNote, nil)
        entry.itemLink = nil
        entry.itemIcon:SetTexture(statIcon("weaponDps"))
        blocks:text(L.classGuideWeapon:format(number(weapon), statName(rows[1].stat)), true)
    end
    blocks:title(L.classGuideStatsTitle)
    for _, row in ipairs(rows) do
        self:stat(row.stat, row.share, notes[row.stat])
    end
    local levelling = self.level < 60
    self:caps(caps, {
        hit = levelling and L.classGuideHitCapLevelling or L.classGuideHitCap,
        expertise = levelling and L.classGuideExpertiseCapLevelling or nil,
    })
    blocks:text(L.classGuideStatsSource, true)
end

function draw.rotation(self, build)
    local blocks = self.blocks
    self:choiceBar(build.rotations, "rotation")
    local pane = blocks:block("player", function(parent)
        local player = addon.RotationPlayer.new(parent)
        player.pane.player = player
        return player.pane
    end)
    self.player = pane.player
    local rotation = build.rotations[self.rotation][2]
    blocks.y = blocks.y + pane.player:set(self.core.platform, rotation, blocks.width) + 8
    blocks:text(L.classGuidePhasesHint, true)
    blocks:title(L.classGuidePriority)
    for index, row in ipairs(build.priority) do
        self:spell(row[1], row[2], index, nil, row.from)
    end
end

function draw.play(self, build)
    for _, part in ipairs(build.play) do
        self.blocks:title(part[1])
        if part.draw then
            self.blocks:drawing(Guide.scene(part, build))
        end
        if part.flow then
            self:flow(part.flow)
        end
        for index = 2, #part do
            self.blocks:text(part[index])
        end
    end
end

-- Against each class: the ability to fear and what to do.
function draw.versus(self, build)
    self.blocks:text(L.classGuideVersusIntro)
    for _, row in ipairs(build.versus) do
        local classID, threat = row[1], Guide.threats[row[1]]
        local name, texture = Guide.spell(self.core.platform, threat[1])
        name = name ~= "" and name or threat[2]
        local entry =
            self:entry(L.classGuideClassNames[classID], row[2], nil, L.classGuideFear:format(name), "red")
        entry.name:SetTextColor(unpack(Theme.classColor(classID)))
        entry.itemLink = nil
        entry.itemIcon:SetTexture(texture)
    end
end

function draw.kit(self, build)
    self.blocks:text(
        build.mode == "pvp" and L.classGuideKitPvp
            or build.below and L.classGuideKitLevelling
            or L.classGuideKitIntro
    )
    for _, row in ipairs(build.kit) do
        self:item(type(row[1]) == "table" and row[1][self:faction()] or row[1], row[2])
    end
end

function draw.mistakes(self, build)
    for _, mistake in ipairs(build.mistakes) do
        Pictures.mistake(self.blocks, self:pictures(mistake)[1], mistake[2], mistake[3])
    end
end

function View:layoutPanel()
    if not self.width then
        return
    end
    if self.questMode then
        return self:layoutQuestPanel()
    end
    local names = L.classGuideSections[self.section]
    Theme.setText(self.title, names[1])
    Theme.setText(self.meta, self.build.name .. " · " .. names[2])
    self.missing, self.shownCaps = nil, nil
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

-- Whether the statistics on screen say something else than the player has: a
-- piece was put on or taken off.
function View:capsChanged()
    local shown = self.shownCaps
    if not shown then
        return false
    end
    local hit, expertise = self:ownCaps(shown.kind)
    return hit ~= shown.hit or expertise ~= shown.expertise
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
        self.band:show(addon.Art.addonFile(Guide.get(self.classID).cover))
        Theme.setText(self.className, L.classGuideClassNames[self.classID])
    end
    local own
    if not self.build or (changed and talents and self.build.id == self.ownBuild) then
        -- The guide follows the talents and the level of the player until
        -- another one is chosen. The talents may be read after the page opens.
        local variant = profile and addon.Upgrade.resolveBuild(member, profile).variant
        own = Guide.own(self.classID, variant, level).id
    end
    if own and own ~= self.ownBuild then
        self.ownBuild = own
        self:chooseBuild(own)
    elseif not self.questMode and (changed or self:capsChanged()) then
        self:layoutPanel()
    end
    if self.questMode and self.quests and self:readQuests() and self.width then
        self:layoutBuilds()
        self:layoutList()
        self:layoutPanel()
    end
    self:arrange()
end
