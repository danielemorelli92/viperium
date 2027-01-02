"""Icons as small pieces of gold and enamel: flat shapes get a relief, and light falls on it."""

from __future__ import annotations

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

UNIT = 64  # the side of a cell in the coordinates of the shapes

GOLD = ((0.0, "#241304"), (0.2, "#6e4714"), (0.4, "#b5832f"), (0.6, "#e6bf62"), (0.8, "#ffe9a6"), (1.0, "#fffdf0"))
EMERALD = ((0.0, "#01140d"), (0.2, "#06452c"), (0.42, "#138a55"), (0.62, "#2fc67e"), (0.82, "#8cf5bd"), (1.0, "#f4fffa"))
HOLLOW = ((0.0, "#020604"), (0.5, "#0a1912"), (1.0, "#24493a"))
EDGE = "#050c09"


def color(text):
    return np.array([int(text[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def ramp(value, stops):
    places = [place for place, _ in stops]
    shades = np.array([color(text) for _, text in stops])
    return np.stack([np.interp(value, places, shades[:, channel]) for channel in range(3)], -1)


def smooth(value, low, high):
    value = np.clip((value - low) / (high - low), 0, 1)
    return value * value * (3 - 2 * value)


def moved(mask, across, down):
    """The mask shifted by a part of its pixels."""
    rows, columns = np.mgrid[:mask.shape[0], :mask.shape[1]].astype(float)
    return map_coordinates(mask, [rows - down, columns - across], order=1, mode="constant")


def normals(height, soft):
    height = gaussian_filter(height, soft)
    down, across = np.gradient(height)
    long = np.sqrt(across ** 2 + down ** 2 + 1)
    return -across / long, -down / long, 1 / long


def shine(nx, ny, nz, *lights):
    """What a polished surface reflects of soft lights: (direction, from, to, strength) each."""
    rx, ry, rz = 2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1
    total = 0
    for toward, low, high, strength in lights:
        toward = np.array(toward) / np.linalg.norm(toward)
        total = total + strength * smooth(rx * toward[0] + ry * toward[1] + rz * toward[2], low, high)
    return total


def cast(layers):
    """Paints the layers of an icon, (material, mask 0 to 1) from the back, as an RGBA array."""
    size = layers[0][1].shape[0]
    scale = size / UNIT
    rows, columns = np.mgrid[:size, :size] / size
    picture = np.zeros((size, size, 3)) + color(EDGE)
    cover, drawn = np.zeros((size, size)), np.zeros((size, size))
    for material, mask in layers:
        if material == "l":
            # A groove: dark, with light on the side that looks up.
            lip = np.clip(moved(mask, 0.5 * scale, 0.95 * scale) - mask, 0, 1) * drawn
            mask = mask * drawn
            picture = picture + (1 - picture) * 0.55 * gaussian_filter(lip, 0.12 * scale)[..., None]
            picture = picture * (1 - 0.74 * mask[..., None]) + color("#1a0f05") * 0.4 * mask[..., None]
            continue
        if material == "h":
            soft = gaussian_filter(mask, 0.3 * scale)[..., None]
            picture = picture * (1 - 0.75 * soft) + color("#f4fff8") * 0.75 * soft
            continue
        inside = distance_transform_edt(mask > 0.5) / scale
        inside = np.maximum(0, inside - 0.5 / scale)
        if material == "g":
            wide = 3.4
            edge = np.clip(inside / wide, 0, 1)
            height = wide * 0.95 * np.sqrt(1 - (1 - edge) ** 2) + 0.24 * np.sqrt(inside)
        elif material == "e":
            wide = 4.6
            height = wide * 0.62 * np.clip(inside / wide, 0, 1) ** 0.92 + 0.12 * np.sqrt(inside)
        else:
            height = -2.2 * np.clip(inside / 2.2, 0, 1)
        nx, ny, nz = normals(height * scale, 0.42 * scale)
        slope = 1.06 - 0.34 * rows - 0.1 * columns
        if material == "g":
            band = np.exp(-((columns * 0.72 + rows * 0.7 - 0.52) / 0.085) ** 2) + 0.6 * np.exp(-((columns * 0.72 + rows * 0.7 - 0.72) / 0.04) ** 2)
            light = 0.47 * slope + 0.115 + 0.11 * band + shine(nx, ny, nz, ((-0.62, -0.95, 0.5), 0.35, 0.98, 0.56), ((-0.2, -0.35, 1.0), 0.9, 1.0, 0.05), ((0.75, 0.9, 0.35), 0.72, 0.99, 0.24))
            light -= 0.42 * smooth(nx * 0.5 + ny * 0.85, 0.12, 0.75)
            paint = ramp(np.clip(light, 0, 1), GOLD)
        elif material == "e":
            glow = 0.30 * smooth(rows * 0.8 + columns * 0.35, 0.35, 0.95) * smooth(inside, 0.6, 5.0)
            light = 0.27 + 0.26 * slope * (0.5 + 0.5 * nz) + glow + shine(nx, ny, nz, ((-0.62, -0.95, 0.55), 0.5, 0.96, 0.42), ((0.6, 0.9, 0.5), 0.6, 0.98, 0.2))
            light -= 0.25 * smooth(nx * 0.5 + ny * 0.85, 0.15, 0.7) * (1 - smooth(inside, 1.5, 4.5))
            paint = ramp(np.clip(light, 0, 1), EMERALD)
        else:
            shade = gaussian_filter(moved(mask, 1.5 * scale, 2.4 * scale), 1.5 * scale)
            light = 0.16 + 0.5 * shade * (0.35 + 0.65 * rows)
            paint = ramp(np.clip(light, 0, 1), HOLLOW)
        # A thin dark line parts it from what lies behind, and it throws a shadow there.
        outside = distance_transform_edt(mask <= 0.5) / scale
        thick = 1.5 if material != "d" else 1.0
        line = np.clip((thick - outside) * scale * 0.5 + 0.5, 0, 1)
        if material != "d":
            shadow = 0.6 * gaussian_filter(moved(mask, 0.9 * scale, 1.7 * scale), 1.5 * scale)
            picture = picture * (1 - shadow[..., None])
        picture = picture * (1 - 0.88 * line[..., None]) + color(EDGE) * 0.88 * line[..., None]
        picture = picture * (1 - mask[..., None]) + paint * mask[..., None]
        drawn = np.maximum(drawn, mask)
        border = np.clip((2.1 - outside) * scale * 0.5 + 0.5, 0, 1)
        cover = np.maximum(cover, border)
    return np.concatenate([np.clip(picture, 0, 1), cover[..., None]], -1)


def shrink(picture, size):
    """A smaller copy, its colors weighed by how much each point covers."""
    step = picture.shape[0] // size
    weighed = np.concatenate([picture[..., :3] * picture[..., 3:], picture[..., 3:]], -1)
    small = weighed.reshape(size, step, size, step, 4).mean((1, 3))
    small[..., :3] /= np.maximum(small[..., 3:], 1e-6)
    return small
