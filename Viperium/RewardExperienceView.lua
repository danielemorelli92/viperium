local _, addon = ...
local L, Theme = addon.L, addon.Theme
local View = {}
View.__index = View
addon.RewardExperienceView = View

function View.new(core, frame, heading, back)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -44, 18)
    local self = setmetatable({ core = core, pane = pane, zones = {} }, View)
    local previous = Theme.button(pane, L.overview, 110, 26, back, true)
    previous:SetPoint("TOPLEFT", 0, 0)
    for i = 1, 3 do
        local zone = Theme.button(pane, "", 182, 26, function(button)
            self.selected = button.zoneID
            self:refresh(true)
        end)
        zone:SetPoint("TOPLEFT", 0, -34 - (i - 1) * 29)
        self.zones[i] = zone
    end
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -126)
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    local body = Theme.label(content, "GameFontHighlight", Theme.colors.text)
    body:SetPoint("TOPLEFT", 0, 0)
    body:SetPoint("TOPRIGHT", 0, 0)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    self.body, self.scroll, self.content = body, scroll, content
    return self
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
    if loading then
        for _, button in ipairs(self.zones) do
            button:SetShown(false)
        end
        self.content:SetWidth(width)
        Theme.setText(self.body, L.activityReading)
        self.content:SetHeight(math.max(1, self.body:GetStringHeight() or 1))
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
            button:SetWidth(math.max(182, width))
            button:SetEnabled(zone ~= selected)
        end
    end
    local lines = {}
    local function appendRows(rows, destination)
        for _, row in ipairs(rows or {}) do
            local name = addon.Widgets.display(row.name)
            local state = L.rewardQuestEvidence[row.evidence]
            if row.elite then
                state = state .. " · " .. L.rewardQuestEliteOptional
            end
            local pickup
            if destination and row.start and row.start ~= destination then
                pickup = addon.NameCatalog.zoneName(self.core.platform, row.start)
            end
            lines[#lines + 1] = ("%s · %s%s%s"):format(
                name,
                state,
                row.xp and (" · " .. L.activityXP:format(row.xp)) or "",
                pickup and (" · " .. L.rewardQuestPickupZone:format(addon.Widgets.display(pickup))) or ""
            )
        end
    end
    local unlocated = self.projected and self.projected.unlocatedQuests
    if unlocated then
        lines[#lines + 1] = L.rewardZoneNoMap
        appendRows(unlocated)
    end
    if selected then
        if #lines > 0 then
            lines[#lines + 1] = ""
        end
        appendRows(model.details(self.projected, selected.id), selected.id)
    end
    if #lines == 0 then
        lines[1] = selected and L.rewardZoneNoQuests
            or #groups == 0 and L.rewardZoneUnavailable
            or L.rewardZoneChoose
    end
    self.content:SetWidth(width)
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.content:SetHeight(math.max(1, self.body:GetStringHeight() or 1))
    if force then
        self.scroll:SetVerticalScroll(0)
    end
end
