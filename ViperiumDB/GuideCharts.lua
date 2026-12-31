local _, addon = ...
-- The client's own maps behind the drawings of the guides, written by
-- scripts/generate_guide_charts.py. The addon holds no picture: only the number of the
-- map (uiMapID). The drawings are in the pixels of those maps, 1002 by 668, or in yards.
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

-- The upper floor of Blackrock Spire is among the files of the client, not among its maps.
local files = {
    stadium = {
        447734,
        447738,
        447739,
        447740,
        447741,
        447742,
        447743,
        447744,
        447745,
        447735,
        447736,
        447737,
    },
}

-- The maps behind drawings in yards: where they start and their pixels for a yard.
local yards = {
    [310] = { 8, 4, 2.8431 },
    [311] = { 4.22, 80.67, 4.7171 },
    [313] = { -1, 48.66, 6.5735 },
    [315] = { -24, 6.33, 5.0497 },
    [316] = { 68, 15.67, 3.678 },
}

local function chart(key, map, ...)
    for _, place in ipairs({ ... }) do
        local drawing = guides[key] and (guides[key].parts or {})[place]
        drawing = drawing and drawing.draw or walks[key].levels[place]
        -- The parts of a guide and the floors of its steps can be views of one map.
        local view = getmetatable(drawing)
        drawing = view and view.__index or drawing
        local left, top, width, height = unpack(drawing.area)
        local west, north, scale = unpack(yards[map] or { 0, 0, 1 })
        left, top = left - west, top - north
        drawing.chart = {
            left * scale / 1002,
            (left + width) * scale / 1002,
            top * scale / 668,
            (top + height) * scale / 668,
            map = map,
            files = files[map],
        }
    end
end

chart("blackfathomDeeps", 221, "pool")
chart("blackfathomDeeps", 222, "shrine")
chart("blackfathomDeeps", 223, "deep")
chart("blackrockDepths", 242, 1, 3)
chart("blackrockDepths", 243, 2, 4, 5, 6, "arena")
chart("deadmines", 291, "mine")
chart("deadmines", 292, "cove")
chart("direMaulEast", 239, 1)
chart("direMaulEast", 240, 2, 3)
chart("direMaulNorth", 235, 1, 2, 3, 4)
chart("direMaulWest", 236, 1, 3)
chart("direMaulWest", 237, 2)
chart("direMaulWest", 238, 4)
chart("gnomeregan", 226, "top")
chart("gnomeregan", 227, "gears")
chart("gnomeregan", 228, "bay")
chart("gnomeregan", 229, "court")
chart("lowerBlackrockSpire", 252, 1)
chart("lowerBlackrockSpire", 251, 2)
chart("lowerBlackrockSpire", 250, 3)
chart("lowerBlackrockSpire", 254, 4)
chart("lowerBlackrockSpire", 255, 5)
chart("maraudon", 280, 1)
chart("maraudon", 281, 2, 3, 4)
chart("onyxiasLair", 248, 1)
chart("ragefireChasm", 213, 1)
chart("razorfenDowns", 300, "downs")
chart("razorfenKraul", 301, "east", "west")
chart("scarletArmory", 304, 1)
chart("scarletCathedral", 305, 1)
chart("scarletGraveyard", 302, 1)
chart("scarletLibrary", 303, 1)
chart("scholomance", 306, 1)
chart("scholomance", 307, 2, 4)
chart("scholomance", 308, 3, 5, 7)
chart("scholomance", 309, 6, 8)
chart("shadowfangKeep", 310, "ground", "springvale")
chart("shadowfangKeep", 311, "hall")
chart("shadowfangKeep", 313, "tower")
chart("shadowfangKeep", 315, "top")
chart("shadowfangKeep", 316, "walls")
chart("stockade", 225, 1)
chart("stratholme", 317, 1, 2)
chart("stratholme", 318, 3, 4, "arrival")
chart("sunkenTemple", 220, 3)
chart("uldaman", 230, 1, 2, 3)
chart("uldaman", 231, 4)
chart("upperBlackrockSpire", "stadium", 1, 2, 3, 4)
chart("wailingCaverns", 279, "east", "west")
chart("zulfarrak", 219, 1, 2)
