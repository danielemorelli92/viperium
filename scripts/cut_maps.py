#!/usr/bin/env python3
"""Turn the painted maps and floors into textures of the addon, Viperium/Map* and Floor*, and write which part
of the maps each drawing shows.

The paintings are not in the repository: FOLDER is where the owner keeps them. `scripts/pictures/painted_maps.py`
says which file is for which texture and where the drawings of the guides lie on it. Usage:

    python3 scripts/cut_maps.py FOLDER [NAME ...]    all the maps, or some; ViperiumDB/GuideMapPictures.lua is always whole
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import blp  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

from painted_maps import PAINTED_FLOORS, PAINTED_MAPS, SIGNS  # noqa: E402

TEXTURE = (1024, 1024)
FLOOR = (1024, 512)
HEAD = """local _, addon = ...
-- The painted maps of the guides, written by scripts/cut_maps.py: the drawings that show
-- each texture and the part of it for each, as shares of its sides (left, right, top,
-- bottom). The other drawings keep their plan (DungeonPlans in GuideContents.lua).
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

local function show(name, key, place, ...)
    local drawing = guides[key] and (guides[key].parts or {})[place]
    drawing = drawing and drawing.draw or walks[key].levels[place]
    -- The parts of a guide and the floors of its steps can be views of one map.
    local view = getmetatable(drawing)
    drawing = view and view.__index or drawing
    drawing.picture = { name, ... }
end

"""


def sign(painting, signs, wide, box):
    """Draw the signs of a drawing `wide` units wide on the rectangle of the painting where it lies."""
    size, fine = (box[2] - box[0]) / wide, 4
    sheet = Image.new("RGBA", (painting.width * fine, painting.height * fine))
    pen = ImageDraw.Draw(sheet)
    at = lambda x, y: ((box[0] + x * size) * fine, (box[1] + y * size) * fine)
    # Each sign first a little wider and dark, to stand out on any ground.
    for more, dark in ((3, True), (0, False)):
        for kind, place, thick, color, *rest in signs:
            color = "#0a140ec0" if dark else color
            if kind == "arrow":  # Its tip, pointing down.
                x, y = place
                pen.polygon([at(x - thick - more, y - thick * 1.5 - more), at(x + thick + more, y - thick * 1.5 - more), at(x, y + more * 1.6)], fill=color)
                continue
            (x1, y1), (x2, y2) = place
            long = math.hypot(x2 - x1, y2 - y1)
            dash, gap = rest or (long, 0)
            for k in range(math.ceil(long / (dash + gap))):
                a, b = (k * (dash + gap) - more / 2) / long, min(1, (k * (dash + gap) + dash + more / 2) / long)
                pen.line([at(x1 + (x2 - x1) * a, y1 + (y2 - y1) * a), at(x1 + (x2 - x1) * b, y1 + (y2 - y1) * b)], fill=color, width=int((thick + more) * size * fine))
    sheet = sheet.resize(painting.size, Image.LANCZOS)
    painting.paste(sheet, (0, 0), sheet)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, metavar="FOLDER", help="where the paintings are")
    parser.add_argument("names", nargs="*", metavar="NAME", help="the maps and floors to make")
    options = parser.parse_args()
    unknown = sorted(set(options.names) - set(PAINTED_MAPS) - set(PAINTED_FLOORS))
    if unknown:
        parser.error(f"not painted: {', '.join(unknown)}; there are {', '.join([*PAINTED_MAPS, *PAINTED_FLOORS])}")
    for name, file in PAINTED_FLOORS.items():
        if name in (options.names or PAINTED_FLOORS):
            painting = Image.open(options.folder / file).convert("RGB")
            blp.write(ROOT / "Viperium" / f"{name}.blp", painting.resize(FLOOR, Image.LANCZOS))
            print(name, flush=True)
    lines = []
    for name, (file, drawings) in PAINTED_MAPS.items():
        painting = Image.open(options.folder / file).convert("RGB")
        if name in (options.names or PAINTED_MAPS):
            for drawing, (wide, signs) in SIGNS.items():
                if drawing in drawings:
                    sign(painting, signs, wide, drawings[drawing])
            blp.write(ROOT / "Viperium" / f"{name}.blp", painting.resize(TEXTURE, Image.LANCZOS))
            print(name, flush=True)
        wide, tall = painting.size
        for drawing, (left, top, right, bottom) in drawings.items():
            key, place = drawing.split()
            place = place if place.isdigit() else f'"{place}"'
            shares = ", ".join(f"{share:.4f}" for share in (left / wide, right / wide, top / tall, bottom / tall))
            lines.append(f'show("{name}", "{key}", {place}, {shares})\n')
    (ROOT / "ViperiumDB/GuideMapPictures.lua").write_text(HEAD + "".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
