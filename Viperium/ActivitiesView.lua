local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local tabs = { "all", "zones", "professions", "quests", "class", "offers", "dungeons" }
local minTabWidths =
    { all = 58, zones = 57, professions = 98, quests = 84, class = 79, offers = 102, dungeons = 94 }

local function worldMap(api)
    return api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
end
local View = {}
View.__index = View
addon.ActivitiesView = View

local heroHeight, chipHeight, chipGap = 144, 26, 6
local artWidth = 320

-- Hero buttons flow from the left in this order; hidden ones leave no gap.
local heroButtons = { "group", "lootButton", "journal", "upgrade" }

local function fitButton(control)
    control:SetWidth(math.max(96, math.ceil(Theme.textWidth(control.label, 7)) + 28))
end

function View.new(core, frame, heading, openDungeon, openUpgrade)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, filter = "all", index = 1, tabs = {} }, View)
    for _, filter in ipairs(tabs) do
        local width = minTabWidths[filter]
        local tab = Theme.filterChip(pane, L.activityFilters[filter], width, function()
            self.filter, self.index, self.selected = filter, 1, nil
            self.exactRecommendation = nil
            self:refresh()
        end, chipHeight)
        width = math.max(width, math.ceil(Theme.textWidth(tab.label, 7)) + 18)
        tab:SetWidth(width)
        self.tabs[filter] = tab
    end
    self.next = Theme.iconButton(pane, "right", L.membersNext, chipHeight, function()
        self:advance(1)
    end)
    self.next:SetPoint("TOPRIGHT", 0, 0)
    self.counter = Theme.text(pane, "meta", colors.muted)
    self.counter:SetPoint("RIGHT", self.next, "LEFT", -8, 0)
    self.prev = Theme.iconButton(pane, "left", L.membersPrevious, chipHeight, function()
        self:advance(-1)
    end)
    self.prev:SetPoint("RIGHT", self.counter, "LEFT", -8, 0)

    local card = CreateFrame("Frame", nil, pane)
    card:SetPoint("TOPLEFT", 0, -chipHeight - Theme.sizes.gap)
    card:SetPoint("BOTTOMRIGHT", 0, 0)
    self.card = card
    -- Hero: the recommendation on the illustration or the zone map, with its
    -- next steps as buttons.
    local hero = CreateFrame("Frame", nil, card)
    hero:SetPoint("TOPLEFT", 0, 0)
    hero:SetPoint("TOPRIGHT", 0, 0)
    hero:SetHeight(heroHeight)
    Theme.rectangle(hero, Theme.hex("#0A0F0D", 0.95)):SetAllPoints()
    self.heroArt = addon.ActivityDetails.artwork(hero, core.platform, artWidth, heroHeight - 2)
    self.heroArt:ClearAllPoints()
    self.heroArt:SetPoint("RIGHT", -1, 0)
    local shade = hero:CreateTexture(nil, "OVERLAY")
    shade:SetPoint("TOPLEFT", self.heroArt, "TOPLEFT")
    shade:SetPoint("BOTTOMLEFT", self.heroArt, "BOTTOMLEFT")
    shade:SetWidth(artWidth * 0.7)
    Theme.gradient(shade, Theme.hex("#0A0F0D", 0.95), Theme.hex("#0A0F0D", 0), "HORIZONTAL")
    local edges = CreateFrame("Frame", nil, hero)
    edges:SetAllPoints()
    edges:SetFrameLevel(hero:GetFrameLevel() + 3)
    Theme.outline(edges, colors.frame)
    local text = CreateFrame("Frame", nil, hero)
    text:SetAllPoints()
    text:SetFrameLevel(hero:GetFrameLevel() + 2)
    self.category = Theme.text(text, "label", colors.mint)
    self.category:SetPoint("TOPLEFT", 22, -18)
    self.category:SetPoint("TOPRIGHT", -artWidth * 0.45, -18)
    self.category:SetWordWrap(false)
    self.title = Theme.text(text, "page", colors.goldBright)
    self.title:SetPoint("TOPLEFT", 22, -34)
    self.title:SetPoint("TOPRIGHT", -artWidth * 0.45, -34)
    self.title:SetWordWrap(false)
    if self.title.SetShadowOffset then
        self.title:SetShadowColor(0, 0, 0, 1)
        self.title:SetShadowOffset(0, -2)
    end
    self.subtitle = Theme.text(text, "body", colors.railText)
    self.subtitle:SetPoint("TOPLEFT", 22, -64)
    self.subtitle:SetPoint("TOPRIGHT", -artWidth * 0.45, -64)
    self.subtitle:SetWordWrap(false)

    local scroll = CreateFrame("ScrollFrame", nil, card, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -heroHeight - Theme.sizes.gap)
    scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.details = addon.ActivityDetails.new(content, core.platform, function()
        return core.upgrades
    end)
    local function arrange(_, width)
        self.details:arrange(width)
    end
    scroll:HookScript("OnSizeChanged", arrange)
    self.scroll, self.arrange = scroll, arrange
    self.empty = Theme.text(pane, "body", colors.muted)
    self.empty:SetWordWrap(true)
    self.loadingView = addon.LoadingView.new(pane)
    self.loadingView.pane:SetHeight(108)
    local function arrangeTabs(_, width)
        width = width and width > 1 and width or 450
        -- Leave room for the carousel controls on the first line.
        local limit, x, y = width - 110, 0, 0
        for _, filter in ipairs(tabs) do
            local tab = self.tabs[filter]
            local size = tab:GetWidth()
            if x > 0 and x + size > limit then
                x, y = 0, y + chipHeight + chipGap
            end
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", x, -y)
            x = x + size + chipGap
        end
        local top = y + chipHeight + Theme.sizes.gap
        self.card:SetPoint("TOPLEFT", 0, -top)
        self.empty:SetPoint("TOPLEFT", 4, -top - 4)
        self.empty:SetPoint("TOPRIGHT", -4, -top - 4)
        self.loadingView.pane:SetPoint("TOPLEFT", 0, -top)
        self.loadingView.pane:SetPoint("TOPRIGHT", 0, -top)
    end
    pane:HookScript("OnSizeChanged", arrangeTabs)
    arrangeTabs(pane, pane:GetWidth())
    self.group = Theme.actionButton(text, "primary", L.activityOpenGroup, 150, function()
        local row = self.selected
        local dungeon = row and (row.activity or (not row.chain and row.dungeon))
        if dungeon then
            openDungeon(dungeon)
        end
    end)
    self.journal = Theme.actionButton(text, "secondary", L.activityOpenQuest, 133, function()
        local platform = self.core.platform
        local api = platform.api
        local row = self.selected
        if not row or platform:inCombat() then
            return
        end
        local quest = row.questID or (row.kind == "quest" and row.id)
        if
            quest
            and type(api.QuestMapFrame_OpenToQuestDetails) == "function"
            and platform:read(api.C_QuestLog and api.C_QuestLog.IsOnQuest, quest) == true
        then
            platform:read(api.QuestMapFrame_OpenToQuestDetails, quest)
        elseif row.map then
            platform:read(worldMap(api), row.map)
            local source, map, point = row.family == "profession" and row.source, api.C_Map, api.UiMapPoint
            if
                source
                and source.x
                and map
                and point
                and platform:read(map.CanSetUserWaypointOnMap, row.map) == true
            then
                local position =
                    platform:read(point.CreateFromCoordinates, row.map, source.x / 100, source.y / 100)
                if position then
                    platform:read(map.SetUserWaypoint, position)
                end
            end
        end
    end)
    self.upgrade = Theme.actionButton(text, "secondary", L.upgradeCompareReward, 145, function()
        local row = self.selected
        local item = addon.Activities.recommendedItem(row)
        if item and addon.pageAvailable("upgrades") then
            openUpgrade(row, item)
        end
    end)
    self.lootButton = Theme.actionButton(text, "secondary", L.activityOpenLoot, 110, function()
        self:showLoot()
    end)
    for _, key in ipairs(heroButtons) do
        fitButton(self[key])
    end
    return self
end

-- Places the shown hero buttons from the left, bottom-aligned.
function View:placeButtons()
    local x = 22
    for _, key in ipairs(heroButtons) do
        local control = self[key]
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", x, 16)
            x = x + control:GetWidth() + 8
        end
    end
end

function View:showLoot()
    local row = self.selected
    local catalogue, picker = addon.DungeonCatalogue, addon.NamePicker
    local journal = row and catalogue.lootGroups(row.dungeonKey)
    if not journal then
        return
    end
    if not self.lootPicker then
        self.lootPicker = picker.new(self.pane, true)
        local panel = self.lootPicker
        panel.journal = journal
        panel.search:SetPoint("TOPLEFT", 224, -42)
        panel.source = picker.dropdown(panel.pane, L.activityLootAllSources, 211, 0, -41, function(_, menu)
            menu:CreateTitle(L.activityLootSourceTitle)
            local function add(caption, group)
                menu:CreateRadio(caption, function()
                    return panel.group == group
                end, function()
                    panel.group = group
                    picker.caption(panel.source, caption)
                    panel:run()
                end)
            end
            add(L.activityLootAllSources)
            for _, group in ipairs(panel.journal.groups) do
                add(Widgets.display(catalogue.sourceName(group)), group)
            end
        end)
    end
    local panel = self.lootPicker
    panel.journal, panel.group = journal, nil
    picker.caption(panel.source, L.activityLootAllSources)
    local platform, names = self.core.platform, addon.NameCatalog
    local requested = {}
    panel.requested, panel.dirty = requested, false
    panel:open(
        L.activityLootTitle:format(Widgets.display(row.name)),
        function(query)
            local matches, key, pending = {}, names.key(query), false
            for _, id in ipairs(panel.group and panel.group.items or journal.items) do
                local name = names.itemName(platform, id)
                if key == "" or (name and names.key(name):find(key, 1, true)) then
                    local sources = {}
                    for _, group in ipairs(journal.sources[id]) do
                        sources[#sources + 1] = catalogue.sourceName(group)
                    end
                    matches[#matches + 1] = {
                        id = id,
                        item = true,
                        name = name or L.activityLootItemLoading,
                        detail = table.concat(sources, ", "),
                    }
                elseif not name then
                    if requested[id] == nil then
                        requested[id] = true
                        local api = platform.api.C_Item
                        platform:read(api and api.RequestLoadItemDataByID, id)
                    end
                    pending = pending or requested[id] == true
                end
            end
            return matches, pending and L.activityLootSearchLoading or nil
        end,
        nil,
        nil,
        L.activityLootSearchEmpty,
        function(id)
            local name = names.itemName(platform, id)
            if not name and requested[id] == nil then
                requested[id] = true
                local api = platform.api.C_Item
                platform:read(api and api.RequestLoadItemDataByID, id)
            end
            return name
        end
    )
end
function View:advance(direction)
    self.exactRecommendation = nil
    self.index, self.selected = self.index + direction, nil
    self:refresh()
end

function View:selectExactRecommendation(target)
    if
        target.id == nil or (target.kind ~= "quest" and (target.kind ~= "dungeon" or not target.dungeonKey))
    then
        return false
    end
    self.filter, self.index, self.selected = "all", 1, nil
    self.exactRecommendation = target
    return true
end

function View:showRecommendation(target)
    self.exactRecommendation = nil
    local snapshot = self.core.activities:snapshot()
    local filter = target.family == "profession" and "professions"
        or target.kind == "zone" and "zones"
        or "all"
    self.filter, self.index, self.selected = filter, 1, nil
    for index, row in ipairs(snapshot and snapshot[filter] or {}) do
        if row.kind == target.kind and row.id == target.id then
            self.index = index
            break
        end
    end
    self:refresh()
end

function View:itemInfoUpdated(id, available)
    local picker = self.lootPicker
    if picker and picker.pane:IsShown() and picker.requested[id] then
        picker.requested[id], picker.dirty = false, true
    end
    if available and self.selected and self.details.requested[id] then
        self.details.requested[id] = false
        self.arrange(self.scroll, self.scroll:GetWidth())
    end
end

function View:refresh()
    local picker = self.lootPicker
    if picker and picker.pane:IsShown() then
        if picker.dirty then
            picker.dirty = false
            if addon.NameCatalog.key(picker.query) == "" then
                picker:refresh()
            else
                picker:refreshMatches()
            end
        end
    end
    local snapshot, loading = self.core.activities:snapshot()
    local rows = snapshot and snapshot[self.filter] or {}
    local exact = self.exactRecommendation
    local found
    if exact then
        for index, row in ipairs(rows) do
            if row.kind == exact.kind and row.id == exact.id and row.dungeonKey == exact.dungeonKey then
                self.index, found = index, true
                break
            end
        end
    elseif self.snapshot ~= snapshot and self.selected then
        for index, row in ipairs(rows) do
            if row.kind == self.selected.kind and row.id == self.selected.id then
                self.index = index
                break
            end
        end
    end
    self.index = math.max(1, math.min(self.index, #rows))
    local row = (not exact or found) and rows[self.index] or nil
    local switched = self.drawnFilter ~= self.filter
        or (row and (not self.selected or self.selected.id ~= row.id or self.selected.kind ~= row.kind))
    local service = self.core.upgrades
    local revision, bag = service and service.personalRevision, service and service.bagRevision
    local evidenceChanged = self.personalService ~= service
        or self.personalRevision ~= revision
        or self.personalBagRevision ~= bag
        or self.personalOwner ~= self.core.character
    self.personalService, self.personalRevision, self.personalBagRevision, self.personalOwner =
        service, revision, bag, self.core.character
    local changed = evidenceChanged
        or self.snapshot ~= snapshot
        or self.selected ~= row
        or self.loading ~= loading
        or self.drawnFilter ~= self.filter
    self.snapshot, self.selected, self.loading, self.drawnFilter = snapshot, row, loading, self.filter
    local platform = self.core.platform
    self.journal:SetEnabled(not platform:inCombat())
    self.group:SetEnabled(self.core.groups:ready())
    if not changed then
        return
    end
    for filter, tab in pairs(self.tabs) do
        local selected = filter == self.filter
        tab:SetEnabled(not selected)
        Theme.selectFilterChip(tab, selected)
    end
    self.card:SetShown(row ~= nil)
    local read = snapshot
        and (
            (self.filter == "offers" and snapshot.hasOffers)
            or ((self.filter == "quests" or self.filter == "class") and (snapshot.hasJournal or snapshot.hasOffers))
            or (self.filter == "dungeons" and snapshot.hasDungeons)
            or (self.filter == "zones" and (snapshot.hasJournal or snapshot.hasOffers))
            or (self.filter == "professions" and snapshot.hasProfessions)
            or (
                self.filter == "all"
                and (
                    snapshot.hasJournal
                    or snapshot.hasDungeons
                    or snapshot.hasOffers
                    or snapshot.hasProfessions
                )
            )
        )
    local waiting = not snapshot and loading
    self.loadingView:set(waiting and L.activityReading or nil)
    self.empty:SetShown(row == nil and not waiting)
    Theme.setText(
        self.empty,
        waiting and L.activityReading or read and L.activityEmpty or L.activityUnavailable
    )
    self.prev:SetShown(#rows > 1)
    self.next:SetShown(#rows > 1)
    self.counter:SetShown(#rows > 0)
    self.prev:SetEnabled(self.index > 1)
    self.next:SetEnabled(self.index < #rows)
    Theme.setText(self.counter, ("%d / %d"):format(self.index, #rows))
    self.group:SetShown(row ~= nil and (row.kind == "dungeon" or (row.dungeon ~= nil and not row.chain)))
    local quest = row and (row.questID or (row.kind == "quest" and row.id))
    local journal = quest
        and type(platform.api.QuestMapFrame_OpenToQuestDetails) == "function"
        and platform:read(platform.api.C_QuestLog and platform.api.C_QuestLog.IsOnQuest, quest) == true
    local map = row and row.map and type(worldMap(platform.api)) == "function"
    self.journal:SetShown(not not (journal or map))
    Theme.setText(self.journal, journal and L.activityOpenQuest or L.activityOpenMap)
    fitButton(self.journal)
    self.upgrade:SetShown(addon.pageAvailable("upgrades") and addon.Activities.recommendedItem(row) ~= nil)
    self.lootButton:SetShown(row ~= nil and row.dungeonKey ~= nil)
    self:placeButtons()
    if row then
        Theme.setText(
            self.category,
            L.activityGoals[row.goal]
                or row.kind == "dungeon" and L.signalKinds.dungeon
                or row.class and L.activityClass
                or L.activityFilters.quests
        )
        Theme.setText(self.title, Widgets.display(row.name))
        local profession, activity = row.profession, row.activity
        Theme.setText(
            self.subtitle,
            profession
                    and L.activitySkill:format(
                        Widgets.display(profession.name),
                        profession.rank,
                        profession.maximum
                    )
                or activity and addon.DungeonDraftView.range(activity.low, activity.high)
                or row.kind == "zone" and addon.DungeonDraftView.range(row.low, row.high)
                or row.ready and L.activityTurnIn
                or ""
        )
        self.heroArt:set(row)
        self.details:set(row)
        self.arrange(self.scroll, self.scroll:GetWidth())
        if switched then
            self.scroll:SetVerticalScroll(0)
        end
    end
end
