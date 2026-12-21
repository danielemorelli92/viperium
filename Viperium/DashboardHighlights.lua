local _, addon = ...
local L, Theme, Date, Widgets = addon.L, addon.Theme, addon.CalendarDate, addon.Widgets
local colors, display = Theme.colors, Widgets.display
local tileSize, gap, maxTiles = 140, 8, 6
local Highlights = {}
Highlights.__index = Highlights
addon.DashboardHighlights = Highlights

local function text(parent, font, color, x, y, right)
    local region = Theme.label(parent, font, color)
    region:SetPoint("TOPLEFT", x, y)
    region:SetPoint("TOPRIGHT", -(right or 10), y)
    region:SetWordWrap(false)
    return region
end

local function panel(parent, color)
    local frame = CreateFrame("Frame", nil, parent)
    Theme.rectangle(frame, color):SetAllPoints()
    Theme.outline(frame, colors.divider)
    return frame
end

local function item(parent, action)
    local button = Theme.surface(parent, action)
    Theme.outline(button, colors.divider)
    button.icon = Theme.icon(button, "activities", 24, colors.mint)
    button.icon:SetPoint("LEFT", 11, 0)
    button.title = text(button, "GameFontNormal", colors.text, 45, -8)
    button.subtitle = text(button, "GameFontHighlightSmall", colors.muted, 45, -26)
    return button
end

local function rewardTile(parent, open, move)
    local tile = Theme.surface(parent, function(control)
        if control.row then
            open("activities", "activities", control.row)
        end
    end)
    tile.cardID = "activities"
    tile:SetSize(tileSize, tileSize)
    tile:SetScript("OnMouseWheel", function(_, delta)
        move(delta > 0 and -1 or 1)
    end)
    Theme.outline(tile, colors.divider)
    local edge = Theme.rectangle(tile, colors.mint, "ARTWORK")
    edge:SetPoint("TOPLEFT", 1, -1)
    edge:SetPoint("TOPRIGHT", -1, -1)
    edge:SetHeight(2)
    tile.icon = Theme.icon(tile, "quest", 24, colors.mint)
    tile.icon:SetPoint("TOPLEFT", 10, -10)
    Widgets.itemIcon(tile, 24, 10)
    tile.itemIcon:ClearAllPoints()
    tile.itemIcon:SetPoint("TOPLEFT", 10, -10)
    tile.xp = text(tile, "GameFontHighlightSmall", colors.muted, 40, -17, 33)
    tile.title = Theme.label(tile, "GameFontNormal", colors.text)
    tile.title:SetPoint("TOPLEFT", 10, -39)
    tile.title:SetPoint("BOTTOMRIGHT", -10, 65)
    tile.title:SetJustifyV("TOP")
    tile.title:SetWordWrap(true)
    tile.benefit = text(tile, "GameFontHighlightSmall", colors.mint, 10, -77)
    local divider = Theme.rectangle(tile, colors.divider, "ARTWORK")
    divider:SetPoint("TOPLEFT", 10, -95)
    divider:SetPoint("TOPRIGHT", -10, -95)
    divider:SetHeight(1)
    tile.category = text(tile, "GameFontHighlightSmall", colors.gold, 10, -101)
    tile.source = text(tile, "GameFontHighlightSmall", colors.text, 10, -118)
    tile.compare = Theme.iconButton(tile, "upgrades", L.upgradeCompare, 22, function()
        if addon.pageAvailable("upgrades") and tile.reward then
            open(
                "upgrades",
                nil,
                { id = tile.reward.id, source = tile.row, result = tile.reward.comparisonResult }
            )
        end
    end)
    tile.compare:SetPoint("TOPRIGHT", -7, -9)
    tile:Hide()
    return tile
end

function Highlights.new(parent, open, onChange, personalService)
    local self = setmetatable({ index = 1, last = 1, tiles = {}, guildRows = {} }, Highlights)
    self.personalService = personalService
    local banner = panel(parent, colors.selected)
    Theme.outline(banner, colors.edge)
    local eventIcon = Theme.icon(banner, "calendar", 36, colors.gold)
    eventIcon:SetPoint("LEFT", 15, 0)
    self.banner, self.eventIcon = banner, eventIcon
    text(banner, "GameFontHighlightSmall", colors.gold, 62, -10, 124):SetText(L.dashboardGuildEvent)
    self.eventWhen = text(banner, "GameFontHighlight", colors.mint, 62, -62, 124)
    self.eventTitle = text(banner, "GameFontNormalHuge", colors.text, 62, -31, 124)
    local openEvent = Theme.primaryButton(banner, L.dashboardOpenEvent, 103, function()
        local event = self.event
        if event then
            open(event.page, nil, event.key)
        end
    end)
    openEvent:SetPoint("RIGHT", -11, 0)

    local recommendations = CreateFrame("Frame", nil, parent)
    self.recommendations = recommendations
    text(recommendations, "GameFontNormalLarge", colors.text, 0, -4, 66):SetText(L.dashboardWhatNow)
    local function move(delta)
        local index = math.max(1, math.min(self.last, self.index + delta))
        if index ~= self.index then
            self.index = index
            onChange()
        end
    end
    local nextItem = Theme.iconButton(recommendations, "right", L.membersNext, 25, function()
        move(1)
    end)
    local prevItem = Theme.iconButton(recommendations, "left", L.membersPrevious, 25, function()
        move(-1)
    end)
    nextItem:SetPoint("TOPRIGHT", 0, 0)
    prevItem:SetPoint("RIGHT", nextItem, "LEFT", -5, 0)
    self.nextItem, self.prevItem = nextItem, prevItem
    self.status = text(recommendations, "GameFontHighlight", colors.muted, 0, -34)
    self.status:SetWordWrap(true)
    self.loading = addon.LoadingView.new(recommendations)
    self.loading.pane:SetPoint("TOPLEFT", 0, -34)
    self.loading.pane:SetPoint("TOPRIGHT", 0, -34)
    self.loading.pane:SetHeight(108)

    for index = 1, maxTiles do
        local tile = rewardTile(recommendations, open, move)
        tile:SetPoint("TOPLEFT", (index - 1) * (tileSize + gap), -34)
        self.tiles[index] = tile
    end
    local guild = panel(parent, colors.rail)
    self.guild = guild
    text(guild, "GameFontNormalLarge", colors.text, 12, -10):SetText(L.dashboardInGuild)
    for index = 1, 2 do
        local row = item(guild, function()
            local signal = self.signals[index]
            if signal then
                open("groups", signal.section, signal.key)
            end
        end)
        row:SetPoint("TOPLEFT", 11, -38 - (index - 1) * 53)
        row:SetPoint("TOPRIGHT", -11, -38 - (index - 1) * 53)
        row:SetHeight(46)
        self.guildRows[index] = row
    end
    local board = Theme.button(guild, L.dashboardOpenRequests, 126, 23, function()
        open("groups", "groups")
    end, true)
    board:SetPoint("BOTTOMLEFT", 11, 10)
    board:SetPoint("BOTTOMRIGHT", -11, 10)
    return self
end

local function tileReward(row, reward, xp, service)
    if row.kind == "zone" then
        local count = row.active + row.available + row.readyCount
        local possible = row.potential or 0
        local benefit = possible > 0 and count > 0 and L.activityZoneMixed:format(count, possible)
            or possible > 0 and L.activityZoneCatalogue:format(possible)
            or count > 0 and L.activityZoneTitle:format(count)
            or addon.DungeonDraftView.range(row.low, row.high)
        return display(row.name), benefit
    elseif row.family == "profession" then
        local best = row.options and row.options[1]
        local benefit = row.locked and L.activityRankLevel:format(row.requiredLevel)
            or row.kind == "profession" and L.activityRankTrainer
            or L.activitySkill:format(
                display(row.profession.name),
                row.profession.rank,
                row.profession.maximum
            )
        return display(best and best.recipe.name or row.name), benefit
    elseif reward then
        if reward.comparisonResult then
            local p = addon.ComparisonPresentation
            if p.personalStale(reward.comparisonResult, service) then
                return display(reward.name), L.comparisonUpdating
            end
            local labels = p.labels(reward.comparisonResult)
            table.insert(labels, 1, (p.gain(reward.comparisonResult)))
            return display(reward.name), table.concat(labels, " · ")
        end
        local gain = reward.metric == "capacity" and L.upgradeCapacityGain or L.upgradePointGain
        return display(reward.name), gain:format(reward.delta)
    elseif row.unlock then
        return display(row.unlock), L.dashboardUnlock
    elseif row.futureUnlock then
        return display(row.futureUnlock), L.dashboardFutureUnlock
    elseif xp then
        return xp, row.ready and L.activityTurnIn or L.dashboardExperience
    elseif row.kind == "dungeon" then
        local count = #row.quests
        local title = count == 1 and L.dashboardOneQuest
            or count > 1 and L.dashboardQuestCount:format(count)
            or #row.preparation > 0 and L.dashboardPrepareDungeon
            or L.dashboardExploreDungeon
        return title, addon.DungeonDraftView.range(row.activity.low, row.activity.high)
    end
    return row.ready and L.activityTurnIn or L.dashboardContinueQuest, row.area and display(row.area)
end

local function tileSource(row, reward)
    if row.kind == "zone" then
        return L.activityGoals.level, addon.DungeonDraftView.range(row.low, row.high)
    elseif row.family == "profession" then
        return L.activityGoals.profession, row.source and row.source.npc or row.profession.name
    elseif row.kind == "dungeon" then
        if reward and row.loot and row.loot.upgrades[1] == reward then
            return L.dashboardDungeonLoot, row.name
        elseif reward and row.rewardQuest then
            return L.dashboardDungeonQuest, row.rewardQuest
        end
        return L.signalKinds.dungeon, row.name
    end
    return row.class and L.activityClass or L.dashboardQuest, row.name
end

local function showReward(tile, row, service)
    local reward = addon.Activities.recommendedItem(row)
    local iconItem = reward and reward.id
        or row.product
        or (row.family == "profession" and row.source and row.source.item)
    local xp = row.xp and L.activityXP:format(row.xp)
    local title, benefit = tileReward(row, reward, xp, service)
    local category, source = tileSource(row, reward)
    tile.row, tile.reward = row, reward
    Widgets.setItem(tile, iconItem, reward and reward.comparisonResult and reward.comparisonResult.item.link)
    tile.icon:SetShown(not iconItem)
    if not iconItem then
        Theme.setIcon(tile.icon, row.family == "profession" and "crafting" or row.kind, colors.mint)
    end
    tile.compare:SetShown(addon.pageAvailable("upgrades") and reward ~= nil)
    Theme.setText(tile.title, title)
    Theme.setText(tile.benefit, benefit or "")
    Theme.setText(tile.xp, (reward or row.unlock or row.futureUnlock or row.kind == "zone") and xp or "")
    Theme.setText(tile.category, L.activityGoals[row.goal] or category)
    Theme.setText(tile.source, display(source))
end

local function dateText(event, at)
    if event.start <= at then
        return L.dashboardEventRunning
    end
    local now, start = Date.toRome(at), Date.toRome(event.start)
    local _, month, day, hour, minute = Date.parts(start)
    if Date.midnight(now) == Date.midnight(start) then
        return L.dashboardTodayAt:format(hour, minute)
    end
    return L.dashboardDayAt:format(day, month, hour, minute)
end

function Highlights:choose(rows)
    if self.rows == rows then
        return
    end
    local previous = self.rows and self.rows[self.index]
    self.rows, self.index = rows, 1
    if previous then
        for index, row in ipairs(rows) do
            if row.kind == previous.kind and row.id == previous.id then
                self.index = index
                break
            end
        end
    end
end

function Highlights:drawActivities(width, rows, status)
    self:choose(rows)
    local count = math.min(maxTiles, math.max(1, math.floor((width + gap) / (tileSize + gap))))
    local hasRows = #rows > 0
    self.last = math.max(1, #rows - count + 1)
    self.index = math.min(self.index, self.last)
    self.recommendations:SetShown(hasRows or status ~= nil)
    self.prevItem:SetShown(self.last > 1)
    self.nextItem:SetShown(self.last > 1)
    self.prevItem:SetEnabled(self.index > 1)
    self.nextItem:SetEnabled(self.index < self.last)
    self.prevItem.icon:SetAlpha(self.index > 1 and 1 or 0.35)
    self.nextItem.icon:SetAlpha(self.index < self.last and 1 or 0.35)
    local reading = not hasRows and status == "activityReading"
    self.loading:set(reading and L.activityReading or nil)
    self.status:SetShown(not hasRows and status ~= nil and not reading)
    if status then
        Theme.setText(self.status, L[status])
    end
    local service = self.personalService and self.personalService()
    for index, tile in ipairs(self.tiles) do
        local row = index <= count and rows[self.index + index - 1] or nil
        local reward = row and addon.Activities.recommendedItem(row)
        local stale = not not (
            reward and addon.ComparisonPresentation.personalStale(reward.comparisonResult, service)
        )
        if row and (row ~= tile.row or stale ~= tile.stale) then
            showReward(tile, row, service)
            tile.stale = stale
        end
        tile:SetShown(row ~= nil)
        tile:EnableMouseWheel(row ~= nil and self.last > 1)
    end
    return hasRows and (34 + tileSize) or reading and 142 or status and 67 or 0
end

function Highlights:arrange(width, event, rows, status, signals, at)
    self.event, self.signals = event, signals
    self.banner:SetShown(event ~= nil)
    local top = 0
    if event then
        self.banner:SetPoint("TOPLEFT", 0, 0)
        self.banner:SetSize(width, 89)
        local when = dateText(event, at)
        Theme.setText(self.eventWhen, event.joined and (when .. " · " .. L.dashboardEventJoined) or when)
        Theme.setText(self.eventTitle, display(event.title))
        Theme.setIcon(
            self.eventIcon,
            event.page == "competitions" and "tournaments" or "calendar",
            colors.gold
        )
        top = 102
    end
    local guildHeight = #signals > 0 and 74 + 53 * #signals or 0
    local split = width >= 600 and (#rows > 0 or status ~= nil) and guildHeight > 0
    local activityWidth = split and math.floor(width * 0.62) or width
    local activityHeight = self:drawActivities(activityWidth, rows, status)
    self.recommendations:SetPoint("TOPLEFT", 0, -top)
    self.recommendations:SetSize(activityWidth, math.max(1, activityHeight))
    self.guild:SetShown(guildHeight > 0)
    if guildHeight > 0 then
        local guildTop = not split and activityHeight > 0 and top + activityHeight + 12 or top
        self.guild:SetPoint("TOPLEFT", split and activityWidth + 12 or 0, -guildTop)
        self.guild:SetSize(split and width - activityWidth - 12 or width, guildHeight)
        for index, control in ipairs(self.guildRows) do
            local row = signals[index]
            control:SetShown(row ~= nil)
            if row then
                Theme.setIcon(control.icon, row.icon, colors.mint)
                Theme.setText(control.title, display(row.title))
                Theme.setText(control.subtitle, row.subtitle)
            end
        end
        return math.max(top + activityHeight, guildTop + guildHeight)
    end
    return top + activityHeight
end
