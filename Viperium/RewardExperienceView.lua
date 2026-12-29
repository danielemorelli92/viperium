local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.RewardExperienceView = View

-- Missioni: how far the next level is, a picture card for the next steps and
-- for each suggested zone, then the quests of the chosen card on two columns.
-- A pressed quest opens on the right half, with its rewards and its actions.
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

local function number(value)
    local text = tostring(math.floor(value))
    local formatted
    repeat
        text, formatted = text:gsub("^(%d+)(%d%d%d)", "%1.%2")
    until formatted == 0
    return text
end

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
        tracked = {},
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
    progress:SetScript("OnEnter", function(owner)
        Theme.showTooltip(owner, self.percent:GetText(), { self.exactXP })
    end)
    progress:SetScript("OnLeave", Theme.hideTooltip)
    self.progress = progress
    self.bar = Theme.progress(progress, 8, colors.gold)
    self.bar:SetPoint("LEFT")
    self.bar:SetWidth(progressWidth)
    self.percent = line("body", colors.text)
    self.percent:SetPoint("RIGHT", progress, "LEFT", -12, 0)

    -- The cards: the next steps first, then up to three zones.
    local platform = core.platform
    self.steps = addon.PictureCard.new(pane, platform, function()
        self:setMode("quests")
    end)
    for index = 1, 3 do
        self.zones[index] = addon.PictureCard.new(pane, platform, function(card)
            self:chooseZone(card.zoneID)
        end)
    end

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
    if #cards > 0 then
        local columns = math.max(3, #cards)
        local cardWidth = math.floor((width - (columns - 1) * cardGap) / columns)
        local cardHeight = type(height) == "number" and height > 0 and height < 520 and 100 or 136
        for index, card in ipairs(cards) do
            card:SetSize(cardWidth, cardHeight)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (index - 1) * (cardWidth + cardGap), -y)
            addon.PictureCard.set(card, card.content)
        end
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
    row.icon = Theme.icon(row, "quest", 22, colors.gold)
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
        Theme.setText(row.name, entry.name)
        Theme.setText(row.meta, entry.meta or "")
        Theme.setText(row.state, entry.state)
        row.state:SetTextColor(unpack(style[2]))
        Theme.setText(row.xp, entry.xp or "")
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

function View:refreshLevel(groups)
    local platform = self.core.platform
    local api = platform.api
    local level = platform:read(api.UnitLevel, "player")
    local current = api.UnitXP and platform:read(api.UnitXP, "player")
    local maximum = api.UnitXPMax and platform:read(api.UnitXPMax, "player")
    local known = addon.isInteger(level, 1, 255)
    local ready = 0
    for _, zone in ipairs(groups or {}) do
        for _, row in ipairs(addon.RewardExperience.details(self.projected, zone.id) or {}) do
            if row.evidence == "turnIn" and type(row.xp) == "number" then
                ready = ready + row.xp
            end
        end
    end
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

-- The first quest of the zone on show, else the first of the next steps.
function View:nextStop(snapshot)
    local rows = snapshot and snapshot.quests
    if self.zoneMode then
        return self.firstQuest
    end
    return rows and rows[1] or nil
end

-- Tracks a quest: the journal quest goes to the objective tracker, an offer
-- opens the map on its zone (a waypoint only at verified coordinates).
function View:track(row)
    local nav = navigation()
    if not row or not nav then
        return {}
    end
    local name = addon.Widgets.display(row.name)
    if inCombat(self.core.platform) then
        addon.Widgets.printLine(L.experienceTrackCombat)
        return {}
    end
    -- An offer may have been taken since the list was read.
    local place, stage = nav.questPlace(self.core.platform, row.id, row)
    local done = nav.track(self.core, {
        quest = (stage or not row.source) and row.id or nil,
        map = place and place.map,
        x = place and place.x,
        y = place and place.y,
    })
    if done.watched or done.waypoint == "placed" then
        self.tracked[row.id] = true
    end
    local followed = done.watched or done.waypoint or done.map
    addon.Widgets.printLine((followed and L.experienceTrackDone or L.experienceTrackFailed):format(name))
    if stage and not place then
        nav.explainQuest(self.core.platform, row.id)
    end
    self:refresh(true)
    return done
end

-- "Tracciata" follows the client, so a quest untracked elsewhere can be
-- tracked again; an offer keeps the mark of its own waypoint.
function View:isTracked(row)
    local nav = navigation()
    if nav and not row.source then
        return nav.isTracked(self.core.platform, row.id)
    end
    return self.tracked[row.id] == true
end

function View:trackNextStop()
    local snapshot = self.core.activities:snapshot()
    local row = self:nextStop(snapshot)
    if not row then
        local zone = self.shownZone
        if zone then
            navigation().openMap(self.core.platform, zone)
        end
        return
    end
    if not self.zoneMode then
        self.mode, self.selected = "quests", nil
    end
    self.exactRecommendation, self.selectedQuest = nil, row
    local done = self:track(row)
    -- The map shows where to go, also when the quest was already tracked.
    if
        done.watched
        and not done.map
        and not navigation().openQuest(self.core.platform, row.id)
        and row.map
    then
        navigation().openMap(self.core.platform, row.map)
    end
end

-- What the quests of a zone amount to: "3 in corso · 5 da accettare".
local function zoneCounts(rows)
    local counts, parts = {}, {}
    for _, row in ipairs(rows or {}) do
        local key = (row.evidence == "suggested" or row.evidence == "catalogued") and "offer" or row.evidence
        counts[key] = (counts[key] or 0) + 1
    end
    for _, evidence in ipairs({ "active", "turnIn", "offer" }) do
        if counts[evidence] then
            local format = L.experienceZoneCount[evidence] or L.experienceZoneOffers
            parts[#parts + 1] = format:format(counts[evidence])
        end
    end
    return table.concat(parts, " · ")
end

-- The content of the cards; arrange() draws them once they have a size.
function View:refreshCards(groups, selected, quests)
    self.steps:SetShown(#quests > 0)
    local ready = 0
    for _, row in ipairs(quests) do
        ready = ready + (row.ready and 1 or 0)
    end
    self.steps.content = {
        title = L.experienceSteps,
        kind = questCount(#quests),
        info = ready > 0 and L.experienceZoneCount.turnIn:format(ready) or nil,
        subject = { file = addon.Art.picture("BannerProgression") },
        selected = not self.zoneMode and self.mode == "quests",
    }
    for index, card in ipairs(self.zones) do
        local zone = groups[index]
        card.zoneID = zone and zone.id
        card:SetShown(zone ~= nil)
        if zone then
            card.content = {
                kind = zone.low and L.experienceRange:format(zone.low, zone.high),
                title = addon.Widgets.display(zone.name),
                info = zoneCounts(addon.RewardExperience.details(self.projected, zone.id)),
                subject = { map = zone.id, icon = "quest" },
                selected = selected ~= nil and zone.id == selected.id,
            }
        end
    end
end

local function zoneEntries(self, rows, destination, zoneName)
    local entries, lines = {}, {}
    local snapshot = self.snapshot
    local byID = {}
    for _, quest in ipairs(snapshot and snapshot.quests or {}) do
        byID[quest.id] = quest
    end
    for _, row in ipairs(rows or {}) do
        local name = addon.Widgets.display(row.name)
        local evidence = row.evidence
        local state = (evidence == "suggested" or evidence == "catalogued") and L.experienceOffer
            or L.rewardQuestEvidence[evidence]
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
        -- The published quest when there is one, else a minimal quest row.
        local quest = row.id and byID[row.id]
        if not quest and row.id then
            local offer = evidence == "suggested" or evidence == "catalogued"
            -- Who gives it and where: "Portami qui" leads there.
            local giver = offer and addon.QuestPlaces and addon.QuestPlaces.start(row.id)
            quest = {
                id = row.id,
                name = row.name,
                kind = "quest",
                ready = evidence == "turnIn",
                source = offer and "zone" or nil,
                map = giver and giver.map or row.start or destination,
                npc = giver and giver.npc,
                area = not (giver and giver.map) and zoneName or nil,
                xp = row.xp,
            }
        end
        entries[#entries + 1] = {
            name = name,
            state = state,
            evidence = evidence,
            xp = row.xp and L.experienceXP:format(number(row.xp)),
            meta = #meta > 0 and table.concat(meta, " · ") or quest and quest.npc and addon.Widgets.display(
                addon.GameNames.npc(quest.npc)
            ) or destination and "" or L.rewardZoneNoMap,
            quest = quest,
        }
        lines[#lines + 1] = ("%s · %s%s%s%s"):format(
            name,
            L.rewardQuestEvidence[evidence] or state,
            row.elite and (" · " .. L.rewardQuestEliteOptional) or "",
            row.xp and (" · " .. L.activityXP:format(row.xp)) or "",
            pickup and (" · " .. L.rewardQuestPickupZone:format(addon.Widgets.display(pickup))) or ""
        )
    end
    return entries, lines
end

local function questState(row)
    if row.ready then
        return "turnIn"
    end
    return row.source and "offer" or "active"
end

local function questEntries(self, rows)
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
        elseif row.npc then
            meta[#meta + 1] = addon.Widgets.display(addon.GameNames.npc(row.npc))
        end
        if row.class and self.mode ~= "class" then
            meta[#meta + 1] = L.experienceModes.class
        end
        local benefit = row.reward and L.activityDetailGain:format(row.reward.delta)
            or row.xp and L.experienceXP:format(number(row.xp))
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
    return entries, lines
end

function View:refresh(force, keepScroll)
    local snapshot, loading = self.core.activities:snapshot()
    local open, fighting = self.selectedQuest, inCombat(self.core.platform)
    if
        not force
        and self.snapshot == snapshot
        and self.loading == loading
        and self.drawnMode == self.mode
        and self.fighting == fighting
        and self.wasTracked == (open and self:isTracked(open))
    then
        return
    end
    local model = addon.RewardExperience
    if self.snapshot ~= snapshot or not self.fresh then
        self.projected = model.withObservedAlliance(snapshot, self.core.platform)
    end
    self.fresh = true
    self.snapshot, self.loading, self.drawnMode = snapshot, loading, self.mode
    if not self.questPanel then
        self:makeQuestPanel()
    end
    local groups, firstZone = {}, nil
    if not (loading and not snapshot) then
        groups, firstZone = model.overview(self.projected)
    end
    -- Without a quest under way the page opens on the quests of the best zone.
    local steps = #(snapshot and snapshot.quests or {}) > 0
    local zoneMode = self.mode == "zones"
        or self.mode == "quests" and not steps and #groups > 0 and not self.exactRecommendation
    self.zoneMode = zoneMode

    local explicitSelection
    for _, zone in ipairs(groups) do
        if zone.id == self.selected then
            explicitSelection = zone
            break
        end
    end
    self.selected = explicitSelection and explicitSelection.id
    local selectedZone = zoneMode and (explicitSelection or firstZone or groups[1]) or nil
    self:refreshCards(groups, selectedZone, snapshot and snapshot.quests or {})
    self:refreshLevel(groups)
    local shownZone = selectedZone or groups[1]
    self.shownZone = shownZone and shownZone.id
    self.zoneMap:SetShown(selectedZone ~= nil and canOpenMap(self.core.platform))

    local entries, lines, message = {}, {}, nil
    if loading and not snapshot then
        message = L.activityReading
    elseif zoneMode then
        local unlocated = self.projected and self.projected.unlocatedQuests
        if unlocated then
            entries, lines = zoneEntries(self, unlocated)
        end
        if selectedZone then
            local name = addon.Widgets.display(selectedZone.name)
            local more, moreLines =
                zoneEntries(self, model.details(self.projected, selectedZone.id), selectedZone.id, name)
            for index, entry in ipairs(more) do
                entries[#entries + 1], lines[#lines + 1] = entry, moreLines[index]
            end
        end
        Theme.setText(
            self.heading,
            selectedZone and addon.Widgets.display(selectedZone.name) or L.experienceSteps
        )
        if #entries == 0 then
            message = selectedZone and L.rewardZoneNoQuests
                or #groups == 0 and L.rewardZoneUnavailable
                or L.rewardZoneChoose
        end
    else
        local rows = snapshot and snapshot[self.mode] or {}
        entries, lines = questEntries(self, rows)
        Theme.setText(self.heading, self.mode == "class" and L.experienceModes.class or L.experienceSteps)
        if #entries == 0 then
            -- Without quests to list, the zones above are the way in.
            message = #groups > 0 and L.rewardZoneChoose
                or snapshot and L.activityEmpty
                or L.activityUnavailable
        end
    end
    Theme.setText(self.note, #entries > 0 and questCount(#entries) or "")
    self.firstQuest = entries[1] and entries[1].quest

    -- The open quest: an exact link or the previous choice, else none.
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
    self.selectedQuest = selected
    -- The buttons of the open quest wait for the end of a fight and follow the
    -- tracker of the client: drawn again when one of the two changes.
    self.fighting, self.wasTracked = fighting, selected and self:isTracked(selected)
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

-- The quest column: state, place and source facts, the rewards and the
-- actions (Traccia, journal or map, help from the guild, comparison).
function View:makeQuestPanel()
    local sizes = Theme.sizes
    local panel = Theme.panel(self.pane, "")
    self.close = Theme.link(panel.header, L.experienceClose, function()
        self.selectedQuest, self.exactRecommendation = nil, nil
        self:refresh(true, true)
    end)
    self.close:SetPoint("RIGHT")
    panel.title:SetPoint("RIGHT", self.close, "LEFT", -10, 0)
    panel.title:SetWordWrap(false)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 8)
    scroll:SetPoint("BOTTOMRIGHT", -24, 2 * sizes.compactButton + 8 + 2 * sizes.panelPadding)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.facts = {}
    for index, key in ipairs({ "state", "zone", "npc" }) do
        local fact = CreateFrame("Frame", nil, content)
        fact:SetHeight(24)
        fact.label = Theme.text(fact, "meta", colors.muted)
        fact.label:SetPoint("LEFT", sizes.panelPadding - 1, 0)
        fact.label:SetText(L.experienceFacts[key])
        fact.value = Theme.text(fact, "meta", colors.text)
        fact.value:SetPoint("RIGHT", -4, 0)
        fact.value:SetJustifyH("RIGHT")
        fact.value:SetPoint("LEFT", fact.label, "RIGHT", 8, 0)
        fact.value:SetWordWrap(false)
        if key == "state" then
            fact.chip = Theme.chip(fact, "grey", "")
            fact.chip:SetPoint("RIGHT", -4, 0)
        end
        fact.index, fact.key = index, key
        self.facts[key] = fact
    end
    self.factsRule = Theme.rectangle(content, colors.divider, "ARTWORK")
    self.factsRule:SetHeight(1)
    local host = CreateFrame("Frame", nil, content)
    host:SetSize(1, 1)
    self.detailsHost = host
    self:ensureDetails()
    scroll:HookScript("OnSizeChanged", function(_, width)
        self:arrangeQuest(width)
    end)
    local function button(kind, caption, action)
        return Theme.actionButton(panel, kind, caption, 110, action, sizes.compactButton)
    end
    self.trackQuest = button("primary", L.experienceTrack, function()
        self:track(self.selectedQuest)
    end)
    self.journal = button("secondary", L.activityOpenQuest, function()
        self:openQuest()
    end)
    self.help = button("secondary", L.experienceGuildHelp, function()
        local row = self.selectedQuest
        if row and self.openHelp then
            self.openHelp(row)
        end
    end)
    self.compare = button("secondary", L.experienceCompare, function()
        local row = self.selectedQuest
        local item = addon.Activities and addon.Activities.recommendedItem(row)
        if item and self.openUpgrade and addon.pageAvailable("upgrades") then
            self.openUpgrade(row, item)
        end
    end)
    self.questPanel, self.questScroll, self.questContent = panel, scroll, content
end

-- The reward renderer, once it is loaded (light test hosts add it late).
function View:ensureDetails()
    if not self.details and addon.ActivityDetails and self.detailsHost then
        local core = self.core
        self.details = addon.ActivityDetails.new(self.detailsHost, core.platform, function()
            return core.upgrades
        end)
    end
    return self.details
end

-- Two rows of half-width buttons at the bottom of the quest column; a row
-- with one visible button gives it the whole width.
function View:arrangeButtons()
    local sizes, panel = Theme.sizes, self.questPanel
    local rows = { { self.trackQuest, self.journal }, { self.help, self.compare } }
    local y = sizes.panelPadding
    for index = #rows, 1, -1 do
        local visible = {}
        for _, control in ipairs(rows[index]) do
            if control:IsShown() then
                visible[#visible + 1] = control
            end
        end
        for position, control in ipairs(visible) do
            control:ClearAllPoints()
            if #visible == 1 then
                control:SetPoint("BOTTOMLEFT", sizes.panelPadding, y)
                control:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, y)
            elseif position == 1 then
                control:SetPoint("BOTTOMLEFT", sizes.panelPadding, y)
                control:SetPoint("RIGHT", panel, "BOTTOM", -4, 0)
            else
                control:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, y)
                control:SetPoint("LEFT", panel, "BOTTOM", 4, 0)
            end
        end
        if #visible > 0 then
            y = y + sizes.compactButton + 8
        end
    end
end

function View:arrangeQuest(width)
    width = width or self.questScroll:GetWidth()
    if type(width) ~= "number" or width < 2 then
        return
    end
    self.questContent:SetWidth(width)
    local y = 0
    for _, key in ipairs({ "state", "zone", "npc" }) do
        local fact = self.facts[key]
        if fact:IsShown() then
            fact:ClearAllPoints()
            fact:SetPoint("TOPLEFT", 0, -y)
            fact:SetPoint("TOPRIGHT", 0, -y)
            y = y + 26
        end
    end
    self.factsRule:ClearAllPoints()
    self.factsRule:SetPoint("TOPLEFT", Theme.sizes.panelPadding - 1, -(y + 4))
    self.factsRule:SetPoint("TOPRIGHT", -4, -(y + 4))
    y = y + 12
    self.detailsHost:ClearAllPoints()
    self.detailsHost:SetPoint("TOPLEFT", 0, -y)
    if self.details then
        self.details:arrange(width)
    end
    self.questContent:SetHeight(math.max(1, y + (self.detailsHost:GetHeight() or 0)))
end

function View:refreshQuest(selected, force)
    local panel, platform = self.questPanel, self.core.platform
    Theme.setText(panel.title, selected and addon.Widgets.display(selected.name) or "")
    self.questScroll:SetShown(selected ~= nil)
    local journal = selected and not selected.source and self:inJournal(selected)
    local map = selected and selected.map and canOpenMap(platform)
    local fighting = inCombat(platform)
    self.trackQuest:SetShown(selected ~= nil and (journal or map) and true or false)
    local tracked = selected and self:isTracked(selected)
    Theme.setText(self.trackQuest, tracked and L.experienceTracked or L.experienceTrack)
    self.trackQuest:SetEnabled(not fighting and not tracked)
    self.journal:SetShown(not not (journal or map))
    self.journal:SetEnabled(not fighting)
    Theme.setText(self.journal, journal and L.activityOpenQuest or L.activityOpenMap)
    self.help:SetShown(journal and self.openHelp ~= nil and addon.pageAvailable("groups") or false)
    self.compare:SetShown(
        addon.pageAvailable("upgrades")
            and addon.Activities ~= nil
            and addon.Activities.recommendedItem(selected) ~= nil
    )
    self:arrangeButtons()
    if not selected then
        return
    end
    local state = questState(selected)
    local facts = self.facts
    Theme.setChip(
        facts.state.chip,
        (evidenceStyles[state] or evidenceStyles.offer)[1],
        state == "offer" and L.experienceOffer or L.rewardQuestEvidence[state]
    )
    facts.state.value:SetText("")
    local area = selected.area and addon.Widgets.display(selected.area)
        or selected.map and addon.NameCatalog.zoneName(platform, selected.map)
    facts.zone:SetShown(area ~= nil)
    Theme.setText(facts.zone.value, area and addon.Widgets.display(area) or "")
    facts.npc:SetShown(selected.npc ~= nil)
    Theme.setText(
        facts.npc.value,
        selected.npc and addon.Widgets.display(addon.GameNames.npc(selected.npc)) or ""
    )
    if self:ensureDetails() then
        self.details:set(selected)
        -- The facts above already say where the quest is and its state.
        local sections = {}
        for _, section in ipairs(self.details.sections or {}) do
            if section.caption ~= L.activityDetailNext then
                sections[#sections + 1] = section
            end
        end
        if self.details.sections then
            self.details.sections = sections
        end
    end
    self:arrangeQuest()
    if force then
        self.questScroll:SetVerticalScroll(0)
    end
end

-- Opens the quest in the journal when it is there, otherwise the map.
function View:openQuest()
    local platform, row = self.core.platform, self.selectedQuest
    if not row or inCombat(platform) then
        return
    end
    if self:inJournal(row) then
        navigation().openQuest(platform, row.id)
    elseif row.map then
        navigation().openMap(platform, row.map)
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
        self:arrangeQuest()
    end
end
