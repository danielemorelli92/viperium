#!/usr/bin/env python3
"""Render the preview dumps of tests/preview.lua to HTML and PNG.

Each build/preview/<view>.json becomes <view>.html (absolutely positioned
divs in the addon's colors) and <view>.png, screenshotted with the
preinstalled Playwright Chromium through Node. Usage:

    python3 scripts/render_preview.py [--dir build/preview] [--scale 1] [view ...]
"""

from __future__ import annotations

import argparse
import base64
import functools
import html
import io
import json
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = (
    "InterfaceIcons", "SectionIcons", "Emblem", "MinimapIcon", "Disc", "Scales", "GuideTokens", "GuideFloor",
    "Pointer", "LootSigns", "LootRing", "WheelWedge", "WheelEdge",
    "CornerFill", "CornerLine", "CornerFillLeft", "CornerFillRight", "CornerFillSmall", "CornerFillTop", "CornerGlow", "CornerLineSmall",
    "CornerFrame", "CornerWindow",
) + tuple(sorted(path.stem for path in (ROOT / "Viperium").glob("*.blp")))
# Friz Quadrata (body) and Morpheus (titles) are client fonts; DejaVu Serif
# keeps the width of the first, small capitals suggest the second. Every
# line is then stretched to the width the preview client measured.
FONTS = {
    "body": "'DejaVu Serif', 'Liberation Serif', serif",
    "serif": "'DejaVu Serif', 'Liberation Serif', serif",
}


# The signs of the quests are in the client only.
QUEST_SIGNS = {"availablequesticon": "!", "activequesticon": "?"}

def css_color(color, alpha=1.0, vertex=None):
    if not color:
        return "transparent"
    r, g, b, a = (list(color) + [1, 1, 1, 1])[:4]
    if vertex:
        r, g, b, a = r * vertex[0], g * vertex[1], b * vertex[2], a * vertex[3]
    return "rgba(%d,%d,%d,%.3f)" % (round(r * 255), round(g * 255), round(b * 255), a * alpha)


def convert_assets(out: Path) -> dict[str, str]:
    found = {}
    target = out / "assets"
    target.mkdir(parents=True, exist_ok=True)
    try:
        from PIL import Image
    except ImportError:  # Placeholders are drawn instead.
        return found
    for name in ASSETS:
        source = next((path for path in (ROOT / "Viperium" / f"{name}.{kind}" for kind in ("tga", "blp")) if path.exists()), None)
        if not source:
            continue
        png = target / (name + ".png")
        if not png.exists() or png.stat().st_mtime < source.stat().st_mtime:
            Image.open(source).convert("RGBA").save(png)
        # Inline: Chromium refuses CSS masks from file:// URLs.
        found[name.lower()] = "data:image/png;base64," + base64.b64encode(png.read_bytes()).decode("ascii")
    return found


@functools.lru_cache(maxsize=None)
def tint(asset, color):
    """The picture multiplied by a color, as the client draws it."""
    from PIL import Image, ImageChops

    image = Image.open(io.BytesIO(base64.b64decode(asset.split(",", 1)[1]))).convert("RGBA")
    layer = Image.new("RGBA", image.size, tuple(round(part * 255) for part in color) + (255,))
    buffer = io.BytesIO()
    ImageChops.multiply(image, layer).save(buffer, "PNG")
    return "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


def tinted(asset, vertex):
    return tint(asset, tuple(vertex[:3])) if vertex and vertex[:3] != [1, 1, 1] else asset


def clip_style(region):
    clip = region.get("clip")
    if not clip:
        return ""
    top = clip["y"] - region["y"]
    left = clip["x"] - region["x"]
    bottom = (region["y"] + region["h"]) - (clip["y"] + clip["h"])
    right = (region["x"] + region["w"]) - (clip["x"] + clip["w"])
    if max(top, left, bottom, right) <= 0:
        return ""
    return "clip-path:inset(%.1fpx %.1fpx %.1fpx %.1fpx);" % (
        max(0, top),
        max(0, right),
        max(0, bottom),
        max(0, left),
    )


def swipe_html(region, inner):
    """The part of a cooldown that the client draws, clockwise from the top."""
    start, stop = region["swipe"]
    return (
        '<div class="g" style="mask-image:conic-gradient(at %.1fpx %.1fpx,'
        'transparent %.4fturn,#000 %.4fturn %.4fturn,transparent %.4fturn)">%s</div>'
    ) % (region["x"] + region["w"] / 2, region["y"] + region["h"] / 2, start, start, stop, stop, inner)


def texture_html(region, assets):
    box = "left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;" % (
        region["x"],
        region["y"],
        region["w"],
        region["h"],
    )
    alpha = region.get("alpha", 1)
    vertex = region.get("vertexColor")
    style = box + clip_style(region)
    if region.get("round"):
        style += "clip-path:circle(50%);"
    if region.get("rotation"):
        # Counterclockwise in the client.
        style += "rotate:%.4frad;" % -region["rotation"]
    builtin = region.get("builtin")
    inner = ""
    if region.get("line"):
        x1, y1, x2, y2, thickness = region["line"]
        length = math.hypot(x2 - x1, y2 - y1)
        inner = (
            '<div style="position:absolute;left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;'
            'background:%s;transform-origin:0 50%%;transform:rotate(%.4frad);"></div>'
        ) % (
            x1,
            y1 - thickness / 2,
            length,
            thickness,
            css_color(region.get("color"), alpha),
            math.atan2(y2 - y1, x2 - x1),
        )
        style += "overflow:hidden;"
    elif builtin in ("scrollUp", "scrollDown"):
        glyph = "▲" if builtin == "scrollUp" else "▼"
        style += (
            "border-radius:50%;background:radial-gradient(circle at 40% 35%,#77797a,#2c2e2f);"
            "border:1px solid #111;color:#c9c9c9;font:8px sans-serif;display:flex;"
            "align-items:center;justify-content:center;"
        )
        inner = glyph
    elif builtin == "scrollThumb":
        style += "background:#5a5c5d;border-radius:3px;"
    elif builtin == "dropdownBorder":
        style += "border:1px solid %s;box-sizing:border-box;border-radius:3px;" % css_color(region.get("color"), alpha)
    elif builtin == "dropdownArrow":
        style += (
            "background:linear-gradient(#f0c419,#a87a00);border:1px solid #2a1f0e;box-sizing:border-box;"
            "clip-path:polygon(15% 30%,85% 30%,50% 80%);"
        )
    elif builtin == "checkbox":
        style += "background:#111;border:1px solid #888;box-sizing:border-box;"
    elif builtin == "checkmark":
        style += "color:#ffd100;font:bold 14px sans-serif;display:flex;align-items:center;justify-content:center;"
        inner = "✓"
    elif builtin == "close":
        style += "background:#5a140c;border:1px solid #c9a24a;color:#f3d7a1;font:bold 16px sans-serif;"
        style += "display:flex;align-items:center;justify-content:center;border-radius:3px;"
        inner = "✕"
    elif builtin == "inputbox":
        style += "background:rgba(0,0,0,.65);border:1px solid #6b6b6b;box-sizing:border-box;border-radius:3px;"
    elif region.get("texture") is not None:
        texture = region["texture"]
        key = texture.replace("\\", "/").rsplit("/", 1)[-1].split(".")[0].lower()
        asset = assets.get(key) if "viperium" in texture.lower() else None
        if key == "white8x8":
            style += "background:%s;" % css_color([1, 1, 1, 1], alpha, vertex)
        elif key in QUEST_SIGNS:
            style += "color:%s;font:bold %dpx serif;text-align:center;line-height:%dpx;text-shadow:1px 1px 1px #000;" % (
                "#9a9a9a" if region.get("desaturated") else "#ffd100",
                region["h"],
                region["h"],
            )
            inner = QUEST_SIGNS[key]
        elif asset and region.get("slice"):
            kept, shown = region["slice"]["kept"], region["slice"]["kept"] * region["slice"]["scale"]
            gradient = region.get("gradient")
            if gradient:
                direction = "to right" if gradient["orientation"] == "HORIZONTAL" else "to top"
                ground = "linear-gradient(%s,%s,%s)" % (
                    direction, css_color(gradient["from"], alpha), css_color(gradient["to"], alpha)
                )
                # A mask in nine parts would show its joints: these are four round corners.
                style += "background:%s;border-radius:%.1fpx;" % (ground, shown)
            else:
                style += "opacity:%.3f;border-style:solid;border-width:%.1fpx;border-image:url(%s) %d fill stretch;" % (
                    alpha * (vertex[3] if vertex else 1), shown, tinted(asset, vertex), kept
                )
        elif asset:
            l, r, t, b = region.get("texCoord") or [0, 1, 0, 1]
            # The client mirrors a texture whose coordinates run backwards.
            flip = []
            if r < l:
                l, r = r, l
                flip.append("scaleX(-1)")
            if b < t:
                t, b = b, t
                flip.append("scaleY(-1)")
            if flip:
                style += "transform:%s;" % " ".join(flip)
            bw = region["w"] / max(r - l, 1e-6)
            bh = region["h"] / max(b - t, 1e-6)
            position = "%.2fpx %.2fpx" % (-l * bw, -t * bh)
            size = "%.2fpx %.2fpx" % (bw, bh)
            if vertex and vertex[:3] != [1, 1, 1] and key == "guidefloor":
                # An opaque picture is multiplied by its tint, not masked.
                style += (
                    "background-image:url(%s);background-size:%s;background-position:%s;"
                    "background-color:%s;background-blend-mode:multiply;opacity:%.3f;"
                ) % (asset, size, position, css_color(vertex[:3]), alpha * vertex[3])
            elif vertex and vertex[:3] != [1, 1, 1] and key == "sectionicons":
                style += (
                    "background-image:url(%s);background-size:%s;background-position:%s;"
                    "background-repeat:no-repeat;opacity:%.3f;filter:brightness(%.3f);"
                ) % (asset, size, position, alpha, vertex[0])
            elif vertex and vertex[:3] != [1, 1, 1]:
                style += (
                    "background:%s;-webkit-mask-image:url(%s);-webkit-mask-size:%s;"
                    "-webkit-mask-position:%s;-webkit-mask-repeat:no-repeat;"
                ) % (css_color(vertex, alpha), asset, size, position)
            else:
                style += (
                    "background-image:url(%s);background-size:%s;background-position:%s;"
                    "background-repeat:no-repeat;opacity:%.3f;"
                ) % (asset, size, position, alpha * (vertex[3] if vertex else 1))
        else:
            # Client art (item icons, file IDs): a labeled placeholder.
            label = key if not texture.isdigit() else "#" + texture
            style += (
                "background:linear-gradient(135deg,#3b3428,#1d1a14);outline:1px solid #6b5a36;"
                "outline-offset:-1px;color:#b7a77a;font:7px sans-serif;overflow:hidden;"
                "display:flex;align-items:center;justify-content:center;opacity:%.3f;"
            ) % alpha
            inner = html.escape(label[:14]) if region["w"] >= 24 and region["h"] >= 10 else ""
    elif region.get("atlas"):
        style += "background:#2d3a33;outline:1px dashed #6b7a70;outline-offset:-1px;"
        style += "color:#9fb0a2;font:7px sans-serif;overflow:hidden;"
        inner = html.escape(region["atlas"][:16]) if region["w"] >= 24 else ""
    elif region.get("gradient"):
        gradient = region["gradient"]
        direction = "to right" if gradient["orientation"] == "HORIZONTAL" else "to top"
        style += "background:linear-gradient(%s,%s,%s);" % (
            direction,
            css_color(gradient["from"], alpha, vertex),
            css_color(gradient["to"], alpha, vertex),
        )
    else:
        style += "background:%s;" % css_color(region.get("color"), alpha, vertex)
    return '<div class="r" data-id="%d" style="%s">%s</div>' % (region["id"], style, inner)


def text_html(region, width, height):
    alpha = region.get("alpha", 1)
    size = region.get("size", 12)
    family = region.get("font", "body")
    flags = region.get("flags") or ""
    parts = []
    for line in region.get("lines", []):
        spans = []
        for segment in line["segments"]:
            text, color = segment[0], segment[1] if len(segment) > 1 else None
            spans.append(
                '<span style="color:%s">%s</span>' % (css_color(color or region.get("color"), alpha), html.escape(text))
            )
        style = "left:%.1fpx;top:%.1fpx;font-size:%.1fpx;line-height:%.1fpx;font-family:%s;" % (
            line["x"],
            line["y"],
            size,
            size,
            FONTS.get(family, FONTS["body"]),
        )
        if family == "serif":
            style += "font-variant:small-caps;letter-spacing:.02em;"
        if "OUTLINE" in flags:
            style += "-webkit-text-stroke:.35px #000;"
        parts.append('<div class="t" data-w="%.1f" style="%s">%s</div>' % (line["w"], style, "".join(spans)))
    clip = region.get("clip")
    if not clip:
        return "".join(parts)
    inset = "%.1fpx %.1fpx %.1fpx %.1fpx" % (
        clip["y"],
        width - (clip["x"] + clip["w"]),
        height - (clip["y"] + clip["h"]),
        clip["x"],
    )
    return '<div class="g" style="clip-path:inset(%s)">%s</div>' % (inset, "".join(parts))


PAGE = """<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>%(title)s</title><style>
html,body{margin:0;background:#050605;}
#w{position:relative;width:%(width)dpx;height:%(height)dpx;overflow:hidden;transform-origin:0 0;transform:scale(%(scale)s);}
.r,.t{position:absolute;box-sizing:border-box;}
.g{position:absolute;left:0;top:0;width:100%%;height:100%%;}
.t{white-space:pre;transform-origin:0 50%%;text-shadow:1px 1px 0 rgba(0,0,0,.85);}
</style></head><body><div id="w">%(body)s</div>
<script>
// Stretch each line to the width the preview client measured.
for (const line of document.querySelectorAll('.t')) {
  const target = parseFloat(line.dataset.w), actual = line.getBoundingClientRect().width / %(scale)s;
  if (target > 0 && actual > 0) line.style.transform = 'scaleX(' + (target / actual).toFixed(4) + ')';
}
document.body.dataset.ready = '1';
</script></body></html>
"""


def render_html(dump, assets, scale):
    body = []
    for region in dump["regions"]:
        if region["kind"] == "FontString":
            body.append(text_html(region, dump["width"], dump["height"]))
        else:
            picture = texture_html(region, assets)
            body.append(swipe_html(region, picture) if region.get("swipe") else picture)
    return PAGE % {
        "title": html.escape(dump["view"]),
        "width": dump["width"],
        "height": dump["height"],
        "scale": scale,
        "body": "\n".join(body),
    }


SHOT = r"""
const { chromium } = require('playwright');
(async () => {
  const jobs = JSON.parse(process.argv[1]);
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  for (const job of jobs) {
    await page.setViewportSize({ width: job.width, height: job.height });
    await page.goto('file://' + job.html);
    await page.waitForSelector('body[data-ready="1"]');
    await page.screenshot({ path: job.png, clip: { x: 0, y: 0, width: job.width, height: job.height } });
  }
  await browser.close();
})().catch((error) => { console.error(error); process.exit(1); });
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dir", default=str(ROOT / "build" / "preview"))
    parser.add_argument("--scale", default="1", help="pixel scale of the PNG (the owner's client runs near 1.25)")
    parser.add_argument("--no-png", action="store_true", help="write the HTML only")
    parser.add_argument("views", nargs="*")
    options = parser.parse_args()
    out = Path(options.dir).resolve()
    assets = convert_assets(out)
    scale = float(options.scale)
    jobs = []
    for path in sorted(out.glob("*.json")):
        name = path.stem
        if options.views and name not in options.views and name.split("@")[0] not in options.views:
            continue
        dump = json.loads(path.read_text(encoding="utf-8"))
        page = out / (name + ".html")
        page.write_text(render_html(dump, assets, options.scale), encoding="utf-8")
        jobs.append(
            {
                "html": str(page),
                "png": str(out / (name + ".png")),
                "width": int(round(dump["width"] * scale)),
                "height": int(round(dump["height"] * scale)),
            }
        )
    if not jobs:
        print("render_preview: no dumps to render in %s" % out, file=sys.stderr)
        return 1
    if options.no_png:
        print("render_preview: %d HTML pages in %s" % (len(jobs), out))
        return 0
    node = shutil.which("node")
    if not node:
        print("render_preview: node is required for the screenshots", file=sys.stderr)
        return 1
    environment = dict(os.environ)
    paths = [p for p in [environment.get("NODE_PATH"), "/opt/node-tools/node_modules"] if p]
    try:
        global_root = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True, check=False).stdout.strip()
        if global_root:
            paths.append(global_root)
    except OSError:
        pass
    environment["NODE_PATH"] = os.pathsep.join(paths)
    subprocess.run([node, "-e", SHOT, json.dumps(jobs)], check=True, env=environment, cwd=str(out))
    print("render_preview: %d PNG files in %s" % (len(jobs), out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
