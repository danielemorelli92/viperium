local _, addon = ...
-- The picture of a zone, complete. The client keeps it in two parts: a ground
-- without places, and a picture for each place that its own map adds once
-- the character has discovered it. Here the places are always drawn.
local MapArt = {}
addon.MapArt = MapArt

local maximumTiles, largest = 24, 8192

-- The size of the file behind the last tile of a row or a column: the client
-- pads what is left to a power of two.
local function padded(pixels)
    local size = 16
    while size < pixels do
        size = size * 2
    end
    return size
end

local function addPlace(pieces, art, width, height, x, y, files, first)
    local columns = math.ceil(width / art.tileWidth)
    for index = 1, columns * math.ceil(height / art.tileHeight) do
        local left = ((index - 1) % columns) * art.tileWidth
        local top = math.floor((index - 1) / columns) * art.tileHeight
        local across, down = math.min(art.tileWidth, width - left), math.min(art.tileHeight, height - top)
        pieces[#pieces + 1] = {
            file = files[first + index - 1],
            x = x + left,
            y = y + top,
            width = across,
            height = down,
            u = across / (across == art.tileWidth and across or padded(across)),
            v = down / (down == art.tileHeight and down or padded(down)),
        }
    end
end

-- The places the client itself gives, for an art we have no list of: only the
-- discovered ones.
local function addExplored(platform, mapID, art)
    local api = platform.api.C_MapExplorationInfo
    local places = platform:read(api and api.GetExploredMapTextures, mapID)
    for _, place in ipairs(type(places) == "table" and places or {}) do
        local width, height = platform:plain(place.textureWidth), platform:plain(place.textureHeight)
        local x, y, files = platform:plain(place.offsetX), platform:plain(place.offsetY), place.fileDataIDs
        if
            not platform:plain(place.isShownByMouseOver)
            and addon.isInteger(width, 1, art.width)
            and addon.isInteger(height, 1, art.height)
            and addon.isInteger(x, 0, art.width)
            and addon.isInteger(y, 0, art.height)
            and type(files) == "table"
            and #files == math.ceil(width / art.tileWidth) * math.ceil(height / art.tileHeight)
        then
            addPlace(art.pieces, art, width, height, x, y, files, 1)
        end
    end
end

--- The parts of the picture of a zone, in its own pixels: { width, height,
--- ground = how many of the pieces are the ground, pieces = { { file, x, y, width,
--- height, u, v } } }. Nil when the client gives no picture.
function MapArt.read(platform, mapID)
    local api = platform and platform.api and platform.api.C_Map
    if not (mapID and api) then
        return nil
    end
    -- Forever 71542 MapCanvasDetailLayer uses the same row-major tile indexing.
    local layers = platform:read(api.GetMapArtLayers, mapID)
    local layer = type(layers) == "table" and platform:plain(layers[1])
    if type(layer) ~= "table" then
        return nil
    end
    local art = { pieces = {} }
    for key, from in pairs({
        width = "layerWidth",
        height = "layerHeight",
        tileWidth = "tileWidth",
        tileHeight = "tileHeight",
    }) do
        local value = platform:plain(layer[from])
        if not addon.isInteger(value, 1, largest) then
            return nil
        end
        art[key] = value
    end
    local columns, rows = math.ceil(art.width / art.tileWidth), math.ceil(art.height / art.tileHeight)
    if columns * rows > maximumTiles then
        return nil
    end
    local textures = platform:read(api.GetMapArtLayerTextures, mapID, 1)
    if type(textures) ~= "table" then
        return nil
    end
    for index = 1, columns * rows do
        if not addon.isInteger(platform:plain(textures[index]), 1, 4294967295) then
            return nil
        end
        local x, y =
            ((index - 1) % columns) * art.tileWidth, math.floor((index - 1) / columns) * art.tileHeight
        local across, down = math.min(art.tileWidth, art.width - x), math.min(art.tileHeight, art.height - y)
        art.pieces[index] = {
            file = textures[index],
            x = x,
            y = y,
            width = across,
            height = down,
            u = across / art.tileWidth,
            v = down / art.tileHeight,
        }
    end
    art.ground = columns * rows
    local id = platform:read(api.GetMapArtID, mapID)
    local places = id and addon.MapOverlayData[id]
    if places then
        art.complete = true
        for _, place in ipairs(places) do
            addPlace(art.pieces, art, place[1], place[2], place[3], place[4], place, 5)
        end
    else
        addExplored(platform, mapID, art)
    end
    return art
end

-- Clients without the files of the dungeon maps, whose names are painted on them:
-- there they would be bright green (Forever Dungeon Routes, REFERENCES.md).
local unpainted = { itIT = true, ruRU = true, esMX = true }
-- By client, then by map.
local charts = setmetatable({}, { __mode = "k" })

-- The rooms of a floor, one a line (GuideRooms.lua in ViperiumDB).
local function readRooms(list)
    local pieces = {}
    for line in list:gmatch("[^\n]+") do
        local row = {}
        for value in line:gmatch("%S+") do
            row[#row + 1] = tonumber(value)
        end
        pieces[#pieces + 1] = {
            file = row[1],
            x = row[2],
            y = row[3],
            width = row[4],
            height = row[5],
            corners = { unpack(row, 6, 13) },
            layer = row[14],
        }
    end
    return pieces
end

-- Twelve files of 256 pixels, four in a row.
local function readFiles(files)
    local pieces = {}
    for file in files:gmatch("%d+") do
        local index = #pieces + 1
        local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
        local width, height = math.min(256, 1002 - column * 256), math.min(256, 668 - row * 256)
        pieces[index] = {
            file = tonumber(file),
            x = column * 256,
            y = row * 256,
            width = width,
            height = height,
            u = width / 256,
            v = height / 256,
        }
    end
    return pieces
end

-- The part of some pieces between four sides, in pixels of the whole.
local function within(pieces, left, top, right, bottom, into)
    for _, piece in ipairs(pieces) do
        local x1, x2 = math.max(piece.x, left), math.min(piece.x + piece.width, right)
        local y1, y2 = math.max(piece.y, top), math.min(piece.y + piece.height, bottom)
        if x2 > x1 and y2 > y1 then
            local u, v = piece.u / piece.width, piece.v / piece.height
            into[#into + 1] = {
                file = piece.file,
                x = x1,
                y = y1,
                width = x2 - x1,
                height = y2 - y1,
                u = (x2 - x1) * u,
                v = (y2 - y1) * v,
                fromU = (piece.fromU or 0) + (x1 - piece.x) * u,
                fromV = (piece.fromV or 0) + (y1 - piece.y) * v,
            }
        end
    end
    return into
end

-- A map with some rectangles from others: the pieces lie side by side, never one over the other.
local function patch(pieces, patches)
    for _, row in ipairs(patches) do
        local files, left, top, right, bottom = unpack(row)
        local all = {}
        within(pieces, 0, 0, 1002, top, all)
        within(pieces, 0, bottom, 1002, 668, all)
        within(pieces, 0, top, left, bottom, all)
        within(pieces, right, top, 1002, bottom, all)
        pieces = within(readFiles(files), left, top, right, bottom, all)
    end
    return pieces
end

--- The client's own map of a floor of a dungeon, as MapArt.read: { map = uiMapID or a
--- name of ours, files = its twelve textures } or, for a place without a map, { map = a
--- number of ours, rooms = the rooms of the minimap }. `patches` = { files, left, top, right,
--- bottom } are rectangles of other floors, in pixels; `map` is then a name of ours. False where the client has none.
--- Never by C_Map: Forever gives no picture for the maps of the dungeons.
function MapArt.chart(platform, chart)
    local known = charts[platform] or {}
    charts[platform] = known
    local key = chart.rooms or chart.map
    local art = known[key]
    if art == nil then
        if chart.rooms then
            art = { width = 1002, height = 668, pieces = readRooms(chart.rooms) }
        elseif unpainted[platform:read(platform.api.GetLocale) or ""] then
            art = false
        else
            art = { width = 1002, height = 668, pieces = patch(readFiles(chart.files), chart.patches or {}) }
        end
        known[key] = art
    end
    return art
end

--- A client that turns out not to have the files of a map: not asked again.
function MapArt.lose(platform, chart)
    charts[platform][chart.rooms or chart.map] = false
end

--- Draws the rooms between the same shares: each whole, on a canvas that a frame clips.
--- False when the client has none of the files.
function MapArt.drawRooms(canvas, tiles, art, left, right, top, bottom, across, down, alpha)
    local x, y = left * art.width, top * art.height
    local scaleX, scaleY = across / ((right - left) * art.width), down / ((bottom - top) * art.height)
    local used, found = 0, 0
    for _, room in ipairs(art.pieces) do
        if
            room.x < right * art.width
            and room.x + room.width > x
            and room.y < bottom * art.height
            and room.y + room.height > y
        then
            used = used + 1
            local tile = tiles[used]
            if not tile then
                tile = canvas:CreateTexture(nil, "BACKGROUND")
                tiles[used] = tile
            end
            -- Beyond its sides a room is clear, not repeated.
            local edge = "CLAMPTOBLACKADDITIVE"
            found = found + (tile:SetTexture(room.file, edge, edge, "TRILINEAR") == false and 0 or 1)
            tile:SetDrawLayer("BACKGROUND", room.layer)
            tile:SetTexCoord(unpack(room.corners))
            tile:SetAlpha(alpha)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", canvas, "TOPLEFT", (room.x - x) * scaleX, (y - room.y) * scaleY)
            tile:SetSize(room.width * scaleX, room.height * scaleY)
            tile:Show()
        end
    end
    for index = used + 1, #tiles do
        tiles[index]:Hide()
    end
    return found > 0
end

--- Draws the part of MapArt.chart between the shares `left`, `right`, `top` and
--- `bottom` of its sides on a canvas `across` by `down`. False when the client has
--- none of the files.
function MapArt.drawPart(canvas, tiles, art, left, right, top, bottom, across, down, shade, alpha)
    local x, y = left * art.width, top * art.height
    local scaleX, scaleY = across / ((right - left) * art.width), down / ((bottom - top) * art.height)
    local used, found = 0, 0
    for _, piece in ipairs(art.pieces) do
        local x1, x2 = math.max(piece.x, x), math.min(piece.x + piece.width, right * art.width)
        local y1, y2 = math.max(piece.y, y), math.min(piece.y + piece.height, bottom * art.height)
        if x2 > x1 and y2 > y1 then
            used = used + 1
            local tile = tiles[used]
            if not tile then
                tile = canvas:CreateTexture(nil, "BACKGROUND", nil, 1)
                tiles[used] = tile
            end
            local u, v = piece.u / piece.width, piece.v / piece.height
            found = found + (tile:SetTexture(piece.file, nil, nil, "TRILINEAR") == false and 0 or 1)
            local fromU, fromV = piece.fromU or 0, piece.fromV or 0
            tile:SetTexCoord(
                fromU + (x1 - piece.x) * u,
                fromU + (x2 - piece.x) * u,
                fromV + (y1 - piece.y) * v,
                fromV + (y2 - piece.y) * v
            )
            tile:SetVertexColor(shade, shade, shade, alpha)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", canvas, "TOPLEFT", (x1 - x) * scaleX, (y - y1) * scaleY)
            -- A hair over its neighbors, or a line could show between two of them.
            tile:SetSize(
                (x2 - x1) * scaleX + (x2 < right * art.width and 0.5 or 0),
                (y2 - y1) * scaleY + (y2 < bottom * art.height and 0.5 or 0)
            )
            tile:Show()
        end
    end
    for index = used + 1, #tiles do
        tiles[index]:Hide()
    end
    return found > 0
end

--- Draws MapArt.read on a canvas. `tiles` keeps the textures from one zone to the
--- next; a pixel of the picture becomes `scaleX` by `scaleY`, and it starts at
--- `left` and `top`.
function MapArt.draw(canvas, tiles, art, scaleX, scaleY, left, top, layer, alpha)
    for index, piece in ipairs(art.pieces) do
        local tile = tiles[index]
        if not tile then
            tile = canvas:CreateTexture(nil, layer)
            tiles[index] = tile
        end
        -- The places stand above the ground, whatever the texture was before.
        tile:SetDrawLayer(layer, index > art.ground and 1 or 0)
        tile:SetTexture(piece.file)
        tile:SetTexCoord(0, piece.u, 0, piece.v)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", canvas, "TOPLEFT", left + piece.x * scaleX, -top - piece.y * scaleY)
        tile:SetSize(piece.width * scaleX, piece.height * scaleY)
        tile:SetAlpha(alpha or 1)
        tile:Show()
    end
    for index = #art.pieces + 1, #tiles do
        tiles[index]:Hide()
    end
end

--- Hides the picture.
function MapArt.clear(tiles)
    tiles.drawn = nil
    for _, tile in ipairs(tiles) do
        tile:Hide()
    end
end

--- Draws a zone over the whole canvas, or, with `cover`, centered and large enough
--- to cover it: the canvas is then a child of a frame that clips. False
--- without a picture. The same picture at the same size is not drawn again.
function MapArt.paint(platform, mapID, canvas, tiles, across, down, layer, alpha, cover)
    if not (across and down and across > 0 and down > 0) then
        MapArt.clear(tiles)
        return false
    end
    local drawn = tiles.drawn
    if drawn and drawn.map == mapID and drawn.across == across and drawn.down == down then
        return true
    end
    local art = MapArt.read(platform, mapID)
    if not art then
        MapArt.clear(tiles)
        return false
    end
    local scaleX, scaleY, left, top = across / art.width, down / art.height, 0, 0
    if cover then
        scaleX = math.max(scaleX, scaleY)
        scaleY = scaleX
        left, top = (across - scaleX * art.width) / 2, (down - scaleY * art.height) / 2
    end
    MapArt.draw(canvas, tiles, art, scaleX, scaleY, left, top, layer, alpha)
    -- Without the whole list of the places, the next visit can show more.
    tiles.drawn = art.complete and { map = mapID, across = across, down = down } or nil
    return true
end
