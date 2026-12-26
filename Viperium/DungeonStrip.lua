local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Picker = addon.DungeonCatalogue, addon.DungeonPickerView
-- The picture band on top of Bottini and Guida: the name opens the list of
-- dungeons; on the right the other page, the map and the group finder.
local Strip = {}
Strip.__index = Strip
addon.DungeonStrip = Strip
Strip.height = 78

--- actions: pick(), group(activity) and other(), the button named caption.
function Strip.new(core, parent, caption, actions)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("TOPRIGHT")
    frame:SetHeight(Strip.height)
    local self = setmetatable({ core = core, frame = frame, canGroup = actions.group ~= nil }, Strip)
    self.cover = addon.Art.banner(frame, core.platform, Theme.hex("#0A0F0D"), true)
    self.cover:SetPoint("TOPLEFT", 1, -1)
    self.cover:SetPoint("BOTTOMRIGHT", -1, 1)
    local top = CreateFrame("Frame", nil, frame)
    top:SetAllPoints()
    top:SetFrameLevel((frame:GetFrameLevel() or 1) + 4)
    Theme.outline(top, colors.frame)
    local chooser = CreateFrame("Button", nil, top)
    chooser:SetPoint("TOPLEFT", 8, -10)
    chooser:SetHeight(34)
    chooser.name = Theme.text(chooser, "page", colors.goldBright)
    chooser.name:SetPoint("LEFT", 6, 0)
    chooser.name:SetWordWrap(false)
    chooser.arrow = Theme.icon(chooser, "down", 16, colors.goldBright)
    chooser.arrow:SetPoint("LEFT", chooser.name, "RIGHT", 6, -1)
    local hover = Theme.rectangle(chooser, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    chooser:SetScript("OnClick", actions.pick)
    chooser:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, L.dungeonLootPick)
    end)
    chooser:SetScript("OnLeave", Theme.hideTooltip)
    self.chooser = chooser
    self.meta = Theme.text(top, "meta", colors.railText)
    self.meta:SetPoint("TOPLEFT", 14, -50)
    self.meta:SetWordWrap(false)
    self.group = Theme.actionButton(top, "secondary", L.activityOpenGroup, 116, function()
        if self.activity then
            actions.group(self.activity)
        end
    end, 32)
    self.group:SetWidth(math.max(116, math.ceil(Theme.textWidth(self.group.label, 7)) + 22))
    self.map = Theme.actionButton(top, "secondary", L.dungeonLootMap, 80, function()
        addon.Navigation.openMap(core.platform, self.entry.zone)
    end, 32)
    self.other = Theme.actionButton(top, "secondary", caption, 84, actions.other, 32)
    self.other:SetShown(actions.other ~= nil)
    return self
end

-- The group finder activity of a dungeon, for the group form.
function Strip:findActivity(key, member)
    local platform = self.core.platform
    if not self.activities then
        local rows = addon.SignalReader.dungeons(platform, member and member.level, true)
        if not rows then
            return nil
        end
        self.activities = select(2, Catalogue.forActivities(platform, rows))
    end
    return self.activities[key]
end

function Strip:set(key, member)
    local platform = self.core.platform
    for _, entry in ipairs(Catalogue.journal()) do
        if entry.key == key then
            self.entry = entry
        end
    end
    local entry = self.entry
    self.cover:set(addon.Art.dungeonSubject(key))
    Theme.setText(self.chooser.name, Widgets.display(Catalogue.name(platform, key)))
    local parts = {}
    if entry.raid then
        parts[#parts + 1] = L.dungeonLootRaid
    end
    parts[#parts + 1] = Picker.levels(entry)
    local zone = entry.zone and addon.NameCatalog.zoneName(platform, entry.zone)
    if zone then
        parts[#parts + 1] = Widgets.display(zone)
    end
    parts[#parts + 1] = Picker.bosses(key)
    Theme.setText(self.meta, table.concat(parts, " · "))
    self.activity = self:findActivity(key, member)
end

--- Places the shown buttons from the right; a small window leaves out the map.
function Strip:arrange(width)
    local canMap = width >= 560
        and self.entry
        and self.entry.zone
        and addon.Navigation.canOpenMap(self.core.platform)
    self.map:SetShown(canMap and true or false)
    self.group:SetShown(self.activity ~= nil and self.canGroup)
    local right = 14
    for _, control in ipairs({ self.group, self.map, self.other }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("RIGHT", -right, 0)
            right = right + control:GetWidth() + 10
        end
    end
    local room = width - 14 - right
    self.meta:SetWidth(room)
    local name = math.min(room - 40, math.ceil(Theme.textWidth(self.chooser.name, 11)) + 4)
    self.chooser.name:SetWidth(math.max(60, name))
    self.chooser:SetWidth(math.max(60, name) + 38)
end
