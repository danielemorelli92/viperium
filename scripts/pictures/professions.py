"""The pictures of the professions, of the events and of the pages of the guild."""

from __future__ import annotations

import math

import numpy as np

from mathutils import Euler, Matrix

from kit import *  # noqa: F403 the words of the scenes
from parts import *  # noqa: F403

PICTURES: dict = {}


def picture(name):
    def keep(build):
        PICTURES[name] = build
        return build
    return keep


def table(x, y, z, wide, deep, wood, dark, legs=2):
    """A work bench."""
    block(x, y, z - 0.42, (wide, deep, 0.42), wood, 0.03, 3, bevel=0.05)
    for a in np.linspace(-wide / 2 + 0.6, wide / 2 - 0.6, legs):
        for b in (-1, 1):
            block(x + a, y + b * (deep / 2 - 0.4), 0, (0.5, 0.5, z - 0.4), dark, 0.05, int(a * 3), taper=0.85)
        block(x + a, y, 0.6, (0.3, deep - 0.8, 0.3), dark)
    block(x, y, 0.62, (wide - 1.2, 0.26, 0.24), dark)


@picture("ProfAlchemy")
def alchemy():
    shot(13, 42, 3.6, 0.32)
    fog("#3f8464", "#2a3a64", near=41, range=80, top=13, most=0.86)
    backdrop((0, "#1c4438"), (1, "#121c34"))
    ambient("#8cb0c0", "#6c8468", 0.95)
    stone, pale = masonry("#161c20", "#3f4a4c", "#82908c", (1.5, 0.7), scale=0.4), masonry("#1c2224", "#505c5c", "#98a4a0", (1.1, 0.6), scale=0.4)
    hall(stone, masonry("#12100e", "#3c342a", "#6c5f4c", (1.6, 0.8), scale=0.35), 17, 12, 7, 0.75, streaks(((0.0, "#5cb8a0"), (0.6, "#b0ecd0"), (1.0, "#ecfff0")), 0.6, (0.5, 0.5, 0.3)), 4, pale, skip=(-1, 0, 1))
    wood, dark, brass, iron = planks("#2c190c", "#74481f", "#b87c44", (4, 0.7), scale=0.6), timber("#1c1009", "#4c3220", "#806040"), metal("#4a2010", "#b0602c", "#ffb070", rough=0.28, scale=0.6), metal()
    clear, cork = glass(), matter("#5a3c1c", "#a87c4c", "#dcb482", scale=2.4, bump=0.4)
    green, violet, amber, red, blue = lit("#7cf090", 1.15, "#0c7834"), lit("#d070f0", 0.95, "#5c1494"), lit("#ffcc50", 1.0, "#b85c0c"), lit("#ff6a58", 0.95, "#980c0c"), lit("#60c0ff", 0.95, "#0c4ca8")
    # Shelves full of bottles behind the bench.
    for x in (-7, 0, 7):
        with group(x, 10.6, 0):
            for s in (-1, 1):
                block(s * 2.7, 0, 0, (0.36, 1.3, 13.2), dark)
            block(0, 0, 13.0, (6.2, 1.7, 0.4), dark, bevel=0.06)
            pick = dice(int(x) + 31)
            for row in range(5):
                h = 2.2 + 2.2 * row
                block(0, 0, h, (5.4, 1.3, 0.2), wood)
                at = -2.3
                while at < 2.2:
                    size = pick.uniform(0.42, 0.62)
                    flask(at, -0.1, h + 0.2, size, (green, violet, amber, red, blue)[int(pick.integers(5))], clear, cork, ("round", "cone", "vial")[int(pick.integers(3))], pick.uniform(0.5, 0.85))
                    at += size * pick.uniform(1.7, 2.6)
    table(-1.6, 0.8, 3.0, 21, 4.6, wood, dark, 4)
    # The great flask on its ring, over a small flame.
    with group(0, 0.4, 3.0):
        ring = np.linspace(0, TAU, 44)
        for h, r in ((0.12, 1.35), (1.35, 1.12)):
            tube(np.stack([r * np.cos(ring), r * np.sin(ring), h + 0 * ring], -1), 0.12, brass, 9, caps=False)
        for k in range(4):
            a = TAU * k / 4 + 0.78
            tube([(1.35 * math.cos(a), 1.35 * math.sin(a), 0), (1.12 * math.cos(a), 1.12 * math.sin(a), 1.4)], 0.1, brass, 8)
        candle(0, 0, 0, 0.55, matter("#c0a070", "#f0dcb0"), 3, 20)
        fire(0, 0, 0.55, 0.9, 0.55, 4, 0)
        flask(0, 0, 1.25, 2.05, green, clear, None, "round", 0.66)
        lamp(0, -2.6, 3.2, "#70ffa0", 260, 1.0)
        halo(0, 1.9, 3.3, 8.6, "#80ffb0", 0.24)
        for k in range(34):
            pick = dice(k)
            a, far = pick.uniform(0, TAU), math.sqrt(pick.random()) * 1.5
            sphere(far * math.cos(a), -1.75 + 0.5 * abs(far), 1.8 + pick.uniform(0, 2.4), pick.uniform(0.04, 0.13), lit("#f4fff0", 4, "#90ffb0"), 2)
        # The coil that takes its vapour to the small one.
        t = np.linspace(0, 1, 150)
        coil = np.stack([-3.6 + 0.62 * np.cos(t * TAU * 5), 0.62 * np.sin(t * TAU * 5), 5.6 - 3.2 * t], -1)
        tube(np.concatenate([curve([(0, 0, 7.1), (-0.1, 0, 7.8), (-1.0, 0, 8.2), (-2.3, 0, 7.4), (-2.98, 0, 5.8)], 8), coil, curve([coil[-1], (-3.1, -0.3, 2.2), (-3.5, -0.4, 1.95)], 6)]), 0.13, brass, 9)
        turned([(0.42, 6.9), (0.62, 7.05), (0.62, 7.3), (0.1, 7.5)], brass, 24)
        beam((-3.6, 0.9, 0), (-3.6, 0.9, 6.0), 0.1, iron)
    flask(-3.5, 0.0, 3.0, 0.84, amber, clear, None, "cone", 0.6)
    lamp(-3.5, -1.2, 3.8, "#ffd070", 70, 0.4)
    flask(-5.8, 0.6, 3.0, 1.05, violet, clear, cork, "round", 0.6)
    flask(-7.4, 0.2, 3.0, 1.25, blue, clear, cork, "vial", 0.8)
    flask(-8.6, 0.8, 3.0, 1.15, red, clear, cork, "vial", 0.6)
    flask(5.4, 0.8, 3.0, 1.1, violet, clear, cork, "cone", 0.6)
    flask(6.8, 0.2, 3.0, 1.15, amber, clear, cork, "vial", 0.75)
    # Mortar, herbs, candles, a book and a skull.
    bowl_of = matter("#4c5450", "#98a49c", "#dce8dc", scale=1.4, bump=0.4)
    with group(3.0, -0.5, 3.0):
        turned([(0.5, 0), (0.62, 0.1), (0.42, 0.24), (0.9, 0.7), (1.05, 1.3), (0.92, 1.32), (0.8, 0.9), (0.01, 0.6)], bowl_of, 34)
        turned([(0.86, 1.02), (0.01, 1.2)], matter("#1c4c18", "#4c9430", "#a4d858", scale=3.0), 26)
        tube([(0.15, 0, 0.8), (0.95, 0.1, 2.3)], [0.24, 0.13], bowl_of, 14)
        sphere(0.97, 0.1, 2.35, 0.17, bowl_of, 2)
    for x, y, h, k in ((-10.2, 0.4, 1.2, 1), (-10.9, 1.0, 0.8, 2), (8.0, 1.0, 1.1, 3), (1.75, 1.8, 0.8, 5)):
        candle(x, y, 3.0, h, matter("#c0a070", "#f0dcb0", "#fff6dc", scale=2.0), k, 60)
        halo(x, y - 0.3, 3.3 + h, 1.8, "#ffc860", 0.4)
    skull(-6.7, -0.9, 3.0, 0.62, matter("#8a7a58", "#d8c89c", "#fff4d4", scale=1.4), matter("#0c0806"), 0.3)
    for k, c in enumerate(("#7a1c18", "#1c3c6c", "#2c5c2c")):
        block(-9.0 + 0.1 * k, -0.7, 3.0 + 0.3 * k, (1.7, 1.2, 0.28), matter(c, c, "#e8dcb8", scale=0.4, bump=0.2), turn=0.2 * k - 0.1, bevel=0.03)
    herbs = foliage("#24501c", "#5c9434", "#bce070")
    for x, k in ((-4.4, 1), (-9.6, 2), (4.2, 3), (9.6, 4), (-13.4, 5)):
        tube([(x, 5, 13.5), (x, 5, 10.6)], 0.04, cork, 5)
        bush([(x + 0.12 * math.sin(j), 5, 10.6 - 0.24 * j) for j in range(8)], herbs, 0.42, 80, 0.32, k)
    for x, y in ((-15.4, 2.6), (12.4, 3), (-22.4, 3)):
        barrel(x, y, 0, 0.95, 2.5, wood, iron)
    crate(-13.2, 2.4, 0, 2.2, planks(), 0.2, dark)
    sun((0.35, -0.7, -0.6), "#c8e8ff", 0.8, 0.1)
    panel((-7, -13, 13), (0, 1, 5), "#fff0dc", 4600, 5)
    lamp(-16, -5, 8, "#b0ffd0", 1500, 2.0)
    lamp(-29, -5, 8, "#a0e8d8", 1100, 2.0)
    lamp(12, -5, 8, "#b0ffd0", 1100, 2.0)
    smoke(0.2, -0.5, 7.8, 3.4, 5.0, "#90e8b0", 0.35, 3, 0.1)
    sparks((0, 0, 6), (5, 2, 2.4), 70, "#a0ffc0", 5, (0.014, 0.04), 3)
    return {"exposure": 0.1, "glow": 0.75, "shadows": (0.0, 0.004, 0.01), "left": 0.42}


@picture("ProfEnchanting")
def enchanting():
    shot(13, 42, 2.8, 0.24)
    fog("#6a50b0", "#2c2c70", near=41, range=80, top=13, most=0.87)
    backdrop((0, "#2c2060"), (1, "#0c0c30"), stars=1.0, seed=4.0)
    ambient("#7c74c8", "#584480", 0.6)
    stone, pale = masonry("#1c1a30", "#474266", "#8c84b0", (1.5, 0.7), scale=0.4), matter("#38345a", "#8078b0", "#d8d0f4", scale=0.6, bump=0.5)
    hall(stone, masonry("#14122a", "#3a3660", "#6c64a0", (1.8, 0.9), scale=0.35, rough=0.4), 17, 12, 7, 0.75, streaks(((0.0, "#1c1c78"), (0.5, "#5c50d8"), (1.0, "#d0c0ff")), 0.75, (0.5, 0.5, 0.3)), 9, pale, skip=(0,))
    plate(arch(6.0, 12.6, "gothic"), (), 0.5, matter("#0c0a24", "#1c1848", "#3c3478", scale=0.6, bump=0.3), 0.04, 0, 11.3)
    plate(arch(6.9, 13.3, "gothic"), [arch(6.0, 12.6, "gothic")], 0.8, pale, 0.08, 0, 11.0)
    rune, violet, silver = lit("#f0d8ff", 8, "#a050ff"), gem("#7a30e0", "#e0a0ff", 2.6), gold(0.25)
    shine, wood, dark = lit("#ffffff", 5, "#b070ff"), planks("#1c1226", "#4c3450", "#7c5c80", (3, 0.5)), timber("#120c18", "#382848", "#645078")
    # The stand, the circle on the floor and the crystal among its rings.
    for k in range(3):
        turned([(4.2 - 0.8 * k, 0.32 * k - 0.1), (4.2 - 0.8 * k, 0.32 * k + 0.26), (0.01, 0.32 * k + 0.3)], pale, 8, 0, 1.2, smooth=False)
    for r, w in ((5.4, 0.05), (4.75, 0.03)):
        ring = np.linspace(0, TAU, 90)
        tube(np.stack([r * np.cos(ring), 1.2 + r * np.sin(ring), 0 * ring + 0.06], -1), w, rune, 6, caps=False)
    turned([(1.5, 0.9), (1.5, 1.2), (0.75, 1.5), (0.55, 2.2), (0.75, 2.9), (1.45, 3.2), (1.5, 3.5), (1.2, 3.55), (0.01, 3.4)], pale, 36, 0, 1.2)
    turned([(1.1, 3.5), (0.01, 3.56)], shine, 30, 0, 1.2)
    with group(0, 1.2, 4.3):
        corners = [(1.15 * math.cos(TAU * k / 6 + 0.3), 1.15 * math.sin(TAU * k / 6 + 0.3)) for k in range(6)]
        for low, high, sign in ((2.2, 5.4, 1), (2.2, 0.0, -1)):
            points = [(x, y, low) for x, y in corners] + [(x * 0.42, y * 0.42, low + (high - low) * 0.8) for x, y in corners] + [(0, 0, high)]
            faces = [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k)[::sign] for k in range(6)] + [(6 + k, 6 + (k + 1) % 6, 12)[::sign] for k in range(6)]
            mesh(points, faces, violet, False)
        sphere(0, 0, 2.2, 0.55, shine, 3)
        for k, (r, lean, tip) in enumerate(((2.5, 0.5, 0.35), (3.0, -0.6, 0.25), (3.5, 0.12, 0.5))):
            with group(0, 0, 2.3, 0, 1.0, lean, tip):
                a = np.linspace(0, TAU, 80)
                tube(np.stack([r * np.cos(a), r * np.sin(a), 0 * a], -1), 0.12, silver, 9, caps=False)
                for j in range(9):
                    b = TAU * j / 9 + k
                    x, y = r * math.cos(b), r * math.sin(b)
                    sphere(x, y, 0, 0.2, rune if j % 3 else silver, 2)
        lamp(0, -2.6, 2.4, "#b070ff", 620, 1.0)
        halo(0, 1.4, 2.4, 9.5, "#b080ff", 0.3)
    # Runes in the air.
    signs = (((-0.3, -0.5), (0.0, 0.5), (0.3, -0.5)), ((-0.25, -0.5), (-0.25, 0.5), (0.25, 0.1), (-0.25, -0.1)), ((-0.3, 0.4), (0.3, 0.0), (-0.3, -0.4)), ((0, -0.5), (0, 0.5), (0.3, 0.2), (0, 0.0), (-0.3, 0.2)), ((-0.3, 0.5), (0.3, 0.5), (-0.3, -0.5), (0.3, -0.5)))
    for k in range(11):
        a = math.pi * (0.04 + 0.92 * k / 10)
        with group(6.1 * math.cos(a), 1.4, 5.6 + 5.6 * math.sin(a), 0.0, 0.8):
            tube([(p, 0, q) for p, q in signs[k % 5]], 0.07, rune, 6)
    for x, y, h, k in ((-4.6, 0.2, 2.9, 1), (4.8, 0.4, 3.0, 2), (-9.4, 1.4, 3.4, 3), (9.8, 2.0, 3.4, 4), (-14.6, 1.6, 3.2, 5), (-21, 2, 3.6, 6), (3.5, -1.0, 1.3, 7), (-3.4, -1.1, 1.2, 8)):
        crystals(x, y, h, violet, 8, -0.1, k)
        lamp(x, y - 1.6, h * 0.5, "#a060ff", 90 * h, 0.6)
    # A desk with books and dust, candles, tapestries.
    table(-7.0, 3.4, 2.6, 5.4, 2.4, wood, dark)
    for k, c in enumerate(("#4a1c6c", "#1c2c7c", "#7a1c50", "#1c5c6c")):
        block(-8.3 + 0.08 * k, 3.2, 2.6 + 0.26 * k, (1.6, 1.2, 0.25), matter(c, c, "#e8dcf8", scale=0.4, bump=0.2), turn=0.25 * k - 0.3, bevel=0.03)
    clear = glass("#e8dcff")
    flask(-6.4, 3.0, 2.6, 0.7, lit("#fff0b0", 3, "#e0a030"), clear, dark, "cone", 0.6)
    flask(-5.4, 3.2, 2.6, 0.62, lit("#d8c0ff", 3, "#7040e0"), clear, dark, "round", 0.6)
    for x, y, h, k in ((-7.4, 2.7, 0.7, 1), (-9.2, 3.0, 0.9, 2)):
        candle(x, y, 2.6, h, matter("#a090b8", "#f0e4ff"), k, 50)
        halo(x, y - 0.3, 2.9 + h, 1.7, "#ffc880", 0.4)
    books(8.2, 9.6, 0, 5.2, 9.6, 6, dark, [matter(c, c, "#a090c0", scale=0.4, bump=0.2) for c in ("#4a1c6c", "#1c2c7c", "#7a1c50", "#1c5c6c", "#6c5418")], 3, deep=1.2)
    books(-13.8, 9.6, 0, 5.2, 9.6, 6, dark, [matter(c, c, "#a090c0", scale=0.4, bump=0.2) for c in ("#4a1c6c", "#1c2c7c", "#7a1c50", "#1c5c6c", "#6c5418")], 5, deep=1.2)
    for x in (-3.5, 3.5, -10.5, -17.5):
        drape(x, 9.9, 12.4, 1.8, 6.6, cloth("#1c0c40", "#4c28a0", "#d8b0ff"), 0.08, int(x) + 40)
    ray(-2.6, 6, 15, 5.5, 15, "#c0a0ff", 0.16, 0.2, 2)
    panel((-7, -12, 13), (0, 2, 5), "#f0e4ff", 2200, 5)
    sparks((0, 0, 6.4), (3.4, 2, 2.6), 90, "#e0b0ff", 7, (0.012, 0.045), 3)
    return {"exposure": 0.15, "glow": 0.85, "shadows": (0.003, 0.0, 0.014), "left": 0.42}


@picture("ProfFirstAid")
def first_aid():
    shot(7.8, 25, 2.2, 0.26)
    fog("#c08c60", "#4c4c78", near=25, range=54, top=8, most=0.88, shine="#ffe0b0", halo=0.4, tight=20)
    backdrop((0, "#f0b080"), (0.35, "#a87478"), (0.8, "#3c3c70"), (1, "#1c2048"), clouds=("#ffcc9c", "#4c4470", 0.55, 2.5), glow=((0.62, 0.36), "#ffe0a8", 0.5, 0.9), stars=0.6, seed=9.0)
    ambient("#8c98c8", "#a07c58", 0.65)
    canvas, wood, iron = matter("#8a7858", "#dccba4", "#fff8e0", scale=0.8, bump=0.3), timber("#241409", "#6a4424", "#a87444"), metal()
    leather, dark, brass = matter("#4a1c10", "#a04424", "#dc8450", scale=0.8, bump=0.4, rough=0.55), matter("#2c120a", "#6a2c18", "#a05c38", scale=1.2, bump=0.4), metal("#4a2c10", "#a86c28", "#f4c068", rough=0.35, scale=0.5)
    linen, boards = matter("#a89878", "#f0e6cc", "#ffffff", scale=2.4, bump=0.35), planks("#2c190c", "#74481f", "#b87c44", (3, 0.5), scale=0.8)
    lawn = matter("#2c2a14", "#5c5a2c", "#949050", scale=0.4, bump=0.8)
    height = lambda x, y: 0.08 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 1.4 * np.clip((np.hypot(x, y) - 9) / 11, 0, 1.3) * (0.4 + 0.8 * fbm(np.stack([x * 0.1, y * 0.1, 0 * x + 6], -1), 3))
    land(height, lawn, (-48, 30), (-27, 70))
    table(-0.4, 0.4, 1.35, 9.6, 2.8, boards, wood, 3)
    # The bag of the healer: a heart, two bands that cross.
    with group(0.1, 0.5, 1.35, 0.06):
        block(0, 0, 0, (3.3, 1.5, 2.3), leather, bevel=0.22)
        skin(lambda u, v: ((u - 0.5) * 3.36, -0.78 - 0.02 + 0 * u + 0.1 * np.sin(v * math.pi), 2.32 - 0.95 * v - 0.12 * np.sin(u * math.pi)), 20, 8, dark)
        block(0, 0.02, 2.16, (3.36, 1.52, 0.2), dark, bevel=0.09)
        for s in (-1, 1):
            block(s * 1.1, -0.8, 0.9, (0.24, 0.1, 1.3), brass, bevel=0.03)
            block(s * 1.1, -0.86, 1.1, (0.4, 0.1, 0.34), brass, bevel=0.04)
            sphere(s * 1.0, 0, 2.4, 0.14, brass, 2)
        tube(curve([(-1.0, 0, 2.4), (-0.9, 0, 2.95), (0, 0, 3.12), (0.9, 0, 2.95), (1.0, 0, 2.4)], 8), 0.12, dark, 9)
        heart = [(0.68 * 16 * math.sin(t) ** 3 / 16, 0.68 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16) for t in np.linspace(0, TAU, 60, endpoint=False)]
        plate([(p * 1.24, q * 1.24) for p, q in heart][::-1], (), 0.1, linen, 0.03, 0, -0.93, 1.05)
        plate(heart[::-1], (), 0.16, lit("#ff8070", 1.3, "#c01818"), 0.05, 0, -0.97, 1.05)
        for a in (-0.6, 0.6):
            with group(0, -1.06, 1.05, lean=a):
                block(0, 0, -0.42, (0.2, 0.05, 0.84), linen, bevel=0.02)
        lamp(0, -2.2, 1.2, "#ff8a70", 26, 0.4)
    # Rolls of bandage.
    def roll(x, y, z, size, lie=False, turn=0.0):
        with group(x, y, z, turn, size):
            if lie:
                with group(0, 0, 0.5, tip=math.pi / 2):
                    turned([(0.14, -0.45), (0.5, -0.45), (0.5, 0.45), (0.14, 0.45)], linen, 34)
                    t = np.linspace(0, TAU * 5, 120)
                    tube(np.stack([(0.14 + 0.36 * t / t[-1]) * np.cos(t), (0.14 + 0.36 * t / t[-1]) * np.sin(t), 0 * t + 0.455], -1), 0.014, dark, 5)
            else:
                turned([(0.14, 0.9), (0.5, 0.9), (0.5, 0.0), (0.01, 0.0)], linen, 34)
                t = np.linspace(0, TAU * 5, 120)
                tube(np.stack([(0.14 + 0.36 * t / t[-1]) * np.cos(t), (0.14 + 0.36 * t / t[-1]) * np.sin(t), 0 * t + 0.905], -1), 0.014, dark, 5)
    for x, y, z, s, lie, t in ((-2.6, -0.1, 1.35, 1.05, False, 0), (-2.55, 0.0, 2.3, 0.95, True, 0.1), (-3.6, 0.2, 1.35, 0.95, True, -0.15), (2.6, -0.1, 1.35, 1.0, True, 0.2), (3.55, 0.3, 1.35, 0.95, False, 0), (2.9, 0.75, 1.35, 1.0, False, 0)):
        roll(x, y, z, s, lie, t)
    clear, cork = glass(), matter("#5a3c1c", "#a87c4c", "#dcb482", scale=2.4, bump=0.4)
    flask(-4.4, 0.6, 1.35, 0.62, lit("#ffb0a0", 2.0, "#d01c18"), clear, cork, "vial", 0.8)
    flask(4.2, 0.0, 1.35, 0.62, lit("#b8ffb0", 2.0, "#18a048"), clear, cork, "vial", 0.7)
    candle(-1.95, 0.9, 1.35, 0.8, matter("#c0a070", "#f0dcb0"), 3, 26)
    halo(-1.95, 0.5, 2.4, 1.6, "#ffc860", 0.4)
    # The tent with a cot, lanterns, crates.
    with group(-0.2, 5.6, 0):
        for x in (-5.2, 5.2):
            beam((x, 0, -0.2), (x, 0, 5.0), 0.13, wood)
            beam((x, 3.4, -0.2), (x, 3.4, 5.0), 0.13, wood)
        skin(lambda u, v: ((u - 0.5) * 11.4, -0.9 + 5.4 * v, 5.0 + 1.6 * np.sin(v * math.pi) - 0.18 * np.sin(u * math.pi * 3) ** 2), 40, 14, canvas)
        skin(lambda u, v: ((u - 0.5) * 11.0, 4.0 + 0.16 * np.sin(u * 40), 5.2 * (1 - v)), 60, 4, canvas)
        for s in (-1, 1):
            skin(lambda u, v, s=s: (s * (5.4 - 0.9 * np.sin(v * math.pi * 0.5) * u + 0.1 * np.sin(u * 22)), -0.8 + 0.4 * np.sin(u * 12) * 0.3, 5.0 * (1 - v)), 30, 12, canvas)
        block(1.4, 1.6, 0.7, (4.2, 1.5, 0.3), linen, bevel=0.1)
        block(-0.2, 1.6, 0.95, (0.9, 1.2, 0.35), linen, bevel=0.14)
        block(2.2, 1.55, 0.96, (2.6, 1.6, 0.12), matter("#5a0e0a", "#b8281a", "#e85c40", scale=1.0), bevel=0.04)
        for a in (-0.5, 3.3):
            block(a, 1.6, 0, (0.2, 1.3, 0.75), wood)
        lantern(0, 0.6, 3.6, iron, lit("#ffd070", 8, "#ff9428"), 300, 0.32, hang=1.2)
        halo(0, 0, 3.9, 3.4, "#ffc860", 0.4)
        lamp(-3.0, 1.4, 3.4, "#ffb060", 220, 0.8)
    for x, y, s in ((-6.4, 1.6, 1.4), (-7.9, 2.0, 1.2), (6.6, 1.8, 1.4), (-13.4, 2.6, 1.5)):
        crate(x, y, ground(height, x, y), s, boards, x, wood)
    for x, y in ((-9.6, 1.6), (8.0, 1.4)):
        barrel(x, y, ground(height, x, y), 0.55, 1.4, boards, iron)
    for x, y, r, h, k in ((-14.6, 7, 2.2, 3.9, 1), (11.4, 7, 2.1, 3.6, 2), (-21, 7, 2.3, 4.0, 3)):
        tent(x, y, r, h, canvas, wood, ground(height, x, y), 0.2, k, 260, matter("#5a0e0a", "#b8281a", "#e85c40", scale=1.0))
    grass(9000, (-32, 20), (-9, 9), 0.4, foliage("#3a3c18", "#74783c", "#bcb870"), height, 5, ((0, 2, 5.4),), 0.4, 0.024)
    forest(scatter(50, (-66, 42), (18, 52), 4, (), (0.8, 1.3)), 6.4, timber(), foliage("#241c28", "#4c3c40", "#8c7058"), 3, None, 3, height)
    sun((-0.3, 0.8, -0.34), "#ffd0a0", 1.6, 0.06)
    panel((-5, -8, 7), (0, 0, 2.4), "#fff4e4", 1100, 3.4)
    sparks((0, 0, 3), (6, 3, 1.6), 50, "#ffe8b0", 2.4, (0.008, 0.022), 3)
    return {"exposure": 0.05, "glow": 0.75, "shadows": (0.004, 0.0, 0.012), "left": 0.4}


@picture("ProfFishing")
def fishing():
    shot(11, 36, 2.4, 0.26)
    fog("#5c90b0", "#26366c", near=35, range=86, top=10, most=0.92, shine="#e8f4ff", halo=0.5, tight=24)
    backdrop((0, "#8cb8cc"), (0.3, "#4c80a8"), (1, "#0c1640"), clouds=("#a0c4d4", "#1c2c58", 0.55, 2.5), glow=((0.58, 0.55), "#e8f4ff", 0.55, 0.85), disc=((0.575, 0.6), "#fbf8e4", 0.5, 1.15), stars=1.2, seed=9.0)
    ambient("#6c94c0", "#30485c", 0.5)
    wood, dark, iron, warm = timber("#20130a", "#5c3c22", "#94683c"), planks("#1c1009", "#5c3c22", "#946c44", (2, 0.4), scale=0.8), metal(), lit("#ffd070", 9, "#ff9428")
    scale_of, belly, cord = matter("#2c5c70", "#6ca8b8", "#e0f4f0", scale=2.0, rough=0.25, metal=0.4, bump=0.2, vary=0.0), matter("#c0d0c8", "#f8fff4", scale=2.0), matter("#8c8468", "#f0ecd8", scale=2.0)
    sea(water("#12445c", rough=0.06, waves=0.3, scale=0.8), 0.32, 0.1, (-150, 100), (-60, 380))
    # The pier.
    for k in range(17):
        block(3.2 + 0.62 * (k - 2), 1.0, 0.9, (0.57, 3.4, 0.16), dark, 0.08, k, 0.02 * math.sin(k * 3), cuts=3)
    for x in (2.2, 5.6, 9.0, 12.4):
        for y in (-0.6, 2.6):
            beam((x, y, -1.6), (x + 0.04, y, 1.75 if y < 0 else 2.2), 0.19, wood, seed=int(x))
            turned([(0.24, 1.2), (0.24, 1.36)], cord, 14, x, y)
    # The rod, its line and the fish that jumps.
    rod = curve([(4.6, 0.4, 1.1), (3.4, 0.3, 3.4), (1.6, 0.2, 6.2), (-0.4, 0.1, 8.0), (-1.7, 0, 8.3)], 9)
    tube(rod, [0.12, 0.1, 0.07, 0.045, 0.02], wood, 9)
    tube(rod[:8], 0.15, matter("#5a1c10", "#a84428", scale=2.0), 9)
    with group(4.05, 0.05, 2.2):
        gear(0, 0, 0, 0.42, 12, metal("#4a2c10", "#a86c28", "#f4c068", rough=0.3), 0.26, holes=0)
    for k in (12, 18, 24, 30):
        ring = np.linspace(0, TAU, 14)
        p = rod[k]
        tube(np.stack([p[0] + 0.1 * np.cos(ring) - 0.05, p[1] + 0 * ring - 0.05, p[2] - 0.12 + 0.1 * np.sin(ring)], -1), 0.018, iron, 5, caps=False)
    line = curve([(-1.7, 0, 8.3), (-1.9, -0.1, 6.0), (-1.75, -0.1, 4.35)], 10)
    tube(line, 0.03, cord, 5)
    with group(-1.35, -0.2, 3.1, 0.1, 1.95, -0.72):
        sculpt([("ball", (0, 0, 0), (0.95, 0.27, 0.42)), ("ball", (-0.55, 0, 0.02), (0.5, 0.24, 0.32)), ("bone", (0.7, 0, 0), (1.16, 0, 0.02), 0.2, 0.09)], scale_of, 0.03, 0.08, (0.1, 0.02))
        plate([(1.05, 0.0), (1.62, 0.52), (1.5, 0.05), (1.62, -0.46)], (), 0.05, scale_of, 0.015)
        plate([(-0.3, 0.36), (0.05, 0.78), (0.42, 0.6), (0.45, 0.3)], (), 0.05, scale_of, 0.015)
        plate([(-0.1, -0.36), (0.12, -0.74), (0.4, -0.3)], (), 0.05, scale_of, 0.015)
        sphere(-0.72, -0.21, 0.1, 0.075, lit("#fff8d8", 1.4), 2)
        sphere(-0.73, -0.27, 0.1, 0.04, matter("#040404"), 2)
        skin(lambda u, v: (-0.8 + 1.4 * u, -0.15 - 0.09 * np.sin(v * math.pi * 0.5) * np.sin(u * math.pi), -0.1 - 0.3 * v * np.sin(u * math.pi) ** 0.5), 16, 5, belly)
    pick = dice(6)
    drop = lit("#e8fbff", 2.0, "#80c0e0")
    for k in range(110):
        a, up = pick.uniform(0, TAU), pick.random() ** 1.6
        far = 0.5 + 1.2 * up + pick.uniform(-0.15, 0.2)
        sphere(-0.9 + far * math.cos(a), -0.2 + far * 0.6 * math.sin(a), 2.5 * up * pick.uniform(0.5, 1.0) + 0.05, pick.uniform(0.02, 0.075), drop, 1)
    for r in (0.9, 1.6, 2.5, 3.5):
        ring = np.linspace(0, TAU, 60)
        tube(np.stack([-0.9 + r * np.cos(ring), -0.2 + r * 0.8 * np.sin(ring), 0 * ring + 0.07], -1), 0.06 / (0.6 + r * 0.4), drop, 5, flat=0.4, caps=False)
    # Lantern, bucket, basket, a boat and the shore.
    beam((9.0, 2.6, 1.0), (9.0, 2.6, 5.3), 0.13, wood)
    beam((9.0, 2.6, 5.1), (7.9, 2.4, 5.1), 0.08, wood)
    lantern(7.95, 2.3, 3.9, iron, warm, 420, 0.4, hang=0.4)
    halo(7.95, 1.9, 4.3, 3.8, "#ffc860", 0.45)
    barrel(6.2, 1.0, 1.06, 0.55, 1.0, planks("#2c190c", "#74481f", "#b87c44", (2, 0.3)), iron)
    for a, b, l in ((6.05, 0.9, 0.3), (6.4, 1.1, -0.25), (6.2, 1.3, 0.05)):
        with group(a, b, 1.95, 0.2, 0.75, l + math.pi / 2):
            sculpt([("ball", (0, 0, 0), (0.8, 0.2, 0.32))], scale_of, 0.05, 0.08)
            plate([(-0.7, 0.0), (-1.15, 0.4), (-1.05, 0.0), (-1.15, -0.4)], (), 0.05, scale_of, 0.015)
    crate(8.4, 1.4, 1.06, 1.2, dark, 0.2, wood)
    boat(-7.4, 2.6, 0.05, 5.4, dark, 0.25)
    with group(-6.4, 2.6, 0.9):
        beam((0.6, 0, -0.2), (0.6, 0, 2.6), 0.08, wood)
        lantern(0.55, -0.2, 2.0, iron, warm, 160, 0.26)
        halo(0.55, -0.4, 2.3, 2.6, "#ffc860", 0.4)
    reeds = foliage("#1c3c30", "#4c7850", "#a8c078")
    for x, y, k in ((-4.6, -3.4, 1), (3.6, -4.2, 2), (-11.4, -2.6, 3), (-16.6, 1.0, 4), (10.4, -3.0, 5), (-21, -1, 6)):
        grass(150, (x - 1.3, x + 1.3), (y - 0.8, y + 0.8), 1.9, reeds, None, k, (), 0.0, 0.05, 0.35)
        pick = dice(k)
        for j in range(7):
            a, b, h = x + pick.uniform(-1, 1), y + pick.uniform(-0.6, 0.6), pick.uniform(1.6, 2.4)
            tube([(a, b, 0), (a + 0.05, b, h)], 0.025, wood, 5)
            tube([(a + 0.05, b, h - 0.1), (a + 0.06, b, h + 0.42)], [0.07, 0.075, 0.02], matter("#241208", "#6a3c1c", scale=2.0), 8)
        for j in range(4):
            a, b = x + pick.uniform(-2.6, 2.6), y - pick.uniform(0.2, 1.4)
            turned([(0.5, 0.1), (0.3, 0.12), (0.01, 0.1)], matter("#1c4c30", "#4c8c50", "#9cc878", scale=2.0), 18, a, b)
    for x, y, r, h, k in ((-120, 210, 70, 46, 3), (-40, 230, 60, 38, 5), (90, 200, 70, 52, 8), (30, 240, 60, 34, 9)):
        mount(x, y, r, h, matter("#243058", "#48608c", "#90a8c8", scale=0.03), -3, k)
    shore = lambda x, y: -0.6 + 3.2 * np.clip((y - 62 - 10 * np.sin(x * 0.03)) / 24, 0, 1)
    land(shore, matter("#0f1f28", "#20404a", "#3c6468", scale=0.2), (-110, 80), (50, 110), (200, 40))
    forest(scatter(90, (-104, 74), (72, 100), 4, (), (1.0, 1.7)), 9, timber(), foliage("#0f2434", "#23485c", "#40707c"), 3, None, 3, shore)
    sun((0.2, 0.85, -0.42), "#dcecff", 2.2, 0.04)
    panel((-6, -10, 9), (0, 0, 4), "#e4f0ff", 1500, 4)
    sparks((0, 1, 3), (9, 4, 2), 40, "#fff0a0", 5, (0.012, 0.028), 3)
    return {"exposure": 0.25, "glow": 0.8, "shadows": (0.0, 0.003, 0.014), "left": 0.4}


@picture("ProfHerbalism")
def herbalism():
    shot(8, 26, 1.9, 0.22)
    fog("#7cc890", "#2c6470", near=25, range=54, top=8, most=0.9, shine="#f8ffd0", halo=0.5, tight=20)
    backdrop((0, "#b8e8a8"), (0.4, "#5cac94"), (1, "#154858"), glow=((0.62, 0.6), "#f8ffd0", 0.6, 0.85), clouds=("#ccf0b0", "#2c6c74", 0.4, 2.3), seed=4.0)
    ambient("#88c4b0", "#4c7c3c", 0.65)
    bark, leaves, fronds = matter("#1a130a", "#4c3c22", "#8c7a4c", scale=0.8, stretch=(1, 1, 0.3), bump=1.0, top=("#5a9a30", 0.45)), foliage("#14420f", "#3c9428", "#b0e858"), foliage("#1c5014", "#50a82c", "#c8f068")
    lawn, stone = matter("#14290c", "#356420", "#78a03c", scale=0.5, bump=0.9), matter("#22302a", "#5c6c5c", "#a8b89c", scale=0.6, bump=0.9, top=("#5a9a30", 0.55), detail=8)
    height = lambda x, y: 0.55 * np.exp(-(x ** 2 + (y - 0.6) ** 2) / 4) + 0.1 * fbm(np.stack([x * 0.5, y * 0.5, 0 * x], -1), 4) + 1.1 * np.clip((np.hypot(x, y) - 6) / 8, 0, 1.2) * (0.6 + 0.6 * fbm(np.stack([x * 0.14, y * 0.14, 0 * x + 5], -1), 3))
    land(height, lawn, (-42, 26), (-24, 56))
    stem, leaf = matter("#1c4c18", "#54943c", "#b4e070", scale=1.4, bump=0.3), matter("#164a18", "#48a038", "#c0f078", scale=1.0, bump=0.35, stretch=(1, 4, 1))
    outer, inner, heart = lit("#ffd0f8", 1.15, "#b03cc8"), lit("#ffffff", 1.6, "#ff90e0"), lit("#fff8b0", 6, "#ffb830")
    # The rare flower.
    with group(0, 0.6, 0.5):
        stalk = curve([(0.1, 0, -0.1), (0.35, 0, 1.3), (-0.05, 0, 2.6), (0.0, 0, 3.7)], 8)
        tube(stalk, [0.17, 0.13, 0.1, 0.14], stem, 12)
        for k in range(7):
            a = TAU * k / 7 + 0.3
            petal(2.4 - 0.5 * (k % 2), 0.95, 0.95, 1.5, leaf, a, cup=0.3)
        for k, (h, a) in enumerate(((1.3, 0.2), (1.9, 3.3))):
            p = stalk[int(h / 3.7 * 24)]
            petal(1.35, 0.6, 0.9, 1.4, leaf, a, p[0], p[1], p[2], cup=0.3)
        with group(0, 0, 3.7, tip=0.62):
            for k in range(7):
                petal(2.1, 1.25, 0.55, 0.75, outer, TAU * k / 7, cup=0.32, notch=0.16)
            for k in range(6):
                petal(1.35, 0.85, 1.05, 0.75, inner, TAU * (k + 0.5) / 6, 0, 0, 0.06, cup=0.36)
            turned([(0.01, 0.42), (0.24, 0.36), (0.34, 0.16), (0.2, 0.0)][::-1], heart, 24)
            pick = dice(3)
            for k in range(26):
                a, r = pick.uniform(0, TAU), pick.uniform(0.1, 0.4)
                tip = (r * 1.7 * math.cos(a), r * 1.7 * math.sin(a), 0.62 + pick.uniform(0, 0.3))
                tube([(r * 0.6 * math.cos(a), r * 0.6 * math.sin(a), 0.3), tip], 0.014, heart, 4)
                sphere(*tip, 0.05, heart, 1)
        lamp(0, -1.4, 4.2, "#ffb0f0", 90, 0.6)
        halo(0, -0.5, 4.2, 6.4, "#ffc0f0", 0.32)
    # Buds and smaller flowers, a basket with the harvest.
    for x, y, h, c, k in ((-1.9, 0.4, 1.9, "#ff90e0", 1), (1.9, 0.2, 2.1, "#ff90e0", 2), (-3.0, 1.2, 1.5, "#90b8ff", 3), (3.1, 1.2, 1.7, "#90b8ff", 4), (-5.4, 0.6, 1.7, "#ffd860", 5), (5.4, 1.2, 1.7, "#ffd860", 6), (-7.4, 1.0, 1.9, "#ff90e0", 7), (-9.4, 0.6, 1.6, "#90b8ff", 8), (-12, 1, 1.8, "#ffd860", 9), (7.4, 1.0, 1.8, "#ff90e0", 10), (-15, 1.0, 1.9, "#ff90e0", 11)):
        z = ground(height, x, y)
        lean = 0.3 * (-1) ** k
        tip = (x + lean, y - 0.1, z + h)
        tube(curve([(x, y, z), (x + lean * 0.2, y, z + h * 0.6), tip], 6), [0.055, 0.035], stem, 8)
        for j in range(3):
            petal(0.75, 0.3, 1.0, 1.3, leaf, TAU * j / 3 + k, x, y, z, cup=0.3)
        with group(*tip, 0, 1.0, 0.0, 0.7):
            for j in range(6):
                petal(0.52, 0.36, 0.6, 0.6, lit("#fff4ff", 1.0, c), TAU * j / 6, cup=0.3)
            sphere(0, 0, 0.09, 0.12, heart, 2)
    wicker = matter("#4a2c10", "#a06c30", "#e4b468", scale=3.0, stretch=(1, 1, 3), bump=0.9)
    with group(-4.2, -0.6, ground(height, -4.2, -0.6) - 0.03, 0.2):
        turned([(0.62, 0), (0.9, 0.7), (0.98, 0.8), (0.86, 0.8), (0.6, 0.2), (0.01, 0.2)], wicker, 30)
        for h in (0.08, 0.26, 0.44, 0.62, 0.8):
            ring = np.linspace(0, TAU, 40)
            r = 0.63 + 0.32 * h / 0.8
            tube(np.stack([(r + 0.03 * np.sin(ring * 14 + h * 40)) * np.cos(ring), (r + 0.03 * np.sin(ring * 14 + h * 40)) * np.sin(ring), 0 * ring + h], -1), 0.06, wicker, 6, caps=False)
        arc = np.linspace(0, math.pi, 24)
        tube(np.stack([0.95 * np.cos(arc), 0 * arc, 0.8 + 1.15 * np.sin(arc)], -1), 0.06, wicker, 7)
        bush([(0.3 * math.cos(a), 0.3 * math.sin(a), 0.85) for a in np.linspace(0, TAU, 7)], fronds, 0.42, 60, 0.24, 2)
        for k in range(9):
            pick = dice(k + 60)
            sphere(pick.uniform(-0.5, 0.5), pick.uniform(-0.5, 0.2), 1.0 + pick.uniform(0, 0.25), 0.12, lit("#fff4ff", 1.0, ("#ff70d0", "#80a8ff", "#ffc840")[k % 3]), 2)
    for x, y, h, k in ((-6.2, 5.4, 9, 1), (6.2, 5.6, 9, 2), (-10.4, 6, 9.4, 3), (10.4, 6.4, 9, 4), (-15.6, 5.4, 10, 5), (-21, 7, 10, 6), (1.8, 11, 10, 7), (-3.4, 11, 10, 8), (15, 7, 10, 9)):
        tree(x, y, h, bark, leaves, ground(height, x, y) - 0.2, k, 0.08, 0.4, 0.5, 5600, 0.28, spread=0.8, roots=8)
    for x, y, h, r in ((-2.4, -0.7, 0.42, 0.26), (-2.9, -0.4, 0.6, 0.34), (2.6, -0.6, 0.55, 0.33), (3.2, -0.3, 0.38, 0.24), (6.4, 0.0, 0.6, 0.36), (-10.6, 0, 0.8, 0.5)):
        mushroom(x, y, h, r, matter("#7a1c10", "#d84c28", "#ff9c60", scale=2.0, bump=0.2, rough=0.4), matter("#a09070", "#f0e4c4"), ground(height, x, y) - 0.03, int(x * 3))
    grass(13000, (-26, 17), (-8, 7), 0.42, fronds, height, 5, ((0, 0.6, 1.2), (-4.2, -0.6, 1.1)), 0.32, 0.022)
    bush([(x, y, ground(height, x, y) + 0.2) for x, y in scatter_xy(24, (-24, 15), (2.4, 7.5), 8, ((0, 1, 3),))], leaves, 0.75, 250, 0.22, 2)
    boulders([(4.6, -0.4, 0.45), (-1.7, 1.8, 0.5), (1.9, 2.0, 0.55)], stone, 9)
    # Butterflies.
    for x, y, z, a, c in ((1.9, -0.7, 5.3, 0.4, "#60d0ff"), (-2.3, -0.5, 4.4, -0.5, "#ffd050"), (3.4, 0, 3.3, 0.8, "#ff90e0"), (-6.6, 0, 3.8, -0.4, "#60d0ff")):
        with group(x, y, z, a, 0.42, 0.3 * a, 0.5):
            for s in (-1, 1):
                for l, w, t in ((0.9, 0.8, 0.55), (0.65, 0.6, -0.55)):
                    petal(l, w, 0.75, 0.2, lit("#ffffff", 1.6, c), (0 if s > 0 else math.pi) + s * t, cup=0.05)
            tube([(0, -0.35, 0.02), (0, 0.4, 0.05)], [0.03, 0.06, 0.03], matter("#0c0806"), 6)
    sun((0.45, -0.6, -0.6), "#fffbe0", 2.8, 0.05)
    sun((-0.3, 0.8, -0.45), "#f0ffb8", 1.8, 0.08)
    for x, y, k in ((-2.0, 3, 2), (2.6, 5, 5), (-7, 4, 7)):
        ray(x, y, 9.6, 4.0, 9.6, "#fcffd0", 0.2, 0.26, k)
    sparks((0, 0, 3.4), (4, 2, 1.8), 130, "#fff4c0", 5, (0.008, 0.026), 3)
    return {"exposure": -0.05, "glow": 0.85, "shadows": (0.0, 0.006, 0.006), "left": 0.4}


@picture("ProfLeather")
def leather():
    shot(11, 35, 2.2, 0.22)
    fog("#d89460", "#4c4878", near=34, range=76, top=10, most=0.9, shine="#ffe0a8", halo=0.5, tight=20)
    backdrop((0, "#ffb870"), (0.32, "#d07860"), (0.7, "#604878"), (1, "#1c1c48"), clouds=("#ffc890", "#4c3c60", 0.55, 2.5), glow=((0.62, 0.32), "#ffe4a8", 0.55, 1.0), stars=0.5, seed=12.0)
    ambient("#8c8cbc", "#a0704c", 0.6)
    wood, bark, cord = timber("#241409", "#6a4424", "#a87444"), timber("#1c1009", "#4c3220", "#806040"), matter("#5a3c1c", "#b08850", "#ecd098", scale=3.0)
    raw, tanned, dark = matter("#8a5c34", "#d0a068", "#f8dca4", scale=0.8, bump=0.5), matter("#4a1f0c", "#a0542a", "#dc9054", scale=0.8, bump=0.45, rough=0.55), matter("#241008", "#5c2f18", "#985c34", scale=1.0, bump=0.4, rough=0.5)
    iron, brass = metal("#24282c", "#70787e", "#dce4e8", rough=0.3, scale=0.8), metal("#4a2c10", "#a86c28", "#f4c068", rough=0.35, scale=0.5)
    lawn = matter("#302414", "#6c5428", "#a88c48", scale=0.4, bump=0.8)
    height = lambda x, y: 0.1 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 1.7 * np.clip((np.hypot(x, y - 2) - 9) / 12, 0, 1.3) * np.clip((y + 3) / 9, 0, 1) * (0.4 + 0.8 * fbm(np.stack([x * 0.09, y * 0.09, 0 * x + 6], -1), 3))
    land(height, lawn, (-56, 36), (-33, 90))
    # The frame with the hide that dries, and its painted sun.
    with group(0, 1.2, 0):
        for s in (-1, 1):
            beam((s * 2.75, 0, -0.3), (s * 2.6, 0, 8.4), 0.2, wood, seed=s + 2)
            beam((s * 2.6, 0.1, 5.4), (s * 3.1, 2.6, -0.2), 0.13, bark, seed=s + 5)
        for h in (0.9, 7.7):
            beam((-3.3, -0.05, h), (3.3, -0.05, h + 0.12), 0.17, wood, seed=int(h))
        edge = []
        for k in range(72):
            a = TAU * k / 72
            r = 1.0 + 0.16 * math.cos(4 * (a - math.pi / 4)) + 0.05 * math.sin(9 * a) + 0.035 * math.cos(17 * a)
            edge.append((1.85 * r * math.cos(a), 2.55 * r * math.sin(a)))
        def hide(u, v):
            a = TAU * u
            place = np.array(edge + edge[:1])
            x, z = np.interp(u * 72, np.arange(73), place[:, 0]), np.interp(u * 72, np.arange(73), place[:, 1])
            return x * v, -0.05 + 0.12 * np.sin(v * math.pi) * np.cos(a * 3) - 0.1 * (1 - v), 4.35 + z * v
        skin(hide, 144, 16, raw, closed=True)
        for k in range(0, 72, 4):
            a = TAU * k / 72
            x, z = edge[k]
            c, d = math.cos(a), math.sin(a)
            reach = min(2.6 / max(1e-6, abs(c)), 3.35 / max(1e-6, abs(d)))
            tube([(x * 0.96, -0.1, 4.35 + z * 0.96), (reach * c, -0.02, 4.32 + reach * d)], 0.03, cord, 5)
            sphere(x * 0.95, -0.12, 4.35 + z * 0.95, 0.07, dark, 2)
        paint = matter("#5a1608", "#b83c18", "#f08048", scale=1.6, bump=0.2)
        plate(circle(0.62), [circle(0.44)], 0.05, paint, 0.01, 0, -0.32, 4.4)
        plate(circle(0.26), (), 0.05, paint, 0.01, 0, -0.34, 4.4)
        for k in range(8):
            a = TAU * k / 8
            plate([(0.74 * math.cos(a - 0.14), 0.74 * math.sin(a - 0.14)), (0.74 * math.cos(a + 0.14), 0.74 * math.sin(a + 0.14)), (1.12 * math.cos(a), 1.12 * math.sin(a))], (), 0.05, paint, 0.01, 0, -0.3, 4.4)
    # The bench with its tools, boots, a satchel and rolls.
    def boot(x, y, z, size, turn):
        with group(x, y, z, turn, size):
            sculpt([("bone", (0, 0, 2.0), (0, 0, 0.75), 0.46, 0.36), ("bone", (0.05, 0, 0.45), (-0.95, 0, 0.3), 0.38, 0.3), ("ball", (0.1, 0, 0.35), (0.42, 0.36, 0.4)), ("cut", (0, 0, 2.4), (0.36, 0.36, 0.7))], tanned, 0.05, 0.12)
            block(-0.38, 0, -0.02, (1.6, 0.66, 0.15), dark, bevel=0.05)
            turned([(0.47, 1.92), (0.54, 1.98), (0.54, 2.2), (0.44, 2.24)], dark, 24)
            for h in (0.9, 1.3):
                turned([(0.42, h), (0.45, h + 0.03), (0.45, h + 0.13), (0.42, h + 0.16)], dark, 24)
                block(0, -0.44, h - 0.02, (0.2, 0.06, 0.2), brass, bevel=0.02)
    table(-5.4, 0.8, 1.7, 4.8, 2.2, planks("#2c190c", "#74481f", "#b87c44", (3, 0.5), scale=0.8), wood)
    boot(-4.3, 0.5, 1.7, 0.72, 0.15)
    boot(-3.75, 1.0, 1.7, 0.72, 0.3)
    for x, y, z, r, m in ((-6.8, 0.8, 2.12, 0.42, tanned), (-6.75, 0.85, 2.9, 0.4, raw), (-5.9, 0.9, 2.08, 0.38, dark)):
        with group(x, y, z, 0.1, 1.0, 0, math.pi / 2):
            turned([(0.02, -0.95), (r, -0.95), (r, 0.95), (0.02, 0.95)], m, 26, wobble=0.05)
            turned([(r + 0.02, -0.12), (r + 0.05, -0.08), (r + 0.05, 0.08), (r + 0.02, 0.12)], cord, 26)
            t = np.linspace(0, TAU * 4, 90)
            tube(np.stack([(0.06 + (r - 0.08) * t / t[-1]) * np.cos(t), (0.06 + (r - 0.08) * t / t[-1]) * np.sin(t), 0 * t + 0.96], -1), 0.016, dark, 4)
    with group(3.7, 0.0, 0, -0.1):
        block(0, 0, 0, (2.2, 1.0, 1.7), tanned, bevel=0.2)
        plate([(-1.14, 1.74), (1.14, 1.74), (1.1, 0.95), (0.5, 0.55), (-0.5, 0.55), (-1.1, 0.95)][::-1], (), 0.14, dark, 0.05, 0, -0.55)
        block(0, -0.66, 0.5, (0.5, 0.12, 0.42), brass, bevel=0.05)
        tube(curve([(-1.05, 0, 1.6), (-0.8, 0, 2.7), (0.3, 0.1, 3.0), (1.05, 0, 1.6)], 8), 0.09, dark, 8, flat=2.0)
    for x, y, z, r, m in ((5.9, 0.8, 0.5, 0.5, raw), (6.95, 0.9, 0.5, 0.5, tanned), (6.4, 0.9, 1.35, 0.48, dark), (-9.4, 1.0, 0.5, 0.5, raw), (-10.4, 1.2, 0.5, 0.5, tanned)):
        with group(x, y, z + ground(height, x, y), 0.05, 1.0, 0, math.pi / 2):
            turned([(0.02, -1.1), (r, -1.1), (r, 1.1), (0.02, 1.1)], m, 26, wobble=0.05)
            t = np.linspace(0, TAU * 4, 90)
            tube(np.stack([(0.06 + (r - 0.08) * t / t[-1]) * np.cos(t), (0.06 + (r - 0.08) * t / t[-1]) * np.sin(t), 0 * t + 1.11], -1), 0.018, dark, 4)
    # Two smaller frames, tents, a fire with its pot, lanterns.
    for x, y, s, m in ((-12.6, 3.4, 0.78, tanned), (9.8, 3.6, 0.78, tanned), (-19, 4, 0.8, raw)):
        with group(x, y, ground(height, x, y), 0.12, s):
            for a in (-2.4, 2.4):
                beam((a, 0, -0.4), (a, 0, 6.4), 0.17, bark)
            beam((-2.8, 0, 6.0), (2.8, 0, 6.0), 0.15, bark)
            skin(lambda u, v: ((u - 0.5) * (4.0 - 0.8 * np.sin(v * math.pi)), 0.1 * np.sin(u * 9), 5.8 - 4.4 * v - 0.35 * np.abs(np.sin(u * 7)) * v), 40, 14, m)
    for x, y, r, h, k in ((-16, 9, 2.8, 5.2, 1), (13.4, 9, 2.8, 5.2, 2), (-26, 9, 3.0, 5.4, 3), (6.0, 11, 2.7, 5.0, 4)):
        tent(x, y, r, h, tanned, wood, ground(height, x, y), 0.2, k, 420, matter("#5a1608", "#b83c18", "#f08048", scale=1.0))
    fire(-8.2, -0.2, ground(height, -8.2, -0.2) + 0.1, 1.7, 1.3, 5, 420)
    for k in range(6):
        a = TAU * k / 6
        tube([(-8.2 + 0.8 * math.cos(a), -0.2 + 0.6 * math.sin(a), 0.05), (-8.2 + 0.1 * math.cos(a), -0.2, 0.42)], 0.12, bark, 7)
    for x in (2.05, -2.05):
        lantern(x, 0.9, 6.2, metal(), lit("#ffd070", 9, "#ff9428"), 160, 0.26, hang=1.0)
        halo(x, 0.6, 6.4, 2.4, "#ffc860", 0.4)
    grass(9000, (-38, 25), (-11, 11), 0.42, foliage("#4a3c18", "#8c743c", "#d0b46c"), height, 5, ((0, 1, 3), (-5.4, 0.8, 3)), 0.45, 0.026)
    for x, y, h, k in ((-34, 60, 11, 3), (30, 56, 11, 5), (-58, 70, 12, 7), (10, 74, 11, 9)):
        tree(x, y, h, bark, foliage("#2c3014", "#5c6028", "#a89c50"), ground(height, x, y) - 0.2, k, 0.05, 0.3, 0.55, 5000, 0.6, flat=0.35, spread=0.95)
    for x, y, r, h, k in ((-130, 210, 80, 40, 3), (90, 200, 80, 44, 5)):
        mount(x, y, r, h, matter("#5c3c50", "#8c5c5c", "#c08c78", scale=0.04), -4, k, 0.8, flat=0.55)
    sun((-0.2, 0.8, -0.32), "#ffcc90", 2.0, 0.05)
    panel((-5, -10, 9), (0, 0, 3.4), "#fff0dc", 2300, 4)
    sparks((-8.2, -0.2, 2.4), (0.5, 0.4, 1.0), 40, "#ffb050", 8, (0.012, 0.034), 3)
    return {"exposure": 0.05, "glow": 0.8, "shadows": (0.005, 0.0, 0.012), "left": 0.4}


@picture("ProfMining")
def mining():
    shot(12, 38, 2.4, 0.2)
    fog("#6c6470", "#2c3050", near=36, range=72, top=12, most=0.87, shine="#ffe0b0", halo=0.4, tight=20)
    backdrop((0, "#3c3440"), (1, "#161828"))
    ambient("#98a4d4", "#a48468", 1.35)
    stone = matter("#2a262c", "#6c6468", "#b8b0b0", scale=0.2, bump=1.0, detail=9)
    floor, wood, iron = matter("#1c1614", "#4a3e36", "#8c7a68", scale=0.4, bump=0.9), timber("#241409", "#6a4424", "#a87444"), metal("#0f1012", "#34383e", "#808890")
    ore, copper_of, steel = matter("#4a2c08", "#d89828", "#fff0a0", scale=1.4, metal=0.85, rough=0.28, bump=0.5), matter("#4a1c0c", "#c86434", "#ffc090", scale=1.4, metal=0.85, rough=0.32, bump=0.5), metal("#4a5058", "#a0a8b0", "#f0f6fa", rough=0.24, scale=0.8)
    blue, amber, warm = gem("#0c3c7c", "#60c0ff", 1.6), gem("#6c3c08", "#ffc850", 1.4), lit("#ffd070", 9, "#ff9428")
    cave(stone, 13.5, 13, 21, 3.0, 0.24, (0, 6, 8, 3))
    land(lambda x, y: 0.16 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) * np.clip((y + 8) / 8, 0, 1), floor, (-62, 40), (-36, 30))
    # The great vein, with the pick in it.
    rock(0, 2.4, 1.2, (3.9, 2.7, 3.7), stone, 21, 5, 13, 0.06, 0.2)
    rock(-3.2, 1.8, 0.5, (2.2, 1.8, 1.7), stone, 8, 5, 12, 0.08, 0.6)
    rock(3.4, 1.8, 0.4, (2.0, 1.7, 1.5), stone, 14, 5, 12, 0.08, 0.1)
    pick = dice(12)
    for k in range(46):
        a, up = pick.uniform(-1.35, 1.35), pick.uniform(0.0, 1.2)
        x, y, z = 3.7 * math.sin(a) * math.cos(up * 0.9), 2.4 - 2.45 * math.cos(a) * math.cos(up * 0.8), 1.0 + 3.6 * math.sin(up)
        s = pick.uniform(0.22, 0.6)
        rock(x, y, z, (s, s * 0.8, s * 0.8), ore, k, 2, 7, 0.05)
    for k in range(16):
        x = pick.choice((-3.2, 3.4)) + pick.uniform(-1.5, 1.5)
        rock(x, 0.55 + 0.3 * abs(x) * 0.2, pick.uniform(0.3, 1.7), (0.3, 0.24, 0.26), copper_of, k, 2, 7, 0.05)
    with group(1.2, 0.0, 4.35, 0.1, 5.2, 0.5):
        tube([(0.0, 0, -0.08), (0.0, 0, 0.92)], [0.042, 0.034], wood, 10)
        arc = np.linspace(-1.0, 1.0, 22)
        tube(np.stack([0.5 * np.sin(arc), 0 * arc, 0.62 + 0.27 * np.cos(arc)], -1), [0.004, 0.042, 0.06, 0.042, 0.004], matter("#7c848c", "#ccd4dc", "#ffffff", scale=1.4, metal=0.3, rough=0.3, bump=0.2), 10, flat=0.7)
        block(0, 0, 0.8, (0.14, 0.13, 0.16), iron, bevel=0.02)
        for h in (0.02, 0.08, 0.14, 0.2):
            turned([(0.046, h), (0.05, h + 0.02), (0.046, h + 0.04)], matter("#5a2410", "#a05028", scale=3.0), 12)
    lamp(-1.0, -2.8, 4.6, "#ffd890", 420, 0.9)
    # Timber gallery, rails and a cart full of ore.
    for x, y in ((-7.4, 3.4), (7.8, 3.6), (-16.4, 3.8), (-26, 4), (17, 4)):
        for s in (-1, 1):
            beam((x + s * 2.3, y, -0.3), (x + s * 2.1, y, 8.4), 0.36, wood, seed=int(x) + s)
        beam((x - 3.0, y, 8.5), (x + 3.0, y, 8.6), 0.4, wood, seed=int(x))
        for s in (-1, 1):
            beam((x + s * 2.15, y, 6.4), (x + s * 0.9, y, 8.3), 0.2, wood)
        lantern(x, y - 0.4, 6.4, iron, warm, 900, 0.42, hang=1.2)
        lamp(x, y + 4.4, 6.0, "#ffb868", 1500, 1.0)
        halo(x, y - 0.8, 6.8, 4.4, "#ffc860", 0.4)
    for k in range(70):
        block(-42 + 1.05 * k, -1.7, 0.02, (0.4, 2.3, 0.12), wood, 0.08, k, 0.03 * math.sin(k * 2))
    for y in (-2.45, -0.95):
        tube([(-46, y, 0.24), (32, y, 0.24)], 0.09, iron, 7)
    for cx, filled, k in ((-6.2, ore, 1), (-19, copper_of, 2), (12.4, blue, 3)):
        with group(cx, -1.7, 0.2):
            for a in (-0.95, 0.95):
                for b in (-0.82, 0.82):
                    with group(a, b, 0.45, tip=math.pi / 2):
                        turned([(0.01, -0.09), (0.45, -0.09), (0.45, 0.09), (0.01, 0.09)], iron, 24)
            block(0, 0, 0.75, (2.9, 1.5, 0.2), iron, bevel=0.04)
            points = [(-1.25, -0.72, 0.9), (1.25, -0.72, 0.9), (1.25, 0.72, 0.9), (-1.25, 0.72, 0.9), (-1.7, -0.98, 2.45), (1.7, -0.98, 2.45), (1.7, 0.98, 2.45), (-1.7, 0.98, 2.45)]
            mesh(points, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0)], planks("#2c190c", "#74481f", "#b87c44", (3, 0.36), scale=0.8), False)
            for a, b in (((-1.72, -1.0, 2.45), (1.72, -1.0, 2.45)), ((-1.27, -0.75, 0.92), (1.27, -0.75, 0.92)), ((-1.72, -1.0, 2.45), (-1.27, -0.75, 0.92)), ((1.72, -1.0, 2.45), (1.27, -0.75, 0.92)), ((0, -1.0, 2.45), (0, -0.75, 0.92))):
                tube([a, b], 0.075, iron, 7)
            pick = dice(k + 5)
            for j in range(34):
                a, b = pick.uniform(-1.4, 1.4), pick.uniform(-0.75, 0.75)
                s = pick.uniform(0.26, 0.5)
                rock(a, b, 2.3 + 0.75 * (1 - (a / 1.6) ** 2) * (1 - b * b), (s, s, s * 0.8), filled if j % 3 else stone, j, 2, 7, 0.06)
    for x, y, h, m, k in ((-4.6, 0.4, 1.9, blue, 1), (5.2, 0.4, 2.3, amber, 2), (-11.6, 4, 2.9, blue, 3), (12.4, 4.6, 3.0, amber, 4), (-22, 5, 3.0, amber, 5), (-31, 5, 3.0, blue, 6)):
        crystals(x, y, h, m, 7, 0, k)
        lamp(x, y - 1.4, h * 0.5, "#60b8ff" if m is blue else "#ffc050", 60 * h, 0.5)
    for x, y in ((-9.6, 1.4), (9.6, 1.0), (10.4, 1.8)):
        barrel(x, y, 0, 0.55, 1.45, planks(), iron)
    crate(6.6, 0.4, 0, 1.3, planks(), 0.2, wood)
    scree(260, (-40, 26), (-3, 7), (0.06, 0.4), stone, 3)
    panel((-6, -11, 10), (0, 1, 3), "#fff0dc", 5200, 4)
    lamp(-33, 3, 8, "#8cb0ff", 1800, 2.0)
    ray(-1.6, 5, 13.4, 4.6, 13, "#ffe8c0", 0.16, 0.22, 2)
    sparks((0, 0, 4), (7, 3, 2.4), 60, "#ffe090", 4, (0.01, 0.03), 3)
    return {"exposure": 0.2, "glow": 0.8, "shadows": (0.003, 0.0, 0.012), "left": 0.4}


@picture("ProfTailoring")
def tailoring():
    shot(13, 42, 3.4, 0.3)
    fog("#a07860", "#3c3868", near=41, range=82, top=13, most=0.84)
    backdrop((0, "#6c5048"), (1, "#201c38"))
    ambient("#a8a4d0", "#a07850", 0.7)
    stone, pale = masonry("#2a2226", "#655a5c", "#b0a49c", (1.5, 0.7), scale=0.4), matter("#4a4244", "#948884", "#e8dccc", scale=0.5, bump=0.5)
    hall(stone, planks("#24140a", "#6c4424", "#a87444", (6, 0.8), scale=0.5), 17, 12, 7, 0.75, streaks(((0.0, "#ffb870"), (0.6, "#ffe0a8"), (1.0, "#fffae0")), 1.25, (0.5, 0.5, 0.3)), 6, pale, skip=(0,))
    wood, dark, brass = planks("#2c190c", "#74481f", "#b87c44", (4, 0.7), scale=0.6), timber("#241409", "#6a4424", "#a87444"), gold(0.3)
    steel = metal("#6a7078", "#c0c8d0", "#ffffff", rough=0.15, scale=0.8)
    red, violet, green, blue, cream = (matter(a, b, c, scale=1.0, bump=0.5, rough=0.7, stretch=(1, 1, 10)) for a, b, c in (("#5a0a08", "#c42018", "#ff7a58"), ("#2c0c50", "#7430b8", "#c08cf4"), ("#0c4020", "#249050", "#80dc98"), ("#0c2458", "#2460b8", "#84b8f8"), ("#8a7850", "#e8d8a8", "#fffcea")))
    def reel(x, y, z, size, thread, seed=0):
        with group(x, y, z, scale=size):
            for h in (0.0, 2.5):
                turned([(0.01, h), (1.25, h), (1.32, h + 0.06), (1.32, h + 0.26), (1.22, h + 0.32), (0.01, h + 0.32)], dark, 44)
            turned([(0.36, 2.84), (0.01, 2.83)], matter("#0c0806"), 20)
            path = [(0.95 + 0.16 * math.sin(math.pi * k / 36) + 0.028 * (k % 2), 0.32 + 2.18 * k / 72) for k in range(73)]
            turned(path, thread, 48)
    table(-1.0, 0.8, 3.0, 20, 4.8, wood, dark, 4)
    reel(0.1, 0.9, 3.0, 1.95, red)
    reel(-4.1, 1.3, 3.0, 1.35, violet)
    reel(4.0, 1.3, 3.0, 1.3, green)
    reel(-6.8, 0.7, 3.0, 0.95, blue)
    reel(6.4, 0.8, 3.0, 0.85, cream)
    # The needle and its thread.
    with group(2.35, -1.5, 3.05, 0.0, 1.0, -0.36):
        tube([(0, 0, 0), (0, 0, 0.7), (0, 0, 5.6)], [0.012, 0.11, 0.13], steel, 14)
        ring = np.linspace(0, TAU, 30)
        tube(np.stack([0.17 * np.cos(ring), 0 * ring, 6.05 + 0.5 * np.sin(ring)], -1), 0.085, steel, 9, caps=False)
    eye = (2.35 - math.sin(0.36) * 6.05, -1.5, 3.05 + math.cos(0.36) * 6.05)
    tube(curve([(1.9, -0.9, 6.0), (2.6, -1.6, 7.2), (1.4, -1.7, 8.9), eye, (-0.9, -1.3, 9.4), (-1.9, -1.5, 7.4), (-1.6, -1.9, 4.6), (-2.6, -1.8, 3.15), (-4.2, -1.6, 3.1)], 12), 0.055, red, 7)
    # Scissors, buttons, a cushion with pins, folded cloth.
    with group(-5.4, -1.0, 3.08, 0.25):
        for s in (-1, 1):
            tube(curve([(-0.1, s * 0.05, 0.05), (0.9, s * 0.12, 0.05), (2.1, s * 0.02, 0.05)], 5), [0.12, 0.13, 0.01], steel, 8, flat=0.4)
            ring = np.linspace(0, TAU, 26)
            tube(np.stack([-0.95 + 0.5 * np.cos(ring), -s * 0.42 + 0.33 * np.sin(ring), 0 * ring + 0.06], -1), 0.085, brass, 8, caps=False)
            tube([(-0.1, s * 0.05, 0.05), (-0.5, -s * 0.24, 0.06)], 0.09, brass, 8)
        sphere(0.05, 0, 0.1, 0.1, brass, 2)
    for x, y, c in ((-2.4, -1.2, brass), (-1.9, -1.5, violet), (-1.4, -1.1, cream), (3.9, -1.4, brass), (4.4, -1.1, blue)):
        turned([(0.22, 3.0), (0.25, 3.05), (0.2, 3.1), (0.01, 3.08)], c, 20, x, y)
    turned([(0.5, 3.0), (0.78, 3.2), (0.7, 3.5), (0.3, 3.66), (0.01, 3.68)], red, 28, 5.6, -0.7, wobble=0.04)
    for k in range(9):
        a = TAU * k / 9
        tip = (5.6 + 0.62 * math.cos(a), -0.7 + 0.45 * math.sin(a), 4.35 + 0.1 * (k % 3))
        tube([(5.6 + 0.3 * math.cos(a), -0.7 + 0.25 * math.sin(a), 3.5), tip], 0.018, steel, 5)
        sphere(*tip, 0.075, lit("#fff4f0", 1.0, ("#ff5040", "#50a0ff", "#ffd040")[k % 3]), 2)
    for k, c in enumerate((cream, blue, red, violet)):
        block(-9.2 + 0.08 * k, 0.6, 3.0 + 0.36 * k, (2.5 - 0.1 * k, 1.9, 0.34), c, turn=0.05 * k, bevel=0.14)
    # Rolls of cloth on the wall, a dress on its stand.
    for x in (-7, 7):
        with group(x, 10.6, 0):
            for s in (-1, 1):
                block(s * 2.8, 0, 0, (0.34, 1.5, 12.8), dark)
            for row in range(5):
                h = 1.6 + 2.3 * row
                block(0, 0, h, (5.6, 1.5, 0.2), dark)
                for k in range(5):
                    c = (red, violet, green, blue, cream)[(k + row * 2 + (x > 0)) % 5]
                    with group(-2.1 + 1.05 * k, 0, h + 0.68, tip=math.pi / 2):
                        turned([(0.02, -0.8), (0.47, -0.8), (0.47, 0.75), (0.02, 0.75)], c, 22)
    for x, y, c, k in ((-12.4, 2.4, violet, 1), (10.6, 2.6, red, 2), (-20.4, 3, green, 3)):
        with group(x, y, 0, 0.1 * (-1) ** k, 1.25):
            turned([(1.0, 0), (1.0, 0.12), (0.2, 0.25), (0.13, 0.4), (0.13, 3.0)], dark, 24)
            folds = lambda u, v, c=c: ((0.62 + 1.25 * v ** 1.3) * (1 + 0.09 * v * np.sin(u * TAU * 11)) * np.cos(u * TAU), (0.45 + 0.95 * v ** 1.3) * (1 + 0.09 * v * np.sin(u * TAU * 11)) * np.sin(u * TAU), 4.1 - 3.4 * v)
            skin(folds, 132, 18, c, closed=True)
            turned([(0.6, 4.05), (0.7, 4.5), (0.95, 5.3), (0.92, 5.9), (0.5, 6.25), (0.26, 6.35), (0.24, 6.8), (0.01, 6.85)], c, 30)
            turned([(0.64, 3.98), (0.7, 4.02), (0.7, 4.24), (0.64, 4.28)], brass, 30)
            for s in (-1, 1):
                tube(curve([(s * 0.8, 0, 5.75), (s * 1.3, -0.1, 4.9), (s * 1.35, -0.2, 3.7)], 6), [0.32, 0.27, 0.42], c, 14)
    for x in (-3.5, 3.5, -10.5, -17.5):
        drape(x, 9.9, 12.4, 1.8, 6.8, cloth("#4a1410", "#a83424", "#f0c878"), 0.08, int(x) + 40)
    for x, y, h, k in ((-8.0, -0.9, 1.1, 1), (7.6, -0.4, 1.2, 2), (7.9, 0.8, 0.8, 3)):
        candle(x, y, 3.0, h, matter("#c0a070", "#f0dcb0", "#fff6dc", scale=2.0), k, 70)
        halo(x, y - 0.3, 3.3 + h, 1.9, "#ffc860", 0.4)
    for x, k in ((-4.6, 2), (3.0, 5), (-12, 7)):
        ray(x, 6, 14, 4.6, 14, "#ffe8c0", 0.16, 0.24, k)
    panel((-7, -12, 13), (0, 1, 5), "#fff4e4", 4200, 5)
    sparks((0, 0, 7), (8, 3, 2.6), 60, "#fff0c0", 2.6, (0.01, 0.026), 3)
    return {"exposure": 0.1, "glow": 0.75, "shadows": (0.004, 0.0, 0.012), "left": 0.4}


def blade(x, y, z, long, steel, gilt, grip, jewel, lean=0.0, turn=0.0):
    """A great sword for the pictures of the events, its point down."""
    with group(x, y, z, turn, long, lean):
        edge = [(-0.05, 0.75), (-0.056, 0.3), (-0.05, 0.12), (0, 0.0)]
        plate([*edge, *[(-a, b) for a, b in edge[-2::-1]]], (), 0.03, steel, 0.013)
        plate([(-0.012, 0.74), (-0.012, 0.2), (0.012, 0.2), (0.012, 0.74)], (), 0.036, gilt, 0.003)
        for s in (-1, 1):
            tube(curve([(0, 0, 0.755), (s * 0.12, 0, 0.77), (s * 0.2, 0, 0.74), (s * 0.235, 0, 0.785)], 6), [0.034, 0.028, 0.026, 0.012], gilt, 9)
        block(0, 0, 0.73, (0.13, 0.06, 0.06), gilt, bevel=0.015)
        sphere(0, -0.034, 0.76, 0.026, jewel, 2)
        tube([(0, 0, 0.77), (0, 0, 0.95)], 0.024, grip, 10)
        for h in np.linspace(0.79, 0.93, 6):
            turned([(0.024, h), (0.029, h + 0.008), (0.024, h + 0.016)], grip, 12)
        sphere(0, 0, 0.975, 0.04, gilt, 3)
        sphere(0, -0.034, 0.975, 0.02, jewel, 2)


@picture("EventDuel")
def duel():
    shot(12, 38, 2.3, 0.2)
    fog("#e09058", "#5c3c64", near=36, range=74, top=11, most=0.89, shine="#ffe0a0", halo=0.5, tight=20)
    backdrop((0, "#ffb068"), (0.3, "#d86a50"), (0.7, "#6c3c6c"), (1, "#201c48"), clouds=("#ffc080", "#54304c", 0.6, 2.6), glow=((0.645, 0.34), "#ffe4a8", 0.6, 1.0), stars=0.4, seed=13.0)
    ambient("#8c80b4", "#b07850", 0.6)
    walls, pale = masonry("#2c1c18", "#765040", "#c09470", (1.5, 0.7), scale=0.35), matter("#4a3028", "#a07458", "#ecc49c", scale=0.5, bump=0.7)
    sand, wood, iron = matter("#6a4424", "#c08c50", "#f4cc88", scale=0.5, bump=0.5), timber("#1c1009", "#4c3220", "#806040"), metal()
    steel, gilt, red, blue = metal("#6a7480", "#c4ccd4", "#ffffff", rough=0.16, scale=0.8), gold(0.26), cloth("#4a0a08", "#c42018", "#ffcc70"), cloth("#0a1c4a", "#1c50b4", "#ffcc70")
    land(lambda x, y: 0.12 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 0.55 * np.exp(-(x ** 2 + (y - 0.4) ** 2) / 5) + 0.04 * np.sin(np.hypot(x, y) * 3.4) * np.exp(-np.hypot(x, y) / 9), sand, (-62, 40), (-36, 40))
    # The two blades of the duel.
    blade(1.75, 0.2, 0.0, 9.6, steel, gilt, matter("#3a0806", "#9c2018", scale=3.0), lit("#ff6050", 3.0, "#c01010"), -0.42)
    blade(-1.75, 0.75, 0.0, 9.6, steel, gilt, matter("#081c4a", "#1c48a0", scale=3.0), lit("#60b0ff", 3.0, "#1050d0"), 0.42)
    lamp(0, -2.2, 5.6, "#fff0c0", 130, 0.6)
    halo(0, -0.3, 4.4, 5.4, "#ffe0a0", 0.3)
    sparks((0, 0, 4.3), (0.7, 0.4, 0.7), 80, "#fff0a0", 14, (0.012, 0.045), 3)
    # The arena: two rows of arches with the people behind, banners and fires.
    pick = dice(5)
    folk = [matter(c, c, "#e0b088", scale=2.0, bump=0.1) for c in ("#3c1c18", "#6a2c1c", "#1c2c4c", "#4c3c1c", "#2c3c24", "#5c2444")]
    for k in range(-9, 6):
        x = k * 5.0
        y = 13 - 0.0036 * (x + 2) ** 2
        plate(frame(5.0, 6.4), [arch(3.0, 4.4, "round", 0.0)], 1.4, walls, 0.04, x, y, 0)
        plate(arch(3.7, 4.85), [arch(3.0, 4.4)], 0.4, pale, 0.04, x, y - 0.75, 0)
        plate(arch(3.0, 4.4), (), 0.1, matter("#0c0608", "#241418"), 0, x, y + 0.7, 0)
        if k % 2:
            for j in range(6):
                tube([(x - 1.25 + 0.5 * j, y + 0.3, 0), (x - 1.25 + 0.5 * j, y + 0.3, 4.2)], 0.07, iron, 6)
        block(x + 2.5, y - 0.9, 0, (0.9, 0.9, 7.0), pale, 0.05, k)
        sphere(x + 2.5, y - 0.9, 7.4, 0.5, pale, 3)
        block(x, y - 0.1, 6.3, (5.1, 1.9, 0.5), pale, 0.05, k + 9)
        for row in range(3):
            block(x, y + 1.4 + 1.6 * row, 6.0 + 0.95 * row, (5.0, 1.6, 0.6), walls, 0.03, k + row)
            for j in range(9):
                a = x - 2.3 + 0.56 * j + pick.uniform(-0.12, 0.12)
                if pick.random() < 0.86:
                    h = 6.55 + 0.95 * row + pick.uniform(-0.08, 0.16)
                    who = folk[int(pick.integers(6))]
                    sculpt([("ball", (a, y + 1.2 + 1.6 * row, h + 0.35), (0.24, 0.18, 0.42)), ("ball", (a, y + 1.15 + 1.6 * row, h + 0.95), (0.16, 0.16, 0.19))], who, 0.09, 0.05)
        if k % 2 == 0:
            drape(x + 2.5, y - 1.4, 6.6, 1.5, 4.0, red if k % 4 else blue, 0.05, k + 20, 0.24)
            pole_banner(x + 2.5, y + 5.0, 5.4, 1.5, 2.6, blue if k % 4 else red, wood, 7.6, 0.0, 0.2, k + 30, 0.2)
    for x, y in ((-5.0, 1.2), (5.2, 1.0), (-11.4, 2.6), (11.8, 3), (-19, 3), (-28, 3)):
        bowl(x, y, 0, iron, int(x) + 40, 640, 1.0)
    # What is left of other fights.
    with group(-7.6, -0.4, 0.55, 0.3, lean=0.5):
        plate(circle(1.15), (), 0.22, wood, 0.05)
        plate(circle(1.25), [circle(1.02)], 0.3, iron, 0.05)
        sphere(0, -0.12, 0, 0.34, iron, 3)
    blade(8.2, 0.4, -0.5, 4.2, steel, iron, wood, iron, 0.3)
    axe(-3.7, -0.9, 0.05, 2.7, iron, wood, None, 0.2, 1.35)
    scree(90, (-38, 24), (-4, 9), (0.05, 0.24), walls, 3)
    smoke(-3, 3, 0, 14, 2.6, "#e8b080", 0.35, 3, 0.1, 0.8)
    smoke(9, 4, 0, 14, 2.4, "#e8b080", 0.35, 6, 0.1, 0.8)
    sun((-0.1, 0.8, -0.3), "#ffc888", 2.0, 0.05)
    panel((-6, -10, 9), (0, 0, 4), "#fff4e4", 2300, 4)
    return {"exposure": 0.05, "glow": 0.85, "shadows": (0.006, 0.0, 0.012), "left": 0.42}


@picture("EventHunt")
def hunt():
    shot(11, 35, 2.1, 0.2)
    fog("#6c9c94", "#2c3c64", near=34, range=76, top=10, most=0.91, shine="#f0ffe0", halo=0.45, tight=22)
    backdrop((0, "#98bca8"), (0.35, "#4c7c8c"), (1, "#101c40"), clouds=("#a8c4b0", "#24405c", 0.6, 2.5), glow=((0.645, 0.6), "#f0f8d8", 0.5, 0.8), disc=((0.655, 0.66), "#fbf8dc", 0.5, 1.15), stars=0.9, seed=3.0)
    ambient("#7094b4", "#445c48", 0.55)
    bark, wood, lawn = matter("#120e0c", "#352a22", "#64523c", scale=0.8, stretch=(1, 1, 0.3), bump=1.0, top=("#4c7040", 0.3)), timber("#241409", "#6a4424", "#a87444"), matter("#131c10", "#2c4424", "#5c7838", scale=0.4, bump=0.8)
    bone, dark, cord = matter("#7a6848", "#d4c49c", "#fffbe4", scale=1.4, bump=0.4), matter("#0c0806"), matter("#5a3c1c", "#b08850", "#ecd098", scale=3.0)
    needles, leaves = foliage("#0c2420", "#234c3c", "#4c8060"), foliage("#14301c", "#346038", "#7ca858")
    iron, red = metal("#4a5058", "#a0a8b0", "#f0f6fa", rough=0.24, scale=0.8), matter("#5a0e08", "#c42c18", "#ff7a50", scale=2.0, bump=0.2)
    height = lambda x, y: 0.6 * np.exp(-(x ** 2 + (y - 1.0) ** 2) / 9) + 0.1 * fbm(np.stack([x * 0.45, y * 0.45, 0 * x], -1), 4) + 1.7 * np.clip((np.hypot(x, y - 2) - 9) / 12, 0, 1.3) * np.clip((y + 3) / 9, 0, 1) * (0.4 + 0.8 * fbm(np.stack([x * 0.09, y * 0.09, 0 * x + 6], -1), 3))
    land(height, lawn, (-56, 36), (-33, 100))
    # The trophy of the hunt: a skull with its antlers, two spears and feathers.
    with group(0, 1.0, 0.5):
        beam((0, 0.35, -0.6), (0, 0.3, 5.2), 0.24, wood, seed=3)
        beam((-1.9, 0.3, 4.3), (1.9, 0.3, 4.35), 0.15, wood, seed=5)
        for h in (4.1, 4.3, 4.5):
            ring = np.linspace(0, TAU, 24)
            tube(np.stack([0.3 * np.cos(ring), 0.32 + 0.3 * np.sin(ring), 0 * ring + h], -1), 0.05, cord, 6, caps=False)
        sculpt([("ball", (0, 0, 5.55), (0.62, 0.56, 0.62)), ("bone", (0, -0.2, 5.3), (0, -0.62, 3.85), 0.46, 0.24), ("ball", (-0.42, -0.2, 5.3), (0.3, 0.34, 0.3)), ("ball", (0.42, -0.2, 5.3), (0.3, 0.34, 0.3)), ("bone", (-0.36, -0.25, 5.0), (-0.2, -0.62, 4.0), 0.14, 0.1), ("bone", (0.36, -0.25, 5.0), (0.2, -0.62, 4.0), 0.14, 0.1),
                ("cut", (-0.47, -0.52, 5.28), (0.2, 0.26, 0.19)), ("cut", (0.47, -0.52, 5.28), (0.2, 0.26, 0.19)), ("cut", (-0.1, -0.95, 4.0), (0.08, 0.24, 0.24)), ("cut", (0.1, -0.95, 4.0), (0.08, 0.24, 0.24))], bone, 0.03, 0.08)
        for s in (-1, 1):
            sphere(s * 0.46, -0.32, 5.28, 0.13, lit("#c0ffb0", 3.4, "#38b858"), 2)
            main = curve([(s * 0.38, -0.02, 5.95), (s * 1.15, -0.1, 6.35), (s * 1.95, -0.25, 7.0), (s * 2.2, -0.3, 8.0), (s * 1.9, -0.2, 8.95)], 8)
            tube(main, [0.17, 0.15, 0.12, 0.08, 0.012], bone, 11, 0.25, 2)
            for at, tip in ((4, (s * 0.72, -0.75, 7.0)), (12, (s * 1.35, -0.6, 7.9)), (19, (s * 3.05, -0.4, 7.7)), (24, (s * 1.45, -0.4, 8.75)), (27, (s * 2.75, -0.3, 8.9))):
                start = main[at]
                tube(curve([start, (start + np.array(tip)) / 2 + (0, 0, -0.12), tip], 6), [0.11, 0.08, 0.008], bone, 9, 0.2, at)
            for k in range(4):
                x = s * (0.75 + 0.36 * k)
                tube([(x, 0.2, 4.25), (x + 0.02, 0.15, 3.7 - 0.2 * (k % 2))], 0.02, cord, 5)
                tip = 2.7 - 0.25 * (k % 2)
                skin(lambda u, v, x=x, tip=tip: (x + (u - 0.5) * 0.34 * np.sin(np.pi * np.clip(v, 0.02, 1) ** 0.7), 0.12 + 0.05 * np.abs(u - 0.5), 3.65 - 0.2 * (k % 2) + (tip - 3.65) * v), 6, 12, red if k % 2 else matter("#a09880", "#f4ecd8", "#ffffff", scale=2.0))
        for s in (-1, 1):
            # Spears that cross behind it.
            with group(-s * 2.7, 0.75 + 0.12 * s, -0.4, 0, 1.0, s * 0.52):
                tube([(0, 0, 0), (0, 0, 8.6)], [0.11, 0.09], wood, 9)
                plate([(-0.32, 8.7), (0, 10.1), (0.32, 8.7), (0.1, 8.45), (-0.1, 8.45)][::-1], (), 0.12, iron, 0.04)
                for h in (8.0, 8.15, 8.3):
                    turned([(0.12, h), (0.16, h + 0.05), (0.12, h + 0.1)], cord, 12)
                for a in (-0.3, 0.3):
                    horn(0.05, 0, 8.1, -0.8, 0.1, red, a, 0, 0.2)
    lamp(0, -2.4, 5.4, "#ffd8a0", 120, 0.7)
    # A camp fire, the bow and the quiver by a log, tents and the wood.
    fire(-3.7, -0.6, ground(height, -3.7, -0.6) + 0.12, 1.6, 1.3, 3, 520)
    for k in range(6):
        a = TAU * k / 6
        tube([(-3.7 + 0.8 * math.cos(a), -0.6 + 0.6 * math.sin(a), 0.1), (-3.7 + 0.1 * math.cos(a), -0.6, 0.46)], 0.13, bark, 7)
    for k in range(11):
        a = TAU * k / 11
        rock(-3.7 + 1.15 * math.cos(a), -0.6 + 0.8 * math.sin(a), 0.12, (0.26, 0.24, 0.2), matter("#22282c", "#5c6468", "#a0a8a4", scale=1.0), k, 3)
    tube([(3.0, -0.2, 0.42), (6.6, 0.3, 0.46)], 0.42, bark, 14, 0.1, 3)
    with group(4.6, -0.75, 0.2, 0.0, 1.0, -0.34):
        bow = curve([(0.0, 0, 0.0), (0.62, 0, 0.9), (0.8, 0, 2.0), (0.62, 0, 3.1), (0.0, 0, 4.0)], 8)
        tube(bow, [0.04, 0.09, 0.11, 0.09, 0.04], wood, 9)
        tube([(0, 0, 0), (0, 0, 4.0)], 0.018, cord, 5)
    with group(5.9, -0.6, 0.1, 0.0, 1.0, 0.24):
        turned([(0.01, 0), (0.34, 0.05), (0.42, 1.9), (0.36, 1.92), (0.3, 1.5)], matter("#4a1f0c", "#a0542a", "#dc9054", scale=1.2, bump=0.4), 20)
        for k in range(6):
            a = TAU * k / 6
            x, y = 0.2 * math.cos(a), 0.2 * math.sin(a)
            tube([(x, y, 0.6), (x * 1.5, y * 1.5, 2.75)], 0.03, wood, 5)
            for j in range(3):
                card(x * 1.5, y * 1.5, 2.3, 0.26, 0.5, red if k % 2 else matter("#a09880", "#f4ecd8", "#ffffff"), j * 1.05)
    for x, y, r, h, k in ((-9.4, 4.6, 2.3, 4.2, 1), (9.6, 5, 2.3, 4.2, 2), (-17, 5, 2.4, 4.4, 3)):
        tent(x, y, r, h, matter("#3a2010", "#8c5830", "#d09860", scale=0.9), wood, ground(height, x, y), 0.2, k, 420, red)
    for x, y, h, k in ((-6.2, 8, 11, 1), (6.4, 8, 11, 2), (-13.4, 8, 11.5, 3), (13.6, 8, 11, 4), (-21.5, 8, 12, 5), (-28.5, 8, 12, 6), (19, 9, 12, 7)):
        tree(x, y, h, bark, leaves, ground(height, x, y) - 0.2, k, 0.07, 0.35, 0.5, 5200, 0.34, spread=0.8, roots=7)
    forest(scatter(70, (-80, 52), (20, 62), 3, ((0, 18, 7),), (0.9, 1.5)), 9, bark, needles, 2, None, 4, height)
    grass(11000, (-38, 25), (-11, 11), 0.48, foliage("#1c3018", "#4c6c34", "#a0b868"), height, 5, ((0, 1, 1.6), (-3.7, -0.6, 1.5)), 0.4, 0.026)
    sun((0.1, 0.85, -0.42), "#ecf8d8", 2.0, 0.05)
    panel((-5, -9, 8), (0, 0, 4.4), "#fff4e0", 1700, 4)
    mist(8, 1.2, 4, "#80a8a0", 0.45, 3)
    sparks((-3.7, -0.6, 2.4), (0.6, 0.4, 1.2), 60, "#ffb050", 8, (0.012, 0.036), 3)
    sparks((2, 2, 3), (10, 4, 2), 50, "#e8ff90", 5, (0.012, 0.026), 5)
    return {"exposure": 0.15, "glow": 0.85, "shadows": (0.0, 0.002, 0.012), "left": 0.42}


@picture("EventTrophy")
def trophy():
    shot(12, 38, 2.6, 0.24)
    fog("#d8a868", "#6c4c6c", near=38, range=84, top=13, most=0.85, shine="#fff0c0", halo=0.4, tight=20)
    backdrop((0, "#c09058"), (1, "#4a3450"))
    ambient("#c8b8d0", "#c09460", 0.75)
    stone, pale = masonry("#4a3428", "#a07c5c", "#ecc898", (1.6, 0.75), scale=0.35), matter("#6a5444", "#c4a684", "#fff0d4", scale=0.5, bump=0.5)
    marble = matter("#5c5048", "#a89a8a", "#e0d4c4", scale=0.6, bump=0.3, rough=0.35)
    hall(stone, matter("#4a3022", "#a47c58", "#e8c498", scale=0.35, bump=0.3, rough=0.3, pattern="bricks", size=(2.6, 2.6), gap=0.03), 16, 12, 7.4, 0.8, streaks(((0.0, "#ffc878"), (0.6, "#ffeab8"), (1.0, "#fffff0")), 1.05, (0.5, 0.5, 0.3)), 8, pale, skip=(0,))
    red, gilt = cloth("#5a0c0a", "#c8241c", "#ffd880"), gold(0.2)
    shine, green, gem_red = matter("#a8640c", "#f4b83c", "#ffeca0", scale=0.8, metal=0.62, rough=0.24, bump=0.1), matter("#8a5c10", "#e4b03c", "#fff0a8", scale=1.4, metal=0.7, rough=0.3, bump=0.2), lit("#f03828", 1.1, "#8c0808")
    drape(0, 10.2, 13.6, 7.4, 12.8, cloth("#24060c", "#5c0f18", "#c89038"), 0.05, 3, 0.0)
    # The cup on its marble, among its laurels.
    for w, h, z in ((8.8, 0.8, 0.0), (6.2, 0.8, 0.8), (3.7, 1.5, 1.6)):
        block(0, 0.8, z, (w, w * 0.55, h), marble, bevel=0.07)
        block(0, 0.8, z + h - 0.16, (w + 0.16, w * 0.55 + 0.16, 0.16), gilt, bevel=0.04)
    with group(0, 0.8, 3.1, scale=1.12):
        body = curve([(1.1, 0, 0.0), (1.1, 0, 0.22), (0.82, 0, 0.36), (0.3, 0, 0.62), (0.2, 0, 1.15), (0.42, 0, 1.4), (0.24, 0, 1.62), (0.75, 0, 1.95), (1.4, 0, 2.7), (1.62, 0, 3.7), (1.72, 0, 4.4), (1.84, 0, 4.55), (1.8, 0, 4.68), (1.62, 0, 4.6), (1.46, 0, 3.6), (0.9, 0, 2.6), (0.05, 0, 2.3)], 6)
        turned([(max(0.01, p[0]), p[2]) for p in body], shine, 72)
        for s in (-1, 1):
            tube(curve([(s * 1.6, 0, 4.15), (s * 2.35, 0, 4.45), (s * 2.7, 0, 3.75), (s * 2.3, 0, 2.95), (s * 1.75, 0, 2.7), (s * 1.3, 0, 2.62)], 9), [0.1, 0.17, 0.19, 0.17, 0.13, 0.08], shine, 14)
            sphere(s * 2.38, 0, 4.55, 0.16, shine, 2)
        turned([(1.7, 4.0), (1.78, 4.04), (1.78, 4.14), (1.72, 4.18)], gilt, 60)
        star = []
        for k in range(10):
            a, r = math.pi / 2 + TAU * k / 10, 0.78 if k % 2 == 0 else 0.34
            star.append((r * math.cos(a), r * math.sin(a)))
        plate(star, (), 0.3, gem_red, 0.07, 0, -1.55, 3.45)
        laurel(0, -1.35, 3.3, 1.28, green, green)
        lamp(0, -3.0, 5.4, "#fff0c0", 260, 0.8)
        halo(0, 2.4, 4.0, 9.5, "#ffd070", 0.2)
    laurel(0, 1.6, 6.3, 4.5, matter("#1c4c18", "#4c9434", "#b4e070", scale=1.4, bump=0.2), matter("#3c2810", "#7c5c28"))
    # Banners, bowls of fire, shields of the winners and falling paper.
    for x in (-3.7, 3.7, -11.1, 11.1, -18.5, -25.9):
        drape(x, 9.7, 11.6, 1.9, 6.4, red, 0.07, int(x) + 40)
    for x, y in ((-5.4, 1.4), (5.6, 1.4), (-12.6, 3), (12.8, 3), (-21, 3)):
        bowl(x, y, 0, gilt, int(x) + 40, 620, 1.05)
    for x, y, s, c in ((-8.8, 2.4, 1.0, 0.5), (9.2, 2.6, 1.0, 0.9), (-16.4, 3.4, 1.1, 0.7)):
        block(x, y, 0, (2.2, 1.5, 2.0), marble, bevel=0.06)
        with group(x, y - 0.1, 2.0, scale=0.52 * s):
            turned([(max(0.01, p[0]), p[2]) for p in body], (metal("#6a7078", "#c0c8d0", "#ffffff", rough=0.18), metal("#4a2010", "#b0602c", "#ffb070", rough=0.24))[int(c * 10) % 2], 40)
    pick = dice(7)
    for k in range(150):
        x, y, z = pick.uniform(-16, 9), pick.uniform(-4, 5), pick.uniform(0.6, 11)
        c = ("#ffd860", "#ff6850", "#ffffff", "#60b8ff", "#ffb040")[k % 5]
        thing = card(0, 0, 0, 0.16, 0.24, lit(c, 1.5), 0)
        thing.matrix_world = Matrix.Translation((x, y, z)) @ Euler(tuple(pick.uniform(0, TAU, 3))).to_matrix().to_4x4()
    for x, l, k in ((-2.6, 0.2, 2), (3.0, -0.2, 5), (-9, 0.2, 7)):
        ray(x, 5, 14, 5.4, 14, "#fff0c0", 0.2, l, k)
    panel((-6, -10, 11), (0, 0, 5), "#fff8ec", 3000, 5)
    sparks((0, 0, 7), (3.4, 1.4, 2), 80, "#fff4b0", 8, (0.012, 0.036), 3)
    return {"exposure": -0.12, "glow": 0.85, "shadows": (0.006, 0.0, 0.012), "left": 0.42}


@picture("GuildFire")
def guild_fire():
    shot(13, 42, 2.5, 0.22)
    fog("#8c5c58", "#30386c", near=40, range=90, top=11, most=0.91, shine="#ffd8a0", halo=0.45, tight=20)
    backdrop((0, "#d08058"), (0.28, "#84506c"), (0.65, "#343a78"), (1, "#0c1238"), clouds=("#e09070", "#2c2c5c", 0.62, 2.6), stars=1.6, seed=14.0)
    ambient("#7c88c4", "#7c5c4c", 0.5)
    hide, wood, bark = matter("#3a1c10", "#8c4c2c", "#d08c5c", scale=0.9, bump=0.7), timber("#241409", "#6a4424", "#a87444"), timber("#140c08", "#43281a", "#74502f")
    red, stone, iron = cloth("#4a0a08", "#c02018", "#ffc870"), matter("#1c1a20", "#4c464c", "#8c8284", scale=0.6, bump=0.9, detail=8), metal()
    lawn = matter("#241c12", "#54432a", "#8c7444", scale=0.4, bump=0.8)
    height = lambda x, y: 0.1 * fbm(np.stack([x * 0.4, y * 0.4, 0 * x], -1), 4) + 1.9 * np.clip((np.hypot(x, y - 2) - 11) / 13, 0, 1.3) * np.clip((y + 3) / 10, 0, 1) * (0.4 + 0.8 * fbm(np.stack([x * 0.08, y * 0.08, 0 * x + 6], -1), 3))
    land(height, lawn, (-66, 42), (-39, 100))
    # The fire of the guild.
    for k in range(16):
        a = TAU * k / 16
        rock(2.7 * math.cos(a), 0.6 + 1.9 * math.sin(a), 0.2, (0.52, 0.48, 0.42), stone, k, 3)
    for k in range(9):
        a = TAU * k / 9 + 0.2
        tube([(2.0 * math.cos(a), 0.6 + 1.4 * math.sin(a), 0.12), (0.22 * math.cos(a), 0.6 + 0.2 * math.sin(a), 2.5)], [0.3, 0.2], bark, 9, 0.15, k)
    fire(0, 0.4, 0.4, 9.0, 5.4, 3, 5200, cards=4)
    fire(-0.9, -0.1, 0.4, 5.6, 3.6, 8, 0, cards=3)
    fire(1.1, 0.0, 0.4, 4.6, 3.2, 5, 0, cards=3)
    lamp(0, -2.0, 3.0, "#ff9a40", 1700, 1.2)
    halo(0, 0.6, 3.6, 13, "#ff9c48", 0.34)
    sparks((0, 0, 7.0), (1.5, 0.9, 2.4), 190, "#ffb850", 12, (0.014, 0.05), 3)
    smoke(0.6, 5, 7.5, 5.4, 9, "#604858", 0.35, 3, 0.12)
    # Benches all around, with cups and shields: there is room for everybody.
    for x, y, a in ((-5.4, 0.0, 0.35), (5.6, 0.1, -0.35), (-4.4, 3.6, -0.5), (4.6, 3.8, 0.5)):
        with group(x, y, 0.1, a):
            tube([(-1.7, 0, 0.5), (1.7, 0, 0.5)], 0.46, bark, 14, 0.1, int(x))
            for s in (-1, 1):
                plate(circle(0.42, 20), (), 0.04, matter("#8a5a2c", "#d09a58", "#f8d498", scale=1.6), 0.01, s * 1.71, 0, 0.5, math.pi / 2)
    for x, y, s in ((-7.4, -0.8, 1.0), (7.8, -0.7, 1.0)):
        with group(x, y, 0.95 * s, 0.25 * (-1 if x > 0 else 1), s, 0.22 if x < 0 else -0.22):
            plate(circle(1.0), (), 0.2, matter("#4a0a08", "#a81c14", "#e8543c", scale=1.0), 0.05)
            plate(circle(1.1), [circle(0.88)], 0.28, iron, 0.05)
            sphere(0, -0.12, 0, 0.3, iron, 3)
    with group(-3.1, -1.4, 0.05):
        barrel(0, 0, 0, 0.55, 1.3, planks("#2c190c", "#74481f", "#b87c44", (2, 0.3)), iron)
        for a, b in ((-0.2, 0.0), (0.24, 0.1)):
            turned([(0.13, 1.32), (0.15, 1.36), (0.15, 1.66), (0.11, 1.66)], gold(), 14, a, b)
    # The great banner, the tents, the pennants on their ropes.
    for x, y, t, w, a in ((-6.0, 6.0, 11.0, 2.7, 0.06), (6.2, 6.0, 11.0, 2.7, -0.06)):
        pole_banner(x, y, t, w, 6.0, red, wood, ground(height, x, y) - 0.2, a, 0.14, int(x), 0.26, gold())
        with group(x, y - 0.3, ground(height, x, y) + t * 0.94 - 2.9):
            sign = lit("#ffc850", 0.9)
            plate(circle(0.78), [circle(0.56)], 0.06, sign, 0.01)
            plate([(0, 0.5), (0.14, 0.14), (0.5, 0), (0.14, -0.14), (0, -0.5), (-0.14, -0.14), (-0.5, 0), (-0.14, 0.14)][::-1], (), 0.06, sign, 0.01)
    for x, y, r, h, k in ((-11.4, 6.4, 3.1, 6.2, 1), (11.6, 6.6, 3.1, 6.2, 2), (-19.6, 7, 3.2, 6.4, 3), (-28, 7, 3.3, 6.6, 4), (19.4, 8, 3.2, 6.4, 5), (-2.6, 14, 3.0, 5.8, 6), (3.4, 14.6, 3.0, 5.8, 7)):
        tent(x, y, r, h, hide, wood, ground(height, x, y), 0.2, k, 760, matter("#5a0e0a", "#b8281a", "#e85c40", scale=1.0))
    colors = [lit(c, 1.1) for c in ("#c02018", "#e0a030", "#2c8c50", "#2c60b0")]
    for a, b in (((-6.0, 6, 9.4), (-15.6, 7, 8.0)), ((6.2, 6, 9.4), (15.6, 7, 8.0)), ((-15.6, 7, 8.0), (-24, 7, 8.4)), ((-6.0, 6, 10.4), (6.2, 6, 10.4))):
        rope(a, b, 0.14, 0.035, bark)
        for k in range(1, 14):
            t = k / 14
            p = np.array(a) * (1 - t) + np.array(b) * t
            sag = 0.14 * np.linalg.norm(np.array(a) - np.array(b)) * 4 * t * (1 - t)
            mesh([(p[0] - 0.24, p[1], p[2] - sag), (p[0] + 0.24, p[1], p[2] - sag), (p[0], p[1] - 0.05, p[2] - sag - 0.62)], [(0, 1, 2)], colors[k % 4], False)
    for x, y in ((-15.8, 3.4), (15.4, 3.6), (-24, 3.4), (-9.0, 3.0), (9.2, 3.2)):
        torch(x, y, ground(height, x, y) + 2.9, wood, int(x) + 40, 360, 0.9, stand=2.9)
    forest(scatter(80, (-92, 58), (24, 74), 3, (), (0.9, 1.5)), 10, bark, foliage("#161c30", "#2c3c54", "#546480"), 2, None, 4, height)
    for x, y, r, h, k in ((-150, 240, 90, 66, 3), (110, 230, 90, 74, 5), (-50, 250, 70, 46, 8)):
        mount(x, y, r, h, matter("#241f40", "#453c5c", "#78708c", scale=0.03), -5, k)
    grass(8000, (-44, 28), (-13, 13), 0.45, foliage("#33260f", "#70542a", "#b48c4c"), height, 5, ((0, 0.6, 3.2),), 0.5, 0.028)
    sun((0.4, 0.75, -0.45), "#a8b8f0", 1.0, 0.06)
    panel((-7, -12, 9), (0, 2, 4), "#ffd8b0", 900, 4)
    sparks((0, 3, 4), (13, 5, 3), 60, "#ffc070", 4, (0.012, 0.03), 5)
    return {"exposure": 0.1, "glow": 0.9, "shadows": (0.004, 0.0, 0.014), "left": 0.42}


@picture("BannerCrafting")
def crafting():
    shot(13, 42, 2.8, 0.24)
    fog("#a86038", "#3c3454", near=40, range=80, top=13, most=0.86, shine="#ffc888", halo=0.4, tight=20)
    backdrop((0, "#4c2c20"), (1, "#1c1828"))
    ambient("#9898c0", "#a0683c", 0.55)
    stone, pale = masonry("#241c1c", "#5c4c48", "#a49484", (1.6, 0.75), scale=0.35), matter("#30282a", "#786a66", "#c8b8a8", scale=0.5, bump=0.7)
    hall(stone, matter("#241a14", "#5c4a3c", "#a08c74", scale=0.35, bump=0.7, pattern="bricks", size=(2.2, 2.2), gap=0.05), 16, 12, 8, 0.85, streaks(((0.0, "#e88038"), (0.6, "#ffc070"), (1.0, "#fff0c8")), 1.0, (0.5, 0.5, 0.3)), 11, pale, skip=(0, -1))
    iron, steel, brass = matter("#24272e", "#5c6470", "#b4bcc8", scale=0.8, metal=0.55, rough=0.36, bump=0.3), metal("#5a626c", "#b4bcc4", "#ffffff", rough=0.2, scale=0.8), gold(0.28)
    wood, dark, hot = planks("#2c190c", "#74481f", "#b87c44", (4, 0.7), scale=0.6), timber("#241409", "#6a4424", "#a87444"), lit("#fff0a0", 8, "#ff7a18")
    # The forge with its hood.
    with group(-0.4, 7.0, 0):
        block(0, 0, 0, (9.0, 5.0, 2.6), stone, 0.08, 3, cuts=10)
        block(0, 0, 2.5, (9.6, 5.4, 0.5), pale, 0.05, 4)
        for s in (-1, 1):
            block(s * 4.0, 0.4, 3.0, (1.0, 4.0, 4.0), stone, 0.08, 6 + s)
        plate([(-4.8, 6.8), (4.8, 6.8), (2.0, 11.6), (2.0, 18), (-2.0, 18), (-2.0, 11.6)], (), 3.4, stone, 0.06)
        plate([(-5.0, 6.6), (5.0, 6.6), (5.0, 7.3), (-5.0, 7.3)], (), 4.2, dark, 0.06)
        plate(circle(0.95), (), 0.4, brass, 0.06, 0, -1.8, 9.0)
        with group(0, -2.0, 9.0):
            anvil(0.05, 0, -0.42, 0.62, iron)
        mesh([(-3.5, -1.8, 3.05), (3.5, -1.8, 3.05), (3.5, 1.4, 3.3), (-3.5, 1.4, 3.3)], [(0, 1, 2, 3)], lava(0.8, 0.7, 4.0), False)
        fire(-0.9, -0.8, 3.1, 3.4, 3.2, 3, 0)
        fire(1.3, -0.9, 3.1, 2.9, 2.8, 7, 0)
    lamp(-0.4, 3.0, 4.6, "#ff9a40", 1500, 1.4)
    halo(-0.4, 4.0, 4.8, 12, "#ffa04a", 0.2)
    # The anvil with a hot blade, the hammer that has just struck.
    anvil(0.0, -0.4, 0.0, 3.9, iron, dark, 0.06)
    with group(0.1, -0.6, 5.5, 0.06):
        plate([(-4.4, 0.0), (-3.7, 0.22), (1.0, 0.22), (1.0, -0.22), (-3.7, -0.22)][::-1], (), 0.3, hot, 0.05)
        tube([(0.9, 0, 0), (2.3, 0, 0.0)], 0.13, dark, 10)
        block(0.95, 0, -0.1, (0.2, 1.1, 0.2), brass, bevel=0.04)
        sphere(2.4, 0, 0, 0.22, brass, 3)
    hammer(3.4, -0.9, 4.9, 4.4, steel, dark, 0.1, -0.85)
    lamp(-1.0, -2.4, 6.4, "#ffa850", 240, 0.5)
    halo(-1.2, -1.2, 5.6, 5.4, "#ffb860", 0.42)
    panel((-4, -9, 9), (0, -0.4, 3), "#e8f0ff", 1300, 3)
    sparks((-0.6, -0.9, 6.3), (1.5, 0.7, 0.9), 170, "#ffd880", 14, (0.012, 0.055), 3)
    # Racks of tools and arms, bellows, water, a bench for the other trades.
    for x, k in ((-8.0, 1), (8.0, 2), (-16.0, 3)):
        block(x, 11.0, 6.4, (5.6, 0.3, 0.4), dark, bevel=0.05)
        block(x, 11.0, 9.4, (5.6, 0.3, 0.4), dark, bevel=0.05)
        for j in range(5):
            a = x - 2.2 + 1.1 * j
            if (j + k) % 3 == 0:
                hammer(a, 10.7, 6.0, 3.3, iron, dark)
            elif (j + k) % 3 == 1:
                blade(a, 10.7, 5.2, 4.4, steel, brass, dark, brass)
            else:
                axe(a, 10.7, 6.0, 3.4, steel, dark)
    table(-9.4, 3.4, 2.7, 8.6, 3.0, wood, dark, 3)
    clear, cork = glass(), matter("#5a3c1c", "#a87c4c", "#dcb482", scale=2.4, bump=0.4)
    for x, c, kind in ((-12.6, lit("#d070f0", 0.95, "#5c1494"), "round"), (-11.4, lit("#7cf090", 1.1, "#0c7834"), "cone"), (-10.5, lit("#60c0ff", 0.95, "#0c4ca8"), "vial")):
        flask(x, 3.2, 2.7, 0.62, c, clear, cork, kind, 0.7)
    for x, c in ((-8.4, "#c42018"), (-7.4, "#2460b8")):
        with group(x, 3.2, 2.7, scale=0.6):
            for h in (0.0, 2.1):
                turned([(0.01, h), (0.8, h), (0.8, h + 0.25), (0.01, h + 0.25)], dark, 28)
            turned([(0.62 + 0.03 * (k % 2), 0.25 + 1.85 * k / 40) for k in range(41)], matter(c, c, "#ffc8a0", scale=1.0, bump=0.4), 30)
    crystals(-6.2, 3.2, 1.5, gem("#4a18a0", "#c070ff", 1.5), 6, 2.7, 3)
    for x, y, h in ((-13.2, 2.6, 1.0), (-9.4, 2.4, 0.9)):
        candle(x, y, 2.7, h, matter("#c0a070", "#f0dcb0"), int(x) + 20, 60)
        halo(x, y - 0.3, 3.0 + h, 1.8, "#ffc860", 0.4)
    turned([(1.3, 0), (1.45, 0.9), (1.5, 1.9), (1.34, 1.9), (1.3, 1.6), (0.01, 1.6)], wood, 30, 4.6, 1.0)
    turned([(1.32, 1.68), (0.01, 1.7)], water("#1c4c60", scale=2.0), 30, 4.6, 1.0)
    for h in (0.35, 1.45):
        turned([(1.4 + 0.08 * h, h), (1.47 + 0.08 * h, h + 0.05), (1.47 + 0.08 * h, h + 0.22), (1.4 + 0.08 * h, h + 0.27)], iron, 30, 4.6, 1.0)
    for x, y, s in ((7.4, 1.6, 1.9), (9.4, 2.2, 1.6), (-16.4, 2.0, 1.9), (-18.6, 2.6, 1.6)):
        crate(x, y, 0, s, wood, x, dark)
    for row in range(3):
        for k in range(4 - row):
            block(-3.8 - 1.2 * (k + row / 2), -0.8, 0.46 * row, (1.06, 1.9, 0.44), (brass, steel, metal("#4a2010", "#b0602c", "#ffb070", rough=0.28))[(k + row) % 3], bevel=0.08)
    for x, y in ((-13.4, 6), (6.6, 5), (-22, 5), (13, 5), (-30, 5)):
        bowl(x, y, 0, iron, int(x) + 40, 760, 1.1)
    for a, b, c in (((-20, 6, 14), (-6, 6, 13), 3), ((6, 6, 13), (18, 6, 14), 3)):
        chain(a, b, c, iron, 0.32)
    panel((-7, -12, 12), (0, 1, 4), "#fff0e0", 1700, 5)
    ray(-9, 6, 14, 5, 14, "#ffd8a0", 0.16, 0.24, 2)
    sparks((-0.4, 2, 7.5), (3.4, 2, 2.6), 90, "#ffa848", 7, (0.012, 0.036), 5)
    return {"exposure": 0.1, "glow": 0.85, "shadows": (0.004, 0.0, 0.012), "left": 0.4}


@picture("BannerProgression")
def progression():
    shot(26, 90, 5.0, 0.16)
    fog("#e8a890", "#5c6ca8", near=84, range=250, top=26, most=0.95, shine="#fff0c8", halo=0.5, tight=16)
    backdrop((0, "#ffd0a0"), (0.28, "#e89890"), (0.6, "#6c78b8"), (1, "#1c2c74"), clouds=("#ffd8b8", "#5c6098", 0.6, 2.7), glow=((0.67, 0.5), "#fff4d0", 0.6, 1.0), stars=0.4, seed=15.0)
    ambient("#8ca0d8", "#a08880", 0.6)
    stone, near_stone = matter("#241f34", "#5a5470", "#a49cb0", scale=0.1, bump=1.0, detail=9), matter("#1c1a26", "#4c4658", "#948a98", scale=0.16, bump=1.0, detail=10, top=("#f4f8ff", 0.42))
    lawn = matter("#1c2414", "#4c5c2c", "#90984c", scale=0.2, bump=0.8)
    warm, red, wood = lit("#ffe090", 12, "#ff9828"), cloth("#5a0c0a", "#d02820", "#ffd880"), timber("#241409", "#6a4424", "#a87444")
    path_of, needles, bark = matter("#8a6c4c", "#d8b488", "#fff0d0", scale=0.6, bump=0.5), foliage("#141f34", "#2c4058", "#58708c"), timber("#140c10", "#33262c", "#5c4a50")
    # The mountain of the guild: a road goes up to the light at its top.
    peak = mount(0, 22, 46, 27, near_stone, -3.2, 6, 1.12, 0.34, 330)
    points = np.zeros(len(peak.data.vertices) * 3)
    peak.data.vertices.foreach_get("co", points)
    points = points.reshape(331, 331, 3)
    across, along, heights = points[0, :, 0], points[:, 0, 1], points[..., 2]

    def mountain(x, y):
        """The height of the mountain, from its points."""
        x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
        i, j = np.interp(x, across, np.arange(331)), np.interp(y, along, np.arange(331))
        i0, j0 = np.clip(i.astype(int), 0, 329), np.clip(j.astype(int), 0, 329)
        a, b = i - i0, j - j0
        return (heights[j0, i0] * (1 - a) + heights[j0, i0 + 1] * a) * (1 - b) + (heights[j0 + 1, i0] * (1 - a) + heights[j0 + 1, i0 + 1] * a) * b

    plain = lambda x, y: -0.3 + 1.3 * fbm(np.stack([x * 0.04, y * 0.04, 0 * x + 8], -1), 4) - 1.4 * np.clip((-y - 14) / 30, 0, 1)
    land(plain, lawn, (-170, 110), (-74, 190), (420, 260))
    top_at = np.unravel_index(np.argmax(heights), heights.shape)
    summit = np.array([across[top_at[1]], along[top_at[0]], heights[top_at]])
    share = np.linspace(0, 1, 420)
    swing = np.sin(share * math.pi * 5.5 + 0.5) * (1 - share) ** 0.8
    x = summit[0] - 31 * (1 - share) ** 3.2 + swing * 19 * (0.4 + 0.6 * np.minimum(1, share * 3))
    y = summit[1] - 38 * (1 - share) ** 0.95
    z = np.maximum(mountain(x, y), plain(x, y))
    z = np.convolve(np.pad(z, 4, mode="edge"), np.ones(9) / 9, "valid") + 0.35
    road = np.stack([x, y, z], -1)
    tube(road, [1.15, 0.95, 0.62, 0.3], path_of, 10, flat=0.3)
    for k in range(8, 412, 15):
        x, y, z = road[k]
        s = 1.2 - 0.75 * k / 420
        for d in (-1, 1):
            beam((x + d * 1.25 * s, y - 0.2, z - 0.8), (x + d * 1.25 * s, y - 0.2, z + 1.9 * s), 0.1 * s, wood)
            sphere(x + d * 1.25 * s, y - 0.2, z + 2.15 * s, 0.34 * s, warm, 2)
            halo(x + d * 1.25 * s, y - 0.6, z + 2.15 * s, 2.7 * s, "#ffc860", 0.42)
        lamp(x, y - 1.6, z + 2.4 * s, "#ffb850", 150 * s, 0.5)
    # The summit: a banner, a fire, the light.
    x, y, z = summit
    pole_banner(x + 0.3, y, 5.0, 1.9, 3.0, red, wood, z - 0.5, 0.12, 0.3, 3, 0.26, gold())
    fire(x - 1.5, y - 0.4, z - 0.6, 2.0, 1.5, 3, 900)
    halo(x, y + 1.5, z + 2.4, 17, "#ffe8a8", 0.4)
    # Tents at the foot, pines, far mountains and a sea of clouds.
    for x, y, r, h, k in ((-35, -16, 2.6, 4.8, 1), (-42, -13, 2.6, 5.0, 2), (-49, -17, 2.5, 4.6, 3), (-57, -14, 2.6, 4.8, 4)):
        tent(x, y, r, h, matter("#5a2c18", "#b06438", "#eca870", scale=0.9), wood, ground(plain, x, y), 0.3, k, 520, matter("#5a0e0a", "#b8281a", "#e85c40", scale=1.0))
    fire(-38.6, -19, ground(plain, -38.6, -19), 2.6, 2.0, 6, 900)
    pole_banner(-31.4, -17, 7.6, 1.9, 4.2, red, wood, ground(plain, -31.4, -17) - 0.2, 0.1, 0.2, 7, 0.26, gold())
    pick = dice(9)
    places = []
    while len(places) < 260:
        x, y = pick.uniform(-150, 96), pick.uniform(-14, 84)
        z = max(ground(plain, x, y), float(mountain(x, y)))
        if z < 8 and np.min(np.hypot(road[:, 0] - x, road[:, 1] - y)) > 3.4 and math.hypot(x + 45, y + 15) > 13:
            places.append((x, y, pick.uniform(0.6, 1.2) * (1 - 0.04 * max(0, z))))
    forest(places, 7.4, bark, needles, 3, None, 4, lambda x, y: np.maximum(plain(x, y), mountain(x, y)))
    for x, y, r, h, k in ((-240, 330, 120, 96, 3), (-120, 380, 110, 78, 5), (190, 340, 130, 104, 8), (90, 420, 110, 74, 9)):
        mount(x, y, r, h, stone, -6, k)
    for x, y, z, w, t, k in ((-70, 120, 1, 90, 14, 2), (60, 130, 1, 90, 15, 3), (-130, 140, 1, 90, 15, 7)):
        smoke(x, y, z, w, t, "#f0c8b8", 0.7, k, 0.0, 0.9)
    sun((0.45, -0.7, -0.55), "#ffe8c8", 2.6, 0.05)
    sun((-0.3, 0.85, -0.3), "#ffc890", 1.6, 0.04)
    return {"exposure": -0.05, "glow": 0.8, "shadows": (0.004, 0.0, 0.014), "left": 0.36}


@picture("BannerTreasury")
def treasury():
    shot(12, 38, 2.6, 0.24)
    fog("#a87840", "#38345c", near=37, range=76, top=12, most=0.86, shine="#ffe0a0", halo=0.4, tight=20)
    backdrop((0, "#4c3420"), (1, "#1c182c"))
    ambient("#9c9cc4", "#a87c48", 0.75)
    stone, pale = masonry("#26201f", "#62564e", "#b0a08c", (1.7, 0.8), scale=0.35), matter("#38302c", "#867868", "#d8c8ac", scale=0.5, bump=0.7)
    hall(stone, matter("#2c2018", "#6c5640", "#b89c74", scale=0.35, bump=0.6, rough=0.5, pattern="bricks", size=(2.4, 2.4), gap=0.04), 15, 12, 7.6, 0.85, None, 13, pale, wall_holes=False)
    iron, steel, gilt = metal("#1c1e24", "#545c68", "#a8b0bc"), metal("#5a626c", "#b4bcc4", "#ffffff", rough=0.22, scale=0.8), matter("#b46c0c", "#ffc434", "#fff2b0", scale=1.2, metal=0.5, rough=0.26, bump=0.2)
    wood, dark, red = planks("#2c140a", "#74401c", "#b87440", (4, 0.5), scale=0.7), timber("#241409", "#6a4424", "#a87444"), cloth("#4a0a08", "#b81e16", "#ffd070")
    gems = [gem("#8a0c14", "#ff5058", 1.2), gem("#0c3c8a", "#60b0ff", 1.2), gem("#0c6a34", "#60ff98", 1.2), gem("#5a1c98", "#d090ff", 1.2)]
    # The great door of the vault.
    plate(circle(4.9), (), 0.8, pale, 0.12, 0, 10.6, 6.0)
    plate(circle(4.2), (), 0.9, iron, 0.12, 0, 10.2, 6.0)
    for r, w in ((3.9, 0.16), (2.5, 0.12)):
        ring = np.linspace(0, TAU, 90)
        tube(np.stack([r * np.cos(ring), 9.7 + 0 * ring, 6.0 + r * np.sin(ring)], -1), w, gilt, 9, caps=False)
    for k in range(12):
        a = TAU * k / 12
        sphere(3.25 * math.cos(a), 9.6, 6.0 + 3.25 * math.sin(a), 0.24, gilt, 3)
    for k in range(5):
        a = TAU * k / 5 + 0.3
        tube([(0, 9.3, 6.0), (2.1 * math.cos(a), 9.3, 6.0 + 2.1 * math.sin(a))], 0.15, steel, 10)
        sphere(2.1 * math.cos(a), 9.3, 6.0 + 2.1 * math.sin(a), 0.26, gilt, 3)
    sphere(0, 9.2, 6.0, 0.62, gilt, 3)
    # Open chests, heaps of gold, jewels.
    coins(0, 1.8, 0, 6.6, 1.5, gilt, 2600, 3, gems)
    chest(0, 1.2, 0.7, 2.5, planks("#5a2410", "#a85828", "#e89450", (4, 0.5), scale=0.7), gilt, 0.0, 1.85, gilt, gems, 1)
    chest(-6.6, 1.8, 0, 1.75, wood, iron, 0.3, 1.8, gilt, gems, 2)
    chest(6.8, 1.8, 0, 1.75, wood, iron, -0.3, 1.8, gilt, gems, 3)
    chest(-15.6, 3, 0, 1.9, wood, iron, 0.2, 1.8, gilt, gems, 4)
    for x, y, r, t, k in ((-10.8, 3.0, 2.6, 1.7, 5), (10.8, 3.4, 2.8, 1.8, 6), (-20.4, 3.6, 2.9, 1.8, 7), (-28, 4, 3.0, 1.7, 8), (16.6, 4, 2.8, 1.7, 9)):
        coins(x, y, 0, r, t, gilt, 700, k, gems)
    lamp(0, -2.4, 4.8, "#ffe8b0", 520, 0.8)
    lamp(-6.6, -2.2, 4.0, "#ffdc98", 260, 0.8)
    lamp(7.4, -2.2, 4.0, "#ffdc98", 260, 0.8)
    halo(0, 0.2, 4.0, 9.0, "#ffe08a", 0.3)
    cup = curve([(0.5, 0, 0), (0.5, 0, 0.08), (0.12, 0, 0.3), (0.1, 0, 0.7), (0.5, 0, 1.0), (0.62, 0, 1.6), (0.56, 0, 1.6), (0.4, 0, 1.1), (0.02, 0, 0.95)], 5)
    for x, y, z, s, l in ((-3.2, -0.6, 0.5, 1.0, 0.0), (3.4, -0.7, 0.45, 0.9, 0.25), (-9.0, 0.6, 0.1, 1.0, -0.2), (4.6, 0.1, 0.3, 1.1, 0.0), (9.0, 1.0, 0.4, 1.0, 0.1)):
        with group(x, y, z, 0, s, l):
            turned([(max(0.01, p[0]), p[2]) for p in cup], gilt, 32)
    for x, y, z, s, k in ((-2.0, -1.1, 0.3, 0.42, 0), (1.9, -1.2, 0.3, 0.46, 1), (-4.6, -0.6, 0.2, 0.36, 2), (0.3, -1.5, 0.2, 0.36, 3), (5.6, -0.8, 0.15, 0.4, 0), (-7.6, -0.4, 0.2, 0.4, 1), (-12.2, 0.6, 0.4, 0.44, 2)):
        rock(x, y, z, (s, s, s * 0.9), gems[k], k, 2, 8, 0.0)
    for x, y, z, l, k in ((-2.8, 1.9, 0.7, 0.42, 1), (3.0, 1.9, 0.7, -0.38, 2), (-11.2, 2.8, 1.0, 0.3, 3)):
        blade(x, y, z, 5.0, steel, gilt, matter("#4a0a08", "#a82018"), gems[k % 4], l)
    with group(4.9, 3.4, 1.0, -0.2, 1.0, 0.12):
        plate([(-1.2, 1.4), (0, 1.7), (1.2, 1.4), (1.1, 0.0), (0.6, -1.0), (0, -1.5), (-0.6, -1.0), (-1.1, 0.0)][::-1], (), 0.3, matter("#4a0a08", "#a82018", "#e85840", scale=1.0, rough=0.4), 0.06, 0, 0, 1.4)
        plate([(-0.5, 0.6), (0, 0.8), (0.5, 0.6), (0.4, -0.2), (0, -0.7), (-0.4, -0.2)][::-1], (), 0.4, gilt, 0.05, 0, 0, 1.4)
    # Crates and barrels of the guild, banners, fires.
    for x, y in ((-13.4, 1.0), (-12.2, 1.6), (8.9, 0.4), (-18.2, 1.8)):
        barrel(x, y, 0, 0.72, 1.9, wood, iron)
    for x, y, s in ((12.8, 2.6, 2.0), (-23.6, 3.2, 2.1), (-25.8, 3.8, 1.8)):
        crate(x, y, 0, s, wood, x, dark)
    for x in (-3.8, 3.8, -11.4, 11.4, -19, -26.6):
        drape(x, 9.7, 11.6, 2.0, 6.6, red, 0.05, int(x) + 40)
    for x, y in ((-5.4, 5.4), (5.4, 5.4), (-13.2, 5.6), (13.4, 5.6), (-21, 5.6), (-30, 5.6)):
        bowl(x, y, 0, iron, int(x) + 40, 760, 1.1)
    for x, k in ((-1.4, 2), (-9.6, 5), (6.0, 7)):
        ray(x, 5, 14, 5.0, 14, "#ffe8b0", 0.18, 0.22, k)
    panel((-6, -11, 11), (0, 1, 3), "#fff4e0", 3400, 5)
    sparks((0, 0, 3.4), (5.4, 2, 1.8), 130, "#fff0a0", 9, (0.012, 0.04), 3)
    return {"exposure": 0.1, "glow": 0.85, "shadows": (0.004, 0.0, 0.012), "left": 0.4}
