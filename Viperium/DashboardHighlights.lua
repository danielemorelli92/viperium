local _, addon = ...
local L, Theme, Date, Widgets = addon.L, addon.Theme, addon.CalendarDate, addon.Widgets
local colors, sizes, display = Theme.colors, Theme.sizes, Widgets.display
local tileWidth, tileHeight, gap, maxTiles = 184, 112, 10, 6
local rowHeight, sectionHeight = 60, 30
local Highlights = {}
Highlights.__index = Highlights
addon.DashboardHighlights = Highlights
Highlights.tileWidth, Highlights.tileHeight = tileWidth, tileHeight

local function text(parent, style, color, x, y, right)
    local region = Theme.text(parent, style, color)
    region:SetPoint("TOPLEFT", x, y)
    region:SetPoint("TOPRIGHT", -(right or 10), y)
    region:SetWordWrap(false)
    return region
end

-- A 44 px framed square that holds an icon or the date tile.
local function iconBox(parent, edge)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(44, 44)
    box:SetPoint("LEFT", sizes.panelPadding, 0)
    Theme.gradient(Theme.rectangle(box, colors.content), { 0.09, 0.13, 0.11, 1 }, { 0.17, 0.23, 0.18, 1 })
    Theme.outline(box, edge or colors.gold, 2, 0, "BORDER")
    return box
end

-- A to-do row: icon box, title with an optional chip, one meta line and one
-- button on the right.
local function todoRow(parent, caption, kind, action, clickable)
    local row
    if clickable then
        row = Theme.surface(parent, action)
        row.fill:SetColorTexture(0, 0, 0, 0)
        row.lip:Hide()
        row.edge:Hide()
    else
        row = CreateFrame("Frame", nil, parent)
    end
    row:SetHeight(rowHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.box = iconBox(row)
    row.title = text(row, "body", colors.text, 68, -13, 132)
    row.chip = Theme.chip(row, "gold", "")
    row.chip:Hide()
    row.meta = text(row, "meta", colors.muted, 68, -33, 132)
    row.action = Theme.actionButton(row, kind, caption, 108, action, sizes.compactButton)
    row.action:SetPoint("RIGHT", -sizes.panelPadding, 0)
    return row
end

local function setChip(row, style, caption)
    row.chip:SetShown(caption ~= nil)
    if caption then
        Theme.setChip(row.chip, style, caption)
        row.chip:ClearAllPoints()
        row.chip:SetPoint("LEFT", row.title, "LEFT", math.ceil(Theme.textWidth(row.title, 7)) + 8, 0)
    end
end

local function rewardTile(parent, open, move)
    local tile = Theme.surface(parent, function(control)
        if control.row then
            open(addon.Activities.page(control.row), "activities", control.row)
        end
    end)
    tile.cardID = "activities"
    tile:SetSize(tileWidth, tileHeight)
    tile.lip:Hide()
    tile.edge:Hide()
    tile:SetScript("OnMouseWheel", function(_, delta)
        move(delta > 0 and -1 or 1)
    end)
    Theme.outline(tile, colors.panelEdge)
    tile.icon = Theme.icon(tile, "quest", 24, colors.gold)
    tile.icon:SetPoint("TOPLEFT", 10, -10)
    Widgets.itemIcon(tile, 24, 10)
    tile.itemIcon:ClearAllPoints()
    tile.itemIcon:SetPoint("TOPLEFT", 10, -10)
    tile.category = text(tile, "label", colors.gold, 42, -10, 34)
    tile.source = text(tile, "meta", colors.muted, 42, -24, 34)
    tile.title = Theme.text(tile, "body", colors.text)
    tile.title:SetPoint("TOPLEFT", 10, -44)
    tile.title:SetPoint("TOPRIGHT", -10, -44)
    tile.title:SetHeight(32)
    tile.title:SetJustifyV("TOP")
    tile.title:SetWordWrap(true)
    local divider = Theme.rectangle(tile, colors.divider, "ARTWORK")
    divider:SetPoint("TOPLEFT", 10, -82)
    divider:SetPoint("TOPRIGHT", -10, -82)
    divider:SetHeight(1)
    tile.benefit = text(tile, "meta", colors.successText, 10, -90, 64)
    tile.xp = text(tile, "meta", colors.muted, 120, -90, 10)
    tile.xp:SetJustifyH("RIGHT")
    tile.compare = Theme.iconButton(tile, "upgrades", L.upgradeCompare, 22, function()
        if addon.pageAvailable("upgrades") and tile.reward then
            open(
                "upgrades",
                nil,
                { id = tile.reward.id, source = tile.row, result = tile.reward.comparisonResult }
            )
        end
    end)
    tile.compare:SetPoint("TOPRIGHT", -7, -8)
    tile:Hide()
    return tile
end

function Highlights.new(parent, open, onChange, personalService)
    local self = setmetatable({ index = 1, last = 1, tiles = {}, guildRows = {} }, Highlights)
    self.personalService = personalService
    -- Da fare oggi: the next commitment and the guild requests for you.
    local today = Theme.panel(parent, L.dashboardTodayTitle)
    self.today = today
    self.date = Theme.text(today.header, "meta", colors.muted)
    self.date:SetPoint("LEFT", today.title, "RIGHT", 12, 0)
    local board = Theme.actionButton(today.header, "secondary", L.dashboardOpenRequests, 132, function()
        open("groups", "groups")
    end, 24)
    board:SetPoint("RIGHT", -6, 0)
    self.board = board
    local banner = todoRow(today, L.dashboardOpenEvent, "primary", function()
        local event = self.event
        if event then
            open(event.page, nil, event.key)
        end
    end)
    self.banner = banner
    banner.box:Hide()
    local tileBox = iconBox(banner, colors.gold)
    local strip = Theme.rectangle(tileBox, Theme.hex("#7E2219"), "ARTWORK")
    strip:SetPoint("TOPLEFT", 2, -2)
    strip:SetPoint("TOPRIGHT", -2, -2)
    strip:SetHeight(12)
    self.eventMonth = Theme.text(tileBox, "label", { 1, 1, 1, 1 })
    self.eventMonth:SetPoint("TOP", 0, -3)
    self.eventDay = Theme.text(tileBox, "panel", colors.goldBright)
    self.eventDay:SetPoint("CENTER", 0, -6)
    self.eventIcon = Theme.icon(tileBox, "tournaments", 28, colors.gold)
    self.eventIcon:SetPoint("CENTER")
    self.eventTitle, self.eventWhen = banner.title, banner.meta
    for index = 1, 2 do
        local function choose()
            local signal = self.signals[index]
            if signal then
                open("groups", signal.section, signal.key)
            end
        end
        local row = todoRow(today, L.dashboardOpenSignal, "secondary", choose, true)
        row.icon = Theme.icon(row.box, "groups", 28, colors.gold)
        row.icon:SetPoint("CENTER")
        row.subtitle = row.meta
        self.guildRows[index] = row
    end
    self.guild = today

    local recommendations = CreateFrame("Frame", nil, parent)
    self.recommendations = recommendations
    local heading = Theme.text(recommendations, "panel", colors.goldTitle)
    heading:SetPoint("TOPLEFT", 0, -4)
    heading:SetText(L.dashboardWhatNow)
    local rule = Theme.rectangle(recommendations, colors.frame, "BORDER")
    rule:SetPoint("LEFT", heading, "RIGHT", 12, 0)
    rule:SetPoint("RIGHT", recommendations, "TOPRIGHT", -64, -11)
    rule:SetHeight(1)
    Theme.gradient(rule, colors.frame, { colors.frame[1], colors.frame[2], colors.frame[3], 0 }, "HORIZONTAL")
    local function move(delta)
        local index = math.max(1, math.min(self.last, self.index + delta))
        if index ~= self.index then
            self.index = index
            onChange()
        end
    end
    local nextItem = Theme.iconButton(recommendations, "right", L.membersNext, 24, function()
        move(1)
    end)
    local prevItem = Theme.iconButton(recommendations, "left", L.membersPrevious, 24, function()
        move(-1)
    end)
    nextItem:SetPoint("TOPRIGHT", 0, 0)
    prevItem:SetPoint("RIGHT", nextItem, "LEFT", -6, 0)
    self.nextItem, self.prevItem = nextItem, prevItem
    self.status = text(recommendations, "body", colors.muted, 0, -sectionHeight - 4)
    self.status:SetWordWrap(true)
    self.loading = addon.LoadingView.new(recommendations)
    self.loading.pane:SetPoint("TOPLEFT", 0, -sectionHeight)
    self.loading.pane:SetPoint("TOPRIGHT", 0, -sectionHeight)
    self.loading.pane:SetHeight(108)

    for index = 1, maxTiles do
        local tile = rewardTile(recommendations, open, move)
        tile:SetPoint("TOPLEFT", (index - 1) * (tileWidth + gap), -sectionHeight)
        self.tiles[index] = tile
    end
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
        return display(best and addon.GameNames.recipe(best.recipe.name) or row.name), benefit
    elseif reward then
        if reward.comparisonResult then
            local p = addon.ComparisonPresentation
            if p.personalStale(reward.comparisonResult, service) then
                return display(addon.GameNames.item(reward.name)), L.comparisonUpdating
            end
            local labels = p.labels(reward.comparisonResult)
            table.insert(labels, 1, (p.gain(reward.comparisonResult)))
            return display(addon.GameNames.item(reward.name)), table.concat(labels, " · ")
        end
        local gain = reward.metric == "capacity" and L.upgradeCapacityGain or L.upgradePointGain
        return display(addon.GameNames.item(reward.name)), gain:format(reward.delta)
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
        return L.activityGoals.profession,
            row.source and addon.GameNames.npc(row.source.npc) or row.profession.name
    elseif row.kind == "dungeon" then
        if reward and row.loot and (row.loot.upgrades[1] == reward or reward.builds) then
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
        Theme.setIcon(tile.icon, row.family == "profession" and "crafting" or row.kind, colors.gold)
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
    local count = math.min(maxTiles, math.max(1, math.floor((width + gap) / (tileWidth + gap))))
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
    return hasRows and (sectionHeight + tileHeight) or reading and sectionHeight + 108 or status and 60 or 0
end

-- Day line of the to-do panel, for example "lunedì 21 dicembre".
local function todayText(at)
    local _, month, day, _, _, weekday = Date.parts(Date.toRome(at))
    return L.dashboardDate:format(L.dashboardWeekdays[weekday], day, L.calendarMonths[month]:lower())
end

function Highlights:drawEvent(event, at)
    local start = Date.toRome(event.start)
    local _, month, day = Date.parts(start)
    local competition = event.page == "competitions"
    self.eventIcon:SetShown(competition)
    self.eventMonth:SetShown(not competition)
    self.eventDay:SetShown(not competition)
    Theme.setText(self.eventMonth, L.calendarMonths[month]:sub(1, 3):upper())
    Theme.setText(self.eventDay, tostring(day))
    Theme.setText(self.eventWhen, dateText(event, at))
    Theme.setText(self.eventTitle, display(event.title))
    local today = Date.midnight(Date.toRome(at)) == Date.midnight(start)
    if event.joined then
        setChip(self.banner, "green", L.dashboardChipJoined)
    elseif event.start <= at then
        setChip(self.banner, "green", L.dashboardEventRunning)
    elseif today then
        setChip(self.banner, "red", L.dashboardChipToday)
    else
        setChip(self.banner)
    end
end

function Highlights:arrange(width, event, rows, status, signals, at)
    self.event, self.signals = event, signals
    local count = (event and 1 or 0) + math.min(2, #signals)
    self.today:SetShown(count > 0)
    local top = 0
    if count > 0 then
        self.today:SetPoint("TOPLEFT", 0, 0)
        self.today:SetSize(width, sizes.panelHeader + 1 + count * rowHeight)
        Theme.setText(self.date, todayText(at))
        self.board:SetShown(#signals > 0)
        local y = -sizes.panelHeader - 1
        self.banner:SetShown(event ~= nil)
        if event then
            Widgets.span(self.banner, self.today, 1, y, 1)
            self:drawEvent(event, at)
            y = y - rowHeight
        end
        for index, control in ipairs(self.guildRows) do
            local row = signals[index]
            control:SetShown(row ~= nil)
            if row then
                Widgets.span(control, self.today, 1, y, 1)
                y = y - rowHeight
                Theme.setIcon(control.icon, row.icon, colors.gold)
                Theme.setText(control.title, display(row.title))
                Theme.setText(control.subtitle, row.subtitle)
            end
        end
        top = sizes.panelHeader + 1 + count * rowHeight + sizes.gap
    end
    local activityHeight = self:drawActivities(width, rows, status)
    self.recommendations:SetPoint("TOPLEFT", 0, -top)
    self.recommendations:SetSize(width, math.max(1, activityHeight))
    if activityHeight == 0 then
        return math.max(0, top - sizes.gap)
    end
    return top + activityHeight
end
