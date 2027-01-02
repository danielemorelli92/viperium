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
    local files = {}
    for index = 1, 12 do
        files[index] = 100 + index
    end
    local chart = { map = 242, files = table.concat(files, " ") }
    -- Forever knows no map of a dungeon: C_Map is never asked.
    local before = reads
    local art = assert(MapArt.chart(client, chart))
    equal(MapArt.chart(client, chart), art, "read once")
    equal(reads, before)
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
    assert(prison.plan)
    -- The upper floor of Blackrock Spire is only a list of files.
    local arena = addon.DungeonWalkData.upperBlackrockSpire.levels.arena
    equal(#MapArt.chart(client, arena.chart).pieces, 12)
end)

test("dungeon maps: every drawing lies on its floor", function()
    local floors = 0
    for key, data in pairs(addon.DungeonWalkData) do
        for _, level in pairs(data.levels) do
            local chart = level.chart
            if chart and not chart.rooms then
                floors = floors + 1
                local pieces, covered = MapArt.chart(platform(nil), chart).pieces, 0
                equal(#pieces == 12, chart.patches == nil)
                -- With rectangles of other floors too, all of the map is there and only once.
                for _, piece in ipairs(pieces) do
                    covered = covered + piece.width * piece.height
                    assert((piece.fromU or 0) >= 0 and (piece.fromU or 0) + piece.u <= 1.0001, key)
                    assert((piece.fromV or 0) >= 0 and (piece.fromV or 0) + piece.v <= 1.0001, key)
                end
                equal(covered, 1002 * 668)
                assert(chart[1] >= 0 and chart[2] <= 1 and chart[3] >= 0 and chart[4] <= 1.02)
                assert(level.plan)
            end
        end
    end
    equal(floors, 76)
end)

-- The drawings of `database` with rooms: the rooms are whole, and the places named on the
-- drawing stand on them.
local function rooms(database)
    local client, floors, named, inside = platform(nil), 0, 0, 0
    for key, data in pairs(database.DungeonWalkData) do
        for _, level in pairs(data.levels) do
            local chart = level.chart
            if chart and chart.rooms then
                floors = floors + 1
                assert(level.plan or level.picture, key .. " keeps a drawing of ours")
                local art = MapArt.chart(client, chart)
                assert(#art.pieces > 0)
                for _, room in ipairs(art.pieces) do
                    assert(room.file > 0 and room.width > 0 and room.height > 0)
                    equal(#room.corners, 8)
                    assert(room.layer >= -8 and room.layer <= 7)
                end
                local left, top = chart[1] * 1002, chart[3] * 668
                local width, height = (chart[2] - chart[1]) * 1002, (chart[4] - chart[3]) * 668
                for _, token in ipairs(level.tokens) do
                    local x, y = left + token[2] * width, top + token[3] * height
                    named = named + 1
                    local found
                    for _, room in ipairs(art.pieces) do
                        found = found
                            or x > room.x - 3
                                and x < room.x + room.width + 3
                                and y > room.y - 3
                                and y < room.y + room.height + 3
                    end
                    inside = inside + (found and 1 or 0)
                end
            end
        end
    end
    return floors, named, inside
end

test("rooms of the minimap: every place without a map has them behind its ways", function()
    local floors, named, inside = rooms(addon)
    equal(floors, 25)
    equal(inside, named)
end)

test("rooms of the minimap: the classic places too for a client without their maps", function()
    local env = setmetatable({
        GetLocale = function()
            return "itIT"
        end,
    }, { __index = _G })
    env._G = env
    assert(loadfile("tests/database.lua"))()(env)
    local floors, named, inside = rooms(env.ViperiumData)
    equal(floors, 84)
    equal(inside, named)
end)

test("rooms of the minimap: whole on the canvas, also in Italian", function()
    local client = platform(nil)
    client.api.GetLocale = function()
        return "itIT"
    end
    local hall = addon.DungeonWalkData.hallOfThanes.levels.hall.chart
    local art, tiles, ground = assert(MapArt.chart(client, hall)), {}, canvas()
    assert(MapArt.drawRooms(ground, tiles, art, 0, 1, 0, 1, 501, 334, 1))
    equal(#tiles, #art.pieces)
    local room, tile = art.pieces[1], tiles[1]
    equal(tile._SetTexture[1], room.file)
    equal(#tile._SetTexCoord, 8)
    equal(tile._SetPoint[4], room.x / 2)
    equal(tile._SetPoint[5], -room.y / 2)
    equal(tile._SetSize[1], room.width / 2)
    MapArt.drawRooms(ground, tiles, art, 0, 0.001, 0, 0.001, 10, 10, 1)
    assert(tiles[1]._Hide)
    -- A client without the files goes back to our drawing.
    MapArt.lose(client, hall)
    equal(addon.DungeonGuideDiagram.picture(client, addon.DungeonWalkData.hallOfThanes.levels.hall), nil)
end)
