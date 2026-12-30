#!/usr/bin/env python3
"""Draws Viperium/Pointer.tga, the arrow of the destination window.

White with a dark edge, so the window tints it; inside a circle, so turning
never cuts a corner. Needs Pillow, numpy and scipy.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

from generate_interface_icons import write_tga

TARGET = Path(__file__).resolve().parent.parent / "Viperium" / "Pointer.tga"
SIDE, SCALE, UNIT = 128, 8, 64
OUTER = ((32, 3), (54, 53), (32, 42), (10, 53))
INNER = ((32, 10), (48.5, 47.5), (32, 38.5), (15.5, 47.5))


def mask(points):
    size = SIDE * SCALE
    image = Image.new("1", (size, size))
    ImageDraw.Draw(image).polygon([(x * size / UNIT, y * size / UNIT) for x, y in points], fill=1)
    return np.asarray(image)


def main():
    """Two slopes that meet on a ridge and fall to a bevelled border: the arrow reads as a solid at 34 pixels."""
    size = SIDE * SCALE
    inner, outer = mask(INNER), mask(OUTER)
    down, across = np.mgrid[:size, :size] * UNIT / size
    left = across < 32
    border = distance_transform_edt(inner) * UNIT / size
    light = np.where(left, 0.93, 0.6) + (0.1 - 0.0045 * down) * np.where(left, 1, 0.7)
    # The bevel: bright where it looks up and to the left, dark on the other side.
    fall = np.gradient(gaussian_filter(border, SCALE * 0.6))
    bevel = 0.72 + 0.3 * (fall[0] + 0.8 * fall[1]) / np.maximum(np.hypot(*fall), 1e-6)
    light = np.where(border < 2.4, bevel, light)
    light = np.maximum(light, 1.0 * np.exp(-((across - 32) / 0.7) ** 2) * (border > 1.2))
    light = gaussian_filter(np.where(inner, light, 0.0), SCALE * 0.4) * (0.15 + 0.85 * inner)
    channels = [Image.fromarray((np.clip(layer, 0, 1) * 255).astype(np.uint8)).resize((SIDE, SIDE), Image.LANCZOS) for layer in (light, outer)]
    write_tga(TARGET, Image.merge("RGBA", (channels[0], channels[0], channels[0], channels[1])))


if __name__ == "__main__":
    main()
