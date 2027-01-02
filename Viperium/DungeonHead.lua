local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Portrait, Route = addon.DungeonCatalogue, addon.BossPortrait, addon.DungeonRoute
-- The top of the guide and of the loot of an encounter: its portrait, its name
-- and what it is about. On the right the switch between the two, and under it
-- the arrows to the next one around its place in the row.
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
    self.meta:SetWordWrap(true)
    self.switch = Theme.segmented(frame, {
        { "guide", L.dungeonGuideOpen },
        { "loot", L.activityOpenLoot },
    }, function(key)
        if key ~= mode then
            switch(key)
        end
    end, 34)
    self.switch.select(mode)
    self.switch:SetPoint("TOPRIGHT", 0, -6)
    self.next = Theme.iconButton(frame, "right", L.dungeonNext, 30, function()
        step(1)
    end)
    self.next:SetPoint("TOPRIGHT", 0, -46)
    self.previous = Theme.iconButton(frame, "left", L.dungeonPrevious, 30, function()
        step(-1)
    end)
    self.place = Theme.text(frame, "meta", colors.secondary)
    self.place:SetJustifyH("CENTER")
    self.place:SetWordWrap(false)
    return self
end

--- Places name and controls, `first` at the left of the switch, and returns the
--- height taken: what the encounter is about may need more than one line.
function Head:arrange(width, first)
    local side = math.max(self.switch:GetWidth(), 60 + math.ceil(Theme.textWidth(self.place, 6)) + 16)
    local alone = (self.place:GetText() or "") == ""
    self.previous:ClearAllPoints()
    self.previous:SetPoint("TOPRIGHT", alone and -36 or 30 - side, -46)
    self.place:ClearAllPoints()
    self.place:SetPoint("LEFT", self.previous, "RIGHT", 0, 0)
    self.place:SetPoint("RIGHT", self.next, "LEFT", 0, 0)
    if first then
        first:ClearAllPoints()
        first:SetPoint("RIGHT", self.switch, "LEFT", -12, 0)
        side = math.max(side, self.switch:GetWidth() + 12 + first:GetWidth())
    end
    local room = math.max(80, width - left - side - 20)
    -- A long name takes the smaller title.
    Theme.font(self.name, "banner")
    local small = Theme.textWidth(self.name, 14) > room
    Theme.font(self.name, small and "page" or "banner")
    self.meta:SetWidth(room)
    local about = (self.meta:GetText() or "") ~= "" and math.max(14, self.meta:GetStringHeight() or 0) or 0
    -- Name and words stand in the middle of the portrait.
    local top = math.max(6, math.floor((84 - 26 - (about > 0 and about + 6 or 0)) / 2))
    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", left, -top - (small and 4 or 0))
    self.name:SetWidth(room)
    self.meta:ClearAllPoints()
    self.meta:SetPoint("TOPLEFT", left, -top - 34)
    local height = math.max(Head.height, math.ceil(top + 34 + about + 12))
    self.frame:SetHeight(height)
    return height
end

--- What a stop is about, under its name on both pages.
function Head.about(stop)
    local text = stop.guide and stop.guide.summary or Route.about(stop)
    return stop.group and stop.group.rare and L.dungeonLootRare .. ". " .. text or text
end

--- The encounter shown: its token, its name, its place among the `count` bosses.
function Head:setStop(platform, stop, count)
    Route.setToken(self.face, self.sign, platform, stop)
    self:write(stop.name, Head.about(stop), stop.position, count)
end

--- The loot of a source: a boss as in its guide, or a chest of the dungeon.
function Head:setSource(platform, key, group)
    local stops, count = Route.stops(key)
    for _, stop in ipairs(stops) do
        if stop.group == group then
            return self:setStop(platform, stop, count)
        end
    end
    self.sign:Hide()
    self.face:Show()
    Portrait.set(self.face, platform, group)
    self:write(Widgets.display(Catalogue.sourceName(group)), "")
end

function Head:write(name, about, position, count)
    Theme.setText(self.name, name)
    Theme.setText(self.meta, about)
    Theme.setText(self.place, position and L.dungeonLootPosition:format(position, count) or "")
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
