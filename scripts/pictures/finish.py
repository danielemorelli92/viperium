"""From the light of the render to the picture of the addon: air, brush, color and file."""

from __future__ import annotations

import struct

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, uniform_filter

LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)


def blur(image, size):
    return np.stack([gaussian_filter(image[..., k], size, mode="nearest") for k in range(image.shape[-1])], -1)


def bloom(light, amount):
    """Halos around what shines, near and far."""
    tall = light.shape[0]
    bright = np.maximum(light - 0.75, 0)
    bright = bright / (1 + bright.max(-1, keepdims=True) * 0.12)
    halo = sum(weight * blur(bright, tall * size) for size, weight in ((0.006, 0.35), (0.022, 0.3), (0.07, 0.22), (0.2, 0.16)))
    return light + halo * amount


def film(light, exposure, contrast=1.0):
    """The curve of a film: deep shadows, highlights that keep their color."""
    x = np.maximum(light * 2 ** exposure, 0) * 0.72
    curve = lambda v: np.clip(v * (2.51 * v + 0.03) / (v * (2.43 * v + 0.59) + 0.14), 0, 1)
    top = x.max(-1, keepdims=True) + 1e-6
    # Half by channel, half on the strongest one: the colors neither burn nor turn white too soon.
    mixed = 0.6 * curve(x) + 0.4 * curve(top) * (x / top) ** 0.92
    screen = np.where(mixed <= 0.0031308, mixed * 12.92, 1.055 * np.maximum(mixed, 1e-9) ** (1 / 2.4) - 0.055)
    return np.clip((screen - 0.5) * contrast + 0.5, 0, 1)


def brush(image, radius, sharp=9.0, amount=1.0):
    """Flat strokes that follow the shapes: the mean of the calmest of eight sectors, along the local direction."""
    grey = image @ LUMA
    gx, gy = np.gradient(gaussian_filter(grey, 0.8), axis=1), np.gradient(gaussian_filter(grey, 0.8), axis=0)
    a, b, c = (gaussian_filter(v, radius * 0.9) for v in (gx * gx, gx * gy, gy * gy))
    angle = 0.5 * np.arctan2(2 * b, a - c) + np.pi / 2
    spread = np.sqrt((a - c) ** 2 + 4 * b * b)
    lean = 1 + np.clip(spread / (a + c + 1e-6), 0, 1)
    long, short = radius * lean, radius / lean
    y, x = np.mgrid[0:image.shape[0], 0:image.shape[1]].astype(np.float32)
    cos, sin = np.cos(angle), np.sin(angle)
    top, bottom = 0.0, 0.0
    for sector in range(8):
        total, square, count = 0.0, 0.0, 0
        for ring in (0.35, 0.8):
            for step in (-0.28, 0.0, 0.28):
                way = sector * np.pi / 4 + step
                u, v = np.cos(way) * ring * long, np.sin(way) * ring * short
                place = [y + u * sin + v * cos, x + u * cos - v * sin]
                sample = np.stack([map_coordinates(image[..., k], place, order=1, mode="nearest") for k in range(3)], -1)
                total, square, count = total + sample, square + sample ** 2, count + 1
        mean = total / count
        noise = np.sqrt(np.maximum(square / count - mean ** 2, 0)).sum(-1, keepdims=True)
        weight = 1 / (1 + (noise * 255 / 10) ** (sharp * 0.5))
        top, bottom = top + mean * weight, bottom + weight
    return image + (top / np.maximum(bottom, 1e-9) - image) * amount


def grade(image, shadows=(0, 0, 0), lights=(0, 0, 0), saturation=1.08):
    """A tint in the shadows and one in the lights, then stronger colors."""
    grey = (image @ LUMA)[..., None]
    image = image + np.array(shadows, np.float32) * (1 - grey) ** 2 + np.array(lights, np.float32) * grey ** 2
    grey = (image @ LUMA)[..., None]
    return np.clip(grey + (image - grey) * saturation, 0, 1)


def calm(image, focus=0.66, left=0.5):
    """The left side sinks a little, where the text goes; the borders too."""
    tall, wide = image.shape[:2]
    across = np.linspace(0, 1, wide, dtype=np.float32)[None, :, None]
    up = np.linspace(0, 1, tall, dtype=np.float32)[:, None, None]
    side = np.clip((focus - 0.16 - across) / 0.5, 0, 1)
    right = np.clip((across - focus - 0.14) / 0.3, 0, 1)
    edge = np.clip(np.abs(up - 0.5) * 2 - 0.55, 0, 1)
    return image * (1 - left * side ** 0.9 * 0.85) * (1 - 0.22 * right ** 1.5) * (1 - 0.32 * edge ** 1.4)


def sharpen(image, size, amount):
    return np.clip(image + (image - blur(image, size)) * amount, 0, 1)


def paint(light, exposure=0.0, glow=1.0, contrast=1.06, shadows=(0, 0, 0), lights=(0, 0, 0), saturation=1.1, left=0.5, stroke=1.0):
    """The whole path from the light of the render to a picture between 0 and 1; without `left` it stays even."""
    tall = light.shape[0]
    image = film(bloom(light, glow), exposure, contrast)
    if stroke:
        image = brush(image, tall / 512 * 4.2 * stroke, amount=0.85)
    image = grade(image, shadows, lights, saturation)
    return sharpen(image if left is None else calm(image, left=left), tall / 512 * 1.6, 0.55)


def fit(image, wide, tall):
    picture = Image.fromarray((np.clip(image, 0, 1) * 65535 / 257 + 0.5).astype(np.uint8))
    return picture.resize((wide, tall), Image.LANCZOS)


def settle(picture, step=5, seed=5):
    """Fewer shades for a lighter package, with an even grain where the picture is smooth: no bands in the skies."""
    values = np.asarray(picture, np.float32)
    grain = np.random.default_rng(seed).random(values.shape[:2], np.float32)
    grain = grain - uniform_filter(grain, 3, mode="wrap")
    tone = values.mean(-1)
    detail = np.sqrt(np.maximum(uniform_filter(tone * tone, 9) - uniform_filter(tone, 9) ** 2, 0))
    grain *= 0.55 * (1 - np.clip((detail - 1.2) / 2.8, 0, 1))
    # One up: 65, 70, 75, 80 are letters, and GitHub took a row of dark stones for a secret key.
    settled = np.round(values / step + grain[..., None]) * step + 1
    return Image.fromarray(np.clip(settled, 0, 255).astype(np.uint8))


def write_tga(target, picture):
    """An uncompressed TGA of 24 bits, 32 with an opacity, rows from the bottom: the kinds the client reads."""
    wide, tall = picture.size
    clear = picture.mode == "RGBA"
    rows = picture.convert("RGBA" if clear else "RGB").transpose(Image.FLIP_TOP_BOTTOM).tobytes("raw", "BGRA" if clear else "BGR")
    bits, opacity = (32, 8) if clear else (24, 0)
    target.write_bytes(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, wide, tall, bits, opacity) + rows)
