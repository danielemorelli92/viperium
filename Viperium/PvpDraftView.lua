local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog = addon.SignalModel, addon.NameCatalog
local Draft = {}
Draft.__index = Draft
addon.PvpDraftView = Draft

local colors = Theme.colors

local function label(parent, caption, x, y, color, style)
    local text = Theme.text(parent, style or "body", color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetText(caption)
    return text
end

local function panel(parent, title, atlas)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    local header = CreateFrame("Frame", nil, pane)
    Widgets.span(header, pane, 0, 0, 0)
    header:SetHeight(38)
    Theme.rectangle(header, colors.panelHeader):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetAtlas(atlas, false)
    icon:SetSize(26, 26)
    icon:SetPoint("LEFT", 9, 0)
    label(header, title, 44, -11, colors.goldTitle, "panel")
    local badge = Theme.text(header, "meta", colors.text)
    badge:SetPoint("RIGHT", -11, 0)
    return pane, badge
end

local function action(parent, caption, width, x, y, onClick)
    local control = Theme.actionButton(parent, "secondary", caption, width, onClick, 28)
    control:SetPoint("BOTTOMLEFT", x, y)
    return control
end

function Draft.new(view, form)
    local pane = CreateFrame("Frame", nil, form)
    pane:SetPoint("TOPLEFT", 0, -48)
    pane:SetPoint("BOTTOMRIGHT", 0, 79)
    local self = setmetatable({ pane = pane, view = view, rows = {} }, Draft)
    self:buildBattlegrounds()
    self:buildWorld()
    return self
end

local function bracketLabel(low, high)
    return low == high and L.signalLevelValue:format(low) or L.signalLevelRange:format(low, high)
end

function Draft:buildBattlegrounds()
    local pane, badge = panel(self.pane, L.signalKinds.battleground, "groupfinder-button-battlegrounds")
    self.battlegrounds, self.bracket = pane, badge
    for index, activity in ipairs(Model.battlegrounds) do
        local row = Theme.surface(pane, function(control)
            if control.available then
                self.input.activity = activity
                self.view.message = nil
                self.view:refresh()
            end
        end)
        Widgets.span(row, pane, 0, -44 - (index - 1) * 27, 0)
        row:SetHeight(25)
        row.lip:Hide()
        row.edge:SetColorTexture(unpack(colors.divider))
        row.label = label(row, L.signalPvpActivities[activity], 11, -6)
        row.label:SetPoint("TOPRIGHT", -170, -6)
        row.label:SetWordWrap(false)
        row.range = Theme.text(row, "meta", colors.muted)
        row.range:SetPoint("RIGHT", -10, 0)
        local mark = Theme.rectangle(row, colors.gold, "ARTWORK")
        mark:SetPoint("TOPLEFT", 0, -2)
        mark:SetPoint("BOTTOMLEFT", 0, 2)
        mark:SetWidth(3)
        row.mark = mark
        self.rows[index] = row
    end
    self.alterac = label(pane, L.signalExtraAlterac, 11, -184, colors.muted, "meta")
end

function Draft:buildWorld()
    local pane, badge = panel(self.pane, L.signalKinds.world, "groupfinder-button-questing")
    self.world = pane
    badge:SetText(L.signalPvpWorld)
    local area = CreateFrame("Frame", nil, pane)
    Widgets.span(area, pane, 0, -46, 0)
    area:SetHeight(98)
    Theme.rectangle(area, colors.surface):SetAllPoints()
    Theme.outline(area, colors.panelEdge)
    label(area, L.signalWorldZone:upper(), 11, -10, colors.muted, "label")
    self.zone = label(area, "", 11, -26, colors.goldBright, "panel")
    self.zone:SetPoint("TOPRIGHT", -12, -26)
    self.zone:SetWordWrap(false)
    action(area, L.signalZoneOptional, 130, 11, 10, function()
        self.view:pickZone()
    end)
    action(area, L.signalUseCurrentZone, 150, 149, 10, function()
        local platform = self.view.core.platform
        local map = platform.api.C_Map
        local id = map and platform:read(map.GetBestMapForUnit, "player")
        local name = Catalog.zoneName(platform, id)
        if addon.Profile.id(id) and name then
            self.input.zone, self.input.zoneName = id, name
            self.view.message = nil
        else
            self.view.message = "pickerZonesUnavailable"
        end
        self.view:refresh()
    end)
    self.clear = Theme.actionButton(area, "secondary", L.signalClearZone, 116, function()
        self.input.zone, self.input.zoneName = nil, nil
        self.view.message = nil
        self.view:refresh()
    end, 28)
    self.clear:SetPoint("BOTTOMRIGHT", -10, 10)
end

function Draft:refreshBattlegrounds()
    local level, selected = self.view.service:level(), self.input.activity
    if self.level == level and self.selected == selected and self.drewBattlegrounds then
        return
    end
    self.level, self.selected, self.drewBattlegrounds = level, selected, true
    local low, high = Model.bracket(Model.pvp.battleground, level)
    Theme.setText(
        self.bracket,
        low and (low == high and bracketLabel(low, high) or L.signalBracketDetail:format(low, high))
            or (Model.level(level) and L.signalLevelValue:format(level) or L.signalPvpLevelUnknown)
    )
    for index, activity in ipairs(Model.battlegrounds) do
        local row = self.rows[index]
        local first, last = Model.bracket(activity, level)
        local active = selected == activity and first ~= nil
        row.available = first ~= nil
        row:SetEnabled(row.available)
        row.fill:SetColorTexture(unpack(active and colors.selected or colors.surface))
        row.label:SetTextColor(
            unpack(active and colors.selectedText or first and colors.text or colors.muted)
        )
        row.mark:SetShown(active)
        local range = first and bracketLabel(first, last)
        if not range then
            range = L.signalBattlegroundLocked:format(Model.battlegroundMinimum(activity))
        end
        Theme.setText(row.range, range)
    end
    self.alterac:SetShown(selected == Model.pvp.battleground and low ~= nil and level >= 51)
end

function Draft:refresh(input, category)
    self.input = input
    local world = category == "world"
    self.world:SetShown(world)
    self.battlegrounds:SetShown(not world)
    if world then
        Theme.setText(self.zone, input.zoneName and Widgets.display(input.zoneName) or L.signalAnyZone)
        self.clear:SetShown(input.zone ~= nil)
    else
        self:refreshBattlegrounds()
    end
end
