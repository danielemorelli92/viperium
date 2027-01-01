#!/usr/bin/env python3
"""Write the rooms of the client's minimap behind the drawings of the guides.

ViperiumDB/GuideRooms.lua has the places without a map, ViperiumDB/GuideRoomsClassic.lua those with one (GuideCharts.lua),
for the clients that lack its files.

A room is a picture of the client by its number, where it lies in the pixels of our drawings (1002 x 668) and how it is
turned. No picture is copied. The places come from Data/Minimaps.lua of Forever Dungeon Routes, read as text and never
run (REFERENCES.md, "Rooms of the minimap"). Usage:

    python3 scripts/generate_guide_rooms.py PATH_TO/ForeverDungeonRoutes/Data/Minimaps.lua
    stylua ViperiumDB/GuideRooms.lua ViperiumDB/GuideRoomsClassic.lua
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Floor of the reference: dungeon, parts of the guide or levels of the steps.
FLOORS = {
    1030521: ("barrowDeeps", 1),
    1030522: ("barrowDeeps", 2),
    1030523: ("barrowDeeps", 3),
    1029811: ("hyjalSummit", 1, 3),
    1030391: ("kroldokStronghold", 1, 2, 3),
    1030011: ("shapersTerrace", 1, 2, 3, 4, 5, 6),
    1029991: ("ruinsOfLordaeron", "ruins"),
    1029981: ("excavationWetlands", "wetlands"),
    1030651: ("hallOfThanes", "hall"),
    1029701: ("drownedCity", "city"),
    1029702: ("drownedCity", "pool"),
    1029941: ("alcazPrison", 1, 3),
    1029942: ("alcazPrison", 2),
    1029591: ("cityOfDalaran", "city"),
    # Not 1029743, the bridge and the hut of the spirit: the hut has no picture.
    1029741: ("blackmawHold", 2),
    1029742: ("blackmawHold", 3),
    1029744: ("blackmawHold", 5),
    1029745: ("blackmawHold", 6),
    1029746: ("blackmawHold", 7),
}
# Our drawing has the north at the top and the reference has it turned: pixels for a yard, then where it starts,
# from the west and from the north. Measured on the bosses that both know.
TURNED = {
    1029941: (-3.15645, 9550.20929, -3.15645, -27406.68797),
    1029942: (-3.15645, 9550.20929, -3.15645, -27406.68797),
    1029591: (-1.01325, 853.80095, -1.01325, 702.3742),
    1029702: (-2.36, 6790.32683, -2.36, -31616.38442),
}
# Our drawing is the map of the reference turned clockwise by so many quarters, in the same pixels.
QUARTERS = {1029744: 1, 1029745: 1, 1029746: 2}
# Parts of the places with a map whose rooms are not all in the reference, so that a named place would stand on nothing.
SPARSE = {
    "blackfathomDeeps": {'"shrine"'},
    "blackrockDepths": {"3", "4", '"arena"'},
    "deadmines": {'"mine"'},
    # The courtyard is in the open.
    "shadowfangKeep": {'"ground"'},
}
HEAD = """local _, addon = ...
-- The rooms of the client's minimap behind the drawings of the places without a map of their
-- own, written by scripts/generate_guide_rooms.py. The addon holds no picture, only their
-- numbers. Each room: file, left, top, width, height in the pixels of the drawings, the four
-- corners of the picture (upper left, lower left, upper right, lower right) and its layer.
-- Text until a guide opens (MapArt.chart).
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

local function rooms(floor, list, key, ...)
    for _, place in ipairs({ ... }) do
        local drawing = guides[key] and (guides[key].parts or {})[place]
        drawing = drawing and drawing.draw or walks[key].levels[place]
        -- The parts of a guide and the floors of its steps can be views of one map.
        local view = getmetatable(drawing)
        drawing = view and view.__index or drawing
        local left, top, width, height = unpack(drawing.area)
        drawing.chart = {
            left / 1002,
            (left + width) / 1002,
            top / 668,
            (top + height) / 668,
            map = floor,
            rooms = list,
        }
    end
end

"""


CLASSIC = """local _, addon = ...
-- The rooms of the client's minimap behind the drawings of the places that have a map
-- (GuideCharts.lua), for the clients that lack the files of the maps (`unpainted` in
-- MapArt.lua), and for the floors whose map leaves out a part of the way. Written by
-- scripts/generate_guide_rooms.py; format in GuideRooms.lua.
local lacking = ({ itIT = true, ruRU = true, esMX = true })[GetLocale and GetLocale() or ""]
-- The map of Wailing Caverns has no tunnels of Skum and Pythas.
local partial = { wailingCaverns = "east" }
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

local function rooms(list, key, ...)
    for _, place in ipairs({ ... }) do
        if lacking or partial[key] == place then
            local drawing = guides[key] and (guides[key].parts or {})[place]
            drawing = drawing and drawing.draw or walks[key].levels[place]
            local view = getmetatable(drawing)
            drawing = view and view.__index or drawing
            drawing.chart.rooms = list
        end
    end
end

"""


def table(text, name):
    """{ floor: (its rectangle of the world or None, its rows) } of one table of the reference."""
    part = text[text.index(f"DR.{name} = {{") :]
    part = part[: part.index("\n}\n")]
    found = {}
    for match in re.finditer(r"^\t\[(\d+)\] = \{(.*?)(?=^\t\[|\Z)", part, re.S | re.M):
        world = re.search(r"world = \{([^}]*)\}", match[2])
        rows = re.findall(r"^\t\t\{([^}]*)\}", match[2], re.M)
        found[int(match[1])] = (
            [float(value) for value in world[1].split(",")] if world else None,
            [[float(value) for value in row.split(",")] for row in rows],
        )
    return found


def straight(world, rows, frame):
    """The rows of a floor laid with the north at the top, in the pixels of our drawing."""
    north0, west0, north1, west1 = world
    kx, tx, ky, ty = frame
    across, down = (west1 - west0) / 1002, (north1 - north0) / 668
    for file, x, y, width, height, *rest in rows:
        yield file, kx * (west1 - x * across) + tx, ky * (north1 - y * down) + ty, -kx * width * across, -ky * height * down, *rest


def quarter(rows, times):
    """The rows of a floor of 1002 x 668 pixels turned clockwise."""
    for file, x, y, width, height, *rest in rows:
        left, right = rest[0:2] + rest[2:4], rest[4:6] + rest[6:8]
        upper_left, lower_left, upper_right, lower_right = left[:2], left[2:], right[:2], right[2:]
        if times == 1:
            x, y, width, height = 668 - y - height, x, height, width
            corners = lower_left + lower_right + upper_left + upper_right
        else:
            x, y = 1002 - x - width, 668 - y - height
            corners = lower_right + upper_right + lower_left + upper_left
        yield file, x, y, width, height, *corners, *rest[8:]


def short(value, digits):
    text = f"{value:.{digits}f}"
    text = text.rstrip("0").rstrip(".") if "." in text else text
    return "0" if text in ("-0", "") else text


def listed(rows):
    """The rows as text, one a line."""
    lines = []
    for file, x, y, width, height, *rest in rows:
        corners, layer = rest[:8], rest[8] if len(rest) > 8 else 0
        values = [short(file, 0)]
        values += [short(value, 1) for value in (x, y, width, height)]
        values += [short(value, 4) for value in corners]
        lines.append(" ".join([*values, short(layer, 0)]))
    return "[[\n" + "\n".join(lines) + "\n]]"


def main():
    text = Path(sys.argv[1]).read_text(encoding="utf-8")
    plain, north = table(text, "MinimapArt"), table(text, "MinimapArtNorth")
    out = [HEAD]
    for floor, places in FLOORS.items():
        rows = straight(*north[floor], TURNED[floor]) if floor in TURNED else plain[floor][1]
        if floor in QUARTERS:
            rows = quarter(rows, QUARTERS[floor])
        named = ", ".join(f'"{place}"' if isinstance(place, str) else str(place) for place in places)
        out.append(f"rooms({floor}, {listed(rows)}, {named})\n")
    (ROOT / "ViperiumDB/GuideRooms.lua").write_text("".join(out), encoding="utf-8")

    out, missing = [CLASSIC], []
    charts = (ROOT / "ViperiumDB/GuideCharts.lua").read_text(encoding="utf-8")
    for key, floor, places in re.findall(r'^chart\("(\w+)", (\d+), (.*)\)$', charts, re.M):
        floor, places = int(floor), places.split(", ")
        full = [place for place in places if floor in plain and place not in SPARSE.get(key, ())]
        missing += [f"{key} {place}" for place in places if place not in full]
        if full:
            out.append(f'rooms({listed(plain[floor][1])}, "{key}", {", ".join(full)})\n')
    (ROOT / "ViperiumDB/GuideRoomsClassic.lua").write_text("".join(out), encoding="utf-8")
    # And Upper Blackrock Spire, whose floor GuideCharts.lua asks by its files.
    print("no rooms, the plan stays:", ", ".join(missing))


if __name__ == "__main__":
    main()
