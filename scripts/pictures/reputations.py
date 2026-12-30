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


def wolf(fur, x, y, z, scale, turn=0.0, howl=True):
    """A wolf on its four legs that looks to the left; it howls or watches."""
    head = (-1.02, 0, 2.16) if howl else (-1.18, 0, 1.78)
    nose, jaw = ((-1.42, 0, 2.72), (-1.5, 0, 2.42)) if howl else ((-1.72, 0, 1.66), (-1.62, 0, 1.52))
    parts = [("bone", (0.6, 0, 1.2), (-0.35, 0, 1.28), 0.33, 0.4), ("ball", (-0.5, 0, 1.16), (0.4, 0.33, 0.5)), ("ball", (0.62, 0, 1.16), (0.36, 0.3, 0.38)),
             ("bone", (-0.58, 0, 1.4), head, 0.36, 0.22), ("ball", (-0.72, 0, 1.52), (0.36, 0.32, 0.46)), ("ball", head, (0.27, 0.22, 0.24)),
             ("bone", head, nose, 0.17, 0.075), ("bone", head, jaw, 0.1, 0.045)]
    for s in (-1, 1):
        back = (0.12, 0.3) if howl else (0.16, 0.3)
        parts += [("bone", (head[0] + 0.1, s * 0.13, head[2] + 0.12), (head[0] + back[0] + 0.12, s * 0.19, head[2] + back[1] + (0 if howl else 0.1)), 0.085, 0.015),
                  ("bone", (-0.52, s * 0.2, 1.05), (-0.56 + 0.1 * s, s * 0.2, 0.52), 0.18, 0.1), ("bone", (-0.56 + 0.1 * s, s * 0.2, 0.52), (-0.54 + 0.12 * s, s * 0.2, 0.08), 0.1, 0.08),
                  ("ball", (-0.62 + 0.12 * s, s * 0.2, 0.07), (0.16, 0.1, 0.075)),
                  ("bone", (0.62, s * 0.2, 1.14), (0.48 + 0.1 * s, s * 0.22, 0.66), 0.28, 0.14), ("bone", (0.48 + 0.1 * s, s * 0.22, 0.66), (0.78 + 0.1 * s, s * 0.22, 0.38), 0.13, 0.08),
                  ("bone", (0.78 + 0.1 * s, s * 0.22, 0.38), (0.7 + 0.1 * s, s * 0.22, 0.08), 0.08, 0.07), ("ball", (0.62 + 0.1 * s, s * 0.22, 0.07), (0.16, 0.1, 0.075))]
    parts += [("bone", (0.86, 0, 1.24), (1.22, 0, 0.98), 0.13, 0.19), ("bone", (1.22, 0, 0.98), (1.52, 0, 0.62), 0.19, 0.04)]
    return sculpt(parts, fur, 0.032, 0.09, (0.14, 0.045), x, y, z, turn, scale)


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
    fur = matter("#5c7088", "#9fb2c6", "#e6eef6", scale=2.6, bump=0.9, rough=0.9, stretch=(0.5, 1, 1.0), vary=0.0)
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
    wolf(fur, -0.35, 0.7, 2.14, 1.72)
    # Pines, whole and far.
    places = [(-7.4, 6), (-9.8, 4, 1.15), (-12.4, 8, 1.2), (6.6, 7), (9.0, 4.6, 1.2), (11.6, 8, 1.1), (-15.6, 5, 1.1), (-18.6, 9, 1.3), (-22.4, 6, 1.2), (14.6, 6, 1.3), (17.8, 9, 1.2), (-26.5, 9, 1.3)]
    forest(places + scatter(70, (-60, 44), (16, 60), 3, ((0, 20, 9),), (0.9, 1.5)), 6.6, bark, needles, 2, cap, 4, height)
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
