local _, addon = ...
local L, Notice, Theme, colors = addon.L, addon.Notifications, addon.Theme, addon.Theme.colors
local View = addon.InboxView

-- The options of the notices in InboxView: when each category is shown, and
-- where, how big, how long and with which sounds a notice comes.

-- The categories in the order of the page, under what they are about.
local groups = {
    { "guild", "announcements", "calendar", "events", "groups", "quests" },
    { "crafting", "orders", "recipes", "upgrades" },
    { "races", "competitions", "competitionPoints", "results", "scaglie" },
}

-- One preference row: a caption and a compact segmented control.
local function preferenceRow(parent, caption, items, onSelect)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(40)
    Theme.divider(row)
    row.caption = Theme.text(row, "body", colors.text)
    row.caption:SetPoint("LEFT")
    row.caption:SetText(caption)
    row.control = Theme.segmented(row, items, onSelect, 28)
    row.control:SetPoint("RIGHT")
    row.caption:SetPoint("RIGHT", row.control, "LEFT", -10, 0)
    row.caption:SetWordWrap(false)
    return row
end

-- A style choice of the side panel: an uppercase caption over the control.
local function styleChoice(parent, caption, items, onSelect)
    local block = CreateFrame("Frame", nil, parent)
    block:SetHeight(62)
    block.caption = Theme.text(block, "label", colors.muted)
    block.caption:SetPoint("TOPLEFT", 0, -2)
    block.caption:SetText(caption)
    block.control = Theme.segmented(block, items, onSelect, 30)
    block.control:SetPoint("TOPLEFT", 0, -20)
    return block
end

-- An option that is on or off, under `anchor`.
local function checkRow(parent, caption, anchor, onToggle)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(30)
    row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    row:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    row.control = addon.Widgets.checkbox(row, caption, 200, onToggle)
    row.control:SetPoint("LEFT", 0, 0)
    row.control.caption:SetPoint("RIGHT", row, "RIGHT")
    row.control.caption:SetWordWrap(false)
    Theme.font(row.control.caption, "meta")
    return row
end

-- On is the default, so only "off" is saved.
local function kept(checked)
    if not checked then
        return false
    end
end

-- The saved preferences, to change them; nil while the settings are not read.
local function settings(self)
    return self.core.settings and Notice.preferences(self.core.settings, true)
end

-- The categories table and the style panel in one scroll, side by side when
-- there is room, from `top` on.
function View:buildSettings()
    local settingsPanel = CreateFrame("Frame", nil, self.pane)
    settingsPanel:SetAllPoints()
    self.settingsPanel = settingsPanel
    local scroll = CreateFrame("ScrollFrame", nil, settingsPanel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    Theme.styleScrollBar(scroll)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(1, 1)
    scroll:SetScrollChild(body)
    self.settingsScroll, self.settingsBody = scroll, body
    self:buildCategories(body)
    self:buildStyle(body)
    scroll:HookScript("OnSizeChanged", function()
        self:layoutSettings()
    end)
end

-- When the notices of each category are shown.
function View:buildCategories(body)
    local table_ = Theme.panel(body, L.noticeWhen)
    self.categoryPanel = table_
    local modes = { { "auto", L.noticeModesShort.auto } }
    for _, value in ipairs(Notice.modes) do
        modes[#modes + 1] = { value, L.noticeModesShort[value] }
    end
    local y = Theme.sizes.panelHeader + 6
    local function line(style, color, text, height)
        local title = Theme.text(table_, style, color)
        title:SetPoint("TOPLEFT", 0, -y)
        title:SetPoint("RIGHT")
        title:SetText(text)
        y = y + height
    end
    line("meta", colors.muted, L.noticeAutoMeaning, 22)
    for _, group in ipairs(groups) do
        y = y + 8
        line("panel", colors.goldTitle, L.noticeGroups[group[1]], 20)
        for index = 2, #group do
            local category = group[index]
            local row = preferenceRow(table_, L.noticeCategories[category], modes, function(value)
                local stored = settings(self)
                if stored then
                    stored[category] = value ~= "auto" and value or nil
                    self:refresh()
                end
            end)
            row.category = category
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", 0, -y)
            y = y + row:GetHeight()
            self.preferences[#self.preferences + 1] = row
        end
    end
    self.categoryHeight = y + 1
end

-- A choice of the style shows at once on a sample notice.
function View:buildStyle(body)
    local core, sizes = self.core, Theme.sizes
    local style = Theme.panel(body, L.noticeStyleTitle)
    self.stylePanel = style
    local Card, places, scales = addon.NoticeCard, {}, {}
    for index, value in ipairs(Card.places) do
        places[index] = { value, L.noticePlaces[value] }
    end
    for index, value in ipairs(Card.scales) do
        scales[index] = { value, L.noticeSizes[index] }
    end
    self.position = styleChoice(style.body, L.noticePosition, places, function(value)
        if settings(self) then
            Card.setPlacement(core, value)
            self:refresh()
            core.previewNotice()
        end
    end)
    self.position:SetPoint("TOPLEFT")
    self.position:SetPoint("TOPRIGHT")
    self.scale = styleChoice(style.body, L.noticeSize, scales, function(value)
        if settings(self) then
            Card.style(core, true).scale = value
            self:refresh()
            core.previewNotice()
        end
    end)
    self.scale:SetPoint("TOPLEFT", self.position, "BOTTOMLEFT", 0, -6)
    self.scale:SetPoint("TOPRIGHT", self.position, "BOTTOMRIGHT", 0, -6)
    local durations = {}
    for _, value in ipairs(Notice.durations) do
        durations[#durations + 1] = { value, L.noticeSeconds:format(value) }
    end
    self.duration = styleChoice(style.body, L.noticeDurationLabel, durations, function(value)
        local stored = settings(self)
        if stored then
            stored.duration = value
            self:refresh()
        end
    end)
    self.duration:SetPoint("TOPLEFT", self.scale, "BOTTOMLEFT", 0, -6)
    self.duration:SetPoint("TOPRIGHT", self.scale, "BOTTOMRIGHT", 0, -6)
    self:buildSounds(style.body)
    self.sample = Theme.actionButton(style.body, "secondary", L.noticeSample, 200, function()
        core.previewNotice()
    end, 32)
    Theme.buttonFont(self.sample, "meta")
    self.sample.label:SetTextColor(unpack(Theme.buttonStyles.secondary.text))
    self.sample:SetPoint("TOPLEFT", self.groupFlash, "BOTTOMLEFT", 0, -8)
    self.sample:SetPoint("TOPRIGHT", self.groupFlash, "BOTTOMRIGHT", 0, -8)
    self:buildVibration(style.body)
    self.styleHeight = sizes.panelHeader + 2 * sizes.panelPadding + 3 * 62 + 2 * 6 + 5 * 34 + 40
end

-- The sounds, the notices of events that stay open and the icon that flashes.
function View:buildSounds(parent)
    self.sound = checkRow(parent, L.noticeSound, self.duration, function(checked)
        local stored = settings(self)
        if stored then
            -- The race sounds used to follow this one: keep what they were.
            stored.raceSounds = addon.RaceHud.soundsOn(stored)
            stored.sound = kept(checked)
        end
    end)
    self.groupSounds = checkRow(parent, L.noticeGroupSounds, self.sound, function(checked)
        local stored = settings(self)
        if stored then
            stored.groupSounds = kept(checked)
        end
    end)
    self.raceSounds = checkRow(parent, L.noticeRaceSounds, self.groupSounds, function(checked)
        local stored = settings(self)
        if stored then
            stored.raceSounds = checked and true or false
        end
    end)
    self.eventPersistent = checkRow(parent, L.noticeEventKeep, self.raceSounds, function(checked)
        local stored = settings(self)
        if stored then
            stored.eventPersistent = kept(checked)
        end
    end)
    self.groupFlash = checkRow(parent, L.noticeGroupFlash, self.eventPersistent, function(checked)
        local stored = settings(self)
        if stored then
            stored.groupFlash = kept(checked)
        end
    end)
    Theme.hint(self.groupFlash.control, L.noticeGroupFlash, { L.noticeGroupFlashHint })
end

-- Only with the joystick, which is the one that shakes.
function View:buildVibration(parent)
    self.vibration = checkRow(parent, L.noticeVibration, self.sample, function(checked)
        local stored = settings(self)
        if stored then
            stored.vibration = kept(checked)
            addon.GamepadKeys.shake(self.core)
        end
    end)
end

function View:layoutSettings()
    local scroll, body = self.settingsScroll, self.settingsBody
    local width = math.floor(scroll:GetWidth() or 0)
    local shown = math.floor(scroll:GetHeight() or 0)
    if width <= 1 then
        return
    end
    local gap = 30
    local styleHeight = self.styleHeight + (self.vibration:IsShown() and 34 or 0)
    local function place(available)
        local wide = available >= 720
        self.categoryPanel:ClearAllPoints()
        self.stylePanel:ClearAllPoints()
        self.categoryPanel:SetPoint("TOPLEFT")
        if wide then
            local side = 260
            local height = math.max(self.categoryHeight, styleHeight, shown)
            self.categoryPanel:SetSize(available - side - gap, height)
            self.stylePanel:SetPoint("TOPLEFT", available - side, 0)
            self.stylePanel:SetSize(side, height)
            return height
        end
        self.categoryPanel:SetSize(available, self.categoryHeight)
        self.stylePanel:SetPoint("TOPLEFT", 0, -(self.categoryHeight + gap))
        self.stylePanel:SetSize(available, styleHeight)
        return self.categoryHeight + gap + styleHeight
    end
    local height = place(width)
    local overflow = height > shown + 1
    if overflow then
        width = width - 18
        height = place(width)
    end
    body:SetSize(width, math.max(1, height))
    if scroll.ScrollBar then
        scroll.ScrollBar:SetShown(overflow)
    end
end

function View:refreshSettings()
    local core = self.core
    local stored = core.settings and Notice.preferences(core.settings)
    for _, row in ipairs(self.preferences) do
        row.control.select(core.settings and Notice.explicitMode(core.settings, row.category) or "auto")
    end
    local look = addon.NoticeCard.style(core)
    self.position.control.select(addon.NoticeCard.placement(look))
    self.scale.control.select(addon.NoticeCard.scale(look))
    self.duration.control.select(core.settings and Notice.duration(core.settings))
    self.sound.control:SetChecked(not (stored and stored.sound == false))
    self.groupSounds.control:SetChecked(not (stored and stored.groupSounds == false))
    self.vibration:SetShown(addon.GameWindows.gamepad(core.platform))
    self.vibration.control:SetChecked(not (stored and stored.vibration == false))
    self.raceSounds.control:SetChecked(stored ~= nil and addon.RaceHud.soundsOn(stored))
    self.eventPersistent.control:SetChecked(not (stored and stored.eventPersistent == false))
    self.groupFlash.control:SetChecked(not (stored and stored.groupFlash == false))
    self:layoutSettings()
end
