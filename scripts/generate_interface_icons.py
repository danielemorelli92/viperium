#!/usr/bin/env python3
"""Draw the icons of the interface from the vector shapes in this file.

Writes the textures of the icons:

    SectionIcons.tga    512x256, cells of 64: gold and emerald, drawn as they are
    InterfaceIcons.tga  256x256, cells of 32: white, tinted by Theme.setIcon
    Database.tga        64x64, in ViperiumDB: its picture in the AddOn list

The cell of an icon is its place in PAINTED and TINTED, the same as in
Viperium/Theme.lua. Rendered with the preinstalled Playwright Chromium through
Node, as the offline preview. Usage:

    python3 scripts/generate_interface_icons.py [--sheet sheet.png]
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RUNTIME = ROOT / "Viperium"

# Every shape is (material, SVG element). Materials: g gold, e emerald,
# d dark hollow, l dark line, h light line. Coordinates are on a 64x64 cell.


def path(material, data, extra=""):
    return material, f'<path d="{data}" {extra}/>'


def poly(material, *points):
    return path(material, "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in points) + "Z")


def circle(material, x, y, r):
    return material, f'<circle cx="{x}" cy="{y}" r="{r}"/>'


def rect(material, x, y, w, h, r=0, extra=""):
    return material, f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" {extra}/>'


def gem(material, x, y, w, h):
    return poly(material, (x, y - h), (x + w, y), (x, y + h), (x - w, y))


def star(material, x, y, r, inner=0.36):
    points = []
    for step in range(8):
        size = r if step % 2 == 0 else r * inner
        angle = step * math.pi / 4 - math.pi / 2
        points.append((x + size * math.cos(angle), y + size * math.sin(angle)))
    return poly(material, *points)


def ring(material, x, y, outer, inner):
    data = ""
    for r in (outer, inner):
        data += f"M{x - r} {y}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0Z"
    return path(material, data, 'fill-rule="evenodd"')


def gear(material, teeth, outer, root):
    points = []
    step = 2 * math.pi / teeth
    for tooth in range(teeth):
        center = tooth * step - math.pi / 2
        for offset, r in ((-0.31, root), (-0.19, outer), (0.19, outer), (0.31, root)):
            angle = center + offset * step
            points.append((32 + r * math.cos(angle), 32 + r * math.sin(angle)))
    return poly(material, *points)


def serpent():
    """A snake closed in a circle, thin at the tail and biting it at the top."""
    outer, inner = [], []
    start, end, steps = math.radians(-34), math.radians(258), 60
    for index in range(steps + 1):
        share = index / steps
        angle = start + (end - start) * share
        width = 0.8 + 4.4 * min(1, share * 2) ** 0.8 - 1.4 * max(0, share - 0.8) / 0.2
        outer.append((32 + (24 + width) * math.cos(angle), 33 + (24 + width) * math.sin(angle)))
        inner.append((32 + (24 - width) * math.cos(angle), 33 + (24 - width) * math.sin(angle)))
    return poly("e", *outer, *reversed(inner))


def mirrored(shape):
    material, element = shape
    return material, f'<g transform="translate(64 0) scale(-1 1)">{element}</g>'


def turned(angle, *shapes):
    return [(m, f'<g transform="rotate({angle} 32 32)">{e}</g>') for m, e in shapes]


def both(shape):
    return [shape, mirrored(shape)]


SWORD = (
    poly("g", (32, -7), (36.5, 1), (36.5, 43), (27.5, 43), (27.5, 1)),
    path("l", "M32 4V39"),
    path("g", "M19 41Q32 46 45 41L46 47Q32 51 18 47Z"),
    rect("e", 29, 49, 6, 11),
    circle("g", 32, 64, 4.5),
)
SHIELD = "M32 4Q43 11 56 11Q58 44 32 60Q6 44 8 11Q21 11 32 4Z"
SHIELD_FIELD = "M32 11.5Q41 16.5 50 17Q50 41 32 52.5Q14 41 14 17Q23 16.5 32 11.5Z"
CHEVRON = ((32, 17), (57, 37), (54, 47), (32, 30), (10, 47), (7, 37))

ART = {
    "overview": [
        rect("g", 43, 9, 8, 16),
        path("g", "M12 32L32 14L52 32V59H12Z"),
        path("g", "M32 3L62 32Q60 38 54 40L32 19L10 40Q4 38 2 32Z"),
        path("e", "M24 59V46Q24 37 32 30Q40 37 40 46V59Z"),
    ],
    "guild": [
        path("g", "M12 9H52V46L32 61L12 46Z"),
        path("e", "M17 13H47V43.5L32 55L17 43.5Z"),
        poly("g", (19, 18), (27.5, 18), (32, 35), (36.5, 18), (45, 18), (35.5, 47), (28.5, 47)),
        rect("g", 5, 4, 54, 7, 2),
        circle("g", 5.5, 7.5, 4.2),
        circle("g", 58.5, 7.5, 4.2),
    ],
    "members": [
        *both(path("g", "M19 30Q3 27 4 4Q10 17 22 18Z")),
        path("g", "M32 7Q48 9 48 30V45L39 58H25L16 45V30Q16 9 32 7Z"),
        path("d", "M20 29H44V38L36 41V58H28V41L20 38Z"),
        *both(path("e", "M22 31L30 34V37.5L22 36Z", 'stroke="none"')),
        path("l", "M32 10V26"),
    ],
    "announcements": [
        path("g", "M37 10Q37 29 28 38Q19 46 4 44Q9 57 25 57Q58 55 60 14Z"),
        path("e", "M31 34L45 47Q41 51 36 53.5L25 40Z"),
        ("g", '<ellipse cx="48.5" cy="12" rx="13" ry="6.5" transform="rotate(8 48.5 12)"/>'),
        ("d", '<ellipse cx="48.5" cy="12" rx="8" ry="2.8" transform="rotate(8 48.5 12)"/>'),
    ],
    "activities": [
        circle("g", 32, 32, 28),
        circle("d", 32, 32, 20.5),
        poly("e", (45, 19), (37, 37), (27, 27)),
        poly("g", (19, 45), (27, 27), (37, 37)),
        circle("d", 32, 32, 2.6),
    ],
    "crafting": [
        path("g", "M4 35H60Q58 46 43 47L41 51Q43 54 50 55V61H16V55Q23 54 25 51L24 47Q9 46 4 35Z"),
        ("e", '<g transform="rotate(-16 22 18)"><rect x="28" y="13.5" width="34" height="7.5" rx="2"/></g>'),
        ("g", '<g transform="rotate(-16 22 18)"><path d="M14 5H31V31H14L11 27V9Z"/></g>'),
    ],
    "upgrades": [
        poly("g", *[(x, y + 16) for x, y in CHEVRON]),
        poly("g", *CHEVRON),
        gem("e", 32, 10, 7.5, 9.5),
    ],
    "recipeExchange": [
        rect("g", 13, 9, 38, 46),
        path("l", "M20 22H44M20 30H44M20 38H31"),
        rect("g", 6, 4, 52, 11, 5),
        rect("g", 6, 49, 52, 11, 5),
        circle("e", 43, 42, 7.5),
    ],
    "calendar": [
        rect("g", 5, 11, 54, 49, 5),
        rect("d", 11, 26, 42, 28, 1.5),
        star("e", 32, 40, 14, 0.42),
        *both(rect("g", 15, 3, 9, 17, 3)),
    ],
    "groups": [
        *both(path("g", "M1 52Q1 33 13 33Q25 33 25 52Z")),
        *both(circle("g", 13, 23, 7.5)),
        path("e", "M13 60Q13 32 32 32Q51 32 51 60Z"),
        circle("g", 32, 17, 11),
    ],
    "competitions": [
        *both(path("g", "M20 9H5Q4 32 24 35V29Q12 26 12 15H20Z")),
        path("g", "M15 5H49V19Q49 36 37 41V47Q45 49 46 60H18Q19 49 27 47V41Q15 36 15 19Z"),
        gem("e", 32, 21, 8, 10.5),
    ],
    "tournaments": [*turned(-45, *SWORD), *turned(45, *SWORD)],
    "notifications": [
        circle("e", 32, 54, 7),
        circle("g", 32, 7, 5),
        path("g", "M32 8Q50 11 50 31Q50 42 59 50H5Q14 42 14 31Q14 11 32 8Z"),
        path("e", "M15 34Q32 38 49 34Q50 38 52 42Q32 46 12 42Q14 38 15 34Z"),
    ],
    "publicCopies": [
        rect("e", 20, 4, 38, 44, 3),
        rect("g", 6, 15, 38, 45, 3),
        path("l", "M13 27H37M13 36H37M13 45H28"),
    ],
    "diagnostics": [
        circle("g", 32, 32, 28),
        circle("d", 32, 32, 21.5),
        path("e", "M11 30H21L27 15L36 41L41 30H53V36H45L36 53L27 29L25 36H11Z"),
    ],
    "administration": [
        path("g", SHIELD),
        path("e", SHIELD_FIELD),
        poly("g", (18, 30), (23, 25), (30, 32), (42, 18), (47, 23), (30, 43)),
    ],
    "options": [gear("g", 8, 29, 22), circle("d", 32, 32, 12.5), gem("e", 32, 32, 7.5, 9.5)],
    "quest": [
        gem("g", 32, 32, 29, 30),
        gem("e", 32, 32, 21.5, 22.5),
        path("g", "M26.5 14H37.5L34.5 36H29.5Z"),
        gem("g", 32, 44.5, 5, 5.5),
    ],
    "dungeon": [
        path("g", "M5 60V30Q6 11 32 3Q58 11 59 30V60Z"),
        path("e", "M15 60V32Q16 20 32 13.5Q48 20 49 32V60Z"),
        path("l", "M24 18V60M32 15V60M40 18V60M16 34H48M16 47H48", 'stroke-width="3.4"'),
    ],
    "help": [
        circle("g", 32, 32, 28),
        circle("d", 32, 32, 21.5),
        path("e", "M26.5 15H37.5V26.5H49V37.5H37.5V49H26.5V37.5H15V26.5H26.5Z"),
    ],
    "treasury": [
        path("g", "M32 2Q56 25 56 39A24 22.5 0 0 1 8 39Q8 25 32 2Z"),
        path("e", "M32 11.5Q50 30 50 39A18 16.8 0 0 1 14 39Q14 30 32 11.5Z"),
        path("g", "M37 18Q25 28 28 36Q30 41 35 43Q38 46 34 54Q46 49 43 41Q41 37 36 35Q31 31 37 18Z"),
    ],
    "discoveries": [
        circle("g", 32, 34, 15.5),
        path("l", "M32 19V49M17 34H47M32 19Q21 34 32 49M32 19Q43 34 32 49"),
        serpent(),
        path("e", "M24 5L31 0Q42 1 50 10Q51 13 48 14Q39 17 31 19L25 13Z"),
        poly("g", (33, 5.5), (40, 7.5), (35, 9.5)),
    ],
    "classGuide": [
        path("e", "M1 17H63V58Q43 53 32 62Q21 53 1 58Z"),
        path("g", "M31.5 14Q21 4 5 9V50Q21 45 31.5 54Z"),
        path("g", "M32.5 14Q43 4 59 9V50Q43 45 32.5 54Z"),
        path("l", "M11 19Q19 17 26 22M11 28Q19 26 26 31M11 37Q19 35 26 40"),
        gem("e", 45.5, 28, 7.5, 11),
    ],
    "search": [
        path("g", "M36 43L43 36L60 53Q61 60 53 60Z"),
        circle("g", 25, 25, 22),
        circle("e", 25, 25, 14.5),
        path("h", "M16 24Q17 17 24 16"),
    ],
}

# Plain signs, read at 10 to 16 units and in colors that carry a meaning.
ARROW = ((18, 8), (44, 32), (18, 56), (18, 45), (30, 32), (18, 19))
SIGNS = {
    "close": [
        poly("g", (9, 15), (15, 9), (32, 25), (49, 9), (55, 15), (39, 32), (55, 49), (49, 55), (32, 39),
             (15, 55), (9, 49), (25, 32)),
    ],
    "right": [poly("g", *ARROW)],
    "left": [poly("g", *[(64 - x, y) for x, y in ARROW])],
    "down": [poly("g", *[(y, x) for x, y in ARROW])],
    "diamond": [gem("g", 32, 32, 30, 30)],
    "crest": [path("g", "M32 2Q44 7 56 7V32Q54 51 32 62Q10 51 8 32V7Q20 7 32 2Z")],
    "check": [poly("g", (7, 34), (15, 25), (26, 37), (50, 10), (58, 18), (26, 54))],
    "dot": [circle("g", 32, 32, 30)],
    "ring": [ring("g", 32, 32, 30, 25.5)],
    # As an arrow of improvement beside a number.
    "upgrades": [
        poly("g", (32, 7), (56, 29), (56, 39), (32, 19), (8, 39), (8, 29)),
        poly("g", (32, 28), (56, 50), (56, 60), (32, 40), (8, 60), (8, 50)),
    ],
    # A bare quest mark: the lozenge around it fills up at 14 units.
    "quest": [path("g", "M22 4H42L37 40H27Z"), gem("g", 32, 53, 9, 9)],
}

# The mark of ViperiumDB: the round frame of the emblem with a stack of data
# inside. Few large shapes, because the AddOn list shows it at 20 pixels.
DATABASE = [
    circle("d", 32, 32, 31),
    ring("g", 32, 32, 31, 28.5),
    path("g", "M13 40V45Q13 54 32 54Q51 54 51 45V40Q48 47.5 32 47.5Q16 47.5 13 40Z"),
    path("e", "M13 28V34Q13 43 32 43Q51 43 51 34V28Q48 35.5 32 35.5Q16 35.5 13 28Z"),
    path("g", "M13 18.5V22Q13 31 32 31Q51 31 51 22V18.5Q51 10 32 10Q13 10 13 18.5Z"),
    # The V of the emblem on the top disc.
    path("e", "M22 14.5H27.5L32 21.5L36.5 14.5H42L34 26.5H30Z"),
]

PAINTED = [
    "overview", "members", "announcements", "activities", "crafting", "upgrades", "recipeExchange", "calendar",
    "groups", "competitions", "tournaments", "notifications", "publicCopies", "diagnostics", "administration",
    "options", "close", "quest", "dungeon", "help", "guild", "discoveries", "treasury", "classGuide", "search",
]
TINTED = [
    "overview", "members", "announcements", "activities", "crafting", "upgrades", "recipeExchange", "calendar",
    "groups", "competitions", "tournaments", "notifications", "publicCopies", "diagnostics", "administration",
    "options", "close", "quest", "dungeon", "help", "left", "right", "treasury", "down",
    "diamond", "crest", "check", "search", "dot", "ring", "guild", "discoveries",
    "classGuide",
]

DEFINITIONS = """
<linearGradient id="gold" gradientUnits="userSpaceOnUse" x1="14" y1="2" x2="42" y2="62">
<stop offset="0" stop-color="#FFEDB8"/><stop offset=".38" stop-color="#E2BC6B"/>
<stop offset=".72" stop-color="#B98A42"/><stop offset="1" stop-color="#8A612B"/></linearGradient>
<linearGradient id="emerald" gradientUnits="userSpaceOnUse" x1="18" y1="4" x2="40" y2="62">
<stop offset="0" stop-color="#7BEBB0"/><stop offset=".45" stop-color="#2FA46B"/>
<stop offset="1" stop-color="#125C3C"/></linearGradient>
<filter id="bevel" filterUnits="userSpaceOnUse" x="-8" y="-8" width="80" height="80" color-interpolation-filters="sRGB">
<feOffset in="SourceAlpha" dx="1.1" dy="1.6" result="down"/>
<feComposite in="SourceAlpha" in2="down" operator="out" result="lit"/>
<feFlood flood-color="#FFFBE6" flood-opacity=".75"/><feComposite in2="lit" operator="in" result="light"/>
<feOffset in="SourceAlpha" dx="-1.1" dy="-1.6" result="up"/>
<feComposite in="SourceAlpha" in2="up" operator="out" result="unlit"/>
<feFlood flood-color="#1D1206" flood-opacity=".45"/><feComposite in2="unlit" operator="in" result="shade"/>
<feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="shade"/><feMergeNode in="light"/></feMerge></filter>
"""
STYLES = {
    # Material: painted fill, tinted fill. The tinted set is read as light:
    # white is opaque and black is cut out.
    "g": ("url(#gold)", "#fff"),
    "e": ("url(#emerald)", "#a2a2a2"),
    "d": ("#0C1A13", "#000"),
}


def drawing(shapes, painted):
    parts = []
    edge = "#07100C" if painted else "#000"
    for material, element in shapes:
        if material in "lh":
            color = edge if material == "l" else ("#E9FFF2" if painted else "#fff")
            parts.append(
                f'<g fill="none" stroke="{color}" stroke-width="{2.6 if painted else 4}" '
                f'stroke-linecap="round" opacity="{0.8 if painted else 1}">{element}</g>'
            )
            continue
        fill = STYLES[material][0 if painted else 1]
        parts.append(f'<g fill="{edge}" stroke="{edge}" stroke-width="{4.4 if painted else 5}" '
                     f'stroke-linejoin="round">{element}</g>')
        bevel = ' filter="url(#bevel)"' if painted and material != "d" else ""
        parts.append(f'<g fill="{fill}"{bevel}>{element}</g>')
    return "".join(parts)


def page(names, painted, cell, rows):
    inset = 3.2 if painted else 1.5
    scale = (64 - 2 * inset) / 64
    body = []
    for index, name in enumerate(names):
        shapes = SIGNS.get(name) if (not painted or name not in ART) else ART[name]
        shapes = shapes or ART[name]
        x, y = index % 8 * 64, index // 8 * 64
        body.append(f'<svg x="{x}" y="{y}" width="64" height="64" viewBox="0 0 64 64">'
                    f'<g transform="translate({inset} {inset}) scale({scale})">{drawing(shapes, painted)}</g></svg>')
    back = "transparent" if painted else "#000"
    return (f'<body style="margin:0;background:{back}"><svg xmlns="http://www.w3.org/2000/svg" '
            f'width="{8 * cell}" height="{rows * cell}" viewBox="0 0 512 {rows * 64}" style="display:block">'
            f"<defs>{DEFINITIONS}</defs>{''.join(body)}</svg></body>")


def emblem(shapes):
    return (f'<body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" width="64" '
            f'height="64" viewBox="-1 -1 66 66" style="display:block"><defs>{DEFINITIONS}</defs>'
            f"{drawing(shapes, True)}</svg></body>")


SCREENSHOT = """
const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch();
  for (const job of JSON.parse(process.argv[2])) {
    const page = await browser.newPage({ viewport: { width: job.width, height: job.height }, deviceScaleFactor: 4 });
    await page.setContent(require('fs').readFileSync(job.html, 'utf8'));
    await page.screenshot({ path: job.png, omitBackground: true });
  }
  await browser.close();
})();
"""


def write_tga(target, image):
    """An uncompressed 32-bit TGA, rows from the top."""
    red, green, blue, alpha = image.split()
    pixels = Image.merge("RGBA", (blue, green, red, alpha)).tobytes()
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, image.width, image.height, 32, 0x28)
    target.write_bytes(header + pixels)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sheet", type=Path, help="also write both sets, enlarged on the window color")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        jobs = []
        for name, icons, painted, cell, rows in (("painted", PAINTED, True, 64, 4), ("tinted", TINTED, False, 32, 8)):
            (work / f"{name}.html").write_text(page(icons, painted, cell, rows), encoding="utf-8")
            jobs.append({"html": str(work / f"{name}.html"), "png": str(work / f"{name}.png"),
                         "width": 8 * cell, "height": rows * cell})
        (work / "database.html").write_text(emblem(DATABASE), encoding="utf-8")
        jobs.append({"html": str(work / "database.html"), "png": str(work / "database.png"), "width": 64, "height": 64})
        script = work / "shot.js"
        script.write_text(SCREENSHOT, encoding="utf-8")
        subprocess.run(["node", str(script), json.dumps(jobs)], check=True, env=os.environ)
        # Premultiplied while it shrinks, so no dark fringe appears.
        painted = Image.open(work / "painted.png").convert("RGBa").resize((512, 256), Image.LANCZOS).convert("RGBA")
        database = Image.open(work / "database.png").convert("RGBa").resize((64, 64), Image.LANCZOS).convert("RGBA")
        light = Image.open(work / "tinted.png").convert("L").resize((256, 256), Image.LANCZOS)
    white = Image.new("L", light.size, 255)
    tinted = Image.merge("RGBA", (white, white, white, light))
    write_tga(RUNTIME / "SectionIcons.tga", painted)
    write_tga(RUNTIME / "InterfaceIcons.tga", tinted)
    write_tga(ROOT / "ViperiumDB" / "Database.tga", database)
    if options.sheet:
        sheet = Image.new("RGBA", (1024, 1024 + 512), (17, 25, 22, 255))
        sheet.alpha_composite(painted.resize((1024, 512), Image.LANCZOS))
        sheet.alpha_composite(tinted.resize((1024, 1024), Image.LANCZOS), (0, 512))
        sheet.save(options.sheet)


if __name__ == "__main__":
    main()
