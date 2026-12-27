#!/usr/bin/env python3
"""Draws Viperium/Pointer.tga, the arrow of the destination window.

White with a dark edge, so the window tints it; inside a circle, so turning
never cuts a corner. Needs Pillow.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

from generate_interface_icons import write_tga

TARGET = Path(__file__).resolve().parent.parent / "Viperium" / "Pointer.tga"
SIDE, SCALE = 64, 8
OUTER = ((32, 3), (54, 53), (32, 42), (10, 53))
INNER = ((32, 11), (47.5, 46.5), (32, 38), (16.5, 46.5))
SHADE = ((32, 11), (47.5, 46.5), (32, 38))


def mask(points):
    image = Image.new("L", (SIDE * SCALE, SIDE * SCALE), 0)
    ImageDraw.Draw(image).polygon([(x * SCALE, y * SCALE) for x, y in points], fill=255)
    return image.resize((SIDE, SIDE), Image.LANCZOS)


def main():
    light = mask(INNER)
    # The right half a little darker: the arrow reads as a solid at 34 pixels.
    light = ImageChops.subtract(light, mask(SHADE).point(lambda value: value * 70 // 255))
    write_tga(TARGET, Image.merge("RGBA", (light, light, light, mask(OUTER))))


if __name__ == "__main__":
    main()
