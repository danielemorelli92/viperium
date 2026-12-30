local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model = addon.SignalModel
local Draft = {}
Draft.__index = Draft
addon.PvpDraftView = Draft

-- The battlegrounds of the search form: one row each, open or with the level
-- that opens it.
local colors = Theme.colors
local rowHeight, rowGap = 34, 4
Draft.height = #Model.battlegrounds * (rowHeight + rowGap) + 24

local function label(parent, caption, x, y, color, style)
    local text = Theme.text(parent, style or "body", color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetText(caption)
    return text
end

function Draft.new(view, form)
    local pane = CreateFrame("Frame", nil, form)
    pane:SetAllPoints()
    local self = setmetatable({ pane = pane, view = view, rows = {} }, Draft)
    for index, activity in ipairs(Model.battlegrounds) do
        local row = Theme.surface(pane, function(control)
            if control.available then
                self.input.activity = activity
                self.view.message = nil
                self.view:refresh()
            end
        end)
        Widgets.span(row, pane, 0, -(index - 1) * (rowHeight + rowGap), 0)
        row:SetHeight(rowHeight)
        row.lip:Hide()
        row.edge:Hide()
        row.edges = Theme.outline(row, colors.panelEdge)
        row.icon = Theme.icon(row, "tournaments", 16, colors.gold)
        row.icon:SetPoint("LEFT", 10, 0)
        row.label = label(row, L.signalPvpActivities[activity], 36, -9)
        row.label:SetPoint("TOPRIGHT", -150, -9)
        row.label:SetWordWrap(false)
        row.range = Theme.text(row, "meta", colors.muted)
        row.range:SetPoint("RIGHT", -10, 0)
        local mark = Theme.rectangle(row, colors.gold, "ARTWORK")
        mark:SetPoint("TOPLEFT", 0, -1)
        mark:SetPoint("BOTTOMLEFT", 0, 1)
        mark:SetWidth(3)
        row.mark = mark
        self.rows[index] = row
    end
    self.alterac = label(
        pane,
        L.signalExtraAlterac,
        2,
        -#Model.battlegrounds * (rowHeight + rowGap) - 4,
        colors.muted,
        "meta"
    )
    return self
end

local function bracketLabel(low, high)
    return low == high and L.signalLevelValue:format(low) or L.signalLevelRange:format(low, high)
end

function Draft:refresh(input)
    self.input = input
    local level, selected = self.view.service:level(), input.activity
    if self.level == level and self.selected == selected and self.drawn then
        return
    end
    self.level, self.selected, self.drawn = level, selected, true
    for index, activity in ipairs(Model.battlegrounds) do
        local row = self.rows[index]
        local first, last = Model.bracket(activity, level)
        local active = selected == activity and first ~= nil
        row.available = first ~= nil
        row:SetEnabled(row.available)
        row.fill:SetColorTexture(unpack(active and colors.selected or colors.surface))
        Theme.setOutline(row.edges, active and colors.selectedEdge or colors.panelEdge)
        row.label:SetTextColor(
            unpack(active and colors.selectedText or first and colors.text or colors.muted)
        )
        row.icon:SetAlpha(first and 1 or 0.35)
        row.mark:SetShown(active)
        Theme.setText(
            row.range,
            first and bracketLabel(first, last)
                or L.signalBattlegroundLocked:format(Model.battlegroundMinimum(activity))
        )
    end
    local low = Model.bracket(Model.pvp.battleground, level)
    self.alterac:SetShown(selected == Model.pvp.battleground and low ~= nil and level >= 51)
end
