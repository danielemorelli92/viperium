local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Guide = Theme.colors, addon.ClassGuide
local Blocks, Pictures = addon.GuideBlocks, addon.GuidePictures
-- Progressione › Classe: how to play one's class better. On top the build of the
-- guide, the player's at first, with one menu to change it; under it the chapters
-- in one row of names, then the chosen one (ClassGuideChapters.lua draws them).
-- Missioni is in ClassGuideQuestsView.lua: the class quests on the left, their
-- guide on the right.
local View = {}
View.__index = View
addon.ClassGuideView = View

local gap, bandHeight, headHeight, tabHeight = 10, 72, 58, 38
local tabPad = 16

-- The chapters: key and the only mode that has it. Names and captions are in L.classGuideSections.
local sections = {
    { "overview" },
    { "rotation" },
    { "talents" },
    { "play" },
    { "versus", "pvp" },
    { "gear" },
}

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, tabs = {}, section = "overview" }, View)
    self.band = addon.PageParts.band(pane, core, bandHeight, 0.35)
    self.band:SetPoint("TOPLEFT")
    self.band:SetPoint("TOPRIGHT")
    self.buildIcon = Pictures.picture(self.band.top, 44)
    self.buildIcon:SetPoint("LEFT", 14, 0)
    self.name = Theme.text(self.band.top, "page", colors.goldBright)
    self.name:SetWordWrap(false)
    self.caption = Theme.text(self.band.top, "meta", colors.railText)
    self.caption:SetWordWrap(true)
    self:addBuilds()
    self.strip = CreateFrame("Frame", nil, pane)
    self.strip:SetHeight(tabHeight)
    self.strip:SetPoint("TOPLEFT", 0, -bandHeight - gap)
    self.strip:SetPoint("TOPRIGHT", 0, -bandHeight - gap)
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
    self:layoutBand()
    for _, section in ipairs(sections) do
        if section[1] == self.section and section[2] and section[2] ~= build.mode then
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

-- The one menu of the builds, at the right of the band: those of the mode on
-- screen, the player's marked.
function View:addBuilds()
    local menu = addon.NamePicker.dropdown(self.band.top, L.classGuideChange, 190, 0, 0, function(_, list)
        if not self.build then
            return
        end
        for _, build in ipairs(Guide.get(self.classID).builds) do
            if build.mode == self.build.mode then
                local texture = select(2, Guide.spell(self.core.platform, build.icon))
                local name = build.id == self.ownBuild and L.classGuideOwn:format(build.name) or build.name
                list:CreateRadio(("|T%s:16:16:0:0|t %s"):format(texture, name), function(value)
                    return self.build.id == value
                end, function(value)
                    self:chooseBuild(value)
                end, build.id)
            end
        end
    end)
    -- The build on screen is already the title: the menu says what it does.
    menu:SetSelectionText(function()
        return L.classGuideChange
    end)
    menu:ClearAllPoints()
    menu:SetPoint("RIGHT", self.band.top, "RIGHT", -14, 0)
    Theme.hint(menu, L.classGuideChange, { L.classGuideChangeHint })
    self.builds = menu
end

-- What the page is about: the build and what it is good at, or the class with
-- how many of its quests are done.
function View:layoutBand()
    if not self.width then
        return
    end
    local quests = self.questMode == true
    self.builds:SetShown(not quests)
    local left = self.wide and 74 or 14
    local menu = self.compact and 140 or 190
    self.builds:SetWidth(menu)
    local right = quests and -14 or -menu - 30
    for region, y in pairs({ [self.name] = -10, [self.caption] = -36 }) do
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", left, y)
        region:SetPoint("RIGHT", self.band.top, "RIGHT", right, 0)
    end
    Theme.setText(self.name, quests and L.classGuideClassNames[self.classID] or self.build.name)
    Theme.setText(self.caption, quests and self:questSummary() or self.build.about)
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
    local left, top = quests and list + gap or 0, bandHeight + gap + (quests and 0 or tabHeight + gap)
    self.buildIcon:SetShown(self.wide)
    self:layoutBand()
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
    tab.name = Theme.text(tab, "body", colors.text)
    tab.name:SetPoint("CENTER")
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
        if not section[2] or section[2] == self.build.mode then
            used = used + 1
            local tab = self:tab(used)
            tab.section = section[1]
            Theme.font(tab.name, font)
            Theme.setText(tab.name, L.classGuideSections[section[1]][1])
            tab.words = math.ceil(Theme.textWidth(tab.name, 7))
            words = words + tab.words
        end
    end
    return used, words
end

-- The chapters of the guide in one row of names, smaller if they must.
function View:layoutTabs()
    local used, words = self:measureTabs("body")
    if words + used * 12 > self.width then
        used, words = self:measureTabs("meta")
    end
    local pad = math.max(4, math.min(tabPad, (self.width - words) / used / 2))
    local x = 0
    for index, tab in ipairs(self.tabs) do
        tab:SetShown(index <= used)
        if index <= used then
            local chosen = tab.section == self.section
            tab.name:SetTextColor(unpack(chosen and colors.selectedText or colors.secondary))
            tab.fill:SetColorTexture(0, 0, 0, 0)
            tab.marker:SetShown(chosen)
            tab:SetWidth(tab.words + 2 * pad)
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
        self.band:show(addon.Art.picture(Guide.get(self.classID).cover))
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
        self:layoutBand()
        self:layoutList()
        self:layoutPanel()
    end
    self:arrange()
end
