local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Guide = Theme.colors, addon.ClassGuide
local Blocks, Diagram, Pictures = addon.GuideBlocks, addon.DungeonGuideDiagram, addon.GuidePictures
-- Progressione › Classe: how to play one's class better. On top the builds, each
-- with a guide of its own, on the player's at first; under them the chapters of
-- the guide in one row, then the chosen one (ClassGuideChapters.lua draws them).
-- Missioni is in ClassGuideQuestsView.lua: the class quests on the left, their
-- guide on the right.
local View = {}
View.__index = View
addon.ClassGuideView = View

local gap, bandHeight, headHeight, tabHeight = 10, 98, 58, 40
local signRoom, tabPad = 34, 14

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

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, tabs = {}, section = "overview" }, View)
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
    self.strip = CreateFrame("Frame", nil, pane)
    self.strip:SetHeight(tabHeight)
    self.strip:SetPoint("TOPLEFT", 0, -bandHeight - 4)
    self.strip:SetPoint("TOPRIGHT", 0, -bandHeight - 4)
    Theme.line(self.strip, "BOTTOM", colors.dividerStrong)
    -- The class quests: their list, and the title over the chosen one.
    self.list = Theme.area(pane)
    self.list:SetPoint("TOPLEFT", 0, -bandHeight - gap)
    self.list:SetPoint("BOTTOMLEFT", 0, 0)
    self.listScroll = Widgets.scrollFrame(self.list)
    self.panel = Theme.area(pane)
    local head = CreateFrame("Frame", nil, self.panel)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(headHeight)
    Theme.line(head, "BOTTOM", colors.divider)
    self.head = head
    self.title = Theme.text(head, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 14, -10)
    self.title:SetPoint("RIGHT", -12, 0)
    self.title:SetWordWrap(false)
    self.meta = Theme.text(head, "meta", colors.secondary)
    self.meta:SetPoint("TOPLEFT", 14, -34)
    self.meta:SetPoint("RIGHT", -12, 0)
    self.meta:SetWordWrap(false)
    self.body = CreateFrame("Frame", nil, self.panel)
    self.scroll = Widgets.scrollFrame(self.body)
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
        Theme.hint(button, function(control)
            return not control.name:IsShown() and control.name:GetText()
        end)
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

--- Places everything again: the guide has tabs, the class quests a list.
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
    -- A small window keeps the signs of the class quests.
    self.compact, self.wide = width < 720, width >= 560
    local quests, list = self.questMode == true, self.compact and 74 or 262
    local left, top = quests and list + gap or 0, bandHeight + (quests and gap or 4 + tabHeight + 4)
    self.buildIcon:SetShown(self.wide)
    self.className:ClearAllPoints()
    self.className:SetPoint("TOPLEFT", self.wide and 94 or 14, -14)
    self:layoutBuilds()
    self.strip:SetShown(not quests)
    self.list:SetShown(quests)
    self.list:SetWidth(list)
    self.rowWidth = list - 28
    self.head:SetShown(quests)
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", 0, quests and -headHeight - 1 or 0)
    self.body:SetPoint("BOTTOMRIGHT", 0, 0)
    self.panel:ClearAllPoints()
    self.panel:SetPoint("TOPLEFT", left, -top)
    self.panel:SetPoint("BOTTOMRIGHT", 0, 0)
    self.bodyWidth = width - left - 48
    self:layoutList()
    self:layoutPanel()
end

function View:tab(index)
    local tab = self.tabs[index]
    if tab then
        return tab
    end
    tab = Theme.surface(self.strip, function(control)
        self:choose(control.section)
    end)
    tab:SetHeight(tabHeight)
    tab.edge:Hide()
    tab.lip:Hide()
    tab.glyph = tab:CreateTexture(nil, "ARTWORK")
    tab.glyph:SetSize(18, 18)
    tab.glyph:SetPoint("LEFT", 10, 0)
    tab.name = Theme.text(tab, "body", colors.text)
    tab.name:SetWordWrap(false)
    tab.marker = Theme.rectangle(tab, colors.gold, "ARTWORK")
    tab.marker:SetPoint("BOTTOMLEFT")
    tab.marker:SetPoint("BOTTOMRIGHT")
    tab.marker:SetHeight(3)
    Theme.hint(tab, function(control)
        local names = L.classGuideSections[control.section]
        return names[1], { names[2] }
    end)
    self.tabs[index] = tab
    return tab
end

-- The tabs in use with their chapter, measured in a font; and what their names
-- take together.
function View:measureTabs(font)
    local used, words = 0, 0
    for _, section in ipairs(sections) do
        if not section[3] or section[3] == self.build.mode then
            used = used + 1
            local tab = self:tab(used)
            tab.section, tab.sign = section[1], section[2]
            Theme.font(tab.name, font)
            Theme.setText(tab.name, L.classGuideSections[section[1]][1])
            tab.words = math.ceil(Theme.textWidth(tab.name, 7))
            words = words + tab.words
        end
    end
    return used, words
end

-- The chapters of the guide in one row: with their signs where there is room,
-- else the names alone, smaller if they must.
function View:layoutTabs()
    local used, words = self:measureTabs("body")
    local signs = words + used * (signRoom + tabPad) <= self.width
    if not signs and words + used * 12 > self.width then
        used, words = self:measureTabs("meta")
    end
    local pad = signs and tabPad or math.max(4, math.min(tabPad, (self.width - words) / used / 2))
    local x = 0
    for index, tab in ipairs(self.tabs) do
        tab:SetShown(index <= used)
        if index <= used then
            local chosen = tab.section == self.section
            tab.glyph:SetShown(signs)
            Diagram.glyph(tab.glyph, tab.sign, chosen and colors.goldBright or colors.goldTitle)
            tab.name:ClearAllPoints()
            tab.name:SetPoint("LEFT", signs and signRoom or pad, 0)
            tab.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
            tab.fill:SetColorTexture(unpack(chosen and colors.tabSelected or { 0, 0, 0, 0 }))
            tab.marker:SetShown(chosen)
            tab:SetWidth((signs and signRoom or pad) + tab.words + pad)
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", x, 0)
            x = x + tab:GetWidth()
        end
    end
end

function View:layoutList()
    if self.questMode then
        return self:layoutQuestList()
    end
    self:layoutTabs()
end

function View:layoutPanel()
    if not self.width then
        return
    end
    if self.questMode then
        return self:layoutQuestPanel()
    end
    self.missing, self.shownCaps = nil, nil
    self.blocks:begin(self.bodyWidth)
    self.chapters[self.section](self, self.build)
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
