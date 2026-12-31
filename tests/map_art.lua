-- The pictures of the zone maps (MapArt): the ground and every place on it.
local addon, _, equal, test = ...
local MapArt = addon.MapArt

local reads = 0
local function platform(art, explored)
    local files = {}
    for index = 1, 12 do
        files[index] = 100 + index
    end
    return addon.Platform.new({
        C_Map = {
            GetMapArtLayers = function()
                reads = reads + 1
                return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
            end,
            GetMapArtLayerTextures = function()
                return files
            end,
            GetMapArtID = function()
                return art
            end,
        },
        C_MapExplorationInfo = {
            GetExploredMapTextures = function()
                return explored
            end,
        },
    })
end

local function canvas()
    return {
        CreateTexture = function()
            local texture = {}
            return setmetatable(texture, {
                __index = function(_, method)
                    return function(_, ...)
                        texture["_" .. method] = { ... }
                    end
                end,
            })
        end,
    }
end

test("zone maps: every place is drawn, discovered or not", function()
    -- Feralas, with nothing discovered.
    local art = MapArt.read(platform(2170), 1444)
    equal(art.ground, 12)
    equal(#art.pieces, 12 + 19)
    equal(art.pieces[1].file, 101)
    assert(art.pieces[13].file > 1000000)
end)

test("zone maps: the last tile of a place is cut where the client pads it", function()
    -- Mulgore: 303 by 225 at 218, 0 in two files.
    local wide
    for _, piece in ipairs(MapArt.read(platform(1200), 1412).pieces) do
        wide = piece.file == 7938952 and piece or wide
    end
    equal(wide.x, 218 + 256)
    equal(wide.y, 0)
    equal(wide.width, 303 - 256)
    equal(wide.height, 225)
    equal(wide.u, 47 / 64)
    equal(wide.v, 225 / 256)
end)

test("zone maps: an unknown art shows what the character discovered", function()
    local place = {
        textureWidth = 300,
        textureHeight = 200,
        offsetX = 10,
        offsetY = 20,
        fileDataIDs = { 1, 2 },
    }
    local hover = { isShownByMouseOver = true, textureWidth = 10, textureHeight = 10, fileDataIDs = { 3 } }
    local broken = { textureWidth = 300, textureHeight = 200, offsetX = 0, offsetY = 0, fileDataIDs = { 4 } }
    equal(#MapArt.read(platform(999999, { place, hover, broken }), 1444).pieces, 14)
    equal(#MapArt.read(platform(nil), 1444).pieces, 12)
    equal(MapArt.read(addon.Platform.new({}), 1444), nil)
end)

test("zone maps: places stand above the ground and the same picture is drawn once", function()
    local tiles, ground = {}, canvas()
    local client = platform(2170)
    assert(MapArt.paint(client, 1444, ground, tiles, 501, 334, "ARTWORK"))
    equal(#tiles, 31)
    equal(tiles[12]._SetDrawLayer[2], 0)
    equal(tiles[13]._SetDrawLayer[2], 1)
    equal(tiles[2]._SetPoint[4], 128)
    local before = reads
    assert(MapArt.paint(client, 1444, ground, tiles, 501, 334, "ARTWORK"))
    equal(reads, before)
    assert(MapArt.paint(client, 1444, ground, tiles, 1002, 668, "ARTWORK"))
    equal(reads, before + 1)
    MapArt.clear(tiles)
    assert(tiles[1]._Hide)
    assert(MapArt.paint(client, 1444, ground, tiles, 1002, 668, "ARTWORK"))
    equal(reads, before + 2)
end)

test("zone maps: every listed place lies on its map", function()
    local maps = 0
    for _, places in pairs(addon.MapOverlayData) do
        maps = maps + 1
        for _, place in ipairs(places) do
            local width, height, x, y = unpack(place)
            assert(x + width <= 1002 and y + height <= 668)
            equal(#place - 4, math.ceil(width / 256) * math.ceil(height / 256))
        end
    end
    equal(maps, 45)
end)

test("dungeon maps: the part of a floor behind a drawing, from the client's own tiles", function()
    local client = platform(nil)
    local art = assert(MapArt.chart(client, { map = 242 }))
    local before = reads
    equal(MapArt.chart(client, { map = 242 }), art)
    equal(reads, before, "read once")
    local tiles, ground = {}, canvas()
    -- From 200 to 600 and from 100 to 300: four tiles, on a canvas half as large.
    MapArt.drawPart(ground, tiles, art, 200 / 1002, 600 / 1002, 100 / 668, 300 / 668, 200, 100, 0.8, 1)
    local shown = 0
    for _, tile in ipairs(tiles) do
        shown = shown + (tile._Show and 1 or 0)
    end
    equal(shown, 6)
    equal(tiles[1]._SetTexture[1], 101)
    equal(("%.4f"):format(tiles[1]._SetTexCoord[1]), ("%.4f"):format(200 / 256))
    equal(tiles[1]._SetTexCoord[2], 1)
    equal(("%.2f"):format(tiles[2]._SetPoint[4]), "28.00")
    equal(("%.2f"):format(tiles[4]._SetPoint[5]), "-78.00")
    MapArt.drawPart(ground, tiles, art, 0, 0.2, 0, 0.2, 200, 100, 0.8, 1)
    assert(tiles[2]._Hide and tiles[6]._Hide)
end)

test("dungeon maps: a client that lacks them keeps the plans", function()
    local Diagram = addon.DungeonGuideDiagram
    local prison = addon.DungeonWalkData.blackrockDepths.levels.prison
    local client = platform(nil)
    equal(Diagram.picture(client, prison), prison.chart)
    local italian = platform(nil)
    italian.api.GetLocale = function()
        return "itIT"
    end
    equal(Diagram.picture(italian, prison), nil)
    equal(Diagram.picture(addon.Platform.new({}), prison), nil)
    assert(prison.plan)
    -- The upper floor of Blackrock Spire is only a list of files.
    local arena = addon.DungeonWalkData.upperBlackrockSpire.levels.arena
    equal(#MapArt.chart(client, arena.chart).pieces, 12)
end)

test("dungeon maps: every drawing lies on its floor", function()
    local floors = 0
    for _, data in pairs(addon.DungeonWalkData) do
        for _, level in pairs(data.levels) do
            local chart = level.chart
            if chart then
                floors = floors + 1
                assert(chart[1] >= 0 and chart[2] <= 1 and chart[3] >= 0 and chart[4] <= 1.02)
                assert(level.plan)
            end
        end
    end
    equal(floors, 71)
end)
