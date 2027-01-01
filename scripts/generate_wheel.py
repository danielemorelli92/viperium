#!/usr/bin/env python3
"""Draws Viperium/WheelWedge.tga and WheelEdge.tga: one segment of the joystick wheel, pointing up.

White, so the addon tints them, in a square as wide as the wheel: turning the
square about its middle gives the other seven. Needs Pillow and numpy.
"""
from pathlib import Path

import numpy as np
from PIL import Image

from generate_interface_icons import write_tga

ROOT = Path(__file__).resolve().parent.parent / "Viperium"
# Of a wheel 560 wide: the radii, half the gap between two segments, the edge.
SIDE, WHEEL, OUTER, INNER, GAP, EDGE = 512, 560, 276, 110, 5, 2.4


def main():
    down, across = np.mgrid[:SIDE, :SIDE] + 0.5
    unit = WHEEL / SIDE
    x, y = (across - SIDE / 2) * unit, (SIDE / 2 - down) * unit
    radius = np.hypot(x, y)
    half = np.pi / 8
    # How far inside each of the four sides.
    side = y * np.sin(half) - np.abs(x) * np.cos(half) - GAP
    inside = np.minimum(np.minimum(OUTER - radius, radius - INNER), side)
    fill = np.clip(inside / unit + 0.5, 0, 1)
    edge = fill * np.clip((EDGE - inside) / unit + 0.5, 0, 1)
    for name, shape in (("WheelWedge", fill), ("WheelEdge", edge)):
        pixels = np.full((SIDE, SIDE, 4), 255, np.uint8)
        pixels[..., 3] = np.round(shape * 255)
        write_tga(ROOT / f"{name}.tga", Image.fromarray(pixels, "RGBA"))


if __name__ == "__main__":
    main()
