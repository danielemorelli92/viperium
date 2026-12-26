local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Settings = {}
Settings.__index = Settings
addon.HomeSettings = Settings

-- "Personalizza la Home": what to put first and what to show. One switch per
-- section and nothing else; the order within a section is automatic.
Settings.focus = { "auto", "leveling", "professions", "gear", "reputations" }
Settings.advice = { "leveling", "professions", "gear", "extras", "reputations" }
Settings.guild = { "orders", "events", "groups", "announcements" }

-- Cards of the previous layout, read once so hidden sections stay hidden.
local previousCard =
    { orders = "orders", events = "calendar", groups = "groups", announcements = "announcements" }

--- Whether a layout shows a section. Everything is shown until switched off.
function Settings.shown(layout, section)
    local sections = type(layout.sections) == "table" and layout.sections or {}
    if sections[section] ~= nil then
        return sections[section] == true
    end
    local card = previousCard[section]
    if card then
        local setting = type(layout.visibility) == "table" and layout.visibility[card]
        if setting then
            return setting ~= "hidden"
        end
        return not (type(layout.hidden) == "table" and layout.hidden[card])
    end
    return true
end

function Settings.show(layout, section, shown)
    if type(layout.sections) ~= "table" then
        layout.sections = {}
    end
    layout.sections[section] = shown == true
end

--- The section the player put first, or nil for the automatic order. A
--- hidden section cannot lead.
function Settings.lead(layout)
    for _, id in ipairs(Settings.advice) do
        if layout.focus == id then
            return Settings.shown(layout, id) and id or nil
        end
    end
    return nil
end

function Settings.reset(layout)
    for _, key in ipairs({ "sections", "focus", "visibility", "hidden", "order", "pinned", "wide", "manual" }) do
        layout[key] = nil
    end
end

-- `layout` returns the current layout and its root, `changed` redraws Home.
function Settings.new(pane, frame, layout, changed)
    local self = setmetatable({ layout = layout, changed = changed, toggles = {} }, Settings)
    local shade = CreateFrame("Frame", nil, frame)
    shade:SetAllPoints()
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:EnableMouse(true)
    Theme.rectangle(shade, { 0.02, 0.031, 0.027, 0.72 }):SetAllPoints()
    local card = CreateFrame("Frame", nil, shade)
    card:SetPoint("CENTER")
    card:SetSize(620, 430)
    local fill = card:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    Theme.gradient(fill, colors.window, Theme.hex("#1E3128"))
    Theme.outline(card, colors.selectedEdge)
    local title = Theme.text(card, "page", colors.goldBright)
    title:SetPoint("TOPLEFT", 20, -18)
    title:SetText(L.homeSettingsTitle)
    local close = Theme.iconButton(card, "close", L.homeSettingsClose, 26, function()
        shade:Hide()
    end)
    close:SetPoint("TOPRIGHT", -14, -14)

    local caption = Theme.text(card, "label", colors.muted)
    caption:SetPoint("TOPLEFT", 20, -58)
    caption:SetText(L.homeSettingsFocus:upper())
    local items = {}
    for _, id in ipairs(Settings.focus) do
        items[#items + 1] = { id, L.homeSettingsFocusNames[id] }
    end
    self.focusBar = Theme.segmented(card, items, function(id)
        local current = self.layout()
        current.focus = id ~= "auto" and id or nil
        if current.focus then
            -- Choosing what leads also turns it on.
            Settings.show(current, id, true)
        end
        self:apply()
    end, 32)
    self.focusBar:SetPoint("TOPLEFT", 20, -76)

    local function column(ids, heading, left)
        local strip = Theme.section(card, heading)
        strip:SetPoint("TOPLEFT", left, -124)
        strip:SetWidth(280)
        for index, id in ipairs(ids) do
            local row = CreateFrame("Frame", nil, card)
            row:SetSize(280, 38)
            row:SetPoint("TOPLEFT", left, -150 - (index - 1) * 38)
            Theme.divider(row)
            local toggle = Theme.toggle(row, function(checked)
                Settings.show(self.layout(), id, checked)
                self:apply()
            end)
            toggle:SetPoint("RIGHT", -8, 0)
            row.caption = Theme.text(row, "body", colors.text)
            row.caption:SetPoint("LEFT", 10, 0)
            row.caption:SetPoint("RIGHT", toggle, "LEFT", -8, 0)
            row.caption:SetText(L.homeSections[id])
            toggle.section = id
            self.toggles[id] = toggle
        end
    end
    column(Settings.advice, L.homeSettingsAdvice, 20)
    column(Settings.guild, L.homeSettingsGuild, 320)

    self.personal = Theme.toggle(card, function(checked)
        local _, root = self.layout()
        root.perCharacter = checked
        self:apply()
    end)
    self.personal:SetPoint("BOTTOMLEFT", 20, 27)
    local personal = Theme.text(card, "body", colors.text)
    personal:SetPoint("LEFT", self.personal, "RIGHT", 10, 0)
    personal:SetText(L.homeSettingsPersonal)
    local done = Theme.actionButton(card, "primary", L.homeSettingsDone, 110, function()
        shade:Hide()
    end, 34)
    done:SetPoint("BOTTOMRIGHT", -20, 20)
    self.done = done
    self.resetButton = Theme.actionButton(card, "secondary", L.homeSettingsReset, 120, function()
        Settings.reset((self.layout()))
        self:apply()
    end, 34)
    self.resetButton:SetPoint("RIGHT", done, "LEFT", -10, 0)
    -- It covers the whole window but closes with its page.
    pane:HookScript("OnHide", function()
        shade:Hide()
    end)
    shade:Hide()
    self.shade = shade
    return self
end

function Settings:draw()
    local layout, root = self.layout()
    self.focusBar.select(Settings.lead(layout) or "auto")
    for id, toggle in pairs(self.toggles) do
        toggle:SetChecked(Settings.shown(layout, id))
    end
    self.personal:SetChecked(root.perCharacter == true)
end

function Settings:apply()
    self:draw()
    self.changed()
end

function Settings:open()
    self:draw()
    self.shade:Show()
end
