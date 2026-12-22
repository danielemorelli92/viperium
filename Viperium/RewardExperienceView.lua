local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.RewardExperienceView = View

local rowHeight = 46
local xpColor = Theme.hex("#C9A8F0")
local evidenceStyles = {
    turnIn = { "green", colors.success },
    active = { "gold", colors.gold },
    suggested = { "sky", colors.info },
    catalogued = { "grey", Theme.chipStyles.grey[2] },
}

local function number(value)
    local text = tostring(math.floor(value))
    local formatted
    repeat
        text, formatted = text:gsub("^(%d+)(%d%d%d)", "%1.%2")
    until formatted == 0
    return text
end

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({ core = core, pane = pane, zones = {}, rows = {} }, View)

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

    -- Suggested zones on the right.
    local zones = Theme.panel(pane, L.experienceZones)
    zones:SetPoint("TOPRIGHT", hero, "BOTTOMRIGHT", 0, -sizes.gap)
    zones:SetPoint("BOTTOMRIGHT")
    zones:SetWidth(250)
    self.zonePanel = zones
    for i = 1, 3 do
        local zone = Theme.button(zones, "", 182, 52, function(button)
            self.selected = button.zoneID
            self:refresh(true)
        end)
        zone:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 1 - (i - 1) * 52)
        zone:SetPoint("TOPRIGHT", -1, -sizes.panelHeader - 1 - (i - 1) * 52)
        -- The button text stays for accessibility and tests; rows draw their own lines.
        local label = zone:GetFontString()
        if label then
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
    list:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 0, -sizes.gap)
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
    row = Theme.tableRow(self.content)
    row:SetHeight(rowHeight)
    row:EnableMouse(false)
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
    Theme.setText(self.level, known and L.experienceLevel:format(level, level + 1) or "")
    local ready = 0
    for _, zone in ipairs(groups or {}) do
        for _, row in ipairs(addon.RewardExperience.details(self.projected, zone.id) or {}) do
            if row.evidence == "turnIn" and type(row.xp) == "number" then
                ready = ready + row.xp
            end
        end
    end
    local measured = type(current) == "number" and type(maximum) == "number" and maximum > 0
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

function View:refresh(force)
    local snapshot, loading = self.core.activities:snapshot()
    local width = math.max(1, (self.scroll:GetWidth() or 0) - 4)
    if not force and self.snapshot == snapshot and self.loading == loading and self.width == width then
        return
    end
    local model = addon.RewardExperience
    if self.snapshot ~= snapshot then
        self.projected = model.withObservedAlliance(snapshot, self.core.platform)
    end
    self.snapshot, self.loading, self.width = snapshot, loading, width
    self.content:SetWidth(width)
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
