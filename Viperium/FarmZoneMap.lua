local _, addon = ...
-- The map of a zone inside the guided Leatherworking batch, opened by "Apri
-- mappa": the ground, the leather and the creatures that give it.
local L, Theme = addon.L, addon.Theme
local ZoneMap = {}
ZoneMap.__index = ZoneMap
addon.FarmZoneMap = ZoneMap

local WIDTH = 340

function ZoneMap.new(parent, platform, relayout)
    local frame = CreateFrame("Frame", nil, parent)
    frame:Hide()
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("TOPLEFT", 4, -2)
    local caption = Theme.label(frame, "GameFontHighlight", Theme.colors.gold)
    caption:SetPoint("TOPLEFT", 34, -5)
    caption:SetPoint("TOPRIGHT", -4, -5)
    caption:SetJustifyH("LEFT")
    caption:SetWordWrap(true)
    local note = Theme.label(frame, "GameFontHighlightSmall", Theme.colors.muted)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    local art = CreateFrame("Frame", nil, frame)
    art:Hide()
    return setmetatable({
        frame = frame,
        platform = platform,
        relayout = relayout,
        icon = icon,
        caption = caption,
        note = note,
        art = art,
        tiles = {},
    }, ZoneMap)
end

function ZoneMap:open(zone, area)
    self.zone, self.area = zone, area
    local source = ("%s · %s"):format(addon.GameNames.npc(zone.npcName, true), area)
    local platform = self.platform
    local api = platform.api
    local texture = platform:read(api.C_Item and api.C_Item.GetItemIconByID or api.GetItemIcon, zone.material)
    if texture then
        self.icon:SetTexture(texture)
    else
        self.icon:SetAtlas("QuestNormal")
    end
    self.frame:Show()
    self.art:Hide()
    self.artReady, self.artStatus = nil, "fallback"
    self.frame:SetScript("OnUpdate", nil)
    Theme.setText(self.note, L.farmZoneMapUnavailable:format(source))
    local map = addon.MapArt.read(platform, zone.map)
    self.map, self.scale = map, nil
    if not map then
        return
    end
    self.art:SetAlpha(0)
    self.art:Show()
    addon.MapArt.draw(self.art, self.tiles, map, 1, 1, 0, 0, "ARTWORK")
    local remaining, untilCheck = 2, 0
    local function ready(_, elapsed)
        remaining, untilCheck = remaining - elapsed, untilCheck - elapsed
        if untilCheck > 0 and remaining > 0 then
            return
        end
        untilCheck = 0.1
        local loaded = true
        for i = 1, map.ground do
            local tile = self.tiles[i]
            if self.platform:read(tile.IsObjectLoaded, tile) ~= true then
                loaded = false
                break
            end
        end
        if loaded or remaining <= 0 then
            self.frame:SetScript("OnUpdate", nil)
        end
        if not loaded and remaining <= 0 then
            self.artStatus = "fallback"
            Theme.setText(self.note, L.farmZoneMapUnavailable:format(source))
            self.relayout()
        end
        if loaded then
            self.artReady, self.artStatus = true, "open"
            self.art:SetAlpha(1)
            Theme.setText(self.note, L.farmZoneMapArea:format(source))
            self.relayout()
        end
    end
    self.artStatus = "loading"
    Theme.setText(self.note, L.farmZoneMapLoading:format(source))
    self.frame:SetScript("OnUpdate", ready)
    ready(self.frame, 0)
end

function ZoneMap:close()
    self.frame:SetScript("OnUpdate", nil)
    self.frame:Hide()
end

function ZoneMap:setRemaining(count)
    local value = addon.isInteger(count, 0, 10000000) and tostring(count) or L.farmZoneCountUnknown
    Theme.setText(self.caption, L.farmZoneCount:format(self.area, self.zone.materialName, value))
end

function ZoneMap:layout(width)
    local top = math.max(28, self.caption:GetStringHeight() + 10)
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", 4, -top)
    self.note:SetPoint("TOPRIGHT", -4, -top)
    top = top + self.note:GetStringHeight() + 8
    if not self.artReady then
        return top
    end
    local map = self.map
    local scale = math.min(WIDTH, math.max(1, width - 8)) / map.width
    self.art:ClearAllPoints()
    self.art:SetPoint("TOPLEFT", 4, -top)
    self.art:SetSize(map.width * scale, map.height * scale)
    if self.scale ~= scale then
        self.scale = scale
        addon.MapArt.draw(self.art, self.tiles, map, scale, scale, 0, 0, "ARTWORK")
    end
    return top + map.height * scale + 4
end
