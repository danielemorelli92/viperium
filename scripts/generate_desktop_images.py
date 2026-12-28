#!/usr/bin/env python3
"""Draw the icons and the pictures of the app for PC, in desktop/ui/img.

The icons have the shapes, the gold and the emerald of the addon's own icons
(generate_interface_icons.py); the pictures are cut from textures of the addon.
Needs the preinstalled Playwright Chromium through Node. Usage:

    python3 scripts/generate_desktop_images.py
"""

from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

from generate_interface_icons import ART, ROOT, RUNTIME, SCREENSHOT, both, circle, page, path, poly, rect
from PIL import Image

IMAGES = ROOT / "desktop" / "ui" / "img"
SIZE = 96

ART |= {
    "voice": [
        path("g", "M6 38V32Q6 5 32 5Q58 5 58 32V38H50V32Q50 13 32 13Q14 13 14 32V38Z"),
        *both(rect("e", 4, 33, 14, 22, 5)),
        path("g", "M50 53H57Q56 63 42 63H36V56H42Q49 56 50 53Z"),
        circle("g", 34, 59.5, 5),
    ],
    "chat": [
        path("g", "M10 7H54Q61 7 61 14V38Q61 45 54 45H34L18 59V45H10Q3 45 3 38V14Q3 7 10 7Z"),
        *[circle("e", x, 26, 5) for x in (18, 32, 46)],
    ],
    "plane": [
        poly("g", (3, 30), (61, 5), (50, 57), (30, 45), (21, 57), (20, 38)),
        poly("e", (20, 38), (52, 14), (30, 45), (21, 57)),
    ],
    "refresh": [
        path("g", "M32 5A27 27 0 0 1 58 27H48A17.5 17.5 0 0 0 19 21L26 28H4V6L12 14A27 27 0 0 1 32 5Z"),
        path("e", "M32 59A27 27 0 0 1 6 37H16A17.5 17.5 0 0 0 45 43L38 36H60V58L52 50A27 27 0 0 1 32 59Z"),
    ],
    "flask": [
        path("g", "M22 4H42V11H39V25L57 53Q59 61 51 61H13Q5 61 7 53L25 25V11H22Z"),
        path("e", "M23 38H41L50 53Q51 55 48 55H16Q13 55 14 53Z"),
    ],
    "power": [
        path("g", "M20 12Q4 21 4 37A28 25 0 0 0 60 37Q60 21 44 12L40 20Q51 26 51 37A19 17 0 0 1 13 37Q13 26 24 20Z"),
        rect("e", 27, 3, 10, 31, 3),
    ],
    "monitor": [
        rect("g", 3, 7, 58, 40, 4),
        rect("e", 9, 13, 46, 28, 1.5),
        path("g", "M26 47H38L40 55H48V61H16V55H24Z"),
    ],
    "folder": [
        path("g", "M4 12Q4 8 8 8H25L31 15H56Q60 15 60 19V54H4Z"),
        path("e", "M4 26H60V52Q60 57 55 57H9Q4 57 4 52Z"),
    ],
    "bin": [
        path("g", "M10 17H54L50 61H14Z"),
        path("l", "M24 26V52M32 26V52M40 26V52"),
        rect("e", 6, 9, 52, 8, 3),
        rect("g", 24, 3, 16, 7, 2),
    ],
}
ICONS = [
    "overview", "voice", "calendar", "options", "chat", "plane", "refresh", "flask", "folder", "power", "monitor",
    "bin", "notifications",
]
# Texture of the addon, part of it, size and name of the picture.
PICTURES = [
    ("GuildFire", (250, 0, 850, 128), (1200, 256), "camp"),
    ("EventTrophy", (250, 0, 850, 128), (1200, 256), "trophy"),
    ("CoverShapersTerrace", (250, 0, 850, 128), (1200, 256), "portal"),
    ("CoverShapersTerrace", (568, 0, 788, 128), (1100, 640), "portal-wide"),
]


def main():
    IMAGES.mkdir(exist_ok=True)
    rows = (len(ICONS) + 7) // 8
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        (work / "icons.html").write_text(page(ICONS, True, 64, rows), encoding="utf-8")
        (work / "shot.js").write_text(SCREENSHOT, encoding="utf-8")
        job = {"html": str(work / "icons.html"), "png": str(work / "icons.png"), "width": 512, "height": rows * 64}
        subprocess.run(["node", str(work / "shot.js"), json.dumps([job])], check=True, env=os.environ)
        sheet = Image.open(work / "icons.png").convert("RGBa")
    for index, name in enumerate(ICONS):
        x, y = index % 8 * 256, index // 8 * 256
        icon = sheet.crop((x, y, x + 256, y + 256)).resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")
        icon.save(IMAGES / f"{name}.png", optimize=True)
    for texture, part, size, name in PICTURES:
        picture = Image.open(RUNTIME / f"{texture}.tga").convert("RGB").crop(part).resize(size, Image.LANCZOS)
        picture.save(IMAGES / f"{name}.jpg", quality=86, optimize=True)


if __name__ == "__main__":
    main()
