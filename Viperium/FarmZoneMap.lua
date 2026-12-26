local _, addon = ...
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

local function mapArt(platform, mapID)
    -- Forever 71542 MapCanvasDetailLayer uses the same row-major tile indexing.
    local map = platform.api.C_Map
    if not map then
        return nil
    end
    local layers = platform:read(map.GetMapArtLayers, mapID)
    local layer = type(layers) == "table" and platform:plain(layers[1])
    if type(layer) ~= "table" then
        return nil
    end
    local width, height = platform:plain(layer.layerWidth), platform:plain(layer.layerHeight)
    local tileWidth, tileHeight = platform:plain(layer.tileWidth), platform:plain(layer.tileHeight)
    for _, dimension in ipairs({ width or false, height or false, tileWidth or false, tileHeight or false }) do
        if not addon.isInteger(dimension, 1, 8192) then
            return nil
        end
    end
    local columns, rows = math.ceil(width / tileWidth), math.ceil(height / tileHeight)
    if columns * rows > 24 then
        return nil
    end
    local textures = platform:read(map.GetMapArtLayerTextures, mapID, 1)
    if type(textures) ~= "table" then
        return nil
    end
    for i = 1, columns * rows do
        if not addon.isInteger(platform:plain(textures[i]), 1, 4294967295) then
            return nil
        end
    end
    return width, height, tileWidth, tileHeight, columns, rows, textures
end

ZoneMap.art = mapArt

--- Draws the client's picture of a zone on a canvas of this size. `tiles` keeps
--- the textures from one zone to the next. False without a picture: the places
--- then stay on a plain ground, still in the right position.
function ZoneMap.paint(platform, mapID, canvas, tiles, across, down)
    local width, height, tileWidth, tileHeight, columns, rows, textures = mapArt(platform, mapID)
    local count = width and columns * rows or 0
    for index = 1, count do
        local tile = tiles[index] or canvas:CreateTexture(nil, "ARTWORK")
        tiles[index] = tile
        local x = ((index - 1) % columns) * tileWidth
        local y = math.floor((index - 1) / columns) * tileHeight
        local w, h = math.min(tileWidth, width - x), math.min(tileHeight, height - y)
        tile:SetTexture(textures[index])
        tile:SetTexCoord(0, w / tileWidth, 0, h / tileHeight)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", canvas, "TOPLEFT", x / width * across, -y / height * down)
        tile:SetSize(w / width * across, h / height * down)
        tile:Show()
    end
    for index = count + 1, #tiles do
        tiles[index]:Hide()
    end
    return count > 0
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
    local width, height, tileWidth, tileHeight, columns, rows, textures = mapArt(self.platform, zone.map)
    if not width then
        return
    end
    self.width, self.height = width, height
    self.art:SetAlpha(0)
    self.art:Show()
    for i = 1, columns * rows do
        local tile = self.tiles[i] or self.art:CreateTexture(nil, "ARTWORK")
        self.tiles[i] = tile
        local x, y = ((i - 1) % columns) * tileWidth, math.floor((i - 1) / columns) * tileHeight
        local w, h = math.min(tileWidth, width - x), math.min(tileHeight, height - y)
        tile:SetTexture(textures[i])
        tile:SetTexCoord(0, w / tileWidth, 0, h / tileHeight)
        tile:Show()
    end
    for i = columns * rows + 1, #self.tiles do
        self.tiles[i]:Hide()
    end
    self.columns, self.rows = columns, rows
    self.tileWidth, self.tileHeight = tileWidth, tileHeight
    local remaining, untilCheck = 2, 0
    local function ready(_, elapsed)
        remaining, untilCheck = remaining - elapsed, untilCheck - elapsed
        if untilCheck > 0 and remaining > 0 then
            return
        end
        untilCheck = 0.1
        local loaded = true
        for i = 1, columns * rows do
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
    local scale = math.min(WIDTH, math.max(1, width - 8)) / self.width
    self.art:ClearAllPoints()
    self.art:SetPoint("TOPLEFT", 4, -top)
    self.art:SetSize(self.width * scale, self.height * scale)
    for i = 1, self.columns * self.rows do
        local x = ((i - 1) % self.columns) * self.tileWidth
        local y = math.floor((i - 1) / self.columns) * self.tileHeight
        local tile = self.tiles[i]
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", self.art, "TOPLEFT", x * scale, -y * scale)
        tile:SetSize(
            math.min(self.tileWidth, self.width - x) * scale,
            math.min(self.tileHeight, self.height - y) * scale
        )
    end
    return top + self.height * scale + 4
end
