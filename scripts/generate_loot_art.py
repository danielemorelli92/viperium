#!/usr/bin/env python3
"""Draws the pictures of the loot rolls: Viperium/LootDie*.blp, LootSigns.tga and LootRing.tga.

scripts/loot_art/draw.js draws them with the browser of the previews. The frames of the two films are
averages of five moments, as a camera would see the die turn. Needs Pillow, numpy, Node and Playwright.
"""
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from PIL import Image

import blp
from generate_interface_icons import write_tga

ROOT = Path(__file__).resolve().parent
TARGET = ROOT.parent / "Viperium"


def main():
    with tempfile.TemporaryDirectory() as folder:
        out = Path(folder)
        subprocess.run(["node", str(ROOT / "loot_art" / "draw.js"), folder], check=True)
        for film in "AB":
            moments = [np.asarray(Image.open(out / f"film{film}{index}.png").convert("RGB"), float) ** 2.2 for index in range(5)]
            frames = (sum(moments) / 5) ** (1 / 2.2)
            blp.write(TARGET / f"LootDie{film}.blp", Image.fromarray(frames.round().clip(0, 255).astype("uint8")))
            blp.write(TARGET / f"LootDie{film}Still.blp", Image.open(out / f"still{film}.png").convert("RGB"))
        write_tga(TARGET / "LootSigns.tga", Image.open(out / "signs.png").convert("RGBA"))
        ring = np.asarray(Image.open(out / "ring.png").convert("RGBA")).copy()
        ring[..., :3] = 255
        write_tga(TARGET / "LootRing.tga", Image.fromarray(ring))


if __name__ == "__main__":
    main()
