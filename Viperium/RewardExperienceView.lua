local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, number = Theme.colors, addon.grouped
local View = {}
View.__index = View
addon.RewardExperienceView = View

-- Missioni: how far the next level is, a picture card for the next steps and
-- for each suggested zone, then the quests of the chosen card on two columns.
-- A pressed quest opens on the right half, with its rewards and its actions.
-- RewardExperienceRows.lua has the words of cards and rows, RewardExperienceQuest.lua
-- the open quest; `View.ui` holds what the three share.
local rowHeight, rowGap = 54, 28
local topHeight, headHeight, cardGap = 34, 46, 12
local progressWidth = 170
local evidenceStyles = {
    turnIn = { "green", colors.success },
    active = { "gold", colors.gold },
    suggested = { "sky", colors.info },
    catalogued = { "sky", colors.info },
    offer = { "sky", colors.info },
}

-- The signs of the game: what is to take, what is under way and what is to hand in.
local signs = {
    offer = { "Interface\\GossipFrame\\AvailableQuestIcon" },
    active = { "Interface\\GossipFrame\\ActiveQuestIcon", true },
    turnIn = { "Interface\\GossipFrame\\ActiveQuestIcon" },
}

local function questCount(count)
    return count == 1 and L.experienceQuestOne or L.experienceQuestCount:format(count)
end

local function navigation()
    return addon.Navigation
end

local function inCombat(platform)
    return type(platform.inCombat) == "function" and platform:inCombat() == true
end

local function canOpenMap(platform)
    return navigation() ~= nil and navigation().canOpenMap(platform)
end

local function questState(row)
    if row.ready then
        return "turnIn"
    end
    return row.source and "offer" or "active"
end

View.ui = {
    canOpenMap = canOpenMap,
    evidenceStyles = evidenceStyles,
    inCombat = inCombat,
    navigation = navigation,
    number = number,
    questCount = questCount,
    questState = questState,
}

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
        mode = "quests",
        openUpgrade = openUpgrade,
    }, View)
    local function line(style, color)
        local text = Theme.text(pane, style, color)
        text:SetWordWrap(false)
        return text
    end

    -- The level: how far the next one is and what is ready to be collected.
    self.title = line("bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -4)
    self.title:SetText(L.experienceZones)
    self.level = line("body", colors.muted)
    self.level:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    local progress = CreateFrame("Frame", nil, pane)
    progress:SetSize(progressWidth, 20)
    progress:SetPoint("TOPRIGHT", 0, -6)
    progress:EnableMouse(true)
    Theme.hint(progress, function()
        return self.percent:GetText(), { self.exactXP }
    end)
    self.progress = progress
    self.bar = Theme.progress(progress, 8, colors.gold)
    self.bar:SetPoint("LEFT")
    self.bar:SetWidth(progressWidth)
    self.percent = line("body", colors.text)
    self.percent:SetPoint("RIGHT", progress, "LEFT", -12, 0)

    -- The cards: the next steps first, then up to three zones.
    local platform = core.platform
    self.cards = CreateFrame("Frame", nil, pane)
    self.steps = addon.PictureCard.new(self.cards, platform, function()
        self:setMode("quests")
    end)
    for index = 1, 3 do
        self.zones[index] = addon.PictureCard.new(self.cards, platform, function(card)
            self:chooseZone(card.zoneID)
        end)
    end
    -- With the joystick LT and RT go from one to the next.
    Theme.turning(self.cards, function()
        return { self.steps, unpack(self.zones) }
    end, function(card)
        return card.selected == true
    end, true)
    self.cards.far = true

    -- What the chosen card holds.
    self.heading = line("bar", colors.goldTitle)
    self.note = line("body", colors.muted)
    self.note:SetPoint("LEFT", self.heading, "RIGHT", 12, -1)
    local function button(kind, caption, action)
        local control = Theme.actionButton(pane, kind, caption, 150, action, sizes.button)
        local width = Theme.textWidth(control.label, 7)
        control:SetWidth(math.max(110, type(width) == "number" and math.ceil(width) + 32 or 150))
        return control
    end
    self.trackNext = button("primary", L.experienceTrackNext, function()
        self:trackNextStop()
    end)
    self.zoneMap = button("secondary", L.experienceZoneMap, function()
        if self.shownZone then
            navigation().openMap(self.core.platform, self.shownZone)
        end
    end)
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll.content = content
    self.scroll, self.content = scroll, content
    self.message = Theme.text(content, "body", colors.muted)
    self.message:SetPoint("TOPLEFT", 0, -10)
    self.message:SetPoint("RIGHT", -12, 0)
    self.message:SetWordWrap(true)

    pane:HookScript("OnSizeChanged", function()
        if self.fresh then
            self:refresh(true)
        end
    end)
    return self
end

function View:chooseZone(id)
    self.selected = id
    self.mode, self.exactRecommendation, self.questLink = "zones", nil, nil
    self.selectedQuest = nil
    self:refresh(true)
end

-- Places the cards, the heading under them, the list and the open quest.
function View:arrange()
    local pane = self.pane
    local width, height = pane:GetWidth() or 0, pane:GetHeight() or 0
    if type(width) ~= "number" or width < 2 then
        width = 760
    end
    self.level:SetWidth(0)
    Theme.setText(self.level, table.concat(self.levelParts, " · "))
    local free = width
        - Theme.textWidth(self.title, 9)
        - Theme.textWidth(self.percent, 7)
        - progressWidth
        - 48
    if Theme.textWidth(self.level, 7) > free then
        Theme.setText(self.level, self.levelParts[1] or "")
    end
    local cards = {}
    for _, card in ipairs({ self.steps, unpack(self.zones) }) do
        if card:IsShown() then
            cards[#cards + 1] = card
        end
    end
    local y = topHeight
    self.cards:SetShown(#cards > 0)
    self.cards:SetPoint("TOPLEFT", 0, -y)
    if #cards > 0 then
        local columns = math.max(3, #cards)
        local cardWidth = math.floor((width - (columns - 1) * cardGap) / columns)
        local cardHeight = type(height) == "number" and height > 0 and height < 520 and 100 or 136
        for index, card in ipairs(cards) do
            card:SetSize(cardWidth, cardHeight)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (index - 1) * (cardWidth + cardGap), 0)
            addon.PictureCard.set(card, card.content)
        end
        self.cards:SetSize(width, cardHeight)
        y = y + cardHeight + 10
    end
    local right = 0
    for _, control in ipairs({ self.trackNext, self.zoneMap }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", -right, -y - 4)
            right = right + (control:GetWidth() or 150) + 10
        end
    end
    self.heading:ClearAllPoints()
    self.heading:SetPoint("TOPLEFT", 0, -y - 9)
    self.note:SetWidth(0)
    self.note:SetWidth(math.max(1, width - right - Theme.textWidth(self.heading, 9) - 24))
    y = y + headHeight
    local open = self.selectedQuest ~= nil
    local half = math.floor((width - rowGap) / 2)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -y)
    if open then
        self.scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMLEFT", half - 14, 0)
    else
        self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    end
    self.questPanel:ClearAllPoints()
    self.questPanel:SetPoint("TOPLEFT", half + rowGap, -y)
    self.questPanel:SetPoint("BOTTOMRIGHT")
    self.questPanel:SetShown(open)
    self.columns = open and 1 or 2
    self.width = math.max(1, (open and half or width) - 18)
    self.content:SetWidth(self.width)
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.content, function(control)
        if control.quest then
            local same = self.selectedQuest and self.selectedQuest.id == control.quest.id
            self.exactRecommendation = nil
            self.selectedQuest = not same and control.quest or nil
            self:refresh(true, true)
        end
    end)
    row:SetHeight(rowHeight)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 6, 0)
    row.xp = Theme.text(row, "body", colors.successText)
    row.xp:SetPoint("TOPRIGHT", -8, -9)
    row.xp:SetJustifyH("RIGHT")
    row.state = Theme.text(row, "meta", colors.muted)
    row.state:SetPoint("BOTTOMRIGHT", -8, 9)
    row.state:SetJustifyH("RIGHT")
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 40, -9)
    row.name:SetPoint("RIGHT", row.xp, "LEFT", -8, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("BOTTOMLEFT", 40, 9)
    row.meta:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
    row.meta:SetWordWrap(false)
    self.rows[index] = row
    return row
end

-- A quest: its name and who gives it, then what it is worth and its state.
function View:fill(entries)
    local columns = self.columns
    local width = columns == 1 and self.width or math.floor((self.width - rowGap) / 2)
    for index, entry in ipairs(entries) do
        local row = self:row(index)
        local column = (index - 1) % columns
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", column * (width + rowGap), -math.floor((index - 1) / columns) * rowHeight)
        row:SetWidth(width)
        local style = evidenceStyles[entry.evidence] or evidenceStyles.catalogued
        local sign = signs[entry.evidence] or signs.offer
        row.icon:SetTexture(sign[1])
        if row.icon.SetDesaturated then
            row.icon:SetDesaturated(sign[2] == true)
        end
        Theme.setText(row.state, entry.state)
        row.state:SetTextColor(unpack(style[2]))
        Theme.setText(row.xp, entry.xp or "")
        Theme.fitText(row.name, entry.name, "body", width - 56 - Theme.textWidth(row.xp))
        Theme.fitText(row.meta, entry.meta or "", "meta", width - 56 - Theme.textWidth(row.state, 6))
        row.quest = entry.quest
        row:EnableMouse(entry.quest ~= nil)
        Theme.selectRow(row, entry.quest ~= nil and entry.quest == self.selectedQuest)
        row:Show()
    end
    for index = #entries + 1, #self.rows do
        self.rows[index]:Hide()
    end
    return math.ceil(#entries / columns) * rowHeight
end

--- The list as text, one quest per line ("name · state · XP · pickup").
function View:detailText()
    return self.text or ""
end

function View:refreshLevel()
    local platform = self.core.platform
    local api = platform.api
    local level = platform:read(api.UnitLevel, "player")
    local current = api.UnitXP and platform:read(api.UnitXP, "player")
    local maximum = api.UnitXPMax and platform:read(api.UnitXPMax, "player")
    local known = addon.isInteger(level, 1, 255)
    local ready = self.snapshot and self.snapshot.readyXP or 0
    local parts = {}
    if known then
        parts[1] = L.experienceLevel:format(level)
    end
    if ready > 0 then
        parts[#parts + 1] = L.experienceReady:format(number(ready))
    end
    self.levelParts = parts
    local measured = known
        and level < 60
        and type(current) == "number"
        and type(maximum) == "number"
        and maximum > 0
    self.progress:SetShown(measured)
    Theme.setText(
        self.percent,
        measured and L.experiencePercent:format(math.floor(current / maximum * 100), level + 1) or ""
    )
    if measured then
        self.exactXP = L.experienceBar:format(number(current), number(maximum))
        Theme.setProgress(self.bar, math.max(0, math.min(1, current / maximum)), progressWidth, colors.gold)
    end
end

function View:setMode(mode)
    if mode ~= "zones" then
        self.selected = nil
    end
    if mode == "zones" then
        self.questLink = nil
    end
    self.mode, self.exactRecommendation, self.selectedQuest = mode, nil, nil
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
        self.mode, self.selected, self.questLink, self.selectedQuest = "zones", target.id, nil, nil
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

-- The zones to suggest, and the one whose quests are listed: the player's
-- choice or the best. nil while the list is that of the next steps.
function View:chooseZones(snapshot, loading)
    local groups, firstZone = {}, nil
    if not (loading and not snapshot) then
        groups, firstZone = addon.RewardExperience.overview(self.projected)
    end
    -- Without a quest under way the page opens on the quests of the best zone.
    local steps = #(snapshot and snapshot.quests or {}) > 0
    self.zoneMode = self.mode == "zones"
        or self.mode == "quests" and not steps and #groups > 0 and not self.exactRecommendation

    local explicitSelection
    for _, zone in ipairs(groups) do
        if zone.id == self.selected then
            explicitSelection = zone
            break
        end
    end
    self.selected = explicitSelection and explicitSelection.id
    return groups, self.zoneMode and (explicitSelection or firstZone or groups[1]) or nil
end

-- The open quest: an exact link or the previous choice, else none.
function View:openedQuest(entries)
    local exact, selected = self.exactRecommendation, nil
    for _, entry in ipairs(entries) do
        local row = entry.quest
        if row then
            if exact and row.kind == exact.kind and row.id == exact.id then
                selected = row
            elseif not exact and self.selectedQuest and row.id == self.selectedQuest.id then
                selected = row
            end
        end
    end
    return selected
end

function View:refresh(force, keepScroll)
    local snapshot, loading = self.core.activities:snapshot()
    local fighting = inCombat(self.core.platform)
    if
        not force
        and self.snapshot == snapshot
        and self.loading == loading
        and self.drawnMode == self.mode
        and self.fighting == fighting
    then
        return
    end
    if self.snapshot ~= snapshot or not self.fresh then
        self.projected = addon.RewardExperience.withObservedAlliance(snapshot, self.core.platform)
    end
    self.fresh = true
    self.snapshot, self.loading, self.drawnMode = snapshot, loading, self.mode
    if not self.questPanel then
        self:makeQuestPanel()
    end
    local groups, selectedZone = self:chooseZones(snapshot, loading)
    self:refreshCards(groups, selectedZone, snapshot and snapshot.quests or {})
    self:refreshLevel()
    local shownZone = selectedZone or groups[1]
    self.shownZone = shownZone and shownZone.id
    self.zoneMap:SetShown(selectedZone ~= nil and canOpenMap(self.core.platform))

    local entries, lines, message
    if loading and not snapshot then
        entries, lines, message = {}, {}, L.activityReading
    elseif self.zoneMode then
        entries, lines, message = self:zoneList(groups, selectedZone)
    else
        entries, lines, message = self:questList(groups, snapshot)
    end
    Theme.setText(self.note, #entries > 0 and questCount(#entries) or "")
    self.firstQuest = entries[1] and entries[1].quest

    local selected = self:openedQuest(entries)
    self.selectedQuest = selected
    -- The buttons of the open quest wait for the end of a fight.
    self.fighting = fighting
    self.trackNext:SetShown(selected == nil and self:nextStop(snapshot) ~= nil)
    self:arrange()
    local height = self:fill(entries)
    self.message:SetShown(message ~= nil)
    Theme.setText(self.message, message or "")
    self.text = message or table.concat(lines, "\n")
    addon.Widgets.fitScroll(self.scroll, height + (message and 40 or 0))
    if force and not keepScroll then
        self.scroll:SetVerticalScroll(0)
    end
    self:refreshQuest(selected, force)
end
