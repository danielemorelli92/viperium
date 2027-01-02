#!/usr/bin/env python3
"""Turn the paintings into wide pictures of the addon: Viperium/Cover*, Rep*, Prof*, Spec*, Event*, Banner* and GuildFire.

The paintings, about 2 MB each, are not in the repository: FOLDER is where the owner keeps them.
`scripts/pictures/painted.py` says which file is for which texture and what stays of it. Usage:

    python3 scripts/crop_paintings.py FOLDER [NAME ...]    all the painted pictures, or some
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import blp  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import finish  # noqa: E402
from painted import PAINTED  # noqa: E402

# The frame is six times as wide as tall; the texture holds it on sides that are powers of two.
ASPECT, TEXTURE = 6, (1024, 256)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, metavar="FOLDER", help="where the paintings are")
    parser.add_argument("names", nargs="*", metavar="NAME", help="the pictures to make")
    options = parser.parse_args()
    unknown = sorted(set(options.names) - set(PAINTED))
    if unknown:
        parser.error(f"not painted: {', '.join(unknown)}; there are {', '.join(PAINTED)}")
    for name in options.names or PAINTED:
        file, middle, away, end = (*PAINTED[name], 0, 0)[:4]
        painting = Image.open(options.folder / file).convert("RGB")
        wide, tall = painting.size
        left, right = away * wide, wide - end * wide
        band = (right - left) / ASPECT
        top = min(max(0, middle * tall - band / 2), tall - band)
        strip = painting.crop((round(left), round(top), round(right), round(top + band)))
        picture = finish.fit(np.asarray(strip, np.float32) / 255, *TEXTURE)
        blp.write(ROOT / "Viperium" / f"{name}.blp", picture)
        print(name, flush=True)


if __name__ == "__main__":
    main()
