local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Portrait, Route = addon.DungeonCatalogue, addon.BossPortrait, addon.DungeonRoute
-- The top of the guide and of the loot of an encounter: its portrait and
-- name, the switch between the two and the arrows to the next one.
local Head = {}
Head.__index = Head
addon.DungeonHead = Head
Head.height = 92

local tokenSize, left = 76, 92

--- mode: "guide" or "loot"; switch(mode) opens the other, step(1 or -1) the
--- neighbour.
function Head.new(parent, mode, switch, step)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("TOPRIGHT")
    frame:SetHeight(Head.height)
    local self = setmetatable({ frame = frame, controls = {} }, Head)
    self.face = Portrait.new(frame, tokenSize)
    self.face:SetPoint("TOPLEFT", 0, -4)
    self.sign = Route.glyph(frame, tokenSize)
    self.sign:SetPoint("TOPLEFT", 0, -4)
    self.name = Theme.text(frame, "banner", colors.goldBright)
    self.name:SetWordWrap(false)
    self.meta = Theme.text(frame, "body", colors.secondary)
    self.meta:SetWordWrap(false)
    self.switch = Theme.segmented(frame, {
        { "guide", L.dungeonGuideOpen },
        { "loot", L.activityOpenLoot },
    }, function(key)
        if key ~= mode then
            switch(key)
        end
    end, 34)
    self.switch.select(mode)
    self.next = Theme.iconButton(frame, "right", L.dungeonNext, 34, function()
        step(1)
    end)
    self.previous = Theme.iconButton(frame, "left", L.dungeonPrevious, 34, function()
        step(-1)
    end)
    return self
end

--- Places name and controls; `first` stays left of the switch and drops under
--- the name when the width is short.
function Head:arrange(width, first)
    self.next:ClearAllPoints()
    self.next:SetPoint("TOPRIGHT", 0, -24)
    self.previous:ClearAllPoints()
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -6, 0)
    self.switch:ClearAllPoints()
    self.switch:SetPoint("RIGHT", self.previous, "LEFT", -12, 0)
    local taken = 74 + 12 + self.switch:GetWidth() + 16
    local narrow = width < 760
    if first then
        first:ClearAllPoints()
        if narrow then
            first:SetPoint("TOPLEFT", left, -56)
        else
            first:SetPoint("RIGHT", self.switch, "LEFT", -12, 0)
            taken = taken + first:GetWidth() + 12
        end
    end
    local room = math.max(80, width - left - taken)
    -- A long name takes the smaller title.
    Theme.font(self.name, "banner")
    local small = narrow or Theme.textWidth(self.name, 14) > room
    Theme.font(self.name, small and "page" or "banner")
    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", left, first and narrow and -14 or small and -20 or -15)
    self.name:SetWidth(room)
    self.meta:ClearAllPoints()
    self.meta:SetPoint("TOPLEFT", left, -52)
    self.meta:SetWidth(room)
    self.meta:SetShown(not (first and narrow))
end

function Head:setStop(platform, stop, meta)
    Route.setToken(self.face, self.sign, platform, stop)
    Theme.setText(self.name, stop.name)
    Theme.setText(self.meta, meta)
end

function Head:setSource(platform, group, meta)
    self.sign:Hide()
    self.face:Show()
    Portrait.set(self.face, platform, group)
    Theme.setText(self.name, Widgets.display(Catalogue.sourceName(group)))
    Theme.setText(self.meta, meta)
end

--- The path of the bar for the pages of a dungeon: the list, the dungeon and
--- maybe one of its stops. `go` is the navigation the shell gives the pages.
function Head.path(platform, go, key, last)
    local function dungeons()
        local rows = {}
        for _, entry in ipairs(Catalogue.journal()) do
            rows[#rows + 1] = {
                text = Widgets.display(Catalogue.name(platform, entry.key)),
                info = addon.DungeonPickerView.levels(entry) or L.dungeonLootRaid,
                selected = entry.key == key,
                open = function()
                    go.dungeon(entry.key)
                end,
            }
        end
        return rows
    end
    return {
        { text = L.navigationTabs.dungeonLoot, open = go.list },
        {
            text = Widgets.display(Catalogue.name(platform, key)),
            open = last and function()
                go.dungeon(key)
            end,
            menu = dungeons,
        },
        last,
    }
end
