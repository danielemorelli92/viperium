"""What the pictures are made of: land, walls, plants, fires and things."""

from __future__ import annotations

import math

import numpy as np
from mathutils import Euler, Matrix

from kit import (VIEW, Nodes, Vector, ball, block, card, cells, clones, curve, dice, fbm, gem, group, lamp, lit, matter, mesh, plate,
                 quads, rgb, rock, sheer, skin, sphere, spot, tube, turned)

TAU = 2 * math.pi


# ---- materials used by many pictures ---------------------------------------

def masonry(dark, mid, light, size=(1.1, 0.5), **more):
    return matter(dark, mid, light, **{"scale": 0.55, "pattern": "bricks", "size": size, "gap": size[1] * 0.07, "bump": 0.8, "rough": 0.9} | more)


def timber(dark="#1c110a", mid="#4a2f1b", light="#80572f", **more):
    return matter(dark, mid, light, **{"scale": 1.6, "stretch": (1, 1, 0.18), "bump": 0.7, "rough": 0.85} | more)


def planks(dark="#1c110a", mid="#4a2f1b", light="#80572f", size=(3.2, 0.32), **more):
    return matter(dark, mid, light, **{"scale": 1.2, "pattern": "bricks", "size": size, "gap": 0.03, "bump": 0.7, "rough": 0.85} | more)


def metal(dark="#15171a", mid="#3a3f45", light="#7d868e", rough=0.42, **more):
    return matter(dark, mid, light, **{"scale": 1.4, "metal": 0.9, "rough": rough, "bump": 0.25} | more)


def gold(rough=0.3, **more):
    return matter("#5e3a0c", "#b9802a", "#ffd577", **{"scale": 1.3, "metal": 1.0, "rough": rough, "bump": 0.2} | more)


# ---- land ------------------------------------------------------------------

def land(height, material, x=(-75, 50), y=(-32, 190), steps=(360, 260)):
    """The ground, from a function of x and y: finer near the camera."""
    return skin(lambda u, v: ((px := x[0] + (x[1] - x[0]) * u), (py := y[0] + (y[1] - y[0]) * v ** 2.2), height(px, py)), *steps, material, name="land")


def rolling(rough=0.25, hill=3.0, calm=11.0, size=16.0, seed=0, front=0.4):
    """Heights: nearly flat around the subject, hills away from it."""
    def height(x, y):
        away = np.clip((np.hypot(x * 0.75, np.maximum(y, y * -0.6)) - calm) / calm, 0, 1)
        small = fbm(np.stack([x * 0.35, y * 0.35, np.full_like(x, seed)], -1), 4) * rough
        wide = (fbm(np.stack([x / size, y / size, np.full_like(x, seed + 4.4)], -1), 4) + 0.35) * hill
        return small + away * wide * np.where(y > 0, 1.0, front)
    return height


def ridge(y, top, material, rise=0.18, seed=0, rough=0.8, peaks=(), deep=None, steps=(460, 44), sharp=0.55):
    """A line of mountains at depth y; its crest runs near `top` of the frame and passes by the peaks (across, up, half width)."""
    left, right = spot(-0.12, 0, y).x, spot(1.12, 0, y).x
    size = VIEW["tall"] * (y + VIEW["far"]) / VIEW["far"]
    foot, deep = spot(0, -0.12, y).z, deep or size * 0.5

    def shape(u, v):
        x = left + (right - left) * u
        across = -0.12 + 1.24 * u
        a = across * VIEW["aspect"]
        crest = top + rise * (fbm(np.stack([a * rough, np.full_like(a, seed * 7.7), np.zeros_like(a)], -1), 7, sharp, True) * 2.6 - 1.75)
        for at, high, wide in peaks:
            slope = np.clip(1 - np.abs(across - at) / wide, 0, 1)
            crest = np.maximum(crest, high * slope ** 0.9 + 0.05 * fbm(np.stack([a * 5, np.full_like(a, seed + at * 9), v * 0], -1), 5) * slope)
        z = foot + (spot(0, 0, y).z + crest * size - foot) * v
        fold = fbm(np.stack([a * rough * 3.4, v * 1.9 + seed, np.full_like(a, seed * 2.2)], -1), 6, 0.55, True)
        return x + (fold - 0.5) * size * 0.05, y - deep * (1 - v) ** 1.25 + (0.5 - fold) * deep * 0.55 * (1 - v * 0.6), z + (fold - 0.5) * size * 0.05 * v
    return skin(shape, *steps, material, name="ridge")


def mount(x, y, radius, tall, material, z=0.0, seed=0, steep=1.35, ribs=0.55, steps=230, squash=(1.0, 1.0), flat=0.0):
    """A mountain with ribs and gullies that run down from its top; `flat` cuts the top."""
    def shape(u, v):
        px, py = (u * 2 - 1) * 1.15, (v * 2 - 1) * 1.15
        warp = 0.16 * np.stack([fbm(np.stack([px * 2.1, py * 2.1, np.full_like(px, seed + k * 9.1)], -1), 4) for k in range(2)], -1)
        a, b = px + warp[..., 0], py + warp[..., 1]
        far = np.hypot(a, b)
        way = np.stack([a / (far + 0.06) * 1.9, b / (far + 0.06) * 1.9, far * 1.1 + seed * 3.3], -1)
        rib = fbm(way, 5, 0.55, True)
        base = np.clip(1 - far, 0, 1) ** steep
        rise = base * (1 - ribs + ribs * 1.35 * rib) + 0.05 * fbm(np.stack([px * 7, py * 7, np.full_like(px, seed)], -1), 5, 0.6) * np.clip(1.2 - far, 0, 1)
        if flat:
            rise = np.minimum(rise, flat + (rise - flat) * 0.12)
        return x + px * radius * squash[0], y + py * radius * squash[1], z + tall * rise - 0.02 * tall
    return skin(shape, steps, steps, material, name="mount")


def cliff(start, stop, top, material, bottom=-1.5, seed=0, deep=3.0, block_size=4.0, lean=0.0, steps=(150, 60), ragged=0.12):
    """A wall of rock between two points of the ground, broken in blocks."""
    (ax, ay), (bx, by) = start, stop
    length = math.hypot(bx - ax, by - ay)
    nx, ny = (by - ay) / length, -(bx - ax) / length

    def shape(u, v):
        x, y = ax + (bx - ax) * u, ay + (by - ay) * u
        z = bottom + (top - bottom) * v * (1 + ragged * fbm(np.stack([u * length / block_size * 0.6, np.full_like(u, seed), np.zeros_like(u)], -1), 4) * 2)
        place = np.stack([u * length / block_size, z / block_size * 0.8, np.full_like(u, seed * 3.3)], -1)
        near, second, chance = cells(place + 0.35 * np.stack([fbm(place * 1.7 + k, 3) for k in range(3)], -1))
        out = deep * (0.55 * (chance[..., 0] - 0.5) + 0.5 * fbm(place * 0.55, 3) - 0.35 * np.clip(0.25 - (second - near), 0, 0.25) * 4 + 0.16 * fbm(place * 3.1, 4)) - lean * v * (top - bottom)
        return x + nx * out, y + ny * out, z
    return skin(shape, *steps, material, name="cliff")


def vault(top, material, x=(-60, 40), y=(-20, 70), seed=0, spikes=3.0, many=0.22, steps=(420, 200), dome=None):
    """The roof of a cave, with stalactites; `dome` (x, y, wide, high) opens it above a place."""
    def shape(u, v):
        px, py = x[0] + (x[1] - x[0]) * u, y[0] + (y[1] - y[0]) * v ** 1.6
        place = np.stack([px * many, py * many, np.full_like(px, seed)], -1)
        near, _, chance = cells(place)
        z = top + 1.6 * fbm(place * 0.5, 4) - spikes * chance[..., 1] ** 1.5 * np.clip(1 - near / 0.42, 0, 1) ** 1.7
        if dome:
            z = z + dome[3] * np.exp(-((px - dome[0]) ** 2 + (py - dome[1]) ** 2) / dome[2] ** 2)
        return px, py, z
    return skin(shape, *steps, material, name="vault")


def boulders(places, material, seed=0, flat=0.75, **more):
    """Rocks at (x, y, size), sunk a little in the ground at z 0 or at a fourth number."""
    for index, (x, y, size, *z) in enumerate(places):
        rock(x, y, (z[0] if z else 0) + size * 0.12, (size, size * 0.85, size * flat), material, seed + index, **more)


def scree(count, x, y, size, material, seed=0, height=None, clear=0.0, level=2):
    """Many small stones over an area, away from the subject by `clear`."""
    pick = dice(seed + 70)
    kinds = [rock(0, 0, -200, 1, material, seed + k, level, 7) for k in range(5)]
    for _ in range(count):
        px, py = pick.uniform(*x), pick.uniform(*y)
        if math.hypot(px, py) < clear:
            continue
        big = size[0] + (size[1] - size[0]) * pick.random() ** 2.5
        z = float(height(np.array([px]), np.array([py]))[0]) if height else 0.0
        clones(kinds[pick.integers(5)], [(px, py, z + 200 * big + big * 0.1, pick.uniform(0, TAU), big)])


# ---- walls -----------------------------------------------------------------

def arch(wide, tall, kind="round", base=0.0, steps=14):
    """The outline of an opening, as (x, z) points."""
    half = wide / 2
    if kind == "flat":
        return [(-half, base), (-half * 0.86, base + tall), (half * 0.86, base + tall), (half, base)]
    if kind == "gothic":
        spring = base + tall - wide * 0.85
        angle = np.linspace(0, math.acos(0.5 - 0.0), steps)
        right = [(half - wide + wide * math.cos(a), spring + wide * 0.98 * math.sin(a)) for a in angle]
        right = [(x, min(z, base + tall)) for x, z in right]
        return [(half, base), *right, *[(-x, z) for x, z in reversed(right[:-1])], (-half, base)]
    spring = base + tall - half
    return [(half, base), *[(half * math.cos(a), spring + half * math.sin(a)) for a in np.linspace(0, math.pi, steps * 2)], (-half, base)]


def frame(wide, tall, x=0.0, z=0.0):
    return [(x - wide / 2, z), (x - wide / 2, z + tall), (x + wide / 2, z + tall), (x + wide / 2, z)]


def bars(x0, x1, low, high, y, material, step=0.5, radius=0.07):
    """Iron bars across an opening."""
    for x in np.linspace(x0, x1, max(2, int(abs(x1 - x0) / step) + 1)):
        tube([(x, y, low), (x, y, high)], radius, material, 7)
    for share in (0.22, 0.74):
        tube([(x0, y, low + (high - low) * share), (x1, y, low + (high - low) * share)], radius * 1.1, material, 7)


def sea(material, high=1.0, size=0.08, x=(-330, 290), y=(-112, 420), steps=(520, 300), z=0.0):
    """Water with real waves, for the open sea."""
    def swell(u, v):
        px, py = x[0] + (x[1] - x[0]) * u, y[0] + (y[1] - y[0]) * v ** 1.7
        return px, py, z + high * (fbm(np.stack([px * size, py * size * 1.8, 0 * px], -1), 5, 0.5, True) - 0.9)
    return skin(swell, *steps, material, name="sea")


def merlons(x0, x1, z, material, y=0.0, size=(0.7, 0.6, 0.8), gap=0.6, seed=0):
    count = max(1, int((abs(x1 - x0) + gap) / (size[0] + gap)))
    step = (x1 - x0) / count
    for k in range(count):
        block(x0 + step * (k + 0.5), y, z, size, material, 0.12, seed + k, cuts=4)


def wall(x, y, wide, tall, material, deep=1.2, holes=(), z=0.0, turn=0.0, crown=True, seed=0):
    """A straight wall with openings and battlements."""
    with group(x, y, z, turn):
        plate(frame(wide, tall), holes, deep, material, 0.05)
        if crown:
            plate(frame(wide + 0.1, 0.35, 0, tall - 0.5), (), deep + 0.35, material, 0.05)
            merlons(-wide / 2 + 0.1, wide / 2 - 0.1, tall, material, -deep / 2 + 0.3, seed=seed)


def window(x, y, z, wide, tall, light, border=None, kind="gothic", turn=0.0, power=0):
    """An opening with light behind it."""
    with group(x, y, z, turn):
        plate(arch(wide, tall, kind), (), 0.06, light, 0.01)
        if border:
            plate(arch(wide * 1.45, tall * 1.22, kind, -tall * 0.06), [arch(wide, tall, kind)], 0.3, border, 0.02, y=-0.06)
        if power:
            lamp(0, -0.8, tall * 0.5, "#ffb050", power, 0.3)


def tower(x, y, radius, tall, stone, roof=None, kind="cone", high=None, light=None, windows=(), z=0.0, sides=None, taper=0.94, seed=0, crown=True, turn=0.0):
    """A round tower, or one with `sides`; windows are (angle, height) seen from the front."""
    with group(x, y, z, turn):
        skirt = [(radius * 1.18, -1), (radius * 1.14, tall * 0.05), (radius, tall * 0.14)]
        turned([*skirt, *[(radius * (1 - (1 - taper) * t), tall * (0.14 + 0.86 * t)) for t in np.linspace(0.1, 1, 9)]], stone, 48, sides=sides)
        r = radius * taper
        if crown:
            turned([(r, tall - radius * 0.5), (r * 1.22, tall - radius * 0.12), (r * 1.22, tall + radius * 0.25), (r * 0.9, tall + radius * 0.25), (r * 0.9, tall)], stone, 48, sides=sides)
            if kind == "flat" or roof is None:
                count = max(6, int(TAU * r * 1.1 / 1.25))
                for k in range(count):
                    a = TAU * k / count
                    block(r * 1.08 * math.cos(a), r * 1.08 * math.sin(a), tall + radius * 0.25, (0.62, 0.42, 0.75), stone, 0.1, seed + k, a + math.pi / 2, cuts=4)
        if roof is not None and kind == "cone":
            high = high or radius * 2.6
            turned([(r * 1.36, tall + radius * 0.12), (r * 1.3, tall + radius * 0.2), *[(r * 1.3 * (1 - t) ** 1.12, tall + radius * 0.2 + high * t) for t in np.linspace(0.08, 1, 12)]], roof, 40, sides=sides)
            tube([(0, 0, tall + high), (0, 0, tall + high * 1.16 + radius * 0.2)], 0.07, roof, 6)
        elif roof is not None and kind == "dome":
            high = high or radius * 1.5
            turned(curve([(r * 1.2, tall + radius * 0.15), (r * 1.42, tall + radius * 0.2 + high * 0.28), (r * 1.1, tall + high * 0.72), (r * 0.3, tall + high * 1.05), (0.03, tall + high * 1.55)], 7), roof, 48)
        for angle, up in windows:
            a = angle - math.pi / 2
            far = radius * (1 - (1 - taper) * up) * 1.01
            window(far * math.cos(a), far * math.sin(a), tall * up, radius * 0.24, radius * 0.62, light, stone, turn=angle)


def stairs(x, y, z, wide, rise, run, count, material, seed=0, turn=0.0):
    """Steps that climb away from the camera."""
    with group(x, y, z, turn):
        for k in range(count):
            block(0, run * (k + 0.5) + run * (count - k) / 2 - run / 2, rise * k, (wide, run * (count - k), rise * 1.02), material, 0.05, seed + k, cuts=5)


def column(x, y, radius, tall, material, z=0.0, broken=False, flutes=0, seed=0, square=False, lean=0.0):
    """A column with base and capital, or what is left of it."""
    with group(x, y, z, lean=lean):
        block(0, 0, 0, (radius * 3, radius * 3, radius * 0.6), material, 0.06, seed, cuts=5)
        shaft = np.linspace(radius * 0.6, tall - (0 if broken else radius * 1.0), 16)
        around = 48
        angle = np.linspace(0, TAU, around, endpoint=False)
        rings = []
        for h in shaft:
            r = radius * (1.0 - 0.12 * (h / tall) ** 1.5) * np.ones(around)
            if flutes:
                r = r * (1 - 0.055 * np.abs(np.sin(angle * flutes / 2)))
            top = h
            if broken and h == shaft[-1]:
                top = h + radius * 1.6 * fbm(np.stack([np.cos(angle) * 1.2, np.sin(angle) * 1.2, np.full(around, seed * 2.1)], -1), 3)
            rings.append(np.stack([r * np.cos(angle), r * np.sin(angle), np.broadcast_to(top, around)], -1))
        points = np.concatenate([*rings, [[0, 0, shaft[-1] - 0.05]] * around])
        mesh(points, quads(around, len(shaft), True), material)
        turned([(radius * 1.42, radius * 0.55), (radius * 1.42, radius * 0.85), (radius * 1.12, radius * 1.05), (radius, radius * 1.1)], material, 40)
        if not broken:
            turned([(radius * 0.86, tall - radius * 1.1), (radius * 1.02, tall - radius * 0.95), (radius * 1.34, tall - radius * 0.55), (radius * 1.34, tall - radius * 0.4)], material, 40)
            block(0, 0, tall - radius * 0.42, (radius * 2.9, radius * 2.9, radius * 0.45), material, 0.04, seed + 1, cuts=4)


def pyramid(x, y, wide, levels, tall, material, z=0.0, stair=None, shrink=0.62, top=None, seed=0):
    """Steps of stone, each smaller, with a stairway up the front."""
    with group(x, y, z):
        step = tall / levels
        for k in range(levels):
            size = wide * (1 - (1 - shrink) * k / max(1, levels - 1) * 1.0)
            block(0, 0, step * k, (size, size, step * 1.01), material, 0.05, seed + k, taper=0.93, cuts=14)
            block(0, 0, step * (k + 1) - step * 0.14, (size * 0.97, size * 0.97, step * 0.2), material, 0.05, seed + 20 + k, cuts=14)
        if stair:
            count = levels * 5
            front, back = wide * 0.62, wide * shrink / 2 * 0.93
            for k in range(count):
                t = k / count
                block(0, -(front + (back - front) * t) + 0.4, 0, (stair, 0.9 * wide / 14 + 0.4, tall * (k + 1) / count), material, 0.03, seed + 40 + k, cuts=4)
            for side in (-1, 1):
                points = [(front, 0), (back, tall), (back - 0.8, tall), (back - 0.8, 0)]
                rail = plate([(-a, b) for a, b in points], (), wide * 0.035, material, 0.03)
                rail.matrix_world = rail.matrix_world.Translation((side * stair * 0.58, 0, 0)) @ rail.matrix_world.Rotation(math.pi / 2, 4, "Z")


def house(x, y, wide, deep, tall, plaster, roof, beam, z=0.0, turn=0.0, light=None, pitch=1.0, seed=0, chimney=True, jut=0.25):
    """A house with timber frames, a steep roof and lit windows."""
    pick = dice(seed + 300)
    with group(x, y, z, turn):
        block(0, 0, -1, (wide * 0.94, deep * 0.94, tall * 0.5 + 1), plaster)
        block(0, 0, tall * 0.5, (wide, deep, tall * 0.5), plaster)
        peak = wide * 0.5 * pitch * 1.25
        plate([(-wide / 2, tall), (0, tall + peak), (wide / 2, tall)], (), deep * 0.98, plaster, 0.01)
        for side in (-1, 1):
            length = math.hypot(wide / 2 + jut, peak * (1 + jut * 2 / wide))
            sheet = block(0, 0, 0, (0.22, deep + 0.9, length), roof, bevel=0.03)
            lean = math.atan2(wide / 2 + jut, peak * (1 + jut * 2 / wide))
            sheet.matrix_world = sheet.matrix_world.Translation((side * (wide / 2 + jut), 0, tall - peak * jut * 2 / wide)) @ sheet.matrix_world.Rotation(-side * lean, 4, "Y")
        front = -deep / 2 - 0.05
        for a in np.linspace(-wide / 2, wide / 2, max(3, int(wide / 1.4) + 1)):
            tube([(a, front, 0 if abs(abs(a) - wide / 2) < 0.01 else tall * 0.5), (a, front, tall)], 0.11, beam, 5)
        for h in (tall * 0.5, tall):
            tube([(-wide / 2 - 0.1, front, h), (wide / 2 + 0.1, front, h)], 0.13, beam, 5)
        for side in (-1, 1):
            tube([(side * wide / 2, front - 0.05, tall), (0, front - 0.05, tall + peak)], 0.12, beam, 5)
        tube([(0, front, tall), (0, front, tall + peak * 0.9)], 0.1, beam, 5)
        if light is not None:
            for a in np.linspace(-wide * 0.3, wide * 0.3, max(2, int(wide / 1.8))):
                if pick.random() < 0.8:
                    block(a, front, tall * 0.62, (0.5, 0.08, tall * 0.2), light, bevel=0.01)
            block(wide * 0.16, front - 0.02, 0, (0.85, 0.1, tall * 0.33), beam)
        if chimney:
            block(wide * 0.28, deep * 0.1, tall, (0.7, 0.7, peak * 1.05), plaster, 0.1, seed)


def hut(x, y, radius, tall, skin_of, roof, pole, z=0.0, turn=0.0, seed=0, light=None, spikes=True):
    """A round hut of hides under a heavy roof, with horns above its door."""
    with group(x, y, z, turn):
        turned([(radius, -0.6), (radius * 1.05, tall * 0.2), (radius * 0.95, tall * 0.55)], skin_of, 40, wobble=0.06, seed=seed)
        turned([(radius * 1.45, tall * 0.42), (radius * 1.4, tall * 0.5), (radius * 1.0, tall * 0.66), (radius * 0.55, tall * 0.84), (radius * 0.16, tall), (0.01, tall * 1.02)], roof, 40, wobble=0.1, seed=seed + 1)
        for k in range(9):
            a = TAU * k / 9 + 0.2
            tube([(radius * 1.5 * math.cos(a), radius * 1.5 * math.sin(a), tall * 0.38), (radius * 0.1 * math.cos(a), radius * 0.1 * math.sin(a), tall * 1.04), (-radius * 0.18 * math.cos(a), -radius * 0.18 * math.sin(a), tall * 1.18)], [0.09, 0.07, 0.03], pole, 6)
        if light is not None:
            plate(arch(radius * 0.8, tall * 0.42), (), 0.1, light, 0.02, y=-radius * 1.03)
            lamp(0, -radius * 1.7, tall * 0.25, "#ff9a40", radius * 45, 0.3)
        if spikes:
            for side in (-1, 1):
                horn(side * radius * 0.5, -radius * 1.08, 0, tall * 0.62, 0.16, pole, side * 0.5)


def tent(x, y, radius, tall, hide, pole, z=0.0, turn=0.0, seed=0, light=0.0, band=None):
    """A tent of hides on poles, open at the front."""
    pick = dice(seed)
    with group(x, y, z, turn):
        def shape(u, v, grow=1.0):
            gap = 0.3 * (1 - v) ** 1.2
            a = -math.pi / 2 + gap + (TAU - 2 * gap) * u
            r = radius * grow * ((1 - v) ** 0.93 * (0.94 + 0.07 * (1 - np.abs(np.sin(a * 5)))) + 0.05) * (1 + 0.04 * fbm(np.stack([np.cos(a) * 1.5, np.sin(a) * 1.5, v * 3 + seed], -1), 3))
            return r * np.cos(a), r * np.sin(a), tall * v
        skin(shape, 90, 34, hide)
        if band is not None:
            for low, high in ((0.14, 0.21), (0.6, 0.66)):
                skin(lambda u, v, low=low, high=high: shape(u, low + (high - low) * v, 1.03), 90, 3, band)
        for k in range(9):
            a = TAU * k / 9 + 0.35
            lean = pick.uniform(0.9, 1.3)
            tube([(math.cos(a) * radius * 0.9, math.sin(a) * radius * 0.9, 0), (-math.cos(a) * radius * 0.24 * lean, -math.sin(a) * radius * 0.24 * lean, tall * (1.2 + 0.06 * lean))], [0.055, 0.03], pole, 6)
        if light:
            lamp(0, 0, tall * 0.32, "#ff9238", light, 0.3)


def horn(x, y, z, tall, radius, material, lean=0.0, turn=0.0, hook=0.25, steps=12):
    """A curved spike, thinner towards its tip: horns, tusks, thorns."""
    t = np.linspace(0, 1, steps)
    path = np.stack([lean * tall * t + hook * tall * np.sin(t * math.pi) * np.sign(-lean or 1), np.zeros(steps), tall * t], -1)
    c, s = math.cos(turn), math.sin(turn)
    path = path @ np.array([[c, s, 0], [-s, c, 0], [0, 0, 1]]) + (x, y, z)
    return tube(path, radius * (1 - t) ** 0.8 + 0.004, material, 9, 0.12, x + y)


def palisade(places, tall, material, radius=0.2, seed=0, gap=1.0, z=None):
    """Sharp logs along a line of points."""
    pick = dice(seed + 40)
    line = curve([(*p, 0) if len(p) == 2 else p for p in places], 20)
    length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    for at in np.arange(0, length[-1], radius * 1.9 * gap):
        x, y, h = (np.interp(at, length, line[:, k]) for k in range(3))
        up, r = tall * pick.uniform(0.86, 1.14), radius * pick.uniform(0.85, 1.15)
        lean = pick.normal(0, 0.03, 2)
        tube([(x, y, h - 0.4), (x + lean[0] * up, y + lean[1] * up, h + up * 0.8), (x + lean[0] * up, y + lean[1] * up, h + up)], [r, r * 0.9, 0.012], material, 7, 0.1, at)


def beam(a, b, radius, material, wobble=0.12, seed=0):
    return tube(np.linspace(np.asarray(a, float), np.asarray(b, float), 8), radius, material, 8, wobble, seed)


def rope(a, b, slack, radius, material, steps=16):
    t = np.linspace(0, 1, steps)[:, None]
    line = np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
    line[:, 2] -= slack * 4 * (t * (1 - t))[:, 0]
    return tube(line, radius, material, 6)


def chain(a, b, slack, material, size=0.16):
    """Links of iron between two points."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    count = max(3, int(np.linalg.norm(b - a) / (size * 1.35)))
    for k in range(count):
        t = (k + 0.5) / count
        p = a * (1 - t) + b * t - (0, 0, slack * 4 * t * (1 - t))
        way = b - a + (0, 0, -slack * 4 * (1 - 2 * t))
        turn = Vector(way).to_track_quat("X", "Z").to_matrix().to_4x4()
        angle = np.linspace(0, TAU, 12)
        ring = np.stack([size * 0.95 * np.cos(angle), size * 0.55 * np.sin(angle) * (k % 2), size * 0.55 * np.sin(angle) * (1 - k % 2)], -1)
        tube([Vector(p) + turn @ Vector(q) for q in ring], size * 0.18, material, 6, caps=False)


def pole_banner(x, y, tall, wide, long, fabric, wood, z=0.0, turn=0.0, wind=0.12, seed=0, tail=0.16, tip=None):
    """A banner that hangs from a crossbar on a pole."""
    with group(x, y, z, turn):
        tube([(0, 0, -0.3), (0, 0, tall)], [0.09, 0.06], wood, 8)
        tube([(-wide * 0.6, -0.1, tall * 0.94), (wide * 0.6, -0.1, tall * 0.94)], 0.055, wood, 8)
        if tip is not None:
            turned([(0.001, tall + 0.62), (0.13, tall + 0.18), (0.05, tall), (0.09, tall - 0.08)], tip, 12)
        drape(0, -0.16, tall * 0.94, wide, long, fabric, wind, seed, tail)


def drape(x, y, z, wide, long, fabric, wind=0.12, seed=0, tail=0.16, waves=2.4, turn=0.0):
    """Hanging cloth with a swallow tail, its top at z."""
    def shape(u, v):
        drop = long * v * (1 - tail * (1 - np.abs(2 * u - 1)))
        fold = 0.07 * wide * np.sin(u * waves * TAU + v * 2 + seed) * (0.3 + v)
        px, py = (u - 0.5) * wide + wind * long * v * v, fold - wind * long * 0.4 * v
        c, s = math.cos(turn), math.sin(turn)
        return x + px * c - py * s, y + px * s + py * c, z - drop
    thing = skin(lambda u, v: shape(u, 1 - v), 36, 44, fabric)
    return thing


# ---- plants ----------------------------------------------------------------

def _leaves(centers, spread, count, size, pick, flat=0.75):
    """Points and faces of many small leaves around some places."""
    centers = np.asarray(centers, float)
    owner = pick.integers(len(centers), size=count)
    away = pick.normal(size=(count, 3))
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    root = centers[owner] + away * (pick.random((count, 1)) ** 0.45) * np.broadcast_to(np.asarray(spread, float), (len(centers), 3) if np.ndim(spread) > 1 else (3,))[owner if np.ndim(spread) > 1 else slice(None)] * (1, 1, flat)
    way = away + pick.normal(size=(count, 3)) * 0.55 - (0, 0, 0.25)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    side = np.cross(way, pick.normal(size=(count, 3)))
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    long = size * pick.uniform(0.6, 1.4, (count, 1))
    points = np.stack([root, root + way * long * 0.5 + side * long * 0.32, root + way * long, root + way * long * 0.5 - side * long * 0.32], 1)
    return points.reshape(-1, 3), np.arange(count * 4).reshape(-1, 4)


def foliage(dark, mid, light, soft=0.0, glow=None):
    """Leaves, brighter towards the light, each a little different."""
    n = Nodes()
    chance = n.add("NewGeometry", out="Random Per Island")
    place = n.add("NewGeometry", out="Position")
    value = n.plus(n.times(chance, 0.55), n.times(n.span(n.noise(place, 0.35, 3.0), 0.3, 0.7), 0.45))
    color = n.ramp(value, (0.05, dark), (0.5, mid), (0.95, light))
    diffuse = n.add("BsdfDiffuse", {"Color": color})
    through = n.add("BsdfTranslucent", {"Color": n.mix(0.35, color, rgb(light))})
    shader = n.add("MixShader", {0: 0.42, 1: diffuse, 2: through})
    if glow:
        shader = n.add("AddShader", {0: shader, 1: n.shine(rgb(glow[0]), n.times(n.math("POWER", chance, 3.0), glow[1]))})
    return n.finish(shader)


def pine_shape(tall, bark, needles, seed=0, snow=None, layers=17):
    """A pine at 0, 0: returns its parts, to be cloned."""
    pick = dice(seed + 500)
    parts = [tube([(0, 0, -0.3), (0, 0, tall)], [tall * 0.024, tall * 0.004], bark, 7)]
    points, faces, top_points, top_faces = [], [], [], []
    for layer in range(layers):
        t = layer / layers
        z, wide = tall * (0.12 + 0.86 * t), tall * 0.21 * (1 - t) ** 0.9 + tall * 0.012
        for k in range(int(17 - 9 * t)):
            a = TAU * (k + pick.random() * 0.8) / int(17 - 9 * t) + layer
            long = wide * pick.uniform(0.7, 1.25)
            out, side = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
            start = len(points)
            u = np.linspace(0, 1, 7)
            for s, share in enumerate(u):
                middle = np.array([0, 0, z]) + out * long * share - np.array([0, 0, long * 0.46 * share ** 1.35])
                half = long * 0.23 * math.sin(math.pi * (0.1 + 0.88 * share)) * (1 if s % 2 else 0.55)
                points += [middle - side * half - (0, 0, half * 0.6), middle + (0, 0, half * 0.12), middle + side * half - (0, 0, half * 0.6)]
            for s in range(6):
                b = start + s * 3
                faces += [(b, b + 1, b + 4, b + 3), (b + 1, b + 2, b + 5, b + 4)]
                if snow is not None and pick.random() < 0.72:
                    c = len(top_points)
                    top_points += [np.asarray(points[b + j]) * (1, 1, 1) + (0, 0, 0.05 * tall / 8) for j in (0, 1, 4, 3, 2, 5)]
                    top_faces += [(c, c + 1, c + 2, c + 3), (c + 1, c + 4, c + 5, c + 2)]
    parts.append(mesh(points, np.array(faces), needles, False))
    if snow is not None:
        parts.append(mesh(top_points, np.array(top_faces), snow, False))
    return parts


def forest(places, tall, bark, needles, seed=0, snow=None, kinds=4, height=None):
    """Pines at (x, y) or (x, y, size), from a few shapes."""
    pick = dice(seed + 900)
    shapes = []
    for k in range(kinds):
        with group(0, 0, -500):
            shapes.append(pine_shape(tall, bark, needles, seed + k, snow))
    for place in places:
        x, y = place[:2]
        size = (place[2] if len(place) > 2 else 1.0) * pick.uniform(0.82, 1.18)
        z = float(height(np.array([float(x)]), np.array([float(y)]))[0]) if height else 0.0
        turn = pick.uniform(0, TAU)
        for part in shapes[pick.integers(kinds)]:
            clones(part, [(x, y, z + 500 * size - 0.1, turn, size)])


def scatter(count, x, y, seed=0, clear=((0, 0, 6),), size=(0.8, 1.2)):
    """Random places over an area, away from some circles (x, y, radius)."""
    pick = dice(seed + 33)
    found = []
    while len(found) < count:
        px, py = pick.uniform(*x), pick.uniform(*y)
        if all(math.hypot(px - a, py - b) > r for a, b, r in clear):
            found.append((px, py, pick.uniform(*size)))
    return found


def scatter_xy(count, x, y, seed=0, clear=((0, 0, 6),)):
    return [place[:2] for place in scatter(count, x, y, seed, clear)]


def tree(x, y, tall, bark, leaves=None, z=0.0, seed=0, thick=0.05, bend=0.25, crown=0.42, dense=9000, leaf=0.32, levels=4, spread=0.75, roots=5, turn=0.0, start=0.38, flat=0.7):
    """A tree grown branch by branch; without leaves it is a dead one. Returns the tips of its branches."""
    pick = dice(seed + 1500)
    tips = []
    with group(x, y, z, turn):
        def grow(root, way, long, radius, level):
            steps = 9 if level == 0 else 6
            path, here, side = [np.array(root)], np.array(root, float), pick.normal(size=3) * (bend if level else bend * 0.6)
            way = np.array(way, float)
            for s in range(steps):
                way = way + side / steps + pick.normal(size=3) * 0.09 * (1 + level * 0.6) + (0, 0, 0.05 if level else 0.0)
                way /= np.linalg.norm(way)
                here = here + way * long / steps
                path.append(here)
            t = np.linspace(0, 1, steps + 1)
            thin = radius * (1 - t * (0.45 if level < levels - 1 else 0.85))
            if level == 0:
                thin = thin * (1 + 0.9 * np.exp(-t * 9))
            tube(curve(path, 3), thin, bark, 12 if level == 0 else 7 if level < 3 else 5, 0.25 if level < 2 else 0.0, seed + level)
            if level == levels - 1:
                tips.append(here)
                return
            many = pick.integers(3, 5) if level else pick.integers(4, 7)
            for k in range(many):
                at = start + (1 - start) * (k + pick.random()) / many if level == 0 else 0.45 + 0.55 * (k + pick.random()) / many
                index = min(steps, int(at * steps))
                a = TAU * (k * 0.382 + pick.random() * 0.2)
                out = np.array([math.cos(a), math.sin(a), 0.0])
                ahead = path[index] - path[max(0, index - 1)]
                ahead = ahead / max(np.linalg.norm(ahead), 1e-6)
                grow(path[index], ahead * (1 - spread) + out * spread + (0, 0, 0.22), long * pick.uniform(0.5, 0.72) * (crown / 0.42 if level == 0 else 1), thin[index] * 0.62, level + 1)
        grow((0, 0, -0.2), (0, 0, 1), tall * 0.72, tall * thick, 0)
        for k in range(roots):
            a = TAU * (k + pick.random() * 0.5) / roots
            r = tall * thick
            tube(curve([(0, 0, r * 2.4), (math.cos(a) * r * 1.6, math.sin(a) * r * 1.6, r * 0.8), (math.cos(a) * r * 4.2, math.sin(a) * r * 4.2, -r * 0.25)], 5), [r * 0.62, r * 0.5, r * 0.12], bark, 8, 0.2, seed + k)
        if leaves is not None:
            points, faces = _leaves(tips, (tall * 0.13, tall * 0.13, tall * 0.13 * flat / 0.75), dense, leaf, pick)
            mesh(points, faces, leaves, False, name="leaves")
    return tips


def bush(places, leaves, size=1.0, count=700, leaf=0.22, seed=0):
    """Low clumps of leaves at (x, y, z)."""
    pick = dice(seed + 77)
    points, faces = _leaves(places, (size, size, size * 0.7), count * len(places), leaf, pick)
    points[:, 2] = np.maximum(points[:, 2], -0.1)
    mesh(points, faces, leaves, False, name="bush")


def grass(count, x, y, tall, material, height=None, seed=0, clear=(), patch=0.35, wide=0.03, bend=0.45):
    """Blades of grass over an area, in patches."""
    pick = dice(seed + 21)
    px, py = pick.uniform(*x, count), pick.uniform(*y, count)
    keep = fbm(np.stack([px * 0.22, py * 0.22, np.full(count, seed * 1.7)], -1), 3) > patch - 0.5
    for a, b, r in clear:
        keep &= np.hypot(px - a, py - b) > r
    px, py = px[keep], py[keep]
    count = len(px)
    pz = height(px, py) if height else np.zeros(count)
    long, a = tall * pick.uniform(0.5, 1.4, count), pick.uniform(0, TAU, count)
    side, out = np.stack([np.cos(a), np.sin(a), np.zeros(count)], -1), np.stack([-np.sin(a), np.cos(a), np.zeros(count)], -1)
    root, up = np.stack([px, py, pz - 0.03], -1), np.array([0, 0, 1.0])
    half = side * (wide * pick.uniform(0.7, 1.3, count))[:, None]
    over = out * (long * bend * pick.uniform(0.2, 1.2, count))[:, None]
    middle, tip = root + over * 0.35 + up * (long * 0.6)[:, None], root + over + up * long[:, None]
    points = np.stack([root - half, root + half, middle + half * 0.7, middle - half * 0.7, tip], 1).reshape(-1, 3)
    base = np.arange(count)[:, None] * 5
    mesh(points, [f for b in base[:, 0].tolist() for f in ((b, b + 1, b + 2, b + 3), (b + 3, b + 2, b + 4))], material, False, name="grass")


def palm(x, y, tall, bark, leaves, z=0.0, seed=0, lean=0.18, fronds=13):
    """A palm: a leaning trunk and long drooping leaves."""
    pick = dice(seed + 610)
    a = pick.uniform(0, TAU)
    t = np.linspace(0, 1, 10)
    path = np.stack([math.cos(a) * lean * tall * t ** 1.7, math.sin(a) * lean * tall * t ** 1.7, tall * t], -1) + (x, y, z)
    tube(path, tall * (0.042 - 0.018 * t), bark, 9, 0.12, seed)
    points, faces = [], []
    for k in range(fronds):
        b, long = TAU * k / fronds + pick.uniform(-0.15, 0.15), tall * pick.uniform(0.36, 0.52)
        out, side, lift = np.array([math.cos(b), math.sin(b), 0]), np.array([-math.sin(b), math.cos(b), 0]), pick.uniform(0.15, 0.7)
        u = np.linspace(0, 1, 13)
        spine = path[-1] + out * (long * u)[:, None] + np.array([0, 0, 1]) * (long * (lift * u - (lift + 0.62) * u ** 2))[:, None]
        for s in range(12):
            half = long * 0.16 * math.sin(math.pi * (0.08 + 0.9 * u[s])) ** 0.7
            for sign in (-1, 1):
                start = len(points)
                points += [spine[s], spine[s] + (spine[s + 1] - spine[s]) * 0.72, spine[s] + sign * side * half + out * half * 0.55 - (0, 0, half * 0.42)]
                faces.append((start, start + 1, start + 2))
    mesh(points, faces, leaves, False, name="palm")


def mushroom(x, y, tall, radius, cap, stem, z=0.0, seed=0, lean=0.0, light=0.0, color="#7dffd0"):
    with group(x, y, z, lean=lean):
        turned([(radius * 0.34, -0.1), (radius * 0.24, tall * 0.3), (radius * 0.2, tall * 0.8), (radius * 0.3, tall)], stem, 16, wobble=0.1, seed=seed)
        turned(curve([(0.01, tall * 0.94), (radius * 0.7, tall * 0.9), (radius, tall * 0.92), (radius * 0.92, tall * 1.02), (radius * 0.55, tall * 1.02 + radius * 0.42), (0.01, tall * 1.02 + radius * 0.58)], 5), cap, 28, wobble=0.08, seed=seed)
        if light:
            lamp(0, -radius * 0.6, tall * 0.75, color, light, 0.2)


def vines(places, material, leaves=None, seed=0, radius=0.035, sway=0.5):
    """Hanging stems from (x, y, z) down by a length, with leaves on them."""
    pick = dice(seed + 88)
    spots = []
    for x, y, z, long in places:
        t = np.linspace(0, 1, 12)
        path = np.stack([x + sway * np.sin(t * 3 + x) * t * pick.uniform(-1, 1), y + sway * 0.5 * np.sin(t * 4) * t, z - long * t], -1)
        tube(path, radius * (1.1 - t * 0.7), material, 5)
        spots.extend(path[2:].tolist())
    if leaves is not None:
        points, faces = _leaves(spots, (0.18, 0.18, 0.22), 14 * len(spots), 0.2, pick)
        mesh(points, faces, leaves, False)


def thorn(knots, radius, material, spikes=16, long=1.2, seed=0, spike=None):
    """A giant stem of thorns along knots."""
    pick = dice(seed + 52)
    path = curve(knots, 12)
    t = np.linspace(0, 1, len(path))
    tube(path, radius * (1 - 0.8 * t ** 1.6), material, 14, 0.22, seed)
    along = np.gradient(path, axis=0)
    for k in range(spikes):
        index = int((k + pick.random()) / spikes * (len(path) - 2))
        way = along[index] / np.linalg.norm(along[index])
        out = np.cross(way, pick.normal(size=3))
        out /= np.linalg.norm(out)
        size = long * (1 - 0.6 * t[index]) * pick.uniform(0.6, 1.2)
        root = path[index] + out * radius * (1 - 0.8 * t[index] ** 1.6) * 0.7
        s = np.linspace(0, 1, 7)[:, None]
        tube(root + out * size * s + way * size * 0.45 * s ** 2, radius * 0.36 * (1 - s[:, 0]) + 0.004, spike or material, 7)


def crystal(x, y, tall, radius, material, z=0.0, lean=0.0, turn=0.0, sides=6, seed=0):
    pick = dice(seed + 5)
    with group(x, y, z, turn, lean=lean):
        a = np.linspace(0, TAU, sides, endpoint=False) + pick.random()
        r = radius * pick.uniform(0.8, 1.15, sides)
        off = pick.normal(size=2) * radius * 0.25
        rings = [np.stack([r * f * np.cos(a), r * f * np.sin(a), np.full(sides, h)], -1) for f, h in ((0.78, -0.3), (1.0, tall * 0.45), (0.92, tall * 0.74))]
        rings.append(np.tile([[off[0], off[1], tall]], (sides, 1)))
        mesh(np.concatenate(rings), quads(sides, 3, True), material, False)


def crystals(x, y, tall, material, count=7, z=0.0, seed=0, spread=0.9):
    """A cluster that opens from one root."""
    pick = dice(seed + 14)
    for k in range(count):
        a, far = pick.uniform(0, TAU), pick.random() ** 0.7 * spread if k else 0
        size = tall * (1 if k == 0 else pick.uniform(0.35, 0.75))
        crystal(x + math.cos(a) * far * tall * 0.3, y + math.sin(a) * far * tall * 0.3, size, size * pick.uniform(0.11, 0.17), material, z, far * 0.55, a, seed=seed + k)


# ---- fire, smoke and light -------------------------------------------------

def _fire(seed, stops, strength):
    def shape(n, x, y):
        place = n.add("CombineXYZ", {0: n.times(x, 0.9), 1: n.times(y, 1.7), 2: seed * 3.7})
        sway = n.times(n.math("SUBTRACT", n.noise(place, 1.5, 3.0, 0.6), 0.5), n.math("POWER", y, 0.7), 2.1)
        x = n.math("ABSOLUTE", n.plus(x, sway))
        wide = n.times(n.math("POWER", n.math("SUBTRACT", 1.0, y, clamp=True), 0.85), n.math("POWER", n.plus(y, 0.05), 0.22), 0.72)
        core = n.math("SUBTRACT", 1.0, n.math("DIVIDE", x, n.math("MAXIMUM", wide, 0.001)), clamp=True)
        lick = n.span(n.noise(n.add("CombineXYZ", {0: n.times(x, 2.2), 1: n.times(y, 1.4), 2: seed * 9.1}), 2.6, 4.0, 0.6, 0.8), n.span(y, 0, 1, 0.1, 0.55), n.span(y, 0, 1, 0.4, 0.75))
        return n.times(n.math("POWER", core, 0.75), n.math("SUBTRACT", 1.35, n.times(y, 0.6)), lick, n.span(y, 0.0, 0.06))
    n = Nodes()
    uv = n.add("SeparateXYZ", {0: n.add("TexCoord", out="UV")}, out=None).outputs
    heat = shape(n, n.span(uv[0], 0, 1, -1, 1), uv[1])
    color = n.ramp(heat, *stops)
    path = n.add("LightPath", out=None).outputs
    seen = n.math("MAXIMUM", path["Is Camera Ray"], path["Is Glossy Ray"])
    shader = n.add("AddShader", {0: n.shine(color, n.times(seen, strength)), 1: n.add("BsdfTransparent")})
    n.tree.links.new(shader, n.add("OutputMaterial", out=None).inputs["Surface"])
    return n.material


FIRE = ((0.0, "#000000"), (0.16, "#5a1002"), (0.42, "#ff4a06"), (0.7, "#ffa21e"), (1.0, "#fff0b0"))
FEL = ((0.0, "#000000"), (0.16, "#04300c"), (0.42, "#1fae2a"), (0.7, "#7dff52"), (1.0, "#f2ffc8"))
FROST = ((0.0, "#000000"), (0.16, "#06203c"), (0.42, "#1f7ad0"), (0.7, "#7ad4ff"), (1.0, "#f0fcff"))
VIOLET = ((0.0, "#000000"), (0.16, "#22063c"), (0.42, "#8a2be0"), (0.7, "#d48cff"), (1.0, "#fff0ff"))


def fire(x, y, z, tall, wide=None, seed=0, power=0.0, colors=FIRE, color="#ff8a30", strength=3.2, cards=3, lean=0.0):
    """Flames, with the light they give around."""
    wide = wide or tall * 0.8
    pick = dice(seed + 3)
    for k in range(cards):
        size = 1 if k == 0 else pick.uniform(0.55, 0.85)
        card(x + (0 if k == 0 else pick.uniform(-0.3, 0.3) * wide), y - 0.05 * k, z, wide * size, tall * size, _fire(seed + k * 1.3, colors, strength), lean=lean)
    if power:
        lamp(x, y - wide * 0.3, z + tall * 0.45, color, power, wide * 0.4)


def torch(x, y, z, material, seed=0, power=60.0, size=0.55, colors=FIRE, color="#ff8a30", stand=0.0):
    """A torch: on a wall, or on a post as tall as `stand`."""
    if stand:
        tube([(x, y, z - stand), (x, y, z)], [0.07, 0.055], material, 7)
    else:
        tube([(x, y + 0.35, z - 0.42), (x, y, z)], [0.045, 0.06], material, 7)
    turned([(0.06, z - 0.1), (0.13, z), (0.15, z + 0.12), (0.1, z + 0.12)], material, 12, x, y)
    fire(x, y, z + 0.08, size * 1.7, size * 1.1, seed, power, colors, color, cards=2)


def bowl(x, y, z, material, seed=0, power=160.0, size=1.0, colors=FIRE, color="#ff8a30", tall=1.6):
    """A brazier on its foot."""
    turned(np.array(curve([(0.42, 0), (0.42, 0.08), (0.12, 0.2), (0.08, tall * 0.55), (0.12, tall * 0.8), (0.4, tall * 0.92), (0.56, tall * 1.12), (0.5, tall * 1.13), (0.02, tall)], 4)) * size, material, 24, x, y, z)
    fire(x, y, z + tall * size * 1.02, 1.5 * size, 1.15 * size, seed, power, colors, color)


def lantern(x, y, z, material, light, power=40.0, size=0.3, color="#ffb050", hang=0.0):
    """A small lamp, hanging from above by `hang` when it is given."""
    turned([(0.01, z + size * 1.9), (size * 0.75, z + size * 1.3), (size * 0.75, z + size * 1.2), (size * 0.5, z + size * 1.2)], material, 8, x, y, smooth=False)
    turned([(size * 0.45, z), (size * 0.55, z + size * 0.6), (size * 0.45, z + size * 1.2)], light, 8, x, y, smooth=False)
    turned([(0.01, z - size * 0.15), (size * 0.65, z - size * 0.1), (size * 0.65, z), (size * 0.4, z)], material, 8, x, y, smooth=False)
    if hang:
        tube([(x, y, z + size * 1.8), (x, y, z + size * 1.8 + hang)], 0.018, material, 5)
    if power:
        lamp(x, y - size * 1.2, z + size * 0.6, color, power, size * 0.5)


def candle(x, y, z, tall, wax, seed=0, power=6.0):
    turned([(0.001, z), (tall * 0.16, z), (tall * 0.15, z + tall), (0.001, z + tall * 0.96)], wax, 12, x, y, wobble=0.1, seed=seed)
    fire(x, y - tall * 0.05, z + tall, tall * 0.65, tall * 0.4, seed, power, cards=1)


def smoke(x, y, z, wide, tall, color, amount=0.7, seed=0, lean=0.0, soft=0.5):
    """A cloud of smoke or mist on a card, that hides what is behind it."""
    n = Nodes()
    uv = n.add("SeparateXYZ", {0: n.add("TexCoord", out="UV")}, out=None).outputs
    across, up = n.span(uv[0], 0, 1, -1, 1), uv[1]
    place = n.add("CombineXYZ", {0: n.times(uv[0], wide / tall), 1: uv[1], 2: seed * 2.3})
    puff = n.noise(place, 3.0, 7.0, 0.58, 0.8)
    edge = n.times(n.span(n.math("ABSOLUTE", across), 1.0, 1 - soft, smooth=True), n.span(up, 0, soft * 0.8, smooth=True), n.span(up, 1.0, 1 - soft, smooth=True))
    path = n.add("LightPath", out=None).outputs
    alpha = n.times(n.span(n.plus(puff, n.times(edge, 0.35)), 0.55, 0.95), edge, amount, n.math("MAXIMUM", path["Is Camera Ray"], path["Is Glossy Ray"]))
    shade = n.mix(n.span(puff, 0.35, 0.75), rgb(color), n.mix(0.5, rgb(color), (0, 0, 0, 1)))
    n.tree.links.new(n.add("MixShader", {0: alpha, 1: n.add("BsdfTransparent"), 2: n.shine(shade, 1.0)}), n.add("OutputMaterial", out=None).inputs["Surface"])
    return card(x, y, z, wide, tall, n.material, lean=lean)


def mist(y, z, tall, color, amount=0.35, seed=0):
    """A low bank of mist across the whole frame at depth y."""
    left, right = spot(-0.1, 0, y).x, spot(1.1, 0, y).x
    return smoke((left + right) / 2, y, z - tall / 2, right - left, tall, color, amount, seed, soft=0.5)


def ray(x, y, z, wide, tall, color, strength=0.25, lean=0.3, seed=0, spread=0.45):
    """A shaft of light that falls from z and fades."""
    def shape(n, x, y):
        side = n.math("DIVIDE", n.math("ABSOLUTE", x), n.span(y, 0, 1, 1.0, 1 - spread))
        streak = n.span(n.noise(n.add("CombineXYZ", {0: n.math("DIVIDE", x, n.span(y, 0, 1, 1.0, 1 - spread)), 1: seed * 5.5, 2: 0.0}), 3.5, 3.0), 0.3, 0.75, 0.35, 1.0)
        return n.times(n.math("POWER", n.span(side, 1.0, 0.0), 1.2), n.math("POWER", y, 0.8), n.span(y, 1.0, 0.9), streak)
    return card(x, y, z - tall, wide, tall, sheer(color, strength, shape), lean=lean)


def halo(x, y, z, size, color, strength=0.6):
    """A soft glow around a light."""
    def shape(n, x, y):
        far = n.math("SQRT", n.plus(n.math("POWER", x, 2.0), n.math("POWER", n.span(y, 0, 1, -1, 1), 2.0)))
        return n.math("POWER", n.span(far, 1.0, 0.0), 2.4)
    return card(x, y, z - size / 2, size, size, sheer(color, strength, shape))


def sparks(center, spread, count, color, strength=6.0, size=(0.012, 0.04), seed=0, material=None):
    """Embers, fireflies, snow or bubbles, as one thing."""
    pick = dice(seed + 8)
    points, faces = ball(1)
    places = np.asarray(center) + pick.normal(size=(count, 3)) * spread
    sizes = pick.uniform(*size, count) * (places[:, 1] + VIEW["far"]) / VIEW["far"]
    every = (points[None] * sizes[:, None, None] + places[:, None]).reshape(-1, 3)
    order = (faces[None] + np.arange(count)[:, None, None] * len(points)).reshape(-1, 3)
    thing = mesh(every, order, material or lit(color, strength), True, name="sparks")
    thing.visible_shadow = thing.visible_diffuse = False


def fall(x, y, z, wide, tall, material, seed=0, out=0.6, turn=0.0):
    """Water or lava that falls from z and spreads at its foot."""
    def shape(u, v):
        t = 1 - v
        side = (u - 0.5) * wide * (1 + 0.35 * t + 0.35 * fbm(np.stack([t * 2.2 + seed * 3.1, np.sign(u - 0.5) * 2.0, np.full_like(u, seed)], -1), 3))
        bulge = 0.12 * wide * fbm(np.stack([u * 3 + seed, t * 0.6, np.full_like(u, seed)], -1), 3)
        px, py = side, -out * np.minimum(t * 6, 1) ** 0.5 - 0.35 * out * np.cos((u - 0.5) * math.pi) + bulge
        return x + px * math.cos(turn) - py * math.sin(turn), y + px * math.sin(turn) + py * math.cos(turn), z + 0.12 * np.sin((u - 0.5) * 3) - tall * np.maximum(t * 1.05 - 0.05, 0)
    return skin(shape, 40, 40, material, name="fall")


def streaks(colors, strength=1.0, scale=(2.2, 2.2, 0.25), alpha=None, torn=0.0):
    """Falling water, lava or energy: long threads that shine; `alpha` lets what is behind show and `torn` frays the sides."""
    n = Nodes()
    place = n.add("Mapping", {"Vector": n.add("NewGeometry", out="Position"), "Scale": scale})
    thread = n.noise(place, 1.6, 6.0, 0.62, 0.4)
    color = n.ramp(n.span(thread, 0.28, 0.74), *colors)
    shader = n.shine(color, strength)
    if alpha:
        shader = n.add("MixShader", {0: n.span(thread, alpha[0], alpha[1]), 1: n.add("BsdfTransparent"), 2: shader})
    if torn:
        across = n.add("SeparateXYZ", {0: n.add("TexCoord", out="UV")}, out=None).outputs[0]
        side = n.math("SUBTRACT", 0.5, n.math("ABSOLUTE", n.math("SUBTRACT", across, 0.5)))
        rag = n.noise(n.add("Mapping", {"Vector": n.add("NewGeometry", out="Position"), "Scale": tuple(a * b for a, b in zip(scale, (0.8, 0.8, 2.2)))}), 1.1, 4.0, 0.6, 0.5)
        shader = n.add("MixShader", {0: n.span(n.plus(side, n.times(n.math("SUBTRACT", rag, 0.62), torn)), 0.0, 0.05), 1: n.add("BsdfTransparent"), 2: shader})
    return n.finish(shader, 0.7)


def molten(strength=3.8, grain=1.0):
    """Lava that falls, with frayed sides."""
    colors = ((0.0, "#5a1002"), (0.35, "#e83c06"), (0.65, "#ff8a1c"), (1.0, "#ffe6a0"))
    return streaks(colors, strength, (0.8 * grain, 0.8 * grain, 0.1 * grain), torn=0.85)


# ---- things ----------------------------------------------------------------

def crate(x, y, z, size, wood, turn=0.0, trim=None):
    s = size
    with group(x, y, z, turn):
        block(0, 0, 0, (s, s, s), wood, bevel=s * 0.02)
        for a in (-1, 1):
            for b in (-1, 1):
                block(a * s * 0.47, b * s * 0.47, -s * 0.01, (s * 0.13, s * 0.13, s * 1.02), trim or wood, bevel=s * 0.015)
            block(0, a * s * 0.49, 0, (s, s * 0.07, s * 0.12), trim or wood, bevel=s * 0.01)
            block(0, a * s * 0.49, s * 0.88, (s, s * 0.07, s * 0.12), trim or wood, bevel=s * 0.01)
            tube([(-s * 0.4, a * s * 0.5, s * 0.1), (s * 0.4, a * s * 0.5, s * 0.9)], s * 0.045, trim or wood, 4)


def barrel(x, y, z, radius, tall, wood, hoop, lean=0.0, turn=0.0, tip=0.0):
    with group(x, y, z, turn, lean=lean, tip=tip):
        t = np.linspace(0, 1, 9)
        turned([(0.01, 0), *[(radius * (0.82 + 0.18 * math.sin(math.pi * k)), tall * k) for k in t], (radius * 0.74, tall), (radius * 0.72, tall * 0.96), (0.01, tall * 0.96)], wood, 24)
        for h in (0.1, 0.32, 0.68, 0.9):
            r = radius * (0.83 + 0.18 * math.sin(math.pi * h)) + 0.012
            turned([(r, tall * (h - 0.035)), (r + 0.02, tall * h), (r, tall * (h + 0.035))], hoop, 24)


def gear(x, y, z, radius, teeth, material, thick=0.4, turn=0.0, spin=0.0, holes=5, hub=None):
    """A toothed wheel that faces the camera."""
    outline, step = [], TAU / teeth
    for k in range(teeth):
        a = k * step + spin
        for share, r in ((-0.30, 0.86), (-0.2, 1.0), (0.2, 1.0), (0.30, 0.86)):
            outline.append((radius * r * math.cos(a + share * step), radius * r * math.sin(a + share * step)))
    cuts = []
    for k in range(holes):
        a, wide = TAU * k / holes + spin, TAU / holes * 0.36
        inner = [(radius * 0.32 * math.cos(b), radius * 0.32 * math.sin(b)) for b in np.linspace(a - wide * 0.6, a + wide * 0.6, 6)]
        outer = [(radius * 0.68 * math.cos(b), radius * 0.68 * math.sin(b)) for b in np.linspace(a + wide, a - wide, 10)]
        cuts.append(inner + outer)
    with group(x, y, z, turn):
        plate(outline, cuts, thick, material, thick * 0.12)
        with group(tip=math.pi / 2):
            turned([(0.01, -thick * 0.9), (radius * 0.16, -thick * 0.9), (radius * 0.2, -thick * 0.6), (radius * 0.2, thick * 0.9), (radius * 0.16, thick * 1.05), (0.01, thick * 1.05)], hub or material, 24)


def ribs(x, y, z, long, tall, material, count=9, turn=0.0, seed=0, skullcap=True):
    """The bones of a giant beast, half in the ground."""
    pick = dice(seed)
    with group(x, y, z, turn):
        spine = curve([(-long / 2 + long * t, 0, tall * (0.62 + 0.38 * math.sin(math.pi * min(1, t * 1.15)))) for t in np.linspace(0, 1, 7)], 6)
        tube(spine, tall * 0.055, material, 10, 0.5, seed)
        for k in range(count):
            t = 0.12 + 0.72 * k / (count - 1)
            p = spine[int(t * (len(spine) - 1))]
            size = tall * 0.52 * math.sin(math.pi * (0.15 + 0.75 * k / (count - 1)))
            for side in (-1, 1):
                broken = pick.uniform(0.55, 0.8) if pick.random() < 0.2 else 1.0
                a = np.linspace(0, 1, 12) * broken
                path = np.stack([p[0] + 0.25 * size * a, side * size * np.sin(a * 2.5), p[2] - (p[2] + 0.2) * a ** 1.15 * (1 if broken == 1 else 0.9)], -1)
                tube(path, tall * 0.036 * (1 - 0.55 * a), material, 8, 0.2, seed + k)


def skull(x, y, z, size, bone, dark, turn=0.0, tip=0.0, jaw=True, light=None):
    """A human skull that faces the camera."""
    with group(x, y, z, turn, size, tip=tip):
        points, faces = ball(4)
        head = points * (0.5, 0.6, 0.5) + (0, 0.1, 0.72)
        cheek = np.clip((0.62 - head[:, 2]) / 0.4, 0, 1)
        head[:, 0] *= 1 - 0.32 * cheek
        head[:, 1] = np.where(head[:, 1] < -0.32, -0.32 + (head[:, 1] + 0.32) * 0.45, head[:, 1])
        mesh(head, faces, bone)
        mesh(points * (0.27, 0.3, 0.2) + (0, -0.27, 0.34), faces, bone)
        for side in (-1, 1):
            mesh(points * (0.155, 0.16, 0.15) + (side * 0.2, -0.36, 0.66), faces, dark if light is None else light)
            mesh(points * (0.15, 0.12, 0.05) + (side * 0.2, -0.37, 0.815), faces, bone)
            mesh(points * (0.1, 0.16, 0.07) + (side * 0.34, -0.2, 0.5), faces, bone)
        mesh(points * (0.06, 0.1, 0.1) + (0, -0.49, 0.46), faces, dark)
        for k in range(8):
            block(-0.175 + k * 0.05, -0.51, 0.18, (0.042, 0.06, 0.11), bone, bevel=0.008)
        if jaw:
            a = np.linspace(-1.9, 1.9, 16)
            tube(np.stack([0.31 * np.sin(a), 0.02 - 0.42 * np.cos(a) * 1.0, 0.06 + 0.16 * (np.abs(a) / 1.9) ** 2.2], -1), 0.075, bone, 8)
            for k in range(8):
                block(-0.16 + k * 0.045, -0.41, 0.1, (0.038, 0.05, 0.08), bone, bevel=0.008)


def grave(x, y, stone, tall=1.3, wide=0.8, kind="round", turn=0.0, lean=0.0, z=0.0):
    """A tombstone, or a cross."""
    with group(x, y, z, turn, lean=lean):
        if kind == "cross":
            block(0, 0, 0, (wide * 0.9, 0.5, 0.25), stone, 0.1)
            block(0, 0, 0.2, (wide * 0.24, 0.2, tall), stone, 0.06)
            block(0, 0, tall * 0.68, (wide * 0.85, 0.2, wide * 0.24), stone, 0.06)
        else:
            plate(arch(wide, tall, "gothic" if kind == "gothic" else "round", -0.2), (), 0.26, stone, 0.04)
            block(0, 0, -0.1, (wide * 1.3, 0.55, 0.25), stone, 0.1)


def boat(x, y, z, long, wood, turn=0.0):
    """A rowing boat."""
    with group(x, y, z, turn):
        def shape(u, v):
            t = 2 * u - 1
            half = long * 0.17 * (1 - np.abs(t) ** 2.6)
            a = (v - 0.5) * math.pi
            return t * long / 2, half * np.sin(a), long * (0.13 + 0.09 * t ** 2) - long * 0.14 * np.cos(a) * (1 - np.abs(t) ** 4)
        skin(shape, 40, 14, wood)
        for t in (-0.45, 0.1, 0.5):
            block(t * long / 2, 0, long * 0.09, (long * 0.07, long * 0.3 * (1 - abs(t) ** 2.6), 0.05), wood)


def ship(x, y, z, long, wood, dark, sail, rope_of, turn=0.0, masts=3, light=None, furled=False, seed=0):
    """A galleon: hull, castles, masts, yards, sails and shrouds."""
    high = long * 0.16
    with group(x, y, z, turn):
        def hull(u, v):
            t = 2 * u - 1
            deck = high * (1 + 0.55 * np.clip(-t - 0.35, 0, 1) * 1.5 + 0.35 * np.clip(t - 0.45, 0, 1) * 1.6)
            half = long * 0.115 * (1 - np.clip(t, 0, 1) ** 2.4) * (1 - 0.25 * np.clip(-t, 0, 1) ** 4)
            a = (v - 0.5) * 2
            up = np.abs(a) ** 0.8
            return t * long / 2 + np.clip(t, 0, 1) ** 3 * up * long * 0.07, np.sign(a) * half * np.minimum(1, np.abs(a) * 1.6) ** 0.7 * (1 - 0.12 * up), -high * 0.35 + (deck + high * 0.35) * up
        skin(hull, 70, 40, wood)
        for t, wide, tall in ((-0.8, 0.2, 0.5), (0.62, 0.16, 0.28)):
            block(t * long / 2, 0, high * 1.05, (long * wide, long * 0.19, high * (0.35 + tall)), wood, bevel=0.03)
        for h in (0.55, 0.9):
            for side in (-1, 1):
                t = np.linspace(-0.98, 0.9, 24)
                half = long * 0.115 * (1 - np.clip(t, 0, 1) ** 2.4) * (1 - 0.25 * np.clip(-t, 0, 1) ** 4)
                tube(np.stack([t * long / 2 + np.clip(t, 0, 1) ** 3 * h * long * 0.07, side * (half + 0.03), high * h * (1 + 0.3 * t ** 2)], -1), long * 0.006, dark, 5)
        if light is not None:
            for k in range(4):
                block(-long * 0.49 + long * 0.045 * k, -long * 0.1, high * 1.15, (long * 0.022, long * 0.02, high * 0.28), light)
            for k in range(6):
                block(-long * 0.24 + long * 0.09 * k, -long * 0.114, high * 0.55, (long * 0.024, long * 0.02, high * 0.16), dark)
        tube([(long * 0.47, 0, high * 1.25), (long * 0.72, 0, high * 2.3)], [long * 0.012, long * 0.005], dark, 7)
        for k in range(masts):
            at = long * (-0.3 + 0.32 * k)
            tall = long * (0.62 if k == 1 else 0.5)
            tube([(at, 0, 0), (at, 0, tall)], [long * 0.013, long * 0.006], dark, 8)
            for row, (h, w) in enumerate(((0.5, 0.36), (0.76, 0.27), (0.95, 0.17))):
                yard, wide = tall * h, long * w
                tube([(at, -wide / 2, yard), (at, wide / 2, yard)], long * 0.006, dark, 6)
                if row < 2 or k == 1:
                    drop = tall * (0.05 if furled else 0.2)
                    def cloth_shape(u, v, yard=yard, wide=wide, drop=drop, at=at):
                        belly = long * (0.012 if furled else 0.055) * np.sin(math.pi * v) * np.sin(math.pi * u) ** 0.6
                        return at + belly + long * 0.008, (u - 0.5) * wide * (0.94 + 0.12 * (1 - v)), yard - drop * (1 - v) + 0.015 * long * np.cos((u - 0.5) * math.pi) * (1 - v)
                    skin(cloth_shape, 18, 14, sail)
            for side in (-1, 1):
                for j in (-0.05, 0.0, 0.05):
                    tube([(at + j * long, side * long * 0.11, high), (at, 0, tall * 0.8)], long * 0.0018, rope_of, 4, caps=False)
        for a, b in (((long * 0.7, 0, high * 2.25), (long * 0.34, 0, long * 0.48)), ((long * 0.34, 0, long * 0.48), (long * 0.02, 0, long * 0.6)), ((long * 0.02, 0, long * 0.6), (-long * 0.3, 0, long * 0.48))):
            tube([a, b], long * 0.002, rope_of, 4, caps=False)


def books(x, y, z, wide, tall, shelves, wood, covers, seed=0, turn=0.0, deep=0.5):
    """A bookcase full of books."""
    pick = dice(seed + 60)
    with group(x, y, z, turn):
        for side in (-1, 1):
            block(side * wide / 2, 0, 0, (0.14, deep, tall), wood)
        block(0, deep / 2 - 0.03, 0, (wide, 0.06, tall), wood)
        block(0, 0, tall, (wide + 0.35, deep + 0.15, 0.16), wood)
        step = tall / shelves
        groups = {k: ([], []) for k in range(len(covers))}
        for row in range(shelves):
            block(0, 0, step * row, (wide, deep, 0.08), wood)
            at = -wide / 2 + 0.12
            while at < wide / 2 - 0.16:
                thick, high = pick.uniform(0.05, 0.13), step * pick.uniform(0.55, 0.82)
                if pick.random() < 0.07:
                    at += pick.uniform(0.1, 0.35)
                    continue
                points, faces = groups[int(pick.integers(len(covers)))]
                start, front = len(points), -deep * pick.uniform(0.28, 0.44)
                points += [(at + a * thick, b, step * row + 0.08 + c * high) for c in (0, 1) for a, b in ((0, front), (1, front), (1, deep * 0.4), (0, deep * 0.4))]
                faces += [(start, start + 1, start + 5, start + 4), (start + 1, start + 2, start + 6, start + 5), (start + 4, start + 5, start + 6, start + 7), (start + 3, start, start + 4, start + 7)]
                at += thick + 0.012
        for k, (points, faces) in groups.items():
            if points:
                mesh(points, faces, covers[k], False)


def coins(x, y, z, radius, tall, material, count=500, seed=0, gems=None):
    """A heap of coins, with some gems on it."""
    pick = dice(seed + 90)
    turned([(radius * (1 - t) ** 0.8, tall * t) for t in np.linspace(0, 0.98, 14)], material, 48, x, y, z, wobble=0.25, seed=seed)
    angle = np.linspace(0, TAU, 14, endpoint=False)
    ring = np.stack([np.cos(angle), np.sin(angle), np.zeros(14)], -1)
    points, faces = [], []
    for k in range(count):
        far, a = math.sqrt(pick.random()) * 1.08, pick.uniform(0, TAU)
        h = tall * max(0.0, 1 - far) ** 1.2 + 0.02
        size, tilt = 0.075 * pick.uniform(0.85, 1.2), pick.normal(0, 0.45, 2)
        flat = ring * size
        flat = np.stack([flat[:, 0], flat[:, 1], flat[:, 0] * tilt[0] + flat[:, 1] * tilt[1]], -1)
        center = np.array([x + math.cos(a) * far * radius, y + math.sin(a) * far * radius, z + h])
        start = len(points)
        points += (flat + center).tolist() + (flat + center + (0, 0, 0.02)).tolist()
        faces += [tuple(start + 14 + j for j in range(14)), *[(start + j, start + (j + 1) % 14, start + 14 + (j + 1) % 14, start + 14 + j) for j in range(14)]]
    mesh(points, faces, material, False, name="coins")
    if gems:
        for k in range(12):
            far, a = math.sqrt(pick.random()) * 0.9, pick.uniform(0, TAU)
            shape = ball(1)
            size = pick.uniform(0.07, 0.13)
            mesh(shape[0] * size + (x + math.cos(a) * far * radius, y + math.sin(a) * far * radius, z + tall * (1 - far) ** 1.2 + size * 0.5), shape[1], gems[k % len(gems)], False)


def coat(points, out, material, count, long, flow, wide=0.022, lift=0.4, seed=0):
    """Hair or feathers on a shape, combed along `flow`: a direction, or a function of the places."""
    pick = dice(seed + 71)
    chosen = pick.integers(len(points), size=count)
    at, up = points[chosen], out[chosen]
    way = np.asarray(flow(at) if callable(flow) else np.broadcast_to(np.asarray(flow, float), at.shape), float)
    way = way + pick.normal(0, 0.22, way.shape)
    way = way - (way * up).sum(-1, keepdims=True) * up
    way = way / (np.linalg.norm(way, axis=-1, keepdims=True) + 1e-6) + up * lift
    way = way / np.linalg.norm(way, axis=-1, keepdims=True)
    side = np.cross(way, up)
    side = side / (np.linalg.norm(side, axis=-1, keepdims=True) + 1e-6) * wide * pick.uniform(0.6, 1.3, (count, 1))
    tip = at + way * long * pick.uniform(0.5, 1.25, (count, 1))
    corners = np.stack([at - side - up * wide, at + side - up * wide, tip], 1).reshape(-1, 3)
    return mesh(corners, np.arange(count * 3).reshape(-1, 3), material, False, name="coat")


def sculpt(parts, material, step=0.05, blend=0.12, scales=None, x=0.0, y=0.0, z=0.0, turn=0.0, scale=1.0, lean=0.0, fur=None):
    """Soft shapes melted together, for beasts and statues.

    ("ball", center, radii) and ("bone", from, to, radius, radius) add; ("cut", center, radii) carves.
    `scales` = (size, depth) roughens the skin; `fur` holds the words of `coat` after the first two.
    """
    from skimage.measure import marching_cubes
    corners = []
    for kind, *data in parts:
        if kind == "ball":
            corners += [np.subtract(data[0], data[1]), np.add(data[0], data[1])]
        elif kind == "bone":
            r = max(data[2], data[3])
            corners += [np.subtract(p, r) for p in data[:2]] + [np.add(p, r) for p in data[:2]]
    low, high = np.min(corners, 0) - blend - step * 2, np.max(corners, 0) + blend + step * 2
    axes = [np.arange(a, b, step, np.float32) for a, b in zip(low, high)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    field = np.full(grid.shape[:3], 1e3, np.float32)
    for kind, *data in parts:
        if kind in ("ball", "cut"):
            center, radii = np.asarray(data[0], np.float32), np.asarray(data[1], np.float32)
            away = (grid - center) / radii
            k0 = np.sqrt((away ** 2).sum(-1))
            k1 = np.sqrt(((away / radii) ** 2).sum(-1)) + 1e-6
            far = k0 * (k0 - 1) / k1
        else:
            a, b = np.asarray(data[0], np.float32), np.asarray(data[1], np.float32)
            t = np.clip(((grid - a) @ (b - a)) / max(float((b - a) @ (b - a)), 1e-9), 0, 1)
            far = np.linalg.norm(grid - a - t[..., None] * (b - a), axis=-1) - (data[2] + (data[3] - data[2]) * t)
        if kind == "cut":
            soft = np.clip(0.5 - 0.5 * (field + far) / (blend * 0.5), 0, 1)
            field = field * (1 - soft) - far * soft + blend * 0.5 * soft * (1 - soft)
        else:
            soft = np.clip(0.5 + 0.5 * (far - field) / blend, 0, 1)
            field = far * (1 - soft) + field * soft - blend * soft * (1 - soft)
    if scales:
        near, second, _ = cells(grid[np.abs(field) < step * 3 + scales[1]] / scales[0])
        shell = np.abs(field) < step * 3 + scales[1]
        field[shell] -= (scales[1] * np.clip((second - near) * 2, 0, 1)).astype(np.float32)
    points, faces, _, _ = marching_cubes(field, 0.0, spacing=(step,) * 3)
    with group(x, y, z, turn, scale, lean=lean):
        if fur:
            place = tuple(np.clip(np.rint(points / step).astype(int), 0, np.array(field.shape) - 1).T)
            out = np.stack([side[place] for side in np.gradient(field)], -1)
            coat(points + low, out / (np.linalg.norm(out, axis=-1, keepdims=True) + 1e-6), **fur)
        return mesh(points + low, faces[:, ::-1], material)


# ---- whole places ----------------------------------------------------------

def cave(stone, top, y=34.0, seed=0, spikes=8.0, many=0.16, dome=None, deep=0.34, chunk=0.34, roof=True):
    """The inside of a cave across the whole frame: its end at depth y and a roof with stalactites."""
    left, right = spot(-0.06, 0, y).x, spot(1.06, 0, y).x
    cliff((left, y), (right, y), top * 1.5 + (dome[3] if dome else 0), stone, -top * 0.15, seed, top * deep, top * chunk, steps=(460, 110))
    if roof:
        vault(top, stone, (left, right), (-VIEW["far"] * 0.55, y + top * 0.4), seed + 1, spikes, many, dome=dome)


def stalagmites(places, material, seed=0):
    """Stone that grows from the ground at (x, y, height)."""
    pick = dice(seed + 440)
    for index, (x, y, tall) in enumerate(places):
        r = tall * pick.uniform(0.2, 0.3)
        turned([(r * 1.5, -0.3), (r * 0.95, tall * 0.1), (r * 0.62, tall * 0.26), (r * 0.7, tall * 0.34), (r * 0.44, tall * 0.5), (r * 0.5, tall * 0.58), (r * 0.26, tall * 0.76), (0.02, tall)], material, 20, x, y, 0, wobble=0.8, seed=seed + index * 1.7)


def hall(stone, floor, tall, y=14.0, bay=7.0, radius=0.8, light=None, seed=0, column_of=None, windows="gothic", ceiling=True, front=-3.0, skip=(), wall_holes=True):
    """A long hall seen from its side: a wall with an opening for each bay, columns in front and vaults above."""
    left, right = spot(-0.05, 0, y).x, spot(1.05, 0, y).x
    first, last = math.floor(left / bay) - 1, math.ceil(right / bay) + 1
    column_of = column_of or stone
    for k in range(first, last + 1):
        x = k * bay
        holes = [arch(bay * 0.34, tall * 0.56, windows, tall * 0.2)] if wall_holes and k not in skip else []
        plate(frame(bay, tall * 1.3), holes, 0.9, stone, 0.03, x, y, -0.2)
        if holes:
            plate(arch(bay * 0.46, tall * 0.63, windows, tall * 0.17), [arch(bay * 0.34, tall * 0.56, windows, tall * 0.2)], 0.35, column_of, 0.03, x, y - 0.55, -0.2)
            if light is not None:
                plate(arch(bay * 0.36, tall * 0.58, windows, tall * 0.19), (), 0.05, light, 0.01, x, y + 0.5, -0.2)
                bar = radius * 0.09
                for a in (-0.085, 0.0, 0.085):
                    tube([(x + bay * a, y + 0.3, tall * 0.18), (x + bay * a, y + 0.3, tall * (0.75 - 1.6 * abs(a)))], bar * (1 if a else 1.7), column_of, 6)
                for h in (0.28, 0.4, 0.52, 0.62):
                    tube([(x - bay * 0.17, y + 0.3, tall * h), (x + bay * 0.17, y + 0.3, tall * h)], bar, column_of, 6)
        edge = x + bay / 2
        column(edge, y - 1.2, radius, tall * 0.8, column_of, seed=seed + k)
        if ceiling:
            half = bay / 2
            points = [(half * math.cos(a), tall * 0.8 + half * 0.8 * math.sin(a) ** 0.8) for a in np.linspace(0, math.pi, 17)]
            tube([(x + a, y - 1.2, b) for a, b in points], radius * 0.42, column_of, 7)
    across = right - left
    skin(lambda u, v: (left + across * u, -VIEW["far"] + 1 + (y + VIEW["far"]) * v, 0 * u), 2, 2, floor, name="floor")


def heap(places, material, size, seed=0):
    """Loose blocks of a ruin at (x, y)."""
    pick = dice(seed + 210)
    for index, (x, y) in enumerate(places):
        s = size * pick.uniform(0.5, 1.2)
        thing = block(0, 0, 0, (s * pick.uniform(1, 1.8), s, s * 0.8), material, 0.2, seed + index, cuts=5)
        thing.matrix_world = Matrix.Translation((x, y, s * 0.05)) @ Euler((pick.normal(0, 0.25), pick.normal(0, 0.25), pick.uniform(0, 3))).to_matrix().to_4x4() @ thing.matrix_world


def dragon(scales, belly, bone, membrane, x=0.0, y=0.0, z=0.0, turn=0.5, scale=1.0, eye=None):
    """A dragon that sits with its wings open and its neck raised, looking to the left."""
    with group(x, y, z, turn, scale):
        parts = [("ball", (0, 0, 3.0), (2.4, 1.35, 1.45)), ("ball", (-1.5, 0, 3.9), (1.35, 1.2, 1.6)), ("ball", (1.8, 0, 2.6), (1.5, 1.3, 1.4))]
        for s in (-1, 1):
            parts += [("bone", (-1.5, s * 1.0, 3.6), (-2.1, s * 1.35, 1.7), 0.62, 0.36), ("bone", (-2.1, s * 1.35, 1.7), (-2.0, s * 1.35, 0.35), 0.34, 0.27), ("ball", (-2.35, s * 1.35, 0.22), (0.6, 0.42, 0.22)),
                      ("ball", (1.9, s * 1.15, 2.1), (1.15, 0.6, 1.25)), ("bone", (1.5, s * 1.4, 1.5), (2.5, s * 1.45, 0.8), 0.42, 0.28), ("bone", (2.5, s * 1.45, 0.8), (1.7, s * 1.45, 0.25), 0.28, 0.24), ("ball", (1.35, s * 1.45, 0.2), (0.7, 0.42, 0.2))]
        sculpt(parts, scales, 0.085, 0.45, (0.42, 0.07))
        neck = curve([(-1.6, 0, 4.4), (-2.9, 0, 5.9), (-3.0, 0, 7.6), (-3.1, 0, 8.7), (-4.2, 0, 9.35)], 10)
        tube(neck, [1.15, 0.9, 0.72, 0.6, 0.55], scales, 22, 0.06)
        front = neck + np.stack([np.full(len(neck), -0.17), np.zeros(len(neck)), np.full(len(neck), -0.06)], -1)
        tube(front, [1.05, 0.8, 0.64, 0.52, 0.42], belly, 18)
        tail = curve([(2.6, 0, 2.6), (5.0, 0.4, 1.5), (7.6, 0.9, 0.7), (10.4, 0.4, 0.55), (12.8, -0.9, 0.9), (14.4, -1.6, 1.9)], 9)
        tube(tail, [1.05, 0.78, 0.55, 0.38, 0.22, 0.05], scales, 18, 0.06)
        for path, first, size in ((neck, 2, 0.75), (tail, 2, 0.7)):
            for k in range(first, len(path) - 2, 3):
                p, share = path[k], k / len(path)
                away = (0.95 - 0.4 * share) if path is neck else (0.9 - 0.75 * share)
                horn(p[0] + (away * 0.75 if path is neck else 0), p[1], p[2] + (away * 0.6 if path is neck else away * 0.8), size * (1 - 0.55 * share), 0.13, bone, 0.55, 0, 0.1)
        # The head, its mouth open.
        head = [("ball", (-4.45, 0, 9.55), (0.85, 0.62, 0.6)), ("bone", (-4.8, 0, 9.62), (-6.7, 0, 9.4), 0.5, 0.26), ("bone", (-4.6, 0, 9.1), (-6.3, 0, 8.45), 0.36, 0.16),
                ("ball", (-6.6, 0, 9.55), (0.3, 0.3, 0.2))]
        for s in (-1, 1):
            head += [("bone", (-4.0, s * 0.42, 9.95), (-5.5, s * 0.3, 9.95), 0.17, 0.08), ("ball", (-4.3, s * 0.5, 9.2), (0.5, 0.2, 0.4))]
            horn_path = curve([(-4.1, s * 0.4, 9.95), (-3.1, s * 0.7, 10.7), (-1.9, s * 0.95, 10.9), (-0.9, s * 1.05, 11.5)], 6)
            tube(horn_path, [0.26, 0.2, 0.12, 0.02], bone, 9)
            tube(curve([(-4.0, s * 0.55, 9.4), (-3.3, s * 0.95, 9.5), (-2.6, s * 1.15, 9.9)], 5), [0.16, 0.1, 0.015], bone, 7)
            if eye:
                sphere(-5.02, s * 0.42, 9.86, 0.1, eye, 2)
            for k in range(6):
                horn(-5.2 - k * 0.27, s * 0.25, 9.18 - k * 0.02, -0.26, 0.05, bone, 0.1)
                horn(-5.0 - k * 0.25, s * 0.2, 9.0 - k * 0.1, 0.24, 0.045, bone, 0.1)
        sculpt(head, scales, 0.05, 0.16, (0.25, 0.03))
        for s in (-1, 1):
            shoulder, elbow, wrist = np.array([-0.7, s * 1.0, 4.9]), np.array([1.6, s * 2.6, 7.6]), np.array([-0.4, s * 4.4, 11.6])
            tips = [np.array(p) * (1, s, 1) for p in ((3.8, 8.6, 15.2), (7.4, 8.0, 11.6), (7.6, 6.4, 7.6), (5.6, 4.2, 4.6))]
            tube(curve([shoulder, elbow, wrist], 7), [0.5, 0.34, 0.24], scales, 10)
            horn(*wrist, 1.3, 0.14, bone, -0.5)
            fingers = [curve([wrist, wrist + (tip - wrist) * 0.5 + (0, 0, 0.9 - 0.25 * k), tip], 9) for k, tip in enumerate(tips)]
            for line in fingers:
                tube(line, [0.2, 0.12, 0.03], scales, 7)
            root = np.array([2.4, s * 1.0, 3.7])
            side = curve([elbow, (elbow + root) / 2 + (0.5, 0, 0), root], 9)
            for a, b in [*zip(fingers, fingers[1:]), (fingers[-1], side)]:
                rows = np.linspace(0, 1, 13)
                grid = []
                for u in rows:
                    line = a * (1 - u) + b * u
                    keep = np.linspace(0, (len(line) - 1) * (1 - 0.24 * math.sin(math.pi * u)), 20)
                    cut = np.stack([np.interp(keep, np.arange(len(line)), line[:, k]) for k in range(3)], -1)
                    cut[:, 1] += s * 0.55 * math.sin(math.pi * u) * np.linspace(0, 1, 20) ** 0.7
                    grid.append(cut)
                mesh(np.stack(grid), quads(19, 12), membrane, name="wing")


def egg(x, y, z, tall, shell, lean=0.0, turn=0.0):
    with group(x, y, z, turn, lean=lean):
        t = np.linspace(0, math.pi, 16)
        turned([(0.36 * tall * math.sin(a) * (1 + 0.16 * math.cos(a)), tall * (0.5 - 0.5 * math.cos(a))) for a in t], shell, 28)


def ground(height, x, y):
    """The height of the land at one place."""
    return float(height(np.array([float(x)]), np.array([float(y)]))[0])


def circle(radius, steps=64):
    """A round outline."""
    return [(radius * math.cos(a), radius * math.sin(a)) for a in np.linspace(0, TAU, steps, endpoint=False)]


def anvil(x, y, z, size, iron, block_of=None, turn=0.0):
    """An anvil on its stump, the horn to the left."""
    with group(x, y, z, turn, size):
        if block_of:
            turned([(0.62, 0), (0.56, 0.1), (0.54, 0.72), (0.01, 0.74)], block_of, 22, wobble=0.05)
        at = 0.72 if block_of else 0.0
        block(0, 0, at, (0.9, 0.56, 0.16), iron, bevel=0.03)
        block(0, 0, at + 0.14, (0.44, 0.34, 0.34), iron, bevel=0.04)
        block(0.12, 0, at + 0.44, (1.16, 0.46, 0.3), iron, bevel=0.03)
        tube([(-0.4, 0, at + 0.6), (-0.75, 0, at + 0.64), (-1.08, 0, at + 0.7)], [0.2, 0.13, 0.015], iron, 14)


def hammer(x, y, z, long, iron, wood, turn=0.0, lean=0.0, tip=0.0):
    """A smith's hammer, its head up."""
    with group(x, y, z, turn, long, lean, tip):
        tube([(0, 0, 0), (0, 0, 0.9)], [0.04, 0.034], wood, 9)
        block(0, 0, 0.76, (0.46, 0.2, 0.2), iron, bevel=0.03)


def axe(x, y, z, long, iron, wood, wrap=None, turn=0.0, lean=0.0, tip=0.0):
    """A war axe with two blades, its head up."""
    with group(x, y, z, turn, long, lean, tip):
        tube([(0, 0, 0), (0, 0, 1.06)], [0.026, 0.022], wood, 9)
        for s in (-1, 1):
            edge = [(s * (0.03 + 0.27 * math.cos(a)), 0.8 + 0.27 * math.sin(a)) for a in np.linspace(-1.12, 1.12, 13)]
            blade = [(s * 0.02, 0.73), *edge, (s * 0.02, 0.87)]
            plate(blade if s > 0 else blade[::-1], (), 0.045, iron, 0.012)
        horn(0, 0, 1.0, 0.22, 0.032, iron, 0, 0, 0)
        if wrap:
            for h in (0.12, 0.16, 0.2, 0.24, 0.28, 0.62, 0.66):
                turned([(0.036, h), (0.036, h + 0.028)], wrap, 10)


def totem(x, y, z, size, wood, paint, bone, turn=0.0, light=None, wings=False):
    """A carved pole with a face, a beak or horns, for shamans."""
    with group(x, y, z, turn, size):
        turned([(0.42, -0.2), (0.4, 0.3), (0.34, 0.5), (0.36, 1.2), (0.42, 1.6), (0.42, 2.5), (0.34, 2.7), (0.3, 3.0), (0.01, 3.05)], wood, 20, wobble=0.04, seed=x)
        for h in (0.4, 1.42, 2.62):
            turned([(0.42, h), (0.46, h + 0.04), (0.46, h + 0.12), (0.42, h + 0.16)], paint, 24)
        sculpt([("bone", (0, -0.36, 2.2), (0, -0.78, 1.95), 0.17, 0.05), ("ball", (-0.17, -0.36, 2.3), (0.15, 0.1, 0.08)), ("ball", (0.17, -0.36, 2.3), (0.15, 0.1, 0.08))], bone, 0.03, 0.05)
        for s in (-1, 1):
            sphere(s * 0.17, -0.42, 2.22, 0.065, light or paint, 2)
            horn(s * 0.3, 0, 2.75, 0.8, 0.09, bone, s * 0.6, 0, 0.4)
            if wings:
                plate([(s * 0.35, 1.7), (s * 1.5, 2.6), (s * 1.35, 2.05), (s * 1.0, 1.75), (s * 0.35, 1.45)][:: s], (), 0.08, wood, 0.02)


FLASKS = {
    "round": [*[(math.sin(a), 1 - math.cos(a)) for a in np.linspace(0.3, math.pi - 0.3, 22)], (0.27, 2.15), (0.27, 2.75), (0.4, 2.82), (0.4, 2.94)],
    "cone": [(0.02, 0.0), (0.92, 0.0), (0.98, 0.1), (0.9, 0.34), (0.36, 1.62), (0.27, 1.86), (0.27, 2.3), (0.38, 2.36), (0.38, 2.46)],
    "vial": [(0.02, 0.0), (0.4, 0.0), (0.44, 0.06), (0.44, 1.1), (0.36, 1.3), (0.17, 1.42), (0.17, 1.74), (0.24, 1.78), (0.24, 1.86)],
}


def flask(x, y, z, size, liquid, clear, cork=None, kind="round", full=0.62):
    """A bottle of glass with something that shines in it."""
    shape = FLASKS[kind]
    top = max(h for _, h in shape)
    level = top * full * (0.72 if kind == "round" else 0.68)
    inside = [(r * 0.93, h + 0.03) for r, h in shape if h < level]
    after = next(((r, h) for r, h in shape if h >= level), shape[-1])
    r, h = inside[-1] if inside else (0.5, 0)
    share = (level - h) / max(1e-6, after[1] + 0.03 - h)
    edge = r + (after[0] * 0.93 - r) * min(1, max(0, share))
    with group(x, y, z, scale=size):
        turned([(0.01, inside[0][1]), *inside, (edge, level), (0.01, level + 0.01)], liquid, 40)
        turned(shape, clear, 44)
        if cork:
            neck = shape[-1][0] * 0.72
            turned([(neck, top - 0.22), (neck * 1.12, top + 0.2), (0.01, top + 0.22)], cork, 16)


def petal(long, wide, rise, curl, material, turn=0.0, x=0.0, y=0.0, z=0.0, notch=0.0, cup=0.25):
    """A petal or a leaf that opens from a point: `rise` is how steep it starts, `curl` how much it falls back."""
    def shape(u, v):
        side = (u - 0.5) * 2
        half = wide / 2 * np.sin(np.pi * np.clip(v, 0, 1) ** 0.75) ** 0.8 * (1 - notch * np.exp(-((v - 1) / 0.12) ** 2))
        angle = rise - curl * v
        out, up = long * v * np.cos(angle), long * v * np.sin(angle)
        return out, side * half, up + cup * np.abs(side) ** 1.8 * half
    thing = skin(shape, 10, 18, material)
    thing.matrix_world = thing.matrix_world @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    return thing


def chest(x, y, z, size, wood, trim, turn=0.0, open_by=1.9, gold_of=None, gems=None, seed=0):
    """A chest with a round lid, open to show what it holds."""
    with group(x, y, z, turn, size):
        for a, b, w, d in ((0, -0.56, 2.0, 0.1), (0, 0.56, 2.0, 0.1), (-0.95, 0, 0.1, 1.1), (0.95, 0, 0.1, 1.1)):
            block(a, b, 0, (w, d, 0.95), wood, 0.03, seed)
        block(0, 0, 0, (1.9, 1.1, 0.12), wood)
        for a in (-0.98, -0.34, 0.34, 0.98):
            block(a, -0.6, -0.02, (0.13, 0.12, 1.0), trim, bevel=0.02)
        for h in (0.0, 0.84):
            block(0, -0.6, h, (2.1, 0.1, 0.13), trim, bevel=0.02)
            for s in (-1, 1):
                block(s * 1.0, 0, h, (0.1, 1.26, 0.13), trim, bevel=0.02)
        block(0, -0.67, 0.58, (0.34, 0.1, 0.4), trim, bevel=0.04)
        with group(0, 0.6, 0.95, tip=-open_by):
            skin(lambda u, v: ((u - 0.5) * 2.0, -0.6 - 0.6 * np.cos(v * math.pi), 0.5 * np.sin(v * math.pi)), 2, 18, wood)
            for a in (-0.98, -0.34, 0.34, 0.98):
                skin(lambda u, v, a=a: (a + (u - 0.5) * 0.15, -0.6 - 0.63 * np.cos(v * math.pi), 0.535 * np.sin(v * math.pi)), 2, 18, trim)
            for s in (-1, 1):
                plate([(-0.6 * math.cos(t) - 0.6, 0.5 * math.sin(t)) for t in np.linspace(0, math.pi, 16)], (), 0.06, wood, 0.01, s * 0.97, turn=math.pi / 2)
        if gold_of:
            coins(0, 0, 0.72, 0.9, 0.55, gold_of, 420, seed, gems)


def laurel(x, y, z, size, leaves, stem):
    """Two branches that open around something, seen from the front."""
    for s in (-1, 1):
        angle = np.linspace(-1.35, 0.95, 24)
        path = np.stack([x + s * size * np.cos(angle), np.full(24, y), z + size * np.sin(angle)], -1)
        tube(path, [0.035 * size, 0.012 * size], stem, 6)
        for k in range(2, 24):
            for side in (-1, 1):
                a = angle[k] + math.pi / 2 + side * 0.7
                tip = path[k] + size * 0.24 * np.array([s * math.cos(a), -0.25 * side, math.sin(a)])
                middle = (path[k] + tip) / 2
                tube(curve([path[k], middle, tip], 4), [0.008 * size, 0.055 * size, 0.004 * size], leaves, 7, flat=0.35)

