#!/usr/bin/env python3
"""Draw the painted maps of a dungeon, in Viperium/MapBlackmaw.tga.

For a dungeon with heights, water and bridges the plain roads of DungeonPlans do
not say enough. Every map is drawn here from outlines of ours, in the pixels of
the floors that ViperiumDB/GuideBlackmawHold.lua uses; CELLS gives its place in the
texture, the same as `picture` there. Needs the preinstalled Playwright Chromium
through Node. Usage:

    python3 scripts/generate_dungeon_maps.py [--sheet preview.png]
"""

from __future__ import annotations

import argparse
import json
import math
import os
import random
import struct
import subprocess
import tempfile
from pathlib import Path

from generate_interface_icons import ROOT, SCREENSHOT
from PIL import Image

SHEET = 1024
# Map: the part of the floor (left, top, width, height), then the cell in the
# texture (left, top, width, height).
CELLS = {
    "outside": ((132, 60, 740, 560), (0, 0, 472, 357)),
    "grotto": ((150, 84, 740, 508), (474, 0, 480, 330)),
    "hold": ((-26, 66, 650, 640), (0, 359, 341, 336)),
    "elders": ((-40, 316, 640, 570), (343, 359, 339, 302)),
    "burrow": ((50, 286, 490, 470), (684, 359, 338, 324)),
    "depths": ((205, 95, 480, 450), (0, 713, 328, 307)),
    "whole": ((0, 0, 530, 480), (412, 713, 335, 303)),
}

# The north is at the top, as on the minimap. These floors are outlined as the drawn maps
# have them, with the north on another side, and turned here; the guide uses the pixels
# after the turn.
TURNS = {name: "matrix(0 1 -1 0 668 0)" for name in ("hold", "elders", "burrow")}
TURNS["depths"] = "rotate(193 501 334)"

# Rough edges, the thickness of a cliff, the shade at the foot of a wall.
FILTERS = """
<filter id="rock" x="0" y="0" width="100%" height="100%">
 <feTurbulence type="fractalNoise" baseFrequency=".022" numOctaves="5" seed="4" result="n"/>
 <feDiffuseLighting in="n" surfaceScale="9" diffuseConstant="1" lighting-color="#fff" result="l">
  <feDistantLight azimuth="235" elevation="52"/></feDiffuseLighting>
 <feBlend in="SourceGraphic" in2="l" mode="multiply"/>
</filter>
<filter id="ground" x="-20%" y="-20%" width="140%" height="140%">
 <feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="3" seed="8" result="n"/>
 <feDisplacementMap in="SourceGraphic" in2="n" scale="9" xChannelSelector="R" yChannelSelector="G" result="s"/>
 <feTurbulence type="fractalNoise" baseFrequency=".09" numOctaves="4" seed="2" result="t"/>
 <feColorMatrix in="t" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  .9 0 0 0 -.33" result="spots"/>
 <feComposite in="spots" in2="s" operator="in" result="grain"/>
 <feColorMatrix in="s" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -1 1" result="out"/>
 <feGaussianBlur in="out" stdDeviation="5" result="soft"/>
 <feComposite in="soft" in2="s" operator="in" result="inner"/>
 <feMorphology in="s" operator="dilate" radius="1.6" result="wide"/>
 <feFlood flood-color="#d8c08d"/><feComposite in2="wide" operator="in" result="rim"/>
 <feMorphology in="s" operator="dilate" radius="5" result="wider"/>
 <feFlood flood-color="#0b0806"/><feComposite in2="wider" operator="in" result="wall"/>
 <feMerge><feMergeNode in="wall"/><feMergeNode in="rim"/><feMergeNode in="s"/>
  <feMergeNode in="grain"/><feMergeNode in="inner"/></feMerge>
</filter>
<filter id="plateau" x="-20%" y="-20%" width="140%" height="150%">
 <feTurbulence type="fractalNoise" baseFrequency=".03" numOctaves="3" seed="8" result="n"/>
 <feDisplacementMap in="SourceGraphic" in2="n" scale="11" xChannelSelector="R" yChannelSelector="G" result="s"/>
 <feTurbulence type="fractalNoise" baseFrequency=".07" numOctaves="4" seed="3" result="t"/>
 <feColorMatrix in="t" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  .9 0 0 0 -.33" result="spots"/>
 <feComposite in="spots" in2="s" operator="in" result="grain"/>
 <feOffset in="s" dy="5" result="a"/><feOffset in="s" dy="10" result="b"/><feOffset in="s" dy="15" result="c"/>
 <feMerge result="stack"><feMergeNode in="a"/><feMergeNode in="b"/><feMergeNode in="c"/></feMerge>
 <feTurbulence type="fractalNoise" baseFrequency=".16 .02" numOctaves="2" seed="6" result="streaks"/>
 <feColorMatrix in="streaks" values=".5 0 0 0 .02  .42 0 0 0 0  .34 0 0 0 -.01  0 0 0 0 1" result="stone"/>
 <feComposite in="stone" in2="stack" operator="in" result="cliff"/>
 <feOffset in="s" dx="4" dy="21" result="d"/><feGaussianBlur in="d" stdDeviation="5" result="e"/>
 <feColorMatrix in="e" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 .75 0" result="shadow"/>
 <feMorphology in="s" operator="dilate" radius="1.5" result="wide"/>
 <feFlood flood-color="#e0cb95"/><feComposite in2="wide" operator="in" result="rim"/>
 <feMerge><feMergeNode in="shadow"/><feMergeNode in="cliff"/><feMergeNode in="rim"/>
  <feMergeNode in="s"/><feMergeNode in="grain"/></feMerge>
</filter>
<filter id="lake" x="-20%" y="-20%" width="140%" height="140%">
 <feTurbulence type="fractalNoise" baseFrequency=".03" numOctaves="3" seed="5" result="n"/>
 <feDisplacementMap in="SourceGraphic" in2="n" scale="8" xChannelSelector="R" yChannelSelector="G" result="s"/>
 <feTurbulence type="fractalNoise" baseFrequency=".02 .13" numOctaves="2" seed="9" result="w"/>
 <feColorMatrix in="w" values="0 0 0 0 .75  0 0 0 0 .92  0 0 0 0 1  1.6 0 0 0 -.78" result="waves"/>
 <feComposite in="waves" in2="s" operator="in" result="foam"/>
 <feMorphology in="s" operator="dilate" radius="2.4" result="wide"/>
 <feFlood flood-color="#0d1a1f"/><feComposite in2="wide" operator="in" result="shore"/>
 <feMerge><feMergeNode in="shore"/><feMergeNode in="s"/><feMergeNode in="foam"/></feMerge>
</filter>
<filter id="soft" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="7"/></filter>
<filter id="hand" x="-10%" y="-10%" width="120%" height="120%">
 <feTurbulence type="fractalNoise" baseFrequency=".05" numOctaves="2" seed="7" result="n"/>
 <feDisplacementMap in="SourceGraphic" in2="n" scale="4" xChannelSelector="R" yChannelSelector="G"/>
</filter>
"""

SAND, DIM, WATER, GREEN, RED, PURPLE = "#8f7c58", "#4b4133", "#2f7d9c", "#5e9a35", "#7d3b34", "#6d4a8c"


def pairs(text):
    return [tuple(float(v) for v in point.split(",")) for point in text.split()]


def curve(text, close=False):
    """A smooth line through the points."""
    points = pairs(text)
    count = len(points)

    def at(index):
        return points[index % count] if close else points[max(0, min(count - 1, index))]

    out = [f"M{points[0][0]} {points[0][1]}"]
    for index in range(count if close else count - 1):
        a, b, c, d = at(index - 1), at(index), at(index + 1), at(index + 2)
        out.append(
            f"C{b[0] + (c[0] - a[0]) / 6:.1f} {b[1] + (c[1] - a[1]) / 6:.1f} "
            f"{c[0] - (d[0] - b[0]) / 6:.1f} {c[1] - (d[1] - b[1]) / 6:.1f} {c[0]} {c[1]}"
        )
    return "".join(out) + ("Z" if close else "")


def blob(text, color, extra=""):
    return f'<path d="{curve(text, True)}" fill="{color}" {extra}/>'


def road(width, text, color=SAND, extra=""):
    return (f'<path d="{curve(text)}" fill="none" stroke="{color}" stroke-width="{width}" '
            f'stroke-linecap="round" stroke-linejoin="round" {extra}/>')


def group(name, *parts):
    return f'<g filter="url(#{name})">{"".join(parts)}</g>'


def glow(x, y, radius, color, strength=0.8):
    return f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{color}" opacity="{strength}" filter="url(#soft)"/>'


def planks(x1, y1, x2, y2, width, step=7):
    """A bridge of planks between two ropes, with its shade below."""
    length = math.hypot(x2 - x1, y2 - y1)
    angle = math.degrees(math.atan2(y2 - y1, x2 - x1))
    half = width / 2
    out = [f'<g transform="translate({x1} {y1}) rotate({angle:.1f})">',
           f'<rect x="4" y="{-half + 11}" width="{length - 8:.0f}" height="{width}" fill="#000" opacity=".55" filter="url(#soft)"/>',
           f'<rect y="{-half}" width="{length:.0f}" height="{width}" fill="#2b1a0d"/>']
    for index in range(int(length / step)):
        shade = ("#c99a58", "#b78748", "#d6a964")[index % 3]
        out.append(f'<rect x="{index * step + .8:.1f}" y="{-half - 1.5 + index % 2}" width="{step - 1.8}" '
                   f'height="{width + 2}" fill="{shade}"/>')
    for side in (-half - 1, half + 1):
        out.append(f'<rect y="{side - 1.4}" width="{length:.0f}" height="2.8" fill="#f0d59a"/>')
    return "".join(out) + "</g>"


def log(x1, y1, x2, y2, width, broken=False):
    length = math.hypot(x2 - x1, y2 - y1)
    angle = math.degrees(math.atan2(y2 - y1, x2 - x1))
    half = width / 2
    end = (f"L{length} {-half}L{length - 9} {-half / 3}L{length + 3} 0L{length - 7} {half / 2}L{length - 2} {half}"
           if broken else f"L{length} {-half}L{length} {half}")
    out = [f'<g transform="translate({x1} {y1}) rotate({angle:.1f})">',
           f'<path d="M0 {-half}{end}L0 {half}Z" fill="#9a6434" stroke="#2a170b" stroke-width="3"/>']
    for part in (-0.25, 0.2):
        out.append(f'<path d="M5 {part * width}H{length - 10}" stroke="#d29a5c" stroke-width="2.2"/>')
    out.append(f'<ellipse rx="{half * .5}" ry="{half}" fill="#d9ab6d" stroke="#2a170b" stroke-width="2.5"/>')
    return "".join(out) + "</g>"


def tree(x, y, size, color):
    out = [f'<ellipse cx="{x + size * .15}" cy="{y + size * .1}" rx="{size * .5}" ry="{size * .2}" fill="#000" opacity=".4"/>']
    for part, wide in ((0, 0.46), (0.36, 0.36), (0.7, 0.24)):
        foot = y - size * part
        out.append(f'<path d="M{x - size * wide:.1f} {foot:.1f}L{x} {foot - size * .75:.1f}L{x + size * wide:.1f} {foot:.1f}Z" '
                   f'fill="{color}" stroke="#1a1408" stroke-width="1.4"/>')
    return "".join(out)


def mountain(x, y, size):
    a, b = size * 0.62, size
    return (f'<path d="M{x - a} {y}L{x - a * .35} {y - b * .62}L{x} {y - b}L{x + a * .4} {y - b * .55}L{x + a} {y}Z" fill="#4a4136"/>'
            f'<path d="M{x} {y - b}L{x + a * .4} {y - b * .55}L{x + a} {y}L{x + a * .1} {y}L{x - a * .12} {y - b * .5}Z" fill="#2a241e"/>'
            f'<path d="M{x - a} {y}L{x - a * .35} {y - b * .62}L{x} {y - b}L{x + a * .4} {y - b * .55}L{x + a} {y}" '
            f'fill="none" stroke="#91805f" stroke-width="2" stroke-linejoin="round"/>')


def hut(x, y, size):
    return (f'<path d="M{x - size} {y}L{x} {y - size * 1.3}L{x + size} {y}Z" fill="#8a5a30" stroke="#20130a" stroke-width="2"/>'
            f'<path d="M{x - size * .3} {y}L{x} {y - size * .6}L{x + size * .3} {y}Z" fill="#180e07"/>')


def mouth(x, y, size):
    """The dark opening of a cave."""
    return (f'<ellipse cx="{x}" cy="{y}" rx="{size * 1.35}" ry="{size * 1.1}" fill="#5d5344" stroke="#a89672" stroke-width="2"/>'
            f'<ellipse cx="{x}" cy="{y + size * .1}" rx="{size}" ry="{size * .8}" fill="#070504"/>')


def steps(x1, y1, x2, y2, width, count):
    """Marks across a slope, darker as it goes down to the second end."""
    length = math.hypot(x2 - x1, y2 - y1)
    nx, ny = (y2 - y1) / length * width / 2, -(x2 - x1) / length * width / 2
    out = []
    for index in range(count):
        part = index / max(1, count - 1)
        x, y = x1 + (x2 - x1) * part, y1 + (y2 - y1) * part
        out.append(f'<path d="M{x - nx:.1f} {y - ny:.1f}L{x + nx:.1f} {y + ny:.1f}" stroke="#241a10" '
                   f'stroke-width="3" opacity="{.45 + .4 * part:.2f}"/>')
    return "".join(out)


def ledge(text):
    """The edge of a drop: teeth on the low side, on the right hand of the line."""
    points = pairs(text)
    out = [f'<path d="{curve(text)}" fill="none" stroke="#1a120b" stroke-width="5"/>']
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        length = math.hypot(x2 - x1, y2 - y1)
        for index in range(int(length / 8) + 1):
            part = index * 8 / length
            x, y = x1 + (x2 - x1) * part, y1 + (y2 - y1) * part
            nx, ny = -(y2 - y1) / length * 11, (x2 - x1) / length * 11
            out.append(f'<path d="M{x:.1f} {y:.1f}l{nx:.1f} {ny:.1f}" stroke="#1a120b" stroke-width="2.6"/>')
    return "".join(out)


def rock(color="#4a4034"):
    return f'<rect x="-150" y="-150" width="1300" height="1300" fill="{color}" filter="url(#rock)"/>'


def outside():
    pick = random.Random(7)
    out = [rock("#6a5d4a")]
    for x, y, size in ((160, 150, 90), (225, 130, 100), (350, 150, 100), (430, 160, 110), (520, 165, 100), (610, 160, 110),
                       (700, 160, 105), (790, 170, 110), (860, 230, 110), (870, 330, 110), (865, 430, 100), (145, 260, 80),
                       (140, 350, 80), (150, 560, 90), (215, 590, 100), (290, 600, 90), (870, 560, 100)):
        out.append(mountain(x, y, size))
    # The thicket, the lowest ground.
    out.append(group("ground", blob("640,195 700,182 780,200 800,250 770,290 720,320 715,400 780,415 840,440 850,520 "
                                    "815,585 700,605 590,600 555,560 580,510 610,480 612,400 610,330 625,280", "#8a4a1f")))
    # The grove with its road, one step higher; the terrace of the hold as well.
    out.append(group("plateau",
                     blob("150,400 165,330 160,250 200,190 300,170 400,185 470,195 505,215 520,260 500,300 560,325 604,335 "
                          "606,380 604,455 590,470 572,440 548,420 532,440 528,500 505,548 470,560 430,545 "
                          "300,520 230,505 170,490", "#7a6a2c"),
                     blob("690,342 725,318 770,300 830,305 850,350 825,388 760,396 705,392", "#7a6a2c")))
    # The way down into the thicket, on the west side.
    out.append(group("hand", road(30, "556,392 552,430 566,478 596,502 632,490", "#a07a42"), steps(556, 410, 572, 482, 26, 7)))
    # The lake.
    out.append(group("lake", blob("232,140 290,140 335,168 352,195 384,218 378,260 388,292 362,318 300,316 250,326 "
                                  "222,300 226,275 206,255 216,225", WATER)))
    out.append('<path d="M222 84L262 84L272 152L232 152Z" fill="#b9e2ee" opacity=".85"/>'
               '<path d="M232 84V150M243 84V152M254 84V150" stroke="#fff" stroke-width="3" opacity=".9"/>')
    # The peak, the highest ground.
    out.append(group("plateau", blob("276,492 284,432 330,400 400,382 456,390 470,430 466,492 440,512 380,500 330,508", "#98863c")))
    out.append(group("hand",
                     road(20, "207,448 253,386 310,352 384,337 457,344 505,356 566,364", "#c0a468"),
                     road(18, "430,338 446,270 484,226", "#c0a468"),
                     road(18, "494,360 501,433 487,515 466,533 446,518 436,488", "#c0a468"),
                     road(18, "736,364 772,342", "#c0a468")))
    # The hill over the grotto.
    for x, y, size in ((560, 312, 96), (600, 300, 70), (530, 300, 60)):
        out.append(mountain(x, y, size))
    out.append(mouth(196, 456, 22) + mouth(488, 214, 17) + mouth(712, 208, 17) + mouth(790, 330, 22))
    out.append(hut(318, 332, 9) + hut(350, 336, 9) + hut(232, 352, 9) + hut(640, 575, 9) + hut(710, 585, 10) + hut(760, 560, 9))
    for x, y in ((185, 300), (205, 345), (180, 375), (410, 235), (398, 285), (420, 300), (470, 300), (300, 460), (345, 440),
                 (385, 420), (420, 425), (320, 490), (365, 480), (545, 345), (250, 440), (270, 470)):
        out.append(tree(x, y, pick.randint(20, 26), pick.choice(("#6c7a2d", "#80702a", "#5a6a2c"))))
    for x, y in ((650, 240), (672, 215), (752, 230), (770, 262), (740, 280), (690, 455), (735, 470), (790, 470), (815, 510),
                 (770, 525), (600, 545), (630, 560), (675, 580), (690, 520), (740, 590), (800, 570), (585, 580), (640, 330)):
        out.append(tree(x, y, pick.randint(22, 30), pick.choice(("#b4551d", "#c46a22", "#94441a"))))
    out.append(planks(570, 366, 738, 366, 17))
    return out


def grotto():
    return [
        rock(),
        group("ground",
              blob("222,262 252,246 300,262 330,256 372,268 400,282 436,214 480,190 520,140 560,116 612,108 660,118 "
                   "680,112 740,106 790,124 800,170 786,214 800,270 806,330 836,400 842,440 818,466 786,452 776,420 744,330 "
                   "728,300 690,306 668,320 706,370 716,440 690,500 640,540 584,546 560,526 580,500 630,494 658,452 656,404 "
                   "624,372 590,356 500,360 420,362 392,356 372,382 316,392 262,378 240,340 226,300", SAND)),
        group("lake", blob("256,328 300,318 352,334 362,346 340,368 300,374 268,352", WATER)),
        # Pillars of rock the way goes round.
        *[blob(shape, "#1b150f", 'stroke="#d8c08d" stroke-width="2" filter="url(#hand)"')
          for shape in ("430,322 470,270 540,228 582,238 570,272 510,312 450,330", "634,240 690,226 732,238 734,260 700,278 652,266")],
        ledge("420,304 414,340 418,370"),
    ]


def hold():
    corridor = "176,560 164,500 152,466 118,418 118,396 143,382 184,392 240,438 279,448 335,442 365,412 374,375 369,344"
    hall = "496,120 560,104 632,116 682,160 690,215 660,266 600,290 545,282 505,246 484,196"
    boards = "".join(f'<path d="M470 {y}L700 {y - 34}" stroke="#3a2010" stroke-width="3"/>' for y in range(120, 340, 17))
    return [
        rock(),
        group("ground",
              road(18, "369,344 340,350 304,342 284,334", DIM),
              road(24, "369,344 350,316 348,280 354,230 345,208 316,198"),
              road(26, corridor),
              road(26, "369,344 394,336 471,292 514,250 530,220"),
              blob("88,392 104,380 122,392 124,416 106,426 90,416", SAND),
              blob("268,566 330,530 364,524 362,570 336,620 330,680 300,680 300,612 240,596 196,606 164,582 170,546 196,540 "
                   "220,566", SAND)),
        f'<g filter="url(#ground)"><clipPath id="hut"><path d="{curve(hall, True)}"/></clipPath>'
        f'<path d="{curve(hall, True)}" fill="#94572b"/><g clip-path="url(#hut)">{boards}</g></g>',
        '<circle cx="104" cy="403" r="6" fill="#1b150f"/>',
        ledge("362,528 330,534 270,564"),
        log(254, 447, 318, 447, 24),
        log(284, 334, 230, 354, 17, True),
        steps(352, 226, 318, 198, 22, 5),
    ]


def elders():
    return [
        rock(),
        group("ground",
              road(18, "728,200 760,180 800,166 826,168 836,206 853,220", DIM),
              road(18, "596,195 598,214 582,238", DIM),
              road(18, "526,588 572,512 625,462 674,440", DIM),
              road(24, "746,260 730,225 728,196 690,150 674,116 650,102 626,114 608,150 596,200 545,204 490,212"),
              blob("402,214 440,192 500,196 510,240 496,290 440,308 408,284", SAND),
              blob("344,392 372,372 394,392 402,450 372,440 350,424", SAND),
              road(24, "424,286 402,350 394,400 412,450 432,490 432,545 450,574 485,590 566,600"),
              blob("440,470 480,452 520,476 524,520 496,560 440,560 424,510", SAND)),
        glow(454, 246, 46, "#8fe03c", 0.75),
        group("lake", blob("412,224 442,204 490,208 498,240 486,280 442,294 416,274", GREEN)),
        group("lake", blob("648,142 670,134 682,152 672,190 646,206 638,172", WATER)),
        group("lake", blob("462,492 484,484 496,506 484,536 462,530", WATER)),
        steps(736, 238, 746, 258, 20, 3),
        steps(526, 592, 566, 600, 20, 5),
    ]


def burrow():
    return [
        rock(),
        group("ground",
              road(22, "530,340 480,310 422,275 397,230 387,190 408,146", DIM),
              blob("462,352 500,356 530,385 566,398 566,430 545,450 506,436 492,396", "#653029"),
              blob("540,462 572,462 590,500 594,570 560,600 524,570 520,510", DIM),
              road(26, "340,508 390,508 440,480 480,467 525,465 566,445 582,405 568,370 530,340 506,314"),
              blob("486,302 490,240 516,200 560,180 610,186 660,178 698,204 696,240 660,258 610,266 566,286 534,322 508,330", RED)),
        glow(570, 232, 40, "#ff5a48", 0.35),
        group("lake", blob("536,500 574,498 584,548 562,588 536,566", WATER)),
        ledge("500,358 530,388 562,402"),
        f'<circle cx="656" cy="218" r="30" fill="#0a0504" stroke="#ffe9a8" stroke-width="4" filter="url(#hand)"/>',
        glow(656, 218, 16, "#7fd6ff", 0.55),
    ]


def depths():
    circle = "".join(f'<path d="M652 400L{652 + 78 * math.cos(a):.0f} {400 + 78 * math.sin(a):.0f}" stroke="#d9b4ff" '
                     f'stroke-width="2" opacity=".6"/>' for a in (k * math.pi / 4 for k in range(8)))
    return [
        rock(),
        group("ground",
              blob("336,196 372,172 430,178 500,206 546,250 552,296 600,306 680,300 740,336 756,390 790,440 780,480 "
                   "730,484 690,498 620,488 570,440 552,384 520,360 440,346 372,310 338,256", SAND)),
        group("lake", blob("350,206 380,186 440,192 498,220 534,262 532,330 470,334 400,310 356,266", WATER)),
        glow(428, 268, 26, "#e4fbff", 0.6),
        glow(652, 400, 74, "#a35ee0", 0.6),
        f'<g filter="url(#hand)"><circle cx="652" cy="400" r="78" fill="{PURPLE}" opacity=".55" stroke="#d9b4ff" stroke-width="4"/>'
        f'<circle cx="652" cy="400" r="50" fill="none" stroke="#d9b4ff" stroke-width="2.5"/>{circle}</g>',
        mouth(752, 458, 24),
    ]


def whole():
    """The dungeon cut open and seen from the side: what lies over what."""
    sky = '<rect width="530" height="480" fill="url(#sky)"/>'
    surface = ("M-10 125L40 122C70 118 84 100 100 66C110 44 150 42 162 64C176 98 190 118 214 120L276 121L284 128"
               "C290 160 296 186 312 188L352 188C366 186 370 150 376 122L392 116C400 80 430 40 470 30L540 10V490H-10Z")
    corridor = 20
    return [
        '<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#20404a"/>'
        '<stop offset=".35" stop-color="#5a6a58"/></linearGradient>', sky,
        f'<clipPath id="land"><path d="{surface}"/></clipPath><g clip-path="url(#land)">{rock()}</g>',
        f'<path d="{surface}" fill="none" stroke="#8f8038" stroke-width="7"/>',
        '<path d="M312 187L352 187" stroke="#b4551d" stroke-width="8"/>',
        group("hand", road(5, "88,104 150,92 104,80 146,66 122,54", "#c0a468")),
        group("ground",
              road(16, "218,132 236,150 214,178"),
              blob("130,178 170,164 226,166 262,184 250,212 200,222 146,214", SAND),
              road(16, "250,196 290,196 318,184"),
              # The hold, one floor under the other.
              blob("386,108 412,100 432,116 428,140 392,140", SAND),
              road(corridor, "424,128 450,150 440,182 462,196"),
              blob("440,184 470,166 506,172 514,202 490,222 452,216", "#94572b"),
              road(corridor, "446,192 420,214 372,236 320,262"),
              blob("236,264 262,238 306,240 326,264 306,290 256,292", SAND),
              road(corridor, "270,284 262,316 310,344 366,350"),
              blob("352,350 372,322 420,316 466,328 480,354 450,378 380,380", RED),
              blob("236,430 270,402 330,398 380,414 452,408 486,430 474,456 400,462 290,464 246,454", SAND)),
        group("lake", blob("278,276 262,254 290,248 308,262 300,280", GREEN)),
        group("lake", blob("404,430 440,418 476,430 466,450 410,452", WATER)),
        glow(296, 432, 24, "#a35ee0", 0.8),
        # The hole behind the Behemoth.
        '<path d="M448 372L452 424" stroke="#bfeaff" stroke-width="12" opacity=".7" filter="url(#hand)"/>',
        # The jump from the ledge.
        '<path d="M404 138V326" stroke="#0b0806" stroke-width="16" opacity=".75"/>'
        '<path d="M404 142V318" stroke="#8fe0a8" stroke-width="5" stroke-dasharray="11 8"/>'
        '<path d="M392 308L404 328L416 308Z" fill="#8fe0a8"/>',
        planks(282, 120, 378, 118, 9, 6),
        mouth(44, 112, 15), mouth(388, 112, 12), mouth(212, 126, 9),
        tree(190, 114, 18, "#80702a"), tree(250, 120, 20, "#6c7a2d"),
        tree(306, 184, 20, "#b4551d"), tree(362, 184, 18, "#c46a22"),
    ]


MAPS = {"outside": outside, "grotto": grotto, "hold": hold, "elders": elders, "burrow": burrow, "depths": depths, "whole": whole}


def write_tga(target, image):
    """An uncompressed 24-bit TGA, rows from the top."""
    red, green, blue = image.split()
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, image.width, image.height, 24, 0x20)
    target.write_bytes(header + Image.merge("RGB", (blue, green, red)).tobytes())


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sheet", type=Path, help="also write the texture as a picture")
    options = parser.parse_args()
    parts = []
    for name, (area, (x, y, width, height)) in CELLS.items():
        ground, *drawn = MAPS[name]()
        if name in TURNS:
            drawn = [f'<g transform="{TURNS[name]}">{"".join(drawn)}</g>']
        parts.append(f'<svg style="position:absolute;left:{x}px;top:{y}px" width="{width}" height="{height}" '
                     f'viewBox="{" ".join(map(str, area))}" preserveAspectRatio="none">'
                     f'<defs>{FILTERS if name == "outside" else ""}</defs>{ground}{"".join(drawn)}</svg>')
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        (work / "maps.html").write_text(f'<body style="margin:0;background:#111">{"".join(parts)}', encoding="utf-8")
        script = work / "shot.js"
        script.write_text(SCREENSHOT.replace("deviceScaleFactor: 4", "deviceScaleFactor: 2"), encoding="utf-8")
        job = {"html": str(work / "maps.html"), "png": str(work / "maps.png"), "width": SHEET, "height": SHEET}
        subprocess.run(["node", str(script), json.dumps([job])], check=True, env=os.environ)
        sheet = Image.open(work / "maps.png").convert("RGB")
        if options.sheet:
            sheet.save(options.sheet)
        write_tga(ROOT / "Viperium" / "MapBlackmaw.tga", sheet.resize((SHEET, SHEET), Image.LANCZOS))


if __name__ == "__main__":
    main()
