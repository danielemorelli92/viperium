"""Maps seen from above: the outlines of a floor become a relief with light, water and plants.

Everything is given in the pixels of the floor, the same that the guides use, and shows exactly
there. The camera leans a little from the south, so that walls, trees and huts show their front:
what stands high would move to the north on the picture, and is built as much further south.
"""

from __future__ import annotations

import math

import bpy
import numpy as np
from mathutils import Matrix
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

from kit import VIEW, Nodes, curve, dice, lamp, mesh, quads, rgb

UNIT = 10.0  # pixels of a floor in a unit of the scene
LEAN = 0.6  # how far to the north a unit of height shows; the other way when it is less than 0
EVEN = (1, 0, 0, 1, 0, 0)


def shades(value, *colors):
    """Colors along a value from 0 to 1, as light."""
    stops = np.array([rgb(c)[:3] for c in colors])
    value = np.clip(value, 0, 1) * (len(stops) - 1)
    low = np.minimum(value.astype(int), len(stops) - 2)
    part = (value - low)[..., None]
    return stops[low] * (1 - part) + stops[low + 1] * part


def ease(value, low, high):
    part = np.clip((value - low) / (high - low), 0, 1)
    return part * part * (3 - 2 * part)


def spin(degrees, x, y):
    """The turn of a floor around a place, as the six numbers of `Floor.turn`."""
    cos, sin = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return cos, sin, -sin, cos, x - cos * x + sin * y, y - sin * x - cos * y


class Floor:
    """What a map shows at each of its places: a height, a color, how rough it is and its own light."""

    def __init__(self, area, turn=EVEN, fine=1.6, margin=34, seed=0, lean=LEAN):
        left, top, wide, tall = area
        self.area, self.turn, self.fine, self.seed, self.lean = area, turn, fine, seed, lean
        self.start = left - margin, top - margin
        self.middle = left + wide / 2, top + tall / 2
        across, down = int((wide + 2 * margin) * fine) + 1, int((tall + 2 * margin) * fine) + 1
        self.u, self.v = np.meshgrid(self.start[0] + np.arange(across) / fine, self.start[1] + np.arange(down) / fine)
        self.high = np.zeros(self.u.shape)
        self.paint = np.zeros((*self.u.shape, 3))
        self.rough = np.full(self.u.shape, 0.9)
        self.glow = np.zeros((*self.u.shape, 3))
        # The ground of what is dug: its height and its color.
        self.ground, self.soil = 0.12 * self.noise(16, 4, 3), self.earth()

    # ---- outlines ----------------------------------------------------------

    def line(self, text, closed=False, steps=10):
        """The smooth line through some points, turned as the floor is."""
        x, y = np.array([[float(v) for v in point.split(",")] for point in text.split()]).T
        a, b, c, d, e, f = self.turn
        knots = np.stack([a * x + c * y + e, b * x + d * y + f], -1)
        if closed:
            return curve(np.concatenate([knots[-1:], knots, knots[:2]]), steps)[steps:-steps]
        return curve(knots, steps)

    def spot(self, x, y):
        a, b, c, d, e, f = self.turn
        return a * x + c * y + e, b * x + d * y + f

    def region(self, *shapes, ragged=5.0, size=30.0, seed=0):
        """How many pixels inside some shapes each place is, less than 0 outside.

        A shape is a closed outline, or (width, line) for a way."""
        sheet = Image.new("1", self.u.shape[::-1])
        pen = ImageDraw.Draw(sheet)
        for shape in shapes:
            if isinstance(shape, str):
                pen.polygon([tuple(p) for p in (self.line(shape, True) - self.start) * self.fine], fill=1)
                continue
            radius = shape[0] * self.fine / 2
            path = (self.line(shape[1]) - self.start) * self.fine
            along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(path, axis=0).T))])
            for at in np.arange(0, along[-1] + 1, max(1.0, radius / 5)):
                x, y = np.interp(at, along, path[:, 0]), np.interp(at, along, path[:, 1])
                pen.ellipse((x - radius, y - radius, x + radius, y + radius), fill=1)
        on = np.asarray(sheet)
        far = (distance_transform_edt(on) - distance_transform_edt(~on)) / self.fine
        return far + (ragged * self.noise(size, 4, seed + 40) if ragged else 0)

    def noise(self, size, octaves=5, seed=0, ridged=False, squash=1.0, bend=0.0):
        """Noise in many sizes, about -1 to 1; ridged noise makes crests, 0 to 1. `size` is in pixels."""
        total, weight, high = 0.0, 0.0, 1.0
        for octave in range(octaves):
            grid = dice(seed * 13 + self.seed * 101 + octave + 7).uniform(-1.9, 1.9, (64, 64))
            grain = size / 2.03 ** octave
            layer = map_coordinates(grid, [(self.v * squash + bend) / grain + octave * 3.7, (self.u + bend) / grain + octave * 5.1], order=3, mode="grid-wrap")
            total = total + high * ((1 - np.minimum(np.abs(layer), 1)) ** 2 if ridged else layer)
            weight, high = weight + high, high * 0.5
        return total / weight

    def stones(self, size, seed=0, warp=0.35, squash=1.15):
        """Broken ground: 0 in the cracks and 1 on the stones, and two chances for each stone."""
        bend = [warp * self.noise(size * 1.6, 3, seed + k) for k in (11, 12)]
        across, up = self.u / size + bend[0], self.v / size * squash + bend[1]
        rows, columns = np.arange(math.floor(up.min()) - 1, math.ceil(up.max()) + 2), np.arange(math.floor(across.min()) - 1, math.ceil(across.max()) + 2)
        pick = dice(seed + 90)
        x, y = np.meshgrid(columns, rows)
        seeds = np.stack([x.ravel(), y.ravel()], -1) + pick.random((x.size, 2))
        far, which = cKDTree(seeds).query(np.stack([across.ravel(), up.ravel()], -1), k=2, workers=-1)
        return ease(far[:, 1] - far[:, 0], 0.02, 0.3).reshape(across.shape), pick.random((x.size, 2))[which[:, 0]].reshape(*across.shape, 2)

    # ---- heights -----------------------------------------------------------

    def toward(self, on, value, south=True):
        """How many pixels away the next place of a region is, straight to the south or north, and the value there."""
        value = np.broadcast_to(value, on.shape)
        far, there = np.empty(on.shape), np.empty(on.shape)
        last, got = np.full(on.shape[1], 1e6), np.zeros(on.shape[1])
        for row in range(on.shape[0])[::-1 if south else 1]:
            last = np.where(on[row], 0, last + 1 / self.fine)
            got = np.where(on[row], value[row], got)
            far[row], there[row] = last, got
        return far, there

    def level(self, inside, top):
        """Gives a region its height, below or above what is around it; returns where walls show.

        The region keeps its outline: its walls take the room outside of it."""
        on, slope = inside > 0, UNIT * abs(self.lean)
        far, foot = self.toward(on, top, self.lean > 0)
        behind = ~on & (foot + far / slope < self.high)
        far_, edge = self.toward(on, top, self.lean < 0)
        front = ~on & (edge - far_ / slope > self.high)
        self.high = np.where(on, top, np.where(behind, foot + far / slope, np.where(front, edge - far_ / slope, self.high)))
        return behind | front

    def hole(self, on, deep):
        """A drop in the ground: what shows of it is its far wall, down to `deep`."""
        far, edge = self.toward(~on, self.ground, self.lean < 0)
        down = np.minimum(far / UNIT / abs(self.lean), deep)
        self.ground = np.where(on, edge - down, self.ground)
        return np.where(on, down / deep, 0)

    def track(self, points):
        """For each place: how far a line is, on which side (1 on its right hand), and how many pixels along it."""
        best, side, along, gone = np.full(self.u.shape, 1e9), np.zeros(self.u.shape), np.zeros(self.u.shape), 0.0
        for index, ((x1, y1), (x2, y2)) in enumerate(zip(points, points[1:])):
            dx, dy = x2 - x1, y2 - y1
            long = max(math.hypot(dx, dy), 1e-6)
            part = ((self.u - x1) * dx + (self.v - y1) * dy) / long ** 2
            held = np.clip(part, 0, 1)
            far = np.hypot(self.u - x1 - held * dx, self.v - y1 - held * dy)
            near = far < best
            best = np.where(near, far, best)
            side = np.where(near, np.sign(dx * (self.v - y1) - dy * (self.u - x1)), side)
            # Before the start it is less than 0, past the end more than the whole length.
            along = np.where(near, gone + long * np.clip(part, None if index == 0 else 0, None if index == len(points) - 2 else 1), along)
            gone += long
        return best, side, along, gone

    def stairs(self, start, stop, wide, count, drop=2.0):
        """The ground goes down in steps from a place to another, and darker."""
        a, b = np.array(self.spot(*start)), np.array(self.spot(*stop))
        long = math.hypot(*(b - a))
        part = ((self.u - a[0]) * (b - a)[0] + (self.v - a[1]) * (b - a)[1]) / long ** 2
        far = np.abs((self.u - a[0]) * (b - a)[1] - (self.v - a[1]) * (b - a)[0]) / long
        on = (far < wide / 2 + 5) & (part > 0) & (part < 1.6)
        step = np.floor(np.clip(part, 0, 1.3) * count) / count
        edge = ease(np.abs((part * count) % 1 - 0.5), 0.3, 0.46)
        self.ground = np.where(on, self.ground - drop * step, self.ground)
        self.soil = np.where(on[..., None], shades(0.6 - 0.1 * step + 0.3 * self.noise(9, 3, 51), "#3c3022", "#8d7a5a", "#c8b184") * ((1 - 0.72 * edge) * (1 - 0.7 * np.clip(part, 0, 1)))[..., None], self.soil)

    def ledge(self, text, drop=1.5, reach=46):
        """The edge of a drop, low on the right hand of the line, with teeth on the low side."""
        far, side, along, long = self.track(self.line(text))
        held = (along > -3) & (along < long + 3)
        low = (side > 0) & held
        self.ground = self.ground - np.where(low, drop * (1 - ease(far, 0, reach)), 0)
        teeth = low & (np.abs((along / 8) % 1 - 0.5) * 8 < 3.0 * (1 - far / 13)) & (far < 13)
        self.soil = self.soil * np.where(teeth, 0.12, np.where(low, 0.5 + 0.5 * ease(far, 0, reach), 1))[..., None]
        rim = held & (side <= 0) & (far < 2.4)
        self.soil = np.where(rim[..., None], shades(np.full_like(far, 0.9), "#5c4a30", "#e8d3a0"), self.soil)

    def height(self, x, y):
        place = [[(y - self.start[1]) * self.fine], [(x - self.start[0]) * self.fine]]
        return float(map_coordinates(self.high, place, order=1, mode="nearest")[0])

    def place(self, x, y, above=0.0, ground=None):
        """Where a thing stands so that its foot shows at a place of the floor."""
        z = (self.height(x, y) if ground is None else ground) + above
        return (x - self.middle[0]) / UNIT, (self.middle[1] - y) / UNIT - z * self.lean, z

    # ---- colors ------------------------------------------------------------

    def color(self, where, paint, rough=None):
        """Paints where `where` is 1, by shares in between."""
        share = np.clip(np.asarray(where, float), 0, 1)
        self.paint += (paint - self.paint) * share[..., None]
        if rough is not None:
            self.rough += (rough - self.rough) * share

    def earth(self, colors=("#6b5638", "#9b8156", "#bfa473", "#dcc595"), seed=0):
        """The color of trodden ground, with its pebbles."""
        value = 0.5 + 0.34 * self.noise(46, 5, seed + 61) + 0.2 * self.noise(9, 4, seed + 62)
        stone, chance = self.stones(8.5, seed + 63)
        return shades(value + 0.14 * (chance[..., 0] - 0.5), *colors) * (0.88 + 0.12 * stone)[..., None]

    def rock(self, colors=("#2b231b", "#463a2d", "#625242", "#85745c"), size=52, seed=0, rise=1.0):
        """A mass of broken rock over the whole floor: its height over 0 and its color."""
        broad, small = self.noise(120, 5, seed + 1), self.noise(13, 4, seed + 2)
        stone, chance = self.stones(size, seed)
        fine, less = self.stones(size * 0.38, seed + 5)
        value = 0.44 + 0.6 * broad + 0.16 * small + 0.12 * (chance[..., 0] - 0.5) + 0.06 * (less[..., 1] - 0.5)
        paint = shades(value, *colors) * (0.8 + 0.2 * stone * (0.8 + 0.2 * fine))[..., None]
        height = rise * (1.5 * broad + 0.42 * stone * (0.2 + chance[..., 1]) + 0.1 * fine * (0.4 + less[..., 0])) + 0.16 * small
        return height, paint

    def cave(self, inside, deep=2.6, seed=0, rise=1.0):
        """The whole floor becomes rock, with the ground sunk into it where `inside` is over 0."""
        height, paint = self.rock(seed=seed, rise=rise)
        away = np.maximum(-inside, 0)
        self.high = deep + height * (0.2 + 0.8 * ease(away, 2, 55)) + 0.8 * ease(away, 24, 150) - 0.5 * (1 - ease(away, 0, 9))
        self.paint = paint
        self.color(0.62 * (1 - ease(away, 2, 7)), shades(0.6 + 0.5 * self.noise(12, 3, seed + 7), "#4c3e2c", "#9c8663", "#d8c395"))
        wall = self.level(inside, self.ground)
        self.cliffs(wall, seed=seed)
        self.color(inside > 0, self.soil * (0.68 + 0.32 * ease(inside, 0, 8))[..., None])

    def cliffs(self, wall, colors=("#3a2e22", "#6a5640", "#97805f", "#c4ac84"), seed=0):
        """Paints the walls that show, in uneven layers and cracks."""
        value = 0.45 + 0.55 * self.noise(18, 4, seed + 21) + 0.13 * np.sin(self.high * 6 + 7 * self.noise(50, 4, seed + 22))
        crack = self.noise(8, 3, seed + 23, True, 0.35)
        self.color(wall, shades(value, *colors) * (0.7 + 0.35 * ease(crack, 0.3, 0.75))[..., None])

    def color_soil(self, inside, colors, light=1.0):
        """Other ground in a part of what is dug."""
        self.soil += (self.earth(colors, 9) * light - self.soil) * ease(inside, -2, 4)[..., None]

    def boards(self, inside, angle=0.0, wide=8.0, long=46.0, colors=("#4a2411", "#8a4c24", "#b87440", "#d89c62"), seed=0, raised=0.12):
        """A floor of planks, laid on the ground of a region."""
        cos, sin = math.cos(angle), math.sin(angle)
        across, along = (-sin * self.u + cos * self.v) / wide, (cos * self.u + sin * self.v) / long
        row = np.floor(across).astype(int)
        pick = dice(seed + 70).random((512, 2))
        along = along + pick[row & 511, 0]
        piece = np.floor(along).astype(int)
        value = 0.5 + 0.55 * (pick[(row * 7 + piece * 31) & 511, 1] - 0.5) + 0.3 * self.noise(14, 4, seed + 71)
        gap = np.maximum(ease(np.abs(across % 1 - 0.5), 0.41, 0.48), ease(np.abs(along % 1 - 0.5), 0.485, 0.5))
        on = inside > 0
        self.ground = np.where(on, raised - 0.1 * gap, self.ground)
        self.soil = np.where(on[..., None], shades(value, *colors) * (1 - 0.8 * gap)[..., None], self.soil)

    def pool(self, inside, colors, level=-0.22, glow=0.0, seed=0, flow=1.0, foam=0.35):
        """Water, clearer at the shore, with threads of light on it; `flow` stretches them."""
        on = inside > 0
        self.high = np.where(on, level + 0.05 * self.noise(9, 3, seed + 31), self.high)
        deep = ease(inside, -4, 30) * 0.9 + 0.22 * self.noise(38, 4, seed + 32)
        paint = shades(1 - deep, *colors)
        thread = self.noise(26 * flow, 3, seed + 35, True, 26 * flow / 9, 6 * self.noise(24, 3, seed + 33))
        paint = paint + shades(np.ones_like(deep), colors[0], "#f4ffff") * (0.32 * ease(thread, 0.7, 0.93))[..., None]
        shore = foam * (1 - ease(inside + 1.6 * self.noise(7, 2, seed + 34), 0.4, 2.4))
        paint = paint * (1 - shore[..., None]) + np.array(rgb("#e8fbff")[:3]) * shore[..., None]
        self.color(on, paint, 0.16)
        if glow:
            self.glow = np.where(on[..., None], paint * glow, self.glow)

    def shine(self, where, color, strength=1.0):
        self.glow += np.clip(where, 0, 1)[..., None] * np.array(rgb(color)[:3]) * strength

    def near(self, x, y):
        """How many pixels away a place is."""
        x, y = self.spot(x, y)
        return np.hypot(self.u - x, self.v - y)

    def ring(self, x, y, radius, wide):
        return 1 - ease(np.abs(self.near(x, y) - radius), wide / 2, wide / 2 + 1.2)

    # ---- light -------------------------------------------------------------

    def light(self, inside, color, power, gap=62, above=1.7, size=0.5, seed=0, rim=5):
        """Lamps along the middle of a region, `gap` pixels from each other."""
        middle = gaussian_filter(np.where(inside > rim, inside, 0), 3 * self.fine)
        places, pick = [], dice(seed + 60)
        order = np.argsort(-(np.minimum(middle, 16) + 2 * pick.random(middle.shape)).ravel())
        left, top, wide, tall = self.area
        for index in order[: (middle > rim * 0.8).sum()][:: max(1, int(self.fine * 9))]:
            row, column = divmod(int(index), middle.shape[1])
            x, y = self.u[row, column], self.v[row, column]
            if left - 20 < x < left + wide + 20 and top - 20 < y < top + tall + 20 and all(math.hypot(x - a, y - b) > gap for a, b in places):
                places.append((x, y))
        for x, y in places:
            lamp(*self.place(x, y, above), color, power, size)
        return places

    # ---- the scene ---------------------------------------------------------

    def build(self):
        points = np.stack([(self.u - self.middle[0]) / UNIT, (self.middle[1] - self.v) / UNIT - self.high * self.lean, self.high], -1)
        down, across = self.u.shape
        n = Nodes("map")
        paint = n.add("Attribute", out=None, attribute_name="paint")
        glow = n.add("Attribute", out="Color", attribute_name="glow")
        material = n.finish(n.add("BsdfPrincipled", {"Base Color": paint.outputs["Color"], "Roughness": paint.outputs["Alpha"], "Emission Color": glow, "Emission Strength": 1.0}))
        thing = mesh(points, quads(across - 1, down - 1)[:, ::-1], material, name="map")
        for name, values in (("paint", np.concatenate([np.clip(self.paint, 0, 1), self.rough[..., None]], -1)), ("glow", np.concatenate([self.glow, np.ones_like(self.high)[..., None]], -1))):
            thing.data.color_attributes.new(name, "FLOAT_COLOR", "POINT").data.foreach_set("color", values.astype(np.float32).ravel())
        self.camera()
        return thing

    def camera(self):
        left, top, wide, tall = self.area
        lean = math.atan(self.lean)
        data = bpy.data.cameras.new("camera")
        data.type, data.sensor_fit, data.ortho_scale = "ORTHO", "HORIZONTAL", wide / UNIT
        data.clip_start, data.clip_end = 0.1, 1000
        thing = bpy.data.objects.new("camera", data)
        thing.matrix_world = Matrix.Translation((0, -200 * math.sin(lean), 200 * math.cos(lean))) @ Matrix.Rotation(lean, 4, "X")
        bpy.context.scene.collection.objects.link(thing)
        bpy.context.scene.camera = thing
        VIEW.clear()
        VIEW.update(aspect=wide / tall / math.cos(lean))
