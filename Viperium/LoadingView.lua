local _, addon = ...
local Theme = addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.LoadingView = View

function View.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local panel = CreateFrame("Frame", nil, pane)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("TOPRIGHT")
    panel:SetHeight(108)
    Theme.rectangle(panel, colors.surface):SetAllPoints()
    Theme.outline(panel, colors.divider)
    local text = Theme.label(panel, "GameFontNormal", colors.text)
    text:SetPoint("TOPLEFT", 42, -13)
    text:SetPoint("TOPRIGHT", -12, -13)
    text:SetWordWrap(false)
    local icon = Theme.icon(panel, "activities", 22, colors.mint)
    icon:SetPoint("TOPLEFT", 12, -8)
    local lines = {}
    for index = 1, 3 do
        local line = Theme.rectangle(panel, colors.divider, "ARTWORK")
        line:SetPoint("TOPLEFT", 14, -38 - (index - 1) * 18)
        line:SetPoint("TOPRIGHT", -18 - (index - 1) * 35, -38 - (index - 1) * 18)
        line:SetHeight(8)
        lines[index] = line
    end
    local self = setmetatable({ pane = pane, text = text, elapsed = 0, lines = lines }, View)
    pane:Hide()
    return self
end

function View:set(message)
    if self.message == message then
        return
    end
    self.message = message
    if not message then
        self.pane:SetScript("OnUpdate", nil)
        self.pane:Hide()
        return
    end
    self.elapsed, self.phase = 0, nil
    Theme.setText(self.text, message)
    self.pane:SetScript("OnUpdate", function(_, elapsed)
        self.elapsed = (self.elapsed + elapsed) % 1.2
        local phase = math.floor(self.elapsed / 0.4) + 1
        if phase ~= self.phase then
            self.phase = phase
            for index, line in ipairs(self.lines) do
                line:SetAlpha(index == phase and 0.9 or 0.48)
            end
        end
    end)
    self.pane:Show()
end
