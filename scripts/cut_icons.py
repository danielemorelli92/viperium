#!/usr/bin/env python3
"""Cut the painted icons off their white sheets: Viperium/SectionIcons.tga and the icons of the app in desktop/ui/img.

The sheets are not in the repository: FOLDER is where the owner keeps them. `scripts/pictures/painted_icons.py`
says which icon is where. The painter was given the shapes of `scripts/generate_interface_icons.py`, which still
draws the plain white signs of the small sizes. Usage:

    python3 scripts/cut_icons.py FOLDER
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from scipy import ndimage  # noqa: E402

from generate_interface_icons import write_tga  # noqa: E402
from painted_icons import APP, PAINTED, SHEETS  # noqa: E402

CELL = 128
APP_CELL = 96
# On a sheet the shape is 50 of 64 wide, with room for the outline around it; in its cell it is 57.6.
SHARE = 50 / 57.6
# The paint is deeper than the window needs at the size of a button.
LIGHTER = 0.85


def cut(sheet, columns):
    """The icons of a sheet, without the white. Around each there is a thick black outline: on the way
    from white to black, the darkness of a point is how much of it the outline covers."""
    color = np.asarray(sheet.convert("RGB")).astype(float)
    light = color.min(2)
    white, count = ndimage.label((light > 225) & (color.max(2) - light < 14))
    border = set(np.unique(np.concatenate([white[0], white[-1], white[:, 0], white[:, -1]]))) - {0}
    paper = np.isin(white, list(border))
    # White inside an icon is paper only between two outlines: around a highlight there is gold or emerald.
    for spot, size in enumerate(ndimage.sum(white > 0, white, range(count + 1))):
        if spot and spot not in border and size >= 60:
            inside = white == spot
            around = ndimage.binary_dilation(inside, iterations=9) & ~ndimage.binary_dilation(inside, iterations=6)
            if light[around].mean() < 60:
                paper |= inside
    near = ndimage.binary_dilation(paper, iterations=3)
    alpha = np.where(near, np.clip(1 - (color.mean(2) - 12) / 236, 0, 1), 1)
    alpha[paper & (light > 246)] = 0
    color = 255 * (color / 255) ** LIGHTER
    color[near] = 0
    whole = Image.fromarray(np.dstack([color, alpha * 255]).round().astype(np.uint8), "RGBA")
    side = whole.width // columns
    edge = round(side * (1 - SHARE) / 2)
    for top in range(0, whole.height - side + 1, side):
        for left in range(0, side * columns, side):
            yield whole.crop((left + edge, top + edge, left + side - edge, top + side - edge))


def small(icon, side):
    return icon.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, metavar="FOLDER", help="where the sheets are")
    options = parser.parse_args()
    icons = {}
    for file, (columns, names) in SHEETS.items():
        icons |= zip(names, cut(Image.open(options.folder / file), columns), strict=True)
    atlas = Image.new("RGBA", (8 * CELL, 4 * CELL))
    for index, name in enumerate(PAINTED):
        atlas.paste(small(icons[name], CELL), (index % 8 * CELL, index // 8 * CELL))
    write_tga(ROOT / "Viperium" / "SectionIcons.tga", atlas)
    for name in APP:
        small(icons[name], APP_CELL).save(ROOT / "desktop/ui/img" / f"{name}.png", optimize=True)


if __name__ == "__main__":
    main()
