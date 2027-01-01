local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.tours
-- The chapter "In gruppo" of the page Missioni: the quests of the journal that
-- take a group, the dungeons first, each with who to do it with and how to get
-- there.
local Page = {}
Page.__index = Page
addon.QuestTourGroup = Page

local HEIGHT, GAP = 66, 8
local display = Widgets.display

function Page.new(view, parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local self = setmetatable({ view = view, core = view.core, frame = frame, rows = {} }, Page)
    self.scroll = Widgets.scrollFrame(frame)
    self.message = Theme.text(frame, "body", colors.muted)
    self.message:SetPoint("TOPLEFT", 0, -8)
    self.message:SetPoint("RIGHT")
    self.message:SetWordWrap(true)
    return self
end

-- The quests in the order of the page: those of a dungeon, one dungeon after
-- the other, then those of the zones.
function Page:missions()
    local result = self.core.activities.result
    local rows = { unpack(result and result.tours and result.tours.group or {}) }
    local function rank(mission)
        return mission.indoors and tostring(mission.dungeon or "~") or "~~"
    end
    table.sort(rows, function(a, b)
        local first, second = rank(a), rank(b)
        if first ~= second then
            return first < second
        end
        return a.id < b.id
    end)
    return rows
end

local function rowOf(self, index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.plate(self.scroll.content)
    row:SetHeight(HEIGHT)
    row.name = Theme.text(row, "panel", colors.goldTitle)
    row.name:SetPoint("TOPLEFT", 14, -12)
    row.name:SetWordWrap(false)
    row.text = Theme.text(row, "body", colors.muted)
    row.text:SetPoint("TOPLEFT", 14, -36)
    row.text:SetWordWrap(false)
    local function button(kind, caption, action)
        local control = Theme.actionButton(row, kind, caption, 110, action, Theme.sizes.compactButton)
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 28)
        return control
    end
    row.find = button("primary", texts.find, function()
        if self.view.openHelp then
            self.view.openHelp(row.quest)
        end
    end)
    row.find:SetPoint("RIGHT", -12, 0)
    row.lead = button("secondary", texts.lead, function()
        self.view:track(row.quest)
    end)
    row.lead:SetPoint("RIGHT", row.find, "LEFT", -8, 0)
    self.rows[index] = row
    return row
end

--- The quest as the other chapters know it.
function Page:questOf(mission)
    local result = self.core.activities.result
    for _, quest in ipairs(result and result.quests or {}) do
        if quest.id == mission.id then
            return quest
        end
    end
    return { id = mission.id, name = mission.name, kind = "quest", ready = mission.ready, xp = mission.xp }
end

--- Where it is done, and that it is against elite enemies.
function Page.about(platform, mission)
    if mission.indoors and mission.dungeon then
        return texts.groupInside:format(display(addon.DungeonCatalogue.name(platform, mission.dungeon)))
    end
    local zone = mission.zone and addon.NameCatalog.zoneName(platform, mission.zone)
    return addon.joined(zone and display(zone), mission.elite and texts.groupElite or nil)
end

function Page:draw()
    local missions, platform = self:missions(), self.core.platform
    local result = self.core.activities.result
    -- The plan comes after the rest of the advice.
    Theme.setText(self.message, result and result.tours and texts.groupEmpty or L.activityReading)
    self.message:SetShown(#missions == 0)
    self.scroll:SetShown(#missions > 0)
    local fighting = platform:inCombat()
    local width = Widgets.layScroll(self.scroll) or 800
    for index = 1, math.max(#missions, #self.rows) do
        local mission = missions[index]
        local row = mission and rowOf(self, index) or self.rows[index]
        row:SetShown(mission ~= nil)
        if mission then
            row.quest = self:questOf(mission)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(index - 1) * (HEIGHT + GAP))
            row:SetWidth(width - 2)
            row.find:SetShown(
                self.view.openHelp ~= nil and addon.pageAvailable("groups") and not mission.ready
            )
            local used = row.find:IsShown() and row.find:GetWidth() + 20 or 12
            row.lead:ClearAllPoints()
            row.lead:SetPoint("RIGHT", -used, 0)
            local room = width - used - row.lead:GetWidth() - 36
            row.name:SetWidth(room)
            row.text:SetWidth(room)
            Theme.setText(row.name, display(mission.name))
            local parts = { Page.about(platform, mission) }
            if mission.xp then
                parts[#parts + 1] = L.experienceXP:format(addon.grouped(mission.xp))
            end
            Theme.setText(row.text, table.concat(parts, " · "))
            Theme.allow(row.lead, not fighting, L.why.combat)
        end
    end
    Widgets.fitScroll(self.scroll, #missions * (HEIGHT + GAP))
end
