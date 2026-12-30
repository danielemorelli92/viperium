"""The pictures of the reputations and of what goes with them."""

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


def wolf(fur, hair, x, y, z, scale, turn=0.0):
    """A wolf that sits and howls, seen from its side with the nose to the left."""
    parts = [("ball", (0.72, 0, 0.6), (0.62, 0.46, 0.62)), ("bone", (0.74, 0, 0.8), (-0.2, 0, 1.66), 0.5, 0.45), ("ball", (-0.36, 0, 1.5), (0.4, 0.36, 0.56)), ("ball", (-0.42, 0, 1.98), (0.36, 0.33, 0.42)),
             ("bone", (-0.34, 0, 1.8), (-0.66, 0, 2.5), 0.37, 0.24), ("ball", (-0.72, 0, 2.64), (0.27, 0.23, 0.25)), ("bone", (-0.8, 0, 2.74), (-1.2, 0, 3.24), 0.155, 0.07), ("bone", (-0.9, 0, 2.6), (-1.27, 0, 2.92), 0.085, 0.04),
             ("bone", (1.16, 0, 0.42), (1.7, 0, 0.2), 0.17, 0.2), ("bone", (1.7, 0, 0.2), (2.25, 0, 0.26), 0.2, 0.03)]
    for s in (-1, 1):
        parts += [("ball", (0.62, s * 0.3, 0.5), (0.5, 0.26, 0.5)), ("bone", (0.52, s * 0.34, 0.16), (-0.02, s * 0.36, 0.09), 0.14, 0.1),
                  ("bone", (-0.42, s * 0.2, 1.3), (-0.46 + 0.05 * s, s * 0.2, 0.6), 0.22, 0.125), ("bone", (-0.46 + 0.05 * s, s * 0.2, 0.6), (-0.48 + 0.05 * s, s * 0.2, 0.08), 0.125, 0.09), ("ball", (-0.58 + 0.05 * s, s * 0.2, 0.08), (0.2, 0.11, 0.08)),
                  ("bone", (-0.56, s * 0.13, 2.8), (-0.26, s * 0.19, 3.04), 0.1, 0.015)]

    def combed(at):
        back = np.clip((at[:, 0] + 0.2) / 0.6, 0, 1)
        return np.stack([0.35 + 0.5 * back, 0 * back, -1.0 + 0.3 * back], -1)
    return sculpt(parts, fur, 0.034, 0.1, None, x, y, z, turn, scale, fur={"material": hair, "count": 26000, "long": 0.15, "flow": combed, "wide": 0.014, "lift": 0.45})


@picture("RepFrostwolf")
def frostwolf():
    shot(9.4, 30, 1.7, 0.2)
    fog("#6f9cc0", "#3c628e", near=30, range=70, top=9, most=0.93, shine="#e8f4ff", halo=0.5, tight=30)
    backdrop((0, "#7fb0d4"), (0.35, "#4a7cae"), (0.75, "#1d3a68"), (1, "#0d1d3e"), clouds=("#9fc4e0", "#2a4a78", 0.5, 2.6),
             glow=((0.645, 0.58), "#cfe8ff", 0.5, 0.75), disc=((0.645, 0.6), "#f6f4e4", 0.34, 1.05), stars=0.9, seed=2.0)
    ambient("#6c96c8", "#9fc0dc", 0.55)
    snow = matter("#7f9cba", "#c4d8e8", "#f4faff", scale=0.35, rough=0.6, bump=0.35, vary=0.05)
    stone = matter("#1a2230", "#3c4a5e", "#74879c", scale=0.5, bump=1.0, top=("#e4f0fa", 0.62), detail=8)
    peak = matter("#24344c", "#4c6484", "#8aa4c0", scale=0.05, bump=1.0, top=("#eef6fc", 0.78), detail=9)
    bark, needles, cap = timber("#120c0a", "#2c1f18", "#4a362a"), foliage("#0a1c26", "#173a42", "#2c5a5c"), matter("#a8c0d6", "#dceaf6", "#ffffff", scale=2.0, bump=0.2, vary=0.0)
    height = rolling(0.12, 3.6, 7, 13, 4, 0.25)
    land(height, snow, (-50, 34), (-28, 130))
    ridge(300, 0.42, peak, 0.2, 4)
    for x, y, r, h, s in ((-92, 150, 60, 62, 3), (74, 130, 52, 58, 5), (-40, 105, 34, 26, 8), (30, 96, 30, 24, 2)):
        mount(x, y, r, h, peak, -3, s, 1.3)
    # The ledge and the wolf that howls at the moon.
    rock(0.5, 1.0, 0.3, (4.0, 2.6, 2.0), stone, 21, 5, 16, 0.1, 0.2)
    rock(-1.3, 0.4, 1.0, (2.3, 1.9, 1.35), stone, 8, 5, 14, 0.1, 0.5)
    rock(3.3, 1.6, 0.0, (2.2, 1.8, 1.2), stone, 14, 5, 14)
    boulders([(-4.2, 0.2, 0.9), (4.9, -0.2, 0.7), (-6.6, 2.4, 1.3), (7.6, 2.0, 1.5), (-12, 2, 1.6), (13, 4, 2.0), (-19, 3, 2.2)], stone, 30, facets=14)
    hair = matter("#33425a", "#6b829e", "#cddcea", scale=1.4, bump=0.0, rough=0.7, vary=0.0)
    wolf(matter("#263347", "#50667f", "#93a9c0", scale=1.4, bump=0.4, vary=0.0), hair, -0.7, 0.7, 2.02, 1.55)
    # Pines, whole and far.
    places = [(-7.4, 6), (-9.8, 4, 1.15), (-12.4, 8, 1.2), (6.6, 7), (9.0, 4.6, 1.2), (11.6, 8, 1.1), (-15.6, 5, 1.1), (-18.6, 9, 1.3), (-22.4, 6, 1.2), (14.6, 6, 1.3), (17.8, 9, 1.2), (-26.5, 9, 1.3)]
    forest(places + scatter(70, (-60, 44), (16, 60), 3, ((0, 20, 9), (0, 36, 10), (0, 54, 12)), (0.9, 1.5)), 6.6, bark, needles, 2, cap, 4, height)
    # A camp in the valley.
    hide, wood, warm = matter("#3a2418", "#7a5236", "#b98a5c", scale=0.8, bump=0.5, top=("#e4f0fa", 0.5)), timber(), lit("#ffb04a", 7.0, "#ff6a14")
    for x, y, s in ((13.5, 15, 1.0), (19.5, 18, 1.2), (-20, 20, 1.0)):
        hut(x, y, 1.7 * s, 3.6 * s, hide, hide, wood, float(height(np.array([x]), np.array([y]))[0]), 0.2, int(x), warm)
    sun((0.55, 0.9, -0.5), "#bcd8ff", 2.6, 0.03)
    sun((-0.5, -0.85, -0.3), "#d8ecff", 2.2, 0.05)
    mist(12, 1.4, 3.0, "#a8cce6", 0.45, 2)
    mist(34, 3.5, 7.0, "#9cc2e0", 0.5, 4)
    sparks((0, -8, 4), (12, 9, 3.4), 420, "#f4faff", 1.6, (0.014, 0.04), 6)
    return {"exposure": 0.05, "glow": 0.7, "shadows": (-0.004, 0.004, 0.02), "left": 0.35, "saturation": 1.05}


@picture("RepArgentDawn")
def argent_dawn():
    shot(16, 51, 3.0, 0.22)
    fog("#e8b890", "#6a7098", near=48, range=105, top=15, most=0.92, shine="#fff4d0", halo=0.5, tight=20)
    backdrop((0, "#ffe0b0"), (0.3, "#f0b48c"), (0.65, "#7a80b0"), (1, "#28386c"), clouds=("#ffe8c8", "#7c749c", 0.55, 2.6), glow=((0.66, 0.34), "#fff4d0", 0.6, 1.1), stars=0.4, seed=3.0)
    ambient("#98a4cc", "#b08c74", 0.6)
    silver, gilt = metal("#6a7078", "#c0c6cc", "#ffffff", rough=0.22, scale=0.6), gold()
    pale, lawn = matter("#4a4a50", "#94918e", "#dcd6c8", scale=0.35, bump=0.7, top=("#7c8450", 0.25)), matter("#262a18", "#5a5c30", "#98904c", scale=0.3, bump=0.8)
    white, wood = matter("#8c8478", "#d8d0c0", "#fffaf0", scale=0.6, bump=0.3), timber()
    flag, bark, dry = cloth("#4a5260", "#c8ccd4", "#e8c060"), timber("#140f0d", "#3a302a", "#6a5a4c"), foliage("#4a4a20", "#8c8238", "#d0c070")
    height = lambda x, y: 2.1 * np.exp(-(x ** 2 + (y - 5) ** 2) / 90) + 1.6 * fbm(np.stack([x * 0.06, y * 0.06, 0 * x + 4], -1), 4) * np.clip((np.hypot(x, y - 4) - 7) / 12, 0, 1.4)
    land(height, lawn, (-86, 54), (-48, 150))
    # The silver sun on its stone.
    with group(0, 5, 1.7):
        for k in range(3):
            turned([(3.6 - 0.8 * k, 0.4 * k - 0.3), (3.6 - 0.8 * k, 0.4 * k + 0.36), (0.01, 0.4 * k + 0.4)], pale, 8, smooth=False)
        block(0, 0, 1.1, (1.9, 1.5, 3.4), pale, 0.08, 4, taper=0.78)
        block(0, 0, 4.4, (2.0, 1.6, 0.4), pale, 0.06, 5)
        with group(0, 0, 8.2):
            plate(circle(1.72), [circle(1.36)], 0.42, gilt, 0.05)
            plate(circle(1.4), (), 0.3, silver, 0.1)
            sphere(0, 0.02, 0, 0.72, silver, 4)
            for k in range(16):
                a, far = TAU * k / 16, 3.5 if k % 2 == 0 else 2.6
                w = 0.36 if k % 2 == 0 else 0.26
                c, d = math.cos(a), math.sin(a)
                plate([(1.62 * c - w * d, 1.62 * d + w * c), (1.62 * c + w * d, 1.62 * d - w * c), (far * c, far * d)], (), 0.24, silver if k % 2 == 0 else gilt, 0.05)
        tube([(0, 0, 4.6), (0, 0, 6.8)], 0.22, gilt, 12)
    halo(0, 7, 9.9, 13, "#fff0c0", 0.4)
    for x, y, t, a in ((-5.4, 2.4, 7.6, 0.1), (5.6, 2.4, 7.4, -0.1), (-15, 4, 7.4, 0.1), (15.4, 5, 7.4, -0.1), (-24, 5, 7.6, 0.1)):
        pole_banner(x, y, t, 1.7, 3.8, flag, wood, ground(height, x, y), a, 0.12, int(x), 0.2, silver)
    for x, y, r, h, k in ((-10.6, 7, 2.7, 4.6, 1), (11.4, 8, 2.9, 4.8, 2), (-19.4, 9, 3.0, 5.0, 3), (21, 10, 3.0, 5.0, 4), (-30, 9, 3.0, 5.0, 5)):
        tent(x, y, r, h, white, wood, ground(height, x, y), 0.15 * (-1) ** k, k, 420, gilt)
    # The chapel far away and the dead trees of the plague.
    with group(-15, 58, 1):
        house(0, 0, 11, 16, 7, pale, matter("#2c3040", "#5a6078", "#98a0b8", scale=0.6), wood, 0, 0.3, lit("#ffd890", 5), 1.3, 3)
        tower(9, 2, 2.8, 17, pale, matter("#2c3040", "#5a6078", "#98a0b8", scale=0.6), "cone", 8, lit("#ffd890", 5), ((0, 0.8),))
    for x, y, h, k in ((-13.4, 11, 9.5, 3), (15.8, 13, 10, 5), (-35, 13, 11, 7), (28, 14, 10, 8), (-46, 12, 11, 9)):
        tree(x, y, h, bark, None, ground(height, x, y) - 0.2, k, 0.045, 0.45, levels=5, spread=0.9)
    grass(11000, (-56, 34), (-16, 14), 0.7, dry, height, 5, ((0, 5, 3.6),), 0.5, 0.035)
    boulders([(-34, -18, 2.6, -0.4), (18, -22, 2.4, -0.4), (-7.4, -1.6, 0.8, 0.5), (8.2, -1.2, 0.9, 0.4)], pale, 9)
    ridge(300, 0.36, matter("#6a5c74", "#947c88", "#c8a49c", scale=0.03), 0.16, 4)
    sun((-0.12, 0.85, -0.3), "#ffdca0", 2.8, 0.05)
    sun((0.45, -0.75, -0.45), "#e0e4ff", 2.0, 0.1)
    mist(24, 1.8, 6, "#ffe4c8", 0.5, 2)
    sparks((0, 0, 7), (16, 6, 4), 90, "#fff4c8", 3, (0.014, 0.04), 3)
    return {"exposure": 0.0, "glow": 0.85, "shadows": (0.004, 0.0, 0.012), "left": 0.4}


@picture("RepBarkskin")
def barkskin():
    shot(14, 45, 2.6, 0.2)
    fog("#7aa070", "#3c5c6c", near=42, range=88, top=13, most=0.9, shine="#fff4b8", halo=0.5, tight=20)
    backdrop((0, "#b8d090"), (0.4, "#6a9c88"), (1, "#1e3c58"), clouds=("#d0e0a8", "#34606c", 0.5, 2.4), glow=((0.6, 0.5), "#fff0b0", 0.6, 0.8), seed=5.0)
    ambient("#88b0a8", "#5a7038", 0.7)
    bark = matter("#1c120a", "#5a4026", "#a07c4c", scale=0.55, stretch=(1, 1, 0.25), bump=1.0, detail=9, top=("#5a8a30", 0.35))
    leaves, moss, warm = foliage("#1c3c10", "#4a8424", "#b4d850"), foliage("#2c4818", "#5c8430", "#b0c860"), lit("#ffd070", 8.0, "#ff9020")
    earth, wood, cap = matter("#18200c", "#3f5220", "#7c8a3c", scale=0.35, bump=0.8), timber("#241409", "#6a4424", "#a87444"), matter("#6a1c0c", "#b84420", "#f08c48", scale=2.0, rough=0.5, bump=0.3)
    height = rolling(0.25, 1.8, 8, 12, 9, 0.4)
    land(height, earth, (-74, 46), (-42, 110))
    # A hollow tree, house of the tribe.
    trunk = lambda t: 2.75 + 1.7 * np.exp(-t * 7) - 0.75 * t
    turned([(trunk(t), 13.5 * t - 0.4) for t in np.linspace(0, 1, 26)], bark, 60, 0, 5, wobble=0.13, seed=3)
    pick = dice(3)
    for k in range(13):
        a = TAU * k / 13 + 0.1
        if abs(math.sin(a) + 1) < 0.09:
            continue
        tube(curve([(2.6 * math.cos(a), 5 + 2.6 * math.sin(a), 2.8), (3.6 * math.cos(a), 5 + 3.6 * math.sin(a), 1.0), (5.2 * math.cos(a + 0.15), 5 + 4.8 * math.sin(a + 0.15), 0.2), (6.9 * math.cos(a + 0.25), 5 + 6.2 * math.sin(a + 0.25), -0.5)], 7), [0.8, 0.7, 0.42, 0.1], bark, 10, 0.3, k)
    for k in range(7):
        a = TAU * k / 7 + 0.3
        tube(curve([(1.2 * math.cos(a), 5 + 1.2 * math.sin(a), 10.4), (3.6 * math.cos(a), 5 + 3.2 * math.sin(a), 12.2), (7.4 * math.cos(a), 5 + 5.4 * math.sin(a), 13.8 + pick.uniform(-0.6, 1.2))], 8), [1.0, 0.62, 0.16], bark, 10, 0.3, k)
    bush([(x, y, z) for x, y, z in zip(pick.uniform(-9.5, 9.5, 46), pick.uniform(1, 10, 46), pick.uniform(12.6, 16, 46))], leaves, 1.7, 420, 0.4, 3)
    plate(arch(2.6, 3.9), (), 0.14, warm, 0.02, 0, 1.55, 0.05)
    t = np.linspace(0, math.pi, 22)
    tube(np.concatenate([[(-1.45, 1.35, 0)], np.stack([-1.45 * np.cos(t), np.full(22, 1.35), 2.6 + 1.45 * np.sin(t)], -1), [(1.45, 1.35, 0)]]), 0.26, bark, 9, 0.3, 5)
    for x, z, r in ((-1.5, 6.2, 0.62), (1.6, 7.2, 0.55), (0.1, 9.3, 0.5)):
        y = 5 - trunk(z / 13.5) * math.cos(math.asin(min(0.9, abs(x) / trunk(z / 13.5)))) - 0.08
        plate(circle(r), (), 0.16, warm, 0.01, x, y, z)
        ring = np.linspace(0, TAU, 26)
        tube(np.stack([x + (r + 0.1) * np.cos(ring), np.full(26, y - 0.08), z + (r + 0.1) * np.sin(ring)], -1), 0.14, bark, 8, 0.3, 2, caps=False)
        tube([(x - r, y - 0.1, z), (x + r, y - 0.1, z)], 0.05, wood, 5)
        tube([(x, y - 0.1, z - r), (x, y - 0.1, z + r)], 0.05, wood, 5)
        lamp(x, y - 1.0, z, "#ffb050", 110, 0.3)
    lamp(0, -0.4, 1.8, "#ffb050", 620, 0.8)
    # Steps, a balcony, lanterns, mushrooms and a palisade.
    for k in range(4):
        block(0, 0.9 - 0.55 * k, 0.42 - 0.16 * k, (2.9 + 0.3 * k, 0.7, 0.2), wood, 0.08, k)
    for k in range(9):
        a = math.pi * (1.18 + 0.64 * k / 8)
        beam((3.3 * math.cos(a), 5 + 3.3 * math.sin(a), 4.35), (3.3 * math.cos(a), 5 + 3.3 * math.sin(a), 5.3), 0.07, wood)
    for h in (4.35, 5.25):
        a = np.linspace(math.pi * 1.18, math.pi * 1.82, 14)
        tube(np.stack([3.3 * np.cos(a), 5 + 3.3 * np.sin(a), np.full(14, h)], -1), 0.1, wood, 7)
    for x, y, z in ((-2.7, 0.7, 3.4), (2.8, 0.7, 3.2), (-5.8, 1.6, 2.6), (6.2, 1.4, 2.6), (-12, 2, 2.6), (-20, 3, 2.7), (13, 3, 2.6)):
        if abs(x) > 5:
            beam((x, y, -0.3), (x, y, z + 0.6), 0.09, wood)
        lantern(x, y - 0.2, z, wood, warm, 260, 0.3)
        halo(x, y - 0.4, z + 0.2, 2.6, "#ffc860", 0.3)
    for x, y, h, r in ((-4.0, -0.6, 1.1, 0.7), (-4.8, -1.2, 0.7, 0.45), (4.3, -0.6, 1.3, 0.8), (5.3, -1.2, 0.8, 0.5), (-9, 0, 1.6, 1.0), (10, 0.4, 1.5, 0.95), (-15.6, 0, 1.4, 0.9)):
        mushroom(x, y, h, r, cap, matter("#a89878", "#e4d8b8"), ground(height, x, y) - 0.05, int(x), 0.1)
    palisade([(-19, 6), (-12, 4.4), (-7.4, 5)], 2.3, wood, 0.18, 3)
    palisade([(7.4, 5), (13, 4.6), (20, 6.4)], 2.3, wood, 0.18, 7)
    for x, y, h, k in ((-14, 13, 13, 1), (13.6, 14, 13, 2), (-23, 11, 13, 3), (22, 12, 13, 4), (-33, 13, 14, 5), (-45, 12, 14, 6), (30, 16, 14, 7), (4, 20, 15, 8)):
        tree(x, y, h, bark, leaves, 0, k, 0.05, 0.4, 0.5, 6500, 0.42, spread=0.8)
    grass(11000, (-50, 30), (-15, 12), 0.6, moss, height, 5, ((0, 3, 4),), 0.35, 0.034)
    bush([(x, y, ground(height, x, y) + 0.2) for x, y in scatter_xy(36, (-46, 28), (-6, 11), 8, ((0, 2, 6.5),))], leaves, 1.0, 240, 0.3, 2)
    boulders([(-30, -17, 2.4, -0.4), (16, -20, 2.0, -0.4)], matter("#0c0f0a", "#20261a", "#3c4630", scale=0.4, bump=1.0), 9)
    sun((0.5, -0.6, -0.6), "#fff0c0", 2.6, 0.04)
    sun((-0.3, 0.8, -0.4), "#ffe8a0", 2.0, 0.08)
    ray(-6, 9, 18, 8, 18, "#fff8c0", 0.2, 0.28, 2)
    ray(8, 11, 18, 7, 18, "#fff8c0", 0.16, 0.28, 5)
    sparks((0, 0, 4), (13, 4, 3), 120, "#f4ffa0", 4, (0.012, 0.036), 3)
    return {"exposure": 0.0, "glow": 0.85, "shadows": (0.0, 0.006, 0.006), "left": 0.4}


@picture("RepBootyBay")
def booty_bay():
    shot(24, 78, 4.4, 0.24)
    fog("#ffc890", "#4a7ca0", near=75, range=170, top=22, most=0.9, shine="#fff4d0", halo=0.5, tight=20)
    backdrop((0, "#ffe0a0"), (0.3, "#ffb880"), (0.6, "#7ca8b8"), (1, "#205890"), clouds=("#fff0c8", "#5c90a8", 0.55, 2.6), glow=((0.69, 0.32), "#fff4c8", 0.55, 1.1), disc=((0.72, 0.36), "#fff8d8", 0.17, 2.0), seed=8.0)
    ambient("#98c0d8", "#8a9c78", 0.65)
    stone = matter("#3a2c22", "#8a6c4c", "#d0ac7c", scale=0.14, bump=1.0, detail=9, top=("#5c9434", 0.45))
    bone, wood, dark = matter("#8a7a5c", "#d8ccaa", "#fffaea", scale=0.7, bump=0.5), planks("#3a2210", "#8a5c30", "#c8945c", (3, 0.5), scale=0.6), timber("#20130a", "#573a20", "#906638")
    sail, thatch = matter("#a08c68", "#e4d4ac", "#fffae4", scale=0.4, bump=0.3), matter("#4a3414", "#a07c38", "#e4c474", scale=0.8, bump=0.9, stretch=(1, 1, 0.3))
    iron, warm, fronds, red = metal(), lit("#ffd070", 8, "#ff9428"), foliage("#1c4c14", "#4c9428", "#b8dc58"), cloth("#5a0e0a", "#c8301c", "#f0d8a0")
    sea(water("#0c5c74", rough=0.08, waves=0.45, scale=0.6, froth=0.12, shine=("#40e0d0", 0.05)), 0.9, 0.12, (-190, 130), (-76, 420))
    cliff((-60, 34), (-8, 24), 17, stone, -3, 3, 6, 6, steps=(260, 90))
    cliff((8, 24), (60, 36), 19, stone, -3, 8, 6, 6, steps=(260, 90))
    # The jaws of the shark, gate of the bay.
    with group(0, 6, 0):
        t = np.linspace(-0.16, math.pi + 0.16, 44)
        upper = np.stack([7.4 * np.cos(t), 0.7 - 0.7 * np.sin(t), 3.0 + 12.0 * np.clip(np.sin(t), -0.3, 1)], -1)
        tube(upper, 0.95 + 0.35 * np.clip(np.sin(t), 0, 1), bone, 14, 0.25, 3, caps=True)
        for row, (r, size, back) in enumerate(((0.86, 2.3, -0.5), (0.8, 1.6, 0.5))):
            for k in range(15):
                a = math.pi * (0.07 + 0.86 * (k + 0.5 * row) / 14.5)
                p = np.array([7.4 * math.cos(a), 0.7 - 0.7 * math.sin(a) + back, 3.0 + 12.0 * math.sin(a)])
                way = np.array([-math.cos(a) * 0.9, 0, -math.sin(a)])
                long = size * (0.75 + 0.35 * math.sin(a))
                side = np.array([-way[2], 0, way[0]])
                tooth = np.stack([p - side * 0.55 + way * 0.5, p + side * 0.55 + way * 0.5, p + way * (0.7 + long), p + np.array([0, -0.32, 0]) + way * 0.6, p + np.array([0, 0.3, 0]) + way * 0.6])
                mesh(tooth, [(0, 3, 2), (3, 1, 2), (1, 4, 2), (4, 0, 2)], bone, False)
        for s in (-1, 1):
            beam((s * 7.6, 0, -2), (s * 7.2, 0, 4.4), 0.62, dark)
            lantern(s * 6.1, -0.9, 3.4, iron, warm, 900, 0.5)
            halo(s * 6.1, -1.2, 3.8, 4.5, "#ffc860", 0.3)
    # The piers, the houses on their stilts and the ships.
    for x, y, w, d, z in ((-17, 4, 17, 5, 1.7), (17.6, 5, 17, 5, 1.7), (-37, 8, 20, 5, 1.6), (0, -5, 5, 15, 1.4)):
        for a in np.arange(-w / 2, w / 2, 0.66):
            block(x + a, y, z, (0.6, d, 0.2), dark, 0.08, int(a * 7), cuts=3)
        for a in np.linspace(-w / 2 + 0.5, w / 2 - 0.5, max(2, int(w / 3.4))):
            beam((x + a, y - d / 2 + 0.2, -2), (x + a, y - d / 2 + 0.1, z + 1.0), 0.2, dark, seed=3)
    for x, y, w, h, z, a, k in ((-15, 9, 6.4, 4.0, 2.0, 0.1, 1), (15.6, 10, 6.6, 4.2, 2.0, -0.1, 2), (-25, 13, 7, 4.4, 5.6, 0.2, 3), (25, 14, 7, 4.4, 6.0, -0.2, 4), (-36, 12, 7, 4.2, 2.0, 0.1, 5), (-18, 18, 6, 4, 9.6, 0, 6), (17, 19, 6, 4, 10.4, 0, 7), (-46, 18, 7, 4.4, 7, 0.2, 8)):
        house(x, y, w, 5.4, h, wood, thatch, dark, z, a, warm, 0.95, k, False, 0.3)
        for b in (-w / 2 + 0.3, 0, w / 2 - 0.3):
            beam((x + b, y - 2.6, -2), (x + b, y - 2.6, z + 0.2), 0.2, dark)
        lamp(x, y - 4.6, z + 2, "#ffb050", 700, 0.7)
    ship(-33, -8, 0, 21, wood, dark, sail, dark, math.pi + 0.55, 3, warm, seed=2)
    ship(1.5, 62, 0, 25, wood, dark, sail, dark, math.pi + 1.0, 3, None, seed=4)
    ship(-88, 70, 0, 27, wood, dark, sail, dark, 0.5, 3, None, seed=6)
    boat(8.4, -10, 0, 5, wood, 0.4)
    for x, y, h, k in ((-11, 14, 10, 1), (11.6, 14, 9.6, 2), (-30, 17, 14, 3), (30, 18, 14, 4), (-41, 8, 9, 5), (-55, 20, 13, 6), (36, 12, 11, 7)):
        palm(x, y, h, dark, fronds, 1.0, k, 0.18 * (-1) ** k)
    for x, y, s in ((-10.8, 3.4, 1.2), (-12.2, 3.0, 0.9), (11.0, 4.0, 1.2), (22, 4, 1.3), (-21, 3.4, 1.1)):
        crate(x, y, 1.9, s, wood, x, dark)
    for x, y in ((13.2, 3.6), (14.4, 4.2), (-23.4, 3.6)):
        barrel(x, y, 1.9, 0.55, 1.4, wood, iron)
    for x, y, t in ((-9.4, 2.4, 8), (9.8, 3.0, 8)):
        pole_banner(x, y, t, 1.8, 3.4, red, dark, 1.8, 0, 0.16, int(x), 0.25, iron)
    boulders([(-60, -30, 5, -1.6), (29, -34, 4, -1.4), (-49, 0, 4, -1), (43, 2, 5, -1)], stone, 9)
    sun((-0.45, 0.6, -0.34), "#ffd89c", 2.8, 0.04)
    sun((0.5, -0.7, -0.5), "#e4ecff", 2.0, 0.08)
    return {"exposure": -0.05, "glow": 0.8, "shadows": (0.004, 0.002, 0.012), "left": 0.38}


def stag(hide, hair, bone, x, y, z, scale, turn=0.0):
    """A great stag, seen from its side with its head to the left."""
    parts = [("ball", (-0.75, 0, 1.72), (0.52, 0.4, 0.56)), ("bone", (-0.6, 0, 1.76), (0.9, 0, 1.78), 0.44, 0.42), ("ball", (0.98, 0, 1.74), (0.46, 0.38, 0.5)),
             ("bone", (-0.95, 0, 1.95), (-1.42, 0, 2.72), 0.34, 0.2), ("ball", (-1.02, 0, 1.92), (0.34, 0.28, 0.44)), ("ball", (-1.5, 0, 2.86), (0.22, 0.17, 0.2)), ("bone", (-1.55, 0, 2.84), (-2.02, 0, 2.62), 0.14, 0.085),
             ("bone", (1.36, 0, 2.0), (1.56, 0, 1.78), 0.12, 0.05)]
    for s in (-1, 1):
        parts += [("bone", (-0.78, s * 0.2, 1.5), (-0.8 + 0.12 * s, s * 0.2, 0.82), 0.2, 0.09), ("bone", (-0.8 + 0.12 * s, s * 0.2, 0.82), (-0.78 + 0.14 * s, s * 0.2, 0.08), 0.085, 0.06),
                  ("bone", (1.02, s * 0.2, 1.55), (0.94 + 0.14 * s, s * 0.22, 0.98), 0.26, 0.11), ("bone", (0.94 + 0.14 * s, s * 0.22, 0.98), (1.16 + 0.14 * s, s * 0.22, 0.6), 0.1, 0.07), ("bone", (1.16 + 0.14 * s, s * 0.22, 0.6), (1.1 + 0.14 * s, s * 0.22, 0.08), 0.068, 0.06),
                  ("bone", (-1.4, s * 0.14, 2.96), (-1.22, s * 0.42, 3.06), 0.08, 0.02)]
    combed = lambda at: np.stack([0.8 + 0 * at[:, 0], 0 * at[:, 0], -0.7 - 0.5 * np.clip(-at[:, 0] - 0.7, 0, 1)], -1)
    sculpt(parts, hide, 0.034, 0.1, None, x, y, z, turn, scale, fur={"material": hair, "count": 18000, "long": 0.1, "flow": combed, "wide": 0.012, "lift": 0.35})
    with group(x, y, z, turn, scale):
        for s in (-1, 1):
            main = curve([(-1.42, s * 0.09, 3.02), (-1.12, s * 0.34, 3.5), (-1.02, s * 0.66, 4.05), (-1.32, s * 0.86, 4.62), (-1.66, s * 0.82, 4.95)], 8)
            tube(main, [0.085, 0.075, 0.06, 0.04, 0.008], bone, 9, 0.25, 2)
            for at, tip in ((3, (-1.75, s * 0.26, 3.5)), (10, (-1.62, s * 0.5, 4.0)), (17, (-0.62, s * 0.9, 4.55)), (22, (-1.72, s * 0.76, 4.45)), (27, (-0.98, s * 1.0, 5.1))):
                start = main[min(at, len(main) - 1)]
                tube(curve([start, (start + np.array(tip)) / 2 + (0, 0, -0.06), tip], 5), [0.055, 0.04, 0.006], bone, 7)
        sphere(-1.66, -0.15, 2.9, 0.032, matter("#050404"), 2)


@picture("RepCenarion")
def cenarion():
    shot(9.6, 31, 1.9, 0.22)
    fog("#8cc8a0", "#346880", near=29, range=62, top=9, most=0.9, shine="#f4ffd8", halo=0.5, tight=20)
    backdrop((0, "#c8e8b8"), (0.4, "#78b8a4"), (1, "#1c4c70"), glow=((0.645, 0.55), "#f8ffd8", 0.6, 0.95), clouds=("#d8f0c8", "#3c7c84", 0.45, 2.4), seed=6.0)
    ambient("#88c0b8", "#56803c", 0.65)
    bark, leaves, moss = matter("#1c140c", "#54422a", "#988058", scale=0.8, stretch=(1, 1, 0.3), bump=1.0, top=("#5a8a30", 0.4)), foliage("#164018", "#3c8a30", "#a4dc60"), foliage("#284c18", "#5c9030", "#b8d860")
    lawn, stone = matter("#16300f", "#3a6a24", "#7ca040", scale=0.5, bump=0.8), matter("#2c3834", "#6a7c74", "#b8c8b8", scale=0.6, bump=0.8, top=("#5a8a30", 0.55), detail=8)
    marble, moon = matter("#5c6c70", "#a4b4b4", "#eef6ee", scale=0.8, bump=0.5, top=("#6a9a40", 0.3)), lit("#a8f4ff", 4.0, "#38a8e8")
    height = lambda x, y: 0.95 * np.exp(-((x - 0.4) ** 2 / 7 + (y - 1.6) ** 2 / 5)) + 0.12 * fbm(np.stack([x * 0.5, y * 0.5, 0 * x], -1), 4) + 1.5 * np.clip((np.hypot(x, y) - 7) / 9, 0, 1.2) * (0.6 + 0.6 * fbm(np.stack([x * 0.12, y * 0.12, 0 * x + 7], -1), 3))
    land(height, lawn, (-52, 32), (-29, 80))
    stag(matter("#4a2c18", "#8c5a34", "#c89464", scale=1.4, bump=0.3, vary=0.0), matter("#54341c", "#a06c40", "#e0b080", scale=1.4, bump=0.0, vary=0.0), matter("#7c6a4c", "#c8b48c", "#fff4d8", scale=2.0, bump=0.4), 0.55, 1.6, 0.98, 1.42)
    # The well of the moon and the stones of the druids.
    with group(-4.4, 0.2, 0.05):
        turned([(1.9, -0.2), (1.9, 0.5), (1.72, 0.62), (1.45, 0.62), (1.4, 0.4)], marble, 48)
        turned([(1.44, 0.46), (0.01, 0.47)], moon, 40)
        for k in range(6):
            a = TAU * k / 6 + 0.5
            block(1.85 * math.cos(a), 1.85 * math.sin(a), -0.1, (0.42, 0.42, 1.15), marble, 0.05, k)
            sphere(1.85 * math.cos(a), 1.85 * math.sin(a), 1.2, 0.17, moon, 2)
        lamp(0, 0, 1.4, "#80e8ff", 160, 0.8)
        halo(0, 0.4, 1.2, 4.6, "#90f0ff", 0.4)
    for x, y, h, w, a in ((4.6, 2.2, 3.1, 1.0, 0.1), (6.4, 3.4, 3.9, 1.15, -0.08), (-7.8, 3.2, 3.6, 1.1, 0.08), (-11, 3.8, 3.0, 1.0, -0.1), (9, 3, 2.8, 1.0, 0.12), (-15.4, 4, 3.6, 1.2, 0.05)):
        with group(x, y, ground(height, x, y) - 0.3, 0.2 * a * 10, lean=a):
            block(0, 0, 0, (w, 0.6, h), stone, 0.2, int(x + 40), taper=0.7, cuts=10)
            ring = np.linspace(0, TAU, 30)
            for r in (0.16, 0.29):
                tube(np.stack([r * np.cos(ring), np.full(30, -0.29), h * 0.62 + r * np.sin(ring)], -1), 0.022, lit("#c0ffb0", 5, "#50d860"), 5, caps=False)
    for x, y, h, k in ((-6.4, 7, 11, 1), (6.6, 8, 11, 2), (-12, 8, 12, 3), (12, 7, 11, 4), (-19, 8, 12, 5), (-27, 8, 12, 6), (18, 9, 12, 7), (1, 15, 13, 8), (-9, 15, 13, 9), (10, 16, 13, 10)):
        tree(x, y, h, bark, leaves, ground(height, x, y) - 0.2, k, 0.07, 0.4, 0.55, 6500, 0.32, spread=0.8, roots=8)
        vines([(x + j * 0.9 - 2, y - 1.4 - j % 2, h * 0.75, h * 0.36) for j in range(5)], moss, moss, k, 0.025)
    grass(16000, (-32, 20), (-10, 9), 0.42, moss, height, 5, ((0.5, 1.6, 0.8), (-4.4, 0.2, 2.1)), 0.35, 0.024)
    pick = dice(9)
    for k in range(90):
        x, y = pick.uniform(-16, 10), pick.uniform(-4, 5)
        if math.hypot(x + 4.4, y - 0.2) > 2.4 and math.hypot(x - 0.5, (y - 1.6)) > 1.2:
            z = ground(height, x, y)
            sphere(x, y, z + pick.uniform(0.2, 0.42), 0.055, lit(("#ffd0f0", "#f4ffff", "#fff0a0")[k % 3], 0.9), 1)
    bush([(x, y, ground(height, x, y) + 0.2) for x, y in scatter_xy(30, (-30, 18), (2, 9), 8, ((0, 2, 5),))], leaves, 0.9, 260, 0.26, 2)
    boulders([(-20, -12, 1.8, -0.3), (10.6, -14, 1.5, -0.3)], stone, 9)
    sun((0.3, 0.85, -0.45), "#f0ffc8", 2.4, 0.05)
    sun((0.45, -0.65, -0.6), "#fff8d8", 2.4, 0.05)
    ray(-2.6, 5, 12, 5, 12, "#f8ffd0", 0.24, 0.25, 2)
    ray(2.4, 7, 12, 5, 12, "#f8ffd0", 0.22, 0.25, 5)
    sparks((-1, 0, 2.8), (6, 2, 1.8), 150, "#f4ffb0", 5, (0.008, 0.026), 3)
    return {"exposure": 0.0, "glow": 0.85, "shadows": (0.0, 0.006, 0.008), "left": 0.4}


@picture("RepDarkspear")
def darkspear():
    shot(12, 38, 2.4, 0.22)
    fog("#5a9ca8", "#38427c", near=37, range=85, top=12, most=0.9, shine="#ffe8b0", halo=0.5, tight=20)
    backdrop((0, "#ffb878"), (0.3, "#c87c84"), (0.6, "#4a5c98"), (1, "#18204c"), clouds=("#ffc890", "#40407c", 0.56, 2.6), glow=((0.7, 0.3), "#ffe0a0", 0.55, 1.0), stars=0.8, seed=7.0)
    ambient("#6a88b0", "#7a7058", 0.5)
    wood = matter("#2a160c", "#6c4022", "#a8703c", scale=0.9, bump=0.8, stretch=(1, 1, 0.4))
    red, blue, white = matter("#5a0e0a", "#b8281a", "#e85a34", scale=1.6, bump=0.5), matter("#0c3458", "#1c78a8", "#68c8e0", scale=1.6, bump=0.5), matter("#8a7c60", "#dccfae", "#fffaea", scale=1.6, bump=0.4)
    dark, fronds, sand = timber("#1a0f08", "#46301c", "#7c5a34"), foliage("#143c18", "#348430", "#a4dc58"), matter("#5a4430", "#a8845c", "#e4c494", scale=0.3, bump=0.5)
    glow = lit("#80ffc0", 9, "#20d870")
    height = lambda x, y: 0.35 * fbm(np.stack([x * 0.14, y * 0.14, 0 * x], -1), 4) - 1.5 * np.clip((y - 13) / 10, 0, 1)
    land(height, sand, (-66, 42), (-36, 40))
    sea(water("#0f4c68", rough=0.07, waves=0.35, scale=0.8, froth=0.1), 0.4, 0.2, (-150, 100), (14, 420), (240, 200), -0.35)
    # The mask of the ancestors.
    with group(0, 2.6, 0):
        for s in (-1, 1):
            beam((s * 1.7, 0.7, -0.5), (s * 1.5, 0.7, 7.8), 0.27, dark, seed=s)
        beam((-2.6, 0.7, 6.9), (2.6, 0.7, 6.9), 0.2, dark)
        with group(0, 0, 1.6, scale=1.25):
            sculpt([("ball", (0, 0.1, 2.5), (1.55, 0.62, 2.35)), ("ball", (0, -0.15, 3.9), (1.35, 0.6, 0.55)), ("ball", (-0.6, -0.42, 3.05), (0.55, 0.3, 0.2)), ("ball", (0.6, -0.42, 3.05), (0.55, 0.3, 0.2)),
                    ("bone", (0, -0.45, 3.2), (0, -0.95, 1.95), 0.2, 0.34), ("ball", (-0.28, -0.72, 1.9), (0.2, 0.2, 0.17)), ("ball", (0.28, -0.72, 1.9), (0.2, 0.2, 0.17)), ("ball", (-0.92, -0.3, 2.0), (0.4, 0.34, 0.5)), ("ball", (0.92, -0.3, 2.0), (0.4, 0.34, 0.5)),
                    ("cut", (-0.62, -0.62, 2.7), (0.36, 0.34, 0.2)), ("cut", (0.62, -0.62, 2.7), (0.36, 0.34, 0.2)), ("cut", (0, -0.62, 1.05), (0.85, 0.42, 0.3)), ("ball", (0, -0.3, 0.45), (0.7, 0.42, 0.34))], wood, 0.05, 0.12, (0.5, 0.02))
            for s in (-1, 1):
                sphere(s * 0.62, -0.42, 2.7, 0.2, glow, 3)
                tube(curve([(s * 0.62, -0.45, 0.95), (s * 1.0, -1.15, 0.8), (s * 1.3, -1.35, 1.5), (s * 1.25, -1.25, 2.3)], 8), [0.2, 0.18, 0.11, 0.012], white, 10)
                for k in range(3):
                    tube(curve([(s * (0.42 + 0.1 * k), -0.62 + 0.09 * k, 2.32 - 0.2 * k), (s * (0.95 + 0.1 * k), -0.5 + 0.1 * k, 2.2 - 0.22 * k), (s * (1.35 + 0.06 * k), -0.2 + 0.1 * k, 2.3 - 0.24 * k)], 6), 0.06, (white, red, blue)[k], 6)
                plate([(s * 1.45, 2.2), (s * 2.15, 3.3), (s * 1.95, 2.3), (s * 2.0, 1.6), (s * 1.4, 1.5)][:: s], (), 0.16, wood, 0.03, y=0.1)
                tube(np.stack([s * 1.95 + 0.2 * np.cos(np.linspace(0, TAU, 20)), np.full(20, 0.0), 1.45 + 0.24 * np.sin(np.linspace(0, TAU, 20))], -1), 0.05, gold(), 6, caps=False)
            for k in range(5):
                block(-0.34 + 0.17 * k, -0.5, 0.86, (0.13, 0.12, 0.28), white, bevel=0.02)
            plate([(-0.24, 3.55), (0, 3.25), (0.24, 3.55), (0, 4.15)], (), 0.18, red, 0.03, y=-0.62)
            for k in range(11):
                a = math.pi * (0.1 + 0.8 * k / 10)
                long = 2.5 - 0.9 * abs(k - 5) / 5
                feather = [(0.0, 0.0), (0.2, long * 0.35), (0.16, long * 0.75), (0, long), (-0.16, long * 0.75), (-0.2, long * 0.35)]
                with group(1.25 * math.cos(a), 0.15 + 0.03 * (k % 2), 3.6 + 1.0 * math.sin(a), lean=math.pi / 2 - a):
                    plate(feather[::-1], (), 0.05, (red, blue, matter("#3c5c14", "#8cb030", "#e0e870", scale=2.0))[k % 3], 0.01)
                    tube([(0, -0.04, 0), (0, -0.04, long * 0.92)], 0.03, white, 5)
    for x, y, k in ((-3.6, 0.8, 1), (3.7, 0.8, 2), (-8.4, 2, 3), (8.6, 2.2, 4), (-14, 2.4, 5)):
        torch(x, y, 2.7, dark, k, 420, 0.8, FEL if k < 3 else FIRE, "#70ff90" if k < 3 else "#ff8a30", 2.7)
    for x, y, a in ((-5.6, 1.6, 0.14), (5.8, 1.8, -0.16), (-6.2, 2.2, -0.1), (6.5, 2.4, 0.1)):
        with group(x, y, -0.3, lean=a):
            tube([(0, 0, 0), (0, 0, 5.6)], 0.07, dark, 7)
            plate([(-0.24, 5.4), (0, 6.7), (0.24, 5.4), (0, 5.15)], (), 0.07, white, 0.02)
            for k in range(3):
                tube([(0, 0, 5.2), (0.28 * (k - 1), -0.15, 4.5)], [0.05, 0.02], red if k % 2 else blue, 5)
    skull(-2.3, -0.4, 0, 0.62, white, matter("#050403"), 0.3)
    skull(2.5, -0.5, 0, 0.55, white, matter("#050403"), -0.3, jaw=False)
    for x, y, r, h, k in ((-11.4, 8, 2.4, 4.6, 1), (11.8, 8.4, 2.4, 4.6, 2), (-19, 8, 2.6, 5, 3), (20, 9, 2.6, 5, 4), (-28, 8, 2.6, 5, 5)):
        hut(x, y, r, h, matter("#3c2814", "#8c6434", "#cc9c5c", scale=1.0, stretch=(1, 1, 0.3)), matter("#3a3014", "#8a7434", "#d4bc6c", scale=1.0, stretch=(1, 1, 0.3)), dark, 0, 0.1, k, lit("#ffb050", 6), False)
    for x, y, h, k in ((-7.4, 5.4, 8.6, 1), (7.8, 5.6, 9, 2), (-15.6, 5, 9.6, 3), (15.4, 6, 9, 4), (-23, 6, 10, 5), (-33, 6, 10, 6), (24, 7, 10, 7), (4.6, 10, 9, 8)):
        palm(x, y, h, dark, fronds, 0, k, 0.2 * (-1) ** k)
    bush([(x, y, 0.2) for x, y in scatter_xy(26, (-40, 26), (3, 10), 8, ((0, 2, 5.5),))], fronds, 1.0, 220, 0.36, 2)
    boat(-10, -2.4, -0.1, 4.6, wood, 0.3)
    boulders([(-26, -14, 2.2, -0.4), (13.6, -17, 1.8, -0.4)], matter("#0c0a10", "#241f28", "#443a44", scale=0.4, bump=1.0), 9)
    ridge(300, 0.34, matter("#2c3464", "#4c5488", "#8088b0", scale=0.03), 0.18, 4)
    sun((-0.4, 0.75, -0.32), "#ffc088", 2.4, 0.05)
    panel((-5, -10, 9), (0, 2, 4.4), "#ffe8d0", 2300, 4)
    sparks((0, 0, 4), (10, 4, 2.6), 130, "#90ffb0", 5, (0.012, 0.034), 3)
    return {"exposure": 0.1, "glow": 0.85, "shadows": (0.004, 0.0, 0.014), "left": 0.4}


@picture("RepDefilers")
def defilers():
    shot(15, 48, 2.8, 0.2)
    fog("#6a5088", "#2c3458", near=46, range=95, top=14, most=0.9, shine="#e8c8ff", halo=0.45, tight=20)
    backdrop((0, "#9a80a8"), (0.35, "#5a4a80"), (1, "#141a3c"), clouds=("#b8a0c0", "#28244c", 0.64, 2.5), glow=((0.645, 0.5), "#e0c0f0", 0.55, 0.7), seed=9.0)
    ambient("#7a78a8", "#5a4a5c", 0.55)
    walls, stone = masonry("#201e28", "#4e4a5a", "#98909e", (1.8, 0.85), scale=0.25, dirt=("#26281e", 1.4)), matter("#201e28", "#54505e", "#a29aa8", scale=0.4, bump=0.9)
    bone, dark, iron = matter("#8a8068", "#d8d0b4", "#fffbe8", scale=0.8, bump=0.6), matter("#08060a"), metal("#101014", "#34343c", "#767680")
    violet, wood, bark = cloth("#200a38", "#5c2890", "#b8a0d0"), timber("#120c0c", "#3a2a24", "#6a5044"), timber("#0e0c0e", "#2c262a", "#564c50")
    lawn, dry, fel = matter("#191a14", "#3c3c2c", "#706c50", scale=0.35, bump=0.9), foliage("#26281c", "#5a5a38", "#989468"), lit("#b8ff60", 9, "#50d020")
    height = rolling(0.3, 2.0, 9, 13, 5, 0.4)
    land(height, lawn, (-80, 50), (-45, 120))
    # A skull of stone, half broken, before the ruined keep.
    with group(0, 3.4, -0.2):
        for k in range(3):
            block(0, 0.4, 0.45 * k - 0.4, (9 - 1.4 * k, 6 - k, 0.5), walls, 0.12, k, cuts=8)
        skull(0, 0, 1.0, 7.0, bone, dark, 0.0, jaw=False, light=fel)
        for path in ([(0.5, -3.0, 8.9), (0.9, -3.3, 7.9), (0.55, -3.5, 7.2), (1.2, -3.5, 6.5), (1.0, -3.4, 5.9)], [(0.9, -3.3, 7.9), (1.7, -3.1, 7.7), (2.1, -2.8, 7.2)]):
            tube(curve(path, 6), [0.1, 0.09, 0.05], dark, 6, 0.4, 2)
        for s in (-1, 1):
            horn(s * 2.6, 0.4, 6.4, 4.4, 0.62, bone, s * 0.75, 0, 0.42)
    lamp(0, -2.6, 5.4, "#a0ff50", 620, 1.0)
    for x, y, w, h, k in ((-14, 13, 13, 9, 1), (14.6, 14, 12, 7.4, 2), (-31, 15, 15, 8, 3)):
        wall(x, y, w, h, walls, 1.6, [arch(2.6, 5, "gothic", 0.4)], crown=k != 2, seed=k)
    tower(-6.6, 16, 3.0, 13, walls, light=lit("#c090ff", 5), windows=((0.2, 0.6), (-0.3, 0.82)), seed=3)
    tower(8.0, 17, 2.8, 10, walls, light=lit("#c090ff", 5), windows=((-0.2, 0.6),), seed=5)
    tower(-22.4, 17, 3.2, 14, walls, light=lit("#c090ff", 5), windows=((0.2, 0.7),), seed=6)
    for x, y, t, a in ((-6.4, 0.8, 9.4, 0.1), (6.6, 0.8, 9.2, -0.1), (-13, 2.4, 8.4, 0.1), (13.4, 2.6, 8.4, -0.1), (-22, 3, 8.4, 0.05)):
        pole_banner(x, y, t, 2.1, 4.8, violet, wood, ground(height, x, y) - 0.2, a, 0.13, int(x), 0.3, iron)
    for x, y in ((-4.6, -1.2), (4.7, -1.2), (-10, 0), (10.4, 0), (-17.6, 1)):
        bowl(x, y, ground(height, x, y) - 0.05, iron, int(x) + 30, 700, 1.0, VIOLET, "#b060ff", 1.8)
    for x, y, s, a in ((-3.0, -2.4, 0.6, 0.3), (3.2, -2.6, 0.7, -0.4), (7.8, -1.4, 0.7, 0.2), (-8.2, -1.6, 0.6, -0.2)):
        skull(x, y, ground(height, x, y) - 0.08, s, bone, dark, a, jaw=False)
    for x, y, h, k in ((-10.8, 8, 10, 3), (11.6, 9, 10, 5), (-27, 9, 11, 7), (20, 10, 11, 8), (-41, 10, 11, 9)):
        tree(x, y, h, bark, None, ground(height, x, y) - 0.2, k, 0.05, 0.5, levels=5, spread=0.95)
    grass(9000, (-52, 32), (-16, 12), 0.6, dry, height, 5, ((0, 3, 5.2),), 0.55, 0.034)
    boulders([(-32, -17, 2.6, -0.4), (17, -20, 2.2, -0.4)], stone, 9)
    panel((-7, -11, 13), (0, 2, 5), "#f0e4ff", 3600, 5)
    sun((0.2, 0.8, -0.4), "#d8c0f0", 1.8, 0.06)
    mist(8, 1.6, 5, "#9080b0", 0.5, 3)
    mist(1.5, 0.6, 2, "#8878a8", 0.4, 5)
    sparks((0, -1, 5), (10, 4, 3), 110, "#c8a0ff", 4, (0.013, 0.04), 3)
    return {"exposure": 0.15, "glow": 0.85, "shadows": (0.003, 0.0, 0.014), "left": 0.42}


@picture("RepEarthenRing")
def earthen_ring():
    shot(14, 45, 2.7, 0.22)
    fog("#6a8ab8", "#33407c", near=43, range=95, top=13, most=0.9, shine="#fff0d8", halo=0.4, tight=20)
    backdrop((0, "#c0a0c0"), (0.35, "#6a70b0"), (1, "#161c50"), clouds=("#d8b8d0", "#30386c", 0.55, 2.7), glow=((0.645, 0.45), "#ffe8e0", 0.5, 0.8), stars=1.0, seed=4.0)
    ambient("#7a88c0", "#6a5c58", 0.5)
    stone, lawn = matter("#201c26", "#55505e", "#a49ca6", scale=0.5, bump=1.0, detail=9), matter("#1c2016", "#46502e", "#828a4c", scale=0.35, bump=0.8)
    wood, paint, bone = timber("#241409", "#6a4424", "#a87444"), matter("#5a120c", "#a82a1c", "#d85a34", scale=1.5), matter("#8a7a5c", "#d6c8a0", "#fbf3d8", scale=1.2)
    height = lambda x, y: 0.9 * np.exp(-(x ** 2 + (y - 4) ** 2) / 90) + 1.6 * fbm(np.stack([x * 0.07, y * 0.07, 0 * x + 9], -1), 4) * np.clip((np.hypot(x, y - 4) - 8) / 12, 0, 1.4)
    land(height, lawn, (-76, 46), (-42, 130))
    flows = {"fire": ("#ff7a1c", "#ffb040"), "water": ("#30a8ff", "#90e0ff"), "air": ("#d8e8ff", "#ffffff"), "earth": ("#58d838", "#c0ff70")}
    signs = {"fire": [(0, 0.9), (0.42, 0.2), (0.3, -0.45), (0, -0.7), (-0.3, -0.45), (-0.42, 0.2), (-0.16, 0.25)], "water": [(0, 0.95), (0.42, -0.05), (0.42, -0.4), (0.2, -0.68), (-0.2, -0.68), (-0.42, -0.4), (-0.42, -0.05)],
             "air": [(-0.6, 0.3), (0.1, 0.62), (0.6, 0.3), (0.15, 0.3), (0.5, -0.1), (0.0, -0.1), (0.3, -0.62), (-0.35, 0.05), (-0.05, 0.08)], "earth": [(-0.55, -0.5), (0, 0.75), (0.55, -0.5), (0.2, -0.5), (0, 0.05), (-0.2, -0.5)]}
    for name, x, y, h, a, k in (("earth", -5.6, 2.0, 6.6, 0.08, 1), ("fire", -2.0, 4.6, 8.4, 0.02, 2), ("water", 2.0, 4.6, 8.2, -0.03, 3), ("air", 5.6, 2.0, 6.8, -0.08, 4)):
        low, high = flows[name]
        z = ground(height, x, y) - 0.4
        with group(x, y, z, -x * 0.05, lean=a):
            block(0, 0, 0, (2.3, 1.3, h), stone, 0.2, k, taper=0.62, cuts=16)
            plate([(p * 0.95, q * 0.95 + h * 0.6) for p, q in signs[name]][::-1], (), 0.1, lit(high, 7, low), 0.02, y=-0.6)
            ring = np.linspace(0, TAU, 40)
            tube(np.stack([0.9 * np.cos(ring), np.full(40, -0.58), h * 0.6 + 0.9 * np.sin(ring)], -1), 0.04, lit(high, 5, low), 6, caps=False)
        lamp(x, y - 2.2, z + h * 0.55, low, 520, 0.7)
        halo(x, y - 1.2, z + h * 0.6, 5.4, low, 0.4)
    # Each stone with its own element.
    fire(-2.0, 4.6, 8.0, 3.4, 2.2, 3, 260)
    crystals(-7.6, 1.0, 2.6, gem("#48d030", "#a0ff60", 1.4), 6, 0.4, 3)
    crystals(-4.0, 0.2, 1.4, gem("#48d030", "#a0ff60", 1.4), 5, 0.6, 4)
    for k in range(3):
        t = np.linspace(0, 1, 60)
        a = t * 9 + k * 2.1
        r = 0.5 + 0.9 * t
        tube(np.stack([5.4 + r * np.cos(a), 2.0 + r * np.sin(a), 6.4 + 3.6 * t], -1), 0.07 * np.sin(math.pi * t) + 0.01, lit("#e8f4ff", 3), 6, caps=False)
    skin(lambda u, v: (2.0 + (u - 0.5) * 1.1 * (1 + 0.8 * (1 - v)), 3.55 - 1.2 * (1 - v) ** 2, 1.2 + 4.2 * v), 16, 24, streaks(((0.0, "#1c5aa8"), (0.5, "#58b8f8"), (1.0, "#f0fcff")), 1.1, (1.6, 1.6, 0.4), torn=0.6))
    turned([(2.0, 0.9), (1.6, 1.02), (0.01, 1.03)], water("#1c6aa8", rough=0.05, waves=0.3, scale=2.0, shine=("#50c0ff", 0.4)), 40, 2.0, 1.6)
    # The circle around the fire of the shamans.
    for x, y, s, a in ((-9.4, -0.2, 1.5, 0.25), (9.6, -0.2, 1.5, -0.25), (-15, 2, 1.6, 0.2), (15.6, 3, 1.6, -0.2), (-23, 3, 1.7, 0.1)):
        totem(x, y, ground(height, x, y), s, wood, paint, bone, a, lit("#ffcf60", 6), True)
    for k in range(11):
        a = TAU * k / 11
        rock(1.0 * math.cos(a), 0.2 + 1.0 * math.sin(a), 0.75, (0.3, 0.3, 0.24), stone, k, 2, 5)
    fire(0, 0.2, 0.7, 2.0, 1.5, 5, 420)
    for x, y, h, w, a, k in ((-12.6, 7, 4.6, 1.6, 0.1, 5), (12.8, 8, 5.0, 1.7, -0.1, 6), (-19.6, 7, 5.0, 1.8, -0.06, 7), (-29, 7, 4.4, 1.7, 0.08, 8), (20, 8, 4.6, 1.7, 0.06, 9)):
        with group(x, y, ground(height, x, y) - 0.4, 0.2, lean=a):
            block(0, 0, 0, (w, w * 0.6, h), stone, 0.22, k, taper=0.7, cuts=12)
    for x, y, r, h, k in ((-230, 300, 120, 92, 3), (-120, 260, 80, 50, 5), (110, 250, 90, 74, 6), (30, 300, 80, 44, 8)):
        mount(x, y, r, h, matter("#2c2c50", "#50507c", "#8c88b0", scale=0.03, top=("#e8e4f4", 0.7)), -5, k)
    grass(10000, (-48, 30), (-15, 13), 0.55, foliage("#26301a", "#5c6c34", "#a4a860"), height, 5, ((0, 2, 3.4),), 0.4, 0.032)
    boulders([(-30, -17, 2.5, -0.4), (16, -20, 2.2, -0.4)], stone, 9)
    sun((0.1, 0.85, -0.4), "#ffd8d0", 1.8, 0.05)
    panel((-6, -11, 12), (0, 2, 4), "#e4e4ff", 2600, 5)
    sparks((0, 1, 6), (10, 4, 3), 140, "#ffd890", 4, (0.012, 0.036), 3)
    return {"exposure": 0.1, "glow": 0.9, "shadows": (0.0, 0.0, 0.014), "left": 0.42}


def goblin_house(x, y, z, size, wall_of, roof, wood, brass, light, turn=0.0, seed=0, snow=None):
    """A crooked house with a metal roof, pipes and a gear on it."""
    with group(x, y, z, turn, size):
        turned([(2.0, -0.6), (2.0, 0.2), (1.85, 1.6), (1.95, 3.0)], wall_of, 8, smooth=False)
        turned(curve([(2.5, 2.8), (2.2, 3.5), (1.5, 4.4), (0.7, 4.9), (0.2, 5.8)], 6), roof, 32, wobble=0.04, seed=seed)
        if snow:
            turned(curve([(2.42, 3.06), (2.1, 3.72), (1.42, 4.56), (0.66, 5.05), (0.05, 5.95)], 6), snow, 32, wobble=0.16, seed=seed + 1)
        for k in range(8):
            a = TAU * (k + 0.5) / 8
            tube([(1.9 * math.cos(a), 1.9 * math.sin(a), -0.4), (1.92 * math.cos(a), 1.92 * math.sin(a), 3.0)], 0.12, wood, 6)
        for h in (0.2, 1.55, 2.85):
            turned([(2.02, h), (2.08, h + 0.16)], brass, 8, smooth=False)
        plate(arch(1.0, 1.7), (), 0.1, wood, 0.02, 0, -1.86, 0)
        for a, h in ((-0.75, 1.7), (0.75, 1.7), (0.0, 2.05)):
            with group(1.85 * math.sin(a), -1.85 * math.cos(a), h, a):
                plate(circle(0.36), (), 0.12, light, 0.01)
                ring = np.linspace(0, TAU, 24)
                tube(np.stack([0.38 * np.cos(ring), np.full(24, -0.05), 0.38 * np.sin(ring)], -1), 0.07, brass, 7, caps=False)
                tube([(-0.36, -0.08, 0), (0.36, -0.08, 0)], 0.03, brass, 5)
        tube(curve([(1.2, 0.3, 3.4), (1.3, 0.3, 5.0), (1.5, 0.3, 5.4), (2.0, 0.3, 5.5)], 6), 0.2, brass, 12)
        lamp(0, -2.8, 1.6, "#ffb050", 130 * size, 0.4)


@picture("RepEverlook")
def everlook():
    shot(17, 54, 3.2, 0.22)
    fog("#a8c4e0", "#4c6494", near=50, range=110, top=16, most=0.93, shine="#fff4d8", halo=0.5, tight=22)
    backdrop((0, "#e8c8c0"), (0.3, "#b0b0d8"), (0.7, "#4c68a8"), (1, "#1c2c64"), clouds=("#f4dcd4", "#5c74a8", 0.5, 2.5), glow=((0.68, 0.32), "#fff0d0", 0.55, 0.9), stars=0.7, seed=5.0)
    ambient("#90a8d4", "#a8b8d0", 0.6)
    snow = matter("#8ca4c4", "#ccdcec", "#ffffff", scale=0.35, rough=0.6, bump=0.35, vary=0.05)
    cap = matter("#a8bcd4", "#e0eaf6", "#ffffff", scale=2.0, bump=0.2, vary=0.0)
    boards, wood, brass, iron = planks("#3a2210", "#8a5c30", "#c8945c", (2, 0.4), scale=0.8), timber(), metal("#4a2c10", "#a86c28", "#f4c068", rough=0.35, scale=0.5), metal()
    tin, warm = metal("#3a1c14", "#8c4a34", "#d08464", rough=0.5, scale=0.8), lit("#ffd070", 9, "#ff9428")
    height = lambda x, y: 0.12 * fbm(np.stack([x * 0.3, y * 0.3, 0 * x], -1), 4) + 3.4 * np.clip((np.hypot(x * 0.8, y - 5) - 11) / 14, 0, 1.2) * (0.6 + 0.6 * fbm(np.stack([x * 0.07, y * 0.07, 0 * x + 3], -1), 3))
    land(height, snow, (-90, 56), (-50, 140))
    # The tower with its great lantern.
    with group(0, 6, 0):
        turned([(4.4, -0.4), (4.4, 0.5), (4.0, 0.7), (0.01, 0.75)], masonry("#2c3038", "#5c646e", "#a0a8b0", (1.2, 0.6), scale=0.4, top=("#ffffff", 0.7)), 40)
        turned([(2.6, 0.6), (2.3, 3.0), (2.0, 7.4), (2.1, 8.4)], boards, 12, smooth=False)
        for k in range(12):
            a = TAU * k / 12
            tube([(2.62 * math.cos(a), 2.62 * math.sin(a), 0.6), (2.3 * math.cos(a), 2.3 * math.sin(a), 3.0), (2.05 * math.cos(a), 2.05 * math.sin(a), 8.3)], 0.12, wood, 6)
        for h, r in ((2.0, 2.42), (5.0, 2.2)):
            turned([(r, h), (r + 0.12, h + 0.06), (r + 0.12, h + 0.36), (r, h + 0.42)], brass, 40)
        turned([(2.0, 8.2), (3.1, 8.5), (3.1, 8.8), (2.9, 8.86), (0.01, 8.9)], wood, 40)
        for k in range(16):
            a = TAU * k / 16
            tube([(3.0 * math.cos(a), 3.0 * math.sin(a), 8.8), (3.0 * math.cos(a), 3.0 * math.sin(a), 9.7)], 0.06, brass, 6)
        ring = np.linspace(0, TAU, 40)
        tube(np.stack([3.0 * np.cos(ring), 3.0 * np.sin(ring), np.full(40, 9.7)], -1), 0.08, brass, 7, caps=False)
        turned([(1.35, 8.9), (1.35, 11.2)], lit("#ffe090", 7, "#ffa030"), 32)
        for k in range(8):
            a = TAU * k / 8
            tube([(1.42 * math.cos(a), 1.42 * math.sin(a), 8.9), (1.42 * math.cos(a), 1.42 * math.sin(a), 11.3)], 0.07, brass, 6)
        turned(curve([(2.4, 11.1), (2.0, 11.7), (1.2, 12.6), (0.3, 13.2), (0.08, 14.6)], 6), tin, 40)
        turned(curve([(2.3, 11.32), (1.92, 11.9), (1.12, 12.76), (0.04, 13.3)], 6), cap, 40, wobble=0.14, seed=3)
        gear(0, -2.55, 6.4, 1.35, 12, brass, 0.35, 0, 0.1, 5, iron)
        gear(1.7, -2.3, 5.1, 0.8, 9, iron, 0.3, 0, 0.2, 4, brass)
        plate(arch(1.7, 2.6), (), 0.14, wood, 0.03, 0, -2.6, 0.7)
        for a in (-0.6, 0.6):
            window(2.38 * math.sin(a), -2.38 * math.cos(a), 3.4, 0.7, 1.2, warm, brass, "round", a)
        lamp(0, -2.6, 10.2, "#ffc060", 2600, 1.0)
        halo(0, -1.6, 10.1, 9, "#ffd070", 0.45)
        lamp(0, -5, 2.4, "#ffb050", 520, 0.8)
    for x, y, s, a, k in ((-8.2, 5.4, 1.1, 0.15, 1), (8.6, 5.8, 1.15, -0.15, 2), (-15, 8, 1.25, 0.1, 3), (15.8, 9, 1.2, -0.1, 4), (-24, 9, 1.3, 0.1, 5), (23.6, 11, 1.2, 0, 6)):
        goblin_house(x, y, ground(height, x, y) - 0.1, s, boards, tin, wood, brass, warm, a, k, cap)
    for x, y in ((-4.6, 0.6), (4.8, 0.6), (-11.6, 1.6), (12, 1.8), (-19.4, 2.4)):
        z = ground(height, x, y)
        beam((x, y, z - 0.3), (x, y, z + 3.3), 0.09, wood)
        lantern(x, y - 0.2, z + 2.6, iron, warm, 320, 0.34)
        halo(x, y - 0.4, z + 2.9, 3.0, "#ffc860", 0.32)
    for x, y, s in ((-6.0, 1.4, 1.0), (6.2, 1.4, 0.9), (7.2, 2.0, 0.8), (-13.4, 2.4, 1.0)):
        crate(x, y, ground(height, x, y), s, boards, x, brass)
    forest([(-19, 13), (-12, 14, 1.2), (12, 15, 1.2), (20, 14), (-30, 12, 1.2), (28, 13, 1.3), (-35, 16, 1.4), *scatter(80, (-90, 56), (20, 70), 4, ((0, 20, 7),), (0.9, 1.6))], 8.5, timber("#120c0a", "#2c1f18", "#4a362a"), foliage("#0a1c26", "#173a42", "#2c5a5c"), 2, cap, 4, height)
    for x, y, r, h, k in ((-190, 280, 110, 110, 3), (150, 260, 100, 100, 5), (-80, 300, 80, 66, 8)):
        mount(x, y, r, h, matter("#2c3c5c", "#5c7098", "#9cb0d0", scale=0.04, top=("#ffffff", 0.8), detail=9), -5, k, 1.3)
    boulders([(-34, -18, 2.6, -0.4), (18, -22, 2.4, -0.4)], matter("#1c2434", "#3c4a60", "#74869c", scale=0.5, bump=1.0, top=("#f0f6fc", 0.6)), 9)
    sun((-0.35, 0.75, -0.35), "#ffe0c0", 2.0, 0.05)
    sun((0.5, -0.7, -0.5), "#d0e0ff", 1.5, 0.1)
    sparks((0, -8, 6), (18, 12, 5), 420, "#ffffff", 1.5, (0.016, 0.045), 6)
    return {"exposure": -0.05, "glow": 0.8, "shadows": (0.0, 0.0, 0.016), "left": 0.38}


@picture("RepGadgetzan")
def gadgetzan():
    shot(19, 60, 3.6, 0.22)
    fog("#f0c080", "#7c8cac", near=57, range=130, top=18, most=0.92, shine="#fff8d8", halo=0.5, tight=20)
    backdrop((0, "#ffe4a8"), (0.3, "#f0c890"), (0.6, "#88b4c8"), (1, "#2c68a4"), clouds=("#fff8dc", "#7cacc4", 0.42, 2.6), glow=((0.7, 0.5), "#fff8d0", 0.5, 0.8), seed=3.0)
    ambient("#90b8d8", "#c09860", 0.65)
    mud, dome = matter("#6a4a2c", "#b88c58", "#f0d09c", scale=0.35, bump=0.6), matter("#5a3018", "#a86434", "#e4a468", scale=0.5, rough=0.55, bump=0.4)
    sand, wood = matter("#7a5430", "#c89858", "#f4d494", scale=0.14, bump=0.5, stretch=(1, 2.4, 1)), timber("#2c190c", "#7a5230", "#b8885a")
    brass, tin, iron = metal("#4a2c10", "#a86c28", "#f4c068", rough=0.35, scale=0.5), metal("#2c3436", "#6c7a7c", "#b8c8c8", rough=0.45, scale=0.7), metal()
    warm, shade, red = lit("#ffd890", 5, "#ff9c38"), matter("#28180c", "#40280f"), cloth("#7a1c0c", "#d84c20", "#f8d880")
    height = lambda x, y: 0.25 * fbm(np.stack([x * 0.2, y * 0.3, 0 * x], -1), 4) + 3.2 * np.clip((np.hypot(x, y - 8) - 16) / 26, 0, 1.4) * (0.5 + 0.8 * fbm(np.stack([x * 0.03, y * 0.05, 0 * x + 3], -1), 3))
    land(height, sand, (-108, 66), (-58, 220))

    def domed(x, y, r, h, k, turn=0.0, z=0.0):
        with group(x, y, z, turn):
            turned([(r * 1.1, -0.6), (r * 1.06, 0.3), (r, h * 0.5), (r * 1.02, h)], mud, 44, wobble=0.02, seed=k)
            turned(curve([(r * 1.12, h - 0.1), (r * 1.1, h + 0.2), (r * 0.98, h + r * 0.42), (r * 0.62, h + r * 0.82), (0.16, h + r * 1.0), (0.08, h + r * 1.35)], 6), dome, 44)
            for j in range(10):
                a = TAU * j / 10
                tube([(r * 0.95 * math.cos(a), r * 0.95 * math.sin(a), h * 0.82), (r * 1.3 * math.cos(a), r * 1.3 * math.sin(a), h * 0.82)], 0.1, wood, 6)
            plate(arch(r * 0.62, h * 0.62), (), 0.2, shade, 0.03, 0, -r * 1.02, 0)
            plate(arch(r * 0.86, h * 0.74), [arch(r * 0.62, h * 0.62)], 0.4, brass, 0.04, 0, -r * 1.04, 0)
            for a in (-0.8, 0.8):
                window(r * 1.02 * math.sin(a), -r * 1.02 * math.cos(a), h * 0.4, r * 0.24, h * 0.3, warm, brass, "round", a)
    for x, y, r, h, k, a in ((-6.0, 7, 3.0, 4.2, 1, 0.1), (6.8, 8, 3.3, 4.6, 2, -0.1), (-15, 11, 3.8, 5.0, 3, 0.1), (16.6, 13, 4.0, 5.4, 4, -0.1), (-26, 12, 3.8, 5, 5, 0.1), (-37, 16, 4.4, 5.6, 6, 0), (28, 18, 4.4, 5.4, 7, 0), (-9, 21, 4.2, 7.4, 8, 0), (9, 24, 4.6, 8, 9, 0)):
        domed(x, y, r, h, k, a)
    # The water tower.
    with group(0, 4.4, 0):
        for a, b in ((-2.1, -1.6), (2.1, -1.6), (-2.1, 1.6), (2.1, 1.6)):
            beam((a * 1.15, b * 1.15, -0.4), (a * 0.82, b * 0.82, 8.0), 0.2, wood)
        for h, w in ((2.6, 2.2), (5.2, 1.98)):
            for b in (-1, 1):
                beam((-w, b * w * 0.76, h), (w, b * w * 0.76, h), 0.12, wood)
        for s in (-1, 1):
            beam((-s * 2.3, -1.8, 0.2), (s * 2.05, -1.6, 2.6), 0.08, wood)
            beam((-s * 2.1, -1.6, 2.8), (s * 1.9, -1.45, 5.2), 0.08, wood)
        turned([(3.0, 7.8), (3.0, 8.1), (0.01, 8.12)], wood, 36)
        turned([(2.55, 8.1), (2.62, 10.0), (2.55, 12.0)], planks("#3a2210", "#8a5c30", "#c8945c", (0.42, 5), scale=0.8), 40)
        for h in (8.5, 9.9, 11.4):
            turned([(2.6, h), (2.7, h + 0.04), (2.7, h + 0.24), (2.6, h + 0.28)], brass, 40)
        turned([(3.0, 11.9), (2.9, 12.1), (1.5, 13.2), (0.1, 14.0), (0.05, 15.0)], tin, 36)
        gear(0, -2.75, 10.0, 1.25, 12, brass, 0.3, 0, 0.1, 5, iron)
        tube(curve([(0, -1.6, 8.0), (0, -1.6, 4.0), (0.3, -2.0, 1.2), (1.6, -2.6, 0.9)], 7), 0.2, brass, 12)
        for k in range(9):
            tube([(-2.1, -2.0, 0.5 + 0.8 * k), (-1.5, -2.0, 0.5 + 0.8 * k)], 0.04, wood, 5)
        drape(0, -2.0, 7.7, 1.9, 2.9, red, 0.05, 2, 0.25)
    for x, y, t in ((-10.6, 3.4, 7.0), (11.4, 3.8, 7.0), (-20.8, 5, 7.0)):
        pole_banner(x, y, t, 1.7, 3.2, red, wood, 0, 0.1, 0.18, int(x), 0.25, brass)
    # The market: awnings, crates and barrels.
    for x, y, w, k in ((-10.4, 1.0, 3.6, 1), (10.4, 1.0, 3.8, 2), (-19, 2, 4.2, 3), (-29, 2, 4, 4), (19.6, 3, 4, 5)):
        z = ground(height, x, y)
        for a in (-w / 2, w / 2):
            beam((x + a, y - 1.0, z - 0.3), (x + a, y - 1.0, z + 2.4), 0.08, wood)
            beam((x + a, y + 1.0, z - 0.3), (x + a, y + 1.0, z + 3.0), 0.08, wood)
        colors = matter("#7a1c0c", "#d84c20", "#f49050", scale=1.0), matter("#a89468", "#ecdcb0", "#fffbe8", scale=1.0)
        for j in range(8):
            a = x - w / 2 + w * (j + 0.5) / 8
            skin(lambda u, v, a=a: (a + (u - 0.5) * w / 8, y - 1.5 + 2.7 * v, z + 2.2 + 0.95 * v - 0.16 * np.sin(v * math.pi)), 2, 8, colors[j % 2])
        block(x, y, z, (w * 0.9, 1.0, 0.95), wood, bevel=0.03)
        pick, fruit = dice(k), (matter("#d8a028", "#f0c050"), matter("#b03018", "#e06030"))
        for j in range(9):
            sphere(x - w * 0.36 + j * w * 0.09, y - 0.25 + pick.uniform(-0.1, 0.2), z + 1.08, 0.16, fruit[j % 2], 2)
    for x, y, s in ((-4.4, 1.2, 1.1), (-5.6, 1.8, 0.9), (4.6, 1.4, 1.0), (14.4, 2, 1.1)):
        crate(x, y, 0, s, wood, x, brass)
    for x, y in ((5.8, 1.8), (6.8, 1.2), (-14.6, 1.6)):
        barrel(x, y, 0, 0.5, 1.25, wood, iron)
    wall(-52, 26, 60, 6.5, mud, 2, seed=2)
    wall(44, 28, 50, 6.5, mud, 2, seed=4)
    for x, y, r, h, k in ((-160, 330, 80, 46, 3), (130, 320, 90, 58, 5)):
        mount(x, y, r, h, matter("#8a6a54", "#b89070", "#e4bc90", scale=0.03), -5, k, 0.9, flat=0.55)
    boulders([(-38, -21, 2.8, -0.4), (20, -26, 2.6, -0.4)], mud, 9)
    sun((0.45, -0.6, -0.62), "#fff0cc", 3.6, 0.03)
    sun((-0.4, 0.7, -0.4), "#ffd8a0", 1.4, 0.1)
    return {"exposure": -0.2, "glow": 0.65, "shadows": (0.006, 0.0, 0.008), "left": 0.36}


def centaur_camp(shades, height, seed):
    """What the two tribes of centaurs share: hides, bones, stones with a hoof on them."""
    dark, hide, band = shades
    wood, bone, iron = timber("#20120a", "#583820", "#94683c"), matter("#8a7a5c", "#d6c8a0", "#fbf3d8", scale=1.2), metal()
    for x, y, r, h, k in ((-9.6, 8, 3.0, 5.6, 1), (10.4, 9, 3.2, 6.0, 2), (-18.6, 9, 3.4, 6.4, 3), (19.6, 10, 3.2, 6.0, 4), (-29, 9, 3.4, 6.2, 5), (-40, 11, 3.6, 6.4, 6)):
        tent(x, y, r, h, hide, wood, ground(height, x, y) - 0.1, 0.16 * (-1) ** k, k + seed, 640, band)
    for x, y, k in ((-14, 2, 1), (14.6, 3, 2), (-23.4, 3, 3)):
        z = ground(height, x, y)
        beam((x - 0.9, y, z - 0.2), (x + 0.9, y, z + 2.8), 0.07, wood)
        beam((x + 0.9, y, z - 0.2), (x - 0.9, y, z + 2.8), 0.07, wood)
        skull(x, y - 0.1, z + 2.1, 0.7, bone, matter("#080503"), 0, jaw=False)
    return wood, bone, iron, dark


def horse_skull(x, y, z, size, bone, dark, turn=0.0):
    """The skull of a horse that faces the camera."""
    with group(x, y, z, turn, size):
        sculpt([("ball", (0, 0, 0), (0.42, 0.4, 0.38)), ("bone", (0, -0.15, -0.15), (0, -0.5, -1.35), 0.33, 0.19), ("ball", (-0.34, -0.2, -0.08), (0.17, 0.22, 0.22)), ("ball", (0.34, -0.2, -0.08), (0.17, 0.22, 0.22)), ("ball", (0, -0.55, -1.45), (0.23, 0.2, 0.16)),
                ("cut", (-0.36, -0.36, -0.1), (0.13, 0.16, 0.14)), ("cut", (0.36, -0.36, -0.1), (0.13, 0.16, 0.14)), ("cut", (-0.09, -0.74, -1.36), (0.06, 0.12, 0.13)), ("cut", (0.09, -0.74, -1.36), (0.06, 0.12, 0.13))], bone, 0.03, 0.09)
        for s in (-1, 1):
            sphere(s * 0.33, -0.26, -0.1, 0.1, dark, 2)


def hoof(size):
    """The outline of a hoof print."""
    outer = [(math.sin(a) * 0.78, math.cos(a) * 0.95) for a in np.linspace(-2.45, 2.45, 26)]
    inner = [(math.sin(a) * 0.42, math.cos(a) * 0.56 - 0.02) for a in np.linspace(2.3, -2.3, 22)]
    return [(p * size, q * size) for p, q in outer + inner][::-1]


@picture("RepGelkis")
def gelkis():
    shot(14, 45, 2.7, 0.22)
    fog("#d8c088", "#64789c", near=43, range=100, top=13, most=0.91, shine="#fff4c8", halo=0.5, tight=20)
    backdrop((0, "#ffe8a8"), (0.35, "#d8c8a0"), (0.65, "#7ca4b8"), (1, "#28588c"), clouds=("#fff4c8", "#6c98ac", 0.55, 2.7), glow=((0.66, 0.4), "#fff8c8", 0.55, 0.9), seed=7.0)
    ambient("#90b0cc", "#a08c58", 0.6)
    stone, lawn = matter("#38302a", "#80705c", "#c8b89c", scale=0.4, bump=1.0, detail=9), matter("#5a4a28", "#9c8648", "#d8c474", scale=0.3, bump=0.8)
    teal, hide = matter("#0c4448", "#2c8c8c", "#80d8c8", scale=1.4, bump=0.4), matter("#5a4428", "#a88858", "#ecd098", scale=0.9, bump=0.6)
    height = lambda x, y: 0.7 * np.exp(-(x ** 2 + (y - 4) ** 2) / 40) + 1.8 * fbm(np.stack([x * 0.06, y * 0.06, 0 * x + 2], -1), 4) * np.clip((np.hypot(x, y - 4) - 8) / 12, 0, 1.4)
    land(height, lawn, (-78, 48), (-42, 150))
    wood, bone, iron, dark = centaur_camp((matter("#080503"), hide, teal), height, 1)
    # Three stones, the tallest with the hoof of the tribe.
    for x, y, h, w, a, k, s in ((0, 4, 8.6, 3.2, 0.02, 2, 1.35), (-3.6, 3, 5.6, 2.2, 0.1, 3, 0.0), (3.7, 3, 6.0, 2.2, -0.1, 4, 0.0)):
        with group(x, y, ground(height, x, y) - 0.4, -x * 0.05, lean=a):
            block(0, 0, 0, (w, w * 0.55, h), stone, 0.24, k, taper=0.74, cuts=16)
            if s:
                plate([(p, q + h * 0.62) for p, q in hoof(s)], (), 0.14, teal, 0.03, y=-0.86)
            else:
                for j in range(3):
                    plate([(p, q + h * (0.4 + 0.17 * j)) for p, q in hoof(0.34)], (), 0.12, teal, 0.02, y=-0.6)
    beam((-2.1, 2.2, -0.2), (-2.1, 2.2, 5.0), 0.1, wood)
    beam((2.2, 2.2, -0.2), (2.2, 2.2, 5.2), 0.1, wood)
    horse_skull(-2.1, 2.0, 5.2, 1.05, bone, dark, 0.15)
    horse_skull(2.2, 2.0, 5.4, 1.05, bone, dark, -0.15)
    for s in (-1, 1):
        for j in range(3):
            plate([(-0.09, 0), (0.09, 0), (0.12, -0.9), (0, -1.3), (-0.12, -0.9)], (), 0.03, (teal, bone, teal)[j], 0.005, s * 2.15 + (j - 1) * 0.26, 1.95, 4.3)
    for x, y, t, a in ((-6.6, 1.6, 7.0, 0.1), (6.9, 1.8, 7.0, -0.1), (-16.8, 4, 7, 0.1)):
        pole_banner(x, y, t, 1.6, 3.2, cloth("#0c3c40", "#2c9090", "#f0e0a8"), wood, ground(height, x, y) - 0.2, a, 0.2, int(x), 0.3, bone)
    for k in range(9):
        a = TAU * k / 9
        rock(0.9 * math.cos(a), -0.6 + 0.9 * math.sin(a), ground(height, 0, -0.6), (0.28, 0.28, 0.22), stone, k, 2, 5)
    fire(0, -0.6, 0.5, 1.7, 1.2, 5, 320)
    grass(17000, (-50, 30), (-16, 14), 0.75, foliage("#6a5a24", "#b8a048", "#f0dc88"), height, 5, ((0, 2, 3.2),), 0.6, 0.034)
    for x, y, r, h, k in ((-170, 270, 90, 50, 3), (120, 260, 90, 60, 5), (-60, 290, 70, 34, 8)):
        mount(x, y, r, h, matter("#6a6c6c", "#948c7c", "#ccb894", scale=0.03), -5, k, 0.9, flat=0.6)
    for x, y, h, k in ((-13, 14, 9, 1), (15, 16, 9, 2), (-34, 16, 10, 3)):
        tree(x, y, h, wood, foliage("#4a5418", "#8c9430", "#d0cc60"), ground(height, x, y), k, 0.04, 0.3, 0.36, 3600, 0.34, spread=1.0, start=0.55, flat=0.3)
    boulders([(-30, -17, 2.4, -0.4), (16, -20, 2.0, -0.4)], stone, 9)
    sun((0.5, -0.6, -0.55), "#fff0c4", 3.0, 0.03)
    sun((-0.2, 0.8, -0.4), "#ffe8b0", 1.4, 0.1)
    sparks((0, 0, 4), (12, 4, 3), 60, "#fff8c0", 2, (0.012, 0.03), 3)
    return {"exposure": -0.05, "glow": 0.7, "shadows": (0.004, 0.002, 0.008), "left": 0.38}


@picture("RepMagram")
def magram():
    shot(14, 45, 2.7, 0.22)
    fog("#c87858", "#4c3c64", near=43, range=100, top=13, most=0.91, shine="#ffd0a0", halo=0.5, tight=20)
    backdrop((0, "#ffa868"), (0.3, "#d86c58"), (0.65, "#70406c"), (1, "#20204c"), clouds=("#ffb880", "#4c3058", 0.6, 2.7), glow=((0.64, 0.32), "#ffd898", 0.55, 1.1), disc=((0.645, 0.4), "#ffe8b8", 0.3, 1.6), stars=0.6, seed=2.0)
    ambient("#8078a8", "#a0604c", 0.5)
    stone, lawn = matter("#2c1c18", "#6c4838", "#b48468", scale=0.4, bump=1.0, detail=9), matter("#3a2014", "#7c4a2c", "#b87c4c", scale=0.3, bump=0.8)
    red, hide = matter("#5a0c08", "#b8241a", "#f06040", scale=1.4, bump=0.4), matter("#3c2214", "#80502c", "#c48c58", scale=0.9, bump=0.6)
    height = lambda x, y: 1.5 * np.exp(-(x ** 2 + (y - 5) ** 2) / 46) + 1.8 * fbm(np.stack([x * 0.06, y * 0.06, 0 * x + 5], -1), 4) * np.clip((np.hypot(x, y - 4) - 8) / 12, 0, 1.4)
    land(height, lawn, (-78, 48), (-42, 150))
    wood, bone, iron, dark = centaur_camp((matter("#080403"), hide, red), height, 5)
    # The war stake of the tribe: skull, horns, spears and red cloth.
    with group(0, 4.6, 1.1):
        for k in range(16):
            a = TAU * k / 16
            rock(1.9 * math.cos(a), 1.5 * math.sin(a), 0, (0.62, 0.56, 0.5), stone, k, 3, 6)
        beam((0, 0, -0.4), (0, 0, 9.2), 0.3, wood)
        beam((-2.6, -0.1, 7.0), (2.6, -0.1, 7.0), 0.2, wood)
        horse_skull(0, -0.5, 8.0, 2.1, bone, lit("#ff9030", 8))
        for s in (-1, 1):
            horn(s * 0.7, -0.2, 8.3, 3.0, 0.3, bone, s * 0.75, 0, 0.44)
            drape(s * 1.7, -0.3, 6.95, 1.5, 4.2, cloth("#4a0a08", "#b8241a", "#f0c080"), 0.1 * s, s, 0.34)
            with group(0, 0.3, 1.2, lean=s * 0.62):
                tube([(0, 0, 0), (0, 0, 7.6)], 0.09, wood, 7)
                plate([(-0.34, 7.4), (0, 9.2), (0.34, 7.4), (0, 7.0)], (), 0.1, iron, 0.03)
                for j in range(3):
                    tube([(0, 0, 7.1), (0.5 * (j - 1), -0.2, 6.0)], [0.07, 0.02], red, 5)
        for j in range(3):
            skull((j - 1) * 1.15, -1.6, 0.2, 0.75, bone, dark, (j - 1) * -0.3, jaw=False)
    for x, y in ((-3.9, 0.6), (4.0, 0.6), (-11, 1), (11.4, 1.4)):
        bowl(x, y, ground(height, x, y) - 0.05, stone, int(x) + 30, 640, 0.95)
    for x, y, t, a in ((-6.6, 2.4, 7.4, 0.1), (6.8, 2.6, 7.4, -0.1), (-16.6, 4, 7, 0.1), (17, 5, 7, -0.1)):
        pole_banner(x, y, t, 1.7, 3.8, cloth("#4a0a08", "#b8241a", "#f0c080"), wood, ground(height, x, y) - 0.2, a, 0.2, int(x), 0.3, iron)
    for x, y, h, w, a, k in ((-8.0, 4, 4.4, 1.7, 0.1, 5), (8.6, 5, 4.8, 1.8, -0.1, 6), (-22, 6, 5.0, 1.9, 0.05, 7)):
        with group(x, y, ground(height, x, y) - 0.4, lean=a):
            block(0, 0, 0, (w, w * 0.55, h), stone, 0.24, k, taper=0.72, cuts=12)
            plate([(p, q + h * 0.6) for p, q in hoof(0.55)], (), 0.12, red, 0.02, y=-0.5)
    grass(15000, (-50, 30), (-16, 14), 0.65, foliage("#4a2814", "#94582c", "#d89858"), height, 5, ((0, 3, 3.4),), 0.6, 0.034)
    for x, y, r, h, k in ((-170, 270, 90, 60, 3), (130, 260, 90, 52, 5), (-60, 290, 70, 44, 8), (50, 300, 60, 40, 9)):
        mount(x, y, r, h, matter("#4c3048", "#844c50", "#c07c60", scale=0.03), -5, k, 0.9, flat=0.6)
    boulders([(-30, -17, 2.4, -0.4), (16, -20, 2.0, -0.4)], stone, 9)
    sun((0.0, 0.85, -0.3), "#ffb070", 2.6, 0.05)
    panel((-6, -11, 10), (0, 3, 5), "#ffd8c0", 2600, 5)
    sparks((0, 0, 4), (12, 4, 3), 130, "#ffa040", 5, (0.012, 0.036), 3)
    return {"exposure": 0.05, "glow": 0.85, "shadows": (0.006, 0.0, 0.014), "left": 0.42}


@picture("RepHyjal")
def hyjal_guard():
    shot(11, 35, 2.1, 0.22)
    fog("#8a5a54", "#33365c", near=33, range=72, top=10, most=0.91, shine="#ffe0a8", halo=0.45, tight=20)
    backdrop((0, "#e08858"), (0.3, "#8c5468"), (0.7, "#343860"), (1, "#141838"), clouds=("#f0a070", "#2c2444", 0.64, 2.5), glow=((0.66, 0.26), "#ffc070", 0.6, 1.0), stars=0.6, seed=8.0)
    ambient("#707ca8", "#6a5a54", 0.45)
    char = matter("#060505", "#1c1614", "#3c302a", scale=0.8, bump=1.0, stretch=(1, 1, 0.3), glow=("#ff6a1c", 5.0, 0.2))
    ash = matter("#14100f", "#3a302c", "#6c5c54", scale=0.4, bump=0.9, glow=("#ff5a14", 3.5, 0.13))
    stone, leaves = matter("#16141a", "#3c3a42", "#7c7880", scale=0.4, bump=1.0, detail=9), foliage("#1c6428", "#58c840", "#e0ff90")
    stem, shine = matter("#3c4c1c", "#80a040", "#d0ec80", scale=1.4, bump=0.4), lit("#e8ffa0", 9, "#80ff40")
    height = lambda x, y: 0.9 * np.exp(-(x ** 2 + (y - 0.8) ** 2) / 5) + 1.3 * fbm(np.stack([x * 0.08, y * 0.08, 0 * x + 3], -1), 4) * np.clip((np.hypot(x, y) - 5) / 9, 0, 1.4) + 0.1 * fbm(np.stack([x * 0.7, y * 0.7, 0 * x], -1), 4)
    land(height, ash, (-60, 36), (-33, 110))
    # The seed of the new world tree has opened.
    with group(0, 0.8, 0.86):
        for k in range(5):
            a = TAU * k / 5 + 0.4
            petal = curve([(0.25 * math.cos(a), 0.25 * math.sin(a), 0.0), (0.95 * math.cos(a), 0.95 * math.sin(a), 0.35), (1.2 * math.cos(a), 1.2 * math.sin(a), 1.0), (0.98 * math.cos(a), 0.98 * math.sin(a), 1.6)], 6)
            tube(petal, [0.3, 0.48, 0.34, 0.03], matter("#2c1c0e", "#7a5428", "#c89c58", scale=1.2, bump=0.7), 12, 0.1, k, flat=0.45)
        sphere(0, 0, 0.62, 0.44, shine, 3)
        trunk = curve([(0, 0, 0.5), (0.18, 0.05, 1.7), (-0.14, 0, 2.8), (0.12, 0, 3.9), (0.02, 0, 5.0)], 8)
        tube(trunk, [0.24, 0.19, 0.14, 0.09, 0.03], stem, 12, 0.12, 2)
        for k, (at, a, long, up) in enumerate(((10, 0.3, 1.5, 0.7), (13, 3.4, 1.7, 0.8), (17, 0.0, 1.4, 0.8), (20, 2.9, 1.5, 0.9), (24, 0.6, 1.2, 0.9), (26, 3.7, 1.1, 0.9), (15, 4.7, 1.2, 0.7), (22, 4.4, 1.0, 0.8))):
            start = trunk[at]
            tip = start + np.array([long * math.cos(a), long * 0.6 * math.sin(a), up])
            branch = curve([start, (start + tip) / 2 + (0, 0, 0.16), tip], 6)
            tube(branch, [0.075, 0.05, 0.015], stem, 7)
            bush([tuple(p) for p in branch[4:]], leaves, 0.34, 26, 0.26, k)
        bush([(0.02, 0, 5.0), (0, 0, 4.7)], leaves, 0.4, 70, 0.26, 9)
        for k in range(3):
            t = np.linspace(0, 1, 50)
            a = t * 8 + k * 2.1
            tube(np.stack([(1.0 + 0.5 * np.sin(t * 5)) * np.cos(a), (1.0 + 0.5 * np.sin(t * 5)) * np.sin(a), 0.6 + 5.0 * t], -1), 0.035 * np.sin(math.pi * t) + 0.004, shine, 5, caps=False)
    lamp(0, -0.6, 3.2, "#c0ff70", 900, 0.9)
    lamp(0, 2.4, 5.6, "#d0ff90", 420, 0.9)
    halo(0, 0.4, 3.9, 9.5, "#c0ff80", 0.42)
    # Green comes back around it.
    grass(6500, (-5, 5), (-3.6, 4.6), 0.5, foliage("#285c18", "#6cb838", "#e0ff90"), height, 5, ((0, 0.8, 1.1),), 0.3, 0.026)
    pick = dice(4)
    for k in range(40):
        a, far = pick.uniform(0, TAU), pick.uniform(1.4, 4.2)
        x, y = far * math.cos(a), 0.8 + far * 0.8 * math.sin(a)
        sphere(x, y, ground(height, x, y) + pick.uniform(0.2, 0.45), 0.055, lit(("#ffe0ff", "#fffff0", "#c0f0ff")[k % 3], 1.6), 1)
    for x, y, h, k in ((-6.6, 4, 8.4, 3), (6.8, 5, 9, 5), (-10.6, 5, 9.4, 7), (11.4, 6, 9.4, 8), (-15.5, 4, 9.8, 9), (-21, 6, 9.6, 2), (-27, 5, 10, 4), (16.6, 7, 10, 6), (3.6, 13, 9.4, 11), (-4.6, 14, 10, 12)):
        tree(x, y, h, char, None, ground(height, x, y) - 0.2, k, 0.05, 0.3, levels=4, spread=0.75)
    for x, y, h, k in ((-4.4, 1.6, 1.0, 1), (4.9, 1.4, 1.3, 2), (-8.4, 0.4, 0.9, 3), (8.8, 0.8, 1.1, 4), (-13, 0.4, 1.2, 5)):
        turned([(0.62, -0.2), (0.46, 0.2), (0.4, h * 0.8), (0.24, h), (0.01, h - 0.1)], char, 16, x, y, ground(height, x, y), wobble=0.3, seed=k)
    for x, y, t, k in ((-9.6, 3.4, 1.6, 2), (9.8, 4, 1.8, 3), (-18, 3, 1.8, 4), (-24, 4, 1.8, 5)):
        fire(x, y, ground(height, x, y) - 0.1, t, t * 0.8, k, 260)
    for x, y, r, h, k in ((-120, 190, 60, 46, 3), (90, 180, 60, 52, 5), (-40, 210, 50, 32, 8)):
        mount(x, y, r, h, matter("#2c2438", "#4c3c50", "#806470", scale=0.04), -4, k)
    boulders([(-23, -13, 2.0, -0.3), (12.4, -15, 1.7, -0.3), (-5.6, -1.2, 0.5), (6.0, -1.6, 0.6)], stone, 9)
    smoke(-14, 14, 2, 16, 11, "#3c3040", 0.5, 2, 0.1)
    smoke(13, 16, 2, 16, 12, "#3c3040", 0.5, 5, 0.1)
    sun((-0.2, 0.8, -0.3), "#ffa060", 1.8, 0.06)
    panel((-5, -9, 8), (0, 1, 3), "#fff4d8", 900, 4)
    sparks((0, 0, 3.4), (4, 2.4, 2), 130, "#e0ff90", 6, (0.01, 0.03), 3)
    sparks((-6, 2, 4), (10, 5, 3), 90, "#ff9040", 5, (0.01, 0.028), 5)
    return {"exposure": 0.25, "glow": 0.9, "shadows": (0.003, 0.0, 0.012), "left": 0.42}


@picture("RepNightclaw")
def nightclaw():
    shot(11, 35, 2.1, 0.2)
    fog("#4c84a0", "#26305c", near=34, range=76, top=10, most=0.91, shine="#d8f4ff", halo=0.45, tight=22)
    backdrop((0, "#6aa0b8"), (0.35, "#38608c"), (1, "#0c1538"), clouds=("#84b0c8", "#182448", 0.55, 2.5), glow=((0.6, 0.66), "#d0ecff", 0.5, 0.75), disc=((0.585, 0.72), "#f4fbf0", 0.24, 1.15), stars=1.0, seed=6.0)
    ambient("#5c84b0", "#2f4c5c", 0.5)
    stone = matter("#12161e", "#39424e", "#7a8894", scale=0.5, bump=1.0, detail=9, top=("#3c6440", 0.45))
    lawn, bark = matter("#0c1812", "#20402a", "#48704a", scale=0.4, bump=0.8), matter("#100c0c", "#30282a", "#605450", scale=0.8, stretch=(1, 1, 0.3), bump=1.0, top=("#3c6440", 0.35))
    leaves, claw = foliage("#0c2424", "#1f5450", "#68a890"), lit("#a8ffe8", 10, "#28d0b0")
    height = rolling(0.22, 1.6, 7, 10, 6, 0.3)
    land(height, lawn, (-60, 36), (-33, 80))
    # The stone that the great cat has marked.
    with group(0, 2.2, 0.1, 0.1):
        rock(0.2, 0.6, 3.2, (3.5, 1.9, 4.6), stone, 24, 5, 13, 0.05, 0.2)
        rock(-2.6, 0.4, 0.5, (1.9, 1.5, 1.4), stone, 9, 5, 12, 0.08, 0.6)
        rock(2.9, 0.2, 0.4, (1.7, 1.4, 1.2), stone, 14, 5, 12, 0.08, 0.1)
        for k in range(4):
            x = -1.5 + 0.92 * k
            path = curve([(x + 1.35, -1.62, 6.6 - 0.16 * abs(k - 1.4)), (x + 0.95, -1.74, 5.2), (x + 0.42, -1.74, 3.7), (x - 0.3, -1.66, 2.3 + 0.2 * abs(k - 1.6))], 9)
            tube(path, np.sin(np.linspace(0.08, math.pi - 0.04, len(path))) * 0.2 + 0.012, claw, 8, 0.12, k)
        lamp(0, -3.6, 4.4, "#50ffd8", 520, 0.9)
        halo(0, -1.9, 4.5, 6.6, "#60ffe0", 0.32)
    # A cat of the night on the rock beside it.
    coat_of, hair = matter("#0c0e1c", "#22283f", "#4c587c", scale=1.2, bump=0.3, vary=0.0), matter("#101426", "#2c3452", "#6c7ca8", scale=1.2, bump=0.0, vary=0.0)
    rock(-6.4, 1.8, 0.7, (2.9, 1.9, 1.5), stone, 31, 5, 13, 0.06, 0.1)
    parts = [("bone", (0.9, 0, 1.24), (-0.6, 0, 1.3), 0.36, 0.38), ("ball", (-0.8, 0, 1.22), (0.42, 0.34, 0.42)), ("ball", (0.98, 0, 1.18), (0.42, 0.34, 0.42)), ("bone", (-0.85, 0, 1.4), (-1.34, -0.04, 1.62), 0.3, 0.25), ("ball", (-1.44, -0.06, 1.68), (0.29, 0.27, 0.26)),
             ("bone", (-1.52, -0.1, 1.6), (-1.76, -0.14, 1.54), 0.16, 0.12), ("bone", (1.2, 0, 1.3), (1.9, 0.1, 1.0), 0.11, 0.09), ("bone", (1.9, 0.1, 1.0), (2.5, 0.0, 1.35), 0.09, 0.08), ("bone", (2.5, 0, 1.35), (2.7, -0.1, 1.9), 0.08, 0.03)]
    for s in (-1, 1):
        parts += [("bone", (-0.82, s * 0.2, 1.1), (-0.9 - 0.14 * s, s * 0.2, 0.5), 0.2, 0.12), ("bone", (-0.9 - 0.14 * s, s * 0.2, 0.5), (-0.86 - 0.14 * s, s * 0.2, 0.08), 0.12, 0.09), ("ball", (-0.98 - 0.14 * s, s * 0.2, 0.08), (0.19, 0.12, 0.08)),
                  ("bone", (1.0, s * 0.2, 1.05), (0.86 + 0.16 * s, s * 0.22, 0.6), 0.27, 0.13), ("bone", (0.86 + 0.16 * s, s * 0.22, 0.6), (1.12 + 0.16 * s, s * 0.22, 0.34), 0.12, 0.09), ("bone", (1.12 + 0.16 * s, s * 0.22, 0.34), (1.04 + 0.16 * s, s * 0.22, 0.08), 0.09, 0.08), ("ball", (0.92 + 0.16 * s, s * 0.22, 0.08), (0.19, 0.12, 0.08)),
                  ("bone", (-1.4, -0.06 + s * 0.17, 1.84), (-1.36, -0.06 + s * 0.22, 2.08), 0.09, 0.03)]
    sculpt(parts, coat_of, 0.034, 0.09, None, -6.3, 1.2, 1.9, 0.3, 1.3, fur={"material": hair, "count": 15000, "long": 0.07, "flow": (0.9, 0, -0.35), "wide": 0.012, "lift": 0.3})
    with group(-6.3, 1.2, 1.9, 0.3, 1.3):
        for s in (-1, 1):
            sphere(-1.64, -0.1 + s * 0.13, 1.72, 0.048, lit("#ffe860", 14), 2)
    for x, y, h, k in ((-10.4, 7, 11.5, 1), (7.4, 7, 11.5, 2), (-4.4, 11, 12, 3), (12.4, 8, 12, 4), (-16, 7, 12, 5), (-22, 9, 12, 6), (-29, 8, 12, 7), (3.4, 13, 12.5, 8), (18, 10, 12, 9)):
        tree(x, y, h, bark, leaves, ground(height, x, y) - 0.2, k, 0.075, 0.4, 0.5, 5200, 0.34, spread=0.8, roots=8)
    for x, y, h, r in ((-3.4, -0.6, 0.6, 0.36), (3.7, -0.4, 0.8, 0.46), (4.5, -0.8, 0.5, 0.3), (-9.6, 0, 0.8, 0.5), (-13.4, 0.6, 1.0, 0.6), (8.4, 0.6, 0.9, 0.5)):
        mushroom(x, y, h, r, lit("#4fd0e8", 1.1, "#0f4a6a"), bark, ground(height, x, y) - 0.05, int(x), 0.1, h * 40, "#70e0ff")
    grass(13000, (-38, 24), (-12, 10), 0.5, foliage("#0f2a24", "#2c6450", "#80b894"), height, 5, ((0, 2.2, 3.2),), 0.35, 0.026)
    bush([(x, y, ground(height, x, y) + 0.2) for x, y in scatter_xy(26, (-34, 20), (2, 10), 8, ((0, 2, 5), (-6.3, 2, 3.4)))], leaves, 0.9, 240, 0.26, 2)
    boulders([(-23, -13, 2.0, -0.3), (12.4, -15, 1.7, -0.3)], stone, 9)
    sun((0.32, 0.75, -0.5), "#c8e4ff", 2.2, 0.04)
    sun((-0.5, -0.7, -0.5), "#a8c8f0", 1.1, 0.08)
    ray(-3.6, 8, 14, 5.5, 14, "#c8e8ff", 0.2, 0.22, 2)
    mist(6, 1.0, 3.4, "#6ca0b8", 0.45, 3)
    sparks((-1, 0, 3), (7, 3, 2), 110, "#a0ffe8", 5, (0.009, 0.026), 3)
    return {"exposure": 0.35, "glow": 0.9, "shadows": (0.0, 0.002, 0.014), "left": 0.42}


@picture("RepPowderfuse")
def powderfuse():
    shot(9, 29, 1.8, 0.2)
    fog("#a87848", "#4c4058", near=28, range=60, top=8, most=0.88, shine="#ffe0a0", halo=0.45, tight=20)
    backdrop((0, "#f0b070"), (0.35, "#b07858"), (1, "#3c3858"), clouds=("#ffcc88", "#5c4654", 0.5, 2.4), glow=((0.62, 0.45), "#ffe0a0", 0.6, 0.8), seed=5.0)
    ambient("#98a0c0", "#a07048", 0.6)
    iron, brass = matter("#0c0d10", "#24272e", "#5c646c", scale=0.7, metal=0.85, rough=0.32, bump=0.25, worn=0.3), metal("#4a2c10", "#a86c28", "#f4c068", rough=0.3, scale=0.5)
    wood, dark = planks("#3a2010", "#8a5830", "#c8905c", (1.4, 0.3), scale=1.0), timber("#20130a", "#573a20", "#906638")
    red, paper, cord = matter("#5a0e08", "#c02c18", "#f06848", scale=1.4, bump=0.3), matter("#a08c64", "#e8d8b0", "#fffaea", scale=1.2, bump=0.15), matter("#6a5430", "#b89c64", "#ecd8a0", scale=3.0)
    dirt, warm = matter("#2c1a0e", "#684628", "#a87c4c", scale=0.5, bump=0.9), lit("#ffd070", 9, "#ff9428")
    height = lambda x, y: 0.12 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 1.6 * np.clip((np.hypot(x, y) - 8) / 12, 0, 1.3) * (0.4 + 0.8 * fbm(np.stack([x * 0.1, y * 0.1, 0 * x + 3], -1), 3))
    land(height, dirt, (-48, 30), (-27, 70))
    # The great bomb with its fuse lit.
    with group(0, 0.6, 0):
        for s in (-1, 1):
            beam((s * 2.0, -1.2, 0.18), (s * 2.0, 1.4, 0.18), 0.22, dark)
            block(s * 1.62, 0, 0.1, (0.7, 1.9, 0.62), dark, bevel=0.05)
        sphere(0, 0, 2.7, 2.42, iron, 5)
        with group(0, 0, 2.7, lean=0.42):
            ring = np.linspace(0, TAU, 60)
            tube(np.stack([2.46 * np.cos(ring), 2.46 * np.sin(ring), 0 * ring], -1), 0.12, brass, 8, caps=False)
            for k in range(20):
                a = TAU * k / 20
                sphere(2.52 * math.cos(a), 2.52 * math.sin(a), 0, 0.11, brass, 2)
            turned([(0.95, 2.2), (0.95, 2.62), (0.8, 2.72), (0.42, 2.74), (0.42, 3.0), (0.01, 3.0)], brass, 36)
            fuse = curve([(0, 0, 2.9), (0.06, 0, 3.7), (0.6, -0.1, 4.3), (1.3, -0.2, 4.2), (1.7, -0.3, 4.7)], 8)
            tube(fuse, 0.11, cord, 9)
            tip = fuse[-1]
            sphere(*tip, 0.2, lit("#fff4c8", 22), 2)
            lamp(tip[0], tip[1] - 0.5, tip[2], "#ffc060", 420, 0.3)
            halo(tip[0], tip[1] - 0.3, tip[2], 4.4, "#ffc860", 0.8)
            sparks(tuple(tip), (0.42, 0.3, 0.42), 90, "#ffe090", 14, (0.012, 0.045), 3)
            sparks(tuple(tip), (0.9, 0.5, 0.9), 60, "#ffa040", 9, (0.008, 0.028), 5)
        # A face of flame painted in red.
        plate([(0, 1.0), (0.26, 0.5), (0.2, 0.24), (0.56, 0.42), (0.62, -0.16), (0.36, -0.62), (0, -0.78), (-0.36, -0.62), (-0.62, -0.16), (-0.56, 0.42), (-0.2, 0.24), (-0.26, 0.5)], (), 0.5, red, 0.02, -0.1, -2.18, 2.55)
        plate([(0, 0.34), (0.2, 0.0), (0.24, -0.3), (0, -0.52), (-0.24, -0.3), (-0.2, 0.0)], (), 0.56, brass, 0.02, -0.1, -2.18, 2.55)
    for x, y, r, h, tip in ((-3.6, 0.9, 0.62, 1.55, 0), (-4.9, 1.4, 0.62, 1.55, 0), (-4.2, 2.4, 0.62, 1.55, 0), (3.7, 1.2, 0.62, 1.55, 0), (5.0, 1.8, 0.62, 1.55, 0), (-9.4, 1.8, 0.66, 1.6, 0), (-10.8, 2.2, 0.66, 1.6, 0), (9, 2.4, 0.66, 1.6, 0), (-16, 2.4, 0.7, 1.7, 0), (-17.6, 2.8, 0.7, 1.7, 0)):
        z = ground(height, x, y)
        barrel(x, y, z, r, h, wood, brass)
        plate([(p * 0.3, q * 0.3) for p, q in ((0, 1.0), (0.4, 0.3), (0.5, -0.3), (0, -0.8), (-0.5, -0.3), (-0.4, 0.3))], (), 0.06, red, 0.01, x, y - r * 1.08, z + h * 0.5)
    barrel(-4.35, 1.6, 1.62, 0.6, 1.5, wood, brass)
    for x, y, z, a, k in ((3.4, -0.4, 0.0, 0.5, 5), (-2.9, -0.9, 0.0, -0.4, 4), (-7.0, 0.4, 0, 0.2, 5), (6.8, 0.6, 0, 0.3, 4)):
        with group(x, y, ground(height, x, y) + z, a):
            for j in range(k):
                b = (j - (k - 1) / 2) * 0.27
                turned([(0.12, 0), (0.12, 1.15), (0.01, 1.16)], red, 14, b, 0.1 * (j % 2))
                tube(curve([(b, 0.1 * (j % 2), 1.14), (b * 0.7, 0, 1.4), (0.1, 0, 1.62)], 5), 0.025, cord, 5)
            for h in (0.35, 0.8):
                block(0, 0.03, h, (0.27 * k + 0.08, 0.4, 0.08), cord, bevel=0.02)
    for x, y, s, t in ((5.4, 0.4, 1.1, 0.3), (-6.0, 1.6, 1.25, 0.2), (-12.8, 1.4, 1.3, 0.4), (11.4, 2, 1.3, 0.2)):
        crate(x, y, ground(height, x, y), s, wood, t, dark)
    # A tent, a crane, lamps and the smoke of a shot gone wrong.
    for x, y, r, h, k in ((-8.6, 5.4, 2.0, 3.4, 1), (8.8, 6, 2.1, 3.6, 2), (-20, 6, 2.2, 3.8, 3)):
        tent(x, y, r, h, matter("#5a2414", "#b05028", "#ec9458", scale=0.9), dark, ground(height, x, y), 0.2, k, 220, brass)
    for x, y in ((-2.7, 1.8), (2.9, 2.2), (-7.6, 2.4), (7.4, 2.8), (-14.4, 2)):
        z = ground(height, x, y)
        beam((x, y, z - 0.2), (x, y, z + 2.9), 0.07, dark)
        lantern(x, y - 0.15, z + 2.3, iron, warm, 130, 0.24)
        halo(x, y - 0.3, z + 2.5, 1.9, "#ffc860", 0.3)
    smoke(-13, 24, 3, 14, 12, "#5c5058", 0.6, 3, 0.1)
    for x, y, r, h, k in ((-90, 150, 50, 30, 3), (70, 150, 50, 36, 5), (-34, 170, 40, 20, 8)):
        mount(x, y, r, h, matter("#5c4048", "#8c6454", "#c09470", scale=0.05), -3, k, 0.9, flat=0.6)
    boulders([(-19, -11, 1.7, -0.3), (10, -12.5, 1.5, -0.3)], matter("#120d0b", "#2c211a", "#50402f", scale=0.6, bump=1.0), 9)
    sun((0.4, 0.75, -0.42), "#ffd8a0", 1.8, 0.06)
    panel((-5, -8, 8), (0, 0, 2.6), "#fff0dc", 1700, 3.4)
    return {"exposure": 0.05, "glow": 0.9, "shadows": (0.004, 0.0, 0.01), "left": 0.4}


@picture("RepRatchet")
def ratchet():
    shot(22, 72, 4.2, 0.24)
    fog("#f0b888", "#5c7ca0", near=70, range=160, top=20, most=0.91, shine="#fff0d0", halo=0.5, tight=20)
    backdrop((0, "#ffd8a8"), (0.3, "#f0b090"), (0.62, "#8098b4"), (1, "#28508c"), clouds=("#ffe8c8", "#6c84a8", 0.5, 2.7), glow=((0.66, 0.34), "#fff0c8", 0.55, 1.0), seed=2.0)
    ambient("#90b0d0", "#a08464", 0.62)
    wood, dark, boards = timber("#241409", "#6a4424", "#a87444"), timber("#1c1009", "#4c3220", "#806040"), planks("#3a2210", "#8a5c30", "#c8945c", (3, 0.5), scale=0.6)
    brass, iron, tin = metal("#4a2c10", "#a86c28", "#f4c068", rough=0.35, scale=0.5), metal(), metal("#3a1c14", "#8c4a34", "#d08464", rough=0.5, scale=0.8)
    sail, cord, warm = matter("#a08c68", "#e4d4ac", "#fffae4", scale=0.4, bump=0.3), matter("#5a4428", "#a88c5c", "#e0c890", scale=3.0), lit("#ffd070", 8, "#ff9428")
    stone, fronds = matter("#4a3020", "#a07048", "#e0b080", scale=0.16, bump=1.0, detail=9), foliage("#2c4c14", "#6c9428", "#d0dc60")
    sea(water("#14607c", rough=0.08, waves=0.4, scale=0.6, froth=0.12), 0.8, 0.12, (-180, 120), (-70, 400))
    cliff((-70, 44), (-12, 30), 10, stone, -3, 3, 6, 6, steps=(260, 70))
    cliff((14, 30), (70, 44), 12, stone, -3, 8, 6, 6, steps=(260, 70))
    for x, y, w, d, z in ((0, 6, 26, 9, 1.8), (-30, 8, 26, 7, 1.6), (30, 9, 26, 7, 1.7), (-9, -4, 4.6, 12, 1.5)):
        for a in np.arange(-w / 2, w / 2, 0.66):
            block(x + a, y, z, (0.6, d, 0.2), dark, 0.08, int(a * 7), cuts=3)
        for a in np.linspace(-w / 2 + 0.5, w / 2 - 0.5, max(2, int(w / 3.4))):
            beam((x + a, y - d / 2 + 0.2, -2), (x + a, y - d / 2 + 0.1, z + 0.9), 0.2, dark, seed=3)
    # The great crane of the harbour, with a load on its hook.
    with group(2.6, 6, 2.0):
        for a, b in ((-2.0, -1.8), (2.0, -1.8), (-2.0, 1.8), (2.0, 1.8)):
            beam((a, b, 0), (a * 0.42, b * 0.42, 10.4), 0.26, wood)
        for h, w in ((3.2, 1.66), (6.4, 1.3), (9.4, 0.95)):
            for b in (-1, 1):
                beam((-w, b * w * 0.9, h), (w, b * w * 0.9, h), 0.15, wood)
        for s in (-1, 1):
            beam((-s * 1.95, -1.75, 0.3), (s * 1.6, -1.5, 3.2), 0.1, wood)
            beam((-s * 1.6, -1.5, 3.3), (s * 1.3, -1.15, 6.3), 0.1, wood)
        turned([(1.6, 10.2), (1.6, 10.7), (0.01, 10.72)], brass, 32)
        gear(0, -1.35, 8.0, 1.5, 14, brass, 0.35, 0, 0.1, 5, iron)
        gear(-1.6, -1.6, 6.1, 0.95, 10, iron, 0.3, 0, 0.2, 4, brass)
        beam((3.4, 0, 9.8), (-7.6, 0, 15.2), 0.3, wood)
        beam((0.2, 0, 10.6), (0.1, 0, 14.6), 0.24, wood)
        for a, b in (((0.1, 0, 14.6), (-7.4, 0, 15.1)), ((0.1, 0, 14.6), (3.3, 0, 9.9))):
            rope(a, b, 0.1, 0.05, cord)
        block(3.6, 0, 8.7, (1.7, 1.4, 1.5), iron, bevel=0.08)
        gear(-7.4, -0.2, 15.0, 0.55, 8, brass, 0.3, 0, 0, 0, iron)
        tube([(-7.5, 0, 15), (-7.5, 0, 9.4)], 0.05, cord, 5)
        tube(curve([(-7.5, 0, 9.4), (-7.5, 0, 8.9), (-7.2, 0, 8.7), (-7.2, 0, 9.0)], 5), 0.09, iron, 7)
        for a, b in ((-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)):
            tube([(-7.5, 0, 8.8), (-7.5 + a, b, 7.4)], 0.04, cord, 5)
        crate(-7.5, 0, 5.3, 2.1, boards, 0.3, dark)
    for x, y, s, a, k in ((9.4, 13, 1.6, -0.1, 2), (-12.6, 13, 1.7, 0.15, 3), (-22, 14, 1.7, 0.1, 4), (21, 15, 1.7, -0.1, 5), (-37, 16, 1.7, 0, 6)):
        goblin_house(x, y, 1.9, s, boards, tin, wood, brass, warm, a, k)
    ship(-25, -5, 0, 20, boards, dark, sail, dark, math.pi + 0.5, 3, warm, True, 3)
    ship(-70, 50, 0, 24, boards, dark, sail, dark, 0.5, 3, None, False, 5)
    ship(34, 64, 0, 24, boards, dark, sail, dark, math.pi - 0.6, 3, None, False, 6)
    boat(9.6, -7, 0, 5, boards, 0.3)
    for x, y, s in ((-3.6, 3.6, 1.4), (-5.2, 4.2, 1.1), (-4.4, 4.0, 1.0), (8.2, 3.8, 1.5), (9.9, 4.4, 1.1), (-22, 6, 1.4), (24, 7, 1.4)):
        crate(x, y, 2.0 if s != 1.0 else 3.42, s, boards, x, dark)
    for x, y in ((6.0, 3.2), (6.9, 3.9), (-9.6, 4), (-10.6, 4.6), (-28, 6)):
        barrel(x, y, 2.0, 0.55, 1.4, boards, iron)
    for x, y in ((-7.2, 2.0), (11.4, 2.2), (-17.6, 5), (18.4, 6), (-33, 5)):
        beam((x, y, -1), (x, y, 5.4), 0.13, dark)
        lantern(x, y - 0.25, 4.6, iron, warm, 700, 0.42)
        halo(x, y - 0.5, 5.0, 3.6, "#ffc860", 0.3)
    for x, y, h, k in ((-17, 20, 9, 1), (15, 21, 10, 2), (-30, 24, 10, 3), (29, 24, 11, 4), (-45, 28, 11, 5)):
        palm(x, y, h, dark, fronds, 4, k, 0.18 * (-1) ** k)
    boulders([(-52, -28, 4.4, -1.4), (27, -32, 3.8, -1.3)], stone, 9)
    sun((-0.3, 0.7, -0.36), "#ffdca8", 2.4, 0.04)
    sun((0.5, -0.7, -0.5), "#ecf0ff", 2.2, 0.08)
    return {"exposure": -0.05, "glow": 0.75, "shadows": (0.004, 0.0, 0.01), "left": 0.38}


@picture("RepRavasaur")
def ravasaur():
    shot(8.6, 28, 1.7, 0.2)
    fog("#90c070", "#3c7070", near=26, range=56, top=8, most=0.9, shine="#fcffc0", halo=0.5, tight=20)
    backdrop((0, "#d0e890"), (0.4, "#80b880"), (1, "#1f5860"), glow=((0.62, 0.55), "#fcffc8", 0.6, 0.9), clouds=("#e0f0a8", "#408078", 0.45, 2.3), seed=4.0)
    ambient("#90c0a0", "#5a7a38", 0.65)
    bark, leaves, fronds = matter("#1c140a", "#54421f", "#988448", scale=0.8, stretch=(1, 1, 0.3), bump=1.0, top=("#5a9a30", 0.4)), foliage("#14420f", "#3c9428", "#b0e858"), foliage("#1c5014", "#50a82c", "#c8f068")
    lawn, stone = matter("#1c2c0c", "#48681f", "#90a03c", scale=0.5, bump=0.9), matter("#2c2c22", "#6a6a50", "#b4b090", scale=0.6, bump=0.9, top=("#5a9a30", 0.5), detail=8)
    skin_of, belly = matter("#0c3c38", "#1f8c74", "#a0e870", scale=1.4, bump=0.7, rough=0.55, vary=0.0), matter("#8a7a3c", "#d8c870", "#fff4b8", scale=2.0, bump=0.3)
    red, bone = matter("#6a1208", "#e04818", "#ffb040", scale=2.0, bump=0.2), matter("#8a7a5c", "#e4d8b4", "#fffbe8", scale=1.6)
    height = lambda x, y: 0.75 * np.exp(-((x + 0.1) ** 2 / 9 + (y - 0.8) ** 2 / 4)) + 0.12 * fbm(np.stack([x * 0.5, y * 0.5, 0 * x], -1), 4) + 1.2 * np.clip((np.hypot(x, y) - 7) / 9, 0, 1.2) * (0.6 + 0.6 * fbm(np.stack([x * 0.13, y * 0.13, 0 * x + 5], -1), 3))
    land(height, lawn, (-46, 28), (-26, 60))
    # The raptor, in mid stride, that turns to roar.
    parts = [("bone", (0.55, 0, 2.05), (-0.55, 0, 2.3), 0.5, 0.42), ("ball", (0.6, 0, 2.0), (0.58, 0.4, 0.56)), ("ball", (-0.6, 0, 2.2), (0.42, 0.34, 0.46)), ("bone", (-0.75, 0, 2.45), (-1.15, 0, 3.05), 0.32, 0.22), ("bone", (-1.15, 0, 3.05), (-1.28, 0, 3.5), 0.22, 0.2),
             ("ball", (-1.42, 0, 3.66), (0.32, 0.22, 0.26)), ("bone", (-1.5, 0, 3.72), (-2.22, 0, 3.72), 0.2, 0.12), ("bone", (-1.4, 0, 3.46), (-2.05, 0, 3.12), 0.14, 0.08), ("ball", (-1.42, 0, 3.92), (0.22, 0.17, 0.09)),
             ("bone", (0.95, 0, 2.05), (2.0, 0.05, 2.2), 0.36, 0.22), ("bone", (2.0, 0.05, 2.2), (3.1, 0.2, 2.5), 0.22, 0.12), ("bone", (3.1, 0.2, 2.5), (4.1, 0.1, 3.0), 0.12, 0.02)]
    for s, (knee, heel, foot) in ((-1, ((0.35, 0.98), (0.95, 0.62), (0.62, 0.08))), (1, ((0.1, 1.2), (0.3, 0.6), (-0.35, 0.16)))):
        parts += [("bone", (0.6, s * 0.3, 1.9), (knee[0], s * 0.36, knee[1]), 0.36, 0.2), ("bone", (knee[0], s * 0.36, knee[1]), (heel[0], s * 0.36, heel[1]), 0.18, 0.1), ("bone", (heel[0], s * 0.36, heel[1]), (foot[0], s * 0.36, foot[1]), 0.1, 0.085)]
        parts += [("bone", (foot[0], s * 0.36, foot[1]), (foot[0] - 0.42, s * 0.36 + j * 0.13, max(0.05, foot[1] - 0.05)), 0.085, 0.045) for j in (-1, 0, 1)]
        parts += [("bone", (-0.72, s * 0.3, 2.1), (-0.92, s * 0.42, 1.68), 0.13, 0.08), ("bone", (-0.92, s * 0.42, 1.68), (-1.3, s * 0.4, 1.75), 0.075, 0.05)]
    sculpt(parts, skin_of, 0.032, 0.08, (0.11, 0.012), 0.2, 0.8, 0.72, 0.16, 1.32)
    with group(0.2, 0.8, 0.72, 0.16, 1.32):
        for s in (-1, 1):
            sphere(-1.56, s * 0.19, 3.8, 0.06, lit("#ffd830", 8), 2)
            for k in range(7):
                horn(-1.62 - 0.085 * k, s * 0.1, 3.6, -0.13, 0.026, bone, 0.1)
                horn(-1.6 - 0.066 * k, s * 0.075, 3.4 - 0.036 * k, 0.11, 0.022, bone, 0.1)
            for a, b in (((-1.3, s * 0.4, 1.75), (-1.46, 1.6)), ((-1.3, s * 0.45, 1.75), (-1.42, 1.5))):
                tube([a, (b[0], a[1], b[1])], [0.045, 0.004], bone, 6)
        tube(curve([(-1.3, 0, 3.34), (-1.12, -0.02, 2.95), (-0.85, 0, 2.2), (-0.4, 0, 1.92), (0.3, 0, 1.68)], 8) + np.array([-0.07, -0.03, -0.03]), [0.13, 0.2, 0.3, 0.32, 0.26], belly, 12)
        # Feathers on the head, on the back and on the tail.
        for k in range(9):
            t = k / 8
            horn(-1.3 + 0.16 * t, 0.05 * (-1) ** k, 3.78 - 0.5 * t, 0.62 - 0.2 * t, 0.055, red, 0.9, 0, 0.12)
        for k in range(14):
            t = k / 13
            x, z = -0.9 + 1.9 * t, 2.72 - 0.42 * t ** 0.5 + 0.18 * t ** 2
            horn(x, 0.03 * (-1) ** k, z - 0.05, 0.34 - 0.1 * t, 0.045, red, 0.7, 0, 0.1)
        for k in range(7):
            horn(3.5 + 0.08 * k, 0.12, 2.75 + 0.04 * k, 0.5, 0.04, red, 0.9 - 0.16 * k, 0, 0.1)
    # The nest, the ferns and the great trees of the crater.
    with group(-4.4, 0.4, ground(height, -4.4, 0.4)):
        pick = dice(5)
        for k in range(60):
            a, r = pick.uniform(0, TAU), pick.uniform(0.9, 1.25)
            b = a + pick.uniform(0.5, 1.0)
            tube([(r * math.cos(a), r * math.sin(a), 0.12 + pick.uniform(0, 0.3)), (r * math.cos(b), r * math.sin(b), 0.12 + pick.uniform(0, 0.36))], [0.04, 0.015], bark, 5)
        for x, y, s, l in ((-0.4, -0.1, 0.8, 0.2), (0.3, -0.25, 0.75, -0.2), (0.0, 0.4, 0.8, 0.05), (0.6, 0.3, 0.7, -0.3)):
            egg(x, y, 0.1, s, matter("#8a9c70", "#d0dcac", "#fffce0", scale=2.6, bump=0.2), l)
    for x, y, h, k in ((-6.6, 6, 10, 1), (6.4, 6, 10, 2), (-11.4, 7, 10.5, 3), (11, 7, 10, 4), (-17, 6, 11, 5), (-23, 8, 11, 6), (1.4, 12, 11.5, 7), (-3.6, 12, 11, 8), (16, 8, 11, 9)):
        tree(x, y, h, bark, leaves, ground(height, x, y) - 0.2, k, 0.08, 0.4, 0.5, 5600, 0.32, spread=0.8, roots=8)
        vines([(x + j * 0.8 - 2, y - 1.2 - j % 2, h * 0.75, h * 0.42) for j in range(5)], leaves, leaves, k, 0.022)
    for x, y, h, k in ((-3.0, 3.2, 1.2, 1), (3.6, 2.4, 1.3, 2), (-6.4, 2.0, 1.4, 3), (5.6, 1.2, 1.1, 4), (-8.6, 1.0, 1.3, 5), (-12.6, 1.4, 1.5, 6), (8.6, 2.2, 1.4, 7), (-16.8, 1, 1.4, 8), (-21, 2, 1.6, 9)):
        palm(x, y, h, bark, fronds, ground(height, x, y) - 0.2, k, 0.05, 15)
    grass(11000, (-28, 18), (-9, 8), 0.45, fronds, height, 5, ((0.2, 0.8, 1.3), (-4.4, 0.4, 1.4)), 0.35, 0.024)
    bush([(x, y, ground(height, x, y) + 0.2) for x, y in scatter_xy(24, (-26, 16), (2, 8), 8, ((0, 1, 4),))], leaves, 0.8, 260, 0.24, 2)
    boulders([(-18, -10.6, 1.6, -0.3), (9.6, -12, 1.4, -0.3), (3.0, -0.6, 0.4), (-2.4, -1.0, 0.35)], stone, 9)
    sun((0.45, -0.6, -0.6), "#fff8d0", 3.0, 0.04)
    sun((-0.3, 0.8, -0.45), "#f0ffa8", 2.0, 0.08)
    ray(-2.4, 4, 10.5, 4.4, 10.5, "#fcffc0", 0.2, 0.26, 2)
    ray(3, 6, 10.5, 4.4, 10.5, "#fcffc0", 0.18, 0.26, 5)
    sparks((0, 0, 2.6), (6, 2, 1.6), 80, "#f8ffa0", 3, (0.008, 0.022), 3)
    return {"exposure": -0.05, "glow": 0.8, "shadows": (0.0, 0.006, 0.006), "left": 0.4}


@picture("RepSupply")
def supply():
    shot(12, 38, 2.3, 0.22)
    fog("#e0a878", "#50547c", near=36, range=82, top=11, most=0.9, shine="#fff0c8", halo=0.5, tight=20)
    backdrop((0, "#ffd09c"), (0.35, "#d89080"), (0.7, "#5c5c90"), (1, "#20284c"), clouds=("#ffdcb0", "#4c4c78", 0.55, 2.6), glow=((0.66, 0.34), "#ffecc0", 0.55, 1.0), stars=0.4, seed=11.0)
    ambient("#8c9cc8", "#a08058", 0.6)
    boards, wood, iron = planks("#3a2210", "#8a5c30", "#c8945c", (2.2, 0.42), scale=0.8), timber("#241409", "#6a4424", "#a87444"), metal()
    canvas, red, cord = matter("#8a7858", "#dccba4", "#fff8e0", scale=0.8, bump=0.35), cloth("#5a0e0a", "#b8281a", "#f0c878"), matter("#5a4428", "#a88c5c", "#e0c890", scale=3.0)
    lawn, warm = matter("#3a3018", "#7c6a34", "#b8a454", scale=0.35, bump=0.8), lit("#ffd070", 9, "#ff9428")
    height = lambda x, y: 0.1 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 1.8 * np.clip((np.hypot(x, y) - 10) / 13, 0, 1.3) * (0.4 + 0.8 * fbm(np.stack([x * 0.08, y * 0.08, 0 * x + 6], -1), 3))
    land(height, lawn, (-62, 38), (-36, 90))
    # The pile of the supplies.
    for x, y, z, s, t in ((-1.6, 1.0, 0, 2.5, 0.06), (1.4, 1.2, 0, 2.6, -0.08), (3.9, 0.8, 0, 2.0, 0.2), (-4.0, 0.6, 0, 1.9, -0.15), (0.0, 1.2, 2.55, 2.3, 0.14), (-2.4, 1.2, 2.5, 1.5, -0.2), (2.4, 1.4, 2.6, 1.6, 0.3), (0.1, 1.2, 4.85, 1.5, 0.4)):
        crate(x, y, z, s, boards, t, wood)
    for x, y, z, a in ((0.0, -0.1, 3.6, 0.14), (-1.6, -0.35, 1.2, 0.06), (1.4, -0.2, 1.3, -0.08)):
        with group(x, y, z, a):
            plate(circle(0.5), (), 0.1, matter("#5a0e0a", "#b8281a", "#f06040", scale=2.0), 0.02)
            plate([(0, 0.34), (0.1, 0.1), (0.34, 0.1), (0.15, -0.06), (0.22, -0.32), (0, -0.16), (-0.22, -0.32), (-0.15, -0.06), (-0.34, 0.1), (-0.1, 0.1)][::-1], (), 0.16, gold(), 0.01)
    lantern(0.1, 0.9, 6.4, iron, warm, 260, 0.36)
    halo(0.1, 0.6, 6.7, 3.4, "#ffc860", 0.4)
    for x, y, z, s in ((-5.4, -0.4, 0, 1.0), (-6.4, 0.2, 0, 0.9), (-5.8, 0.0, 0.62, 0.8), (5.6, -0.4, 0, 1.0), (6.4, 0.4, 0, 0.9)):
        sculpt([("ball", (0, 0, 0.36), (0.6, 0.45, 0.4)), ("ball", (0.5, 0, 0.5), (0.2, 0.18, 0.2))], canvas, 0.05, 0.1, (0.4, 0.02), x, y, ground(height, x, y) + z, 0.3 * x, s)
    for x, y in ((7.6, 0.8), (8.5, 0.2), (-8.0, 1.0)):
        barrel(x, y, ground(height, x, y), 0.52, 1.35, boards, iron)
    # A wagon with its cover, and the camp behind.
    with group(-11.6, 3.4, 0, 0.35):
        block(0, 0, 1.15, (5.4, 2.4, 0.9), boards, bevel=0.04)
        skin(lambda u, v: ((u - 0.5) * 5.6, 1.32 * np.cos(v * math.pi), 2.0 + 1.9 * np.sin(v * math.pi) ** 0.8 * (1 - 0.05 * np.abs(np.sin(u * math.pi * 4)))), 40, 24, canvas)
        for t in (-0.42, 0.42):
            for s in (-1, 1):
                with group(t * 5.4, s * 1.4, 0.95, 0):
                    ring = np.linspace(0, TAU, 40)
                    tube(np.stack([0.95 * np.cos(ring), 0 * ring, 0.95 * np.sin(ring)], -1), 0.1, wood, 8, caps=False)
                    sphere(0, 0, 0, 0.17, iron, 2)
                    for k in range(8):
                        a = TAU * k / 8
                        tube([(0, 0, 0), (0.92 * math.cos(a), 0, 0.92 * math.sin(a))], 0.05, wood, 6)
        beam((2.8, 0, 1.1), (5.4, 0, 0.5), 0.09, wood)
    for x, y, r, h, k in ((-19, 8, 2.8, 4.6, 1), (10.4, 8, 2.8, 4.8, 2), (17.6, 9, 3.0, 5.0, 3), (-28, 8, 3.0, 5.0, 4)):
        tent(x, y, r, h, canvas, wood, ground(height, x, y), 0.2, k, 420, red)
    for x, y, t, a in ((-6.6, 3.6, 7.4, 0.08), (6.8, 3.6, 7.4, -0.08), (-23, 5, 7, 0.1)):
        pole_banner(x, y, t, 1.7, 3.8, red, wood, ground(height, x, y) - 0.2, a, 0.16, int(x), 0.26, gold())
    grass(12000, (-42, 26), (-13, 12), 0.5, foliage("#4a4018", "#8c7c38", "#d0bc6c"), height, 5, ((0, 1, 5),), 0.55, 0.03)
    forest(scatter(60, (-90, 56), (22, 70), 4, (), (0.8, 1.3)), 8, timber(), foliage("#24301c", "#4c5c34", "#8c9058"), 3, None, 3, height)
    for x, y, r, h, k in ((-150, 240, 80, 50, 3), (110, 230, 80, 56, 5)):
        mount(x, y, r, h, matter("#5c4c64", "#8c7080", "#c0989c", scale=0.03), -5, k)
    boulders([(-26, -14, 2.1, -0.3), (13.6, -17, 1.8, -0.3)], matter("#14110d", "#302a20", "#58503c", scale=0.6, bump=1.0), 9)
    sun((-0.2, 0.8, -0.34), "#ffd8a0", 2.0, 0.05)
    panel((-6, -11, 10), (0, 1, 3), "#fff0dc", 2600, 4)
    sparks((0, 0, 4), (9, 4, 2.4), 70, "#ffe8b0", 2.4, (0.01, 0.028), 3)
    return {"exposure": 0.0, "glow": 0.8, "shadows": (0.004, 0.0, 0.012), "left": 0.4}


@picture("RepThorium")
def thorium():
    shot(15, 48, 2.8, 0.2)
    fog("#8a4c30", "#362c40", near=46, range=88, top=14, most=0.87, shine="#ffc080", halo=0.45, tight=20)
    backdrop((0, "#6a3018"), (1, "#1a1422"))
    ambient("#8a88b0", "#9c5430", 0.75)
    stone, walls = matter("#1c1614", "#4e4038", "#94806c", scale=0.18, bump=1.0, detail=9), masonry("#1f1a1c", "#544a4a", "#a0948c", (1.6, 0.8), scale=0.3)
    iron, thor, wood = metal("#0f1012", "#34383e", "#808890"), metal("#28443c", "#6ca08c", "#d4f4dc", rough=0.28, scale=0.8), timber()
    brass, hot = metal("#4a2c10", "#a86c28", "#f4c068", rough=0.35, scale=0.5), lit("#ffd060", 7, "#ff5a10")
    cave(stone, 16, 23, 31, 3.6, 0.26, (0, 10, 10, 4))
    land(lambda x, y: 0.2 * fbm(np.stack([x * 0.3, y * 0.3, 0 * x], -1), 4) + 1.6 * np.clip((np.hypot(x * 0.7, y) - 9) / 10, 0, 1.2), matter("#120e0d", "#38302c", "#706058", scale=0.35, bump=0.9, glow=("#ff6414", 5.0, 0.2)), (-78, 48), (-45, 30))
    # The great furnace of the brotherhood.
    with group(0, 6.4, -0.2):
        block(0, 0, 0, (11.4, 6.4, 1.0), walls, 0.1, 2, cuts=10)
        block(0, 0.4, 0.9, (8.8, 5.2, 7.4), walls, 0.1, 3, taper=0.86, cuts=14)
        block(0, 0.4, 8.2, (8.4, 5.2, 0.8), walls, 0.1, 4, cuts=10)
        block(0, 0.8, 8.8, (4.6, 3.6, 9), walls, 0.1, 5, taper=0.8, cuts=12)
        mouth = arch(4.0, 4.0)
        plate(arch(5.4, 5.0), [mouth], 1.0, brass, 0.08, 0, -2.5, 1.1)
        plate(mouth, (), 0.1, lava(0.85, 0.5, 7.0, flow=(1, 1, 1.6)), 0.02, 0, -2.2, 1.1)
        for k in range(5):
            tube([(-1.5 + 0.75 * k, -2.9, 1.1), (-1.5 + 0.75 * k, -2.9, 2.5)], 0.1, iron, 8)
        fire(0, -2.8, 1.2, 3.4, 3.4, 3, 0)
        for s in (-1, 1):
            block(s * 3.9, -1.2, 0.9, (1.6, 2.6, 5.6), walls, 0.1, 6 + s, taper=0.9)
            horn(s * 3.9, -1.2, 6.2, 2.6, 0.45, iron, s * 0.12, 0, 0.1)
            plate(circle(0.7), (), 0.3, brass, 0.05, s * 2.9, -2.45, 7.0)
        hammer(0, -2.7, 6.1, 3.0, thor, brass)
        gear(-4.9, -2.0, 4.2, 1.3, 12, brass, 0.4, 0, 0.1, 5, iron)
        gear(4.9, -2.0, 4.2, 1.3, 12, brass, 0.4, 0, 0.3, 5, iron)
    lamp(0, 0.6, 3.0, "#ff8a30", 3200, 1.4)
    halo(0, 2.2, 3.2, 10, "#ff9a40", 0.35)
    # The anvil, the hot blade and the bars of thorium.
    anvil(-2.6, 0.2, 0.0, 1.7, iron, wood, 0.12)
    block(-2.6, 0.1, 2.52, (2.2, 0.26, 0.1), hot, turn=0.12, bevel=0.02)
    hammer(-1.0, -0.3, 0.05, 2.3, iron, wood, 0.0, 0.34)
    lamp(-2.6, -0.8, 3.4, "#ff9a40", 160, 0.4)
    for row in range(4):
        for k in range(4 - row):
            block(2.9 + 0.98 * (k + row / 2), 0.4, 0.42 * row, (0.88, 1.7, 0.4), thor, bevel=0.06)
    for x, y in ((7.4, 1.0), (8.4, 0.4), (-7.0, 0.8)):
        barrel(x, y, 0, 0.52, 1.35, planks(), iron)
    for x, y, s in ((-8.4, 1.4, 1.3), (9.8, 1.8, 1.4), (-16, 2, 1.5)):
        crate(x, y, 0, s, planks(), x, iron)
    for x, y in ((-6.0, 3.0), (6.2, 3.0), (-12.8, 2.6), (13.0, 3), (-21, 3)):
        bowl(x, y, 0, iron, int(x) + 30, 900, 1.1)
    for x, y, w, h, z in ((-14.6, 20, 2.6, 24, 22), (15.4, 19, 2.8, 24, 22), (-34, 20, 3.0, 24, 22)):
        fall(x, y, z, w, h, molten(3.4, 1.0), int(x), 1.2)
        lamp(x, y - 5, 2, "#ff6a1c", 4600, 1.4)
    for a, b, c in (((-14, 9, 15), (-3.0, 7, 13), 3), ((14, 9, 15), (3.0, 7, 13), 3)):
        chain(a, b, c, iron, 0.34)
    boulders([(-32, -18, 2.6, -0.4), (17, -21, 2.2, -0.4), (-10.8, 4, 1.8), (11.6, 5, 2.0)], stone, 9)
    panel((-7, -11, 15), (0, 3, 4), "#ffe8d4", 5200, 5)
    sparks((-2.4, -0.4, 3.2), (1.4, 0.8, 1.0), 110, "#ffd070", 10, (0.014, 0.05), 3)
    sparks((0, 0, 5), (10, 4, 3), 120, "#ff9a40", 6, (0.012, 0.036), 5)
    return {"exposure": 0.2, "glow": 0.9, "shadows": (0.004, 0.0, 0.012), "left": 0.42}


@picture("RepTimbermaw")
def timbermaw():
    shot(14, 45, 2.6, 0.2)
    fog("#7c9c94", "#33486c", near=43, range=92, top=13, most=0.91, shine="#fff0c0", halo=0.45, tight=22)
    backdrop((0, "#a8c0b4"), (0.35, "#5c84a0"), (1, "#182850"), clouds=("#c0d0c4", "#2c4870", 0.6, 2.5), glow=((0.645, 0.55), "#f0f0d0", 0.5, 0.7), stars=0.7, seed=3.0)
    ambient("#7898b8", "#4c6450", 0.55)
    stone, lawn = matter("#1c1e22", "#4c5254", "#8f9690", scale=0.22, bump=1.0, detail=9, top=("#4c7040", 0.45)), matter("#161d10", "#35492a", "#68803c", scale=0.35, bump=0.8)
    pelt, hair = matter("#2a160a", "#6c3f1f", "#a87040", scale=1.0, bump=0.7, stretch=(1, 1, 0.3), vary=0.0), matter("#3a2010", "#84522c", "#c89058", scale=1.2, bump=0.0, vary=0.0)
    wood, paint, bone = timber("#241409", "#6a4424", "#a87444"), matter("#0c3c40", "#1f8c88", "#70dcc8", scale=1.5), matter("#8a7a5c", "#e0d4b0", "#fffbe8", scale=1.2)
    needles, bark, dark = foliage("#0c2420", "#234c3c", "#4c8060"), timber("#120d0a", "#33251b", "#5c4632"), matter("#050404")
    height = rolling(0.25, 2.0, 9, 13, 5, 0.4)
    land(height, lawn, (-74, 46), (-42, 110))
    cliff((-30, 12), (-4.2, 7), 11.6, stone, -2, 3, 4, 4, steps=(150, 80))
    cliff((4.2, 7), (30, 12), 12.6, stone, -2, 8, 4, 4, steps=(150, 80))
    cliff((-7, 9.5), (7, 9.5), 15, stone, 3, 5, 3, 4)
    # The head of the great bear: its mouth is the way into the tunnel.
    with group(0, 5.6, 0, scale=1.12):
        combed = lambda at: np.stack([at[:, 0] * 0.55, 0 * at[:, 0] + 0.2, 0.9 - 1.1 * np.abs(at[:, 0]) / 4 - 0.25 * (at[:, 2] < 5)], -1)
        parts = [("ball", (0, 0.6, 6.6), (4.6, 2.8, 4.0)), ("ball", (-3.3, 0.2, 5.0), (1.9, 1.9, 2.6)), ("ball", (3.3, 0.2, 5.0), (1.9, 1.9, 2.6)), ("ball", (0, -1.7, 6.2), (2.0, 1.9, 1.5)), ("ball", (0, -2.7, 6.0), (1.4, 0.9, 1.0)),
                 ("ball", (-3.4, 0.6, 10.1), (1.3, 0.75, 1.3)), ("ball", (3.4, 0.6, 10.1), (1.3, 0.75, 1.3)), ("ball", (-1.75, -1.6, 8.3), (1.15, 0.6, 0.42)), ("ball", (1.75, -1.6, 8.3), (1.15, 0.6, 0.42)), ("ball", (-2.9, 0, 1.9), (1.5, 1.5, 2.6)), ("ball", (2.9, 0, 1.9), (1.5, 1.5, 2.6)),
                 ("cut", (0, -1.4, 2.3), (2.55, 4.6, 2.9)), ("cut", (-1.65, -2.1, 7.6), (0.55, 0.6, 0.36)), ("cut", (1.65, -2.1, 7.6), (0.55, 0.6, 0.36)), ("cut", (-3.4, -0.1, 10.2), (0.66, 0.5, 0.7)), ("cut", (3.4, -0.1, 10.2), (0.66, 0.5, 0.7))]
        sculpt(parts, pelt, 0.12, 0.35, None, fur={"material": hair, "count": 30000, "long": 0.62, "flow": combed, "wide": 0.05, "lift": 0.35})
        sculpt([("ball", (0, -3.65, 6.55), (0.72, 0.42, 0.46)), ("cut", (-0.28, -4.0, 6.45), (0.15, 0.2, 0.12)), ("cut", (0.28, -4.0, 6.45), (0.15, 0.2, 0.12))], dark, 0.05, 0.1)
        for s in (-1, 1):
            sphere(s * 1.62, -1.75, 7.58, 0.42, lit("#ffc840", 9, "#ff8a18"), 3)
            horn(s * 1.45, -2.75, 5.15, -1.75, 0.3, bone, 0.06, 0, 0.08)
            horn(s * 0.85, -3.0, 5.0, -0.85, 0.19, bone, 0.04, 0, 0.05)
            horn(s * 0.32, -3.05, 5.0, -0.7, 0.15, bone, 0.0, 0, 0.04)
            horn(s * 1.75, -2.0, -0.1, 1.9, 0.32, bone, -s * 0.05, 0, 0.1)
            for j in range(2):
                tube(curve([(s * (2.6 + 0.6 * j), -1.55 + 0.45 * j, 7.6 - 0.4 * j), (s * (3.5 + 0.5 * j), -1.2 + 0.5 * j, 6.4 - 0.3 * j), (s * (3.9 + 0.4 * j), -0.9 + 0.5 * j, 5.0 - 0.3 * j)], 6), [0.14, 0.17, 0.04], paint, 6)
    plate(arch(6.4, 6.4), (), 0.1, matter("#0a0604", "#241208", "#4c2a14", scale=0.4), 0, 0, 9.0)
    for x, y, p in ((-1.7, 6.4, 900), (1.8, 7.4, 900)):
        torch(x, y, 2.2, wood, int(x * 3) + 9, p, 0.9, stand=2.2)
    lamp(0, 3.4, 2.8, "#ff9a40", 900, 1.2)
    # Totems, lanterns, a camp and the pines.
    for x, y, s, a in ((-6.6, 0.6, 1.8, 0.2), (6.8, 0.6, 1.8, -0.2), (-15, 3, 1.8, 0.2)):
        totem(x, y, ground(height, x, y), s, wood, paint, bone, a, lit("#ffcf60", 6), True)
    for x, y in ((-3.9, -0.6), (4.0, -0.6), (-10.6, 1), (10.6, 1.4)):
        bowl(x, y, ground(height, x, y) - 0.05, stone, int(x) + 30, 640, 0.95)
    for x, y, r, h, k in ((-20, 6, 2.5, 4.6, 1), (-29, 7, 2.6, 4.8, 2), (15.6, 6, 2.4, 4.4, 3)):
        hut(x, y, r, h, wood, pelt, bone, ground(height, x, y), 0.2, k, lit("#ffb04a", 6))
    forest([(-11.6, 12, 1.2), (12.4, 13, 1.2), (-16.4, 11, 1.1), (17.6, 12, 1.2), (-24, 11, 1.2), (23, 12, 1.2), (-33, 10, 1.2), (-38, 13, 1.3), *scatter(70, (-90, 56), (18, 64), 3, ((0, 14, 9),), (1.0, 1.7))], 9.5, bark, needles, 2, None, 4, height)
    grass(9000, (-46, 30), (-15, 12), 0.5, foliage("#1c2c14", "#4c6430", "#94a85c"), height, 5, ((0, 3, 4),), 0.4, 0.03)
    boulders([(-30, -17, 2.4, -0.4), (16, -20, 2.0, -0.4), (-8.6, -2.4, 0.9), (8.8, -2.6, 0.8)], stone, 9)
    sun((0.35, 0.75, -0.45), "#e0ecff", 1.6, 0.05)
    panel((-6, -13, 13), (0, 3, 5), "#fff4e0", 4600, 5)
    mist(16, 1.6, 5, "#90b0b0", 0.45, 2)
    sparks((0, 0, 4), (10, 4, 3), 80, "#ffd080", 4, (0.012, 0.032), 3)
    return {"exposure": 0.15, "glow": 0.8, "shadows": (0.0, 0.002, 0.012), "left": 0.42}


@picture("RepWarsong")
def warsong():
    shot(13, 42, 2.5, 0.22)
    fog("#c86a50", "#4a3260", near=40, range=90, top=12, most=0.91, shine="#ffc890", halo=0.5, tight=20)
    backdrop((0, "#ff9858"), (0.3, "#c85850"), (0.65, "#64345c"), (1, "#1c1840"), clouds=("#ffa870", "#44284c", 0.6, 2.6), glow=((0.63, 0.3), "#ffd090", 0.55, 1.1), stars=0.5, seed=6.0)
    ambient("#7c74a8", "#985844", 0.5)
    red, dark, iron = cloth("#4a0a08", "#b81e16", "#1a1010"), timber("#160c08", "#43281a", "#74502f"), metal("#24282c", "#70787e", "#dce4e8", rough=0.3, scale=0.8)
    trunk, cut, bone = matter("#1c100a", "#54341e", "#8c6038", scale=0.9, stretch=(1, 1, 0.25), bump=1.0), matter("#8a5a2c", "#d09a58", "#f8d498", scale=1.6, bump=0.3), matter("#8a7a5c", "#d8ccaa", "#fffaea", scale=1.2)
    lawn, stone, hide = matter("#24180e", "#5c3c22", "#946438", scale=0.35, bump=0.9), matter("#1c1618", "#4a3c3c", "#8a746c", scale=0.3, bump=1.0, detail=9), matter("#3a2012", "#7c4e2c", "#b88a58", scale=0.8, bump=0.9)
    height = lambda x, y: 0.5 * np.exp(-(x ** 2 + (y - 1) ** 2) / 24) + 0.12 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 2.0 * np.clip((np.hypot(x, y) - 10) / 13, 0, 1.3) * (0.4 + 0.8 * fbm(np.stack([x * 0.08, y * 0.08, 0 * x + 8], -1), 3))
    land(height, lawn, (-66, 42), (-39, 110))
    # The axe in the stump, before the banners of the clan.
    with group(-0.3, 0.6, 0.4):
        turned([(2.3, -0.5), (1.8, 0.1), (1.6, 0.7), (1.55, 2.0), (1.42, 2.1)], trunk, 34, wobble=0.12, seed=3)
        turned([(1.46, 2.06), (0.01, 2.09)], cut, 34)
        for r in (0.35, 0.7, 1.05):
            ring = np.linspace(0, TAU, 40)
            tube(np.stack([r * np.cos(ring), r * np.sin(ring), np.full(40, 2.09)], -1), 0.022, trunk, 5, 0.3, 2, caps=False)
        for k in range(6):
            a = TAU * k / 6 + 0.3
            tube(curve([(1.4 * math.cos(a), 1.4 * math.sin(a), 0.5), (2.4 * math.cos(a), 2.4 * math.sin(a), 0.1), (3.4 * math.cos(a + 0.2), 3.4 * math.sin(a + 0.2), -0.3)], 6), [0.5, 0.34, 0.06], trunk, 9, 0.3, k)
    with group(0.35, 0.1, 2.0, 0.12, 6.0, 0, 0):
        tube([(-0.06, 0, 0.12), (0.52, 0, 1.12)], [0.034, 0.028], dark, 10)
        with group(0.0, 0, 0.22, lean=0.52):
            for s in (-1, 1):
                edge = [(s * (0.06 + 0.3 * math.cos(a)), 0.02 + 0.34 * math.sin(a)) for a in np.linspace(-1.15, 1.15, 15)]
                blade = [(s * 0.03, -0.07), *edge, (s * 0.03, 0.1)]
                plate(blade if s > 0 else blade[::-1], (), 0.05, iron, 0.014)
            block(0, 0, -0.1, (0.1, 0.08, 0.24), iron, bevel=0.015)
        for h in (0.5, 0.55, 0.6, 0.65, 0.7, 0.95, 1.0):
            p = (-0.06 + 0.58 * (h - 0.12), 0, h)
            sphere(*p, 0.044, matter("#5a0e0a", "#a82418", scale=3.0), 2)
        tube(curve([(0.44, 0, 1.0), (0.6, -0.03, 0.86), (0.62, -0.03, 0.7)], 5), [0.02, 0.006], matter("#5a0e0a", "#a82418", scale=3.0), 5)
    for x, y, t, w, a in ((-4.6, 2.6, 9.4, 2.3, 0.06), (4.8, 2.8, 9.2, 2.3, -0.06), (-12, 4.4, 8, 2.0, 0.1), (12.4, 5, 8, 2.0, -0.1), (-20, 5, 8, 2.0, 0.05)):
        z = ground(height, x, y)
        pole_banner(x, y, t, w, 5.0 if w > 2.1 else 4.2, red, dark, z - 0.2, a, 0.1, int(x), 0.3, iron)
        for s in (-1, 1):
            horn(x + s * w * 0.6, y - 0.1, z + t * 0.94, 1.0, 0.14, bone, s * 0.5, 0, 0.35)
        plate([(p * w * 0.3 + x, q * w * 0.3) for p, q in ((-0.9, 1.0), (-0.3, 0.55), (0.3, 0.55), (0.9, 1.0), (0.75, 0.1), (0.35, -0.9), (0, -0.55), (-0.35, -0.9), (-0.75, 0.1))][::-1], (), 0.05, matter("#0c0807", "#1c1210"), 0.01, 0.35, y - 0.95, z + t * 0.94 - 2.3)
    # The timber of the camp and its watch tower.
    for x, y, k in ((7.4, 1.2, 4), (-8.6, 1.4, 4), (16.6, 2.6, 4), (-16, 2.6, 5)):
        for row in range(k - 1):
            for j in range(k - row):
                px, pz = x + (j - (k - row - 1) / 2) * 0.98, 0.5 + 0.84 * row + ground(height, x, y) - 0.05
                tube([(px, y - 1.4, pz), (px, y + 3.0, pz)], 0.48, trunk, 14, 0.12, j + row)
                plate(circle(0.45, 24), (), 0.05, cut, 0.01, px, y - 1.42, pz)
    for x, y, s in ((-12.8, 12, 1), (15, 13, 2)):
        with group(x, y, ground(height, x, y)):
            for a in (-1.4, 1.4):
                for b in (-1.2, 1.2):
                    beam((a * 1.3, b * 1.3, -0.4), (a, b, 6.6), 0.2, dark)
            block(0, 0, 6.2, (4.2, 3.8, 0.3), dark, bevel=0.03)
            for k in range(10):
                horn(-2.0 + 0.45 * k, -1.8, 6.4, 1.5, 0.17, dark, 0, 0, 0)
            turned([(3.2, 8.6), (2.4, 9.4), (0.3, 11.2), (0.01, 11.4)], hide, 12, wobble=0.1, seed=s)
            for a in (-1.4, 1.4):
                beam((a, -1.2, 6.4), (a, -1.2, 9.0), 0.13, dark)
            lamp(0, -2.4, 7.6, "#ff9a40", 260, 0.4)
            fire(0, -0.6, 6.5, 1.3, 1.0, s, 0)
    for x, y in ((-2.9, -1.0), (3.4, -1.2), (-7.0, 3.4), (7.4, 4.6)):
        bowl(x, y, ground(height, x, y) - 0.05, iron, int(x) + 30, 520, 0.85)
    for k in range(26):
        x, y = -10 + 0.8 * k, -2.4 + 1.1 * math.sin(k * 2.3)
        block(x, y, ground(height, x, y) + 0.02, (0.42, 0.16, 0.07), cut, turn=k * 1.7, bevel=0.01)
    forest(scatter(90, (-92, 58), (24, 74), 3, (), (0.9, 1.5)), 10, dark, foliage("#1c1220", "#44283c", "#7c4c54"), 2, None, 4, height)
    grass(8000, (-42, 28), (-14, 12), 0.5, foliage("#3a2412", "#80502a", "#c88c50"), height, 5, ((0, 1, 4),), 0.55, 0.03)
    boulders([(-28, -16, 2.2, -0.4), (15, -18.6, 1.9, -0.4)], stone, 9)
    sun((0.1, 0.85, -0.3), "#ffa868", 2.2, 0.05)
    panel((-6, -11, 10), (0, 1, 4), "#ffe8d8", 2700, 4)
    sparks((0, 0, 4), (9, 4, 2.6), 120, "#ffa040", 5, (0.01, 0.032), 3)
    return {"exposure": 0.1, "glow": 0.85, "shadows": (0.006, 0.0, 0.014), "left": 0.42}


@picture("RepWatchers")
def watchers():
    shot(12, 38, 2.3, 0.2)
    fog("#6a8cc8", "#2f3470", near=37, range=84, top=11, most=0.91, shine="#e8f0ff", halo=0.45, tight=22)
    backdrop((0, "#94a8dc"), (0.35, "#5464b0"), (1, "#10143c"), clouds=("#a8b8e4", "#202858", 0.55, 2.5), glow=((0.645, 0.62), "#e0e8ff", 0.5, 0.75), disc=((0.645, 0.64), "#f6f6ea", 0.4, 1.1), stars=1.2, seed=7.0)
    ambient("#7088c8", "#3c4c70", 0.5)
    marble, stone = matter("#39425c", "#8490ac", "#dce6f4", scale=0.7, bump=0.7, dirt=("#2c4438", 0.7)), matter("#1a2032", "#46506c", "#8c98b4", scale=0.4, bump=0.9, top=("#40604c", 0.45), detail=9)
    lawn, bark = matter("#0f1a1c", "#28443c", "#5c7c60", scale=0.4, bump=0.8), matter("#131018", "#383244", "#70688c", scale=0.8, stretch=(1, 1, 0.3), bump=1.0)
    leaves, blue, silver = foliage("#1c1c4c", "#4c4ca0", "#a09cf0"), lit("#a8e8ff", 9, "#40a0ff"), metal("#5a6478", "#b0bccc", "#ffffff", rough=0.25, scale=0.8)
    height = lambda x, y: 0.12 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 1.6 * np.clip((np.hypot(x, y) - 9) / 11, 0, 1.3) * (0.4 + 0.8 * fbm(np.stack([x * 0.09, y * 0.09, 0 * x + 4], -1), 3))
    land(height, lawn, (-62, 40), (-36, 90))
    # The owl that never sleeps.
    for k in range(3):
        turned([(4.4 - 0.7 * k, 0.32 * k - 0.2), (4.4 - 0.7 * k, 0.32 * k + 0.28), (0.01, 0.32 * k + 0.32)], marble, 8, 0, 1.4, smooth=False)
    with group(0, 1.4, 0.95, scale=1.3):
        plumage = lambda at: np.stack([0.3 * at[:, 0], 0 * at[:, 0], -1 + 0 * at[:, 0]], -1)
        parts = [("ball", (0, 0, 2.3), (1.42, 1.15, 2.25)), ("ball", (0, -0.12, 4.7), (1.3, 1.08, 1.02)), ("ball", (-1.42, 0.2, 2.5), (0.46, 0.95, 1.95)), ("ball", (1.42, 0.2, 2.5), (0.46, 0.95, 1.95)),
                 ("bone", (-0.75, -0.2, 5.35), (-1.25, 0, 6.35), 0.36, 0.04), ("bone", (0.75, -0.2, 5.35), (1.25, 0, 6.35), 0.36, 0.04), ("bone", (0, -1.1, 4.75), (0, -1.45, 4.2), 0.2, 0.03), ("ball", (-0.52, -0.95, 4.85), (0.56, 0.26, 0.56)), ("ball", (0.52, -0.95, 4.85), (0.56, 0.26, 0.56)),
                 ("cut", (-0.52, -1.22, 4.85), (0.33, 0.16, 0.33)), ("cut", (0.52, -1.22, 4.85), (0.33, 0.16, 0.33)), ("ball", (-0.55, -0.85, 0.12), (0.4, 0.5, 0.24)), ("ball", (0.55, -0.85, 0.12), (0.4, 0.5, 0.24))]
        sculpt(parts, marble, 0.055, 0.12, None, fur={"material": marble, "count": 5200, "long": 0.4, "flow": plumage, "wide": 0.11, "lift": 0.14})
        for s in (-1, 1):
            sphere(s * 0.52, -1.02, 4.85, 0.27, blue, 3)
            ring = np.linspace(0, TAU, 30)
            tube(np.stack([s * 0.52 + 0.5 * np.cos(ring), np.full(30, -1.2), 4.85 + 0.5 * np.sin(ring)], -1), 0.06, silver, 7, caps=False)
            for j in (-1, 0, 1):
                horn(s * 0.55 + j * 0.2, -1.2, 0.22, -0.3, 0.09, silver, 0, 0, 0.3)
        outer = [(0.5 * math.cos(a), 0.5 * math.sin(a)) for a in np.linspace(math.radians(160), math.radians(380), 30)]
        inner = [(0.4 * math.cos(a), 0.2 + 0.4 * math.sin(a)) for a in np.linspace(math.radians(362), math.radians(178), 28)]
        plate(outer + inner, (), 0.2, blue, 0.02, 0, -1.2, 2.6)
    lamp(0, -2.6, 7.0, "#70c0ff", 240, 0.8)
    halo(0, -0.6, 7.2, 5.4, "#80d0ff", 0.25)
    # Slender columns, lamps of moonlight and the woods.
    for x, y, h, b, k in ((-5.4, 2.4, 7.4, False, 1), (5.6, 2.4, 7.4, False, 2), (-10.6, 4.4, 7.6, False, 3), (11.0, 4.6, 5.0, True, 4), (-17, 5, 5.4, True, 5), (-24, 5, 7.6, False, 6)):
        z = ground(height, x, y)
        column(x, y, 0.5, h, marble, z - 0.2, b, 12, k)
        if not b:
            sphere(x, y, z + h + 0.42, 0.5, blue, 3)
            halo(x, y - 0.6, z + h + 0.42, 3.4, "#80d0ff", 0.42)
            lamp(x, y - 0.9, z + h + 0.4, "#70b8ff", 260, 0.5)
    for s, x0, x1 in ((-1, -10.6, -5.4),):
        t = np.linspace(0, 1, 14)
        tube(np.stack([x0 + (x1 - x0) * t, 4.4 - 2.0 * t, 7.5 + 0.7 * np.sin(t * math.pi)], -1), 0.24, marble, 9)
    for x, y, h, k in ((-13.6, 9, 11.5, 1), (8.4, 9, 11.5, 2), (-7.4, 13, 12.5, 3), (14.4, 9, 12, 4), (-20, 9, 12, 5), (-28, 9, 12, 6), (6, 16, 13, 7), (20, 11, 12, 8), (-34, 10, 12, 9)):
        tree(x, y, h, bark, leaves, ground(height, x, y) - 0.2, k, 0.07, 0.4, 0.5, 5200, 0.36, spread=0.8, roots=7)
    grass(12000, (-40, 26), (-13, 11), 0.5, foliage("#182c34", "#3c645c", "#88b49c"), height, 5, ((0, 1.4, 4.4),), 0.35, 0.028)
    pick = dice(3)
    for k in range(60):
        x, y = pick.uniform(-18, 10), pick.uniform(-4, 5)
        if math.hypot(x, y - 1.4) > 4.6:
            sphere(x, y, ground(height, x, y) + pick.uniform(0.2, 0.5), 0.06, lit(("#c0e8ff", "#e8d8ff")[k % 2], 2.0), 1)
    boulders([(-26, -14, 2.1, -0.3), (13.6, -17, 1.8, -0.3)], stone, 9)
    sun((0.0, 0.85, -0.42), "#d8e4ff", 2.2, 0.05)
    sun((0.5, -0.7, -0.5), "#c0d0ff", 1.3, 0.08)
    mist(9, 1.2, 4, "#7c94c8", 0.45, 3)
    sparks((0, 0, 4), (8, 3, 2.4), 110, "#a0e0ff", 5, (0.01, 0.028), 3)
    return {"exposure": 0.2, "glow": 0.9, "shadows": (0.0, 0.0, 0.016), "left": 0.42}
