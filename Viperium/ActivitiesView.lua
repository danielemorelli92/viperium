local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
-- Dungeon & Raid recommends expeditions only: quests and zones live in
-- Progressione › Esperienza, profession advice in Progressione › Professioni.
local View = {}
View.__index = View
addon.ActivitiesView = View

local heroHeight, chipHeight = 144, 26
local artWidth = 320

-- Hero buttons flow from the left in this order; hidden ones leave no gap.
local heroButtons = { "group", "experience", "guideButton", "lootButton", "upgrade" }

-- A small window has narrower buttons, so that all four fit.
local function fitButton(control, narrow)
    local width = math.ceil(Theme.textWidth(control.label, 7))
    control:SetWidth(narrow and width + 18 or math.max(96, width + 28))
end

function View.new(core, frame, heading, openDungeon, openUpgrade, openLoot, openGuide, openExperience)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, index = 1 }, View)
    -- Section line: caption on the left, carousel controls on the right.
    self.caption = Theme.text(pane, "label", colors.mint)
    self.caption:SetPoint("LEFT", pane, "TOPLEFT", 0, -chipHeight / 2)
    -- The hero names the recommendation; the line keeps only the carousel.
    self.caption:Hide()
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
    -- The picture fills the hero; its shade keeps the text on the left readable.
    self.heroArt = addon.ActivityDetails.artwork(hero, core.platform, artWidth, heroHeight - 2)
    self.heroArt:ClearAllPoints()
    self.heroArt:SetPoint("TOPLEFT", 1, -1)
    self.heroArt:SetPoint("BOTTOMRIGHT", -1, 1)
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
    local top = chipHeight + Theme.sizes.gap
    self.empty:SetPoint("TOPLEFT", 4, -top - 4)
    self.empty:SetPoint("TOPRIGHT", -4, -top - 4)
    self.loadingView.pane:SetPoint("TOPLEFT", 0, -top)
    self.loadingView.pane:SetPoint("TOPRIGHT", 0, -top)
    self.group = Theme.actionButton(text, "primary", L.activityOpenGroup, 150, function()
        local row = self.selected
        if row and row.activity then
            openDungeon(row.activity)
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
        local row = self.selected
        if row and row.dungeonKey then
            openLoot(row.dungeonKey)
        end
    end)
    self.guideButton = Theme.actionButton(text, "secondary", L.dungeonGuideOpen, 110, function()
        local row = self.selected
        if row and row.dungeonKey then
            openGuide(row.dungeonKey)
        end
    end)
    self.experience = Theme.actionButton(text, "primary", L.activityGoalLevelUp, 150, openExperience)
    self.experience:Hide()
    pane:HookScript("OnSizeChanged", function()
        self:placeButtons()
    end)
    return self
end

-- Places the shown hero buttons from the left, bottom-aligned.
function View:placeButtons()
    local width = self.pane:GetWidth() or 0
    local narrow = width > 0 and width < 580
    local x = 22
    for _, key in ipairs(heroButtons) do
        local control = self[key]
        fitButton(control, narrow)
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", x, 16)
            x = x + control:GetWidth() + (narrow and 6 or 8)
        end
    end
end

-- One meta line under the hero title: quests, upgrades and level range.
function View.summary(row)
    local parts = {}
    local plan = row.plan or addon.DungeonPlan.with(nil, row)
    local quests = plan.total + #plan.found - #plan.deliver
    if quests > 0 then
        parts[#parts + 1] = L.activityQuestCount:format(quests)
    end
    local ready = #plan.deliver
    if ready > 0 then
        parts[#parts + 1] = L.activityReadyCount:format(ready)
    end
    local upgrades = 0
    for _, item in ipairs(row.loot and (row.loot.useful or row.loot.upgrades) or {}) do
        upgrades = upgrades + (item.kind ~= "role" and 1 or 0)
    end
    if upgrades > 0 then
        parts[#parts + 1] = L.activityUpgradeCount:format(upgrades)
    end
    local activity = row.activity
    if activity and activity.low > 0 and activity.high < 100 then
        parts[#parts + 1] = L.signalLevelRange:format(activity.low, activity.high)
    elseif activity then
        parts[#parts + 1] = addon.DungeonDraftView.range(activity.low, activity.high)
    end
    return table.concat(parts, " · ")
end

function View:advance(direction)
    self.exactRecommendation = nil
    self.index, self.selected = self.index + direction, nil
    self:refresh()
end

function View:selectExactRecommendation(target)
    if target.id == nil or target.kind ~= "dungeon" or not target.dungeonKey then
        return false
    end
    self.index, self.selected = 1, nil
    self.exactRecommendation = target
    return true
end

function View:showRecommendation(target)
    self.exactRecommendation = nil
    local snapshot = self.core.activities:snapshot()
    self.index, self.selected = 1, nil
    for index, row in ipairs(snapshot and snapshot.dungeons or {}) do
        if row.kind == target.kind and row.id == target.id then
            self.index = index
            break
        end
    end
    self:refresh()
end

function View:itemInfoUpdated(id, available)
    if available and self.selected and self.details.requested[id] then
        self.details.requested[id] = false
        self.arrange(self.scroll, self.scroll:GetWidth())
    end
end

-- With no advice to give, the page still names the dungeon to aim at. The
-- row is kept until the level or the snapshot change: a new one redraws.
function View:goalRow(snapshot)
    local platform = self.core.platform
    local level = platform:read(platform.api.UnitLevel, "player")
    if not addon.isInteger(level, 1, 1000) then
        return nil
    end
    if not self.goal or self.goal.level ~= level or self.goal.snapshot ~= snapshot then
        local key, range = addon.DungeonCatalogue.forLevel(level)
        local plan
        if key then
            local roster = self.core.roster
            local member = roster and roster.members[self.core.character]
            local faction = platform:read(platform.api.UnitFactionGroup, "player")
            plan = addon.DungeonPlan.build(
                platform,
                key,
                addon.DungeonPlan.character(platform, member, level, faction)
            )
        end
        self.goal = {
            kind = "dungeon",
            id = 0,
            level = level,
            snapshot = snapshot,
            low = range and range[1],
            high = range and range[2],
            dungeonKey = key,
            name = key and addon.DungeonCatalogue.name(platform, key),
            quests = {},
            preparation = {},
            plan = plan,
        }
    end
    return self.goal.dungeonKey and self.goal or nil
end

-- The hero's caption and its line of facts for a goal row.
local function goalTexts(row)
    local range = L.signalLevelRange:format(row.low, row.high)
    if row.level >= row.low then
        return L.activityGoalNow, range
    end
    local left = row.low - row.level
    return L.activityGoalNext,
        L.signalListRow:format(
            range,
            left == 1 and L.activityGoalOneLevel or L.activityGoalLevels:format(left)
        )
end

function View:refresh()
    local snapshot, loading = self.core.activities:snapshot()
    local rows = snapshot and snapshot.dungeons or {}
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
    if not row and not exact and (snapshot or not loading) then
        row = self:goalRow(snapshot)
    end
    local switched = (
        row and (not self.selected or self.selected.id ~= row.id or self.selected.kind ~= row.kind)
    )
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
    self.snapshot, self.selected, self.loading = snapshot, row, loading
    self.group:SetEnabled(self.core.groups:ready())
    if not changed then
        return
    end
    self.card:SetShown(row ~= nil)
    local read = snapshot and snapshot.hasDungeons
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
    self.group:SetShown(row ~= nil and row.activity ~= nil)
    self.upgrade:SetShown(addon.pageAvailable("upgrades") and addon.Activities.recommendedItem(row) ~= nil)
    self.lootButton:SetShown(row ~= nil and row.dungeonKey ~= nil)
    self.guideButton:SetShown(row ~= nil and row.dungeonKey ~= nil)
    self.experience:SetShown(row ~= nil and row.low ~= nil and row.level < row.low)
    self:placeButtons()
    if row then
        local goal = L.activityGoals[row.goal]
        local caption = goal and L.signalListRow:format(L.activityRecommendedOne, goal)
            or L.activityRecommendedOne
        local summary
        if row.low then
            caption, summary = goalTexts(row)
        end
        Theme.setText(self.category, caption:upper())
        Theme.setText(self.title, Widgets.display(row.name))
        Theme.setText(self.subtitle, summary or View.summary(row))
        self.heroArt:set(row)
        self.details:set(row)
        self.arrange(self.scroll, self.scroll:GetWidth())
        if switched then
            self.scroll:SetVerticalScroll(0)
        end
    end
end
