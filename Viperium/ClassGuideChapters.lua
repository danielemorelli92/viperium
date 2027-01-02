local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Guide = Theme.colors, addon.ClassGuide
local Blocks, Pictures, View = addon.GuideBlocks, addon.GuidePictures, addon.ClassGuideView

-- The chapters of Guida di classe: the blocks they are made of and, in
-- View.chapters, what each one draws for a build.
local iconSize = 36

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

local function newEntry(parent)
    local entry = CreateFrame("Button", nil, parent)
    Theme.roundBox(entry, colors.surface, colors.divider)
    entry.number = Theme.text(entry, "panel", colors.goldTitle)
    entry.number:SetPoint("CENTER", entry, "TOPLEFT", 20, -27)
    entry.back = CreateFrame("Frame", nil, entry)
    entry.back:SetSize(iconSize + 4, iconSize + 4)
    Widgets.itemIcon(entry, iconSize, 0)
    Theme.pictureEdge(entry, entry.itemIcon, colors.frame, iconSize)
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
    Theme.hint(entry, function(control)
        return control.about and control.name:GetText(), { control.about }
    end)
    return entry
end

-- An icon with a name and what to know about it: a spell, a talent or an
-- item. `place` is its number in a list, `chip` a short label on the right.
function View:entry(name, text, place, chip, style)
    local entry = self.blocks:block("entry", newEntry)
    local left, width = place and 40 or 8, self.blocks.width
    entry.about = nil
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
        locked and L.classGuideFrom:format(from) or chip or nil,
        locked and "grey" or "gold"
    )
    entry.itemLink = nil
    entry.itemIcon:SetTexture(texture)
    return entry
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

-- What each chapter draws ------------------------------------------------------

local draw = {}
View.chapters = draw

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

-- A title of a chapter, with twice the usual room over it unless it is the first.
function View:heading(text)
    local blocks = self.blocks
    blocks.y = blocks.y + (blocks.y > 12 and 12 or 0)
    blocks:title(text)
end

function draw.overview(self, build)
    self:flow(build.flow)
    self:heading(L.classGuideRules)
    Pictures.rules(self.blocks, build.rules)
    self:heading(L.classGuideMistakes)
    for _, mistake in ipairs(build.mistakes) do
        Pictures.mistake(self.blocks, self:pictures(mistake)[1], mistake[2], mistake[3])
    end
end

-- The title of a block that shows one of `rows`; with more than one the choice
-- is at the right of the title, for that block alone. `field` keeps it.
function View:choiceTitle(text, rows, field)
    self:heading(text)
    if #rows < 2 then
        return
    end
    local bar = self.blocks:block(field .. "Bar", function(parent)
        local pane = CreateFrame("Frame", nil, parent)
        pane:SetHeight(22)
        pane.buttons = {}
        return pane
    end)
    local x = 0
    for index, row in ipairs(rows) do
        local chip = bar.buttons[index]
        if not chip then
            chip = Theme.filterChip(bar, "", 60, function()
                self[field] = index
                self:layoutPanel()
            end, 22)
            bar.buttons[index] = chip
        end
        Theme.setText(chip.label, row[1])
        chip:SetText(row[1])
        chip:SetWidth(math.ceil(Theme.textWidth(chip.label, 6)) + 24)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", x, 0)
        Theme.selectFilterChip(chip, index == self[field])
        chip:Show()
        x = x + chip:GetWidth() + 6
    end
    for index = #rows + 1, #bar.buttons do
        bar.buttons[index]:Hide()
    end
    bar:SetWidth(x - 6)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", self.blocks.x + self.blocks.width - x + 6, -self.blocks.y + 25)
    self.blocks.y = self.blocks.y + 6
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
    self:choiceTitle(L.classGuideTree, build.layouts, "layout")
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
    self:heading(L.classGuideWhy)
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
    self:heading(L.classGuideCaps)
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

local function stats(self, build)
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
    self:heading(L.classGuideStatsTitle)
    local few
    for _, row in ipairs(rows) do
        if row.rare and not few then
            few = true
            self:heading(L.classGuideStatsRare)
            blocks:text(L.classGuideStatsRareNote, true)
        end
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
    -- Under the head of the joystick the chapter is already called so.
    if not self.covered or #build.rotations > 1 then
        self:choiceTitle(L.classGuideFight, build.rotations, "rotation")
    end
    local pane = blocks:block("player", function(parent)
        local player = addon.RotationPlayer.new(parent)
        player.pane.player = player
        return player.pane
    end)
    self.player = pane.player
    local rotation = build.rotations[self.rotation][2]
    blocks.y = blocks.y + pane.player:set(self.core.platform, rotation, blocks.width) + 8
    if not self.covered then
        blocks:text(L.classGuidePhasesHint, true)
    end
    self:heading(L.classGuidePriority)
    -- What each ability does is said once: its label on its first place in the
    -- order, the words when the mouse is on it. The list under is of the others.
    local described = {}
    for _, spell in ipairs(build.spells or {}) do
        described[spell[1]] = spell
    end
    local labelled, hinted = {}, false
    for index, row in ipairs(build.priority) do
        local about = described[row[1]]
        local entry = self:spell(row[1], row[2], index, about and not labelled[row[1]] and about[2], row.from)
        entry.about = about and about[3]
        hinted = hinted or about ~= nil
        labelled[row[1]] = true
    end
    if hinted then
        blocks:text(L.classGuideAboutHint, true)
    end
    local others
    for _, spell in ipairs(build.spells or {}) do
        if not labelled[spell[1]] then
            if not others then
                self:heading(L.classGuideSpells)
                others = true
            end
            self:spell(spell[1], spell[3], nil, spell[2], spell.from)
        end
    end
    if build.ladder then
        self:heading(L.classGuideLadder)
        local ladder = {}
        for index, row in ipairs(build.ladder) do
            ladder[index] = { row[1], self:pictures({ row[2] })[1] }
        end
        Pictures.ladder(blocks, ladder, self.level)
    end
end

function draw.play(self, build)
    for _, part in ipairs(build.play) do
        self:heading(part[1])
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

-- What to look for on the items, then what to carry.
function draw.gear(self, build)
    stats(self, build)
    self:heading(L.classGuideKit)
    self.blocks:text(
        build.mode == "pvp" and L.classGuideKitPvp
            or build.below and L.classGuideKitLevelling
            or L.classGuideKitIntro
    )
    for _, row in ipairs(build.kit) do
        self:item(type(row[1]) == "table" and row[1][self:faction()] or row[1], row[2])
    end
end
