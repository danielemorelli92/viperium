local _, addon = ...
local L, Theme, Date = addon.L, addon.Theme, addon.CalendarDate
local colors, display = Theme.colors, addon.Widgets.display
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

function Highlights.new(parent, platform, open, onChange)
    local self =
        setmetatable({ platform = platform, index = 1, alternatives = {}, guildRows = {} }, Highlights)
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
    local nextItem = Theme.iconButton(recommendations, "right", L.membersNext, 25, function()
        self.index = self.index % #self.rows + 1
        onChange()
    end)
    local prevItem = Theme.iconButton(recommendations, "left", L.membersPrevious, 25, function()
        self.index = (self.index - 2) % #self.rows + 1
        onChange()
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

    local hero = panel(recommendations, colors.surface)
    hero:SetPoint("TOPLEFT", 0, -34)
    hero:SetPoint("TOPRIGHT", 0, -34)
    hero:SetHeight(149)
    self.hero = hero
    local badge = hero:CreateTexture(nil, "BACKGROUND", nil, 1)
    badge:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    badge:SetAlpha(0.16)
    badge:SetSize(108, 108)
    badge:SetPoint("RIGHT", -12, 0)
    self.badge = badge
    local art = hero:CreateTexture(nil, "BACKGROUND", nil, 2)
    art:SetPoint("TOPLEFT", 1, -1)
    art:SetPoint("BOTTOMRIGHT", -1, 1)
    self.art = art
    self.heroIcon = Theme.icon(hero, "dungeon", 31, colors.mint)
    self.heroIcon:SetPoint("TOPLEFT", 12, -14)
    self.title = text(hero, "GameFontNormalLarge", colors.text, 51, -14)
    self.category = text(hero, "GameFontHighlightSmall", colors.mint, 52, -34)
    self.summary = text(hero, "GameFontHighlight", colors.text, 15, -58)
    self.summary:SetJustifyV("TOP")
    self.summary:SetWordWrap(true)
    self.details = Theme.primaryButton(hero, L.dashboardDetails, 126, function()
        open("activities", "activities", self.selected)
    end)
    self.details:SetPoint("BOTTOMLEFT", 13, 11)
    self.compare = Theme.button(hero, L.upgradeCompare, 99, 29, function()
        local recommended = addon.Activities.recommendedItem(self.selected)
        if recommended then
            open("upgrades", nil, { id = recommended.id, source = self.selected })
        end
    end, true)
    self.compare:SetPoint("BOTTOMLEFT", 149, 13)
    for index = 1, 2 do
        local alternative = item(recommendations, function()
            open("activities", "activities", self.altRows[index])
        end)
        alternative:SetPoint("TOPLEFT", 0, -192 - (index - 1) * 51)
        alternative:SetPoint("TOPRIGHT", 0, -192 - (index - 1) * 51)
        alternative:SetHeight(44)
        self.alternatives[index] = alternative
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

local function activityKind(row)
    return row.kind == "dungeon" and "dungeon" or row.class and "class" or "quest"
end

local function activityText(row)
    local kind = activityKind(row)
    local caption = kind == "dungeon" and L.signalKinds.dungeon
        or kind == "class" and L.activityClass
        or L.dashboardQuest
    local line, secondary
    if kind == "dungeon" then
        local count = #row.quests
        line = count == 1 and L.dashboardOneQuest or count > 1 and L.dashboardQuestCount:format(count)
        local upgrades = row.loot and #row.loot.upgrades or 0
        secondary = upgrades == 1 and L.dashboardOneUpgrade
            or upgrades > 1 and L.dashboardUpgradeCount:format(upgrades)
            or row.reward and L.dashboardUsefulReward
            or #row.preparation > 0 and L.activityPreparation:format(#row.preparation)
        line = line or secondary or addon.DungeonDraftView.range(row.activity.low, row.activity.high)
    else
        line = row.unlock and L.activityUnlock:format(display(row.unlock))
            or row.futureUnlock and L.activityChainUnlock:format(display(row.futureUnlock))
            or row.ready and L.activityTurnIn
            or row.reward and L.dashboardUsefulReward
            or row.dungeon and L.activityQuestDungeon:format(display(row.dungeon.name))
            or row.area and display(row.area)
            or nil
        secondary = row.xp and L.activityXP:format(row.xp)
        line = line or secondary or L.activityFilters.quests
    end
    return kind, caption, line, secondary ~= line and secondary or nil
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
    local previous = self.selected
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

function Highlights:drawActivities(rows, status)
    self:choose(rows)
    local main = rows[self.index]
    self.selected = main
    self.recommendations:SetShown(main ~= nil or status ~= nil)
    self.hero:SetShown(main ~= nil)
    self.compare:SetShown(addon.Activities.recommendedItem(main) ~= nil)
    self.details.cardID = main and "activities" or nil
    self.prevItem:SetShown(#rows > 1)
    self.nextItem:SetShown(#rows > 1)
    local reading = main == nil and status == "activityReading"
    self.loading:set(reading and L.activityReading or nil)
    self.status:SetShown(main == nil and status ~= nil and not reading)
    if status then
        Theme.setText(self.status, L[status])
    end
    if not main then
        for _, row in ipairs(self.alternatives) do
            row:Hide()
        end
        return reading and 142 or status and 67 or 0
    end
    local kind, caption, first, second = activityText(main)
    Theme.setIcon(self.heroIcon, kind == "class" and "quest" or kind, colors.mint)
    Theme.setText(self.title, display(main.name))
    Theme.setText(self.category, caption)
    Theme.setText(self.summary, second and (first .. "\n" .. second) or first)
    local drowned = false
    if kind == "dungeon" then
        local api = self.platform.api.C_Map
        local key = addon.NameCatalog.key
        self.drownedName = self.drownedName or self.platform:read(api and api.GetAreaInfo, 16550)
        drowned = key(main.name) == "the drowned city"
            or self.drownedName and key(main.name) == key(self.drownedName)
    end
    if drowned and not self.artLoaded then
        self.art:SetTexture("Interface\\AddOns\\Viperium\\DrownedCity.tga")
        self.artLoaded = true
    end
    self.art:SetShown(not not drowned)
    self.badge:SetShown(not drowned)

    local alternatives, kinds = {}, { [kind] = true }
    for offset = 1, #rows - 1 do
        local row = rows[(self.index + offset - 1) % #rows + 1]
        local alternativeKind = activityKind(row)
        if not kinds[alternativeKind] then
            kinds[alternativeKind] = true
            alternatives[#alternatives + 1] = row
            if #alternatives == 2 then
                break
            end
        end
    end
    for offset = 1, math.min(2, #rows - 1) do
        if #alternatives >= 2 then
            break
        end
        local row = rows[(self.index + offset - 1) % #rows + 1]
        if row ~= alternatives[1] then
            alternatives[#alternatives + 1] = row
        end
    end
    self.altRows = alternatives
    for index, control in ipairs(self.alternatives) do
        local row = alternatives[index]
        control:SetShown(row ~= nil)
        if row then
            local icon, _, line = activityText(row)
            Theme.setIcon(control.icon, icon == "class" and "quest" or icon, colors.mint)
            Theme.setText(control.title, display(row.name))
            Theme.setText(control.subtitle, line)
        end
    end
    return #alternatives == 0 and 183 or 185 + #alternatives * 51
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
    local activityHeight = self:drawActivities(rows, status)
    local guildHeight = #signals > 0 and 74 + 53 * #signals or 0
    local split = width >= 600 and activityHeight > 0 and guildHeight > 0
    local activityWidth = split and math.floor(width * 0.62) or width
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
