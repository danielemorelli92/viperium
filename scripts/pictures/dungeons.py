"""The pictures of the dungeons and raids."""

from __future__ import annotations

import math

import numpy as np

from kit import *  # noqa: F403 the words of the scenes
from parts import *  # noqa: F403

PICTURES: dict = {}


def picture(name):
    def keep(build):
        PICTURES[name] = build
        return build
    return keep


@picture("CoverLowerBlackrockSpire")
def lower_spire():
    shot(60, 170, 12, 0.2)
    fog("#a8380f", "#3a1518", near=160, range=300, top=55, most=0.94, floor=-10, shine="#ff9a4a", halo=0.55, tight=30)
    backdrop((0, "#c24a14"), (0.3, "#a83a12"), (0.62, "#4a1618"), (1, "#150a14"), clouds=("#8a2e18", "#12080c", 0.66, 2.8),
             glow=((0.655, 0.34), "#ffa040", 0.6, 0.95), seed=3.0)
    ambient("#4a2030", "#d8501a", 0.32)
    basalt = matter("#0b090b", "#231a1d", "#4c3a3a", scale=0.07, bump=1.0, rough=0.75, glow=("#ff5a10", 4.0, 0.16), detail=9)
    far_rock = matter("#120b0f", "#33201f", "#5a3a34", scale=0.03, bump=0.8)
    wall_of = masonry("#171214", "#3d3032", "#74605a", (4.2, 1.9), scale=0.12)
    iron = metal("#0c0a0b", "#2a2224", "#584640", scale=0.2)
    glow = lit("#ffb050", 8.0, "#ff5a10")
    ridge(620, 0.30, far_rock, 0.2, 5)
    for x, y, r, h, s in ((-235, 330, 110, 105, 3), (190, 300, 120, 125, 8), (-120, 220, 70, 52, 5), (118, 150, 60, 58, 6)):
        mount(x, y, r, h, far_rock, -8, s)
    for x, y, r, h, s, st in ((3, 62, 46, 78, 1, 1.0), (-24, 52, 30, 45, 4, 1.05), (30, 50, 32, 50, 7, 1.05)):
        mount(x, y, r, h, basalt, -6, s, st, 0.5, 300)
    with group(0, 10, -1, scale=1.22):
        for x, y, r, h in ((-11.5, 0, 4.2, 21), (12.5, 1, 4.6, 26), (-22, 6, 3.6, 14), (24, 7, 4.0, 18), (1, 16, 5.4, 35)):
            tower(x, y, r, h, wall_of, light=glow, windows=((0.0, 0.62), (-0.45, 0.4), (0.5, 0.8), (0.1, 0.86)), sides=8, seed=int(x + 30), taper=0.88)
            for k in range(8):
                a = math.pi / 8 + k * math.pi / 4
                horn(x + r * 1.05 * math.cos(a), y + r * 1.05 * math.sin(a), h + r * 0.2, r * 1.15, r * 0.13, iron, 0.18 * math.cos(a), 0, 0.0)
        wall(0, 1, 19, 13, wall_of, 4, [arch(7.4, 9.6, "flat")], seed=4)
        plate(arch(7.2, 9.5, "flat"), (), 0.6, streaks(((0.0, "#a02404"), (0.45, "#ff6a14"), (1.0, "#ffd98a")), 3.2, (0.3, 0.3, 0.05)), y=1.6)
        lamp(0, -6, 5, "#ff6a1a", 60000, 3)
        for side in (-1, 1):
            horn(side * 5.4, -2.6, 0, 13, 0.8, iron, side * 0.16)
            wall(side * 17, 4, 8, 9.5, wall_of, 3, seed=9)
        stairs(0, -9, -3, 8, 0.5, 1.3, 7, wall_of)
    skin(lambda u, v: (-330 + 560 * u, -150 + 420 * v ** 1.6, -4.0 + 0 * u), 4, 4, lava(0.5, 0.03, 4.5, flow=(1, 0.55, 1)))
    molten = streaks(((0.0, "#5a1002"), (0.4, "#ff4e0a"), (0.75, "#ffa030"), (1.0, "#ffe6a0")), 4.0, (0.5, 0.5, 0.05))
    for x, y, w, h, z in ((-19.5, 12, 2.2, 16, 12), (20.5, 14, 2.4, 18, 14)):
        fall(x, y, z, w, h, molten, int(x), 1.5)
        lamp(x, y - 10, 1, "#ff5a14", 26000, 3)
    for x, y, p in ((-60, -20, 60000), (-110, 30, 90000), (62, -10, 50000), (110, 40, 70000), (0, -60, 40000)):
        lamp(x, y, 3, "#ff5412", p, 6)
    boulders([(-24, -30, 6), (25, -26, 6), (-44, -10, 9), (46, -2, 9), (-80, -30, 11), (72, -34, 9), (-118, 10, 16), (98, 10, 13), (-140, -40, 12), (-9, -58, 3), (13, -60, 4)], basalt, 5, facets=14)
    boulders([(-100, -118, 15, -16), (-55, -126, 9, -11), (46, -122, 12, -13)], matter("#050404", "#120d0c", "#221917", scale=0.15, bump=1.0), 40, facets=14)
    sun((0.75, 0.5, -0.4), "#a86a78", 1.6, 0.2)
    sparks((0, -30, 20), (70, 40, 12), 260, "#ff9a3a", 6, (0.05, 0.16), 1)
    smoke(-34, 100, 12, 120, 56, "#2c1418", 0.7, 3, 0.2)
    smoke(56, 96, 6, 110, 46, "#4a1c18", 0.6, 5, -0.2)
    return {"exposure": 0.3, "glow": 1.0, "shadows": (0.012, 0.0, 0.016), "left": 0.4, "saturation": 1.02}


@picture("CoverDeadmines")
def deadmines():
    shot(25, 78, 5.0, 0.24)
    fog("#2b6a70", "#1a4048", near=76, range=95, top=26, most=0.88, shine="#ffd090", halo=0.2, tight=20)
    backdrop((0, "#123038"), (1, "#0a1a20"))
    ambient("#3f7f8c", "#1c4a52", 0.7)
    stone = matter("#172124", "#3b4d50", "#7b9290", scale=0.12, bump=1.0, detail=9)
    dark = matter("#05080a", "#10181a", "#1f2c2e", scale=0.15, bump=1.0)
    wood, old = planks("#2c180c", "#6b4323", "#b07c48", (5, 0.6), scale=0.5), timber("#1a0f08", "#46301b", "#7c5632")
    sail = matter("#8a775a", "#cdb68e", "#f6e9cb", scale=0.4, bump=0.35, stretch=(1, 1, 3))
    iron, warm = metal(), lit("#ffc868", 9.0, "#ff8a20")
    cave(stone, 26, 38, 1, 8.5, 0.16, (-6, 16, 17, 10))
    cliff((24, 38), (44, 6), 34, stone, -3, 6, 7, 8, steps=(140, 90))
    skin(lambda u, v: (-170 + 270 * u, -76 + 130 * v, 0 * u), 2, 2, water("#06262b", rough=0.05, waves=0.35, scale=0.45))
    ship(0.5, 3, 0, 33, wood, old, sail, old, math.pi + 0.8, 3, warm, seed=2)
    for x, y, z, p in ((9.5, -7, 6.5, 2600), (-9, -9, 4.5, 2200), (3, 12, 9, 2400)):
        lamp(x, y, z, "#ffae4a", p, 0.8)
    panel((-12, -12, 44), (0, 3, 9), "#b4ecec", 105000, 9)
    ray(-9, 9, 32, 20, 33, "#9fe8ea", 0.3, 0.2, 1)
    ray(-2, 13, 32, 12, 33, "#c8f6f0", 0.26, 0.1, 4)

    def pier(x, y, wide, deep, z=1.6, seed=0):
        for a in np.arange(-wide / 2, wide / 2, 0.62):
            block(x + a, y, z, (0.56, deep, 0.18), old, 0.08, int(a * 7) + seed, cuts=3)
        for a in np.linspace(-wide / 2 + 0.5, wide / 2 - 0.5, max(2, int(wide / 3.5))):
            beam((x + a, y - deep / 2 + 0.2, -2), (x + a, y - deep / 2 + 0.1, z + 1.0), 0.2, old, seed=seed)
    pier(18, -4, 15, 6, 1.8)
    pier(-26, 6, 20, 5, 1.5, 7)
    pier(-50, 12, 22, 5, 1.5, 9)
    for x, y, s, t in ((14, -5, 1.7, 0.2), (16.1, -3.5, 1.4, 0.5), (14.4, -4.8, 1.1, 0.9), (22.5, -4, 1.8, 0.1), (-22, 6, 1.5, 0.3), (-20.2, 5, 1.2, 0.8)):
        crate(x, y, 1.98 if s != 1.1 else 3.68, s, wood, t, old)
    for x, y in ((18.5, -5.4), (19.7, -4.6), (19.1, -3.4), (-28, 5), (-29.2, 5.6)):
        barrel(x, y, 1.95, 0.6, 1.5, wood, iron)
    for x, y, z in ((11.4, -6.6, 4.6), (25.2, -6.6, 5.2), (-17.2, 3.6, 4.6), (-35, 3.6, 5.0), (-54, 9.6, 5.0)):
        beam((x, y, -1), (x, y, z + 0.9), 0.16, old)
        lantern(x, y - 0.3, z, iron, warm, 1300, 0.55)
        halo(x, y - 0.6, z + 0.4, 4.2, "#ffb050", 0.22)
    for x, y, z in ((25, 22, 8), (-33, 28, 8), (-50, 24, 11), (-82, 30, 9)):
        for a in (-3, 0, 3):
            beam((x + a, y, -2), (x + a, y, z + 5), 0.18, old, seed=int(x + a))
        block(x, y + 1, z, (8, 4, 0.3), wood)
        beam((x - 3, y - 0.2, 0), (x + 3, y - 0.2, z), 0.12, old)
        lantern(x + 2, y - 0.6, z + 2.4, iron, warm, 2600, 0.6)
        halo(x + 2, y - 1, z + 2.8, 5, "#ffb050", 0.2)
    house(25, 22, 7, 5, 4.2, wood, old, old, 8.3, -0.2, warm, 0.8, 3, False)
    boat(-12, -16, 0.1, 6.5, wood, 0.35)
    boulders([(-74, -34, 9, -2), (30, -36, 6, -2), (-44, -46, 5, -3), (20, -54, 3.5, -2.4)], dark, 3)
    boulders([(-17, 16, 3, -1), (13, 13, 4, -1), (-38, 18, 5, -1), (32, 6, 5, -1), (-66, 22, 7, -1)], stone, 13)
    sparks((-6, 4, 14), (9, 5, 8), 90, "#d8fff4", 1.6, (0.03, 0.06), 3)
    return {"exposure": 0.9, "glow": 0.9, "shadows": (-0.004, 0.006, 0.012), "left": 0.35}


@picture("CoverWailingCaverns")
def wailing():
    shot(11, 34, 2.0, 0.24)
    fog("#4f9a78", "#2a5a50", near=36, range=70, top=9, most=0.85, shine="#e0ffc0", halo=0.4, tight=24)
    backdrop((0, "#1b4a38"), (1, "#0c2018"))
    ambient("#86c0a8", "#3a6a54", 1.25)
    lamp(-7, 9, 4, "#e8ffb0", 1500, 1.5)
    lamp(8, 10, 5, "#7affd0", 1500, 1.5)
    lamp(-19, 9, 4, "#5ad8a8", 1800, 1.5)
    lamp(-32, 8, 4, "#5ad8a8", 1500, 1.5)
    stone = matter("#141d18", "#35483a", "#74866a", scale=0.28, bump=1.0, detail=9, top=("#3f7a2c", 0.5))
    moss = matter("#16301a", "#2f6128", "#6d9c3c", scale=0.5, bump=0.7)
    leaves, stem = foliage("#0c2a12", "#2a6a26", "#86b83c"), matter("#1c2c14", "#3d5a24", "#6d8a3a", scale=1.5)
    scales = matter("#0c3a24", "#1f8a4c", "#8fe07a", scale=1.6, rough=0.35, bump=0.7, coat=0.5, vary=0.0)
    belly = matter("#6a7a2c", "#b8b84c", "#efe08a", scale=2.0, rough=0.5, vary=0.0)
    cave(stone, 11.5, 17, 3, 3.6, 0.34, (-3, 8, 7, 5))
    height = lambda x, y: 0.25 * fbm(np.stack([x * 0.3, y * 0.3, 0 * x], -1), 4) + 1.3 * np.clip((np.hypot(x + 0.3, y * 1.0 + 1.5) - 6.5) / 6, -0.6, 1)
    land(height, moss, (-52, 34), (-32, 24))
    skin(lambda u, v: (-60 + 100 * u, -33 + 54 * v, 0 * u - 0.12), 2, 2, water("#04231b", rough=0.04, waves=0.25, scale=1.2, shine=("#37ffa0", 0.05)))
    # The great serpent, coiled on a rock in the pool.
    rock(0, 0.8, -0.5, (3.9, 3.0, 1.3), stone, 5, 5, 14, 0.1)
    turns = np.linspace(0, 1, 150)
    angle = 0.6 + turns * TAU * 2.35
    far = 2.7 - 1.5 * turns ** 1.1
    body = np.stack([far * np.cos(angle), 0.9 + far * 0.8 * np.sin(angle), 0.85 + 2.0 * turns ** 1.25], -1)
    neck = curve([body[-1], (0.55, 0.3, 3.7), (0.95, 0.2, 5.1), (0.35, -0.2, 6.6), (-0.55, -0.9, 7.35), (-1.25, -1.5, 7.2)], 12)[1:]
    path = np.concatenate([body, neck])
    thick = np.concatenate([np.linspace(0.12, 0.68, 60), np.full(90, 0.68), 0.68 - 0.24 * np.linspace(0, 1, len(neck)) + 0.2 * np.exp(-((np.linspace(0, 1, len(neck)) - 0.78) / 0.12) ** 2)])
    tube(path, thick, scales, 22)
    front = path.copy()
    front[150:, 0] -= 0.13
    front[150:, 1] -= 0.17
    tube(front[152:], thick[152:] * 0.84, belly, 16)
    sculpt([("ball", (0, 0, 0), (0.62, 0.5, 0.34)), ("ball", (-0.5, 0, -0.06), (0.5, 0.36, 0.2)), ("bone", (-0.2, 0.3, 0.2), (0.35, 0.46, 0.42), 0.12, 0.03), ("bone", (-0.2, -0.3, 0.2), (0.35, -0.46, 0.42), 0.12, 0.03),
            ("bone", (-0.1, 0, -0.32), (-0.82, 0, -0.42), 0.17, 0.1)], scales, 0.03, 0.1, None, -1.4, -1.6, 7.3, 0.4, 1.5, 0.12)
    for side in (-1, 1):
        sphere(-1.9 + 0.2 * side, -1.98 + 0.5 * side, 7.62, 0.12, lit("#ffe070", 9))
    for x, y, h, r in ((-4.6, -0.8, 1.7, 0.95), (-5.6, -1.6, 1.0, 0.6), (4.7, -0.6, 2.1, 1.15), (5.8, -1.4, 1.2, 0.7), (-9.2, 2, 2.6, 1.5), (-14, 3, 3.0, 1.7), (9.6, 2.4, 3.2, 1.7), (-19.5, 1, 2.2, 1.3), (-6.9, 4.6, 3.0, 1.6)):
        mushroom(x, y, h, r, lit("#4fe8a8", 1.1, "#0f5a44"), stem, max(0, float(height(np.array([x]), np.array([y]))[0])) - 0.1, int(x * 3), 0.1, h * 60)
    vines([(x, y, 11, l) for x, y, l in ((-6.5, 3, 4.6), (-4.6, 5, 3.4), (4.4, 2, 5.2), (6.6, 4, 4.0), (8.2, 1, 5.4), (-10, 2, 5.0), (-13, 4, 6), (-17, 2, 5), (12, 3, 5), (-8, -4, 3.4), (3.4, 6, 3), (-22, 4, 6), (-26, 2, 5))], stem, leaves, 3, 0.06)
    bush([(x, y, max(0.1, float(height(np.array([x]), np.array([y]))[0])) + 0.2) for x, y in scatter_xy(46, (-34, 18), (-8, 12), 5, ((0, 0, 5.2),))], leaves, 1.1, 260, 0.34, 2)
    grass(9000, (-34, 20), (-12, 12), 0.7, leaves, height, 4, ((0, 0, 4.6),), 0.3, 0.035)
    boulders([(-24, -14, 2.4), (13, -15, 2.0), (-10.5, -19, 1.2)], matter("#060a08", "#121c16", "#26362a", scale=0.4, bump=1.0), 9)
    panel((-6, -7, 16), (-0.6, 0, 4), "#f0ffd0", 9500, 4)
    panel((7, -9, 6), (0, 0, 4), "#8affc8", 900, 3)
    ray(-2.4, 5, 15, 9, 15.5, "#c8ffb8", 0.26, 0.16, 2)
    ray(0.8, 7, 15, 5, 15.5, "#e0ffcc", 0.22, 0.06, 5)
    lamp(3.5, -4, 1.2, "#48ffa8", 300, 0.6)
    lamp(-3.6, -3.4, 0.9, "#48ffa8", 240, 0.6)
    sparks((-1, 0, 4), (9, 4, 2.6), 170, "#b8ff8a", 5, (0.014, 0.036), 3)
    return {"exposure": 0.55, "glow": 0.9, "shadows": (0.0, 0.008, 0.004), "left": 0.4}


@picture("CoverMaraudon")
def maraudon():
    shot(13, 40, 2.4, 0.22)
    fog("#7a4aa8", "#45306e", near=42, range=80, top=12, most=0.85, shine="#ffc0ff", halo=0.45, tight=22)
    backdrop((0, "#3a1f60"), (1, "#140c28"))
    ambient("#a894d8", "#6a4a98", 1.15)
    for x, p in ((-8, 1800), (9, 1800), (-20, 2200), (-34, 2200), (20, 1800)):
        lamp(x, 12, 5, "#c880ff" if x % 4 else "#60d8ff", p, 1.6)
    stone = matter("#17131f", "#3c3350", "#7d6c98", scale=0.22, bump=1.0, detail=9, top=("#4a7a3a", 0.42))
    earth = matter("#1a1622", "#3a3048", "#66587a", scale=0.4, bump=0.8, top=("#3f6a34", 0.55))
    door = masonry("#1c1824", "#4c4260", "#9486ac", (1.6, 0.8), scale=0.3)
    violet, teal = gem("#4a1080", "#d060ff", 1.7), gem("#0a4a60", "#50f0ff", 1.3)
    leaves, stem = foliage("#12240e", "#3a6a22", "#92b848"), timber("#17100c", "#3a2a1c", "#66482e")
    cave(stone, 13.5, 20, 6, 4.0, 0.3, (3, 9, 8, 5))
    height = rolling(0.2, 1.4, 6, 9, 3, 0.4)
    land(height, earth, (-64, 40), (-38, 26))
    # The gate of the centaurs, between two horns of stone.
    with group(0, 5.5, 0):
        plate(frame(9.0, 9.4), [arch(4.8, 7.0, "flat")], 2.4, door, 0.06)
        plate([(-5.4, 9.2), (-4.9, 10.6), (4.9, 10.6), (5.4, 9.2)], (), 3.0, door, 0.08)
        plate(arch(4.9, 7.1, "flat"), (), 0.1, streaks(((0.0, "#3a0a70"), (0.5, "#b040ff"), (1.0, "#ffd8ff")), 2.2, (0.7, 0.7, 0.16)), y=0.9)
        for side in (-1, 1):
            horn(side * 4.7, -1.1, 0, 12.6, 0.95, door, side * 0.3, 0, 0.3)
            tube([(side * 3.2, -1.3, 8.0), (side * 2.0, -1.4, 8.8), (0, -1.5, 9.0)], [0.12, 0.16, 0.12], lit("#d880ff", 5))
            bowl(side * 4.1, -3.6, 0, stone, side + 4, 300, 1.0, VIOLET, "#c060ff", 1.4)
        lamp(0, -2.4, 3.4, "#c060ff", 2600, 1.6)
        lamp(0, 3.4, 5, "#c060ff", 1800, 1.6)
    stairs(0, 0.6, -0.5, 6.4, 0.28, 0.8, 5, door)
    for x, y, h, m, c, s in ((-8.2, 1.2, 4.6, violet, 9, 1), (8.4, 1.6, 5.4, violet, 9, 2), (-12.5, 5, 6.8, violet, 9, 3), (12.4, 6, 6.2, teal, 8, 4), (-17.5, 3, 4.0, teal, 7, 5), (17.4, 2, 4.4, violet, 7, 6), (-23, 7, 7.0, violet, 9, 7), (-30, 3, 4.6, violet, 7, 8), (5.9, -4.6, 1.7, teal, 6, 9), (-5.9, -5.0, 1.8, violet, 6, 10), (-36, 9, 6.5, teal, 8, 11)):
        crystals(x, y, h, m, c, float(height(np.array([x]), np.array([y]))[0]) - 0.2, s)
        lamp(x, y - h * 0.5, h * 0.45, "#c060ff" if m is violet else "#50e8ff", h * 110, 0.8)
    # A waterfall on the right, that feeds a pool.
    fall(10.4, 17, 13, 3.2, 14, streaks(((0.0, "#3a3a78"), (0.5, "#9a9ae0"), (1.0, "#f0ecff")), 0.9, (0.9, 0.9, 0.12), torn=0.8), 2, 1.5)
    skin(lambda u, v: (-70 + 120 * u, -12 + 5 * v - 14, 0 * u + 0.1), 2, 2, water("#120a28", rough=0.05, waves=0.3))
    for x, h, s in ((-10.4, 7.5, 2), (6.8, 6.4, 5), (-20.5, 8, 7)):
        tree(x, 9, h, stem, leaves, 0, s, 0.05, 0.4, dense=5000, leaf=0.36)
    vines([(x, y, 13, l) for x, y, l in ((-5.4, 7, 4), (-7, 9, 6), (5.6, 8, 5), (7.6, 10, 6), (-14, 6, 6), (-18, 8, 7), (14, 9, 6), (-26, 8, 7))], stem, leaves, 3, 0.07)
    bush([(x, y, float(height(np.array([x]), np.array([y]))[0]) + 0.2) for x, y in scatter_xy(36, (-40, 22), (-8, 12), 8, ((0, 0, 6),))], leaves, 1.0, 220, 0.34, 2)
    grass(7000, (-40, 22), (-14, 10), 0.6, leaves, height, 5, ((0, 0, 4.4),), 0.25, 0.035)
    boulders([(-30, -18, 2.6), (15, -19, 2.3), (-11, -24, 1.3)], matter("#08060c", "#16121e", "#2c2438", scale=0.4, bump=1.0), 9)
    panel((-7, -12, 16), (0, 4, 6), "#ffe0f8", 7000, 5)
    sparks((0, 1, 5), (11, 4, 3), 190, "#f0a8ff", 5, (0.014, 0.04), 3)
    return {"exposure": 0.45, "glow": 1.0, "shadows": (0.006, 0.0, 0.014), "left": 0.4}


@picture("CoverBlackfathomDeeps")
def blackfathom():
    shot(13, 40, 2.6, 0.24)
    fog("#3f86a8", "#205478", near=42, range=80, top=13, most=0.88, shine="#d8f8ff", halo=0.45, tight=18)
    backdrop((0, "#1b5272"), (1, "#0a2034"))
    ambient("#78b4d0", "#2c6888", 1.1)
    for x, p in ((-9, 1500), (10, 1500), (-22, 2400), (-36, 2400), (21, 2000)):
        lamp(x, 15, 5, "#6adcff" if x % 2 else "#80ffd8", p, 1.6)
    stone = matter("#101a22", "#2c4050", "#61808e", scale=0.22, bump=1.0, detail=9)
    marble = matter("#5a7684", "#a4bec8", "#eaf6f8", scale=0.6, bump=0.5, rough=0.5, dirt=("#1c3a3a", 1.2))
    kelp = foliage("#06241e", "#146048", "#4ab48a")
    cave(stone, 13.5, 24, 9, 4.2, 0.3, (1, 9, 9, 6))
    skin(lambda u, v: (-90 + 150 * u, -39 + 66 * v, 0 * u), 2, 2, water("#04202e", rough=0.03, waves=0.28, scale=0.9, shine=("#4ad8ff", 0.05)))
    # A sunken shrine of the moon.
    for size, z in ((15, -0.35), (12.4, 0.1), (10.2, 0.5)):
        turned([(size / 2, z), (size / 2, z + 0.42), (size / 2 - 0.25, z + 0.5), (0.01, z + 0.5)], marble, 56, 0, 4)
    for k, a in enumerate(np.linspace(0.12, math.pi - 0.12, 5)):
        broken = k in (1,)
        column(4.4 * math.cos(a), 4.6 + 2.6 * math.sin(a), 0.5, 5.0 if broken else 8.2, marble, 0.98, broken, 16, k)
    for x, h, b, l in ((-7.4, 5.2, True, 0.04), (7.8, 7.6, False, -0.05), (-12.2, 8.8, False, 0.06), (12.8, 4.2, True, 0.1), (-18.6, 5.0, True, -0.08), (-24.5, 9.0, False, 0.03), (-32, 6.0, True, 0.05), (18.6, 8.4, False, 0.05)):
        column(x, 7 + abs(x) * 0.15, 0.62, h, marble, -0.4, b, 16, int(x), lean=l)
    ring = np.linspace(0.06, math.pi - 0.06, 40)
    tube([(4.4 * math.cos(a), 4.6 + 2.6 * math.sin(a), 9.25) for a in ring], 0.42, marble, 8, 0.1)
    # The moon of the shrine: a crescent that holds its light.
    outer = [(2.05 * math.cos(a), 2.05 * math.sin(a)) for a in np.linspace(math.radians(58), math.radians(302), 50)]
    inner = [(0.62 + 1.66 * math.cos(a), 1.66 * math.sin(a)) for a in np.linspace(math.radians(282), math.radians(78), 44)]
    with group(-0.1, 3.9, 4.9, lean=-0.35):
        plate(outer + inner, (), 0.5, lit("#d8f8ff", 3.0, "#4ab8f0"), 0.12)
    sphere(0.55, 3.8, 4.95, 0.62, lit("#f0ffff", 7.0, "#7fdcff"))
    turned([(0.9, 0.95), (0.8, 1.2), (0.42, 1.5), (0.36, 2.3), (0.6, 2.7), (0.7, 2.85), (0.01, 2.85)], marble, 32, 0, 3.9)
    lamp(0.3, 2.0, 5.0, "#8fe4ff", 1500, 1.0)
    lamp(0.3, 6.4, 4.0, "#8fe4ff", 900, 1.0)
    halo(0.3, 3.0, 4.95, 9, "#8fe4ff", 0.35)
    for x, y, h in ((-3.6, -2.4, 1.3), (3.9, -2.8, 1.6), (-9.6, 0.5, 2.2), (9.8, 0.2, 2.4), (-15.5, 2, 2.0), (-21, 0, 2.6)):
        crystals(x, y, h, gem("#0c4a6a", "#6ae4ff", 1.4), 6, -0.2, int(x))
    vines([(x, y, 14, l) for x, y, l in ((-6.4, 9, 6), (6.6, 10, 5), (9.2, 9, 7), (-10.4, 8, 6), (-15, 9, 7), (-20, 10, 8), (14, 10, 7), (-28, 10, 8))], kelp, kelp, 3, 0.07)
    stalagmites([(-16.5, 9, 5), (15.4, 9, 4.6), (-27, 10, 6), (22, 10, 6), (-36, 8, 5), (-14.4, 4, 1.8), (10.8, 5, 1.6)], stone, 2)
    boulders([(-30, -16, 2.4, -0.6), (15, -18, 2.0, -0.6), (-12, -22, 1.1, -0.5), (6.6, 0.4, 0.8, -0.2), (-6.2, 0.2, 0.9, -0.2)], stone, 9)
    panel((2, -4, 26), (0, 4, 3), "#c0f0ff", 9000, 5)
    ray(0.6, 8, 18, 13, 18.5, "#a8ecff", 0.28, 0.06, 2)
    ray(-3.4, 11, 18, 8, 18.5, "#d0f8ff", 0.2, 0.16, 5)
    sparks((0, 0, 4), (9, 4, 3), 140, "#c0f4ff", 4, (0.014, 0.036), 3)
    return {"exposure": 0.45, "glow": 0.9, "shadows": (-0.004, 0.003, 0.016), "left": 0.4}


@picture("CoverRazorfenKraul")
def razorfen_kraul():
    shot(13, 40, 2.2, 0.2)
    fog("#c07838", "#7a4a34", near=40, range=95, top=15, most=0.9, shine="#ffe0a0", halo=0.6, tight=24)
    backdrop((0, "#e0a052"), (0.4, "#c87a44"), (0.8, "#6a4a58"), (1, "#3a3450"), clouds=("#ffc890", "#7a4a4a", 0.5, 2.4), glow=((0.62, 0.36), "#ffe8a8", 0.55, 0.85), seed=4.0)
    ambient("#9a88a8", "#b87a48", 0.5)
    root, spike = matter("#2a1810", "#6b4028", "#b07a4c", scale=0.7, bump=1.0, stretch=(1, 1, 1)), matter("#5a4030", "#b8946a", "#f0dcb0", scale=0.8, bump=0.4)
    dirt = matter("#2c1a10", "#6b4526", "#a87844", scale=0.4, bump=0.8)
    hide, straw, pole = matter("#3a2014", "#7e4e2c", "#c08a54", scale=0.8, bump=0.6), matter("#3a2812", "#86662e", "#c8a458", scale=1.2, stretch=(3, 3, 0.4), bump=1.0), timber()
    height = rolling(0.15, 2.2, 8, 13, 2, 0.4)
    land(height, dirt, (-66, 44), (-38, 140))
    ridge(260, 0.34, matter("#5a3a30", "#8a5a44", "#b88462", scale=0.03, bump=0.6), 0.14, 3)
    # Thorns as thick as trees, that close over the way in.
    for x, y, h, s, r in ((-1, 2.6, 11.4, 1, 1.0), (1, 5.4, 12.8, 2, 1.15), (-1, 8.6, 10.0, 3, 0.95)):
        side = x
        thorn([(side * 6.4, y, -1.5), (side * 7.2, y + 0.4, 3.6), (side * 5.0, y, 8.6), (side * 0.2, y - 0.4, h), (-side * 4.6, y, h - 2.8), (-side * 6.0, y + 0.6, h - 7.4), (-side * 4.6, y + 0.8, h - 9.6)], r, root, 24, 2.3, s, spike)
    for x, y, h, s, b in ((-12.5, 6, 11, 5, 1), (13.4, 5, 12, 6, -1), (-19, 10, 13, 7, -1), (20, 12, 12, 8, -1), (-27, 7, 10, 9, 1), (-35, 14, 15, 10, 1), (-46, 10, 11, 11, 1)):
        thorn([(x, y, -1), (x + 1.2 * b, y, h * 0.4), (x + 3.4 * b, y - 0.6, h * 0.8), (x + 7.0 * b, y - 1, h * 0.92), (x + 9.0 * b, y - 1, h * 0.62), (x + 8.0 * b, y - 1, h * 0.42)], 0.9, root, 22, 2.0, s, spike)
    for x, y, h, s in ((-29, 40, 20, 12), (9, 46, 22, 13), (30, 40, 18, 14), (-58, 50, 24, 15)):
        thorn([(x, y, -2), (x + 3, y, h * 0.5), (x - 2, y, h * 0.86), (x - 9, y, h), (x - 14, y, h * 0.7)], 1.7, root, 20, 4.0, s, spike)
    warm = lit("#ffc060", 6.0, "#ff7a1a")
    hut(0.3, 9.5, 2.7, 5.4, hide, straw, pole, 0, 0.0, 3, warm)
    hut(-9.8, 12, 2.3, 4.6, hide, straw, pole, float(height(np.array([-9.8]), np.array([12.0]))[0]), 0.3, 5, warm)
    hut(10.4, 14, 2.4, 4.8, hide, straw, pole, float(height(np.array([10.4]), np.array([14.0]))[0]), -0.3, 6, warm)
    for side in (-1, 1):
        beam((side * 3.4, 0.4, -0.3), (side * 3.5, 0.4, 3.6), 0.13, pole)
        skull(side * 3.5, 0.2, 3.5, 0.95, spike, matter("#0a0605", "#140c0a", scale=1.0), side * -0.2)
        torch(side * 4.7, -0.4, 2.9, pole, side + 4, 420, 0.8, stand=3.2)
    palisade([(-16, -0.5), (-11, 0.6), (-7.6, 0.2)], 2.6, pole, 0.2, 4)
    palisade([(7.6, 0.2), (12, 0.8), (18, -0.4)], 2.6, pole, 0.2, 6)
    scree(70, (-34, 18), (-14, 8), (0.1, 0.6), dirt, 2, height, 4)
    grass(3000, (-40, 24), (-12, 14), 0.6, foliage("#4a3a14", "#8a7430", "#c8b058"), height, 5, ((0, 0, 4),), 0.2, 0.04)
    boulders([(-30, -20, 2.4), (15, -21, 2.0)], matter("#0c0806", "#22150e", "#40291a", scale=0.4, bump=1.0), 9)
    sun((0.5, -0.75, -0.42), "#ffcf90", 3.2, 0.05)
    sun((-0.4, 0.8, -0.5), "#a8a0c8", 0.9, 0.1)
    mist(30, 3.0, 9, "#e8b070", 0.5, 2)
    sparks((0, 0, 4), (12, 5, 3), 90, "#ffe8b0", 2.4, (0.012, 0.03), 3)
    return {"exposure": 0.1, "glow": 0.7, "shadows": (0.012, 0.0, 0.012), "left": 0.4}


@picture("CoverRazorfenDowns")
def razorfen_downs():
    shot(13, 40, 2.2, 0.2)
    fog("#4f8894", "#2c4a60", near=40, range=80, top=13, most=0.92, shine="#d0fff0", halo=0.5, tight=24)
    backdrop((0, "#5a94a0"), (0.45, "#35607a"), (1, "#121e34"), clouds=("#7ab0b8", "#22384c", 0.55, 2.4), glow=((0.62, 0.4), "#b8f0e0", 0.55, 0.7), disc=((0.56, 0.78), "#e8fff4", 0.1, 1.0), seed=6.0, stars=0.5)
    ambient("#5a8aa8", "#3a6068", 0.5)
    root, bone = matter("#141416", "#3a3a40", "#76767a", scale=0.7, bump=1.0), matter("#6a7068", "#b4b8a4", "#f0f0dc", scale=0.8, bump=0.5, dirt=("#2c3a38", 0.7))
    earth = matter("#12181a", "#2e3c3c", "#5c6e66", scale=0.4, bump=0.8)
    height = rolling(0.15, 2.0, 8, 13, 5, 0.4)
    land(height, earth, (-66, 44), (-38, 140))
    ridge(260, 0.32, matter("#22363e", "#38525a", "#5a7a80", scale=0.03, bump=0.6), 0.14, 7)
    for x, y, h, s, r in ((-1, 6.4, 12.4, 1, 1.0), (1, 8.4, 11.0, 2, 1.0)):
        thorn([(x * 7.4, y, -1.5), (x * 8.2, y + 0.4, 4.0), (x * 5.6, y, 9.4), (x * 0.2, y - 0.4, h), (-x * 4.8, y, h - 2.4), (-x * 6.8, y + 0.6, h - 7.0), (-x * 5.4, y + 0.8, h - 9.2)], r, root, 24, 2.4, s, bone)
    for x, y, h, s, b in ((-13.5, 6, 10, 5, 1), (14, 6, 11, 6, -1), (-21, 11, 13, 7, -1), (22, 12, 12, 8, -1), (-30, 7, 9, 9, 1), (-40, 12, 13, 10, 1)):
        thorn([(x, y, -1), (x + 1.2 * b, y, h * 0.4), (x + 3.4 * b, y - 0.6, h * 0.8), (x + 7.0 * b, y - 1, h * 0.92), (x + 9.0 * b, y - 1, h * 0.62)], 0.8, root, 20, 2.0, s, bone)
    # The skull of a giant on a hill of bones.
    fel = lit("#7dffcc", 7.0, "#1f9a78")
    turned(curve([(5.6, -0.5), (4.6, 0.5), (3.0, 1.4), (1.0, 1.9), (0.01, 2.0)], 6), bone, 60, 0, 2.6, 0, wobble=0.3, seed=3)
    skull(0, 1.4, 1.5, 5.6, bone, matter("#050808", "#0c1414", scale=1.0), 0.12, -0.05, True, fel)
    lamp(-0.6, -2.8, 5.0, "#5dffc0", 900, 0.8)
    lamp(0, 4.5, 6, "#5dffc0", 1400, 1.4)
    pick = np.random.default_rng(4)
    for k in range(70):
        a, far = pick.uniform(0, TAU), pick.uniform(2.6, 6.2)
        x, y = far * math.cos(a), 2.0 + far * 0.75 * math.sin(a)
        z = max(0.05, 2.0 * (1 - far / 6.0))
        way = pick.uniform(0, TAU)
        long = pick.uniform(0.5, 1.1)
        d = np.array([math.cos(way), math.sin(way), pick.uniform(-0.2, 0.4)]) * long / 2
        tube([np.array([x, y, z]) - d, np.array([x, y, z]) - d * 0.8, np.array([x, y, z]) + d * 0.8, np.array([x, y, z]) + d], [0.11, 0.055, 0.055, 0.11], bone, 6)
    for x, y, s, t in ((-4.4, -0.8, 0.9, 0.4), (4.6, -0.6, 1.0, -0.5), (2.9, -1.8, 0.8, 0.2), (-2.6, -2.0, 0.75, -0.3), (-6.4, 1.2, 0.9, 0.7), (6.6, 1.0, 0.85, -0.8)):
        skull(x, y, 0.05, s, bone, matter("#050808", "#0c1414", scale=1.0), t, 0.15, False)
    ribs(-14.5, 1.2, -0.5, 8, 4.6, bone, 8, 0.25, 3)
    ribs(12.6, 0.6, -0.6, 7, 4.0, bone, 7, -0.35, 5)
    for side in (-1, 1):
        bowl(side * 6.4, -1.8, 0, root, side + 5, 380, 1.1, FEL, "#6dff90", 1.6)
    grass(2500, (-40, 24), (-12, 14), 0.5, foliage("#1c2a26", "#3e5a50", "#6a8a78"), height, 5, ((0, 0, 5),), 0.2, 0.04)
    boulders([(-30, -20, 2.4), (15, -21, 2.0)], matter("#080a0c", "#151c20", "#2a363c", scale=0.4, bump=1.0), 9)
    sun((0.55, 0.8, -0.5), "#a8e0e8", 2.0, 0.04)
    panel((-9, -12, 12), (0, 1, 4), "#c0f0e8", 2600, 6)
    mist(16, 1.6, 4.5, "#7ab8b8", 0.55, 2)
    mist(4.5, 0.8, 2.4, "#6aa8a8", 0.35, 5)
    sparks((0, 0, 4.5), (9, 4, 3), 130, "#8affd0", 5, (0.012, 0.034), 3)
    return {"exposure": 0.2, "glow": 0.9, "shadows": (0.0, 0.006, 0.014), "left": 0.4}


@picture("CoverRagefireChasm")
def ragefire():
    shot(14, 44, 3.0, 0.24)
    fog("#8a3a16", "#40201c", near=44, range=80, top=12, most=0.86, shine="#ffb868", halo=0.45, tight=22)
    backdrop((0, "#6a240c"), (1, "#1c0c0a"))
    ambient("#6a5470", "#b0502a", 0.5)
    stone = matter("#140c0a", "#3f241c", "#865242", scale=0.2, bump=1.0, detail=9)
    log, iron, bone = timber("#1c0f08", "#5a301a", "#96603a"), metal("#100d0c", "#342c2a", "#6e5e56"), matter("#6a4a34", "#c0a078", "#f4e4c0", scale=1.0)
    red = cloth("#4a0a08", "#a81e14", None, ("#1a0504", lambda n, x, y: n.times(n.math("LESS_THAN", n.math("ABSOLUTE", n.plus(n.math("ABSOLUTE", n.times(x, 1.6)), n.times(y, -0.7))), 0.07), n.math("LESS_THAN", n.math("ABSOLUTE", y), 0.24))))
    cave(stone, 14.5, 24, 12, 4.6, 0.27, (0, 10, 9, 4))
    skin(lambda u, v: (-90 + 150 * u, -43 + 75 * v, -2.6 + 0 * u), 2, 2, lava(0.62, 0.16, 5.0))
    # The ground breaks into a bridge over the fire.
    for x, y, s in ((-9.5, 2, 5.2), (9.8, 2.5, 5.4), (-17, 5, 6.0), (18, 6, 6.4), (-26, 3, 5.6), (-37, 7, 7.5), (0, 9.5, 6.4)):
        rock(x, y, -2.3, (s * 1.15, s * 0.9, 2.7), stone, int(x * 3) + 90, 5, 14, 0.08)
    for a in np.arange(-6.2, 6.3, 0.52):
        block(a, -1.0, 0.18 - 0.012 * (36 - a * a) * 0.5, (0.46, 3.0, 0.2), log, 0.1, int(a * 9), cuts=3)
    for y in (-2.6, 0.6):
        for x in (-6.2, -3.1, 0, 3.1, 6.2):
            beam((x, y, -0.4), (x, y, 1.5), 0.13, log, seed=int(x))
        rope((-6.2, y, 1.4), (0, y, 1.3), 0.35, 0.05, bone)
        rope((0, y, 1.3), (6.2, y, 1.4), 0.35, 0.05, bone)
    # The gate of the orcs.
    with group(0, 7.0, 0):
        for side in (-1, 1):
            tube([(side * 4.0, 0, -1), (side * 3.9, 0, 4.0), (side * 3.5, 0, 8.6)], [0.85, 0.72, 0.6], log, 10, 0.15, 3)
            for z in (1.2, 3.4, 5.8, 7.9):
                turned([(0.86, -0.18), (0.94, 0), (0.86, 0.18)], iron, 14, side * (4.0 - z * 0.055), 0, z)
            horn(side * 4.2, -0.4, 7.4, 5.0, 0.55, bone, side * 0.42, 0, 0.35)
            horn(side * 4.8, -0.6, 3.2, 3.0, 0.36, bone, side * 0.7, 0, 0.3)
            torch(side * 3.8, -1.2, 5.0, iron, side + 4, 800, 1.1)
            drape(side * 6.6, -0.7, 8.0, 2.4, 5.4, red, 0.02, side)
            beam((side * 5.2, -0.6, 8.0), (side * 8.0, -0.6, 8.2), 0.15, log)
        beam((-5.4, 0, 8.4), (5.4, 0, 8.4), 0.6, log)
        beam((-4.6, 0, 9.8), (4.6, 0, 9.8), 0.42, log)
        skull(0, -1.0, 7.8, 2.5, bone, matter("#0a0404", "#1a0a08", scale=1.0), 0, 0.06, True, lit("#ff8a2a", 5))
        for k in range(7):
            horn(-3.6 + k * 1.2, 0, 9.9, 1.7, 0.2, bone, (k - 3) * 0.12)
        plate(arch(7.0, 8.0, "flat"), (), 0.1, matter("#0a0504", "#1c0e0a", "#38201a", scale=0.4), y=3.4)
        for side in (-1, 1):
            bowl(side * 2.2, 1.6, 0, iron, side + 8, 900, 1.0, FIRE, "#ff8a30", 1.6)
        lamp(0, 1.2, 5.0, "#ff8a34", 1500, 1.0)
    for x, y, w, h, z in ((-13.5, 20, 1.5, 24, 21), (14.6, 21, 1.8, 24, 21), (-31, 21, 2.0, 24, 21)):
        fall(x, y, z, w, h, molten(3.8, 1.2), int(x), 1.2)
        lamp(x, y - 4, 1, "#ff5a14", 2600, 1.4)
    for x, y, p in ((-6, -8, 1500), (7, -9, 1500), (-18, -6, 2200), (17, -6, 2000), (-32, -4, 2600), (0, -18, 1200)):
        lamp(x, y, -1.2, "#ff5a18", p, 1.2)
    for a, b in (((-8.2, 4, 15), (-3.6, 6.6, 9.8)), ((8.2, 4, 15), (3.6, 6.6, 9.8))):
        chain(a, b, 0.6, iron, 0.36)
    for x, y in ((-10.4, 0.2), (10.8, 0.6), (-17.5, 1.6), (18.6, 3)):
        for k in range(4):
            horn(x + k * 0.8 - 1.2, y, 0.2, 2.0, 0.17, log, 0.1 * (k - 1.5))
    boulders([(-30, -22, 3.0, -2), (16, -24, 2.6, -2), (-13, -27, 1.6, -2)], matter("#070404", "#160c0a", "#2c1a14", scale=0.4, bump=1.0), 9)
    panel((-6, -16, 14), (0, 6, 6), "#ffb080", 2600, 7)
    sparks((0, 0, 5), (12, 6, 4), 260, "#ffa040", 7, (0.012, 0.04), 3)
    return {"exposure": 0.4, "glow": 1.0, "shadows": (0.012, 0.0, 0.008), "left": 0.42}


@picture("CoverStratholme")
def stratholme():
    shot(24, 66, 3.2, 0.17)
    fog("#c24e16", "#4a1a14", near=62, range=120, top=26, most=0.9, shine="#ffb060", halo=0.6, tight=24)
    backdrop((0, "#e06a1c"), (0.35, "#a83c14"), (0.7, "#43191a"), (1, "#170d14"), clouds=("#a8401c", "#1a0d10", 0.72, 1.9),
             glow=((0.665, 0.3), "#ffb050", 0.7, 0.95), seed=8.0)
    ambient("#5a2c34", "#c8541c", 0.35)
    stone = masonry("#1b1718", "#4b4142", "#8c7b74", (1.7, 0.8), scale=0.2)
    road = matter("#120e0e", "#2e2625", "#54463f", scale=0.4, pattern="bricks", size=(1.1, 0.8), gap=0.08, rough=0.45, bump=1.0)
    plaster, roof, wood = matter("#2c211c", "#6b5444", "#a58a6c", scale=0.5), matter("#120d10", "#2c2126", "#51404a", scale=0.8, pattern="bricks", size=(0.7, 0.45), bump=0.9), timber("#0e0806", "#241610", "#412a1e")
    iron, glow, bark = metal("#0a0909", "#1d1a1a", "#3e3634"), lit("#ffb458", 9.0, "#ff6410"), matter("#0c0909", "#211917", "#3d302a", scale=1.0)
    height = rolling(0.12, 0.6, 30)
    land(height, road, (-90, 60), (-50, 120))
    # The gate of the city.
    wall(0, 10, 13, 13, stone, 3, [arch(6.6, 9.4, "gothic")], seed=1)
    for side in (-1, 1):
        tower(side * 8.6, 9, 3.3, 16.5, stone, roof, "cone", 6.2, glow, ((0, 0.62), (-0.5 * side, 0.36), (0.1, 0.86)), seed=side + 3)
        wall(side * 22, 13, 24, 10, stone, 2.4, seed=side + 8)
        torch(side * 4.6, 7.8, 5.4, iron, side + 2, 900, 1.2)

        drape(side * 8.6, 5.4, 11.6, 2.4, 6.2, cloth("#4a0c10", "#8a1c1c", "#c89a4a"), 0.02, side, 0.18)
    for x in np.linspace(-3.0, 3.0, 9):
        beam((x, 9.4, 5.2), (x, 9.4, 10), 0.13, iron, 0.0)
        horn(x, 9.4, 4.4, 0.1, 0.1, iron)
    for z in (5.8, 7.2, 8.6):
        beam((-3.3, 9.4, z), (3.3, 9.4, z), 0.1, iron, 0.0)
    fire(0, 16, 0, 10, 8, 4, 26000, strength=2.6, cards=5)
    # Houses that burn, on both sides of the road.
    for x, y, w, d, h, t, s in ((-17, 2, 7, 7, 6.6, 0.5, 1), (17.5, 1, 7.5, 7, 7.0, -0.45, 2), (-29, -3, 8, 8, 6.2, 0.35, 3), (29.5, 2, 8, 7, 7.6, -0.3, 4), (-43, 3, 8, 8, 7, 0.2, 5), (-58, -2, 9, 8, 6.6, 0.3, 6)):
        house(x, y, w, d, h, plaster, roof, wood, 0, t, glow, 1.15, s)
    for x, y, z, h, p, s in ((-15, -1, 8.6, 6.5, 7000, 1), (19.5, 1, 9.8, 7.5, 9000, 2), (-31, -6, 7.6, 6, 7000, 3), (31, 0, 9.4, 7, 7000, 4), (-13.4, -3.4, 0.2, 3.4, 2500, 5), (13, -3.6, 0, 2.6, 2000, 6), (-45, 0, 8, 6, 6000, 7)):
        fire(x, y - 3, z, h, h * 0.95, s, p, strength=2.6)
    for x, y, z, w, h, s, l in ((-19, 22, 10, 34, 26, 1, 0.3), (18, 24, 12, 34, 24, 2, 0.35), (-48, 20, 6, 40, 26, 3, 0.3), (46, 26, 8, 36, 26, 4, 0.3)):
        smoke(x, y, z, w, h, "#2a1416", 0.85, s, l)
    # Spires of the city beyond the walls.
    for x, y, r, h in ((-9, 70, 4, 30), (5, 95, 6, 46), (19, 80, 4, 30), (-32, 90, 5, 34), (38, 95, 5, 38), (-70, 100, 6, 36)):
        tower(x, y, r, h, stone, roof, "cone", r * 3.4, glow, ((0, 0.8),), crown=True)
    tree(-22.5, -10, 9, bark, None, seed=3, bend=0.5, thick=0.055)
    tree(24.5, -9, 8, bark, None, seed=8, bend=0.5, thick=0.055)
    scree(60, (-30, 26), (-22, 8), (0.12, 0.7), stone, 2, height, 5)
    barrel(-7.6, 1, 0, 0.6, 1.5, wood, iron)
    crate(-9.2, 0.4, 0, 1.4, wood, 0.4)
    crate(8.6, 1.2, 0, 1.6, wood, 0.8)
    sun((-0.6, 0.55, -0.4), "#8a7aa8", 1.0, 0.1)
    panel((0, -30, 14), (0, 8, 6), "#ff9a58", 5000, 14)
    sparks((0, -4, 9), (24, 12, 6), 420, "#ffa040", 7, (0.018, 0.06), 3)
    return {"exposure": 0.25, "glow": 1.0, "shadows": (0.01, 0.0, 0.014), "left": 0.4, "saturation": 1.02}


@picture("CoverOnyxiasLair")
def onyxia():
    shot(15.5, 46, 2.6, 0.2)
    fog("#8c4420", "#4a2a2c", near=46, range=80, top=14, most=0.86, shine="#ffc078", halo=0.5, tight=20)
    backdrop((0, "#7a3414"), (1, "#24100e"))
    ambient("#7a6078", "#b0582c", 0.6)
    stone = matter("#1a100d", "#4a3028", "#92684f", scale=0.18, bump=1.0, detail=9)
    ground = matter("#140c0a", "#3a251e", "#74503e", scale=0.3, bump=1.0, glow=("#ff6a14", 7.0, 0.42))
    scales = matter("#17121e", "#3f3450", "#8f7ca2", scale=0.7, rough=0.45, bump=0.6, coat=0.3, vary=0.0)
    belly = matter("#4a2a20", "#8f5a3c", "#cf9a66", scale=1.4, rough=0.55, vary=0.0)
    bone = matter("#5a4636", "#b89c78", "#f0e0bc", scale=1.0, bump=0.3)
    n = Nodes()
    vein = n.noise(n.add("TexCoord", out="Object"), 0.9, 6.0, 0.6, 0.6)
    skin_color = n.ramp(vein, (0.3, "#3a0f12"), (0.55, "#7c2418"), (0.8, "#b5482a"))
    membrane = n.finish(n.add("MixShader", {0: 0.55, 1: n.add("BsdfDiffuse", {"Color": skin_color}), 2: n.add("BsdfTranslucent", {"Color": n.mix(0.5, skin_color, rgb("#ff7a30"))})}))
    cave(stone, 17.5, 26, 14, 5.0, 0.24, (2, 12, 11, 5))
    height = lambda x, y: 0.5 * fbm(np.stack([x * 0.2, y * 0.2, 0 * x], -1), 5) + 1.5 * np.clip((np.hypot(x, y * 1.2) - 10) / 14, 0, 1)
    land(height, ground, (-84, 54), (-45, 34))
    rock(0.4, 1.2, -1.2, (7.2, 4.6, 2.0), stone, 33, 5, 16, 0.08, 0.1)
    dragon(scales, belly, bone, membrane, 0.8, 1.0, 0.55, 0.42, 0.84, lit("#ffd23a", 12))
    fire(-5.3, -1.6, 8.0, 8.4, 4.2, 3, 0, strength=2.4, cards=4, lean=-2.05)
    lamp(-8.0, -2.6, 6.2, "#ff9040", 3600, 1.2)
    lamp(-11.5, -2.4, 4.4, "#ff7a2a", 2600, 1.4)
    shell = matter("#1a1218", "#3a2a36", "#74586a", scale=2.2, rough=0.5, bump=0.8, glow=("#ff7a1a", 5.0, 0.5))
    for x, y, s, l in ((-9.4, -2.0, 1.5, 0.2), (-8.0, -3.0, 1.2, -0.25), (-10.8, -1.2, 1.3, 0.3), (8.6, -3.4, 1.5, -0.2), (10.0, -2.6, 1.8, 0.15), (11.4, -3.6, 1.3, 0.3), (-19, 1, 2.0, 0.1), (-20.8, 0.2, 1.6, -0.3), (17, 2, 2.0, 0.2)):
        egg(x, y, float(height(np.array([x]), np.array([y]))[0]) - 0.15, s, shell, l)
        lamp(x, y - 1.6, 0.8, "#ff7a24", 90, 0.4)
    for x, y, w, h, z in ((-17, 24, 1.7, 26, 24), (17.5, 23, 1.9, 26, 24), (-37, 24, 2.0, 26, 24)):
        fall(x, y, z, w, h, molten(3.4, 1.1), int(x), 1.2)
        lamp(x, y - 5, 2, "#ff6a1c", 4200, 1.4)
    ribs(-27, 2, 0, 9, 4.0, bone, 8, 0.4, 4)
    stalagmites([(-14.5, 8, 4.4), (14, 10, 5.4), (-24, 9, 5.8), (22, 8, 5.4), (-34, 10, 6.4), (-46, 8, 6)], stone, 5)
    boulders([(-34, -20, 3.4, -0.4), (18, -23, 2.8, -0.4), (-14, -28, 1.6, -0.3)], matter("#070504", "#160e0b", "#2c1c16", scale=0.4, bump=1.0), 9)
    panel((10, 9, 17), (0, 1, 7), "#ffb478", 6500, 6)
    panel((-12, -16, 16), (0, 0, 6), "#ffe0c8", 5200, 7)
    sparks((-3, -1, 6), (13, 6, 4), 260, "#ffa040", 7, (0.014, 0.045), 3)
    return {"exposure": 0.45, "glow": 0.95, "shadows": (0.01, 0.0, 0.01), "left": 0.42}


@picture("CoverBarrowDeeps")
def barrow():
    shot(13, 40, 2.2, 0.2)
    fog("#3f9088", "#27506e", near=42, range=80, top=13, most=0.86, shine="#d8fff0", halo=0.4, tight=22)
    backdrop((0, "#1c4c50"), (1, "#0c1c30"))
    ambient("#7ab0c0", "#3a6a60", 0.95)
    root = matter("#1e150e", "#54402a", "#9a7c50", scale=0.6, bump=1.0, stretch=(1, 1, 0.4), top=("#4a7a30", 0.5))
    stone = matter("#141a1a", "#38464a", "#74888a", scale=0.24, bump=1.0, detail=9, top=("#3f6a34", 0.5))
    earth = matter("#141812", "#39422c", "#6c7448", scale=0.4, bump=0.8, top=("#3f7034", 0.6))
    marble = matter("#4a5a64", "#90a4ac", "#dcebee", scale=0.7, bump=0.6, top=("#5a8a44", 0.35))
    leaves, stem = foliage("#0c2a18", "#27683a", "#7cc060"), timber("#17100c", "#3f2f1e", "#705434")
    cave(stone, 14, 22, 21, 4.0, 0.3, (0, 10, 8, 4))
    height = rolling(0.2, 1.6, 7, 9, 7, 0.4)
    land(height, earth, (-64, 40), (-38, 30))
    # The mouth of the den, held by the roots of the great tree.
    pick = np.random.default_rng(6)
    for k in range(16):
        a = math.pi * (k + 0.5) / 16
        r0, wide = 4.3 + pick.uniform(-0.2, 0.5), pick.uniform(0.3, 0.72)
        knots = [(math.cos(a) * r0 * (1.75 + pick.uniform(0, 0.5)), 7 + pick.uniform(-1, 1), 13 + pick.uniform(0, 2)), (math.cos(a) * r0 * 1.45, 6, 9.6), (math.cos(a) * r0 * 1.25, 4.4 + pick.uniform(-0.6, 0.6), 5.4), (math.cos(a) * r0 * 1.02 + pick.uniform(-0.4, 0.4), 3.4, 2.2), (math.cos(a) * r0 * 1.2, 2.0 + pick.uniform(-0.8, 0.6), -0.4)]
        if abs(math.cos(a)) > 0.52:
            tube(curve(knots, 9), [wide * 0.8, wide, wide * 0.9, wide * 0.7, wide * 0.5], root, 11, 0.35, k)
    for k in range(9):
        t = np.linspace(0, math.pi, 26)
        r = 3.9 + 0.32 * k
        tube(np.stack([r * np.cos(t) + 0.35 * np.sin(t * 5 + k * 2), 3.9 + 0.3 * k + 0.35 * np.cos(t * 4 + k), 0.2 + (5.6 + 0.3 * k) * np.sin(t) + 0.3 * np.sin(t * 7 + k)], -1), 0.34 + 0.05 * (k % 3), root, 10, 0.3, k)
    glow = streaks(((0.0, "#0a5a50"), (0.5, "#3fe0b0"), (1.0, "#e8fff0")), 1.7, (0.6, 0.6, 0.2))
    plate(arch(8.4, 6.6), (), 0.1, glow, 0.02, y=8.2)
    lamp(0, 4.2, 3.2, "#6affd0", 2600, 1.6)
    lamp(0, 0.4, 1.4, "#6affd0", 500, 1.0)
    halo(0, 3.0, 3.4, 13, "#6affd0", 0.26)
    # The crescent of the druids above it.
    outer = [(1.35 * math.cos(a), 1.35 * math.sin(a)) for a in np.linspace(math.radians(205), math.radians(-25), 40)]
    outer = [(1.35 * math.cos(a), 1.35 * math.sin(a)) for a in np.linspace(math.radians(160), math.radians(380), 40)]
    inner = [(1.06 * math.cos(a), 0.52 + 1.06 * math.sin(a)) for a in np.linspace(math.radians(362), math.radians(178), 36)]
    plate(outer + inner, (), 0.4, lit("#fff6c0", 5.0, "#c8d860"), 0.08, y=1.8, z=8.6)
    halo(0, 1.6, 8.4, 6, "#f0ffb0", 0.35)
    # Owls of stone that watch the entrance.
    for side in (-1, 1):
        with group(side * 6.6, -0.6, 0.1, side * -0.25, 1.15):
            block(0, 0, -0.4, (2.2, 2.0, 1.3), marble, 0.08, 3)
            sculpt([("ball", (0, 0, 2.3), (0.86, 0.75, 1.35)), ("ball", (0, -0.12, 3.6), (0.72, 0.66, 0.62)), ("bone", (-0.42, -0.1, 4.0), (-0.66, 0, 4.5), 0.18, 0.03), ("bone", (0.42, -0.1, 4.0), (0.66, 0, 4.5), 0.18, 0.03),
                    ("ball", (-0.8, 0.12, 2.2), (0.24, 0.55, 1.1)), ("ball", (0.8, 0.12, 2.2), (0.24, 0.55, 1.1)), ("bone", (0, -0.7, 3.62), (0, -0.86, 3.3), 0.12, 0.03),
                    ("cut", (-0.28, -0.74, 3.72), (0.2, 0.16, 0.2)), ("cut", (0.28, -0.74, 3.72), (0.2, 0.16, 0.2))], marble, 0.05, 0.12, (0.3, 0.035))
            for a in (-0.28, 0.28):
                sphere(a, -0.62, 3.72, 0.13, lit("#8affe0", 9), 2)
    vines([(x, y, 14, l) for x, y, l in ((-5.4, 4, 5.4), (-7.6, 6, 7), (5.8, 5, 6), (8.4, 7, 7), (-11, 5, 6), (-16, 7, 7), (12.6, 7, 6), (-22, 7, 7), (-3.0, 2.8, 4.2), (3.2, 2.8, 3.8))], stem, leaves, 3, 0.07)
    bush([(x, y, float(height(np.array([x]), np.array([y]))[0]) + 0.2) for x, y in scatter_xy(40, (-42, 22), (-8, 12), 8, ((0, 0, 5.5),))], leaves, 1.0, 240, 0.34, 2)
    grass(9000, (-42, 22), (-14, 10), 0.6, leaves, height, 5, ((0, 0, 3.8),), 0.25, 0.035)
    for x, y, h, r in ((-10.2, 0.4, 1.8, 1.0), (-11.4, -0.6, 1.1, 0.7), (10.6, 0, 1.9, 1.1), (11.8, -0.8, 1.1, 0.7), (-18.4, 1, 2.6, 1.5), (-28, 2, 2.8, 1.7)):
        mushroom(x, y, h, r, lit("#4fd8e8", 1.0, "#0f4a5a"), marble, float(height(np.array([x]), np.array([y]))[0]) - 0.1, int(x), 0.08, h * 70, "#70e8ff")
    for x, h, s in ((-15.5, 9, 2), (15.5, 9, 5), (-26, 10, 7), (-38, 10, 9)):
        tree(x, 8, h, root, leaves, 0, s, 0.06, 0.45, dense=4200, leaf=0.36)
    boulders([(-30, -18, 2.4, -0.4), (15, -20, 2.0, -0.4)], matter("#080a0a", "#141c1a", "#2a3630", scale=0.4, bump=1.0), 9)
    panel((-7, -12, 15), (0, 2, 4), "#dcf4ff", 6200, 5)
    sparks((0, -0.5, 4), (9, 4, 2.6), 190, "#d8ff9a", 5, (0.013, 0.036), 3)
    return {"exposure": 0.4, "glow": 0.9, "shadows": (0.0, 0.004, 0.012), "left": 0.42}


@picture("CoverSunkenTemple")
def sunken_temple():
    shot(17, 52, 3.0, 0.2)
    fog("#5a8a5c", "#365a60", near=52, range=110, top=15, most=0.9, shine="#e8ffc0", halo=0.5, tight=22)
    backdrop((0, "#8ab070"), (0.4, "#5a8a70"), (1, "#1c3440"), clouds=("#a8c890", "#2c4a48", 0.6, 2.4), glow=((0.62, 0.52), "#e0ffb0", 0.6, 0.75), seed=5.0)
    ambient("#7ab09a", "#3f6a4c", 0.75)
    stone = masonry("#1c231c", "#4c5a48", "#95a184", (1.9, 0.9), scale=0.25, top=("#4a7a2c", 0.42), dirt=("#1c3018", 1.6))
    carved = matter("#28302a", "#5e6c58", "#aab494", scale=0.5, bump=0.8, top=("#4a7a2c", 0.45))
    bark, leaves, moss = matter("#141008", "#3c3420", "#6e6240", scale=0.8, stretch=(1, 1, 0.3), bump=1.0, top=("#4a7a2c", 0.4)), foliage("#10240e", "#34601e", "#8cb044"), foliage("#1c2c14", "#4a6428", "#8c9c50")
    skin(lambda u, v: (-120 + 200 * u, -51 + 200 * v, 0 * u), 2, 2, water("#0c2416", rough=0.04, waves=0.25, scale=0.7, froth=0.0))
    mount(10, 210, 120, 40, matter("#243a30", "#3a5a48", "#5c8064", scale=0.05), -4, 3, 1.1)
    mount(-110, 230, 120, 50, matter("#243a30", "#3a5a48", "#5c8064", scale=0.05), -4, 6, 1.1)
    # The temple, step on step, with the way in on its front.
    pyramid(0, 13, 22, 4, 10.4, stone, -0.8, 4.4, 0.42, seed=3)
    with group(0, 13, 9.4):
        plate(frame(8.0, 4.0), [arch(2.6, 3.0, "flat")], 6.4, stone, 0.08)
        block(0, 0, 3.9, (9.4, 7.6, 0.7), carved, 0.08, 2, cuts=8)
        block(0, 0, 4.6, (6.0, 5.0, 0.9), carved, 0.08, 4, cuts=8)
        for k in range(5):
            horn((k - 2) * 1.25, -1.5, 5.4, 1.9 - abs(k - 2) * 0.3, 0.3, carved, 0, 0, 0.0)
        fel = lit("#9cffb0", 5.0, "#2fc870")
        plate(arch(2.5, 2.9, "flat"), (), 0.1, streaks(((0.0, "#0a5a30"), (0.5, "#3fe880"), (1.0, "#e8ffd8")), 2.2, (0.8, 0.8, 0.2)), y=-1.0)
        lamp(0, -4.6, 1.6, "#5dff9a", 1500, 1.0)
        for side in (-1, 1):
            sphere(side * 2.7, -3.35, 2.4, 0.32, fel, 2)
    # Heads of dragons beside the stairway.
    for side in (-1, 1):
        for y, z, s in ((-1.0, 0.0, 1.35), (4.6, 4.0, 0.95)):
            with group(side * (4.0 if y < 0 else 3.3), y, z, 0, s):
                block(0, 0.9, -0.9, (2.0, 2.4, 1.6), stone, 0.08, 5)
                sculpt([("ball", (0, 0.4, 1.5), (0.8, 1.0, 0.75)), ("bone", (0, 0, 1.55), (0, -1.5, 1.3), 0.55, 0.36), ("bone", (0, 0.1, 1.0), (0, -1.15, 0.72), 0.42, 0.28), ("ball", (0, -1.55, 1.42), (0.34, 0.24, 0.24)),
                        ("bone", (-0.42, 0.1, 2.0), (-0.75, 1.2, 2.7), 0.2, 0.04), ("bone", (0.42, 0.1, 2.0), (0.75, 1.2, 2.7), 0.2, 0.04), ("cut", (-0.42, -0.5, 1.8), (0.17, 0.2, 0.13)), ("cut", (0.42, -0.5, 1.8), (0.17, 0.2, 0.13))], carved, 0.06, 0.14, (0.35, 0.04))
                for a in (-0.4, 0.4):
                    sphere(a, -0.44, 1.8, 0.1, fel, 2)
            if y < 0:
                bowl(side * 6.4, -2.4, -0.2, carved, side + 6, 700, 1.25, FEL, "#6dff90", 1.5)
    for x, y, h, b, s in ((-13, 3, 7.6, False, 1), (13.4, 3.4, 5.0, True, 2), (-19, 7, 5.4, True, 3), (19, 8, 8.0, False, 4), (-28, 5, 8.2, False, 5), (-40, 9, 6, True, 6)):
        column(x, y, 0.85, h, stone, -0.8, b, 0, s, lean=0.05 * (-1) ** s)
    for x, y, h, s in ((-17, 14, 17, 1), (16.4, 16, 18, 2), (-27, 10, 15, 3), (25, 12, 16, 4), (-38, 16, 19, 5), (-50, 12, 17, 6), (34, 20, 19, 7)):
        tree(x, y, h, bark, leaves, -0.6, s, 0.055, 0.5, 0.5, 6500, 0.5, spread=0.8, roots=7)
        vines([(x + k * 1.2 - 3, y - 1.5 - k % 3, h * 0.78, h * 0.42) for k in range(6)], moss, moss, s, 0.05)
    bush([(x, y, 0.2) for x, y in scatter_xy(30, (-54, 32), (-2, 16), 8, ((0, 4, 11),))], leaves, 1.4, 260, 0.45, 2)
    grass(3500, (-54, 30), (-8, 14), 1.3, moss, None, 5, ((0, 0, 9),), 0.55, 0.05, 0.3)
    boulders([(-40, -26, 2.8, -0.8), (19, -26, 2.4, -0.8), (-9.8, -1.4, 0.9, -0.3), (10.4, -1.8, 1.1, -0.3), (-16, -3, 1.4, -0.4)], stone, 9)
    sun((0.45, -0.75, -0.5), "#e8ffc8", 2.6, 0.06)
    sun((0.2, 0.85, -0.4), "#c8f0a8", 1.5, 0.1)
    panel((0, -16, 8), (0, 6, 4), "#c8ffd0", 2400, 8)
    ray(-6, 20, 26, 9, 27, "#e0ffb8", 0.15, 0.3, 2)
    ray(8, 24, 26, 7, 27, "#e0ffb8", 0.13, 0.3, 5)
    mist(3, 0.8, 2.8, "#a0cc98", 0.4, 2)
    mist(26, 2.4, 8, "#98c494", 0.5, 4)
    sparks((0, 0, 4), (16, 5, 3), 130, "#d8ff8a", 4, (0.016, 0.045), 3)
    return {"exposure": 0.05, "glow": 0.8, "shadows": (0.0, 0.006, 0.006), "left": 0.4}


@picture("CoverDrownedCity")
def drowned_city():
    shot(19, 58, 3.4, 0.2)
    fog("#2f9aa0", "#1a5a80", near=56, range=92, top=20, most=0.93, shine="#d8fff4", halo=0.45, tight=16)
    backdrop((0, "#1c6e78"), (0.6, "#2a8c98"), (1, "#5ac8c4"), glow=((0.645, 1.05), "#d8fff0", 0.9, 0.8), rays=0.8)
    ambient("#5ac0c8", "#1c6068", 0.85)
    marble = matter("#335a5e", "#7aa6a4", "#d4ece2", scale=0.35, bump=0.6, rough=0.6, dirt=("#164a40", 2.2), top=("#3f8a6a", 0.35))
    walls = masonry("#24494e", "#5f8d8c", "#b0d2c8", (2.0, 0.95), scale=0.25, dirt=("#164a40", 2.2), top=("#3f8a6a", 0.3))
    dome, sand = matter("#1a5a5c", "#3a9a90", "#a8ecd0", scale=0.5, rough=0.4, bump=0.4), matter("#1c4a4a", "#3f7a72", "#8ab8a0", scale=0.25, bump=0.8)
    glow, kelp = lit("#a8fff0", 5.0, "#2fc8c0"), foliage("#08342c", "#1c7458", "#6cc890")
    height = rolling(0.3, 2.6, 11, 14, 4, 0.4)
    land(height, sand, (-110, 70), (-56, 170))
    # The palace, with its great dome and the towers that still stand.
    for r, z, h in ((8.4, -0.4, 1.0), (7.2, 0.6, 0.9)):
        turned([(r, z), (r, z + h), (r - 0.3, z + h + 0.1), (0.01, z + h + 0.1)], walls, 48, 0, 8)
    turned([(5.6, 1.5), (5.6, 6.6), (6.1, 6.9), (6.1, 7.5), (5.4, 7.6)], walls, 56, 0, 8)
    turned(curve([(5.5, 7.5), (5.9, 9.0), (5.2, 11.4), (3.4, 13.4), (1.2, 14.6), (0.25, 15.2), (0.12, 16.8), (0.02, 17.8)], 7), dome, 56, 0, 8, wobble=0.02)
    for k in range(11):
        a = math.pi + math.pi * (k + 0.5) / 11
        column(6.7 * math.cos(a), 8 + 6.7 * math.sin(a), 0.36, 5.4, marble, 1.5, k in (3,), 12, k)
        window(5.62 * math.cos(a), 8 + 5.62 * math.sin(a), 3.4, 0.8, 2.6, glow, None, "round", a + math.pi / 2)
    window(0, 2.25, 1.5, 2.4, 4.0, glow, marble, "round", 0, 0)
    lamp(0, -1.4, 3.6, "#9cfff0", 3400, 1.4)
    for x, y, r, h, l, s in ((-11.6, 9, 2.0, 11, -0.09, 1), (11.8, 10, 2.2, 13, 0.07, 2), (-20, 16, 2.6, 15, 0.12, 3), (21, 17, 2.4, 10, -0.16, 4), (-32, 13, 2.6, 13, -0.06, 5), (-46, 22, 3.2, 18, 0.08, 6), (33, 26, 3.0, 17, 0.06, 7)):
        with group(x, y, 0, lean=l):
            tower(0, 0, r, h, walls, dome, "dome", r * 1.5, glow, ((0, 0.68), (0.5, 0.42), (-0.5, 0.84)), seed=s, crown=False)
    for x, y, r, h in ((-8, 70, 6, 26), (14, 90, 8, 34), (-44, 80, 7, 28), (44, 95, 8, 30), (-84, 95, 9, 36), (-24, 110, 7, 38)):
        tower(x, y, r, h, walls, dome, "dome", r * 1.5, glow, ((0, 0.75),), crown=False)
    for x, y, h, b, l in ((-7.6, -3, 5.4, True, 0.1), (8.0, -3.4, 4.0, True, -0.14), (-15.4, -1, 7.0, False, 0.12), (15.6, 0, 6.8, False, -0.06), (-24, 2, 5.6, True, 0.2), (-38, 0, 7.0, False, -0.1)):
        column(x, y, 0.6, h, marble, float(height(np.array([x]), np.array([y]))[0]) - 0.3, b, 14, int(x), lean=l)
    heap([(-5.4, -4.6), (5.6, -5.2), (10.6, -2.8), (-11, -4), (-19, -2.6), (18, -3), (-28, -1)], walls, 1.2, 2)
    pick = np.random.default_rng(8)
    points, faces = [], []
    for k in range(230):
        x, y = pick.uniform(-70, 40), pick.uniform(-14, 26)
        if math.hypot(x, y - 7) < 9.5 or (abs(x) < 4 and y < 6):
            continue
        z, tall, sway = float(height(np.array([x]), np.array([y]))[0]), pick.uniform(1.6, 6.5), pick.uniform(0, 6)
        for j in range(4):
            start, t = len(points), np.linspace(0, 1, 9)
            px, wide = x + j * 0.16 + 0.55 * np.sin(t * 4 + sway + j) * t, 0.13 * (1 - t * 0.8)
            for a, b, c in zip(px, z + tall * t * (1 - 0.12 * j), wide):
                points += [(a - c, y + 0.1 * j, b), (a + c, y + 0.1 * j, b)]
            faces += [(start + 2 * i, start + 2 * i + 1, start + 2 * i + 3, start + 2 * i + 2) for i in range(8)]
    mesh(points, faces, kelp, False)
    for k in range(3):
        cx, cy, cz = ((-15, 0, 10.5), (9.5, -2, 11.8), (-30, 6, 12))[k]
        for j in range(26):
            a = pick.normal(0, 1, 3) * (2.2, 1.6, 0.9)
            with group(cx + a[0], cy + a[1], cz + a[2], pick.normal(0.2, 0.2), 0.34):
                mesh([(-1, 0, 0), (-0.2, -0.12, 0.32), (0.75, 0, 0.05), (1.25, 0, 0.36), (1.25, 0, -0.3), (-0.2, -0.12, -0.3), (-0.2, 0.12, 0)], [(0, 1, 6), (1, 2, 6), (2, 5, 6), (5, 0, 6), (0, 5, 1), (1, 5, 2), (2, 3, 4)], marble, False)
    panel((2, -8, 40), (0, 6, 5), "#d8fff4", 30000, 9)
    sun((0.12, 0.3, -0.95), "#c8fff0", 2.2, 0.2)
    for x, y, w, s, l in ((-9, 14, 7, 1, 0.12), (1, 18, 11, 2, 0.04), (12, 16, 6, 3, -0.06), (-24, 20, 9, 4, 0.18), (-44, 24, 9, 5, 0.22), (27, 24, 7, 6, -0.14)):
        ray(x, y, 30, w, 30, "#c0fff0", 0.17, l, s)
    sparks((0, -1, 7), (20, 6, 5), 170, "#e0fffa", 1.6, (0.018, 0.06), 3)
    return {"exposure": 0.15, "glow": 0.8, "shadows": (-0.004, 0.006, 0.012), "left": 0.4}


@picture("CoverExcavationWetlands")
def excavation():
    shot(14, 42, 2.8, 0.22)
    fog("#a08c60", "#5a6c7c", near=46, range=95, top=12, most=0.84, shine="#ffe0a0", halo=0.4, tight=22)
    backdrop((0, "#5a5a58"), (1, "#1c2634"))
    ambient("#a8bcd0", "#a08860", 1.5)
    stone = matter("#1c1814", "#4c4438", "#94866c", scale=0.2, bump=1.0, detail=9, top=("#4a6a34", 0.3))
    dirt = matter("#22170e", "#5a4128", "#9c7a4e", scale=0.35, bump=0.9)
    bone = matter("#6a5a42", "#c0ae88", "#f6ecd0", scale=0.8, bump=0.45, dirt=("#3a2a1a", 0.6))
    wood, iron, warm, ropes = timber("#22140a", "#6b4726", "#aa7c48"), metal(), lit("#ffd070", 9.0, "#ff9428"), matter("#5a4428", "#a48858", scale=2.0)
    cave(stone, 15, 24, 23, 3.6, 0.28, (-4, 10, 10, 6))
    height = lambda x, y: 0.22 * fbm(np.stack([x * 0.3, y * 0.3, 0 * x], -1), 4) + 1.8 * np.clip((np.hypot(x * 0.62, y * 1.1) - 8) / 9, 0, 1.4)
    land(height, dirt, (-72, 46), (-41, 32))
    # The bones of the great beast.
    ribs(0.6, 1.4, -0.4, 13.5, 7.4, bone, 10, 0.12, 3)
    neck = curve([(-6.0, 0.6, 4.2), (-7.6, 0.2, 5.6), (-8.4, 0, 7.4), (-7.8, 0, 8.8)], 8)
    tube(neck, [0.36, 0.3, 0.26, 0.24], bone, 9, 0.5, 2)
    sculpt([("ball", (0, 0, 0), (0.95, 0.62, 0.66)), ("bone", (-0.5, 0, 0.0), (-2.2, 0, -0.35), 0.5, 0.26), ("bone", (-0.1, 0, -0.62), (-1.9, 0, -1.05), 0.24, 0.13), ("cut", (-0.15, -0.55, 0.22), (0.3, 0.3, 0.26)), ("cut", (-0.15, 0.55, 0.22), (0.3, 0.3, 0.26)), ("cut", (-1.2, -0.42, 0.0), (0.34, 0.2, 0.16)), ("cut", (0.6, -0.5, -0.1), (0.24, 0.2, 0.3))], bone, 0.05, 0.12, None, -8.0, 0.0, 9.1, 0.25, 1.15)
    for k in range(8):
        horn(-9.0 - k * 0.2, -0.36 - k * 0.03, 8.58 - k * 0.05, -0.42, 0.07, bone, 0.1)
    tail = curve([(7.2, 2, 3.0), (9.6, 2.2, 1.6), (12.2, 2.0, 0.8), (15, 1.2, 0.5)], 8)
    tube(tail, [0.38, 0.28, 0.18, 0.06], bone, 9, 0.6, 5)
    # Scaffolds, a crane and lamps of who digs.
    for x0, x1, y, floors in ((3.4, 9.2, 5.4, 3), (-15.5, -10.4, 4.6, 3), (-26, -20, 6, 2)):
        for x in (x0, (x0 + x1) / 2, x1):
            for b in (0, 2.0):
                beam((x, y + b, -0.5), (x, y + b, floors * 3.0 + 1.0), 0.13, wood, seed=int(x + b))
        for f in range(1, floors + 1):
            block((x0 + x1) / 2, y + 1.0, f * 3.0 - 0.4, (x1 - x0 + 1.0, 2.6, 0.16), wood, bevel=0.02)
            beam((x0 - 0.4, y - 0.1, f * 3.0 + 0.7), (x1 + 0.4, y - 0.1, f * 3.0 + 0.7), 0.07, wood)
            beam((x0, y - 0.1, f * 3.0 - 3.2), (x1, y - 0.1, f * 3.0 - 0.4), 0.08, wood) if f % 2 else beam((x1, y - 0.1, f * 3.0 - 3.2), (x0, y - 0.1, f * 3.0 - 0.4), 0.08, wood)
        for k, rung in enumerate(np.arange(0.2, 2.7, 0.4)):
            tube([(x1 - 0.9, y - 0.5, rung), (x1 - 0.3, y - 0.5, rung)], 0.04, wood, 5)
    beam((12.4, 0.6, -0.4), (12.0, 0.8, 9.4), 0.22, wood)
    beam((14.6, 0.6, 7.0), (6.6, 0.2, 11.4), 0.17, wood)
    beam((12.2, 0.7, 5.0), (9.2, 0.4, 9.9), 0.12, wood)
    tube([(6.7, 0.2, 11.3), (6.7, 0.2, 6.6)], 0.035, ropes, 5)
    crate(6.7, 0.2, 5.4, 1.2, wood, 0.4)
    for x, y, z, p in ((-3.4, -2.2, 2.6, 620), (5.0, -2.4, 2.4, 620), (9.0, 4.4, 5.6, 700), (-11.0, 3.6, 5.6, 700), (-21, 5, 5.4, 700), (-15.8, -0.6, 2.4, 500), (13.6, -1.0, 2.6, 500)):
        if z < 3:
            beam((x, y, -0.4), (x, y, z + 0.7), 0.07, wood)
        lantern(x, y - 0.25, z, iron, warm, p, 0.3)
        halo(x, y - 0.4, z + 0.25, 3.0, "#ffc060", 0.25)
    for x, y, s, t in ((9.8, -2.2, 1.2, 0.3), (11.2, -1.8, 1.0, 0.7), (-13.2, -1.6, 1.3, 0.2), (-11.8, -2.0, 0.9, 0.8)):
        crate(x, y, float(height(np.array([x]), np.array([y]))[0]) - 0.05, s, wood, t)
    barrel(8.2, -2.6, 0, 0.42, 1.05, wood, iron)
    barrel(-14.6, -1.8, 0.3, 0.42, 1.05, wood, iron)
    for x, y, a in ((1.4, -3.4, 0.5), (-5.2, -3.4, -0.4)):
        tube([(x, y, 0), (x + a, y + 0.1, 1.5)], 0.05, wood, 6)
        tube(curve([(x + a - 0.55, y, 1.25), (x + a, y, 1.58), (x + a + 0.6, y, 1.3)], 5), [0.02, 0.07, 0.02], iron, 6)
    scree(110, (-36, 20), (-12, 8), (0.08, 0.6), stone, 2, height, 2.5)
    for x0, x1, y in ((-5.6, 4.6, -3.0),):
        for x in np.linspace(x0, x1, 6):
            beam((x, y - 0.6, 0), (x, y - 0.6, 0.9), 0.05, wood)
        rope((x0, y - 0.6, 0.85), (x1, y - 0.6, 0.85), 0.12, 0.025, ropes)
    boulders([(-31, -19, 2.6), (16, -21, 2.2), (-13, -25, 1.2)], matter("#0a0806", "#1c1610", "#342a1e", scale=0.4, bump=1.0), 9)
    panel((-8, -12, 22), (0, 0, 5), "#fff0d8", 21000, 6)
    for x, p in ((-9, 2600), (10, 2600), (-22, 3400), (-36, 3400), (21, 3000)):
        lamp(x, 15, 5, "#c0a890", p * 0.4, 1.6)
    ray(-5, 7, 20, 9, 20.5, "#dcecf8", 0.24, 0.16, 2)
    ray(-1, 9, 20, 5, 20.5, "#eef6ff", 0.2, 0.08, 5)
    sparks((0, 0, 5), (12, 4, 3), 90, "#ffe8b8", 2, (0.012, 0.03), 3)
    return {"exposure": 0.5, "glow": 0.8, "shadows": (0.004, 0.0, 0.01), "left": 0.42}


@picture("CoverAlcazPrison")
def alcaz():
    shot(36, 115, 6, 0.24)
    fog("#4a7c90", "#1f3c58", near=120, range=280, top=32, most=0.92, shine="#e4f2ff", halo=0.5, tight=26)
    backdrop((0, "#6a9cae"), (0.35, "#345f7c"), (1, "#0b1832"), clouds=("#8fb6c8", "#1a2e46", 0.66, 2.6),
             glow=((0.63, 0.6), "#d4e8f4", 0.5, 0.75), disc=((0.605, 0.76), "#f6f3e0", 0.27, 1.15), stars=0.6, seed=4.0)
    ambient("#5a88a8", "#2c5060", 0.6)
    stone = matter("#141a1e", "#3a464c", "#7a8a8c", scale=0.1, bump=1.0, detail=9, top=("#56683c", 0.35))
    walls = masonry("#20282c", "#4e5c62", "#93a2a4", (2.4, 1.1), scale=0.15, dirt=("#1c2a28", 3))
    slate, iron, glow = matter("#141c2a", "#2c3c54", "#56708c", scale=0.5, bump=0.5), metal(), lit("#ffcf7a", 9.0, "#ff9020")
    wood = timber()
    sea(water("#0a3244", rough=0.1, waves=0.5, scale=0.5, froth=0.35), 2.2)
    mount(2, 26, 46, 22, stone, -4, 3, 0.85, 0.5, 260, flat=0.42)
    cliff((-27, 12), (29, 12), 5.4, stone, -3, 5, 5, 6, steps=(200, 60))
    with group(1, 15, 5):
        wall(0, -1, 24, 8.4, walls, 2, [arch(4.0, 5.4)], seed=1)
        bars(-1.9, 1.9, 0, 5.3, -1.4, iron, 0.62, 0.12)
        lamp(0, 1, 2.6, "#ffa040", 6000, 1)
        for side in (-1, 1):
            torch(side * 3.2, -2.4, 3.6, iron, side + 3, 900, 1.7)
        for x, y, r, h, high in ((-13, 0, 3.0, 13, 6), (13.6, 1, 3.2, 12, 6), (-8, 10, 2.6, 19, 6.4), (9.6, 11, 2.8, 20, 6.8)):
            tower(x, y, r, h, walls, slate, "cone", high, glow, ((0, 0.6), (0.5, 0.78), (-0.5, 0.42)), seed=int(x + 20))
        tower(0.6, 12, 5.6, 23.5, walls, light=glow, windows=((0, 0.52), (0.4, 0.7), (-0.4, 0.7), (0, 0.86)), sides=8, seed=9)
        bowl(0.6, 12, 25.4, iron, 4, 9000, 2.6)
        halo(0.6, 8, 28, 16, "#ffa040", 0.35)
    stairs(1, 3.5, -0.8, 5, 0.7, 1.1, 8, walls)
    for k in range(9):
        block(1, 2.2 - k * 1.5, 0.5, (4.2, 1.3, 0.3), wood, 0.05, k, cuts=3)
    for x, y in ((-1.2, -10.6), (3.2, -10.6), (-1.2, -4), (3.2, -4)):
        beam((x, y, -2), (x, y, 2.4), 0.24, wood)
    boat(8, -9, 0.1, 7, wood, 0.25)
    lantern(3.2, -10.9, 2.2, iron, glow, 900, 0.7)
    boulders([(-28, 0, 6, -1), (-20, -6, 3.4, -1), (26, -2, 6.4, -1), (33, 6, 8, -1), (-38, 10, 9, -1), (-52, -14, 4, -1), (18, -12, 2.6, -1), (-86, 20, 12, -2), (64, 10, 10, -2)], stone, 5)
    for x, y, w, t, s in ((-28, -5, 15, 5, 1), (26, -7, 16, 5.6, 2), (-18, -10, 11, 3.6, 3), (17, -15, 9, 3, 4), (-52, -18, 13, 4, 5), (36, 0, 17, 6, 6), (-86, 8, 30, 8, 7)):
        smoke(x, y, -1.2, w, t, "#dcecf2", 0.9, s, soft=0.6)
    for x, y, r, h, s in ((-190, 330, 80, 46, 3), (160, 360, 90, 60, 7), (-90, 400, 60, 34, 5)):
        mount(x, y, r, h, matter("#1c2c3c", "#34506a", "#5c7e98", scale=0.03), -6, s)
    sun((0.35, -0.8, -0.5), "#cfe4ff", 1.7, 0.05)
    sun((-0.6, 0.6, -0.5), "#a8c8e0", 0.9, 0.1)
    return {"exposure": 0.35, "glow": 0.9, "shadows": (0.0, 0.004, 0.014), "left": 0.4}


def bear_totem(x, y, tall, wood, paint, bone, turn=0.0, z=0.0):
    """A pole carved in three bears, one on the other."""
    with group(x, y, z, turn, tall / 8.4):
        for k, (base, r) in enumerate(((0, 1.05), (2.9, 0.95), (5.6, 1.05))):
            sculpt([("ball", (0, 0, base + 1.2), (r, r * 0.95, 1.55)), ("ball", (0, -0.55 * r, base + 1.75), (r * 0.78, 0.6, 0.72)), ("ball", (0, -1.12 * r, base + 1.45), (r * 0.42, 0.5, 0.36)),
                    ("ball", (-r * 0.72, -0.1, base + 2.5), (0.34, 0.24, 0.34)), ("ball", (r * 0.72, -0.1, base + 2.5), (0.34, 0.24, 0.34)),
                    ("ball", (-r * 0.4, -1.0 * r, base + 2.12), (0.3, 0.22, 0.14)), ("ball", (r * 0.4, -1.0 * r, base + 2.12), (0.3, 0.22, 0.14)),
                    ("ball", (-r * 0.75, -0.7, base + 0.55), (0.32, 0.4, 0.5)), ("ball", (r * 0.75, -0.7, base + 0.55), (0.32, 0.4, 0.5))], wood, 0.06, 0.12, (0.4, 0.03))
            for s in (-1, 1):
                sphere(s * r * 0.4, -1.12 * r, base + 1.92, 0.12, lit("#ffcc50", 6), 2)
                for j in range(2):
                    horn(s * (0.1 + 0.15 * j), -1.48 * r, base + 1.27, -0.3, 0.05, bone, 0.1)
            sphere(0, -1.6 * r, base + 1.62, 0.15, paint, 2)
            turned([(r * 1.02, base + 2.72), (r * 1.08, base + 2.8), (r * 1.08, base + 2.95), (r * 1.0, base + 3.02)], paint, 32)


@picture("CoverBlackmawHold")
def blackmaw():
    shot(15, 46, 2.6, 0.2)
    fog("#c98a58", "#6a4a5c", near=44, range=95, top=14, most=0.9, shine="#ffe0a8", halo=0.5, tight=22)
    backdrop((0, "#f0b070"), (0.35, "#c87858"), (0.75, "#5a4468"), (1, "#2a2a4c"), clouds=("#ffc890", "#5a3c54", 0.55, 2.6), glow=((0.68, 0.3), "#ffd890", 0.6, 0.9), seed=6.0)
    ambient("#a88088", "#a0683c", 0.55)
    stone = matter("#1c1a1c", "#4c4644", "#8f867a", scale=0.2, bump=1.0, detail=9, top=("#8a6a30", 0.35))
    earth = matter("#20160e", "#54391f", "#8c6438", scale=0.35, bump=0.9, top=("#a8662a", 0.5))
    wood, dark = timber("#241409", "#6a4424", "#a87444"), timber("#120a06", "#38230f", "#64421f")
    leaves, gold_leaves = foliage("#5a1c08", "#c0521a", "#f0a03c"), foliage("#6a3a08", "#d08a1e", "#f6cc58")
    bone, paint = matter("#8a7a5c", "#d6c8a0", "#fbf3d8", scale=1.2), matter("#5a120c", "#a82a1c", "#d85a34", scale=1.5)
    height = rolling(0.25, 2.4, 9, 14, 6, 0.4)
    land(height, earth, (-78, 50), (-44, 120))
    cliff((-26, 9), (-5.4, 5), 13, stone, -2, 3, 4, 4)
    cliff((5.4, 5), (27, 10), 12, stone, -2, 8, 4, 4)
    cliff((-9, 9), (9, 9), 13.5, stone, 7.4, 5, 3, 4)
    # The gate of trunks with the skull of a great bear.
    palisade([(-9.5, 2.4), (-6.6, 2.2), (-3.5, 2.6)], 6.4, dark, 0.34, 3)
    palisade([(3.5, 2.6), (6.6, 2.2), (9.5, 2.4)], 6.4, dark, 0.34, 7)
    for side in (-1, 1):
        beam((side * 3.1, 1.6, -0.6), (side * 2.9, 1.6, 8.0), 0.5, wood, seed=side)
        horn(side * 3.6, 1.2, 6.8, 3.4, 0.3, bone, side * 0.35, 0, 0.3)
    beam((-5.0, 1.5, 7.3), (5.0, 1.5, 7.3), 0.46, wood)
    beam((-3.4, 1.3, 6.2), (3.4, 1.3, 6.2), 0.22, dark)
    sculpt([("ball", (0, 0, 0), (0.95, 1.0, 0.85)), ("bone", (0, -0.6, -0.25), (0, -1.7, -0.6), 0.55, 0.36), ("bone", (0, -0.4, -0.7), (0, -1.5, -1.05), 0.3, 0.2), ("cut", (-0.42, -0.8, 0.18), (0.26, 0.3, 0.24)), ("cut", (0.42, -0.8, 0.18), (0.26, 0.3, 0.24)), ("cut", (0, -1.95, -0.42), (0.2, 0.2, 0.18))], bone, 0.05, 0.12, None, 0, 1.0, 7.9, 0, 1.15)
    for s in (-1, 1):
        for j in range(3):
            horn(s * (0.16 + 0.17 * j), -0.75 + 0.2 * j, 7.12 + 0.05 * j, -0.55 + 0.1 * j, 0.09, bone, 0.05)
        sphere(s * 0.48, 0.2, 8.1, 0.12, lit("#ffb040", 10), 2)
    plate(arch(6.4, 7.6, "flat"), (), 0.1, matter("#070403", "#180d08", "#2c1a10", scale=0.4), y=6.4)
    for x, y, p in ((-1.6, 5.4, 700), (1.7, 5.6, 700)):
        torch(x, y, 2.2, dark, int(x * 3) + 9, p, 0.9, stand=2.2)
    lamp(0, 3.6, 3.4, "#ff9a40", 1300, 1.2)
    for x, y, t, a in ((-6.4, -1.4, 9.2, 0.18), (6.6, -1.2, 8.6, -0.2), (-15.4, 0.6, 7.6, 0.25)):
        bear_totem(x, y, t, wood, paint, bone, a, float(height(np.array([x]), np.array([y]))[0]) - 0.1)
    for x, y in ((-3.6, -2.6), (3.9, -2.6), (-11.6, -1.2)):
        bowl(x, y, 0, dark, int(x) + 20, 700, 0.9)
    trees = [(-13, 14, 15, 1), (-20, 9, 13, 2), (14, 13, 14, 3), (21, 9, 13, 4), (-28, 14, 15, 5), (-37, 9, 13, 6), (-47, 15, 16, 7), (28, 16, 15, 8), (-58, 12, 14, 9), (4, 18, 17, 10), (-6, 19, 16, 11)]
    for x, y, h, s in trees:
        tree(x, y, h, dark, leaves if s % 3 else gold_leaves, float(height(np.array([x]), np.array([y]))[0]) - 0.2, s, 0.045, 0.3, 0.42, 6500, 0.4)
    hut(-25, 4, 2.4, 4.4, wood, dark, bone, float(height(np.array([-25.0]), np.array([4.0]))[0]), 0.4, 3, lit("#ffb04a", 5))
    ridge(300, 0.4, matter("#4a3a4c", "#7a5c60", "#a8806c", scale=0.03), 0.2, 4)
    grass(5200, (-56, 32), (-14, 12), 0.6, foliage("#5a3a10", "#a87a2c", "#e0c060"), height, 5, ((0, 0, 5),), 0.4, 0.035)
    boulders([(-11.4, -4, 1.0), (10.4, -3.4, 1.3), (-34, -17, 2.6, -0.3), (17, -21, 2.4, -0.4), (-20, -5, 1.6)], stone, 9)
    sun((-0.55, 0.65, -0.35), "#ffb868", 3.0, 0.05)
    sun((0.5, -0.7, -0.5), "#d0b0c8", 1.1, 0.2)
    sparks((0, 0, 6), (22, 7, 4), 140, "#f08a2a", 1.4, (0.03, 0.07), 3, leaves)
    return {"exposure": 0.05, "glow": 0.8, "shadows": (0.008, 0.0, 0.014), "left": 0.42}


@picture("CoverBlackrockDepths")
def blackrock_depths():
    shot(25, 82, 8.5, 0.3)
    fog("#6a3a30", "#2c2a3c", near=84, range=150, top=22, most=0.88, floor=-4, shine="#ffb070", halo=0.45, tight=20)
    backdrop((0, "#5a2c20"), (1, "#15131f"))
    ambient("#6a6c8c", "#a04a24", 0.6)
    stone = masonry("#17171c", "#3c3a42", "#77727a", (2.6, 1.2), scale=0.14, bump=0.9)
    carved = matter("#1c1b20", "#47444c", "#8a848a", scale=0.2, bump=0.9, detail=9)
    bronze = metal("#3a2010", "#8a5426", "#e0a050", rough=0.35, scale=0.3)
    iron, glow = metal(), lit("#ffb050", 7.0, "#ff5a10")
    melted = molten(3.6, 0.8)
    hall(stone, lava(0.55, 0.09, 5.0, flow=(1, 0.5, 1)), 34, 30, 15, 1.8, None, 3, carved, wall_holes=False, ceiling=True)
    # The king of stone, with the gate under its beard.
    with group(0, 14, 0.2, scale=1.12):
        block(0, 2, -1, (20, 7, 4.4), stone, 0.1, 2, cuts=10)
        for s in (-1, 1):
            sculpt([("ball", (s * 6.0, 1, 10.4), (3.6, 2.6, 2.4)), ("bone", (s * 7.4, 0.6, 10), (s * 7.8, -0.6, 4.4), 1.8, 1.4), ("ball", (s * 7.6, -1.2, 4.0), (1.6, 1.5, 1.4))], carved, 0.18, 0.5, (1.6, 0.1))
            turned([(2.3, 11.6), (2.7, 11.9), (2.3, 13.0), (0.8, 13.6), (0.01, 13.7)], bronze, 40, s * 6.4, 0.8, 0)
            horn(s * 6.4, 0.8, 13.4, 2.6, 0.5, bronze, s * 0.1, 0, 0.0)
        sculpt([("ball", (0, 1, 9.5), (5.4, 2.8, 5.2)), ("ball", (0, 0, 15.6), (2.9, 2.7, 3.1)), ("ball", (0, -2.5, 15.2), (0.75, 0.9, 0.8)), ("bone", (0, -2.3, 16.4), (0, -2.8, 15.1), 0.42, 0.55),
                ("ball", (-1.2, -2.2, 16.9), (1.1, 0.6, 0.34)), ("ball", (1.2, -2.2, 16.9), (1.1, 0.6, 0.34)), ("cut", (-1.15, -2.7, 16.2), (0.62, 0.6, 0.36)), ("cut", (1.15, -2.7, 16.2), (0.62, 0.6, 0.36))], carved, 0.14, 0.4, (1.4, 0.07))
        for s in (-1, 1):
            sphere(s * 1.15, -2.25, 16.2, 0.34, lit("#ff8a2a", 14), 2)
        # The beard, braid by braid, open over the gate.
        for k in range(11):
            a = (k - 5) / 5
            tube(curve([(a * 2.3, -1.8 - 0.8 * (1 - abs(a)), 14.6 - 0.2 * abs(a)), (a * 3.3, -2.9, 11.6), (a * 4.1, -2.9, 8.6), (a * 4.2, -2.4, 6.2 + 1.7 * (1 - abs(a)))], 8), [0.75, 0.72, 0.6, 0.34], carved, 12, 0.3, k)
        turned([(3.15, 16.9), (3.35, 17.1), (3.35, 17.9), (3.0, 18.6), (2.1, 20.2), (0.9, 21.2), (0.01, 21.4)], bronze, 48, 0, 0.2, 0)
        for k in range(7):
            a = math.pi + math.pi * (k + 0.5) / 7
            horn(3.2 * math.cos(a), 0.2 + 3.2 * math.sin(a), 17.8, 2.3 if k != 3 else 3.6, 0.34, bronze, 0, 0, 0.0)
        gate = arch(6.2, 6.6, "gothic")
        plate(arch(7.6, 7.6, "gothic"), [gate], 1.2, bronze, 0.08, 0, -2.6, 0.6)
        plate(gate, (), 0.1, streaks(((0.0, "#b03006"), (0.5, "#ff7a1c"), (1.0, "#ffe0a0")), 3.0, (0.4, 0.4, 0.1)), 0.02, 0, -1.9, 0.6)
        lamp(0, -6, 4, "#ff7a28", 9000, 2)
    stairs(0, 0.6, -0.6, 9, 0.42, 1.3, 5, stone)
    # Lava below, bridges and chains above it.
    for x, y, w, h, z in ((-15.2, 25, 4.6, 34, 33), (15.4, 25, 4.8, 34, 33), (-45, 26, 5.4, 34, 33), (45, 26, 5.4, 34, 33)):
        fall(x, y, z, w, h, melted, int(x), 2.0)
        lamp(x, y - 7, 2, "#ff6a1c", 15000, 2.5)
    for x, y in ((-20, -2), (20, 0), (-34, 6), (-60, -4), (0, -14)):
        lamp(x, y, 1.6, "#ff5a14", 5200, 3)
    block(0, -10, -0.8, (8.4, 24, 1.5), stone, 0.08, 7, cuts=12)
    for s in (-1, 1):
        for y in (-18, -10, -2):
            bowl(s * 5.2, y, 0.5, iron, int(y) + s + 40, 1800, 1.3)
    for a, b, c in (((-26, 12, 24), (-9, 12, 17), 5), ((26, 12, 24), (9, 12, 17), 5), ((-52, 8, 25), (-30, 10, 21), 6)):
        chain(a, b, c, iron, 0.6)
    boulders([(-50, -34, 5, -1.4), (28, -36, 4.6, -1.4), (-72, -10, 7, -1.4), (-28, -6, 2.6, -0.8), (23, -2, 2.8, -0.8)], matter("#060505", "#151112", "#2c2322", scale=0.2, bump=1.0), 9)
    panel((-16, -26, 34), (0, 10, 10), "#c0ccff", 26000, 10)
    sparks((0, 0, 8), (24, 10, 6), 200, "#ffa040", 6, (0.03, 0.09), 3)
    return {"exposure": 0.25, "glow": 0.9, "shadows": (0.004, 0.0, 0.016), "left": 0.42}


@picture("CoverCityOfDalaran")
def dalaran():
    shot(46, 150, 9, 0.2)
    fog("#8a5cc0", "#3a3a88", near=140, range=300, top=45, most=0.92, shine="#ffd8ff", halo=0.5, tight=22)
    backdrop((0, "#c08ae0"), (0.3, "#7a58c0"), (0.7, "#2c2c78"), (1, "#101440"), clouds=("#d0a0e8", "#30286c", 0.52, 2.8), glow=((0.655, 0.4), "#ffd0ff", 0.55, 0.9), stars=1.0, seed=3.0)
    ambient("#8a80d0", "#7a5aa0", 0.65)
    white = masonry("#4a4664", "#8f8aae", "#e0dcf0", (2.6, 1.2), scale=0.12, bump=0.5, dirt=("#3c3860", 5))
    roof = matter("#2c1458", "#5a2ca0", "#a070e0", scale=0.5, rough=0.45, bump=0.4, coat=0.2)
    gilt, glow = gold(), lit("#ffe2a0", 8.0, "#ffa040")
    magic = gem("#9a50ff", "#b880ff", 1.5)
    lawn = matter("#1c2c3c", "#3c5a54", "#74946c", scale=0.1, bump=0.6)
    height = rolling(0.4, 6, 40, 40, 5, 0.3)
    land(height, lawn, (-260, 170), (-145, 420))
    wall(0, -6, 60, 8, white, 3, [arch(7, 6.6)], seed=2)
    for x, y, r, h, high in ((-11, -7, 3.2, 13, 9), (11, -7, 3.2, 13, 9), (-30, -6, 3.6, 14, 10), (30, -6, 3.6, 14, 10)):
        tower(x, y, r, h, white, roof, "cone", high, glow, ((0, 0.62), (0.5, 0.42)), seed=int(x + 50))
    # The great tower and the ones around it.
    tower(0, 18, 7.0, 27, white, light=glow, windows=((0, 0.5), (0.45, 0.66), (-0.45, 0.66), (0, 0.82), (0.8, 0.5), (-0.8, 0.5)), sides=8, seed=1)
    tower(0, 18, 4.6, 36, white, roof, "cone", 17, glow, ((0, 0.86), (0.5, 0.9), (-0.5, 0.9)), seed=2)
    for a in range(8):
        t = math.pi / 8 + a * math.pi / 4
        tower(7.0 * math.cos(t), 18 + 7.0 * math.sin(t), 1.1, 30, white, roof, "cone", 5, seed=a, crown=False)
    for x, y, r, h, high, s in ((-17, 16, 4.2, 21, 12, 3), (17.5, 17, 4.4, 24, 13, 4), (-29, 26, 4.8, 28, 14, 5), (31, 28, 4.6, 22, 13, 6), (-44, 20, 4.0, 18, 11, 7), (-58, 34, 5.0, 26, 14, 8), (47, 24, 4.2, 19, 11, 9), (-9, 34, 3.8, 33, 12, 10), (11, 36, 3.6, 30, 12, 11)):
        tower(x, y, r, h, white, roof, "cone", high, glow, ((0, 0.6), (0.5, 0.78), (-0.4, 0.42), (0.1, 0.9)), seed=s)
    for x, y, w, d, t, a in ((-22, 4, 8, 7, 6, 0.1), (22, 4, 9, 7, 6, -0.12), (-38, 8, 9, 7, 6, 0.2), (39, 9, 9, 7, 6, -0.2), (-52, 14, 10, 8, 6, 0.1)):
        house(x, y, w, d, t, white, roof, gilt, 0, a, glow, 1.3, int(x + 60))
    # Crystals that float and the dome of the spell.
    for x, y, z, s in ((-9.5, 0, 26, 3.4), (10, 2, 29, 3.0), (-24, 6, 33, 2.8), (25, 8, 35, 2.6), (-50, 12, 30, 3.0)):
        crystal(x, y, s * 1.4, s * 0.42, magic, z)
        with group(x, y, z, tip=math.pi):
            crystal(0, 0, s * 0.8, s * 0.42, magic, -0.4)
        halo(x, y - 2, z + s * 0.4, s * 5, "#c890ff", 0.45)
        lamp(x, y - 3, z, "#c080ff", 9000, 1)
    n = Nodes()
    facing = n.math("POWER", n.add("LayerWeight", {"Blend": 0.22}, out="Facing"), 2.2)
    web = n.span(n.noise(n.add("Mapping", {"Vector": n.add("TexCoord", out="Object"), "Scale": (0.05, 0.05, 0.05)}), 1.6, 4.0, 0.6, 1.0), 0.4, 0.7)
    shell = n.add("AddShader", {0: n.add("BsdfTransparent"), 1: n.shine("#b070ff", n.times(n.plus(facing, n.times(web, 0.12)), 0.7))})
    n.tree.links.new(shell, n.add("OutputMaterial", out=None).inputs["Surface"])
    bubble = turned([(62 * math.cos(a), 50 * math.sin(a)) for a in np.linspace(0, math.pi / 2, 40)], n.material, 90, 0, 22, -2)
    bubble.visible_shadow = bubble.visible_diffuse = False
    forest(scatter(60, (-150, 95), (30, 130), 5, ((0, 20, 66),), (0.8, 1.3)), 14, timber(), foliage("#141c3c", "#2c3a6c", "#5a68a0"), 3, None, 3, height)
    for x, y, r, h, s in ((-190, 300, 100, 80, 3), (150, 320, 110, 95, 5)):
        mount(x, y, r, h, matter("#2c2858", "#4c4688", "#8078b8", scale=0.03), -6, s)
    boulders([(-60, -70, 9, -2), (48, -66, 8, -2)], matter("#0c0c20", "#1c1c3c", "#34345c", scale=0.2, bump=1.0), 7)
    sun((0.5, -0.75, -0.4), "#d8d0ff", 1.8, 0.05)
    sun((-0.5, 0.7, -0.4), "#ffb8e8", 1.6, 0.08)
    lamp(0, -16, 5, "#ffc070", 9000, 2)
    sparks((0, 0, 26), (40, 16, 12), 150, "#e8c0ff", 5, (0.06, 0.16), 3)
    return {"exposure": 0.1, "glow": 0.95, "shadows": (0.004, 0.0, 0.018), "left": 0.42}


def elven_arch(x, y, wide, tall, stone, z=0.0, broken=False, turn=0.0, seed=0):
    """A slender pointed arch of the elves, with leaves of stone at its top."""
    with group(x, y, z, turn):
        for s in (-1, 1):
            column(s * wide / 2, 0, wide * 0.085, tall * 0.62, stone, 0, broken and s > 0, 10, seed + s)
        t = np.linspace(0, 1, 16)
        for s in (-1, 1):
            keep = t if not (broken and s > 0) else t[:9]
            path = np.stack([s * wide / 2 * (1 - keep ** 1.8) * (1 + 0.25 * np.sin(keep * math.pi)), 0 * keep, tall * (0.62 + 0.38 * np.sin(keep * math.pi / 2))], -1)
            tube(path, wide * 0.06, stone, 10, 0.15, seed)
            inner = path * (0.86, 1, 1) - (0, 0, tall * 0.035)
            tube(inner, wide * 0.03, stone, 8)
        if not broken:
            for s in (-1, 0, 1):
                horn(s * wide * 0.09, 0, tall * 0.98, tall * (0.24 if s == 0 else 0.15), wide * 0.055, stone, s * 0.5, 0, 0.1)


@picture("CoverDireMaulEast")
def dire_maul_east():
    shot(17, 54, 3.0, 0.2)
    fog("#9ac878", "#4a8078", near=50, range=110, top=16, most=0.9, shine="#fbffc8", halo=0.5, tight=20)
    backdrop((0, "#d0e898"), (0.35, "#98c890"), (1, "#3a6a80"), clouds=("#e8f8c0", "#5a9088", 0.55, 2.4), glow=((0.62, 0.55), "#fbffc8", 0.6, 0.9), seed=6.0)
    ambient("#98c0a8", "#5a7a40", 0.7)
    marble = matter("#4c5a54", "#93a294", "#e6ebd4", scale=0.4, bump=0.7, top=("#5a8a30", 0.45), dirt=("#34502a", 1.6))
    walls = masonry("#3c4a44", "#7c8c7c", "#c8d0b4", (2.0, 0.95), scale=0.25, top=("#5a8a30", 0.4), dirt=("#34502a", 2))
    lawn = matter("#1c300f", "#3f6420", "#7a9a3c", scale=0.3, bump=0.8)
    bark = matter("#1a140c", "#4c3c26", "#86704a", scale=0.7, stretch=(1, 1, 0.3), bump=1.0, top=("#5a8a30", 0.35))
    leaves, moss = foliage("#1c3c0e", "#4c8a24", "#b0d850"), foliage("#2c4414", "#6a8c30", "#b4c464")
    violet = gem("#a050ff", "#d090ff", 2.4)
    height = rolling(0.3, 2.0, 8, 13, 5, 0.4)
    land(height, lawn, (-90, 56), (-50, 130))
    for k, (y, w, t) in enumerate(((1.5, 7.6, 11.6), (13, 7.6, 11.6), (26, 7.6, 11.6))):
        elven_arch(0, y, w, t, marble, 0.4, False, 0, k)
    for k in range(5):
        block(0, 1 + k * 0.9 + 4, k * 0.16 - 0.3, (9.5 - k * 0.3, 9, 0.5), walls, 0.08, k, cuts=8)
    # The ruined wings, and the tree that split them.
    for x, y, w, h, s in ((-12.5, 7, 11, 7.6, 1), (13, 8, 11, 6.4, 2), (-29, 9, 13, 8.2, 3), (28, 11, 13, 7, 4)):
        wall(x, y, w, h, walls, 1.4, [arch(2.2, 4.6, "gothic", 1.0)] if s != 2 else [], crown=False, seed=s)
    for x, y, h, b, s in ((-7.4, -2, 7.2, False, 1), (7.8, -2.2, 4.0, True, 2), (-13.6, 0.5, 5.0, True, 3), (14.6, 1, 7.6, False, 4), (-20, 2, 8.0, False, 5), (-30, 1, 5.4, True, 6), (-42, 6, 8, False, 7)):
        column(x, y, 0.62, h, marble, float(height(np.array([x]), np.array([y]))[0]) - 0.2, b, 12, s)
    for x, y, h, s in ((9.6, 14, 16.5, 1), (-14, 17, 17, 2), (-24, 15, 18, 3), (24, 16, 17, 4), (-38, 16, 18, 5), (-54, 14, 17, 6), (35, 20, 18, 7)):
        tree(x, y, h, bark, leaves, 0, s, 0.075, 0.45, 0.55, 9000, 0.42, spread=0.85, roots=9)
        vines([(x + k * 1.5 - 4, y - 2 - k % 3, h * 0.72, h * 0.34) for k in range(6)], moss, moss, s, 0.04)
    vines([(x, 1.2, z, l) for x, z, l in ((-3.6, 8.4, 4.2), (-2.4, 10.2, 2.6), (3.4, 8.8, 3.4), (2.0, 10.6, 2.2), (0.6, 11.6, 1.6))], moss, moss, 2, 0.04)
    crystals(-5.4, -0.6, 2.4, violet, 6, 0, 3)
    crystals(5.6, 0.2, 1.8, violet, 5, 0, 4)
    for x, y in ((-5.4, -2.2), (5.6, -1.6)):
        lamp(x, y, 1.2, "#b060ff", 380, 0.5)
    bush([(x, y, float(height(np.array([x]), np.array([y]))[0]) + 0.3) for x, y in scatter_xy(46, (-56, 32), (-6, 14), 8, ((0, 3, 5.5),))], leaves, 1.2, 260, 0.34, 2)
    grass(15000, (-58, 33), (-20, 14), 0.8, moss, height, 5, ((0, 2, 4.2),), 0.6, 0.04)
    heap([(-9.4, -3.4), (9.8, -3.8), (4.4, -4.4), (-17, -2), (19, -2), (-25, -3)], marble, 1.1, 4)
    sun((0.5, -0.55, -0.6), "#fff4c0", 3.6, 0.03)
    sun((-0.2, 0.8, -0.5), "#f0ffb0", 2.0, 0.08)
    ray(-5, 9, 21, 8, 21, "#f8ffc0", 0.2, 0.28, 2)
    ray(3, 16, 21, 9, 21, "#f8ffc0", 0.2, 0.28, 5)
    ray(-26, 12, 21, 9, 21, "#f8ffc0", 0.16, 0.28, 7)
    sparks((0, 0, 5), (18, 5, 3), 130, "#f4ffa0", 3, (0.016, 0.045), 3)
    return {"exposure": -0.1, "glow": 0.75, "shadows": (0.0, 0.006, 0.006), "left": 0.4}


@picture("CoverDireMaulNorth")
def dire_maul_north():
    shot(14, 44, 2.6, 0.2)
    fog("#8a6a52", "#4a4a68", near=42, range=80, top=13, most=0.86, shine="#ffd8a0", halo=0.45, tight=22)
    backdrop((0, "#6a5048"), (1, "#23243c"))
    ambient("#9098c0", "#8a6040", 0.7)
    walls = masonry("#2c2c34", "#65626a", "#a8a29c", (1.9, 0.9), scale=0.25, dirt=("#2a2420", 1.6))
    marble = matter("#34343c", "#77747a", "#c4beb4", scale=0.4, bump=0.7)
    floor = matter("#1c1816", "#4c433c", "#857a6c", scale=0.35, bump=0.7, pattern="bricks", size=(2.4, 2.4), gap=0.04)
    wood, bone, iron = timber("#241409", "#6a4424", "#a87444"), matter("#7a6a4c", "#cbb98e", "#f6ecd0", scale=1.0), metal()
    hide, fur = matter("#3a2010", "#7a4c28", "#b88450", scale=1.0, bump=0.9), foliage("#2a1a10", "#6a4c30", "#a88a60")
    red = cloth("#5a0e0a", "#b8281a", "#e8b04a")
    hall(walls, floor, 14, 11, 8, 0.75, lit("#8aa8ff", 1.4), 3, marble, "gothic", skip=(0,))
    # The throne of the king of the ogres.
    for k, (w, d) in enumerate(((11, 9), (9, 7), (7, 5.4))):
        block(0, 4.5, 0.55 * k, (w, d, 0.56), walls, 0.1, k, cuts=8)
    with group(0, 4.6, 1.6):
        block(0, 0, 0, (4.4, 3.0, 1.9), wood, 0.12, 3)
        block(0, 1.3, 1.6, (4.2, 0.8, 5.6), wood, 0.12, 4, taper=0.84)
        for s in (-1, 1):
            block(s * 2.0, -0.1, 1.7, (0.85, 3.0, 1.5), wood, 0.12, 5 + s)
            skull(s * 2.0, -1.5, 3.1, 1.15, bone, matter("#0a0604"), 0, light=None)
            horn(s * 1.9, 1.2, 6.2, 4.6, 0.42, bone, s * 0.38, 0, 0.42)
            horn(s * 2.5, 1.2, 4.6, 3.4, 0.32, bone, s * 0.62, 0, 0.42)
        block(0, -0.2, 1.8, (3.2, 2.6, 0.45), hide, 0.1, 9)
        skull(0, 0.7, 6.3, 2.5, bone, matter("#0a0604"), 0, light=lit("#ff7a20", 7))
        bush([(a, 0.6, 2.4 + b) for a, b in ((-1.6, 0), (1.6, 0), (-1.6, 1.6), (1.6, 1.6), (-1.2, 3.2), (1.2, 3.2))], fur, 0.5, 260, 0.2, 2)
    for x, y in ((-4.7, 0.6), (4.7, 0.6)):
        bowl(x, y, 0, iron, int(x) + 9, 1500, 1.25)
    for x, y in ((-20, 3), (12, 3), (-33, 4)):
        bowl(x, y, 0, iron, int(x) + 50, 1300, 1.1)
    for x in (-8, 8, -24, 16, -40):
        drape(x, 9.2, 12.2, 2.7, 7.0, red, 0.02, int(x), 0.2)
        beam((x - 1.6, 9.1, 12.2), (x + 1.6, 9.1, 12.2), 0.12, wood)
    # The club of the king, meat and loot.
    beam((3.6, 1.4, 0.2), (5.8, 2.4, 5.2), 0.24, wood)
    turned([(0.3, -0.9), (0.62, -0.5), (0.72, 0.5), (0.5, 1.1), (0.01, 1.25)], wood, 20, 6.1, 2.5, 5.6)
    for k in range(10):
        a = k * 2.4
        horn(6.1 + 0.6 * math.cos(a), 2.5 + 0.6 * math.sin(a), 5.1 + 0.13 * k, 0.42, 0.12, iron, math.cos(a) * 1.6, 0, 0)
    for x, y, r, h in ((-7.6, -1.2, 0.55, 1.3), (-8.8, -0.6, 0.55, 1.3), (-8.0, 0.4, 0.55, 1.3), (8.6, -0.8, 0.55, 1.3)):
        barrel(x, y, 0, r, h, wood, iron)
    coins(-3.4, -1.6, 0, 1.2, 0.5, gold(), 260, 2, [gem("#e02030", "#ff4050"), gem("#20c060", "#50ff90")])
    heap([(-13.6, -0.6), (12.8, -1.6), (-17, -1), (-28, -2)], walls, 0.9, 4)
    for k in range(14):
        tube([(-6.2 + 0.35 * k, -2.6 + 0.2 * math.sin(k * 2.1), 0.06), (-5.9 + 0.35 * k + 0.3 * math.cos(k), -2.5 + 0.3 * math.sin(k * 3), 0.1)], 0.05, bone, 6) if k % 3 else None
    panel((-7, -9, 16), (0, 3, 4), "#d8dcff", 4200, 5)
    ray(-4, 7, 14.5, 7, 14.5, "#c8d4ff", 0.2, 0.2, 2)
    sparks((0, 0, 4), (10, 4, 3), 120, "#ffb050", 4, (0.012, 0.036), 3)
    return {"exposure": 0.3, "glow": 0.85, "shadows": (0.004, 0.0, 0.012), "left": 0.42}


@picture("CoverDireMaulWest")
def dire_maul_west():
    shot(15, 47, 2.8, 0.2)
    fog("#6a4aa8", "#34346a", near=46, range=85, top=14, most=0.87, shine="#ffd0ff", halo=0.5, tight=20)
    backdrop((0, "#4a3480"), (1, "#181838"))
    ambient("#9090d0", "#6a48a0", 0.75)
    walls = masonry("#26263a", "#585672", "#9c98b8", (1.9, 0.9), scale=0.25)
    marble = matter("#30304a", "#706e8c", "#c4c0d8", scale=0.4, bump=0.7)
    floor = matter("#171628", "#403e5c", "#7a7696", scale=0.35, bump=0.6, pattern="bricks", size=(2.4, 2.4), gap=0.04, rough=0.45)
    gilt = gold()
    violet, force = gem("#b058ff", "#e0a0ff", 3.0), lit("#f0c0ff", 9.0, "#b060ff")
    hall(walls, floor, 15.5, 12, 9, 0.8, lit("#7a60d8", 1.6), 5, marble, "gothic", skip=(0,))
    plate(arch(7.5, 12.5, "gothic"), (), 0.1, lit("#5a3aa8", 0.9), 0.02, y=11.4)
    # The prison: a crystal between the pylons that feed it.
    for k, r in enumerate((6.6, 5.6)):
        turned([(r, -0.2), (r, 0.45 + 0.4 * k), (r - 0.25, 0.5 + 0.4 * k), (0.01, 0.5 + 0.4 * k)], marble, 64, 0, 3)
    for r in (5.2, 4.2):
        t = np.linspace(0, TAU, 80)
        tube(np.stack([r * np.cos(t), 3 + r * np.sin(t), np.full(80, 0.95)], -1), 0.05, force, 6, caps=False)
    for k in range(12):
        a = TAU * k / 12
        block(4.7 * math.cos(a), 3 + 4.7 * math.sin(a), 0.9, (0.5, 0.12, 0.08), force, turn=a + math.pi / 2, bevel=0.01)
    crystal(0, 3, 6.6, 1.55, violet, 3.4, seed=2)
    with group(0, 3, 3.6, tip=math.pi):
        crystal(0, 0, 2.2, 1.55, violet, -0.4, seed=2)
    for a, z, s in ((0.4, 3.4, 1.5), (2.2, 5.0, 1.2), (3.8, 3.0, 1.4), (5.2, 6.2, 1.1)):
        crystal(2.7 * math.cos(a), 3 + 2.7 * math.sin(a), s, s * 0.26, violet, z, 0.3, a)
    lamp(0, -1.6, 5.4, "#d080ff", 2600, 1.4)
    halo(0, 1, 6.2, 15, "#c080ff", 0.45)
    for x, y in ((-5.9, 0.2), (5.9, 0.2), (-4.2, 8.2), (4.2, 8.2)):
        with group(x, y, 0):
            block(0, 0, 0, (1.7, 1.7, 1.1), marble, 0.08, 3)
            block(0, 0, 1.1, (1.1, 1.1, 4.6), walls, 0.06, 4, taper=0.7)
            for s in (-1, 1):
                horn(s * 0.42, 0, 5.4, 1.7, 0.16, gilt, s * 0.4, 0, 0.3)
            crystal(0, 0, 1.5, 0.36, violet, 6.0)
        halo(x, y - 0.8, 6.7, 3.6, "#d090ff", 0.55)
        lamp(x, y - 1.2, 6.4, "#c070ff", 420, 0.5)
        path = [(x * (1 - t) + 0.25 * math.sin(k * 2.3 + x) * math.sin(t * math.pi), y * (1 - t) + 3 * t, 6.7 - 0.3 * t + 0.35 * math.sin(k * 1.7 + x) * math.sin(t * math.pi)) for k, t in enumerate(np.linspace(0, 1, 16))]
        tube(path, 0.075, force, 6)
        tube([(a + 0.1 * math.sin(i * 3.1), b, c + 0.16 * math.cos(i * 2.7)) for i, (a, b, c) in enumerate(path)], 0.035, force, 5)
    for x, y, s in ((-12, 1.4, 1), (12.6, 1.8, 2), (-21, 2, 3), (-33, 3, 4)):
        crystals(x, y, 3.0, violet, 7, 0, s)
        lamp(x, y - 2, 1.6, "#b060ff", 700, 0.8)
    heap([(-9.4, -2.2), (9.6, -2.6), (-16, -1.6), (17, -1), (-26, -2)], marble, 1.0, 4)
    panel((-8, -11, 16), (0, 3, 5), "#e4dcff", 5200, 5)
    sparks((0, 1, 5), (9, 4, 3), 200, "#f0b0ff", 6, (0.014, 0.045), 3)
    return {"exposure": 0.2, "glow": 0.95, "shadows": (0.004, 0.0, 0.018), "left": 0.42}


@picture("CoverGnomeregan")
def gnomeregan():
    shot(15, 47, 2.8, 0.2)
    fog("#5a8a48", "#34504a", near=46, range=85, top=14, most=0.87, shine="#e8ff90", halo=0.5, tight=20)
    backdrop((0, "#3c6a34"), (1, "#14241f"))
    ambient("#a0b098", "#5a7a3a", 0.7)
    steel = metal("#23282a", "#566064", "#a4b0b0", rough=0.45, scale=0.4, bump=0.4, pattern="bricks", size=(2.2, 2.2), gap=0.03)
    brass = metal("#4a2c10", "#a86c28", "#f4c068", rough=0.3, scale=0.5)
    copper, rust = metal("#3a160a", "#8c4422", "#e08850", rough=0.38, scale=0.5), metal("#24140c", "#5c3a24", "#946444", rough=0.7, scale=0.6)
    acid, bulb = lit("#c8ff50", 6.0, "#4ac818"), lit("#ffe8a0", 9.0, "#ffa030")
    hall(steel, metal("#1c2122", "#454e50", "#8a9694", rough=0.35, pattern="bricks", size=(2.0, 2.0), gap=0.04), 16, 11, 9, 0.7, None, 5, rust, "round", True, wall_holes=False)
    # The great wheels.
    gear(0, 5.5, 6.6, 5.0, 22, brass, 0.9, 0, 0.1, 6, copper)
    gear(7.4, 6.4, 10.8, 2.5, 13, copper, 0.7, 0, 0.12, 5, brass)
    gear(-7.6, 6.2, 11.0, 2.7, 14, steel, 0.7, 0, 0.2, 5, brass)
    gear(-7.0, 6.8, 3.2, 2.3, 12, copper, 0.7, 0, 0.0, 5, brass)
    gear(7.4, 6.8, 4.4, 2.9, 15, steel, 0.7, 0, 0.1, 5, copper)
    for x, z, r, m in ((-17, 9, 3.6, brass), (-13, 4.6, 2.2, copper), (17, 8.6, 3.4, copper), (-26, 6, 3.4, steel), (-31, 11, 2.6, brass), (-42, 8, 4.2, copper), (25, 5, 3.0, brass)):
        gear(x, 7.6, z, r, int(r * 4.6), m, 0.7, 0, x, 5, brass)
    # The tank that leaks, pipes and gauges.
    glow_glass = streaks(((0.0, "#2c7a0c"), (0.5, "#8cf028"), (1.0, "#f4ffa8")), 2.6, (0.7, 0.7, 0.5))
    for x, y, r, h in ((-3.0, 1.4, 1.15, 4.4), (3.4, 1.0, 1.35, 3.6), (-13.6, 2, 1.6, 5.4), (13.6, 2, 1.5, 4.6), (-24, 2.4, 1.8, 6)):
        turned([(r * 1.2, -0.1), (r * 1.2, 0.5), (r * 1.05, 0.6), (r * 1.05, 0.62)], brass, 40, x, y)
        turned([(r, 0.6), (r, h)], glow_glass, 40, x, y)
        turned([(r * 1.05, h), (r * 1.2, h + 0.08), (r * 1.2, h + 0.5), (r * 0.8, h + 1.0), (0.2, h + 1.2), (0.16, h + 1.7), (0.01, h + 1.72)], brass, 40, x, y)
        for a in range(6):
            t = TAU * a / 6
            tube([(x + r * 1.03 * math.cos(t), y + r * 1.03 * math.sin(t), 0.5), (x + r * 1.03 * math.cos(t), y + r * 1.03 * math.sin(t), h + 0.1)], 0.07, brass, 7)
        lamp(x, y - r * 2, h * 0.5, "#a8ff40", 420 * r, 0.8)
        halo(x, y - r - 0.3, h * 0.55, h * 2.0, "#a0ff40", 0.32)
    for path, r, m in (([(-3.0, 1.4, 6), (-3.0, 1.4, 8.6), (-5.2, 3, 9.6), (-5.6, 5, 14), (-5.6, 5, 17)], 0.24, copper), ([(3.4, 1.0, 5.2), (3.4, 1.2, 7.4), (5.2, 3, 8.2), (10.6, 4, 8.2), (10.8, 4, 16)], 0.26, brass), ([(-13.6, 2, 7), (-13.6, 2.4, 12), (-20, 4, 13), (-34, 5, 13)], 0.3, copper), ([(-50, 4, 1.2), (-28, 4, 1.2), (-18, 3.6, 1.2), (-17.6, 3.6, -1)], 0.36, rust), ([(9, 3.4, 1.0), (20, 4, 1.0), (32, 4, 1.4)], 0.36, rust)):
        tube(curve(path, 10), r, m, 14)
    for x, y, z in ((-9.8, 8.6, 7.6), (9.9, 8.4, 8.0), (-20, 8.6, 12.0), (21, 8.6, 12.4), (-36, 8.6, 9)):
        sphere(x, y, z, 0.32, bulb, 2)
        lamp(x, y - 1.6, z, "#ffc060", 500, 0.4)
        halo(x, y - 0.8, z, 3.4, "#ffc860", 0.4)
    skin(lambda u, v: (1.0 + 7.4 * (u - 0.5) * np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)) + 0.25 * np.sin(v * 17), -4.2 + 4.6 * v, 0 * u + 0.05), 40, 40, acid)
    lamp(1, -3, 1.4, "#a8ff40", 500, 1.2)
    for x, y, s in ((-7.6, -0.6, 1.0), (-8.6, 0.4, 0.8), (8.8, -0.4, 1.1), (10, 0.4, 0.8)):
        crate(x, y, 0, s, rust, x, brass)
    panel((-8, -10, 16), (0, 4, 5), "#fff0d0", 5200, 6)
    for x, y, w, t, s in ((-6, 4, 8, 7, 1), (9, 4, 9, 8, 2), (-24, 5, 12, 9, 3)):
        smoke(x, y, 6, w, t, "#8ab868", 0.35, s)
    sparks((1, -1, 4), (9, 4, 3), 130, "#d0ff60", 5, (0.012, 0.036), 3)
    return {"exposure": 0.15, "glow": 0.85, "shadows": (0.0, 0.004, 0.006), "left": 0.42}


@picture("CoverHallOfThanes")
def hall_of_thanes():
    shot(17, 54, 3.2, 0.2)
    fog("#7a6250", "#38405c", near=52, range=100, top=16, most=0.87, shine="#ffe0a0", halo=0.45, tight=20)
    backdrop((0, "#4a3c38"), (1, "#161a2a"))
    ambient("#90a0c8", "#8a6440", 0.7)
    stone = masonry("#20242e", "#4c5462", "#8e98a4", (2.2, 1.05), scale=0.2)
    carved = matter("#262a34", "#565e6c", "#a0a8b2", scale=0.35, bump=0.7)
    floor = matter("#14171e", "#383e4a", "#6e7682", scale=0.35, bump=0.5, pattern="bricks", size=(2.6, 2.6), gap=0.04, rough=0.4)
    gilt, bronze, iron = gold(), metal("#3a2010", "#8a5426", "#e0a050", rough=0.35, scale=0.3), metal()
    glow, rune = lit("#ffcf7a", 7.0, "#ff9020"), lit("#8ad8ff", 7.0, "#2a80ff")
    hall(stone, floor, 17, 13, 10, 1.0, None, 5, carved, "gothic", skip=(0,), wall_holes=False)
    for k in range(4):
        block(0, 7 + 0.7 * k, 0.32 * k - 0.1, (13 - k, 9, 0.34), carved, 0.08, k, cuts=8)

    def eight(r, z, squash=1.0):
        return [(r * math.cos(math.pi / 8 + k * math.pi / 4), z + squash * r * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]
    # The door with eight sides, its bands, its runes and its hammer.
    with group(0, 11.2, 1.1):
        plate(eight(6.4, 5.6), [eight(5.2, 5.6)], 1.7, carved, 0.1)
        plate(eight(5.5, 5.6), [eight(4.75, 5.6)], 1.9, gilt, 0.08)
        plate(eight(4.8, 5.6), (), 0.7, bronze, 0.06, y=0.2)
        for s in (-1, 1):
            for z in (2.8, 5.6, 8.4):
                block(s * 2.35, -0.3, z - 0.26, (3.6 if z == 5.6 else 2.8, 0.34, 0.52), gilt, bevel=0.05)
                for k in range(4):
                    sphere(s * (1.0 + 0.8 * k), -0.5, z, 0.13, carved, 2)
            block(s * 0.17, -0.35, 1.3, (0.12, 0.3, 8.6), gilt, bevel=0.02)
        plate(eight(1.75, 5.6), (), 0.5, carved, 0.06, y=-0.55)
        plate(eight(1.45, 5.6), (), 0.5, gilt, 0.05, y=-0.7)
        block(0, -1.05, 5.75, (1.7, 0.32, 0.72), iron, bevel=0.06)
        block(0, -1.05, 4.6, (0.26, 0.24, 1.3), iron, bevel=0.03)
        for k in range(16):
            a = TAU * (k + 0.5) / 16
            block(5.86 * math.cos(a), -0.98, 5.6 + 5.86 * math.sin(a) - 0.2, (0.2, 0.08, 0.42), rune, bevel=0.01)
            lamp(5.86 * math.cos(a), -1.8, 5.6 + 5.86 * math.sin(a), "#50a8ff", 26, 0.2)
    # Two thanes of stone keep watch.
    for s in (-1, 1):
        with group(s * 8.0, 6.4, 0, s * -0.18):
            block(0, 0, 0, (3.0, 2.8, 1.7), carved, 0.08, 4)
            sculpt([("ball", (0, 0, 4.0), (1.35, 0.95, 1.6)), ("ball", (0, -0.1, 6.0), (0.72, 0.68, 0.8)), ("ball", (s * 1.35, -0.1, 4.7), (0.62, 0.6, 0.66)), ("ball", (-s * 1.35, -0.1, 4.7), (0.62, 0.6, 0.66)),
                    ("bone", (1.4, -0.2, 4.4), (0.4, -1.1, 3.7), 0.42, 0.34), ("bone", (-1.4, -0.2, 4.4), (-0.4, -1.1, 3.7), 0.42, 0.34), ("bone", (-0.6, 0, 3.0), (-0.65, -0.1, 1.9), 0.55, 0.5), ("bone", (0.6, 0, 3.0), (0.65, -0.1, 1.9), 0.55, 0.5),
                    ("bone", (0, -0.55, 5.6), (0, -0.95, 4.1), 0.62, 0.22), ("ball", (0, -0.72, 6.0), (0.16, 0.2, 0.2))], carved, 0.06, 0.16, (0.5, 0.03))
            turned([(0.78, 6.1), (0.84, 6.3), (0.74, 6.7), (0.4, 7.05), (0.01, 7.2)], gilt, 32, 0, -0.02)
            for k in (-1, 1):
                horn(k * 0.7, 0, 6.45, 1.1, 0.17, bronze, k * 0.6, 0, 0.4)
            beam((0, -1.2, 1.6), (0, -1.2, 4.0), 0.14, bronze)
            block(0, -1.2, 1.55, (1.7, 0.7, 0.85), iron, 0.05, bevel=0.06)
    for x, y in ((-5.0, 1.8), (5.0, 1.8), (-15, 6), (15, 6), (-25, 6), (-35, 6)):
        bowl(x, y, 0, bronze, int(x) + 40, 1500, 1.35)
    for x in (-15, 15, -25, -35, 25):
        shield = [(1.5 * math.cos(a), 1.5 * math.sin(a)) for a in np.linspace(0, TAU, 9)[:-1]]
        plate(shield, (), 0.4, bronze, 0.08, x, 12.2, 9.0)
        plate([(a * 0.66, b * 0.66) for a, b in shield], (), 0.5, gilt, 0.05, x, 12.0, 9.0)
        drape(x, 12.2, 7.4, 2.6, 4.6, cloth("#0e1c44", "#2c4c9c", "#d8a840"), 0.0, x, 0.25)
    panel((-8, -14, 18), (0, 8, 6), "#ffe8c8", 7800, 6)
    sparks((0, 2, 5), (12, 5, 4), 110, "#ffd080", 3, (0.014, 0.04), 3)
    return {"exposure": 0.2, "glow": 0.85, "shadows": (0.0, 0.0, 0.014), "left": 0.42}


@picture("CoverHyjalSummit")
def hyjal():
    shot(110, 330, 16, 0.2)
    fog("#7a9ad8", "#3a4a90", near=300, range=800, top=130, most=0.93, shine="#fff0c8", halo=0.45, tight=20)
    backdrop((0, "#f0c8b0"), (0.25, "#b898cc"), (0.6, "#4a5cac"), (1, "#141c4c"), clouds=("#ffd8c0", "#3c4888", 0.56, 2.8), glow=((0.655, 0.36), "#ffe8b0", 0.6, 1.0), stars=1.0, seed=8.0, y=3000)
    ambient("#7a90d0", "#7a80a8", 0.6)
    bark = matter("#241a18", "#5c4636", "#a08462", scale=0.09, stretch=(1, 1, 0.35), bump=1.0, top=("#4c7a50", 0.2))
    leaves = foliage("#123c34", "#2c8a5c", "#a4f08c")
    snow_rock = matter("#26304c", "#4c5c80", "#8c9cc0", scale=0.02, bump=1.0, top=("#eef2fc", 0.75), detail=9)
    lawn = matter("#152c2c", "#2c5444", "#5c8a5c", scale=0.05, bump=0.6)
    # The lake that holds the light, the shores and the woods.
    skin(lambda u, v: (-760 + 1250 * u, -330 + 520 * v, 0 * u), 2, 2, water("#16264c", rough=0.03, waves=0.15, scale=0.12))
    height = lambda x, y: 7 * fbm(np.stack([x * 0.012, y * 0.02, 0 * x + 3], -1), 5) + 0.12 * (y - 60)
    land(height, lawn, (-900, 620), (60, 700), (360, 160))
    # The world tree, whose crown fills the sky.
    tree(0, 90, 112, bark, leaves, 0, 11, 0.095, 0.26, 0.62, 46000, 2.9, 5, 0.9, 11, start=0.42, flat=0.5)
    for k in range(9):
        a = TAU * k / 9
        tube(curve([(7 * math.cos(a), 90 + 6 * math.sin(a), 16), (12 * math.cos(a), 90 + 10 * math.sin(a), 6), (22 * math.cos(a + 0.2), 88 + 16 * math.sin(a + 0.2), 2.4), (34 * math.cos(a + 0.3), 86 + 22 * math.sin(a + 0.3), -1)], 7), [4.6, 3.8, 2.4, 0.8], bark, 12, 0.3, k)
    lamp(0, 66, 24, "#a0ffb8", 260000, 8)
    halo(0, 60, 66, 130, "#c8ffb0", 0.28)
    for x, y, r, h, s in ((-330, 520, 210, 190, 3), (290, 560, 230, 215, 5), (-150, 640, 170, 140, 8), (150, 640, 160, 130, 9), (-560, 480, 230, 170, 4), (500, 500, 200, 180, 6)):
        mount(x, y, r, h, snow_rock, -20, s, 1.25)
    forest([(x, y, s) for x, y, s in scatter(330, (-760, 460), (72, 260), 5, ((0, 90, 40),), (0.7, 1.4))], 26, bark, foliage("#0f2a34", "#24564e", "#6aa078"), 3, None, 4, height)
    for x, y in ((-34, 66), (38, 64), (-90, 70), (92, 72), (-190, 80)):
        crystal(x, y, 9, 1.6, gem("#80e8ff", "#c0fbff", 3.0), 2)
        lamp(x, y - 6, 8, "#90f0ff", 26000, 3)
        halo(x, y - 5, 7, 26, "#a0f0ff", 0.4)
    boulders([(-150, -150, 22, -5), (120, -140, 18, -5), (-230, -170, 14, -5)], matter("#0a1020", "#1c2844", "#34466c", scale=0.08, bump=1.0), 7)
    grass(2600, (-250, 170), (52, 74), 5, foliage("#143430", "#3c7050", "#90c07c"), height, 5, (), 0.6, 0.3)
    sun((-0.15, 0.85, -0.35), "#ffe0b0", 2.6, 0.06)
    sun((0.55, -0.7, -0.45), "#b8c8ff", 1.6, 0.1)
    mist(58, 7, 16, "#e0d0e8", 0.5, 2)
    mist(250, 16, 44, "#d0c0e8", 0.5, 5)
    sparks((0, 60, 50), (70, 24, 24), 240, "#e8ffb0", 5, (0.16, 0.42), 3)
    return {"exposure": 0.05, "glow": 0.9, "shadows": (0.002, 0.0, 0.016), "left": 0.4}


@picture("CoverKroldokStronghold")
def kroldok():
    shot(17, 54, 3.0, 0.2)
    fog("#b86a40", "#3c2c4c", near=52, range=100, top=17, most=0.9, shine="#ffc880", halo=0.5, tight=20)
    backdrop((0, "#f08a40"), (0.3, "#b8503c"), (0.7, "#4a2850"), (1, "#181438"), clouds=("#ff9a58", "#382044", 0.6, 2.6), glow=((0.68, 0.28), "#ffb860", 0.6, 1.0), stars=0.5, seed=9.0)
    ambient("#806890", "#a05a38", 0.5)
    wood, dark, bone, iron = timber("#241208", "#6a3c20", "#a86c3c"), timber("#120805", "#3a2012", "#6a4022"), matter("#7a684c", "#ccb890", "#f8eed4", scale=1.0), metal("#101012", "#34343a", "#74747c")
    earth, stone = matter("#241510", "#5c3624", "#96643e", scale=0.3, bump=0.9), matter("#1c1618", "#4a3c3a", "#8a746a", scale=0.2, bump=1.0, detail=9)
    red, hide = cloth("#4a0a08", "#b01e18", "#101010"), matter("#3a2012", "#7c4e2c", "#b88a58", scale=0.8, bump=0.9)
    height = rolling(0.25, 2.2, 10, 14, 6, 0.4)
    land(height, earth, (-90, 56), (-50, 130))
    # The gate with its two towers of iron and tusks.
    for s in (-1, 1):
        with group(s * 5.6, 2.4, -0.3):
            turned([(2.4, 0), (2.2, 1.0), (1.75, 6.6), (2.1, 7.0), (2.3, 7.6), (2.3, 8.0), (0.01, 8.0)], wood, 14, wobble=0.04, seed=s)
            for h, r in ((1.6, 2.24), (4.2, 2.03), (6.4, 1.86)):
                turned([(r + 0.02, h), (r + 0.16, h + 0.08), (r + 0.16, h + 0.4), (r, h + 0.48)], iron, 28)
                for k in range(9):
                    a = math.pi + math.pi * (k + 0.5) / 9
                    horn(r * math.cos(a), r * math.sin(a), h + 0.24, 0.35, 0.11, iron, math.cos(a) * 2.2, 0, 0)
            for k in range(8):
                a = TAU * k / 8 + 0.2
                horn(2.1 * math.cos(a), 2.1 * math.sin(a), 7.5, 3.4, 0.24, iron, 0.32 * math.cos(a), 0, 0.12)
            turned([(1.7, 8.0), (1.5, 9.4), (0.9, 11.2), (0.25, 12.6), (0.01, 13.4)], dark, 12, wobble=0.08, seed=s + 3)
            window(0, -2.02, 4.9, 0.6, 1.2, lit("#ffa040", 8, "#ff6010"), None, "round")
            drape(0, -2.35, 4.1, 1.5, 3.2, red, 0.02, s, 0.3)
        horn(s * 3.4, 0.6, 0, 7.6, 0.55, bone, -s * 0.1, 0, 0.28)
    beam((-4.4, 1.6, 7.3), (4.4, 1.6, 7.3), 0.42, dark)
    beam((-4.4, 1.5, 6.4), (4.4, 1.5, 6.4), 0.3, wood)
    for k in range(9):
        horn(-3.6 + 0.9 * k, 1.5, 7.5, 1.9 if k % 2 else 1.3, 0.16, iron, 0, 0, 0)
    skull(0, 0.7, 6.4, 2.0, bone, matter("#080403"), 0, light=lit("#ff5a14", 9))
    for s in (-1, 1):
        horn(s * 0.8, 0.9, 7.9, 1.9, 0.26, bone, s * 0.7, 0, 0.42)
    for k in range(9):
        beam((-2.9 + 0.72 * k, 3.0, 0), (-2.9 + 0.72 * k, 3.0, 5.9), 0.17, iron)
    for z in (1.4, 3.4, 5.2):
        beam((-3.2, 2.9, z), (3.2, 2.9, z), 0.14, iron)
    lamp(0, 5, 2.4, "#ff7a24", 3000, 1.6)
    plate(arch(6.6, 6.0, "flat"), (), 0.1, matter("#120604", "#34140a", "#6a2c12", scale=0.3), y=8)
    palisade([(-26, 7), (-16, 4.4), (-7.4, 3.2)], 5.4, dark, 0.36, 3)
    palisade([(7.4, 3.2), (16, 4.8), (27, 7.4)], 5.4, dark, 0.36, 7)
    for x, y, r, t, s in ((-15, 11, 3.4, 6.6, 1), (15.6, 12, 3.6, 7.0, 2), (-28, 12, 3.8, 7.0, 3), (28, 13, 3.4, 6, 4), (-44, 12, 4.0, 7.4, 5)):
        hut(x, y, r, t, wood, hide, bone, 0.4, 0.2, s, lit("#ffa040", 5))
    for x, y in ((-2.7, -1.6), (2.8, -1.6), (-12, 0), (12.4, 0), (-22, 2), (-36, 3)):
        bowl(x, y, float(height(np.array([x]), np.array([y]))[0]), iron, int(x) + 40, 1300, 1.25)
    for x, y, t, a in ((-9.6, -1.0, 7.8, 0.12), (9.8, -1.0, 7.4, -0.12), (-18.6, 0.8, 7.4, 0.1), (20, 1, 7, -0.1)):
        pole_banner(x, y, t, 1.9, 3.8, red, dark, 0, a, 0.1, int(x), 0.25, iron)
    for x, s in ((-6.8, 0.5), (7.0, 0.45)):
        beam((x, -2.0, -0.2), (x, -2.0, 2.4), 0.09, dark)
        skull(x, -2.1, 2.2, 0.9, bone, matter("#080403"), 0)
    for x, y, r, h, s in ((-150, 260, 70, 60, 3), (120, 250, 80, 74, 5), (-60, 280, 60, 40, 7), (50, 300, 60, 46, 8)):
        mount(x, y, r, h, matter("#3a2230", "#6c3e40", "#a86a54", scale=0.03), -4, s)
    boulders([(-38, -19, 3.0, -0.4), (20, -24, 2.6, -0.4), (-13, -3.4, 1.0), (13.6, -3.6, 1.2)], stone, 9)
    smoke(-15, 16, 6, 9, 15, "#4a3040", 0.5, 2, 0.15)
    smoke(16, 18, 6, 10, 16, "#4a3040", 0.5, 4, 0.15)
    sun((-0.3, 0.8, -0.32), "#ffa860", 2.8, 0.05)
    sun((0.5, -0.75, -0.42), "#c0a0d0", 1.3, 0.15)
    sparks((0, 0, 6), (18, 6, 4), 180, "#ffa040", 5, (0.016, 0.05), 3)
    return {"exposure": 0.1, "glow": 0.9, "shadows": (0.006, 0.0, 0.016), "left": 0.42}


@picture("CoverRuinsOfLordaeron")
def lordaeron():
    shot(17, 54, 3.0, 0.2)
    fog("#7a9a8c", "#384a5c", near=50, range=95, top=16, most=0.88, shine="#f0ffd8", halo=0.5, tight=20)
    backdrop((0, "#5a7a78"), (1, "#1a2634"))
    ambient("#a0b8c0", "#5a6a50", 0.7)
    walls = masonry("#262c2e", "#5a6468", "#a4aeac", (2.1, 1.0), scale=0.22, dirt=("#2a3424", 1.6))
    marble = matter("#30383a", "#6e7a7a", "#c0c8c0", scale=0.4, bump=0.7, dirt=("#2a3424", 1.6))
    floor = matter("#181c1c", "#40484a", "#7a8480", scale=0.35, bump=0.7, pattern="bricks", size=(2.4, 2.4), gap=0.05, top=("#4a5c34", 0.12))
    gilt, blue = gold(0.4), cloth("#101a3c", "#30488c", "#c0a050")
    moss, stem = foliage("#1c2c14", "#4c6c30", "#94ac54"), matter("#1c2414", "#40522a", "#6c8040", scale=1.5)
    hall(walls, floor, 17, 13, 9, 0.9, lit("#c0e8d8", 1.8), 5, marble, "gothic", skip=(0,), ceiling=True)
    # The throne on its steps, broken by the fall of the dome.
    for k in range(5):
        r = 7.6 - k * 1.05
        turned([(r, 0.4 * k - 0.1), (r, 0.4 * k + 0.36), (r - 0.12, 0.4 * k + 0.4), (0.01, 0.4 * k + 0.4)], marble, 64, 0, 7)
    with group(0, 7.6, 1.98):
        block(0, 0, 0, (3.0, 2.4, 1.5), marble, 0.08, 3)
        block(0, 1.0, 1.4, (2.9, 0.55, 4.4), marble, 0.1, 4, taper=0.9)
        for s in (-1, 1):
            block(s * 1.35, -0.1, 1.4, (0.5, 2.3, 1.1), marble, 0.08, 6 + s)
            sphere(s * 1.35, -1.15, 2.72, 0.32, gilt, 3)
            block(s * 1.32, 0.95, 5.2, (0.5, 0.7, 1.1), marble, 0.08, 9)
            horn(s * 1.32, 0.95, 6.2, 1.5, 0.26, gilt, 0, 0, 0)
        plate([(-1.4, 5.6), (-1.0, 6.7), (-0.5, 6.2), (0, 7.6), (0.5, 6.2), (1.0, 6.7), (1.4, 5.6)], (), 0.4, gilt, 0.05, y=0.95)
        plate(arch(1.7, 3.2, "gothic", 1.7), (), 0.12, matter("#1c0c2c", "#4c2470", "#8a50b8", scale=2.0, bump=0.3), 0.03, y=0.68)
        block(0, -0.2, 1.45, (2.1, 1.9, 0.3), matter("#1c0c2c", "#4c2470", "#8a50b8", scale=2.0, bump=0.3), 0.05, 9)
        # The crown that was left there.
        ring = np.linspace(0, TAU, 40)
        for z, r in ((1.86, 0.42), (2.02, 0.42)):
            tube(np.stack([r * np.cos(ring), -0.35 + r * np.sin(ring), np.full(40, z)], -1), 0.045, gilt, 6, caps=False)
        for k in range(8):
            a = TAU * k / 8
            horn(0.42 * math.cos(a), -0.35 + 0.42 * math.sin(a), 1.9, 0.5, 0.06, gilt, 0.1 * math.cos(a), 0, 0)
    for x, z, s in ((-4.7, 13.6, 1), (4.7, 13.6, 2), (-13.4, 12.6, 3), (13.6, 12.6, 4), (-31.4, 12.6, 5)):
        drape(x, 11.4, z, 2.5, 7.2, blue, 0.03, s, 0.3)
    for x, y, h, b, s, l in ((-6.6, 1.4, 6.8, True, 1, 0.05), (7.0, 1.0, 4.4, True, 2, -0.06), (-14.4, 3, 7.4, True, 3, 0.0), (15, 3.4, 8.4, True, 4, 0.02)):
        column(x, y, 0.8, h, marble, -0.1, b, 14, s, lean=l)
    with group(9.6, -1.8, 0.85, 0.35, lean=math.pi / 2 - 0.03):
        turned([(0.72, -2.6), (0.75, 0), (0.7, 2.8)], marble, 30, wobble=0.05)
    heap([(-3.4, -2.0), (3.0, -2.6), (-8.6, -1.4), (6.4, -3), (-11.4, -2.2), (12.6, -1.4), (-18, -1), (-25, -2), (-34, -1), (18, 0)], walls, 1.2, 4)
    scree(120, (-40, 22), (-6, 8), (0.08, 0.5), walls, 2, None, 0)
    vines([(x, 11.2, z, l) for x, z, l in ((-7.4, 13, 6), (-2.6, 14.6, 4), (3.2, 14.4, 5), (8.6, 13, 6), (-17, 13, 7), (-24, 13, 6), (-35, 13, 6), (17, 13, 6))], stem, moss, 3, 0.045)
    grass(1700, (-40, 22), (-6, 9), 0.55, moss, None, 5, ((0, 7, 6.5),), 0.5, 0.035)
    panel((-5, 0, 27), (0, 6.5, 3), "#f0ffe0", 13000, 4)
    ray(-2.4, 6, 17.6, 9, 17.6, "#f0ffe0", 0.34, 0.1, 2)
    ray(1.2, 8, 17.6, 5, 17.6, "#f8fff0", 0.26, 0.03, 5)
    for x, s in ((-20, 3), (-31, 7), (15, 9)):
        ray(x, 9, 17, 6, 17, "#d8f0e0", 0.2, 0.24, s)
    candle(-5.2, 0.6, 0, 0.9, matter("#c8c0a0", "#efe8d0"), 1, 60)
    candle(5.4, 0.2, 0, 0.7, matter("#c8c0a0", "#efe8d0"), 2, 60)
    sparks((-1, 4, 6), (6, 3, 4), 200, "#f4ffe0", 2.4, (0.014, 0.04), 3)
    return {"exposure": 0.2, "glow": 0.85, "shadows": (0.0, 0.004, 0.012), "left": 0.42}


# ---- the Scarlet Monastery -------------------------------------------------

def scarlet(tall=16, light="#ffe2b0", skip=(0,), window="gothic", power=1.8, ceiling=True):
    """The hall of the order: pale stone, red cloth and gold."""
    shot(tall, tall * 3.2, tall * 0.18, 0.2)
    fog("#a8604a", "#4c2c44", near=tall * 3.1, range=tall * 6, top=tall, most=0.87, shine="#ffe0a8", halo=0.45, tight=20)
    backdrop((0, "#6a3a34"), (1, "#241526"))
    ambient("#a898b0", "#a06048", 0.7)
    walls = masonry("#34282a", "#74605c", "#c0a898", (1.9, 0.9), scale=0.25)
    pale = matter("#443638", "#8c7870", "#dcccb8", scale=0.4, bump=0.6)
    floor = matter("#20100f", "#5a2c26", "#96584a", scale=0.35, bump=0.45, pattern="bricks", size=(2.2, 2.2), gap=0.04, rough=0.42)
    hall(walls, floor, tall, tall * 0.75, tall * 0.56, tall * 0.052, lit(light, power, "#ffb060"), 5, pale, window, ceiling, skip=skip)
    return walls, pale, gold(), cloth("#5a0808", "#c01c1a", "#f0c050"), timber("#241009", "#6a3a22", "#a86c42"), metal()


def scarlet_shield(x, y, z, size, red, gilt, steel, turn=0.0):
    """A shield with the flame of the order."""
    with group(x, y, z, turn, size):
        shape = [(-0.8, 0.95), (0, 1.12), (0.8, 0.95), (0.82, 0.1), (0.55, -0.62), (0, -1.15), (-0.55, -0.62), (-0.82, 0.1)]
        plate(shape, (), 0.16, gilt, 0.05)
        plate([(a * 0.85, b * 0.86) for a, b in shape], (), 0.22, red, 0.04, y=-0.04)
        flame = [(0, 0.78), (0.2, 0.42), (0.14, 0.2), (0.42, 0.34), (0.46, -0.12), (0.26, -0.5), (0, -0.62), (-0.26, -0.5), (-0.46, -0.12), (-0.42, 0.34), (-0.14, 0.2), (-0.2, 0.42)]
        plate(flame, (), 0.3, gilt, 0.03, y=-0.06)


def sword(x, y, z, long, steel, gilt, grip, turn=0.0, lean=0.0, tip=0.0, jewel=None):
    """A long sword, its point down."""
    with group(x, y, z, turn, long, lean, tip):
        plate([(-0.045, 0.98), (-0.05, 0.12), (0, 0.0), (0.05, 0.12), (0.045, 0.98)], (), 0.022, steel, 0.01)
        block(0, 0, 0.98, (0.36, 0.05, 0.045), gilt, bevel=0.012)
        tube([(0, 0, 1.0), (0, 0, 1.2)], 0.024, grip, 8)
        sphere(0, 0, 1.23, 0.042, jewel or gilt, 2)


@picture("CoverScarletArmory")
def scarlet_armory():
    walls, pale, gilt, red, wood, iron = scarlet(14, skip=(0,))
    steel, lacquer = metal("#4a5058", "#a0a8b0", "#f0f6fa", rough=0.22, scale=0.8), matter("#4a0806", "#a81814", "#dc3a28", scale=1.0, rough=0.4, bump=0.2, coat=0.4)
    # The great trophy of arms.
    plate(arch(8.4, 11.6, "gothic"), (), 0.6, pale, 0.08, 0, 10.0)
    plate(arch(7.4, 10.8, "gothic"), (), 0.5, matter("#3a0a0a", "#7a1814", "#a83428", scale=0.8, bump=0.3), 0.06, 0, 9.6)
    for a in (-0.92, -0.46, 0.46, 0.92):
        with group(0, 8.9, 5.4, lean=a):
            sword(0, 0, -4.6, 5.0, steel, gilt, wood)
    for s in (-1, 1):
        with group(0, 8.7, 5.4, lean=s * 1.4):
            tube([(0, 0, -4.4), (0, 0, 4.4)], 0.09, wood, 8)
            plate([(0, 3.4), (1.15, 4.4), (1.3, 3.2), (1.05, 2.2), (0, 2.9)], (), 0.12, steel, 0.03)
            horn(0, 0, 4.3, 0.9, 0.13, steel, 0, 0, 0)
    scarlet_shield(0, 8.0, 5.5, 2.35, lacquer, gilt, steel)
    # Racks and suits of armor.
    for x, y, a in ((-5.8, 5, 0.12), (6.0, 5, -0.12), (-14, 6, 0.1), (14.4, 6, -0.1), (-22, 6, 0.1), (-30, 6, 0.1)):
        with group(x, y, 0, a, 1.12):
            block(0, 0, 0, (1.9, 1.7, 0.7), pale, 0.08, 3)
            sculpt([("ball", (0, 0, 3.5), (0.74, 0.52, 0.8)), ("bone", (0, 0, 2.9), (0, 0, 2.4), 0.56, 0.62), ("bone", (-0.3, 0, 2.4), (-0.34, 0, 0.9), 0.3, 0.22), ("bone", (0.3, 0, 2.4), (0.34, 0, 0.9), 0.3, 0.22), ("bone", (-0.92, 0, 3.8), (-1.0, -0.25, 2.5), 0.22, 0.16), ("bone", (0.92, 0, 3.8), (0.8, -0.75, 2.7), 0.22, 0.16), ("ball", (0, 0, 4.72), (0.36, 0.4, 0.46))], steel, 0.045, 0.06)
            for s in (-1, 1):
                sphere(s * 0.88, 0, 4.05, 0.42, lacquer, 3)
                sphere(s * 0.88, -0.02, 4.1, 0.2, gilt, 2)
            block(0, -0.4, 4.66, (0.44, 0.1, 0.07), matter("#040303"), bevel=0.01)
            plate([(-0.5, 3.7), (0.5, 3.7), (0.56, 1.3), (0, 1.0), (-0.56, 1.3)], (), 0.06, lacquer, 0.02, y=-0.56)
            horn(0, 0.06, 5.1, 1.0, 0.13, lacquer, 0.4, 0, 0.3)
            tube([(0.78, -0.85, 0.7), (0.78, -0.85, 6.0)], 0.05, wood, 7)
            horn(0.78, -0.85, 5.9, 0.9, 0.13, steel, 0, 0, 0)
    for x, y in ((-3.0, 1.0), (3.1, 1.0), (-10, 2), (10.2, 2), (-18, 2), (-27, 2)):
        bowl(x, y, 0, iron, int(x) + 40, 760, 0.95)
    for x, y, s in ((-7.8, -0.8, 1.1), (-8.9, -0.2, 0.9), (8.0, -1.0, 1.1), (-15.4, 0, 1.2)):
        crate(x, y, 0, s, wood, x, iron)
    for x in (-11.7, 11.7, -19.6, -27.4):
        drape(x, 9.6, 11.4, 2.0, 6.0, red, 0.02, int(x), 0.25)
        scarlet_shield(x, 9.2, 8.4, 0.85, lacquer, gilt, steel)
    panel((-7, -11, 15), (0, 6, 4), "#fff0d8", 5600, 5)
    ray(-9, 7, 13, 5, 13, "#ffe0a8", 0.2, 0.3, 2)
    ray(6, 7, 13, 5, 13, "#ffe0a8", 0.16, 0.3, 4)
    return {"exposure": 0.12, "glow": 0.8, "shadows": (0.006, 0.0, 0.01), "left": 0.42}


@picture("CoverScarletCathedral")
def scarlet_cathedral():
    walls, pale, gilt, red, wood, iron = scarlet(18, skip=(0,))
    # The rose window over the altar.
    glass = [lit(c, 4.6) for c in ("#ff5a3a", "#ffc850", "#4a90ff", "#ff8a40", "#c050ff", "#60d8a0")]
    petals = 12
    with group(0, 12.4, 11.6):
        ring = [(4.9 * math.cos(a), 4.9 * math.sin(a)) for a in np.linspace(0, TAU, 64, endpoint=False)]
        inner = [(4.35 * math.cos(a), 4.35 * math.sin(a)) for a in np.linspace(0, TAU, 64, endpoint=False)]
        plate(ring, [inner], 0.9, pale, 0.08)
        for r0, r1, shift in ((1.0, 2.55, 0), (2.7, 4.3, 0.5)):
            for k in range(petals):
                a0, a1 = TAU * (k + shift + 0.07) / petals, TAU * (k + shift + 0.93) / petals
                edge = [(r1 * math.cos(a), r1 * math.sin(a)) for a in np.linspace(a0, a1, 7)] + [(r0 * math.cos(a), r0 * math.sin(a)) for a in np.linspace(a1, a0, 7)]
                plate(edge, (), 0.08, glass[(k * (2 if shift else 1) + int(shift * 6)) % 6], 0.01, y=0.1)
        plate([(0.92 * math.cos(a), 0.92 * math.sin(a)) for a in np.linspace(0, TAU, 32, endpoint=False)], (), 0.08, lit("#fff0b0", 6), 0.01, y=0.1)
        for r in (0.98, 2.62):
            t = np.linspace(0, TAU, 60)
            tube(np.stack([r * np.cos(t), 0 * t, r * np.sin(t)], -1), 0.11, pale, 7, caps=False)
        for k in range(petals):
            a, b = TAU * k / petals, TAU * (k + 0.5) / petals
            tube([(math.cos(a), 0, math.sin(a)), (2.6 * math.cos(a), 0, 2.6 * math.sin(a))], 0.09, pale, 6)
            tube([(2.65 * math.cos(b), 0, 2.65 * math.sin(b)), (4.4 * math.cos(b), 0, 4.4 * math.sin(b))], 0.09, pale, 6)
    halo(0, 11.4, 11.6, 17, "#ffd8a0", 0.3)
    for s in (-1, 1):
        plate(arch(1.7, 5.6, "gothic", 1.8), (), 0.1, glass[2 if s < 0 else 0], 0.01, s * 3.0, 12.3)
        plate(arch(2.3, 6.2, "gothic", 1.5), [arch(1.7, 5.6, "gothic", 1.8)], 0.5, pale, 0.04, s * 3.0, 12.1)
    # The altar, its steps, its candles.
    for k in range(4):
        block(0, 7.4 + k * 0.5, 0.34 * k - 0.05, (12 - 1.5 * k, 8 - k, 0.36), pale, 0.06, k, cuts=8)
    with group(0, 7.6, 1.32):
        block(0, 0, 0, (4.4, 1.7, 1.6), pale, 0.05, 3)
        block(0, 0, 1.6, (4.9, 2.1, 0.3), gilt, bevel=0.05)
        plate([(-1.5, 1.72), (1.5, 1.72), (1.5, 0.35), (0, -0.05), (-1.5, 0.35)], (), 0.08, matter("#5a0808", "#c01c1a", "#e84838", scale=1.0, bump=0.2), 0.02, y=-1.08)
        scarlet_shield(0, 0.9, 4.0, 1.7, matter("#4a0806", "#a81814", "#dc3a28", scale=1.0, rough=0.4, bump=0.2), gilt, iron)
        for k, x in enumerate((-2.0, -1.6, -1.2, 1.2, 1.6, 2.0)):
            candle(x, 0, 1.9, 0.75 + 0.25 * (k % 2), matter("#c8b890", "#f4ead0"), k, 60)
    skin(lambda u, v: ((u - 0.5) * 3.2, -13 + 16.6 * v, 0 * u + 0.03), 2, 2, matter("#4a0808", "#9c1816", "#c83024", scale=1.0, bump=0.2))
    for x, y in ((-4.6, 3.6), (4.6, 3.6)):
        with group(x, y, 0):
            turned([(0.9, 0), (0.7, 0.2), (0.14, 0.5), (0.12, 4.4), (0.3, 4.6)], gilt, 24)
            for k in range(5):
                a = (k - 2) * 0.42
                tube(curve([(0, 0, 3.6), (a * 1.6, 0, 3.9), (a * 2.0, 0, 4.7)], 6), 0.06, gilt, 6)
                candle(a * 2.0, 0, 4.7, 0.6, matter("#c8b890", "#f4ead0"), k, 45)
    for k in range(4):
        for s in (-1, 1):
            block(s * (8.4 + 0.0), 0.4 - k * 2.2, 0.0, (6.0, 0.28, 1.9), wood, 0.03, k)
            block(s * 8.4, 0.0 - k * 2.2, 0.75, (6.0, 0.9, 0.16), wood, 0.03, k)
    for x in (-15.1, 15.1, -25.2, -35.3):
        drape(x, 12.6, 14.4, 2.6, 8.4, red, 0.02, int(x), 0.25)
    panel((-7, -10, 22), (0, 6, 5), "#fff0d8", 8000, 6)
    for x, w, s in ((-1, 9, 2), (-20, 8, 4), (11, 7, 7), (-31, 8, 8)):
        ray(x, 9, 18.4, w, 18, "#ffd8a0", 0.22, 0.2, s)
    sparks((0, 4, 7), (12, 4, 4), 120, "#ffe0a0", 2.6, (0.014, 0.04), 3)
    return {"exposure": 0.12, "glow": 0.9, "shadows": (0.006, 0.0, 0.012), "left": 0.42}


@picture("CoverScarletGraveyard")
def scarlet_graveyard():
    shot(15, 47, 2.8, 0.2)
    fog("#6a8aa8", "#33426c", near=46, range=95, top=14, most=0.92, shine="#f0f4ff", halo=0.5, tight=22)
    backdrop((0, "#8ab0c8"), (0.35, "#4c70a0"), (1, "#121a40"), clouds=("#a8c8dc", "#22305c", 0.6, 2.5), glow=((0.62, 0.6), "#d8ecff", 0.5, 0.75), disc=((0.6, 0.66), "#fbf6e0", 0.36, 1.1), stars=0.9, seed=5.0)
    ambient("#7a98c0", "#4c5c70", 0.55)
    stone = matter("#262c34", "#5c6874", "#a8b4b8", scale=0.7, bump=0.8, top=("#5c7448", 0.35), dirt=("#28321e", 0.5))
    walls = masonry("#262a34", "#565e6c", "#9aa4ae", (1.5, 0.7), scale=0.3, dirt=("#28321e", 1.2))
    lawn, tiles, iron = matter("#161f18", "#33452c", "#5e7444", scale=0.4, bump=0.8), matter("#241014", "#5c2024", "#a04038", scale=0.6, pattern="bricks", size=(0.7, 0.4), gap=0.03), metal("#0c0d10", "#24272c", "#565c64")
    bark, glow, dry = timber("#0f0c0c", "#2c2624", "#5a5048"), lit("#ffc060", 8, "#ff8a20"), foliage("#2a3420", "#5c6c3a", "#a0a860")
    height = rolling(0.3, 2.2, 9, 12, 6, 0.3)
    land(height, lawn, (-80, 50), (-44, 120))
    spot_z = lambda x, y: float(height(np.array([float(x)]), np.array([float(y)]))[0])
    # The chapel on its rise.
    with group(0.6, 9, 0.5):
        block(0, 0, -1, (7.6, 9, 6.4), walls, 0.05, 2, cuts=10)
        plate([(-4.2, 5.2), (0, 10.0), (4.2, 5.2)], (), 9.2, walls, 0.04)
        for s in (-1, 1):
            sheet = block(0, 0, 0, (0.24, 10, 6.5), tiles, bevel=0.03)
            sheet.matrix_world = sheet.matrix_world.Translation((s * 4.35, 0, 5.05)) @ sheet.matrix_world.Rotation(-s * 0.72, 4, "Y")
            window(s * 2.4, -4.56, 1.4, 0.9, 2.6, glow, stone)
            block(s * 3.9, -4.4, -1, (0.9, 1.0, 6.4), stone, 0.08, 4)
            horn(s * 3.9, -4.4, 5.3, 1.5, 0.3, stone, 0, 0, 0)
        window(0, -4.6, 5.6, 1.7, 2.3, glow, stone, "round")
        plate(arch(2.3, 3.4, "gothic"), (), 0.12, bark, 0.02, y=-4.62)
        plate(arch(3.2, 4.0, "gothic"), [arch(2.3, 3.4, "gothic")], 0.6, stone, 0.05, y=-4.7)
        block(0, 0.4, 9.2, (1.9, 1.9, 2.8), walls, 0.05, 5)
        turned([(1.55, 12.0), (1.4, 12.2), (0.02, 15.4)], tiles, 4, 0, 0.4)
        lantern(0, -5.6, 4.0, iron, glow, 320, 0.34)
    for x, y in ((-1.6, 3.2), (2.8, 3.0)):
        lantern(x, y, 1.6, iron, glow, 260, 0.3)
        beam((x, y + 0.1, -0.4), (x, y + 0.1, 1.7), 0.07, iron)
    pick = np.random.default_rng(4)
    for k, (x, y, t, w, kind) in enumerate(((-3.0, -1.6, 2.1, 1.2, "round"), (3.4, -1.9, 2.4, 1.3, "cross"), (-6.0, -0.4, 2.7, 1.4, "cross"), (6.4, -0.2, 2.0, 1.2, "gothic"), (-0.4, -3.2, 1.5, 1.0, "gothic"), (-9.0, 0.6, 2.0, 1.2, "round"), (9.4, 0.9, 2.5, 1.3, "cross"), (-12.0, -0.8, 2.3, 1.3, "gothic"), (12.2, -1.0, 1.9, 1.2, "round"), (-15.5, 1.5, 2.7, 1.4, "cross"), (-19, 0, 2.1, 1.3, "round"), (-23, 1.6, 2.4, 1.3, "gothic"), (-27, -0.4, 2.7, 1.4, "cross"), (-32, 1.4, 2.2, 1.3, "round"), (16, 1.2, 2.4, 1.3, "gothic"), (20, 0, 2.6, 1.4, "cross"), (-38, 0.4, 2.4, 1.3, "gothic"), (-5.0, 3.4, 1.7, 1.0, "round"), (8.2, 4.6, 1.8, 1.0, "gothic"), (-11, 5, 1.8, 1.0, "cross"))):
        grave(x, y, stone, t, w, kind, pick.normal(0, 0.18), pick.normal(0, 0.09), spot_z(x, y) - 0.1)
        rock(x, y - 1.6, spot_z(x, y - 1.6) - 0.05, (0.75, 1.3, 0.24), lawn, k, 3, 5, 0.1, 0)
    # The railing, dead trees and crows.
    for x0, x1, y in ((-44, -7.4, 5.8), (8.6, 30, 5.8)):
        for x in np.arange(x0, x1, 0.62):
            horn(x, y, spot_z(x, y) - 0.2, 2.5, 0.055, iron, 0, 0, 0)
        for h in (0.6, 1.9):
            tube([(x, y, spot_z(x, y) + h) for x in np.linspace(x0, x1, 30)], 0.05, iron, 6)
        for x in np.arange(x0, x1 + 0.1, 6.1):
            block(x, y, spot_z(x, y) - 0.3, (0.75, 0.75, 3.1), walls, 0.06, int(x) + 50)
            horn(x, y, spot_z(x, y) + 2.7, 0.9, 0.3, stone, 0, 0, 0)
    for x, y, h, s in ((-7.8, 5, 11, 3), (9.6, 7, 12, 8), (-17, 9, 12, 5), (-30, 8, 12, 9), (19, 9, 11, 6), (-46, 9, 13, 2)):
        tree(x, y, h, bark, None, spot_z(x, y) - 0.2, s, 0.045, 0.5, levels=5, spread=0.9)
    grass(9000, (-52, 32), (-16, 10), 0.6, dry, height, 5, ((0.6, 5, 4.2),), 0.6, 0.032)
    forest(scatter(60, (-130, 90), (32, 90), 5, (), (0.7, 1.3)), 9, bark, foliage("#101c30", "#22344e", "#486480"), 3, None, 3, height)
    boulders([(-33, -18, 2.6, -0.4), (18, -21, 2.2, -0.4)], stone, 9)
    sun((0.12, -0.72, -0.5), "#c8dcff", 1.5, 0.05)
    sun((0.12, 0.8, -0.42), "#dcecff", 2.2, 0.05)
    mist(1.6, 0.8, 2.6, "#a8c4d8", 0.55, 2)
    mist(4.8, 1.2, 3.6, "#a8c4d8", 0.5, 4)
    mist(22, 2, 8, "#90b0cc", 0.55, 6)
    return {"exposure": 0.25, "glow": 0.85, "shadows": (0.0, 0.0, 0.014), "left": 0.42}


@picture("CoverScarletLibrary")
def scarlet_library():
    walls, pale, gilt, red, wood, iron = scarlet(14, skip=(-1, 0, 1), power=1.6)
    covers = [matter(*c, scale=2.0, rough=0.6, bump=0.2, vary=0.0) for c in (("#4a0c0a", "#9c2018"), ("#14284c", "#34588c"), ("#1c3c20", "#4a7c40"), ("#5a3a10", "#b08030"), ("#3a1840", "#74407c"), ("#5a4a34", "#a89070"))]
    paper, ink = matter("#b8a680", "#e8dcbc", "#fffaea", scale=0.8, bump=0.15, vary=0.0), matter("#3c2a1c", "#5a4030")
    for x in (-15.7, -7.8, 0, 7.8, 15.7, -23.5, -31.4):
        if x in (-7.8, 0, 7.8):
            books(x, 9.4, 0, 6.6, 10.6, 7, wood, covers, int(x) + 60, 0, 1.2)
            plate(arch(6.9, 2.4, "round", 10.6), (), 0.9, wood, 0.05, x, 9.4)
        else:
            books(x, 8.6, 0, 3.0, 5.4, 4, wood, covers, int(x) + 60, 0, 1.1)
    # The great open book on its stand.
    with group(0, 1.4, 0):
        turned([(1.7, 0), (1.55, 0.3), (0.5, 0.7), (0.34, 1.6), (0.46, 2.3), (1.0, 2.9)], gilt, 36)
        block(0, 0, 2.75, (5.4, 2.6, 0.24), wood, bevel=0.05)
        for s in (-1, 1):
            def leaf(u, v, s=s, lift=0.0):
                return s * u * 3.0, -1.55 + 3.1 * v, 3.2 + 0.62 * np.sin(np.clip(u * 1.25, 0, 1) * math.pi) ** 0.8 * (1 - 0.35 * u) + 0.55 * v + lift
            for k in range(6):
                skin(lambda u, v, k=k: leaf(u, v, lift=0.05 * k - 0.24), 30, 6, paper)
            skin(lambda u, v: leaf(u * 1.06, v * 1.06 - 0.03, lift=-0.33), 20, 6, covers[0])
            for row in range(8):
                v = 0.88 - row * 0.1
                long = 0.8 if row % 4 != 3 else 0.5
                line = [leaf(np.float64(0.14 + long * t), np.float64(v), lift=0.03) for t in np.linspace(0, 1, 12)]
                tube([tuple(float(c) for c in p) for p in line], 0.035, ink, 4)
        for k in range(26):
            a, h = k * 2.4, 4.6 + k * 0.17
            block(math.cos(a) * (0.5 + 0.05 * k), 0.2 * math.sin(a), h, (0.13, 0.04, 0.17), lit("#ffd870", 6), turn=a, bevel=0.01)
        lamp(0, -0.6, 5.6, "#ffd080", 900, 0.8)
        halo(0, 0.4, 5.4, 8.5, "#ffd890", 0.4)
    # Tables, piles of books, a globe, candles.
    for x, y in ((-7.6, 1.6), (7.8, 1.6), (-17, 2), (-27, 2)):
        block(x, y, 1.7, (4.6, 2.2, 0.24), wood, bevel=0.04)
        for a in (-1.9, 1.9):
            block(x + a, y, 0, (0.4, 1.6, 1.7), wood, bevel=0.04)
        pick = dice(int(x) + 40)
        for k in range(7):
            block(x - 1.5 + pick.normal(0, 0.12) + (k // 4) * 1.6, y, 1.94 + 0.27 * (k % 4), (1.15, 0.85, 0.24), covers[k % 6], turn=pick.normal(0, 0.3), bevel=0.02)
        candle(x + 1.6, y - 0.2, 1.94, 0.55, paper, int(x), 120)
        candle(x + 1.95, y + 0.2, 1.94, 0.4, paper, int(x) + 1, 60)
    sphere(4.9, 1.0, 3.6, 0.85, matter("#16405c", "#3c7ca0", "#c8b070", scale=1.5, bump=0.2, coat=0.4), 4)
    t = np.linspace(0, TAU, 50)
    tube(np.stack([4.9 + 1.05 * np.cos(t), np.full(50, 1.0), 3.6 + 1.05 * np.sin(t)], -1), 0.05, gilt, 6, caps=False)
    turned([(0.7, 0), (0.5, 0.2), (0.1, 0.5), (0.1, 2.6)], gilt, 24, 4.9, 1.0)
    for k in range(6):
        block(-3.6 + 0.05 * k, 0.4, 0.3 * k, (1.3, 1.0, 0.28), covers[k], turn=0.3 * math.sin(k * 2), bevel=0.02)
    for x, y in ((-11.7, 6.4), (11.7, 6.4), (-3.9, 7.6), (3.9, 7.6), (-19.6, 6.4)):
        with group(x, y, 6.2):
            tube([(0, 0.8, 0), (0, 0, 0)], 0.06, gilt, 6)
            candle(0, 0, 0, 0.6, paper, int(x), 160)
    for x in (-11.7, 11.7, -19.6, -27.4):
        drape(x, 9.7, 12, 1.8, 5.0, red, 0.02, int(x), 0.25)
    panel((-7, -11, 15), (0, 5, 4), "#fff0d8", 5000, 5)
    sparks((0, 0, 6), (7, 3, 2.6), 90, "#ffe0a0", 4, (0.012, 0.034), 3)
    return {"exposure": 0.12, "glow": 0.85, "shadows": (0.006, 0.0, 0.01), "left": 0.42}


@picture("CoverScholomance")
def scholomance():
    shot(14, 45, 2.6, 0.2)
    fog("#4a7a60", "#2f3558", near=44, range=80, top=13, most=0.87, shine="#d0ffc0", halo=0.45, tight=20)
    backdrop((0, "#2f5444"), (1, "#121528"))
    ambient("#8a94c8", "#3f6a4c", 0.62)
    walls = masonry("#1c1c28", "#48485c", "#88889c", (1.8, 0.85), scale=0.25)
    pale = matter("#22222e", "#585868", "#a0a0b0", scale=0.4, bump=0.7)
    floor = matter("#0e1016", "#2c303c", "#5c6474", scale=0.35, bump=0.5, pattern="bricks", size=(2.0, 2.0), gap=0.04, rough=0.4)
    wood, bone, iron, dark = timber("#140c0a", "#3c261c", "#6c4a34"), matter("#7c745c", "#cfc5a4", "#faf4dc", scale=1.0), metal("#0e1014", "#30343c", "#6c7480"), matter("#050506")
    brew = lit("#c8ff60", 7.0, "#38d820")
    covers = [matter(*c, scale=2.0, rough=0.6, bump=0.2, vary=0.0) for c in (("#1c2c20", "#3c6444"), ("#2c1838", "#5c3474"), ("#381414", "#74302c"), ("#38341c", "#7c7040"))]
    hall(walls, floor, 14, 10.5, 8, 0.75, lit("#7ad8a0", 1.2), 5, pale, "gothic", skip=(0, 1, -1))
    for x in (-8, 8):
        books(x, 8.6, 0, 6.2, 8.2, 6, wood, covers, int(x) + 40, 0, 1.0)
    # The cauldron and what rises from it.
    turned([(3.9, 0), (3.7, 0.4), (3.3, 0.45), (0.01, 0.45)], pale, 48, 0, 2.6)
    for k in range(3):
        a = math.pi / 2 + TAU * k / 3
        tube(curve([(2.4 * math.cos(a), 2.6 + 2.0 * math.sin(a), 0.4), (2.2 * math.cos(a), 2.6 + 1.9 * math.sin(a), 1.2), (1.5 * math.cos(a), 2.6 + 1.5 * math.sin(a), 1.8)], 6), [0.16, 0.2, 0.28], iron, 9)
    turned(curve([(0.02, 1.25), (1.2, 1.35), (2.1, 2.0), (2.35, 3.0), (2.0, 3.9), (1.95, 4.2), (2.3, 4.35), (2.35, 4.5), (2.1, 4.6), (1.9, 4.45), (1.85, 4.2)], 7), iron, 56, 0, 2.6)
    turned([(1.9, 4.28), (0.01, 4.32)], brew, 40, 0, 2.6)
    for k in range(13):
        a, r = k * 2.4, 0.3 + 0.11 * k
        sphere(r * math.cos(a), 2.6 + r * math.sin(a), 4.32, 0.11 + 0.06 * (k % 4), brew, 2)
    for k in range(4):
        path = curve([(1.7 * math.cos(k + 3.6), 2.6 + 2.2 * math.sin(k + 3.6), 4.5), (2.1 * math.cos(k + 3.6), 2.6 + 2.4 * math.sin(k + 3.6), 4.2), (2.2 * math.cos(k + 3.6), 2.6 + 2.45 * math.sin(k + 3.6), 3.4 - 0.3 * (k % 3))], 6)
        tube(path, [0.16, 0.13, 0.09], brew, 7)
    lamp(0, 1.6, 6.0, "#9cff4a", 1500, 1.0)
    lamp(0, -1.6, 3.2, "#9cff4a", 240, 0.8)
    halo(0, 1.0, 5.2, 9.5, "#90ff50", 0.45)
    for x, y, z, w, h, s in ((0.3, 3.4, 4.6, 5.5, 7.5, 1), (-0.8, 4.2, 5.4, 7.5, 7, 4)):
        smoke(x, y, z, w, h, "#7ae060", 0.6, s, 0.05)
    # The skull in the steam, the bones and the desks of the students.
    skull(0, 5.6, 7.0, 3.3, matter("#4a8a4c", "#9ce48c", "#e8ffd0", scale=1.0), dark, 0, light=lit("#d8ff50", 9))
    for x, y, a in ((-6.4, 0.8, 0.12), (6.6, 0.8, -0.12), (-14, 2, 0.1), (15, 2, -0.1), (-24, 2, 0.05)):
        with group(x, y, 0, a):
            block(0, 0, 1.75, (4.2, 1.9, 0.22), wood, bevel=0.04)
            for b in (-1.8, 1.8):
                block(b, 0, 0, (0.3, 1.6, 1.75), wood, bevel=0.03)
            for k, (b, c) in enumerate(((-1.4, "#40ff80"), (-0.95, "#c060ff"), (-0.5, "#ffb040"))):
                turned([(0.17, 1.97), (0.2, 2.1), (0.2, 2.3), (0.07, 2.5), (0.07, 2.75), (0.1, 2.78)], gem(c, c, 2.6), 16, b, -0.2)
            for k in range(4):
                block(0.6, 0, 1.97 + 0.2 * k, (0.95, 0.7, 0.18), covers[k], turn=0.3 * math.sin(k * 3), bevel=0.02)
            candle(1.6, -0.2, 1.97, 0.5, matter("#b8b090", "#ece4cc"), int(x) + 30, 70)
    for x, y, s, a in ((-3.7, -0.6, 0.85, 0.3), (-4.6, 0.0, 0.7, -0.2), (3.9, -0.7, 0.85, -0.3), (4.6, 0.1, 0.65, 0.4), (-10, -0.6, 0.8, 0.2), (10.4, -0.8, 0.8, -0.2)):
        skull(x, y, 0, s, bone, dark, a, jaw=False)
    for x in (-12, 12, -20, -28):
        drape(x, 9.0, 11, 2.0, 6.0, cloth("#1c0c30", "#4a2480", "#90a8c0"), 0.02, int(x), 0.3)
    for x, y in ((-3.9, 6.6), (3.9, 6.6), (-12, 6), (12, 6), (-20, 6)):
        bowl(x, y, 0, iron, int(x) + 40, 760, 0.95, FEL, "#80ff50", 1.5)
    panel((-7, -10, 14), (0, 4, 4), "#d8dcff", 4600, 5)
    sparks((0, 2.4, 6), (1.8, 1.4, 2.2), 90, "#c8ff70", 6, (0.012, 0.04), 3)
    return {"exposure": 0.3, "glow": 0.95, "shadows": (0.0, 0.0, 0.014), "left": 0.42}


@picture("CoverShadowfangKeep")
def shadowfang():
    shot(42, 135, 7, 0.22)
    fog("#5a7a9c", "#26305c", near=130, range=270, top=38, most=0.92, shine="#e8f0ff", halo=0.5, tight=24)
    backdrop((0, "#86a4c0"), (0.35, "#46608c"), (0.75, "#1c2450"), (1, "#0c1030"), clouds=("#a4bcd4", "#1c2248", 0.66, 2.6), glow=((0.68, 0.62), "#d4e4f8", 0.5, 0.75), disc=((0.705, 0.66), "#fbf4dc", 0.42, 1.1), stars=0.8, seed=11.0)
    ambient("#6a80b0", "#384a68", 0.55)
    walls = masonry("#181a28", "#434860", "#868ea6", (2.4, 1.1), scale=0.14, dirt=("#1a2028", 3))
    roof = matter("#10142a", "#2a3358", "#5a6890", scale=0.5, bump=0.5, rough=0.5)
    stone, lawn = matter("#101220", "#2f3448", "#687088", scale=0.08, bump=1.0, detail=9, top=("#2e4438", 0.35)), matter("#10181c", "#24362f", "#4a6248", scale=0.12, bump=0.7)
    glow, iron, bark, needles = lit("#ffc860", 9, "#ff8a20"), metal(), timber("#0c0a0e", "#241e24", "#463c44"), foliage("#0a1424", "#1c3044", "#3c5c70")
    height = lambda x, y: 9.5 * np.exp(-((x - 2) ** 2 / 900 + (y - 26) ** 2 / 700)) + 5 * fbm(np.stack([x * 0.03, y * 0.03, 0 * x + 4], -1), 5) * np.clip((np.abs(x) - 10) / 40, 0.1, 1) + 6 * np.clip((y - 60) / 100, 0, 1)
    land(height, lawn, (-240, 150), (-130, 320))
    cliff((-30, 12), (34, 12), 9.5, stone, -3, 4, 6, 7, steps=(220, 60))
    with group(2, 22, 8.6):
        wall(-1, -8, 30, 8.6, walls, 2.4, [arch(5, 6.6, "gothic")], seed=1)
        bars(-3.2, 1.2, 0, 6.6, -8.4, iron, 0.7, 0.13)
        lamp(-1, -5, 3, "#ffa040", 7000, 1.4)
        for s in (-1, 1):
            torch(-1 + s * 4, -9.6, 4.4, iron, s + 5, 1500, 2.0)
        for x, y, r, h, high, s in ((-16.6, -7, 3.6, 14, 9, 1), (15, -7, 3.8, 15, 9.6, 2), (-10, 5, 4.2, 22, 12, 3), (10.6, 6, 4.0, 19, 11, 4), (0.6, 10, 5.4, 29, 15, 5), (-19, 8, 3.2, 17, 9, 6), (19.6, 9, 3.4, 24, 11, 7), (5.4, 3, 2.6, 25, 9, 8)):
            tower(x, y, r, h, walls, roof, "cone", high, glow, ((0, 0.6), (0.5, 0.8), (-0.45, 0.44), (0.1, 0.9)), seed=s)
        house(-4.6, -1, 11, 10, 11, walls, roof, bark, 0, 0, glow, 1.4, 3)
    # The way up, the wood and the bats.
    for k in range(16):
        t = k / 15
        block(-6 * math.sin(t * 2.6) + 1, 11 - 22 * t, 8.4 * (1 - t) - 0.6, (6.6, 2.0, 0.7), walls, 0.1, k, cuts=4)
    for x, y, h, s in ((-17, 0, 17, 3), (21, -2, 19, 8), (-34, 8, 20, 5), (37, 10, 21, 9), (-58, -6, 22, 2)):
        tree(x, y, h, bark, None, float(height(np.array([float(x)]), np.array([float(y)]))[0]) - 0.5, s, 0.05, 0.5, levels=5, spread=0.95)
    forest(scatter(170, (-190, 110), (14, 150), 5, ((2, 24, 32),), (0.7, 1.4)), 15, bark, needles, 3, None, 4, height)
    bat = [(0, 0.25), (0.35, 0.12), (0.8, 0.52), (1.5, 0.6), (2.2, 0.2), (1.7, 0.16), (1.5, -0.16), (1.1, 0.0), (0.8, -0.26), (0.4, -0.08), (0, -0.4)]
    dark = matter("#04040a", "#0c0c18", "#181828")
    for x, y, z, s, a in ((-15, -10, 26, 0.8, 0.2), (-20, -4, 30, 0.6, -0.2), (17, -8, 33, 0.7, 0.3), (11, 0, 38, 0.6, -0.1), (-28, 0, 24, 0.7, 0.1), (26, 4, 36, 0.6, 0.2), (-9, 4, 38, 0.5, 0.0)):
        with group(x, y, z, 0, s, lean=a):
            plate([*bat, *[(-p, q) for p, q in reversed(bat[1:-1])]], (), 0.08, dark, 0.01)
    for x, y, r, h, s in ((-170, 300, 90, 66, 3), (150, 320, 100, 80, 5), (-60, 340, 80, 50, 8)):
        mount(x, y, r, h, matter("#1c2444", "#36426c", "#6474a0", scale=0.03), -6, s)
    boulders([(-60, -62, 9, -2), (46, -60, 8, -2)], stone, 7)
    sun((-0.28, 0.8, -0.4), "#dce8ff", 2.4, 0.04)
    sun((0.5, -0.75, -0.42), "#a8b8e0", 1.0, 0.1)
    mist(4, 2.4, 9, "#8aa4c8", 0.5, 2)
    mist(70, 6, 22, "#7a94bc", 0.55, 5)
    return {"exposure": 0.45, "glow": 0.9, "shadows": (0.0, 0.0, 0.018), "left": 0.42}


@picture("CoverShapersTerrace")
def shapers():
    shot(22, 70, 4, 0.2)
    fog("#8ad0b8", "#3a6a90", near=66, range=140, top=20, most=0.9, shine="#fff8c8", halo=0.5, tight=20)
    backdrop((0, "#c8ecc0"), (0.35, "#7ac0b8"), (1, "#245a88"), clouds=("#eafad8", "#3c7c98", 0.55, 2.4), glow=((0.66, 0.5), "#f8ffd0", 0.55, 0.9), seed=7.0)
    ambient("#8ac0c8", "#5a8048", 0.65)
    walls = masonry("#3a4442", "#7c8a80", "#ccd4bc", (2.4, 1.1), scale=0.2, top=("#4a8a34", 0.42), dirt=("#2c4a2c", 1.8))
    carved = matter("#404a48", "#86948a", "#d8dcc4", scale=0.35, bump=0.7, top=("#4a8a34", 0.4), dirt=("#2c4a2c", 1.8))
    gilt, rune = gold(), lit("#90f8ff", 8.0, "#20a0ff")
    lawn, bark = matter("#142c10", "#336224", "#6c9a3c", scale=0.25, bump=0.8), matter("#1a140c", "#4c3c26", "#86704a", scale=0.6, stretch=(1, 1, 0.3), bump=1.0, top=("#4a8a34", 0.35))
    leaves, fronds, moss = foliage("#103414", "#2c7c28", "#8cd048"), foliage("#143c14", "#3c8c2c", "#a0dc58"), foliage("#24481c", "#5c8c30", "#a8c85c")
    height = rolling(0.4, 3.0, 11, 17, 5, 0.4)
    land(height, lawn, (-118, 74), (-66, 170))
    # The ring of the shapers, on its terrace.
    for k in range(4):
        block(0, 9, 0.7 * k - 0.6, (23 - 3 * k, 17 - 2 * k, 0.74), walls, 0.1, k, cuts=12)
    stairs(0, -2.4, -0.8, 6.4, 0.42, 0.9, 7, walls)
    circle = lambda r, n=72, cut=0.0: [(r * math.cos(a), r * math.sin(a)) for a in np.linspace(0, TAU, n, endpoint=False)]
    with group(0, 8.5, 10.6):
        plate(circle(7.8), [circle(5.6)], 1.8, carved, 0.12)
        plate(circle(7.2), [circle(6.9)], 2.0, gilt, 0.03)
        plate(circle(6.1), [circle(5.75)], 2.0, gilt, 0.03)
        for k in range(16):
            a = TAU * (k + 0.5) / 16
            plate([(6.5 * math.cos(a) + b * 0.5, 6.5 * math.sin(a) + c * 0.5) for b, c in ((-0.45, -0.3), (0, 0.55), (0.45, -0.3))], (), 0.08, rune, 0.01, y=-0.95)
        n = Nodes()
        place = n.add("Mapping", {"Vector": n.add("NewGeometry", out="Position"), "Scale": (0.35, 0.35, 0.35)})
        swirl = n.noise(place, 1.4, 6.0, 0.6, 1.6)
        n.finish(n.add("MixShader", {0: n.span(swirl, 0.3, 0.7, 0.35, 0.95), 1: n.add("BsdfTransparent"), 2: n.shine(n.ramp(n.span(swirl, 0.3, 0.72), (0.0, "#0a4a90"), (0.5, "#28a8f0"), (1.0, "#e8ffff")), 2.0)}), 0.6)
        plate(circle(5.65), (), 0.05, n.material, 0)
        for k in range(8):
            a = TAU * k / 8
            block(7.9 * math.cos(a), 0, 7.9 * math.sin(a) - 0.6, (1.3, 2.3, 1.3), carved, 0.08, k)
    lamp(0, 4, 10.6, "#6adcff", 9000, 3)
    halo(0, 6.5, 10.6, 24, "#90e8ff", 0.32)
    for s in (-1, 1):
        for x, y, h in ((9.6, 3.4, 12), (15.4, 10, 15)):
            with group(s * x, y, 0.6):
                block(0, 0, -0.5, (3.0, 3.0, 1.6), carved, 0.1, 3)
                block(0, 0, 1.0, (1.9, 1.9, h - 3), carved, 0.08, 4, taper=0.72, cuts=10)
                turned([(0.98, h - 2.0), (0.01, h - 0.2)], gilt, 4)
                for k in range(4):
                    block(0, -0.92 + 0.045 * k, 2.4 + k * (h - 5) / 4, (0.55, 0.1, 0.9), rune, bevel=0.02)
        lamp(s * 9.6, 0.6, 5, "#70e0ff", 900, 1)
    # Ruins among giant trees and palms.
    for x, y, h, b, k in ((-22, 7, 8, True, 1), (24, 8, 9.6, False, 2), (-32, 9, 10, False, 3), (-45, 8, 6, True, 4)):
        column(x, y, 1.0, h, carved, -0.4, b, 0, k)
    pyramid(-40, 44, 36, 5, 21, walls, -2, 7, 0.4, seed=5)
    pyramid(52, 60, 40, 5, 25, walls, -2, 7, 0.4, seed=8)
    for x, y, h, k in ((-15, 19, 21, 1), (17, 20, 20, 2), (-27, 17, 23, 3), (30, 18, 22, 4), (-56, 20, 24, 5), (-76, 26, 26, 6), (44, 24, 24, 7)):
        tree(x, y, h, bark, leaves, -0.4, k, 0.06, 0.4, 0.5, 8000, 0.62, spread=0.85, roots=8)
        vines([(x + j * 1.8 - 5, y - 2 - j % 3, h * 0.74, h * 0.4) for j in range(6)], moss, moss, k, 0.06)
    for x, y, h, k in ((-12.6, 1, 8.4, 1), (13.4, 0.4, 7.8, 2), (-19, 4, 10, 3), (20.6, 4, 9, 4), (-29, 3, 9.6, 5), (-39, 3, 11, 6)):
        palm(x, y, h, bark, fronds, float(height(np.array([float(x)]), np.array([float(y)]))[0]) - 0.2, k, 0.14 * (-1) ** k)
    vines([(x, 7.4, 10.6 + z, l) for x, z, l in ((-6.6, 2.0, 5), (-5.0, 5.4, 4), (-2.6, 7.2, 3), (4.0, 6.4, 5), (6.4, 3.0, 6))], moss, moss, 9, 0.06)
    bush([(x, y, float(height(np.array([x]), np.array([y]))[0]) + 0.4) for x, y in scatter_xy(44, (-74, 42), (-8, 16), 8, ((0, 5, 11),))], leaves, 1.7, 260, 0.5, 2)
    grass(9000, (-76, 42), (-26, 14), 1.0, moss, height, 5, ((0, 4, 9),), 0.55, 0.055)
    sun((0.5, -0.6, -0.6), "#fff6cc", 3.4, 0.03)
    sun((-0.1, 0.85, -0.45), "#e0ffc8", 1.8, 0.08)
    ray(-10, 12, 27, 11, 27, "#fbffd0", 0.18, 0.3, 2)
    ray(16, 16, 27, 11, 27, "#fbffd0", 0.18, 0.3, 5)
    sparks((0, 2, 9), (14, 5, 5), 130, "#c8ffff", 4, (0.02, 0.06), 3)
    return {"exposure": -0.05, "glow": 0.8, "shadows": (0.0, 0.006, 0.008), "left": 0.4}


@picture("CoverStockade")
def stockade():
    shot(13, 42, 2.5, 0.2)
    fog("#7a6248", "#2f3450", near=40, range=75, top=12, most=0.87, shine="#ffd890", halo=0.45, tight=20)
    backdrop((0, "#4a3c34"), (1, "#141826"))
    ambient("#8a98c0", "#7a5a3c", 0.55)
    walls = masonry("#1c2028", "#4a525e", "#8c96a0", (1.8, 0.85), scale=0.25)
    pale = matter("#23272f", "#59616c", "#a2a9b0", scale=0.4, bump=0.7)
    floor = matter("#101318", "#30363f", "#626a74", scale=0.35, bump=0.6, pattern="bricks", size=(1.8, 1.8), gap=0.05, rough=0.45)
    iron, wood, warm, straw = metal("#0f1114", "#33383e", "#7c848c"), timber("#1c1009", "#543820", "#8c6238"), lit("#ffc868", 9, "#ff8a20"), foliage("#5a4414", "#a8843a", "#ead080")
    # A gallery of cells; the great barred gate stands in the middle.
    left, right = spot(-0.05, 0, 9).x, spot(1.05, 0, 9).x
    for k in range(math.floor(left / 7) - 1, math.ceil(right / 7) + 2):
        x, wide, tall = k * 7, 4.0, 6.4
        if k == 0:
            wide, tall = 5.8, 8.4
        plate(frame(7, 15), [arch(wide, tall)], 1.6, walls, 0.04, x, 9, -0.2)
        plate(arch(wide * 1.18, tall * 1.08), [arch(wide, tall)], 0.6, pale, 0.05, x, 8.1, -0.2)
        block(x, 14, -0.2, (7, 0.4, 12), walls)
        for s in (-1, 1):
            block(x + s * 3.4, 11.6, -0.2, (0.5, 4.6, 12), walls)
        if k:
            bars(x - wide / 2 + 0.2, x + wide / 2 - 0.2, 0, tall - 0.1, 8.6, iron, 0.5, 0.075)
            block(x - 0.8, 12.4, 0.5, (2.6, 1.4, 0.2), wood)
            lamp(x + 0.6, 12, 4.2, "#ffa850" if k % 2 else "#8ab0ff", 380, 0.5)
        else:
            stairs(0, 9.6, -0.2, 5.6, 0.5, 0.8, 6, walls)
            lamp(0, 12.6, 6.0, "#ffb050", 2200, 1.0)
            plate(arch(5.8, 8.2), (), 0.1, lit("#ff9a3c", 1.4), 0, 0, 13.6)
        edge = x + 3.5
        column(edge, 7.4, 0.62, 10.6, pale, seed=k)
        half = [(3.5 * math.cos(a), 10.6 + 2.9 * math.sin(a) ** 0.8) for a in np.linspace(0, math.pi, 17)]
        tube([(x + a, 7.4, b) for a, b in half], 0.3, pale, 7)
    # The gate, half open, with its lock and chains.
    for s, turn in ((-1, 0.0), (1, 0.62)):
        with group(s * 2.75, 7.9, 0, s * turn):
            w = -s * 2.65
            for t in np.linspace(0, 1, 7):
                tube([(w * t, 0, 0.1), (w * t, 0, 5.4 + 2.7 * math.sin(math.acos(1 - t)))], 0.1, iron, 8)
            for z in (0.3, 3.0, 5.3):
                block(w / 2, 0, z, (abs(w), 0.16, 0.24), iron, bevel=0.03)
                for t in np.linspace(0.08, 0.92, 6):
                    sphere(w * t, -0.12, z + 0.12, 0.08, iron, 2)
    block(-0.35, 7.6, 2.7, (0.95, 0.4, 1.15), metal("#3a2410", "#946228", "#e8b45c", rough=0.35), bevel=0.08)
    chain((-2.3, 7.4, 4.6), (0.2, 7.5, 3.4), 0.7, iron, 0.2)
    chain((-0.1, 7.4, 3.0), (-1.9, 7.2, 1.0), 0.5, iron, 0.2)
    for x, y in ((-3.5, 6.4), (3.5, 6.4), (-10.5, 6.4), (10.5, 6.4), (-17.5, 6.4), (-24.5, 6.4)):
        torch(x, y, 5.0, iron, int(x) + 40, 620, 1.05)
    block(-6.8, 1.8, 1.7, (3.4, 1.9, 0.2), wood, bevel=0.03)
    for a in (-1.4, 1.4):
        block(-6.8 + a, 1.8, 0, (0.25, 1.5, 1.7), wood, bevel=0.03)
    candle(-6.2, 1.6, 1.9, 0.5, matter("#b8b090", "#ece4cc"), 3, 120)
    ring = np.linspace(0, TAU, 30)
    tube(np.stack([-7.4 + 0.42 * np.cos(ring), 1.6 + 0.42 * np.sin(ring), np.full(30, 1.95)], -1), 0.04, iron, 6, caps=False)
    for k in range(4):
        tube([(-7.4 + 0.42 * math.cos(k * 0.5 + 4), 1.6 + 0.42 * math.sin(k * 0.5 + 4), 1.95), (-7.4 + 1.2 * math.cos(k * 0.5 + 4), 1.6 + 1.2 * math.sin(k * 0.5 + 4), 1.96)], 0.045, metal("#3a2410", "#946228", "#e8b45c", rough=0.35), 6)
    for x, y, s in ((6.2, 1.6, 1.1), (7.5, 2.2, 0.9), (-13, 2, 1.2), (-21, 2, 1.0)):
        crate(x, y, 0, s, wood, x, iron)
    barrel(8.8, 1.4, 0, 0.5, 1.25, wood, iron)
    grass(1500, (-26, 16), (0, 6.6), 0.16, straw, None, 5, (), 0.2, 0.03, 1.6)
    for x, y in ((3.8, 0.6), (-3.4, 0.4)):
        sphere(x, y, 0.55, 0.52, iron, 4)
        chain((x, y + 0.3, 0.5), (x + 1.8, y + 0.8, 0.1), 0.05, iron, 0.2)
    panel((-7, -10, 14), (0, 4, 4), "#dce4ff", 3600, 5)
    ray(-3, 5, 13, 5, 13, "#c0d0ff", 0.14, 0.24, 2)
    sparks((0, 3, 4), (9, 4, 3), 80, "#ffe0a0", 2.6, (0.01, 0.03), 3)
    return {"exposure": 0.35, "glow": 0.85, "shadows": (0.0, 0.0, 0.012), "left": 0.42}


@picture("CoverUldaman")
def uldaman():
    shot(18, 57, 3.4, 0.2)
    fog("#a0744c", "#3c4660", near=54, range=105, top=17, most=0.87, shine="#ffe8b0", halo=0.45, tight=20)
    backdrop((0, "#5a4434"), (1, "#1a2032"))
    ambient("#90a8d0", "#96683c", 0.7)
    stone = matter("#1e1713", "#5a4534", "#a88a68", scale=0.16, bump=1.0, detail=9)
    walls = masonry("#2a211b", "#6c5644", "#b89c7c", (2.4, 1.1), scale=0.2)
    carved = matter("#30271f", "#7a6450", "#c8b090", scale=0.35, bump=0.7)
    dust, gilt, bronze, iron = matter("#241a12", "#604630", "#a07c54", scale=0.3, bump=0.9), gold(), metal("#3a2010", "#8a5426", "#e0a050", rough=0.38, scale=0.3), metal()
    rune, wood, warm = lit("#8ae8ff", 8.0, "#209cff"), timber(), lit("#ffcf70", 9, "#ff9428")
    cave(stone, 19, 26, 27, 4.0, 0.2, (0, 12, 12, 5))
    height = rolling(0.25, 2.4, 9, 13, 8, 0.4)
    land(height, dust, (-96, 60), (-54, 40))
    circle = lambda r, n=72: [(r * math.cos(a), r * math.sin(a)) for a in np.linspace(0, TAU, n, endpoint=False)]
    # The door of the titans in its wall.
    plate([(-11, 0), (-11, 14.5), (-7, 17.5), (7, 17.5), (11, 14.5), (11, 0)], [[(x, z + 7.6) for x, z in circle(6.2)]], 3.0, walls, 0.12, 0, 11, -0.6)
    with group(0, 9.8, 7.0):
        plate(circle(7.0), [circle(6.0)], 1.2, bronze, 0.1)
        plate(circle(6.1), (), 0.8, carved, 0.05, y=0.6)
        plate(circle(5.4), [circle(4.9)], 1.0, gilt, 0.05, y=0.45)
        plate(circle(3.3), [circle(2.8)], 1.1, gilt, 0.05, y=0.4)
        plate(circle(2.0), (), 1.2, bronze, 0.08, y=0.35)
        plate(circle(1.25), (), 1.3, rune, 0.05, y=0.35)
        for k in range(8):
            a = TAU * k / 8 + math.pi / 8
            c, s = math.cos(a), math.sin(a)
            plate([(3.1 * c - 0.28 * s, 3.1 * s + 0.28 * c), (5.1 * c - 0.28 * s, 5.1 * s + 0.28 * c), (5.1 * c + 0.28 * s, 5.1 * s - 0.28 * c), (3.1 * c + 0.28 * s, 3.1 * s - 0.28 * c)], (), 0.95, bronze, 0.04, y=0.45)
            b = TAU * k / 8
            plate([(4.1 * math.cos(b) + p, 4.1 * math.sin(b) + q) for p, q in ((-0.34, -0.42), (0.0, 0.5), (0.34, -0.42), (0.0, -0.12))], (), 0.9, rune, 0.02, y=0.42)
            plate([(6.5 * math.cos(b) + p * 0.7, 6.5 * math.sin(b) + q * 0.7) for p, q in ((-0.4, 0), (0, 0.4), (0.4, 0), (0, -0.4))], (), 1.3, gilt, 0.03)
    lamp(0, 5, 7, "#60d0ff", 1500, 1.5)
    halo(0, 7.8, 7, 12, "#80e0ff", 0.4)
    for k in range(4):
        block(0, 6.6 - k * 0.4, 0.36 * (3 - k) - 0.5, (13 + k, 5 + k, 0.4), walls, 0.1, k, cuts=8)
    # Two keepers of stone and the camp of the diggers.
    for s in (-1, 1):
        with group(s * 11.6, 7.2, 0, s * -0.2, 1.35):
            block(0, 0, -0.4, (3.2, 3.0, 1.6), walls, 0.1, 4)
            sculpt([("ball", (0, 0, 5.4), (1.25, 0.8, 1.3)), ("bone", (0, 0, 4.6), (0, 0, 3.8), 0.7, 0.8), ("ball", (0, -0.05, 7.4), (0.6, 0.6, 0.75)), ("ball", (1.35, 0, 6.2), (0.6, 0.55, 0.6)), ("ball", (-1.35, 0, 6.2), (0.6, 0.55, 0.6)), ("bone", (1.5, 0, 6.0), (1.5, -0.3, 4.3), 0.42, 0.34), ("bone", (-1.5, 0, 6.0), (-1.5, -0.3, 4.3), 0.42, 0.34),
                    ("bone", (1.5, -0.3, 4.3), (0.5, -1.0, 4.0), 0.34, 0.28), ("bone", (-1.5, -0.3, 4.3), (-0.5, -1.0, 4.0), 0.34, 0.28), ("bone", (-0.55, 0, 3.7), (-0.6, 0, 1.4), 0.55, 0.42), ("bone", (0.55, 0, 3.7), (0.6, 0, 1.4), 0.55, 0.42), ("cut", (0, -0.62, 7.45), (0.42, 0.14, 0.08))], carved, 0.07, 0.16, (0.7, 0.04))
            for k in (-1, 1):
                sphere(k * 0.22, -0.58, 7.46, 0.08, rune, 2)
            beam((0, -1.2, 1.2), (0, -1.2, 7.6), 0.14, bronze)
            plate([(-0.7, 8.2), (0, 9.6), (0.7, 8.2), (0, 7.4)], (), 0.16, gilt, 0.03, y=-1.2)
    for x, y, h, b, k in ((-19, 6, 8, True, 1), (19.6, 6.6, 6.4, True, 2), (-29, 8, 9, False, 3), (-42, 8, 6, True, 4)):
        column(x, y, 0.95, h, carved, 0, b, 0, k)
    for x, y, z in ((-5.8, -1.4, 2.4), (6.2, -1.6, 2.4), (-15.6, 0, 2.6), (-25, 1, 2.8), (15.4, 0.4, 2.6)):
        g = float(height(np.array([x]), np.array([y]))[0])
        beam((x, y, g - 0.3), (x, y, g + z + 0.7), 0.08, wood)
        lantern(x, y - 0.25, g + z, iron, warm, 800, 0.34)
        halo(x, y - 0.4, g + z + 0.25, 3.4, "#ffc060", 0.25)
    tent(-21, 3, 2.4, 3.6, matter("#4a3c28", "#94805c", "#d8c498", scale=1.0), wood, 0.3, 0.3, 2, 500)
    for x, y, s in ((7.8, -1.0, 1.1), (9.1, -0.4, 0.9), (-7.4, -0.8, 1.0), (-17.6, 1, 1.3)):
        crate(x, y, 0, s, wood, x)
    boulders([(-40, -21, 3.2, -0.4), (22, -26, 2.8, -0.4), (-13.4, 2, 1.7), (13.6, 1.6, 1.9), (4.6, -4.6, 0.8), (-3.4, -5, 0.6)], stone, 9)
    scree(110, (-46, 26), (-14, 7), (0.08, 0.5), stone, 2, height, 0)
    panel((-9, -12, 20), (0, 7, 6), "#ffeccc", 8800, 6)
    ray(-5, 8, 21, 8, 21, "#ffecc0", 0.18, 0.2, 2)
    sparks((0, 2, 6), (12, 5, 4), 100, "#a0f0ff", 4, (0.014, 0.04), 3)
    return {"exposure": 0.15, "glow": 0.85, "shadows": (0.004, 0.0, 0.012), "left": 0.42}


@picture("CoverUpperBlackrockSpire")
def upper_spire():
    shot(16, 51, 3.0, 0.2)
    fog("#8a4028", "#33263c", near=48, range=95, top=15, most=0.87, shine="#ffb870", halo=0.45, tight=20)
    backdrop((0, "#6a2c18"), (1, "#191320"))
    ambient("#7a7098", "#a04c28", 0.6)
    walls = masonry("#151217", "#3c3438", "#786c68", (2.0, 0.95), scale=0.22)
    pale = matter("#1c181c", "#4a4246", "#8c8080", scale=0.35, bump=0.8)
    floor = matter("#0f0c0f", "#2e2629", "#625654", scale=0.35, bump=0.6, pattern="bricks", size=(2.4, 2.4), gap=0.05, glow=("#ff5a10", 3.0, 0.14))
    iron, bone, black = metal("#0d0c0f", "#302c32", "#746c70"), matter("#7a684c", "#c8b48c", "#f6ecd2", scale=1.0), cloth("#0c0a10", "#2c2430", "#c83a1c")
    twigs, scales = timber("#140c08", "#3f2a1c", "#74543a"), matter("#1c1824", "#4a4058", "#9c8cb4", scale=2.4, rough=0.45, bump=0.8, coat=0.3, vary=0.0)
    hall(walls, floor, 16, 12.5, 9, 0.95, lit("#ff7a30", 1.6), 5, pale, "flat", skip=(0,))
    # The nest and its eggs.
    rock(0, 3.6, -0.3, (5.6, 4.4, 1.9), walls, 12, 5, 12, 0.05, 0)
    pick = dice(7)
    for k in range(150):
        a, r = pick.uniform(0, TAU), pick.uniform(3.3, 4.6)
        b = a + pick.uniform(0.5, 1.1)
        z = 1.1 + pick.uniform(0, 0.95) * (1 - abs(r - 3.9) / 1.4)
        tube(curve([(r * math.cos(a), 3.6 + r * 0.8 * math.sin(a), z), (r * 1.08 * math.cos((a + b) / 2), 3.6 + r * 0.86 * math.sin((a + b) / 2), z + pick.uniform(0, 0.4)), (r * math.cos(b), 3.6 + r * 0.8 * math.sin(b), z + pick.uniform(-0.2, 0.5))], 4), [0.1, 0.09, 0.03], twigs, 5)
    shell = matter("#150f16", "#33222c", "#6c4c54", scale=1.9, rough=0.42, bump=0.8, glow=("#ff6a14", 7.0, 0.5), coat=0.3)
    for x, y, z, s, l in ((0.1, 3.0, 1.0, 5.4, 0.03), (-2.3, 2.6, 1.0, 3.9, 0.22), (2.4, 2.4, 1.0, 4.2, -0.2), (-1.2, 5.2, 1.0, 4.4, 0.1), (1.6, 5.4, 1.0, 4.6, -0.12), (-3.3, 4.4, 1.1, 3.0, 0.34), (3.5, 4.2, 1.1, 3.0, -0.34)):
        egg(x, y, z, s, shell, l)
    lamp(0, -1.4, 2.6, "#ff7a2a", 900, 1.6)
    lamp(0, 3.6, 7.6, "#ff8a3a", 900, 1.2)
    halo(0, 1.6, 3.8, 10, "#ff8a40", 0.3)
    for x, y, z, s, l in ((-9.4, 3.4, 0, 2.6, 0.2), (-10.8, 4, 0, 2.0, -0.2), (9.6, 3.2, 0, 2.8, -0.12), (11, 3.8, 0, 2.0, 0.25), (-18, 4, 0, 2.8, 0.1), (-20, 4.6, 0, 2.2, 0.2), (-29, 4, 0, 2.8, 0.1), (18, 5, 0, 2.6, 0.1)):
        egg(x, y, z, s, shell, l)
        lamp(x, y - 2, 1.4, "#ff7a2a", 160, 0.6)
    # A whelp that has just come out.
    with group(-5.4, 0.8, 0, 0.5, 0.3):
        sculpt([("ball", (0, 0, 2.2), (1.7, 1.0, 1.1)), ("bone", (-1.2, 0, 2.6), (-2.4, 0, 4.6), 0.62, 0.42), ("ball", (-2.7, 0, 4.9), (0.75, 0.6, 0.6)), ("bone", (-2.8, 0, 4.9), (-4.0, 0, 4.6), 0.42, 0.2), ("bone", (-1.0, 0.6, 1.8), (-1.2, 0.7, 0.1), 0.4, 0.24), ("bone", (-1.0, -0.6, 1.8), (-1.2, -0.7, 0.1), 0.4, 0.24), ("bone", (1.0, 0.7, 1.8), (0.9, 0.8, 0.1), 0.5, 0.26), ("bone", (1.0, -0.7, 1.8), (0.9, -0.8, 0.1), 0.5, 0.26), ("bone", (1.4, 0, 2.0), (4.4, 0.6, 0.6), 0.55, 0.1)], scales, 0.09, 0.3, (0.5, 0.05))
        for s in (-1, 1):
            horn(-2.4, s * 0.35, 5.3, 1.1, 0.14, bone, 0.7, 0, 0.1)
            sphere(-3.0, s * 0.46, 5.05, 0.14, lit("#ffc030", 9), 2)
            tips = [(1.4, s * 2.6, 6.4), (3.0, s * 2.6, 4.8), (3.0, s * 1.8, 3.2)]
            root = (-0.2, s * 0.8, 3.0)
            for tip in tips:
                tube(curve([root, (0.6, s * 1.8, 4.6), tip], 6), [0.16, 0.1, 0.03], scales, 6)
            mesh([root, (0.6, s * 1.8, 4.6), *tips], [(0, 1, 2), (0, 2, 3), (0, 3, 4)], matter("#4a1410", "#a03c24", "#e07040", scale=1.0), False)
    for x in (-13.5, 13.5, -22.5, -31.5):
        drape(x, 11.4, 13, 2.6, 7.4, black, 0.02, int(x), 0.3)
    for x, z, s in ((-4.5, 13.2, 1), (4.5, 13.2, 2)):
        drape(x, 11.0, z, 2.6, 8.4, black, 0.02, s, 0.3)
    for x, y in ((-6.6, 5.4), (6.8, 5.4), (-15, 5), (15, 5), (-25, 5)):
        bowl(x, y, 0, iron, int(x) + 40, 1300, 1.2)
        for k in (-1, 1):
            horn(x + k * 0.9, y, 0.2, 2.6, 0.17, bone, -k * 0.14, 0, 0.35)
    for a, b, c in (((-13.5, 8, 13.6), (-4.5, 8, 12), 2.4), ((13.5, 8, 13.6), (4.5, 8, 12), 2.4)):
        chain(a, b, c, iron, 0.34)
    skull(6.0, 0.4, 0, 1.0, bone, matter("#080403"), -0.3, jaw=False)
    ribs(9.4, 0.4, -0.3, 3.0, 1.7, bone, 6, 0.3, 4)
    panel((-7, -11, 17), (0, 4, 4), "#ffe0cc", 5200, 5)
    sparks((0, 2, 6), (10, 4, 4), 170, "#ffa040", 6, (0.014, 0.045), 3)
    return {"exposure": 0.25, "glow": 0.9, "shadows": (0.004, 0.0, 0.014), "left": 0.42}


@picture("CoverZulfarrak")
def zulfarrak():
    shot(30, 96, 5, 0.22)
    fog("#e0a468", "#6a5080", near=90, range=210, top=28, most=0.92, shine="#fff0b8", halo=0.5, tight=20)
    backdrop((0, "#ffd890"), (0.3, "#f0a868"), (0.65, "#8a6094"), (1, "#2c3468"), clouds=("#ffe0a8", "#7a4c78", 0.5, 2.8), glow=((0.7, 0.32), "#fff0b8", 0.55, 1.0), disc=((0.735, 0.34), "#fff4cc", 0.22, 2.2), stars=0.3, seed=12.0)
    ambient("#9a90c0", "#c08858", 0.55)
    walls = masonry("#4a3020", "#a87848", "#f0cc90", (2.2, 1.0), scale=0.16, bump=0.8)
    carved = matter("#4a3020", "#a87848", "#f0cc90", scale=0.25, bump=0.8)
    sand = matter("#6a4428", "#c08c50", "#f0cc88", scale=0.12, bump=0.5, stretch=(1, 2.4, 1))
    teal, red, bone = matter("#0c4a4c", "#1f8c84", "#78d8c0", scale=0.8, rough=0.5, bump=0.4), cloth("#5a0e0a", "#c02a1a", "#e8c050"), matter("#8a7a5c", "#d8c8a0", "#fdf6dc", scale=1.0)
    wood, fronds, iron = timber(), foliage("#26400e", "#5c8424", "#c0d058"), metal()
    height = lambda x, y: 2.8 * fbm(np.stack([x * 0.018, y * 0.03, 0 * x + 2], -1), 4) * np.clip((np.hypot(x, y - 10) - 16) / 30, 0, 1.6) + 0.3 * np.abs(np.sin((x + 9 * fbm(np.stack([x * 0.03, y * 0.03, 0 * x], -1), 2) + y * 0.5) * 0.7)) * 0.4
    land(height, sand, (-170, 108), (-92, 320))
    pyramid(0, 20, 38, 6, 20.5, walls, -0.8, 6.6, 0.36, seed=3)
    for k in range(6):
        size = 38 * (1 - 0.64 * k / 5)
        z = -0.8 + 20.5 / 6 * (k + 1) - 0.62
        for a in np.linspace(-size / 2 + 1, size / 2 - 1, max(4, int(size / 2.6))):
            if abs(a) > 4.4:
                block(a, 20 - size * 0.483, z - 1.3, (0.95, 0.3, 0.95), teal, bevel=0.04)
    with group(0, 20, 19.6):
        plate(frame(11.4, 5.4), [arch(3.4, 4.0, "flat")], 8, walls, 0.1)
        block(0, 0, 5.2, (13.4, 10, 0.9), carved, 0.1, 3, cuts=8)
        for k in range(7):
            horn((k - 3) * 1.8, -4.2, 5.9, 2.6 - 0.35 * abs(k - 3), 0.42, carved, 0, 0, 0)
        for s in (-1, 1):
            block(s * 3.5, -4.2, 1.2, (1.6, 0.4, 2.6), teal, bevel=0.06)
        plate(arch(3.3, 3.9, "flat"), (), 0.1, lit("#ffb048", 5, "#ff7a14"), 0, 0, -2)
        lamp(0, -6, 2, "#ffa040", 6000, 1.4)
    # Snakes of stone along the stairway, masks, banners and fires.
    for s in (-1, 1):
        with group(s * 6.0, -4.4, -0.4, 0, 1.5):
            block(0, 0.6, -0.4, (3.0, 3.6, 1.5), walls, 0.1, 5)
            sculpt([("ball", (0, 0.4, 2.3), (0.95, 1.25, 0.8)), ("bone", (0, 0.2, 2.4), (0, -1.7, 2.1), 0.62, 0.45), ("bone", (0, 0.2, 1.7), (0, -1.4, 1.35), 0.5, 0.36), ("bone", (0, 1.2, 2.2), (0, 2.2, 1.2), 0.8, 0.9), ("ball", (-0.52, -0.3, 2.85), (0.3, 0.42, 0.24)), ("ball", (0.52, -0.3, 2.85), (0.3, 0.42, 0.24))], carved, 0.07, 0.16, (0.4, 0.04))
            for k in (-1, 1):
                sphere(k * 0.6, -0.52, 2.74, 0.15, lit("#50ffd0", 7), 2)
                horn(k * 0.3, -1.75, 1.95, -0.75, 0.09, bone, 0, 0, 0.1)
            for k in range(7):
                a = math.pi * (k + 0.5) / 7
                horn(1.05 * math.cos(a), 0.9, 2.4 + 0.8 * math.sin(a), 1.1, 0.16, teal, 1.3 * math.cos(a), 0, 0)
        bowl(s * 9.6, -5, -0.2, carved, s + 6, 3600, 1.9)
        pole_banner(s * 13.5, -2, 9.4, 2.4, 5.0, red, wood, 0, 0, 0.14, s, 0.2, iron)
    for x, y, h, b, k in ((-22, 2, 11, False, 1), (22.6, 3, 7.6, True, 2), (-30, 6, 8, True, 3), (31, 8, 11.6, False, 4), (-46, 8, 12, False, 5), (-62, 12, 8, True, 6)):
        column(x, y, 1.15, h, carved, -0.4, b, 0, k)
    pyramid(-74, 62, 38, 5, 18, walls, -2, 6, 0.4, seed=6)
    pyramid(70, 78, 44, 5, 20, walls, -2, 7, 0.4, seed=8)
    wall(-38, 26, 26, 7.6, walls, 2, seed=2)
    wall(38, 28, 24, 7.6, walls, 2, seed=4)
    for x, y, h, k in ((-17.4, -1, 11.5, 1), (17.6, 0.6, 12.5, 2), (-27, -1, 13, 3), (-41, 2, 12, 4), (-55, 4, 14, 5), (27, 2, 12, 6)):
        palm(x, y, h, wood, fronds, -0.4, k, 0.16 * (-1) ** k)
    ridge(360, 0.36, matter("#8a5c5c", "#c08870", "#e8b890", scale=0.03), 0.14, 6)
    boulders([(-44, -38, 5, -1), (34, -44, 4.4, -1), (-14, -10, 1.8, -0.3), (16, -11, 2.0, -0.3)], carved, 9)
    sun((-0.55, 0.42, -0.36), "#ffd89a", 3.4, 0.03)
    sun((0.55, -0.7, -0.45), "#e8c0b8", 1.7, 0.12)
    sparks((0, -4, 8), (26, 10, 6), 90, "#ffe0a0", 2, (0.03, 0.08), 3)
    return {"exposure": -0.05, "glow": 0.75, "shadows": (0.008, 0.0, 0.012), "left": 0.38}
