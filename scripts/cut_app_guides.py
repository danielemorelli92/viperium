#!/usr/bin/env python3
"""Copy the pictures of the guides from the addon to the app for PC, in desktop/ui/img/guides.

They are those that desktop/ui/guides.json names, the painted floors and the signs of the drawings. Run it after
scripts/generate_app_guides.py when a picture changes. Usage:

    python3 scripts/cut_app_guides.py
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "desktop/ui/img/guides"
FLOORS = ["FloorStone", "FloorTemple", "FloorWater", "FloorCave", "FloorLava"]


def named(value) -> set[str]:
    """The covers and the painted maps, wherever they are."""
    if isinstance(value, list):
        return set().union(*map(named, value))
    if not isinstance(value, dict):
        return set()
    own = {value[key] if key == "cover" else value[key][0] for key in ("cover", "picture") if key in value}
    return own.union(*map(named, value.values()))


def main():
    TARGET.mkdir(parents=True, exist_ok=True)
    for old in TARGET.iterdir():
        old.unlink()
    guides = json.loads((ROOT / "desktop/ui/guides.json").read_text(encoding="utf-8"))
    for name in sorted(named(guides) | set(FLOORS)):
        picture = Image.open(ROOT / "Viperium" / f"{name}.blp").convert("RGB")
        picture.save(TARGET / f"{name}.webp", quality=82, method=6)
    Image.open(ROOT / "Viperium/GuideTokens.tga").convert("RGBA").save(TARGET / "signs.png", optimize=True)


if __name__ == "__main__":
    main()
