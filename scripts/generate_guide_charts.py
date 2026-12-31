#!/usr/bin/env python3
"""Write ViperiumDB/GuideCharts.lua: which map of the client lies behind each drawing of the guides.

The drawings are measured in the pixels of those maps (1002 x 668), so the part to show is the area of the drawing.
The numbers were found by comparing every drawing with every floor of its dungeon. Usage:

    python3 scripts/generate_guide_charts.py
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Dungeon: { uiMapID: (parts of the guide, levels of the steps) }.
CHARTS = {
    "blackfathomDeeps": {221: ["pool"], 222: ["shrine"], 223: ["deep"]},
    "blackrockDepths": {242: [1, 3], 243: [2, 4, 5, 6, "arena"]},
    "deadmines": {291: ["mine"], 292: ["cove"]},
    "direMaulEast": {239: [1], 240: [2, 3]},
    "direMaulNorth": {235: [1, 2, 3, 4]},
    "direMaulWest": {236: [1, 3], 237: [2], 238: [4]},
    "gnomeregan": {226: ["top"], 227: ["gears"], 228: ["bay"], 229: ["court"]},
    "lowerBlackrockSpire": {252: [1], 251: [2], 250: [3], 254: [4], 255: [5]},
    "maraudon": {280: [1], 281: [2, 3, 4]},
    "onyxiasLair": {248: [1]},
    "ragefireChasm": {213: [1]},
    "razorfenDowns": {300: ["downs"]},
    "razorfenKraul": {301: ["east", "west"]},
    "scarletArmory": {304: [1]},
    "scarletCathedral": {305: [1]},
    "scarletGraveyard": {302: [1]},
    "scarletLibrary": {303: [1]},
    "scholomance": {306: [1], 307: [2, 4], 308: [3, 5, 7], 309: [6, 8]},
    "shadowfangKeep": {310: ["ground", "springvale"], 311: ["hall"], 313: ["tower"], 315: ["top"], 316: ["walls"]},
    "stockade": {225: [1]},
    "stratholme": {317: [1, 2], 318: [3, 4, "arrival"]},
    "sunkenTemple": {220: [3]},
    "uldaman": {230: [1, 2, 3], 231: [4]},
    "upperBlackrockSpire": {"stadium": [1, 2, 3, 4]},
    "wailingCaverns": {279: ["east", "west"]},
    "zulfarrak": {219: [1, 2]},
}
# The drawings in yards: where the map of the client starts, from the west and from the north, and its pixels for a yard.
# Measured by laying the ways on the light ground of the maps.
YARDS = {
    310: (8, 4, 2.8431),
    311: (4.22, 80.67, 4.7171),
    313: (-1, 48.66, 6.5735),
    315: (-24, 6.33, 5.0497),
    316: (68, 15.67, 3.678),
}
HEAD = """local _, addon = ...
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
YARDS}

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

"""


def main():
    quote = lambda value: f'"{value}"' if isinstance(value, str) else str(value)
    lines = [
        f"chart({', '.join(quote(v) for v in (key, map_, *places))})\n"
        for key, maps in CHARTS.items()
        for map_, places in maps.items()
    ]
    frames = "".join(f"    [{map_}] = {{ {', '.join(map(str, frame))} }},\n" for map_, frame in YARDS.items())
    (ROOT / "ViperiumDB/GuideCharts.lua").write_text(HEAD.replace("YARDS", frames) + "".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
