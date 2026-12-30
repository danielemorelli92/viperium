#!/usr/bin/env python3
"""Cut the scenes of the app for PC, in desktop/ui/img, out of their paintings.

The paintings are not in the repository: FOLDER is where the owner keeps them. The subject stands at 70 % of the
width, because the texts of the app lie on the left. Usage:

    python3 scripts/cut_scenes.py FOLDER
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
# The painting, the left, top and right of the part that stays, and the size it gets.
SCENES = {
    "camp": ("1-app-campo.png", (0, 122, 2172), (1800, 400)),
    "portal": ("2-app-portale.png", (538, 258, 2038), (1800, 400)),
    "trophy": ("3-app-trofeo.png", (308, 192, 2108), (1800, 400)),
    "portal-wide": ("4-app-portale-grande.png", (0, 20, 1536), (1920, 1120)),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, metavar="FOLDER", help="where the paintings are")
    options = parser.parse_args()
    for name, (file, (left, top, right), (wide, tall)) in SCENES.items():
        painting = Image.open(options.folder / "gruppo-12-app-e-pavimenti" / file).convert("RGB")
        part = (left, top, right, top + (right - left) * tall / wide)
        scene = painting.resize((wide, tall), Image.LANCZOS, box=part)
        scene.save(ROOT / "desktop/ui/img" / f"{name}.jpg", quality=88, optimize=True, progressive=True)


if __name__ == "__main__":
    main()
