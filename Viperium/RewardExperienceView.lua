local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.RewardExperienceView = View

-- Esperienza (board Esperienza.png): the level banner with "Traccia la
-- prossima tappa", then three columns: the next steps, the chosen quest and
-- the suggested zones. Narrow windows keep two columns: the list and, on its
-- right, the quest (or the zones while a zone's quests are listed).
local rowHeight = 46
local detailWidth = 250
local threeColumns = 760
local xpColor = Theme.hex("#C9A8F0")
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

    -- Level banner: level, experience bar, ready turn-ins and the next stop.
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
    self.trackNext = Theme.actionButton(hero, "primary", L.experienceTrackNext, 196, function()
        self:trackNextStop()
    end, sizes.button)
    local width = Theme.textWidth(self.trackNext.label, 7)
    self.trackNext:SetWidth(math.max(170, type(width) == "number" and math.ceil(width) + 32 or 196))
    local bar = CreateFrame("Frame", nil, hero)
    bar:SetHeight(12)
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
    self.top = 66 + sizes.gap

    -- Next steps on the left.
    local list = Theme.panel(pane, L.experienceSteps)
    self.list = list
    list.title:SetPoint("RIGHT", list.count, "LEFT", -8, 0)
    list.title:SetWordWrap(false)
    -- "‹ Tutte" leads back from a zone's quests to the next steps.
    self.allSteps = Theme.link(list.header, L.experienceAllSteps, function()
        if self.zoneQuest and not self.threeColumns then
            self.zoneQuest = nil
            self:refresh(true)
        else
            self:setMode("quests")
        end
    end)
    self.allSteps:SetPoint("RIGHT", -sizes.panelPadding, 0)
    self.allSteps:Hide()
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

    -- Suggested zones on the right, "Mostra sulla mappa" under them.
    local zones = Theme.panel(pane, L.experienceZones)
    zones:SetWidth(detailWidth)
    self.zonePanel = zones
    for i = 1, 3 do
        local zone = Theme.button(zones, "", 182, 56, function(button)
            self.selected = button.zoneID
            self.mode, self.exactRecommendation, self.questLink = "zones", nil, nil
            self.zoneQuest = nil
            self:refresh(true)
        end)
        zone:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 1 - (i - 1) * 57)
        zone:SetPoint("TOPRIGHT", -1, -sizes.panelHeader - 1 - (i - 1) * 57)
        -- The button text stays for accessibility and tests; rows draw their own lines.
        local label = zone.label
        if type(label) == "table" then
            label:SetAlpha(0)
        end
        zone.rule = Theme.line(zone, "BOTTOM", colors.divider)
        zone.name = Theme.text(zone, "body", colors.text)
        zone.name:SetPoint("TOPLEFT", 12, -11)
        zone.name:SetPoint("RIGHT", -84, 0)
        zone.name:SetWordWrap(false)
        zone.range = Theme.text(zone, "meta", colors.muted)
        zone.range:SetPoint("TOPRIGHT", -12, -12)
        zone.meta = Theme.text(zone, "meta", colors.mint)
        zone.meta:SetPoint("TOPLEFT", 12, -31)
        zone.meta:SetPoint("RIGHT", -12, 0)
        zone.meta:SetWordWrap(false)
        self.zones[i] = zone
    end
    self.zoneMap = Theme.actionButton(zones, "secondary", L.experienceZoneMap, 150, function()
        if self.shownZone then
            navigation().openMap(self.core.platform, self.shownZone)
        end
    end, sizes.compactButton)
    local mapWidth = Theme.textWidth(self.zoneMap.label, 7)
    self.zoneMap:SetWidth(math.max(140, type(mapWidth) == "number" and math.ceil(mapWidth) + 32 or 150))
    self.zoneMap:Hide()

    pane:HookScript("OnSizeChanged", function(_, paneWidth)
        self:arrange(paneWidth)
    end)
    self:arrange(nil)
    return self
end

-- Three columns from 760 points, two below: the right column then shows
-- the quest, or the zones while a zone's quests are listed.
function View:arrange(width, quiet)
    local sizes = Theme.sizes
    local three = type(width) == "number" and width >= threeColumns
    self.threeColumns = three
    -- A narrow banner puts the bar under the level, across the whole width.
    local narrow = type(width) == "number" and width > 0 and width < 640
    local heroHeight = narrow and 88 or 66
    self.hero:SetHeight(heroHeight)
    self.top = heroHeight + sizes.gap
    self.bar:ClearAllPoints()
    if narrow then
        self.bar:SetPoint("BOTTOMLEFT", 16, 12)
        self.bar:SetPoint("BOTTOMRIGHT", -16, 12)
        self.trackNext:SetPoint("RIGHT", self.hero, "TOPRIGHT", -16, -32)
    else
        self.bar:SetPoint("BOTTOMLEFT", 190, 16)
        self.bar:SetPoint("RIGHT", self.trackNext, "LEFT", -20, 0)
        self.trackNext:SetPoint("RIGHT", self.hero, "RIGHT", -16, 0)
    end
    self.narrow = narrow
    local list, zones, quest = self.list, self.zonePanel, self.questPanel
    list:ClearAllPoints()
    zones:ClearAllPoints()
    zones:SetPoint("TOPRIGHT", self.hero, "BOTTOMRIGHT", 0, -sizes.gap)
    zones:SetPoint("BOTTOMRIGHT")
    list:SetPoint("TOPLEFT", self.hero, "BOTTOMLEFT", 0, -sizes.gap)
    if three then
        local zoneWidth = math.floor(width * 0.33)
        local listWidth = math.floor(width * 0.32)
        zones:SetWidth(zoneWidth)
        list:SetPoint("BOTTOMLEFT")
        list:SetWidth(listWidth)
        if quest then
            quest:ClearAllPoints()
            quest:SetPoint("TOPLEFT", list, "TOPRIGHT", sizes.gap, 0)
            quest:SetPoint("BOTTOMRIGHT", zones, "BOTTOMLEFT", -sizes.gap, 0)
        end
    else
        local right = type(width) == "number"
                and width > 0
                and math.max(detailWidth, math.min(340, math.floor(width * 0.36)))
            or detailWidth
        zones:SetWidth(right)
        list:SetPoint("BOTTOMRIGHT", zones, "BOTTOMLEFT", -sizes.gap, 0)
        if quest then
            quest:ClearAllPoints()
            quest:SetAllPoints(zones)
        end
    end
    if self.fresh and not quiet then
        self:refresh(true)
    end
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.content, function(control)
        if control.quest then
            self.exactRecommendation, self.selectedQuest = nil, control.quest
            self.zoneQuest = self.zoneMode
            self:refresh(true)
        end
    end)
    row:SetHeight(rowHeight)
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetSize(4, 30)
    row.bar:SetPoint("LEFT", 10, 0)
    row.chip = Theme.chip(row, "grey", "")
    row.chip:SetPoint("TOPRIGHT", -12, -6)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 24, -7)
    row.name:SetPoint("RIGHT", row.chip, "LEFT", -6, 0)
    row.name:SetWordWrap(false)
    row.xp = Theme.text(row, "meta", xpColor)
    row.xp:SetPoint("TOPRIGHT", -12, -28)
    row.xp:SetJustifyH("RIGHT")
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 24, -26)
    row.meta:SetPoint("RIGHT", row.xp, "LEFT", -6, 0)
    row.meta:SetWordWrap(false)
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
        -- A narrow list gives the whole first line to the name.
        local narrow = self.width < 220
        local meta = entry.meta or ""
        if narrow then
            meta = entry.state .. (meta ~= "" and " · " .. meta or "")
        end
        Theme.setText(row.meta, meta)
        Theme.setChip(row.chip, style[1], entry.state)
        row.chip:SetShown(not narrow)
        row.name:SetPoint(
            "RIGHT",
            narrow and row or row.chip,
            narrow and "RIGHT" or "LEFT",
            narrow and -8 or -6,
            0
        )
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
    self.xp:SetShown(measured and not self.narrow)
    Theme.setText(self.ready, ready > 0 and not self.narrow and L.experienceReady:format(number(ready)) or "")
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
    if mode ~= "zones" then
        self.selected = nil
    end
    if mode == "zones" then
        self.questLink = nil
    end
    self.mode, self.exactRecommendation, self.zoneQuest = mode, nil, nil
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
        self.mode, self.selected, self.questLink, self.zoneQuest = "zones", target.id, nil, nil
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

-- The first step of the path: the quest at the top of the next steps, else
-- the chosen one of the zone on show.
function View:nextStop(snapshot)
    local rows = snapshot and snapshot.quests
    return rows and rows[1] or self.zoneMode and self.selectedQuest or nil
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
    if snapshot.quests and row == snapshot.quests[1] then
        self.mode, self.exactRecommendation, self.selected, self.selectedQuest = "quests", nil, nil, row
    end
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

-- The zone rows and the map button under them; in a low window the rows
-- shrink, so that the button stays inside the panel.
function View:layoutZones(count)
    local sizes = Theme.sizes
    local top = sizes.panelHeader + 1
    local room = (self.zonePanel:GetHeight() or 0) - top - sizes.compactButton - 16
    local step = 57
    if count > 0 and room > 0 then
        step = math.max(38, math.min(57, math.floor(room / count)))
    end
    local slack = 57 - step
    for i, zone in ipairs(self.zones) do
        zone:SetHeight(step - 1)
        zone:SetPoint("TOPLEFT", 1, -top - (i - 1) * step)
        zone:SetPoint("TOPRIGHT", -1, -top - (i - 1) * step)
        zone.name:SetPoint("TOPLEFT", 12, -11 + math.floor(slack * 0.4))
        zone.range:SetPoint("TOPRIGHT", -12, -12 + math.floor(slack * 0.4))
        zone.meta:SetPoint("TOPLEFT", 12, -31 + math.floor(slack * 0.55))
    end
    self.zoneMap:ClearAllPoints()
    self.zoneMap:SetPoint("TOPLEFT", sizes.panelPadding, -top - count * step - (step < 57 and 7 or 12))
end

-- Zone rows: name, suggested range and one meta line with the counts.
function View:refreshZones(groups, selected)
    local model = addon.RewardExperience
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
                local key = (row.evidence == "suggested" or row.evidence == "catalogued") and "offer"
                    or row.evidence
                counts[key] = (counts[key] or 0) + 1
            end
            local parts = {}
            for _, evidence in ipairs({ "active", "turnIn", "offer" }) do
                if counts[evidence] then
                    local format = L.experienceZoneCount[evidence] or L.experienceZoneOffers
                    parts[#parts + 1] = format:format(counts[evidence])
                end
            end
            Theme.setText(button.meta, table.concat(parts, " · "))
            local chosen = selected ~= nil and zone.id == selected.id
            if button.fill then
                button.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
            end
            button.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
            button:SetEnabled(not chosen)
        end
    end
    self:layoutZones(math.min(#groups, #self.zones))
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
    if self.snapshot ~= snapshot or not self.fresh then
        self.projected = model.withObservedAlliance(snapshot, self.core.platform)
    end
    self.fresh = true
    self.snapshot, self.loading, self.width, self.drawnMode = snapshot, loading, width, self.mode
    self.content:SetWidth(width)
    if not self.questPanel then
        self:makeQuestPanel()
        self:arrange(self.pane:GetWidth(), true)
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
    self.zoneQuest = zoneMode and self.zoneQuest
    -- Two columns: the right one shows the zones while a zone is listed, and
    -- the quest once one is pressed.
    local zonesOnly = zoneMode and not self.zoneQuest
    self.zonePanel:SetShown(self.threeColumns or zonesOnly)
    self.questPanel:SetShown(self.threeColumns or not zonesOnly)
    local backToZones = not self.threeColumns and self.zoneQuest
    Theme.setLink(self.allSteps, backToZones and L.experienceAllZones or L.experienceAllSteps)
    self.allSteps:SetShown(backToZones or steps and self.mode ~= "quests" or false)
    self.list.count:SetShown(not zoneMode and self.mode == "quests")

    local explicitSelection
    for _, zone in ipairs(groups) do
        if zone.id == self.selected then
            explicitSelection = zone
            break
        end
    end
    self.selected = explicitSelection and explicitSelection.id
    local selectedZone = zoneMode and (explicitSelection or firstZone or groups[1]) or nil
    self:refreshZones(groups, selectedZone)
    self:refreshHero(groups)
    local shownZone = selectedZone or groups[1]
    self.shownZone = shownZone and shownZone.id
    self.zoneMap:SetShown(shownZone ~= nil and canOpenMap(self.core.platform))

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
            self.list.title,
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
        Theme.setText(self.list.title, self.mode == "class" and L.experienceModes.class or L.experienceSteps)
        if #entries == 0 then
            -- Without quests to list, the zones on the right are the way in.
            message = #groups > 0 and L.rewardZoneChoose
                or snapshot and L.activityEmpty
                or L.activityUnavailable
        end
    end
    Theme.setText(self.list.count, #entries > 0 and L.experienceQuestCount:format(#entries) or "")

    -- The selected quest: an exact link, the previous choice, else the first.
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
    if not exact and not selected then
        for _, entry in ipairs(entries) do
            if entry.quest then
                selected = entry.quest
                break
            end
        end
    end
    self.selectedQuest = selected
    self.trackNext:SetShown(self:nextStop(snapshot) ~= nil or self.shownZone ~= nil)
    local height = self:fill(entries)
    self.message:SetShown(message ~= nil)
    Theme.setText(self.message, message or "")
    self.text = message or table.concat(lines, "\n")
    self.content:SetHeight(math.max(1, height + (message and 40 or 0)))
    if force then
        self.scroll:SetVerticalScroll(0)
    end
    self:refreshQuest(selected, force)
end

-- The quest column: state, place and source facts, the rewards and the
-- actions (Traccia, journal or map, help from the guild, comparison).
function View:makeQuestPanel()
    local sizes = Theme.sizes
    local panel = Theme.panel(self.pane, "")
    panel.title:SetPoint("RIGHT", -sizes.panelPadding, 0)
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
    Theme.setText(panel.title, selected and addon.Widgets.display(selected.name) or L.experienceQuestNone)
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
