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
    for _, filter in ipairs(tabs) do
        local width = minTabWidths[filter]
        local tab = Theme.tab(pane, L.activityFilters[filter], width, function()
            self.filter, self.index, self.selected = filter, 1, nil
            self:refresh()
        end)
        local caption = tab.label
        local measure = caption.GetUnboundedStringWidth or caption.GetStringWidth
        if measure then
            width = math.max(width, math.ceil(measure(caption) or 0) + 18)
        end
        tab:SetWidth(width)
        self.tabs[filter] = tab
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
    local function arrangeTabs(_, width)
        width = width and width > 1 and width or 450
        local x, y = 0, 0
        for _, filter in ipairs(tabs) do
            local tab = self.tabs[filter]
            local size = tab:GetWidth()
            if x > 0 and x + size > width then
                x, y = 0, y + 31
            end
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", x, -y)
            x = x + size + 4
        end
        self.card:SetPoint("TOPLEFT", 0, -y - 35)
        self.empty:SetPoint("TOPLEFT", 4, -y - 47)
        self.empty:SetPoint("TOPRIGHT", -4, -y - 47)
        self.loadingView.pane:SetPoint("TOPLEFT", 0, -y - 35)
        self.loadingView.pane:SetPoint("TOPRIGHT", 0, -y - 35)
    end
    pane:HookScript("OnSizeChanged", arrangeTabs)
    arrangeTabs(pane, pane:GetWidth())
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
    self.journal:SetPoint("BOTTOMLEFT", 11, 11)
    self.upgrade = Widgets.button(card, L.upgradeCompareReward, 145, function()
        local row = self.selected
        local item = addon.Activities.recommendedItem(row)
        if item then
            openUpgrade(row, item)
        end
    end)
    self.upgrade:SetPoint("BOTTOMRIGHT", -11, 11)
    self.lootButton = Widgets.button(card, L.activityOpenLoot, 133, function()
        self:showLoot()
    end)
    self.lootButton:SetPoint("BOTTOMLEFT", 11, 11)
    return self
end

function View:showLoot()
    local row = self.selected
    local items = row and addon.DungeonCatalogue.drops(row.dungeonKey)
    if not items then
        return
    end
    self.lootPicker = self.lootPicker or addon.NamePicker.new(self.pane)
    local platform, catalogue = self.core.platform, addon.NameCatalog
    local requested = {}
    self.lootPicker:open(
        L.activityLootTitle:format(Widgets.display(row.name)),
        function(query)
            local matches, key = {}, catalogue.key(query)
            for _, id in ipairs(items) do
                local name = catalogue.itemName(platform, id)
                if key == "" or (name and catalogue.key(name):find(key, 1, true)) then
                    matches[#matches + 1] = { id = id, item = true, name = name or L.activityLootItemLoading }
                end
            end
            return matches
        end,
        nil,
        nil,
        L.activityLootSearchEmpty,
        function(id)
            local name = catalogue.itemName(platform, id)
            if not name and not requested[id] then
                requested[id] = true
                local api = platform.api.C_Item
                platform:read(api and api.RequestLoadItemDataByID, id)
            end
            return name
        end
    )
end

function View:advance(direction)
    self.index, self.selected = self.index + direction, nil
    self:refresh()
end

function View:showRecommendation(target)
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

local function appendLoot(lines, loot, reading)
    if reading then
        lines[#lines + 1] = L.activityLootLoading
        return
    end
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

local function itemsName(platform, id)
    return Widgets.display(addon.NameCatalog.itemName(platform, id) or L.pickerUnknownItem)
end

local function professionDetails(platform, row, lines)
    local profession, target = row.profession, row.source
    local zone = row.map and addon.NameCatalog.zoneName(platform, row.map)
    lines[#lines + 1] =
        L.activitySkill:format(Widgets.display(profession.name), profession.rank, profession.maximum)
    if target then
        lines[#lines + 1] = target.quest and L.activityRankQuest
            or target.item and L.activityRankBook
            or L.activityRankTrainer
        if row.locked then
            lines[#lines + 1] = L.activityRankLevel:format(row.requiredLevel)
        elseif row.ready then
            lines[#lines + 1] = L.activityTurnIn
        end
        local location = zone and (" · " .. Widgets.display(zone)) or ""
        if target.x then
            location = location .. (" · %.1f, %.1f"):format(target.x, target.y)
        end
        lines[#lines + 1] = L.activityRankNPC:format(Widgets.display(target.npc)) .. location
        if target.estimate then
            lines[#lines + 1] = L.activityRankTrainerEstimate
        end
        if target.quest and not row.ready and L.activityRankObjectives[target.quest] then
            lines[#lines + 1] = L.activityRankObjectives[target.quest]
        end
        for _, material in ipairs(target.materials or {}) do
            lines[#lines + 1] = L.activityCraftReagent:format(material[2], itemsName(platform, material[1]))
        end
    elseif row.kind == "gather" then
        lines[#lines + 1] = zone and L.activityGather:format(Widgets.display(zone))
            or profession.id == 356 and L.activityGatherFishing
            or L.activityUnavailable
    elseif row.options and #row.options > 0 then
        lines[#lines + 1] = L.activityCraftTitle
        for _, option in ipairs(row.options) do
            local recipe = option.recipe
            lines[#lines + 1] = "• "
                .. Widgets.display(recipe.name)
                .. " · "
                .. L.activityCraftDifficulty[recipe.difficulty]
            for _, material in ipairs(option.materials) do
                local reagent = L.activityCraftReagent:format(material.need, itemsName(platform, material.id))
                local availability = not material.missing and L.activityCraftStockUnknown
                    or material.missing == 0 and L.activityCraftAvailable
                    or L.activityCraftMissing:format(material.missing)
                lines[#lines + 1] = reagent .. availability
            end
        end
        if row.farm and zone then
            local alternative = addon.NameCatalog.zoneName(platform, row.farm.alternative)
            local places = Widgets.display(zone)
                .. (alternative and (" / " .. Widgets.display(alternative)) or "")
            lines[#lines + 1] =
                L.activityFarm:format(itemsName(platform, row.farm.item), row.farm.quantity, places)
        end
    else
        lines[#lines + 1] = L.activityCraftRead
    end
end

local function description(platform, row)
    local lines = {}
    if row.kind == "zone" then
        lines[#lines + 1] = addon.DungeonDraftView.range(row.low, row.high)
        if row.active + row.available > 0 then
            lines[#lines + 1] = L.activityZoneWork:format(row.active, row.available)
        elseif row.potential == 0 then
            lines[#lines + 1] = L.activityZoneUnknown
        end
        if row.potential > 0 then
            lines[#lines + 1] = L.activityZonePossible:format(row.potential)
            if row.potentialWork > 0 then
                lines[#lines + 1] = L.activityZoneObjectives:format(row.potentialWork)
            end
        end
        local remote = {}
        for id in pairs(row.remoteStarts) do
            local place = addon.NameCatalog.zoneName(platform, id)
            if place then
                remote[#remote + 1] = Widgets.display(place)
            end
        end
        table.sort(remote)
        if #remote > 0 then
            lines[#lines + 1] = L.activityZoneSources:format(table.concat(remote, ", "))
        end
        for _, example in ipairs(row.examples) do
            local caption = Widgets.display(example.name)
            if example.catalogued then
                local zone = example.start and addon.NameCatalog.zoneName(platform, example.start)
                if zone then
                    caption = L.activityZoneExamplePickup:format(caption, Widgets.display(zone))
                end
            end
            lines[#lines + 1] = "• " .. caption
        end
        if row.readyCount > 0 then
            local ready = L.activityZoneReady:format(row.readyCount)
            lines[#lines + 1] = row.xp and (ready .. " · " .. L.activityXP:format(row.xp)) or ready
        end
    elseif row.family == "profession" then
        professionDetails(platform, row, lines)
    elseif row.kind == "quest" then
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
        appendLoot(lines, row.loot, row.lootReading)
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
    if self.lootPicker and self.lootPicker.pendingNames and self.lootPicker.pane:IsShown() then
        self.lootPicker:refresh()
    end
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
    local journal = row
        and (row.active or (row.kind == "quest" and not row.source))
        and type(platform.api.QuestMapFrame_OpenToQuestDetails) == "function"
    local map = row and row.map and type(worldMap(platform.api)) == "function"
    self.journal:SetShown(journal or map ~= nil and map ~= false)
    Theme.setText(self.journal, journal and L.activityOpenQuest or L.activityOpenMap)
    self.upgrade:SetShown(addon.Activities.recommendedItem(row) ~= nil)
    self.lootButton:SetShown(row ~= nil and row.dungeonKey ~= nil)
    if row then
        Theme.setText(
            self.category,
            L.activityGoals[row.goal]
                or row.kind == "dungeon" and L.signalKinds.dungeon
                or row.class and L.activityClass
                or L.activityFilters.quests
        )
        Theme.setText(self.title, Widgets.display(row.name))
        Theme.setText(self.details, description(platform, row))
        self.scroll:SetPoint(
            "BOTTOMRIGHT",
            -29,
            (self.journal:IsShown() or self.upgrade:IsShown() or self.lootButton:IsShown()) and 44 or 12
        )
        self.arrange(self.scroll, self.scroll:GetWidth())
        if switched then
            self.scroll:SetVerticalScroll(0)
        end
    end
end
