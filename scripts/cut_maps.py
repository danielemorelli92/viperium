#!/usr/bin/env python3
"""Turn the painted maps and floors into textures of the addon, Viperium/Map* and Floor*, and write which part
of the maps each drawing shows.

The paintings are not in the repository: FOLDER is where the owner keeps them. `scripts/pictures/painted_maps.py`
says which file is for which texture and where the drawings of the guides lie on it. Usage:

    python3 scripts/cut_maps.py FOLDER [NAME ...]    all the maps, or some; ViperiumDB/GuideMapPictures.lua is always whole
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import blp  # noqa: E402
from PIL import Image  # noqa: E402

from painted_maps import PAINTED_FLOORS, PAINTED_MAPS  # noqa: E402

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
    drawing.picture = { name, ... }
end

"""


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
