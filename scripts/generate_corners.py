#!/usr/bin/env python3
"""Draws the rounded boxes of ThemeCorners.lua: Viperium/Corner*.tga.

White, so the addon tints them, and twice as large as they are shown, so that
they stay sharp. The client stretches the middle and keeps the corners. The
frame of the windows over the game is lit from above, with a dark line around.
Needs Pillow and numpy.
"""
from pathlib import Path

import numpy as np
from PIL import Image

from generate_interface_icons import write_tga

FOLDER = Path(__file__).resolve().parent.parent / "Viperium"
# Texels for one unit, samples for one texel.
SCALE, FINE = 2, 8
LINE = 1.2


def box(side, radii):
    """How far inside a box each sample is, in units; `radii` from the top left, clockwise."""
    size = side * FINE
    down, across = (np.mgrid[:size, :size] + 0.5) / FINE / SCALE
    half = side / SCALE / 2
    right, low = across > half, down > half
    radius = np.where(low, np.where(right, radii[2], radii[3]), np.where(right, radii[1], radii[0]))
    x, y = np.minimum(across, 2 * half - across), np.minimum(down, 2 * half - down)
    inside = np.minimum(x, y)
    corner = (x < radius) & (y < radius)
    return np.where(corner, radius - np.hypot(radius - x, radius - y), inside), across, down


def shrink(samples):
    side = samples.shape[0] // FINE
    return samples.reshape(side, FINE, side, FINE).mean(axis=(1, 3))


def save(name, light, opacity):
    channels = [Image.fromarray(np.round(np.clip(layer, 0, 1) * 255).astype(np.uint8)) for layer in (light, opacity)]
    write_tga(FOLDER / f"{name}.tga", Image.merge("RGBA", (channels[0],) * 3 + (channels[1],)))


def flat(name, side, radii, line=None):
    inside = box(side, radii)[0]
    shape = (inside > 0) & (inside <= line if line else True)
    save(name, np.ones((side, side)), shrink(shape.astype(float)))


def frame(name, side, radius, seam=0):
    """One unit of dark, two of metal: bright above and on the left, dim below; then a dark seam."""
    inside, across, down = box(side, (radius,) * 4)
    middle = side / SCALE / 2
    slope = np.clip(((down - middle) + 0.35 * (across - middle)) / (1.35 * (middle - 2)), -1, 1)
    metal = 0.8 - 0.2 * slope
    metal = np.where(inside > 2.4, metal * 0.72, metal)
    light = np.where((inside > 1) & (inside <= 3), metal, 0.04)
    shape = ((inside > 0) & (inside <= 3 + seam)).astype(float)
    opacity = shrink(shape)
    save(name, shrink(light * shape) / np.maximum(opacity, 1e-6), opacity)


def main():
    flat("CornerFill", 32, (5, 5, 5, 5))
    flat("CornerLine", 32, (5, 5, 5, 5), LINE)
    flat("CornerFillLeft", 32, (5, 0, 0, 5))
    flat("CornerFillRight", 32, (0, 5, 5, 0))
    flat("CornerFillTop", 32, (5, 5, 0, 0))
    flat("CornerGlow", 32, (5, 5, 5, 5), 2.2)
    flat("CornerFillSmall", 16, (3, 3, 3, 3))
    flat("CornerLineSmall", 16, (3, 3, 3, 3), LINE)
    frame("CornerFrame", 64, 8)
    frame("CornerWindow", 64, 10, 1)


if __name__ == "__main__":
    main()
