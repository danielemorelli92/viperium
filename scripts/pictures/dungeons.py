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
    thick = np.concatenate([np.linspace(0.12, 0.62, 60), np.full(90, 0.62), np.linspace(0.6, 0.42, len(neck))])
    tube(path, thick, scales, 22)
    front = path.copy()
    front[150:, 0] -= 0.13
    front[150:, 1] -= 0.17
    tube(front[152:], thick[152:] * 0.84, belly, 16)
    sculpt([("ball", (0, 0, 0), (0.62, 0.5, 0.34)), ("ball", (-0.5, 0, -0.06), (0.5, 0.36, 0.2)), ("bone", (-0.2, 0.3, 0.2), (0.35, 0.46, 0.42), 0.12, 0.03), ("bone", (-0.2, -0.3, 0.2), (0.35, -0.46, 0.42), 0.12, 0.03),
            ("bone", (-0.1, 0, -0.32), (-0.82, 0, -0.42), 0.17, 0.1)], scales, 0.03, 0.1, None, -1.35, -1.55, 7.25, 0.55, 1.25, 0.12)
    for side in (-1, 1):
        sphere(-1.62 + 0.24 * side, -2.05 + 0.32 * side, 7.52, 0.1, lit("#ffe070", 9))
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
    fall(10.4, 17, 13, 3.2, 14, streaks(((0.0, "#3a3a78"), (0.5, "#9a9ae0"), (1.0, "#f0ecff")), 0.9, (0.9, 0.9, 0.12)), 2, 1.5)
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
        fall(x, y, z, w, h, streaks(((0.0, "#5a1002"), (0.4, "#ff4e0a"), (0.75, "#ffa030"), (1.0, "#ffe6a0")), 4.0, (0.9, 0.9, 0.1)), int(x), 1.2)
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
        fall(x, y, z, w, h, streaks(((0.0, "#5a1002"), (0.4, "#ff4e0a"), (0.75, "#ffa030"), (1.0, "#ffe6a0")), 3.6, (0.8, 0.8, 0.1)), int(x), 1.2)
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
    fog("#8a7a58", "#4a5a68", near=44, range=85, top=13, most=0.86, shine="#ffe0a0", halo=0.4, tight=22)
    backdrop((0, "#5a5a58"), (1, "#1c2634"))
    ambient("#8aa0b8", "#806a48", 0.8)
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
    panel((-8, -8, 22), (0, 0, 4), "#d8ecff", 9500, 5)
    ray(-5, 7, 20, 9, 20.5, "#dcecf8", 0.24, 0.16, 2)
    ray(-1, 9, 20, 5, 20.5, "#eef6ff", 0.2, 0.08, 5)
    sparks((0, 0, 5), (12, 4, 3), 90, "#ffe8b8", 2, (0.012, 0.03), 3)
    return {"exposure": 0.35, "glow": 0.8, "shadows": (0.004, 0.0, 0.01), "left": 0.42}


