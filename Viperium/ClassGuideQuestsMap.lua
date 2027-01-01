local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- The map of one step of a class quest in Guida di classe › Missioni: the zone
-- with a numbered mark for each place (ClassGuideQuestPlaces.lua), and under it
-- the list of the same numbers with who or what is there. Dark marks are people,
-- red ones where the quest is done. The page of a dungeon quest draws it too.
local Map = {}
Map.__index = Map
addon.ClassGuideQuestsMap = Map

local widest, shape = 640, 668 / 1002
local markSize, rowHeight = 26, 26
-- Names that open the map, brighter than the notes of the page.
Map.linkColor = Theme.hex("#8EC5E6")

--- The places by zone, in the order they are met: { map, places = { place } },
--- where place.number is its number in the step.
function Map.zones(places)
    local zones, byMap = {}, {}
    for number, place in ipairs(places) do
        place.number = number
        local zone = byMap[place.map]
        if not zone then
            zone = { map = place.map, places = {} }
            byMap[place.map] = zone
            zones[#zones + 1] = zone
        end
        zone.places[#zone.places + 1] = place
    end
    return zones
end

--- Where the marks go, in pixels: those too close to be read move apart.
function Map.spread(places, width, height)
    local spots, apart = {}, markSize + 3
    for index, place in ipairs(places) do
        spots[index] = { x = place.x / 100 * width, y = place.y / 100 * height }
    end
    for _ = 1, 40 do
        local moved = false
        for index, spot in ipairs(spots) do
            for other = index + 1, #spots do
                local next_ = spots[other]
                local x, y = next_.x - spot.x, next_.y - spot.y
                local distance = math.sqrt(x * x + y * y)
                if distance < apart - 0.5 then
                    if distance < 0.01 then
                        x, y, distance = 1, 0, 1
                    end
                    local push = (apart - distance) / 2
                    x, y = x / distance * push, y / distance * push
                    spot.x, spot.y, next_.x, next_.y = spot.x - x, spot.y - y, next_.x + x, next_.y + y
                    moved = true
                end
            end
        end
        if not moved then
            break
        end
    end
    local edge = markSize / 2 + 1
    for _, spot in ipairs(spots) do
        spot.x = math.max(edge, math.min(width - edge, spot.x))
        spot.y = math.max(edge, math.min(height - edge, spot.y))
    end
    return spots
end

function Map.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local canvas = CreateFrame("Frame", nil, pane)
    canvas:SetPoint("TOPLEFT", Theme.pictureInset(), -Theme.pictureInset())
    -- Above the tiles, so that their order never hides a mark.
    local over = CreateFrame("Frame", nil, pane)
    local out = Theme.pictureInset()
    over:SetPoint("TOPLEFT", canvas, -out, out)
    over:SetPoint("BOTTOMRIGHT", canvas, out, -out)
    over:SetFrameLevel((canvas:GetFrameLevel() or 1) + 3)
    local back = Theme.rectangle(pane, colors.well)
    back:SetAllPoints(over)
    Theme.roundFill(back)
    Theme.roundLine(over, colors.frame)
    local self =
        setmetatable({ pane = pane, canvas = canvas, over = over, tiles = {}, marks = {}, rows = {} }, Map)
    pane.map = self
    return self
end

--- Opens the game's map on a place, with the pin and the arrow.
function Map.open(platform, place, name)
    if not platform:inCombat() then
        addon.WorldMap.open(platform, place.map, place.x, place.y, name)
    end
end

local function disc(control, size)
    control.ring = Theme.disc(control, size, colors.frame, "BORDER", 0)
    control.fill = Theme.disc(control, size - 4, colors.backdrop, "BORDER", 1)
    control.number = Theme.text(control, "chip", colors.goldBright)
    control.number:SetWordWrap(false)
    control.fill:SetPoint("CENTER", control.ring)
    control.number:SetPoint("CENTER", control.ring)
end

-- Pointing at a number lights its name, and the other way round.
local function light(control, on)
    local self, index = control.map, control.index
    local mark, row = self.marks[index], self.rows[index]
    mark.ring:SetVertexColor(unpack(on and colors.goldBright or colors.frame))
    row.ring:SetVertexColor(unpack(on and colors.goldBright or colors.frame))
    row.name:SetTextColor(unpack(on and colors.goldBright or Map.linkColor))
end

local function newControl(self, parent, index)
    local control = CreateFrame("Button", nil, parent)
    control.map, control.index = self, index
    control:SetScript("OnEnter", function()
        light(control, true)
        local kind = L.classQuestMapKinds[control.place.kind]
        Theme.showTooltip(control, control.shown, { kind ~= "" and kind or nil, L.classQuestMarkOpen })
    end)
    control:SetScript("OnLeave", function()
        light(control, false)
        Theme.hideTooltip()
    end)
    control:SetScript("OnClick", function()
        Map.open(self.platform, control.place, control.shown)
    end)
    return control
end

function Map:controls(index)
    if not self.marks[index] then
        local mark = newControl(self, self.over, index)
        -- Two round marks side by side: their corners must not take each other's clicks.
        mark:SetSize(markSize - 6, markSize - 6)
        disc(mark, markSize)
        mark.ring:SetPoint("CENTER")
        local row = newControl(self, self.pane, index)
        row:SetHeight(rowHeight)
        disc(row, 20)
        row.ring:SetPoint("LEFT", 2, 0)
        row.name = Theme.text(row, "body", Map.linkColor)
        row.name:SetPoint("LEFT", 32, 0)
        row.name:SetWordWrap(false)
        row.kind = Theme.text(row, "meta", colors.muted)
        row.kind:SetPoint("RIGHT", -4, 0)
        self.marks[index], self.rows[index] = mark, row
    end
    return self.marks[index], self.rows[index]
end

--- Shows a zone of Map.zones; `shown` gives the name of a place. Returns the
--- height.
function Map:set(platform, zone, shown, room)
    local width = math.min(widest, room) - 2
    local height = math.floor(width * shape)
    self.platform = platform
    self.canvas:SetSize(width, height)
    self.hasArt = addon.MapArt.paint(platform, zone.map, self.canvas, self.tiles, width, height, "ARTWORK")
    local y = height + 8
    local spots = Map.spread(zone.places, width, height)
    for index, place in ipairs(zone.places) do
        local mark, row = self:controls(index)
        local spot = spots[index]
        mark:ClearAllPoints()
        mark:SetPoint("CENTER", self.over, "TOPLEFT", spot.x, -spot.y)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetWidth(room)
        for _, control in ipairs({ mark, row }) do
            control.place, control.shown = place, shown(place)
            control.fill:SetVertexColor(unpack(place.kind == "work" and colors.badge or colors.backdrop))
            Theme.setText(control.number, tostring(place.number))
            control:Show()
        end
        Theme.setText(row.kind, L.classQuestMapKinds[place.kind])
        row.name:SetWidth(room - 32 - (place.kind == "work" and 8 or 130))
        Theme.fitText(row.name, row.shown, "body")
        light(mark, false)
        y = y + rowHeight
    end
    for index = #zone.places + 1, #self.marks do
        self.marks[index]:Hide()
        self.rows[index]:Hide()
    end
    self.pane:SetSize(room, y)
    return y
end
