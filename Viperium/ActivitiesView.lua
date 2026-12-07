local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors

local function worldMap(api)
    return api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
end
local View = {}
View.__index = View
addon.ActivitiesView = View

local function label(parent, font, color, x, y)
    local text = Theme.label(parent, font, color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetPoint("TOPRIGHT", -x, y)
    text:SetJustifyH("LEFT")
    return text
end

function View.new(core, frame, heading, openDungeon, openUpgrade)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, filter = "all", index = 1, tabs = {} }, View)
    local x = 0
    for _, filter in ipairs({ "all", "quests", "class", "offers", "dungeons" }) do
        local width = filter == "all" and 64 or 94
        local tab = Theme.tab(pane, L.activityFilters[filter], width, function()
            self.filter, self.index, self.selected = filter, 1, nil
            self:refresh()
        end)
        tab:SetPoint("TOPLEFT", x, 0)
        self.tabs[filter], x = tab, x + width + 5
    end
    local card = CreateFrame("Frame", nil, pane)
    card:SetPoint("TOPLEFT", 0, -35)
    card:SetPoint("BOTTOMRIGHT", 0, 49)
    Theme.rectangle(card, colors.surface):SetAllPoints()
    self.card = card
    self.category = label(card, "GameFontHighlightSmall", colors.mint, 14, -12)
    self.title = label(card, "GameFontNormalLarge", colors.gold, 14, -32)
    self.title:SetWordWrap(false)
    local scroll = CreateFrame("ScrollFrame", nil, card, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -57)
    scroll:SetPoint("BOTTOMRIGHT", -29, 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.details = label(content, "GameFontHighlight", colors.text, 0, 0)
    self.details:SetSpacing(4)
    self.details:SetWordWrap(true)
    local function arrange(_, width)
        if width and width > 1 then
            content:SetWidth(width)
            content:SetHeight(math.max(1, self.details:GetStringHeight() + 8))
        end
    end
    scroll:HookScript("OnSizeChanged", arrange)
    self.scroll, self.arrange = scroll, arrange
    self.empty = label(pane, "GameFontHighlight", colors.muted, 4, -47)
    self.empty:SetWordWrap(true)
    self.loadingView = addon.LoadingView.new(pane)
    self.loadingView.pane:SetPoint("TOPLEFT", 0, -35)
    self.loadingView.pane:SetPoint("TOPRIGHT", 0, -35)
    self.loadingView.pane:SetHeight(108)
    self.prev = Widgets.button(pane, L.membersPrevious, 90, function()
        self:advance(-1)
    end)
    self.prev:SetPoint("BOTTOMLEFT", 0, 3)
    self.next = Widgets.button(pane, L.membersNext, 90, function()
        self:advance(1)
    end)
    self.next:SetPoint("BOTTOMLEFT", 163, 3)
    self.counter = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    self.counter:SetPoint("BOTTOMLEFT", 103, 10)
    self.group = Theme.primaryButton(pane, L.activityOpenGroup, 179, function()
        local row = self.selected
        local dungeon = row and (row.activity or (not row.chain and row.dungeon))
        if dungeon then
            openDungeon(dungeon)
        end
    end)
    self.group:SetPoint("BOTTOMRIGHT", 0, 0)
    self.journal = Widgets.button(card, L.activityOpenQuest, 133, function()
        local platform = self.core.platform
        local api = platform.api
        local row = self.selected
        if not row or platform:inCombat() then
            return
        end
        if row.source and row.map then
            platform:read(worldMap(api), row.map)
        elseif platform:read(api.C_QuestLog and api.C_QuestLog.IsOnQuest, row.id) == true then
            platform:read(api.QuestMapFrame_OpenToQuestDetails, row.id)
        end
    end)
    self.journal:SetPoint("BOTTOMLEFT", 11, 11)
    self.upgrade = Widgets.button(card, L.upgradeCompareReward, 145, function()
        local row = self.selected
        local item = addon.Activities.recommendedItem(row)
        if item then
            openUpgrade(row, item)
        end
    end)
    self.upgrade:SetPoint("BOTTOMRIGHT", -11, 11)
    return self
end

function View:advance(direction)
    self.index, self.selected = self.index + direction, nil
    self:refresh()
end

function View:showRecommendation(target)
    local snapshot = self.core.activities:snapshot()
    self.filter, self.index, self.selected = "all", 1, nil
    for index, row in ipairs(snapshot and snapshot.all or {}) do
        if row.kind == target.kind and row.id == target.id then
            self.index = index
            break
        end
    end
    self:refresh()
end

local function appendLoot(lines, loot)
    if not loot then
        lines[#lines + 1] = L.activityLootUncatalogued
        return
    end
    if #loot.upgrades > 0 then
        lines[#lines + 1] = L.activityLoot
        for index = 1, math.min(2, #loot.upgrades) do
            local item = loot.upgrades[index]
            local line = L.activityLootItem:format(Widgets.display(item.name), item.delta)
            lines[#lines + 1] = item.partial and (line .. " · " .. L.activityEstimate) or line
        end
    end
    if loot.noEquipment then
        lines[#lines + 1] = L.activityLootNoEquipment
    elseif loot.pending then
        lines[#lines + 1] = L.activityLootLoading
    elseif #loot.upgrades == 0 then
        lines[#lines + 1] = L.activityLootEmpty
    end
end

local function rewardLine(reward, dungeon)
    local key = dungeon and "activityDungeonReward" or reward.choice and "activityChoice" or "activityReward"
    local line = L[key]:format(Widgets.display(reward.name), reward.delta)
    if not dungeon and reward.slot and L.equipmentSlots[reward.slot] then
        line = line .. " · " .. L.equipmentSlots[reward.slot]
    end
    return reward.partial and (line .. " · " .. L.activityEstimate) or line
end

local function description(row)
    local lines = {}
    if row.kind == "quest" then
        if row.ready then
            lines[#lines + 1] = L.activityTurnIn
        elseif row.source == "npc" then
            lines[#lines + 1] = row.npc and L.activityNpcOffer:format(Widgets.display(row.npc))
                or L.activityNpcOfferUnknown
        elseif row.source == "map" then
            lines[#lines + 1] = L.activityMapOffer
        elseif row.source == "chain" then
            lines[#lines + 1] = L.activityChainOffer
        elseif row.source == "catalogue" then
            lines[#lines + 1] = L.activityCatalogueOffer:format(Widgets.display(row.npc))
        end
        if row.area then
            lines[#lines + 1] = Widgets.display(row.area)
        end
        if row.unlock then
            lines[#lines + 1] = L.activityUnlock:format(Widgets.display(row.unlock))
        end
        if row.futureUnlock then
            lines[#lines + 1] = L.activityChainUnlock:format(Widgets.display(row.futureUnlock))
        end
        if row.reward then
            lines[#lines + 1] = rewardLine(row.reward)
        end
        if row.dungeon then
            lines[#lines + 1] = (row.chain and L.activityChainDungeon or L.activityQuestDungeon):format(
                Widgets.display(row.dungeon.name)
            )
        end
        if row.xp then
            lines[#lines + 1] = L.activityXP:format(row.xp)
        end
    else
        local activity = row.activity
        lines[#lines + 1] = addon.DungeonDraftView.range(activity.low, activity.high)
        if #row.quests > 0 then
            lines[#lines + 1] = L.activityQuestCount:format(#row.quests)
            for index = 1, math.min(3, #row.quests) do
                lines[#lines + 1] = "• " .. Widgets.display(row.quests[index].name)
            end
        end
        if row.reward then
            lines[#lines + 1] = rewardLine(row.reward, true)
        end
        appendLoot(lines, row.loot)
        if #row.preparation > 0 then
            lines[#lines + 1] = L.activityPreparation:format(#row.preparation)
            for index = 1, math.min(2, #row.preparation) do
                local entry = row.preparation[index]
                local caption = (entry.chain or entry.source == "chain") and L.activityPrepChain
                    or entry.source == "npc" and L.activityPrepNpc
                    or entry.source == "catalogue" and L.activityPrepCatalogue
                    or L.activityPrepMap
                lines[#lines + 1] = "• " .. caption:format(Widgets.display(entry.name))
            end
        end
    end
    return table.concat(lines, "\n")
end

function View:refresh()
    local snapshot, loading = self.core.activities:snapshot()
    local rows = snapshot and snapshot[self.filter] or {}
    if self.snapshot ~= snapshot and self.selected then
        for index, row in ipairs(rows) do
            if row.kind == self.selected.kind and row.id == self.selected.id then
                self.index = index
                break
            end
        end
    end
    self.index = math.max(1, math.min(self.index, #rows))
    local row = rows[self.index]
    local switched = self.drawnFilter ~= self.filter
        or (row and (not self.selected or self.selected.id ~= row.id or self.selected.kind ~= row.kind))
    local changed = self.snapshot ~= snapshot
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
        Theme.selectTab(tab, selected)
    end
    self.card:SetShown(row ~= nil)
    self.loadingView:set(not row and loading and L.activityReading or nil)
    self.empty:SetShown(row == nil and not loading)
    local read = snapshot
        and (
            (self.filter == "offers" and snapshot.hasOffers)
            or ((self.filter == "quests" or self.filter == "class") and (snapshot.hasJournal or snapshot.hasOffers))
            or (self.filter == "dungeons" and snapshot.hasDungeons)
            or (self.filter == "all" and (snapshot.hasJournal or snapshot.hasDungeons or snapshot.hasOffers))
        )
    Theme.setText(
        self.empty,
        loading and L.activityReading or read and L.activityEmpty or L.activityUnavailable
    )
    self.prev:SetShown(#rows > 1)
    self.next:SetShown(#rows > 1)
    self.counter:SetShown(#rows > 0)
    self.prev:SetEnabled(self.index > 1)
    self.next:SetEnabled(self.index < #rows)
    Theme.setText(self.counter, ("%d / %d"):format(self.index, #rows))
    self.group:SetShown(row ~= nil and (row.kind == "dungeon" or (row.dungeon ~= nil and not row.chain)))
    local pickup = row and row.source ~= nil
    self.journal:SetShown(
        row ~= nil
            and row.kind == "quest"
            and (
                (pickup and row.map and type(worldMap(platform.api)) == "function")
                or (not pickup and type(platform.api.QuestMapFrame_OpenToQuestDetails) == "function")
            )
    )
    Theme.setText(self.journal, pickup and L.activityOpenMap or L.activityOpenQuest)
    self.upgrade:SetShown(addon.Activities.recommendedItem(row) ~= nil)
    if row then
        Theme.setText(
            self.category,
            row.kind == "dungeon" and L.signalKinds.dungeon
                or row.class and L.activityClass
                or L.activityFilters.quests
        )
        Theme.setText(self.title, Widgets.display(row.name))
        Theme.setText(self.details, description(row))
        self.scroll:SetPoint(
            "BOTTOMRIGHT",
            -29,
            (self.journal:IsShown() or self.upgrade:IsShown()) and 44 or 12
        )
        self.arrange(self.scroll, self.scroll:GetWidth())
        if switched then
            self.scroll:SetVerticalScroll(0)
        end
    end
end
