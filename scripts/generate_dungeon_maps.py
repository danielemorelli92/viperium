#!/usr/bin/env python3
"""Draw the painted maps of a dungeon, in Viperium/MapBlackmaw.blp.

For a dungeon with heights, water and bridges the plain roads of DungeonPlans do
not say enough. Every map is modelled here from outlines of ours, in the pixels of
the floors that ViperiumDB/GuideBlackmawHold.lua uses; CELLS gives its place in the
texture, the same as `picture` there. Needs Blender as a Python module
(`pip install bpy numpy scipy pillow`) and about a minute for each map. Usage:

    python3 scripts/generate_dungeon_maps.py [--sheet preview.png] [--draft FOLDER MAP ...]
"""

from __future__ import annotations

import argparse
import math
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import blp  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import finish  # noqa: E402
import kit  # noqa: E402
from kit import ambient, block, clones, dice, group, lamp, lit, matter, plate, rock, sun, tube  # noqa: E402
from maps import EVEN, LEAN, UNIT, Floor, ease, shades, spin  # noqa: E402
from parts import arch, bush, foliage, mount, pine_shape, tent, timber  # noqa: E402

# Map: the part of the floor (left, top, width, height), then the cell in the
# texture (left, top, width, height), counted on a sheet of 1024 pixels.
SHEET = 1024
CELLS = {
    "outside": ((132, 60, 740, 560), (0, 0, 472, 357)),
    "grotto": ((150, 84, 740, 508), (474, 0, 480, 330)),
    "hold": ((-26, 66, 650, 640), (0, 359, 341, 336)),
    "elders": ((-40, 316, 640, 570), (343, 359, 339, 302)),
    "burrow": ((50, 286, 490, 470), (684, 359, 338, 324)),
    "depths": ((205, 95, 480, 450), (0, 713, 328, 307)),
    "whole": ((0, 0, 530, 480), (412, 713, 335, 303)),
}
# The texture holds as many pixels as this for each one of the sheet.
SHARP = 2

# The north is at the top, as on the minimap. These floors are outlined as the drawn maps
# have them, with the north on another side, and turned here; the guide uses the pixels
# after the turn.
TURNS = {name: (0, 1, -1, 0, 668, 0) for name in ("hold", "elders", "burrow")}
TURNS["depths"] = spin(193, 501, 334)

BLUE = ("#083a54", "#15708f", "#3fb2c4", "#a5e8e4")
GREEN = ("#1f4d0c", "#4f9a1e", "#8fd238", "#dcf58c")
WARM, DUSK = "#ffc27c", "#8fa8dc"


def cave_light():
    ambient("#8c96b4", "#5c5044", 1.0)
    sun((0.72, 0.3, -0.75), "#ece8f0", 2.6, 0.12)


def dim(floor, side, way):
    """The passages off the way are darker."""
    floor.soil *= (1 - 0.62 * ease(-way, 0, 12) * (side > 0))[..., None]


def rubble(floor, inside, count, seed=0, size=(0.16, 0.42)):
    """Stones along the walls, out of the way."""
    stone = matter("#5a4a36", "#a08a68", "#d8c6a0", scale=1.6, bump=0.6)
    pick, rows, columns = dice(seed + 5), *np.nonzero((inside > 2) & (inside < 6))
    for index in pick.integers(len(rows), size=count):
        x, y = floor.u[rows[index], columns[index]], floor.v[rows[index], columns[index]]
        s = pick.uniform(*size)
        rock(*floor.place(x, y, s * 0.2), (s, s * 0.85, s * 0.7), stone, int(index), 2, 7)


def mouth(floor, x, y, size, seed=0, colors=("#4a3e30", "#8a7658", "#c4b08a")):
    """The dark opening of a cave, in its mound of rock."""
    s, stone = size / UNIT, matter(*colors, scale=0.9, bump=0.9)
    with group(*floor.place(*floor.spot(x, y))):
        angle = np.linspace(-0.1, math.pi + 0.1, 24)
        tube(np.stack([1.2 * s * np.cos(angle), 0 * angle, 1.6 * s * np.sin(angle) - 0.1], -1), 0.3 * s, stone, 14, 0.7, seed)
        rock(0, 1.25 * s, 0.4 * s, (1.45 * s, 0.95 * s, 1.35 * s), stone, seed + 20, 4)
        for side in (-1, 1):
            rock(side * 1.45 * s, 0.1 * s, 0.1 * s, (0.6 * s, 0.6 * s, 0.6 * s), stone, seed + 24 + side, 3)
        plate(arch(2.3 * s, 1.65 * s), (), 0.05, lit("#020202", 0.0), 0, 0, -0.05 * s, -0.1)


def log(floor, start, stop, wide, broken=False, above=0.25):
    """A trunk laid as a bridge between two places."""
    a, b = (np.array(floor.place(*floor.spot(*end), above, ground=0.0)) for end in (start, stop))
    bark, wood = timber("#6a4020", "#b87c48", "#ecb878", scale=2.2), matter("#a8743c", "#e8bc7c", "#ffe2ac", scale=3.0, bump=0.2)
    r = wide / UNIT / 2
    path = a + (b - a) * np.linspace(0, 1, 14)[:, None]
    tube(path, [r] * 11 + [r * 0.9, r * 0.55, r * 0.12] if broken else r, bark, 22, 0.12, int(wide))
    along = (b - a) / np.linalg.norm(b - a)
    for end, out in ((a, -1),) if broken else ((a, -1), (b, 1)):
        tube([end + along * out * 0.02, end + along * out * 0.05], r * 0.86, wood, 22)
    for k, t in enumerate((0.3, 0.55, 0.72)):
        foot = a + (b - a) * t
        tube([foot, foot + np.array([0.3 * (-1) ** k, 0.2, 1.0]) * r * 1.9], [r * 0.24, r * 0.12], bark, 8)


def grotto(floor):
    inside = floor.region("222,262 252,246 300,262 330,256 372,268 400,282 436,214 480,190 520,140 560,116 612,108 660,118 "
                          "680,112 740,106 790,124 800,170 786,214 800,270 806,330 836,400 842,440 818,466 786,452 776,420 744,330 "
                          "728,300 690,306 668,320 706,370 716,440 690,500 640,540 584,546 560,526 580,500 630,494 658,452 656,404 "
                          "624,372 590,356 500,360 420,362 392,356 372,382 316,392 262,378 240,340 226,300", ragged=9)
    # Pillars of rock the way goes round.
    pillars = floor.region("430,322 470,270 540,228 582,238 570,272 510,312 450,330", "634,240 690,226 732,238 734,260 700,278 652,266", ragged=7, seed=2)
    inside = np.minimum(inside, -pillars)
    floor.ledge("420,304 414,340 418,370")
    floor.cave(inside)
    floor.pool(floor.region("256,328 300,318 352,334 362,346 340,368 300,374 268,352", ragged=6, seed=3), BLUE, glow=0.1)
    floor.light(inside, WARM, 330, 92)
    rubble(floor, inside, 110, 1, (0.12, 0.5))
    cave_light()


def hold(floor):
    corridor = "176,560 164,500 152,466 118,418 118,396 143,382 184,392 240,438 279,448 335,442 365,412 374,375 369,344"
    way = floor.region((24, "369,344 350,316 348,280 354,230 345,208 316,198"), (26, corridor), (26, "369,344 394,336 471,292 514,250 530,220"),
                       "88,392 104,380 122,392 124,416 106,426 90,416",
                       "268,566 330,530 364,524 362,570 336,620 330,680 300,680 300,612 240,596 196,606 164,582 170,546 196,540 220,566")
    side = floor.region((18, "369,344 340,350 304,342 284,334"), seed=1)
    hall = floor.region("496,120 560,104 632,116 682,160 690,215 660,266 600,290 545,282 505,246 484,196", ragged=2, seed=2)
    dim(floor, side, np.maximum(way, hall))
    floor.boards(hall, math.pi / 2 + 0.15, 9)
    # The gap that the trunk bridges, and the one where the other trunk is broken.
    gap = floor.region("268,412 296,404 306,436 300,486 274,492 264,452", "276,312 284,340 262,374 226,380 216,350 240,322", ragged=7, seed=3)
    floor.soil *= (1 - 0.9 * ease(floor.hole(gap > 0, 4.0), 0.0, 0.8))[..., None]
    floor.ledge("362,528 330,534 270,564")
    floor.stairs((352, 226), (318, 198), 22, 5)
    inside = np.maximum(np.maximum(way, side), np.maximum(hall, gap))
    floor.cave(inside)
    log(floor, (254, 447), (318, 447), 24)
    log(floor, (284, 334), (230, 354), 17, True)
    floor.light(np.where(gap > -8, 0, way), WARM, 170)
    floor.light(hall, "#ffb468", 260, 70, 2.0)
    for x, y in ((286, 447), (266, 341)):
        lamp(*floor.place(*floor.spot(x, y), 2.4, 0.0), WARM, 130, 0.5)
    rubble(floor, np.where(hall > 0, 0, inside), 60, 1)
    cave_light()


def elders(floor):
    way = floor.region((24, "746,260 730,225 728,196 690,150 674,116 650,102 626,114 608,150 596,200 545,204 490,212"),
                       "402,214 440,192 500,196 510,240 496,290 440,308 408,284", "344,392 372,372 394,392 402,450 372,440 350,424",
                       (24, "424,286 402,350 394,400 412,450 432,490 432,545 450,574 485,590 566,600"),
                       "440,470 480,452 520,476 524,520 496,560 440,560 424,510")
    side = floor.region((18, "728,200 760,180 800,166 826,168 836,206 853,220"), (18, "596,195 598,214 582,238"),
                        (18, "526,588 572,512 625,462 674,440"), seed=1)
    dim(floor, side, way)
    floor.stairs((736, 238), (746, 258), 20, 3)
    floor.stairs((526, 592), (566, 600), 20, 5)
    inside = np.maximum(way, side)
    floor.cave(inside)
    floor.pool(floor.region("412,224 442,204 490,208 498,240 486,280 442,294 416,274", ragged=8, seed=2), GREEN, glow=0.22, seed=1)
    floor.pool(floor.region("648,142 670,134 682,152 672,190 646,206 638,172", ragged=4, seed=3), BLUE, glow=0.1, seed=2)
    floor.pool(floor.region("462,492 484,484 496,506 484,536 462,530", ragged=4, seed=4), BLUE, glow=0.1, seed=3)
    floor.light(way, WARM, 170)
    lamp(*floor.place(*floor.spot(454, 246), 1.6), "#a8ff50", 260, 0.8)
    rubble(floor, inside, 60, 1)
    cave_light()


def burrow(floor):
    way = floor.region((26, "340,508 390,508 440,480 480,467 525,465 566,445 582,405 568,370 530,340 506,314"))
    den = floor.region("486,302 490,240 516,200 560,180 610,186 660,178 698,204 696,240 660,258 610,266 566,286 534,322 508,330", ragged=7, seed=1)
    low = floor.region("462,352 500,356 530,385 566,398 566,430 545,450 506,436 492,396", seed=2)
    side = floor.region((22, "530,340 480,310 422,275 397,230 387,190 408,146"), "540,462 572,462 590,500 594,570 560,600 524,570 520,510", seed=3)
    red = ("#401713", "#7a322a", "#a5503f", "#cf7f62")
    floor.color_soil(low, red, 0.75)
    floor.color_soil(den, red)
    dim(floor, side, np.maximum(np.maximum(way, den), low))
    floor.ledge("500,358 530,388 562,402")
    # The hole behind the Behemoth, with the light of the water far below.
    depth = floor.hole(floor.near(656, 218) < 27, 9.0)
    floor.soil = np.where((depth > 0)[..., None], shades(1 - depth, "#04121c", "#0d3a52", "#4f4238", "#a08a68"), floor.soil)
    inside = np.maximum(np.maximum(way, den), np.maximum(low, side))
    floor.cave(inside)
    floor.shine((depth > 0) * ease(depth, 0.4, 1.0), "#5fd0ff", 0.55)
    floor.pool(floor.region("536,500 574,498 584,548 562,588 536,566", ragged=4, seed=4), BLUE, glow=0.1)
    rim = matter("#6c5c3c", "#c9b078", "#fff0c0", scale=1.6, bump=0.6)
    for k in range(22):
        a = math.tau * k / 22
        rock(*floor.place(*(np.array(floor.spot(656, 218)) + 30 * np.array([math.cos(a), math.sin(a)])), 0.12, ground=0.0), (0.42, 0.34, 0.32), rim, k, 2)
    floor.light(way, WARM, 170)
    floor.light(den, "#ff7a58", 300, 74, 1.9)
    lamp(*floor.place(*floor.spot(556, 540), 1.6), "#8fd8ff", 120, 0.6)
    rubble(floor, inside, 70, 1)
    cave_light()


def depths(floor):
    inside = floor.region("336,196 372,172 430,178 500,206 546,250 552,296 600,306 680,300 740,336 756,390 790,440 780,480 "
                          "730,484 690,498 620,488 570,440 552,384 520,360 440,346 372,310 338,256", ragged=9)
    # The circle where the last boss waits.
    far = floor.near(652, 400)
    x, y = floor.spot(652, 400)
    way = np.arctan2(floor.v - y, floor.u - x)
    spokes = (1 - ease(np.abs(np.sin(way * 4)) * far / 4, 1.0, 2.0)) * (far < 78) * 0.7
    signs = np.maximum(np.maximum(floor.ring(652, 400, 78, 4), floor.ring(652, 400, 50, 2.5)), np.maximum(spokes, floor.ring(652, 400, 20, 2.5)))
    floor.soil += (shades(0.5 + 0.5 * floor.noise(20, 4, 8), "#33204a", "#6d4a8c", "#9870bc") - floor.soil) * (0.9 * (1 - ease(far, 74, 80)))[..., None]
    floor.cave(inside)
    floor.shine(signs * (inside > 0), "#c98cff", 1.6)
    floor.pool(floor.region("350,206 380,186 440,192 498,220 534,262 532,330 470,334 400,310 356,266", ragged=8, seed=1), BLUE, glow=0.14, flow=1.5)
    # Where one falls from the hole: foam and rings on the water.
    drop = floor.near(428, 268)
    floor.shine((np.exp(-(drop / 15) ** 2) + 0.4 * (0.5 + 0.5 * np.cos(drop * 0.75)) * np.exp(-(drop / 30) ** 2)) * (floor.high < 0), "#c8f4ff", 0.8)
    mouth(floor, 752, 458, 24)
    floor.light(np.where(far < 92, 0, inside), WARM, 260, 70)
    lamp(*floor.place(x, y, 2.4), "#b060ff", 520, 1.4)
    lamp(*floor.place(*floor.spot(440, 262), 2.6), "#7fd8ff", 420, 1.4)
    rubble(floor, inside, 80, 1, (0.12, 0.42))
    cave_light()


def trees(floor, inside, count, gap, clear, shapes, size=(0.75, 1.2), seed=0):
    """Plants trees over a region, `gap` pixels from each other and away from what must stay clear."""
    pick, found = dice(seed + 8), []
    rows, columns = np.nonzero((inside > 7) & (clear > 0))
    for index in pick.permutation(len(rows))[: count * 60]:
        x, y = floor.u[rows[index], columns[index]], floor.v[rows[index], columns[index]]
        if all(math.hypot(x - a, y - b) > gap for a, b in found):
            found.append((x, y))
            if len(found) == count:
                break
    for x, y in sorted(found, key=lambda place: place[1]):
        s, turn = pick.uniform(*size), pick.uniform(0, math.tau)
        a, b, c = floor.place(x, y)
        for part in shapes[pick.integers(len(shapes))]:
            clones(part, [(a, b, c + 500 * s - 0.05, turn, s)])


def pines(tall, needles, kinds=4, seed=0, layers=9):
    shapes = []
    for k in range(kinds):
        with group(0, 0, -500):
            shapes.append(pine_shape(tall, timber(), needles, seed + k, None, layers))
    return shapes


def crowns(tall, leaves, kinds=4, seed=0):
    """Trees with a round crown."""
    shapes = []
    for k in range(kinds):
        pick = dice(seed + k + 40)
        with group(0, 0, -500) as parts:
            tube([(0, 0, -0.2), (0.05, 0, tall * 0.6)], [tall * 0.05, tall * 0.03], timber(), 7)
            bush([(pick.uniform(-0.2, 0.2) * tall, pick.uniform(-0.2, 0.2) * tall, tall * pick.uniform(0.55, 0.85)) for _ in range(6)], leaves, tall * 0.21, 130, tall * 0.13, seed + k)
        shapes.append(list(parts))
    return shapes


def planks(floor, start, stop, wide, ground, count, sag=0.5, posts=True):
    """A hanging bridge between two places: boards on two ropes, with its rails."""
    wood, cord = timber("#8a5c30", "#d6a666", "#ffe0a8", scale=2.4), timber("#a08458", "#e0c696", "#fff0cc", scale=4.0)
    a, b = (np.array(floor.place(*floor.spot(*end), ground=ground)) for end in (start, stop))
    turn = math.atan2(b[1] - a[1], b[0] - a[0])
    half = wide / UNIT / 2
    side = np.array([-math.sin(turn), math.cos(turn), 0]) * half
    at = lambda t, up=0.0: a + (b - a) * t + np.array([0, 0, up - sag * 4 * t * (1 - t)])
    long = np.linalg.norm(b - a) / count
    for k in range(count):
        x, y, z = at((k + 0.5) / count)
        block(x, y, z - 0.06, (long * 0.74, wide / UNIT * (0.94 + 0.1 * (k * 7 % 5) / 5), 0.12), wood, 0.05, k, turn + 0.05 * math.sin(k * 2.4))
    for edge in (-1, 1):
        for up, thick in ((0.0, 0.07), (0.75, 0.06)):
            tube([at(t, up * (1 + 0.25 * (2 * t - 1) ** 2)) + side * edge for t in np.linspace(0, 1, 24)], thick, cord, 7)
        for k in range(count // 3 + 1):
            t = k / (count // 3)
            tube([at(t) + side * edge, at(t, 0.75 * (1 + 0.25 * (2 * t - 1) ** 2)) + side * edge], 0.035, cord, 5)
        for end in (0.0, 1.0) if posts else ():
            foot = at(end) + side * edge * 1.15
            tube([foot - (0, 0, 0.5), foot + (0, 0, 1.5)], 0.17, wood, 9)


def outside(floor):
    low, high, top = 0.0, 1.7, 3.3  # the thicket, the grove and the terrace of the hold, the peak
    thicket = floor.region("640,195 700,182 780,200 800,250 770,290 720,320 715,400 780,415 840,440 850,520 "
                           "815,585 700,605 590,600 555,560 580,510 610,480 612,400 610,330 625,280", ragged=9)
    grove = floor.region("150,400 165,330 160,250 200,190 300,170 400,185 470,195 505,215 520,260 500,300 560,325 604,335 "
                         "606,380 604,455 590,470 572,440 548,420 532,440 528,500 505,548 470,560 430,545 "
                         "300,520 230,505 170,490", ragged=8, seed=1)
    terrace = floor.region("690,342 725,318 770,300 830,305 850,350 825,388 760,396 705,392", ragged=7, seed=2)
    peak = floor.region("276,492 284,432 330,400 400,382 456,390 470,430 466,492 440,512 380,500 330,508", ragged=8, seed=3)
    lake = floor.region("232,140 290,140 335,168 352,195 384,218 378,260 388,292 362,318 300,316 250,326 222,300 226,275 206,255 216,225", ragged=7, seed=4)
    paths = floor.region((17, "207,448 253,386 310,352 384,337 457,344 505,356 566,364"), (14, "430,338 446,270 484,226"),
                         (14, "494,360 501,433 487,515 466,533 446,518 436,488"), (14, "736,364 772,342"), ragged=4, size=16, seed=5)
    way = floor.line("556,392 552,430 566,478 596,502 632,490")
    down, _, along, long = floor.track(way)
    ramp = np.where((along > 0) & (along < long), 15 + 3 * floor.noise(16, 3, 6) - down, -np.maximum(down - 15, 1))

    # The mountains around: they rise to the north and stay low in front.
    height, paint = floor.rock(("#3c3226", "#66573f", "#8c7a58", "#b4a27c"), 46)
    north = 1 - ease(floor.v, 150, 470)
    floor.high = 0.7 + 2.4 * north + height
    floor.paint = paint
    # The wall that the water falls from.
    falls = 9.4
    head = floor.region("196,20 300,20 300,84 262,92 232,92 200,80", ragged=5, seed=7)
    cliffs = np.zeros(floor.u.shape, bool)
    for inside, height in ((head, falls + 0.4 * floor.noise(22, 4, 9)), (thicket, low + 0.16 * floor.noise(22, 4, 4)), (grove, high + 0.2 * floor.noise(40, 4, 5)),
                           (terrace, high + 0.12 * floor.noise(30, 4, 6)), (peak, top + 0.3 * floor.noise(40, 4, 7)),
                           (ramp, high + (low - high) * np.clip(along / long, 0, 1))):
        cliffs = (cliffs | floor.level(inside, height)) & (inside <= 0)
    floor.cliffs(cliffs, ("#4a3b2a", "#86714f", "#b79f74", "#e2cda0"))
    grass = floor.earth(("#3f4a18", "#66722a", "#8a9440", "#aeb35e"), 1)
    for inside, ground in ((thicket, floor.earth(("#5a2c12", "#90501f", "#bf7a34", "#dca25a"), 2)), (grove, grass),
                           (terrace, grass), (peak, floor.earth(("#5a5a24", "#8a8a3c", "#b2ad58", "#d2c97c"), 3))):
        floor.color((inside > 0) & ~cliffs & ((inside is not thicket) | (floor.high < 0.6)), ground * (0.8 + 0.2 * ease(inside, 0, 8))[..., None])
    floor.color(ramp > 0, floor.earth(("#5c4426", "#94703e", "#bd965a", "#dcb980"), 4) * (1 - 0.62 * ease(np.abs((along / 13) % 1 - 0.5), 0.33, 0.45))[..., None])
    floor.color(ease(paths, -1, 2) * (np.maximum(grove, terrace) > -4), floor.earth(("#8a6c42", "#b8965e", "#dcbf88", "#f2deae"), 5))
    floor.pool(lake, BLUE, high - 0.2, 0.05, 1, 1.6)
    # The water that falls into the lake.
    fall = (np.abs(floor.u - 242 - (floor.v - 84) * 0.14) < 19 + 3 * floor.noise(14, 3, 14)) & (floor.v < 156) & (floor.v > 60)
    thread = floor.noise(10, 3, 15, True, 0.12)
    floor.color(fall, shades(0.25 + 0.9 * thread, "#5fb4d8", "#c4ecf8", "#ffffff"), 0.4)
    floor.shine(fall, "#a8dcf0", 0.12)
    spray = np.exp(-(np.hypot((floor.u - 252) / 26, (floor.v - 157) / 9)) ** 2)
    floor.color(0.9 * spray, shades(np.ones_like(spray), "#ffffff", "#f4fdff"))

    # Mountains, away from what is walked.
    stone = matter("#3c3226", "#6e5e46", "#a4916c", scale=0.34, bump=0.8, detail=8)
    for x, y, r, h, k in ((160, 112, 4.6, 8, 1), (338, 128, 5.2, 9.5, 2), (412, 118, 5.0, 8.5, 3), (508, 132, 5.6, 9.5, 4), (590, 130, 5.0, 9, 5),
                          (664, 128, 4.6, 8, 6), (748, 126, 5.4, 9, 7), (842, 160, 5.2, 9.5, 8), (866, 256, 4.4, 7.5, 9), (880, 396, 3.2, 5, 10),
                          (138, 236, 3.4, 6, 11), (128, 330, 3.0, 5, 12), (166, 590, 4.4, 5.5, 13), (258, 612, 4.8, 5.5, 14), (350, 616, 4.6, 5, 15),
                          (448, 622, 4.2, 4.5, 16), (566, 264, 3.7, 7.0, 17), (598, 270, 2.7, 5.0, 18), (532, 268, 2.4, 4.2, 19)):
        a, b, _ = floor.place(x, y, ground=0.0)
        z = 1.2 if y < 500 else -0.6
        mount(a, b - z * LEAN, r, h, stone, z, k, 1.15, steps=110)
    mouth(floor, 196, 452, 20, 1)
    mouth(floor, 488, 214, 15, 2)
    mouth(floor, 712, 206, 15, 3)
    mouth(floor, 790, 330, 20, 4)
    planks(floor, (570, 366), (738, 366), 20, high + 0.1, 30)
    hide, pole = matter("#5a3418", "#a86c3c", "#dea468", scale=1.4, bump=0.6), timber()
    for x, y, r in ((318, 336, 1.0), (352, 326, 0.9), (232, 356, 1.0), (640, 577, 1.05), (712, 587, 1.1), (760, 562, 1.0)):
        a, b, c = floor.place(x, y)
        tent(a, b, r, r * 1.9, hide, pole, c, 0.3 * math.sin(x), int(x))
    # What must stay clear of trees: ways, water, the bridge, the places of the bosses.
    clear = np.minimum(np.minimum(-paths - 7, -lake - 8), -ramp - 8)
    clear = np.minimum(clear, np.abs(floor.v - 366) - 24 * (np.abs(floor.u - 654) < 96))
    for x, y in ((418, 462), (660, 440), (782, 545), (712, 206), (488, 214), (790, 330), (196, 452)):
        clear = np.minimum(clear, floor.near(x, y) - 17)
    needles, leaves = foliage("#1e3414", "#3f6424", "#7c9a3c"), foliage("#6e2408", "#c25a14", "#ffae42")
    green = foliage("#33480f", "#6c8420", "#b2bc48")
    trees(floor, grove, 96, 14, np.minimum(clear, -peak - 9), pines(3.2, needles) + crowns(2.6, green), seed=1)
    trees(floor, peak, 24, 15, np.minimum(clear, peak - 12), pines(3.0, needles, seed=5) + crowns(2.4, green, seed=5), seed=2)
    trees(floor, terrace, 12, 13, clear, pines(2.8, needles, seed=9), seed=3)
    trees(floor, np.where(floor.high < 0.6, thicket, -1), 104, 15, clear, crowns(2.8, leaves, 6) + pines(3.4, foliage("#5a2408", "#a84a14", "#e88c34")), seed=4)
    ambient("#a8bce0", "#7c6848", 0.85)
    sun((0.66, 0.42, -0.72), "#ffe2b4", 4.2, 0.03)
    return {"exposure": -0.1, "saturation": 1.12}


def whole(floor):
    """The dungeon cut open and seen from the side: what lies over what."""
    line = [(-60, 125), (-10, 125), (40, 122), (62, 116), (78, 100), (92, 80), (102, 62), (118, 50), (136, 47), (152, 53), (162, 64), (174, 88), (188, 106), (214, 120),
            (250, 121), (276, 121), (286, 131), (293, 156), (300, 176), (312, 187), (332, 188), (352, 187), (362, 176), (370, 148), (376, 122), (392, 116),
            (402, 92), (420, 64), (444, 42), (470, 30), (505, 20), (540, 10), (600, -8)]
    ground = np.interp(floor.u, *kit.curve(line, 8).T) + 1.6 * floor.noise(18, 3, 1)
    sky = ground - floor.v
    corridor = 20
    caves = floor.region((15, "214,116 220,132 236,150 214,178"), "130,178 170,164 226,166 262,184 250,212 200,222 146,214", (16, "250,196 290,196 318,184"),
                         # The hold, one floor under the other.
                         "386,108 412,100 432,116 428,140 392,140", (corridor, "424,128 450,150 440,182 462,196"),
                         (corridor, "446,192 420,214 372,236 320,262"), "236,264 262,238 306,240 326,264 306,290 256,292",
                         (corridor, "270,284 262,316 310,344 366,350"), "236,430 270,402 330,398 380,414 452,408 486,430 474,456 400,462 290,464 246,454", ragged=5, size=22)
    hall = floor.region("440,184 470,166 506,172 514,202 490,222 452,216", ragged=4, seed=1)
    den = floor.region("352,350 372,322 420,316 466,328 480,354 450,378 380,380", ragged=5, seed=2)
    drop = floor.region((13, "404,128 404,330"), (9, "449,366 452,424"), ragged=2, seed=3)
    floor.color_soil(den, ("#401713", "#7a322a", "#a5503f", "#cf7f62"))
    floor.color_soil(hall, ("#4a2411", "#8a4c24", "#b87440", "#d89c62"))
    floor.color_soil(np.minimum(drop, -np.maximum(np.maximum(caves, hall), den) + 3), ("#241c16", "#4a3c2e", "#6e5c46", "#8c785c"))
    inside = np.maximum(np.maximum(caves, hall), np.maximum(den, drop))
    floor.cave(np.maximum(inside, sky), 2.4, rise=0.8)
    # The sky, far behind, and the grass on what is cut.
    open_air = sky > 0
    share = np.clip(floor.v / 190, 0, 1)
    clouds = ease(floor.noise(90, 5, 5, squash=2.6), 0.0, 0.7) * 0.34
    air = shades(share, "#173447", "#2f5a68", "#6c8a7c", "#c8a878") * (1 - clouds[..., None]) + np.array(kit.rgb("#e8cca4")[:3]) * clouds[..., None]
    floor.color(open_air, air * 0)
    floor.glow = np.where(open_air[..., None], air * 0.85, floor.glow)
    turf = ease(sky, -13, -9) * ~open_air * (inside < -3)
    valley = (floor.u > 296) & (floor.u < 366)
    floor.color(turf, np.where(valley[..., None], floor.earth(("#6a3412", "#a85c20", "#d88838", "#f0b060"), 2), floor.earth(("#3a4418", "#5c6a26", "#7c8838", "#9ca050"), 1)))
    # The spiral way to the peak.
    floor.color(0.75 * ease(floor.region((4, "88,106 118,98 150,94 128,85 104,80 126,73 146,66 134,60 124,54"), ragged=1), -1, 1) * ~open_air, floor.earth(("#8a6c42", "#b8965e", "#dcbf88", "#f2deae"), 5))
    floor.pool(floor.region("278,276 262,254 290,248 308,262 300,280", ragged=3, seed=4), GREEN, glow=0.25, seed=1)
    floor.pool(floor.region("404,430 440,418 476,430 466,450 410,452", ragged=3, seed=5), BLUE, glow=0.14, seed=2)
    floor.shine(np.exp(-(floor.near(300, 432) / 20) ** 2) * (caves > 2), "#a860f0", 0.7)
    # Trees, tents of the wood and the hanging bridge, all seen from the side.
    for x, y, tall, needles, k in ((192, 112, 2.0, "green", 1), (250, 121, 2.3, "green", 2), (264, 121, 1.8, "green", 3), (20, 124, 2.1, "green", 4), (304, 186, 2.2, "wood", 5),
                                   (318, 188, 1.7, "wood", 6), (346, 187, 2.1, "wood", 7), (358, 184, 1.7, "wood", 8), (446, 40, 2.0, "green", 9), (478, 27, 2.3, "green", 10), (512, 17, 1.9, "green", 11)):
        with group(*floor.place(x, y, ground=1.6), tip=-math.pi / 2):
            pine_shape(tall, timber(), foliage("#1e3414", "#4a7028", "#8cac44") if needles == "green" else foliage("#6e2408", "#c25a14", "#ffae42"), k, None, 9)
    wood = timber("#8a5c30", "#d6a666", "#ffe0a8", scale=2.4)
    deck = lambda t, up=0.0: floor.place(280 + 100 * t, 119 - 2 * t + 9 * 4 * t * (1 - t) * (0.9 if up else 1) - up, ground=1.9)
    for up, thick in ((0, 0.14), (8, 0.07)):
        tube([deck(t, up) for t in np.linspace(0, 1, 20)], thick, wood, 7)
    for t in np.linspace(0, 1, 13):
        tube([deck(t), deck(t, 8)], 0.05 if 0 < t < 1 else 0.12, wood, 6)
    with group(*floor.place(44, 121, ground=2.2)):
        angle = np.linspace(0, math.pi, 20)
        tube(np.stack([1.15 * np.cos(angle), 1.35 * np.sin(angle), 0 * angle], -1), 0.3, matter("#4a3e30", "#8a7658", "#c4b08a", scale=0.9, bump=0.9), 12, 0.6, 3)
        kit.mesh([(1.1 * math.cos(a), 1.3 * math.sin(a), 0.05) for a in angle], [tuple(range(20))], lit("#020202", 0.0), False)
    ambient("#8c96b4", "#5c5044", 1.0)
    sun((0.6, -0.4, -0.75), "#fff0dc", 2.6, 0.1)
    floor.light(caves, WARM, 150, 44, 1.5)
    for x, y, color, power in ((478, 194, "#ffb468", 190), (416, 346, "#ff7a58", 230), (284, 262, "#a8ff50", 90), (300, 430, "#b060ff", 170), (440, 432, "#7fd8ff", 90)):
        lamp(*floor.place(x, y, 1.6), color, power, 0.6)
    # The jump from the ledge, and the water that falls behind the Behemoth.
    return {"marks": [("dash", [(404, 142), (404, 316)], 4.6, "#8fe8ac", 11, 7), ("arrow", (404, 330), 11, "#8fe8ac"), ("line", [(449, 374), (452, 424)], 5, "#a8ecff")]}


MAPS = {"whole": whole, "outside": outside, "grotto": grotto, "hold": hold, "elders": elders, "burrow": burrow, "depths": depths}


def draw(name, wide, tall, samples, folder):
    """A map as the light of the render."""
    area = CELLS[name][0]
    kit.new_scene()
    floor = Floor(area, TURNS.get(name, EVEN), seed=list(CELLS).index(name), lean=-LEAN if name == "whole" else LEAN)
    look = MAPS[name](floor) or {}
    floor.build()
    return kit.render(Path(folder) / f"{name}.exr", wide, tall, samples), look


def painted(light, look, wide, tall, area):
    """The map as a picture, with the signs that are drawn over it."""
    look = {"left": None, "stroke": 0.3, "glow": 0.5} | look
    marks = look.pop("marks", ())
    picture = finish.fit(finish.paint(light, **look), wide, tall)
    fine = 4
    sheet = Image.new("RGBA", (wide * fine, tall * fine))
    pen, size = ImageDraw.Draw(sheet), wide * fine / area[2]
    at = lambda x, y: ((x - area[0]) * size, (y - area[1]) * size)
    # Each sign first a little wider and dark, to stand out on any ground.
    for more, dark in ((3, True), (0, False)):
        for kind, place, wide_, color, *rest in marks:
            color = "#0a140ec0" if dark else color
            if kind == "arrow":
                x, y = place
                pen.polygon([at(x - wide_ - more, y - wide_ * 1.5 - more), at(x + wide_ + more, y - wide_ * 1.5 - more), at(x, y + more * 1.6)], fill=color)
                continue
            (x1, y1), (x2, y2) = place
            long = math.hypot(x2 - x1, y2 - y1)
            dash, gap = rest or (long, 0)
            for k in range(math.ceil(long / (dash + gap))):
                a, b = (k * (dash + gap) - more / 2) / long, min(1, (k * (dash + gap) + dash + more / 2) / long)
                pen.line([at(x1 + (x2 - x1) * a, y1 + (y2 - y1) * a), at(x1 + (x2 - x1) * b, y1 + (y2 - y1) * b)], fill=color, width=int((wide_ + more) * size))
    picture.paste(sheet.resize((wide, tall), Image.LANCZOS), (0, 0), sheet.resize((wide, tall), Image.LANCZOS))
    return picture


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sheet", type=Path, help="also write the texture as a picture")
    parser.add_argument("--draft", nargs="+", metavar=("FOLDER", "MAP"), help="only write some maps, quickly, as pictures of a folder")
    options = parser.parse_args()
    if options.draft:
        folder, *names = options.draft
        for name in names or CELLS:
            area, (_, _, wide, tall) = CELLS[name]
            light, look = draw(name, wide * SHARP, tall * SHARP, 24, folder)
            painted(light, look, wide * SHARP, tall * SHARP, area).save(Path(folder) / f"{name}.png")
        return
    sheet = Image.new("RGB", (SHEET * SHARP, SHEET * SHARP), "#111111")
    with tempfile.TemporaryDirectory() as folder:
        for name, (area, (x, y, wide, tall)) in CELLS.items():
            wide, tall = wide * SHARP, tall * SHARP
            light, look = draw(name, int(wide * 1.3), int(tall * 1.3), 72, folder)
            sheet.paste(painted(light, look, wide, tall, area), (x * SHARP, y * SHARP))
    if options.sheet:
        sheet.save(options.sheet)
    blp.write(ROOT / "Viperium" / "MapBlackmaw.blp", sheet)


if __name__ == "__main__":
    main()
