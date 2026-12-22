local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.RewardExperienceView = View

local rowHeight = 46
local chipHeight, detailWidth = 26, 250
local modes = { "zones", "quests", "class" }
local xpColor = Theme.hex("#C9A8F0")
local evidenceStyles = {
    turnIn = { "green", colors.success },
    active = { "gold", colors.gold },
    suggested = { "sky", colors.info },
    catalogued = { "grey", Theme.chipStyles.grey[2] },
    offer = { "sky", colors.info },
}

-- Widens a control to its caption; test doubles may not measure text.
local function fit(control, minimum, padding)
    local width = Theme.textWidth(control.label, 7)
    control:SetWidth(math.max(minimum, type(width) == "number" and math.ceil(width) + padding or minimum))
end

local function worldMap(api)
    return api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)
end

local function number(value)
    local text = tostring(math.floor(value))
    local formatted
    repeat
        text, formatted = text:gsub("^(%d+)(%d%d%d)", "%1.%2")
    until formatted == 0
    return text
end

function View.new(core, frame, heading, _, openUpgrade)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        zones = {},
        rows = {},
        mode = "zones",
        modeChips = {},
        openUpgrade = openUpgrade,
    }, View)

    -- Level banner: level, experience bar and ready turn-ins.
    local hero = Theme.plate(pane)
    hero:SetPoint("TOPLEFT")
    hero:SetPoint("TOPRIGHT")
    hero:SetHeight(66)
    self.hero = hero
    local caption = Theme.text(hero, "label", colors.muted)
    caption:SetPoint("TOPLEFT", 16, -12)
    caption:SetText(L.experienceLevelUp:upper())
    self.level = Theme.text(hero, "page", colors.goldBright)
    self.level:SetPoint("TOPLEFT", 16, -28)
    local bar = CreateFrame("Frame", nil, hero)
    bar:SetHeight(12)
    bar:SetPoint("BOTTOMLEFT", 190, 16)
    bar:SetPoint("BOTTOMRIGHT", -16, 16)
    Theme.rectangle(bar, Theme.hex("#0E1411")):SetAllPoints()
    Theme.outline(bar, colors.panelEdge)
    self.barFill = bar:CreateTexture(nil, "ARTWORK")
    self.barFill:SetPoint("TOPLEFT", 1, -1)
    self.barFill:SetPoint("BOTTOMLEFT", 1, 1)
    Theme.gradient(self.barFill, Theme.hex("#5B3F8A"), Theme.hex("#8F6ABF"))
    self.barReady = Theme.rectangle(bar, { 0.5, 0.8, 0.62, 0.45 }, "ARTWORK")
    self.barReady:SetPoint("TOPLEFT", self.barFill, "TOPRIGHT")
    self.barReady:SetPoint("BOTTOMLEFT", self.barFill, "BOTTOMRIGHT")
    self.bar = bar
    self.xp = Theme.text(hero, "meta", colors.text)
    self.xp:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 5)
    self.ready = Theme.text(hero, "meta", colors.mint)
    self.ready:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 5)

    -- Zone quests, recommended quests and class quests share the list.
    -- One segmented strip, as the sub-views of Equipaggiamento.
    local items = {}
    for _, mode in ipairs(modes) do
        items[#items + 1] = { mode, L.experienceModes[mode] }
    end
    self.modeBar = Theme.segmented(pane, items, function(mode)
        if mode ~= self.mode then
            self:setMode(mode)
        end
    end, chipHeight + 4)
    self.modeBar:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 0, -sizes.gap)
    for _, mode in ipairs(modes) do
        self.modeChips[mode] = self.modeBar.buttons[mode]
    end
    local top = sizes.gap + chipHeight + 4 + sizes.gap

    -- Suggested zones on the right.
    local zones = Theme.panel(pane, L.experienceZones)
    zones:SetPoint("TOPRIGHT", hero, "BOTTOMRIGHT", 0, -top)
    zones:SetPoint("BOTTOMRIGHT")
    zones:SetWidth(detailWidth)
    self.zonePanel = zones
    -- The right column grows with the window, so quest details keep room.
    pane:HookScript("OnSizeChanged", function(_, width)
        if type(width) == "number" and width > 0 then
            zones:SetWidth(math.max(detailWidth, math.min(340, math.floor(width * 0.36))))
        end
    end)
    self.zoneMap = Theme.actionButton(zones, "secondary", L.experienceZoneMap, 150, function()
        local platform = self.core.platform
        if self.shownZone and not platform:inCombat() then
            platform:read(worldMap(platform.api), self.shownZone)
        end
    end, chipHeight)
    -- On the chip line above the zone panel, so the three zones keep their room.
    self.zoneMap:SetPoint("TOPRIGHT", hero, "BOTTOMRIGHT", 0, -sizes.gap)
    fit(self.zoneMap, 120, 28)
    for i = 1, 3 do
        local zone = Theme.button(zones, "", 182, 52, function(button)
            self.selected = button.zoneID
            self:refresh(true)
        end)
        zone:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 1 - (i - 1) * 52)
        zone:SetPoint("TOPRIGHT", -1, -sizes.panelHeader - 1 - (i - 1) * 52)
        -- The button text stays for accessibility and tests; rows draw their own lines.
        local label = zone.label
        if type(label) == "table" then
            label:SetAlpha(0)
        end
        zone.name = Theme.text(zone, "body", colors.text)
        zone.name:SetPoint("TOPLEFT", 12, -10)
        zone.range = Theme.text(zone, "meta", colors.muted)
        zone.range:SetPoint("TOPRIGHT", -12, -11)
        zone.meta = Theme.text(zone, "meta", colors.mint)
        zone.meta:SetPoint("TOPLEFT", 12, -29)
        zone.meta:SetPoint("RIGHT", -12, 0)
        zone.meta:SetWordWrap(false)
        self.zones[i] = zone
    end

    -- Quests of the chosen zone.
    local list = Theme.panel(pane, L.experienceSteps)
    list:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 0, -top)
    list:SetPoint("BOTTOMRIGHT", zones, "BOTTOMLEFT", -sizes.gap, 0)
    self.list = list
    local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 1)
    scroll:SetPoint("BOTTOMRIGHT", -24, 1)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.content = scroll, content
    self.message = Theme.text(content, "body", colors.muted)
    self.message:SetPoint("TOPLEFT", 12, -14)
    self.message:SetPoint("RIGHT", -12, 0)
    self.message:SetWordWrap(true)
    return self
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.content, function(control)
        if control.quest then
            self.exactRecommendation, self.selectedQuest = nil, control.quest
            self:refresh(true)
        end
    end)
    row:SetHeight(rowHeight)
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetSize(4, 30)
    row.bar:SetPoint("LEFT", 10, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 24, -7)
    row.name:SetPoint("RIGHT", -150, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 24, -26)
    row.meta:SetPoint("RIGHT", -150, 0)
    row.meta:SetWordWrap(false)
    row.chip = Theme.chip(row, "grey", "")
    row.chip:SetPoint("TOPRIGHT", -12, -6)
    row.xp = Theme.text(row, "meta", xpColor)
    row.xp:SetPoint("TOPRIGHT", -12, -28)
    row.xp:SetJustifyH("RIGHT")
    self.rows[index] = row
    return row
end

-- Quest rows: one name line, one meta line, a state chip and the XP.
function View:fill(entries)
    local y = 0
    for index, entry in ipairs(entries) do
        local row = self:row(index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", 0, -y)
        Theme.stripeRow(row, index)
        local style = evidenceStyles[entry.evidence] or evidenceStyles.catalogued
        row.bar:SetColorTexture(unpack(style[2]))
        Theme.setText(row.name, entry.name)
        Theme.setText(row.meta, entry.meta)
        Theme.setChip(row.chip, style[1], entry.state)
        Theme.setText(row.xp, entry.xp or "")
        row.quest = entry.quest
        row:EnableMouse(entry.quest ~= nil)
        Theme.selectRow(row, entry.quest ~= nil and entry.quest == self.selectedQuest)
        row:Show()
        y = y + rowHeight
    end
    for index = #entries + 1, #self.rows do
        self.rows[index]:Hide()
    end
    return y
end

--- The list as text, one quest per line ("name · state · XP · pickup").
function View:detailText()
    return self.text or ""
end

function View:refreshHero(groups)
    local platform = self.core.platform
    local api = platform.api
    local level = platform:read(api.UnitLevel, "player")
    local current = api.UnitXP and platform:read(api.UnitXP, "player")
    local maximum = api.UnitXPMax and platform:read(api.UnitXPMax, "player")
    local known = addon.isInteger(level, 1, 255)
    local capped = known and level >= 60
    Theme.setText(
        self.level,
        capped and L.experienceLevelCap:format(level)
            or known and L.experienceLevel:format(level, level + 1)
            or ""
    )
    local ready = 0
    for _, zone in ipairs(groups or {}) do
        for _, row in ipairs(addon.RewardExperience.details(self.projected, zone.id) or {}) do
            if row.evidence == "turnIn" and type(row.xp) == "number" then
                ready = ready + row.xp
            end
        end
    end
    local measured = not capped and type(current) == "number" and type(maximum) == "number" and maximum > 0
    self.bar:SetShown(measured)
    self.xp:SetShown(measured)
    Theme.setText(self.ready, ready > 0 and L.experienceReady:format(number(ready)) or "")
    if measured then
        Theme.setText(self.xp, L.experienceBar:format(number(current), number(maximum)))
        local width = math.max(1, (self.bar:GetWidth() or 0) - 2)
        local share = math.max(0, math.min(1, current / maximum))
        local extra = math.max(0, math.min(1 - share, ready / maximum))
        self.barFill:SetWidth(math.max(0.01, width * share))
        self.barReady:SetWidth(math.max(0.01, width * extra))
        self.barReady:SetShown(extra > 0)
    end
end

function View:setMode(mode)
    if mode == "zones" then
        self.questLink = nil
    end
    self.mode, self.exactRecommendation = mode, nil
    self:refresh(true)
end

-- Opens one quest of the current recommendations; a missing quest shows
-- nothing rather than another one (exact links from Equipaggiamento).
function View:selectExactRecommendation(target)
    if target.kind ~= "quest" or target.id == nil then
        return false
    end
    self.mode, self.exactRecommendation, self.selectedQuest, self.questLink = "quests", target, nil, true
    return true
end

-- Opens a zone or a quest named by a Home tile or an older link.
function View:showRecommendation(target)
    self.exactRecommendation = nil
    if target.kind == "zone" then
        self.mode, self.selected, self.questLink = "zones", target.id, nil
    elseif target.kind == "quest" then
        self.mode, self.selectedQuest, self.questLink = target.class and "class" or "quests", target, true
        local snapshot = self.core.activities:snapshot()
        for _, row in ipairs(snapshot and snapshot[self.mode] or {}) do
            if row.id == target.id then
                self.selectedQuest = row
                break
            end
        end
    end
    self:refresh(true)
end

function View:refresh(force)
    local snapshot, loading = self.core.activities:snapshot()
    local width = math.max(1, (self.scroll:GetWidth() or 0) - 4)
    if
        not force
        and self.snapshot == snapshot
        and self.loading == loading
        and self.width == width
        and self.drawnMode == self.mode
    then
        return
    end
    local model = addon.RewardExperience
    if self.snapshot ~= snapshot then
        self.projected = model.withObservedAlliance(snapshot, self.core.platform)
    end
    self.snapshot, self.loading, self.width, self.drawnMode = snapshot, loading, width, self.mode
    self.content:SetWidth(width)
    local questMode = self.mode ~= "zones"
    self.modeBar.select(self.mode)
    self.zonePanel:SetShown(not questMode)
    self.zoneMap:SetShown(false)
    if self.questPanel then
        self.questPanel:SetShown(questMode)
    end
    if questMode then
        return self:refreshQuests(snapshot, loading, force)
    end
    if loading then
        for _, button in ipairs(self.zones) do
            button:SetShown(false)
        end
        self:refreshHero()
        local height = self:fill({})
        self.message:Show()
        Theme.setText(self.message, L.activityReading)
        self.text = L.activityReading
        self.content:SetHeight(math.max(1, height + 40))
        self.scroll:SetVerticalScroll(0)
        return
    end
    local groups, selected = model.overview(self.projected)
    local explicitSelection
    for _, zone in ipairs(groups) do
        if zone.id == self.selected then
            explicitSelection = zone
            break
        end
    end
    self.selected = explicitSelection and explicitSelection.id
    selected = explicitSelection or selected
    for i, button in ipairs(self.zones) do
        local zone = groups[i]
        button.zoneID = zone and zone.id
        button:SetShown(zone ~= nil)
        if zone then
            local name = addon.Widgets.display(zone.name)
            Theme.setText(button, zone.low and L.rewardZoneRange:format(name, zone.low, zone.high) or name)
            Theme.setText(button.name, name)
            Theme.setText(button.range, zone.low and L.experienceRange:format(zone.low, zone.high) or "")
            local counts = {}
            for _, row in ipairs(model.details(self.projected, zone.id) or {}) do
                counts[row.evidence] = (counts[row.evidence] or 0) + 1
            end
            local parts = {}
            for _, evidence in ipairs({ "turnIn", "active" }) do
                if counts[evidence] then
                    parts[#parts + 1] = L.experienceZoneCount[evidence]:format(counts[evidence])
                end
            end
            Theme.setText(button.meta, table.concat(parts, " · "))
            if button.fill then
                button.fill:SetColorTexture(unpack(zone == selected and colors.selected or { 0, 0, 0, 0 }))
            end
            button:SetEnabled(zone ~= selected)
        end
    end
    self:refreshHero(groups)
    self.shownZone = selected and selected.id
    self.zoneMap:SetShown(selected ~= nil and type(worldMap(self.core.platform.api)) == "function")
    local entries, lines = {}, {}
    local function appendRows(rows, destination)
        for _, row in ipairs(rows or {}) do
            local name = addon.Widgets.display(row.name)
            local state = L.rewardQuestEvidence[row.evidence]
            local meta = {}
            if row.elite then
                meta[#meta + 1] = L.rewardQuestEliteOptional
            end
            local pickup
            if destination and row.start and row.start ~= destination then
                pickup = addon.NameCatalog.zoneName(self.core.platform, row.start)
            end
            if pickup then
                meta[#meta + 1] = L.rewardQuestPickupZone:format(addon.Widgets.display(pickup))
            end
            entries[#entries + 1] = {
                name = name,
                state = state,
                evidence = row.evidence,
                xp = row.xp and L.activityXP:format(row.xp),
                meta = #meta > 0 and table.concat(meta, " · ") or destination and "" or L.rewardZoneNoMap,
            }
            lines[#lines + 1] = ("%s · %s%s%s%s"):format(
                name,
                state,
                row.elite and (" · " .. L.rewardQuestEliteOptional) or "",
                row.xp and (" · " .. L.activityXP:format(row.xp)) or "",
                pickup and (" · " .. L.rewardQuestPickupZone:format(addon.Widgets.display(pickup))) or ""
            )
        end
    end
    local unlocated = self.projected and self.projected.unlocatedQuests
    if unlocated then
        appendRows(unlocated)
    end
    if selected then
        appendRows(model.details(self.projected, selected.id), selected.id)
    end
    Theme.setText(self.list.title, selected and addon.Widgets.display(selected.name) or L.experienceSteps)
    Theme.setText(self.list.count, #entries > 0 and L.experienceQuestCount:format(#entries) or "")
    local message
    if #entries == 0 then
        message = selected and L.rewardZoneNoQuests
            or #groups == 0 and L.rewardZoneUnavailable
            or L.rewardZoneChoose
    end
    local height = self:fill(entries)
    self.message:SetShown(message ~= nil)
    Theme.setText(self.message, message or "")
    self.text = message or table.concat(lines, "\n")
    self.content:SetHeight(math.max(1, height + (message and 40 or 0)))
    if force then
        self.scroll:SetVerticalScroll(0)
    end
end

-- The quest detail panel replaces the zones in the quest modes. It is built
-- on first use, so the zone page keeps its light dependencies.
function View:makeQuestPanel()
    local sizes = Theme.sizes
    local panel = Theme.panel(self.pane, "")
    panel:SetAllPoints(self.zonePanel)
    panel.title:SetPoint("RIGHT", -sizes.panelPadding, 0)
    panel.title:SetWordWrap(false)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 8)
    scroll:SetPoint("BOTTOMRIGHT", -24, sizes.compactButton + 2 * sizes.panelPadding)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    local core = self.core
    self.details = addon.ActivityDetails.new(content, core.platform, function()
        return core.upgrades
    end)
    scroll:HookScript("OnSizeChanged", function(_, width)
        self.details:arrange(width)
    end)
    local half = math.floor((detailWidth - 2 * sizes.panelPadding - 8) / 2)
    self.journal = Theme.actionButton(panel, "primary", L.activityOpenQuest, half, function()
        self:openQuest()
    end, sizes.compactButton)
    self.journal:SetPoint("BOTTOMLEFT", sizes.panelPadding, sizes.panelPadding)
    self.journal:SetPoint("RIGHT", panel, "BOTTOM", -4, 0)
    self.compare = Theme.actionButton(panel, "secondary", L.experienceCompare, half, function()
        local row = self.selectedQuest
        local item = addon.Activities.recommendedItem(row)
        if item and self.openUpgrade and addon.pageAvailable("upgrades") then
            self.openUpgrade(row, item)
        end
    end, sizes.compactButton)
    self.compare:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, sizes.panelPadding)
    self.compare:SetPoint("LEFT", panel, "BOTTOM", 4, 0)
    self.questPanel, self.questScroll = panel, scroll
end

-- Opens the quest in the journal when it is there, otherwise the map.
function View:openQuest()
    local platform, row = self.core.platform, self.selectedQuest
    local api = platform.api
    if not row or platform:inCombat() then
        return
    end
    if self:inJournal(row) then
        platform:read(api.QuestMapFrame_OpenToQuestDetails, row.id)
    elseif row.map then
        platform:read(worldMap(api), row.map)
    end
end

function View:inJournal(row)
    local platform = self.core.platform
    local api = platform.api
    return type(api.QuestMapFrame_OpenToQuestDetails) == "function"
        and platform:read(api.C_QuestLog and api.C_QuestLog.IsOnQuest, row.id) == true
end

function View:itemInfoUpdated(id, available)
    if available and self.details and self.selectedQuest and self.details.requested[id] then
        self.details.requested[id] = false
        self.details:arrange(self.questScroll:GetWidth())
    end
end

local function questState(row)
    if row.ready then
        return "turnIn"
    end
    return row.source and "offer" or "active"
end

-- Recommended quests: gear rewards, unlocks, turn-ins and offers nearby.
function View:refreshQuests(snapshot, loading, force)
    if not self.questPanel then
        self:makeQuestPanel()
    end
    self.questPanel:Show()
    self:refreshHero()
    local rows = snapshot and snapshot[self.mode] or {}
    local exact, selected = self.exactRecommendation, nil
    for _, row in ipairs(rows) do
        if exact and row.kind == exact.kind and row.id == exact.id then
            selected = row
        elseif not exact and self.selectedQuest and row.id == self.selectedQuest.id then
            selected = row
        end
    end
    if not exact then
        selected = selected or rows[1]
    end
    self.selectedQuest = selected
    local entries, lines, platform = {}, {}, self.core.platform
    for _, row in ipairs(rows) do
        local name = addon.Widgets.display(row.name)
        local state = questState(row)
        local area = row.area and addon.Widgets.display(row.area)
            or row.map and addon.NameCatalog.zoneName(platform, row.map)
        local meta = {}
        if area then
            meta[#meta + 1] = addon.Widgets.display(area)
        end
        if row.dungeon then
            meta[#meta + 1] = addon.Widgets.display(row.dungeon.name)
        end
        local benefit = row.reward and L.activityDetailGain:format(row.reward.delta)
            or row.xp and L.activityXP:format(row.xp)
        entries[#entries + 1] = {
            name = name,
            state = state == "offer" and L.experienceOffer or L.rewardQuestEvidence[state],
            evidence = state,
            xp = benefit,
            meta = table.concat(meta, " · "),
            quest = row,
        }
        lines[#lines + 1] = table.concat({ name, entries[#entries].state, benefit or "" }, " · ")
    end
    local height = self:fill(entries)
    Theme.setText(self.list.title, L.experienceModes[self.mode])
    Theme.setText(self.list.count, #entries > 0 and L.experienceQuestCount:format(#entries) or "")
    local message = #entries == 0
        and (
            loading and not snapshot and L.activityReading
            or snapshot and L.activityEmpty
            or L.activityUnavailable
        )
    self.message:SetShown(message ~= false)
    Theme.setText(self.message, message or "")
    self.text = message or table.concat(lines, "\n")
    self.content:SetHeight(math.max(1, height + (message and 40 or 0)))
    if force then
        self.scroll:SetVerticalScroll(0)
    end
    local panel = self.questPanel
    Theme.setText(panel.title, selected and addon.Widgets.display(selected.name) or "")
    self.questScroll:SetShown(selected ~= nil)
    local journal = selected and self:inJournal(selected)
    local map = selected and selected.map and type(worldMap(platform.api)) == "function"
    self.journal:SetShown(not not (journal or map))
    self.journal:SetEnabled(not platform:inCombat())
    Theme.setText(self.journal, journal and L.activityOpenQuest or L.activityOpenMap)
    self.compare:SetShown(
        addon.pageAvailable("upgrades") and addon.Activities.recommendedItem(selected) ~= nil
    )
    if selected then
        self.details:set(selected)
        self.details:arrange(self.questScroll:GetWidth())
        if force then
            self.questScroll:SetVerticalScroll(0)
        end
    end
end
