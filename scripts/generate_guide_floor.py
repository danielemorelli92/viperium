#!/usr/bin/env python3
"""Draw the relief of the grounds in the drawings of the guides, in Viperium/GuideFloor.tga.

Flagstones above and rock below, seen from above: black, with how dark each point is as its
opacity. DungeonGuideDiagram.lua lays it over the ground and the roads, which bring the color.
Needs Blender as a Python module (`pip install bpy numpy scipy pillow`): pictures/ground.py builds the scene.
Usage:

    python3 scripts/generate_guide_floor.py [--sheet preview.png]
"""

from __future__ import annotations

import argparse
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import finish  # noqa: E402
from ground import Ground, dice, ease, shades  # noqa: E402

GREY = ("#2c2c2c", "#5c5c5c", "#8c8c8c", "#c0c0c0")
# The part of the light that a ground gives back, and how far the relief moves it. The first is
# `relief` in DungeonGuideDiagram.lua, which draws the colors as much lighter.
LIGHT, DEPTH = 0.67, 0.13


def flagstones(floor):
    """Rows of slabs of different lengths, worn, some of them cracked or sunk."""
    tall, pick = 51.2, dice(3)
    u, v = floor.u + 1.6 * floor.noise(34, 3, 1), floor.v + 1.6 * floor.noise(34, 3, 2)
    row = np.floor(v / tall).astype(int)
    far, along, chance = np.zeros(u.shape), np.zeros(u.shape), np.zeros((*u.shape, 4))
    for index in np.unique(row):
        edges = np.cumsum(np.concatenate([[-80 - pick.uniform(0, 60)], pick.uniform(46, 96, 32)]))
        here, across = row == index, u[row == index]
        stone = np.searchsorted(edges, across) - 1
        side = np.minimum(across - edges[stone], edges[stone + 1] - across)
        up = np.minimum(v[here] - index * tall, (index + 1) * tall - v[here])
        # Round corners: where both borders are near, the far one counts too.
        far[here] = np.minimum(side, up) - np.maximum(0, 7 - np.maximum(side, up)) * 0.5
        along[here] = (across - edges[stone]) / (edges[stone + 1] - edges[stone])
        chance[here] = pick.random((len(edges), 4))[stone]
    far = far + 1.5 * floor.noise(12, 4, 3)
    slab = ease(far, 1.2, 5.5)
    crack = ease(floor.noise(70, 4, 4, True), 0.86, 0.93) * (chance[..., 0] > 0.55) * (far > 3)
    chips = ease(floor.noise(15, 4, 5), 0.32, 0.55) * (1 - ease(far, 3, 13))
    lean = (chance[..., 1] - 0.5) * along + (chance[..., 2] - 0.5) * (v % tall) / tall
    floor.high = 0.75 * slab + 0.26 * lean + 0.24 * chance[..., 3] * slab - 0.3 * crack - 0.3 * chips + 0.07 * floor.noise(22, 5, 6) + 0.035 * floor.noise(4, 3, 7)
    value = 0.46 + 0.3 * (chance[..., 3] - 0.5) + 0.3 * floor.noise(40, 5, 8) + 0.16 * floor.noise(7, 4, 9)
    floor.paint = shades(value, *GREY) * (0.45 + 0.55 * slab * (1 - 0.6 * crack))[..., None]


def bedrock(floor):
    """Broken rock: stones of two sizes over broad heights."""
    broad, small = floor.noise(120, 5, 3), floor.noise(13, 4, 4)
    stone, chance = floor.stones(44, 2)
    fine, less = floor.stones(44 * 0.38, 7)
    value = 0.44 + 0.6 * broad + 0.16 * small + 0.12 * (chance[..., 0] - 0.5) + 0.06 * (less[..., 1] - 0.5)
    floor.paint = shades(value, *GREY) * (0.8 + 0.2 * stone * (0.8 + 0.2 * fine))[..., None]
    floor.high = 1.5 * broad + 0.42 * stone * (0.2 + chance[..., 1]) + 0.1 * fine * (0.4 + less[..., 0]) + 0.16 * small


def draw(shape, seed, folder):
    """How much light each point of a ground gives back, from 0 to 1."""
    floor = Ground(1536, 768, seed)
    shape(floor)
    light = floor.light(Path(folder) / "floor.exr", 48)
    picture = np.asarray(finish.fit(finish.paint(light, left=None, glow=0.0, saturation=0.0, stroke=0.25), 1024, 512).convert("L"), float)
    return (picture - picture.mean()) * (DEPTH / picture.std()) + LIGHT


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sheet", type=Path, help="also write the texture as a picture")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        halves = [draw(shape, seed, folder) for seed, shape in enumerate((flagstones, bedrock))]
    sheet = Image.fromarray((255 * np.clip(np.concatenate(halves), 0, 1)).astype(np.uint8)).convert("RGB")
    if options.sheet:
        sheet.save(options.sheet)
    dark = finish.settle(sheet).getchannel(0).point(lambda light: 255 - light)
    black = Image.new("L", sheet.size)
    finish.write_tga(ROOT / "Viperium" / "GuideFloor.tga", Image.merge("RGBA", (black, black, black, dark)))


if __name__ == "__main__":
    main()
