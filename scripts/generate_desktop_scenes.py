#!/usr/bin/env python3
"""Render the three large pictures of the app for PC, in desktop/ui/img.

A camp at night, a portal and a trophy, modelled here and rendered with Blender
as a Python module (`pip install bpy`). Nothing comes from the game. Usage:

    python scripts/generate_desktop_scenes.py [camp portal trophy portal-wide] [--draft folder]
"""

from __future__ import annotations

import math
import random
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, noise
from PIL import Image, ImageChops, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
IMAGES = ROOT / "desktop" / "ui" / "img"
EMBLEM = ROOT / "desktop" / "app" / "icons" / "icon.png"
FOG: dict = {}


# ---- materials -------------------------------------------------------------

class Nodes:
    """A material written as expressions."""

    def __init__(self, name):
        self.material = bpy.data.materials.new(name)
        self.material.use_nodes = True
        self.tree = self.material.node_tree
        self.tree.nodes.clear()

    def add(self, kind, inputs=None, **settings):
        node = self.tree.nodes.new("ShaderNode" + kind)
        for key, value in settings.items():
            setattr(node, key, value)
        for key, value in (inputs or {}).items():
            if isinstance(value, bpy.types.NodeSocket):
                self.tree.links.new(value, node.inputs[key])
            elif value is not None:
                node.inputs[key].default_value = value
        return node

    def math(self, operation, *values):
        return self.add("Math", dict(enumerate(values)), operation=operation).outputs[0]

    def mix(self, factor, a, b, blend="MIX"):
        node = self.add("Mix", data_type="RGBA", blend_type=blend)
        for socket, value in (("Factor_Float", factor), ("A_Color", a), ("B_Color", b)):
            target = next(s for s in node.inputs if s.identifier == socket)
            if isinstance(value, bpy.types.NodeSocket):
                self.tree.links.new(value, target)
            else:
                target.default_value = value
        return next(s for s in node.outputs if s.identifier == "Result_Color")

    def ramp(self, factor, *stops):
        node = self.add("ValToRGB", {"Fac": factor})
        band = node.color_ramp
        while len(band.elements) < len(stops):
            band.elements.new(0.5)
        for element, (position, color) in zip(band.elements, stops):
            element.position, element.color = position, rgb(color)
        return node

    def finish(self, shader, displacement=None):
        """The surface seen through the fog of the scene, by distance and height."""
        output = self.add("OutputMaterial")
        if FOG:
            distance = self.add("CameraData").outputs["View Distance"]
            amount = self.add("MapRange", {"Value": distance, "From Min": FOG["near"], "From Max": FOG["far"], "To Max": FOG["most"]}).outputs[0]
            height = self.add("SeparateXYZ", {0: self.add("NewGeometry").outputs["Position"]}).outputs[2]
            low = self.add("MapRange", {"Value": height, "From Min": FOG["top"], "From Max": 0.0, "To Max": 1.0}).outputs[0]
            amount = self.math("MULTIPLY", amount, self.math("ADD", 0.45, self.math("MULTIPLY", low, 0.55)))
            amount = self.math("MULTIPLY", amount, self.add("LightPath").outputs["Is Camera Ray"])
            fog = self.add("Emission", {"Color": rgb(FOG["color"]), "Strength": 1.0})
            shader = self.add("MixShader", {0: amount, 1: shader, 2: fog.outputs[0]}).outputs[0]
        self.tree.links.new(shader, output.inputs["Surface"])
        return self.material


def rgb(color, alpha=1.0):
    """A color written as on the screen, to the linear values of the render."""
    if not isinstance(color, str):
        return tuple(color) if len(color) == 4 else (*color, alpha)
    channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels], alpha)


def surface(name, dark, light, scale=3.0, rough=0.8, metal=0.0, bump=0.4, edge="#ffffff", worn=0.35, detail=10.0, stretch=(1, 1, 1), glow=None):
    """A painted surface: two colors broken by noise, lighter on worn edges, darker in the hollows."""
    n = Nodes(name)
    place = n.add("Mapping", {"Vector": n.add("TexCoord").outputs["Object"], "Scale": stretch}).outputs[0]
    broad = n.add("TexNoise", {"Vector": place, "Scale": scale, "Detail": detail, "Roughness": 0.62}).outputs[0]
    fine = n.add("TexNoise", {"Vector": place, "Scale": scale * 7, "Detail": 6.0, "Roughness": 0.7}).outputs[0]
    color = n.ramp(broad, (0.32, dark), (0.68, light)).outputs[0]
    point = n.add("NewGeometry").outputs["Pointiness"]
    edges = n.math("MULTIPLY", n.add("MapRange", {"Value": point, "From Min": 0.505, "From Max": 0.57}).outputs[0], worn)
    color = n.mix(edges, color, rgb(edge))
    hollow = n.add("MapRange", {"Value": point, "From Min": 0.49, "From Max": 0.42, "To Max": 0.7}).outputs[0]
    color = n.mix(hollow, color, (0.004, 0.005, 0.005, 1))
    height = n.math("ADD", broad, n.math("MULTIPLY", fine, 0.35))
    normal = n.add("Bump", {"Height": height, "Strength": bump, "Distance": 0.08}).outputs[0]
    roughness = n.math("ADD", rough - 0.12, n.math("MULTIPLY", fine, 0.24))
    inputs = {"Base Color": color, "Roughness": roughness, "Metallic": metal, "Normal": normal}
    if glow:
        inputs |= {"Emission Color": n.mix(broad, rgb(glow[0]), rgb(glow[1])), "Emission Strength": glow[2]}
    return n.finish(n.add("BsdfPrincipled", inputs).outputs[0])


def light_material(name, color, strength):
    n = Nodes(name)
    shader = n.add("Emission", {"Color": rgb(color), "Strength": strength}).outputs[0]
    n.tree.links.new(shader, n.add("OutputMaterial").inputs["Surface"])
    return n.material


def veil(name, color, strength, along="Z", power=1.6):
    """A sheet of light that fades towards its borders: beams and low mist."""
    n = Nodes(name)
    place = n.add("SeparateXYZ", {0: n.add("TexCoord").outputs["Generated"]})
    side = n.math("SINE", n.math("MULTIPLY", place.outputs["X"], math.pi))
    up = place.outputs["Y"] if along == "Z" else n.math("SINE", n.math("MULTIPLY", place.outputs["Y"], math.pi))
    cloud = n.add("TexNoise", {"Vector": n.add("TexCoord").outputs["Object"], "Scale": 0.7, "Detail": 5.0}).outputs[0]
    amount = n.math("MULTIPLY", n.math("POWER", n.math("MULTIPLY", side, up), power), n.math("MULTIPLY", cloud, 1.0))
    amount = n.math("MULTIPLY", amount, n.add("LightPath").outputs["Is Camera Ray"])
    glow = n.add("Emission", {"Color": rgb(color), "Strength": n.math("MULTIPLY", amount, strength)}).outputs[0]
    shader = n.add("AddShader", {0: glow, 1: n.add("BsdfTransparent").outputs[0]}).outputs[0]
    n.tree.links.new(shader, n.add("OutputMaterial").inputs["Surface"])
    return n.material


# ---- shapes ----------------------------------------------------------------

def mesh(name, points, faces, material, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata([tuple(p) for p in points], [], faces)
    data.update()
    data.materials.append(material)
    if smooth:
        data.shade_smooth()
    thing = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(thing)
    return thing


def modifier(thing, kind, **settings):
    added = thing.modifiers.new(kind, kind)
    for key, value in settings.items():
        setattr(added, key, value)
    return thing


def stone(size, place, material, seed=0, turn=(0, 0, 0), rough=0.1, taper=1.0, cuts=14):
    """A block of stone with uneven faces and chipped edges."""
    bpy.ops.mesh.primitive_cube_add(size=1)
    thing = bpy.context.object
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.subdivide(number_cuts=cuts)
    bpy.ops.object.mode_set(mode="OBJECT")
    shift = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    corner = min(size) * 0.14
    for vertex in thing.data.vertices:
        p = Vector([c * s for c, s in zip(vertex.co, size)])
        inner = Vector([max(-s / 2 + corner, min(s / 2 - corner, c)) for c, s in zip(p, size)])
        out = p - inner
        if out.length > 0:
            chip = 1 - 0.5 * max(0, noise.noise((p + shift) * (1.2 / max(size)) * 4))
            p = inner + out.normalized() * corner * chip
        narrow = 1 + (taper - 1) * (p.z / size[2] + 0.5)
        p.x, p.y = p.x * narrow, p.y * narrow
        p += noise.noise_vector((p + shift) * 1.7) * rough * min(size) * 0.45
        p += noise.noise_vector((p + shift) * 6) * rough * min(size) * 0.12
        vertex.co = p
    thing.location, thing.rotation_euler = place, turn
    thing.data.materials.append(material)
    thing.data.shade_smooth()
    return thing


def boulder(size, place, material, seed=0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1)
    thing = bpy.context.object
    shift = Vector((seed * 4.1, seed * 9.7, seed * 2.3))
    for vertex in thing.data.vertices:
        p = vertex.co.copy()
        p *= 1 + 0.42 * noise.noise(p * 1.1 + shift) + 0.16 * noise.noise(p * 3 + shift) + 0.05 * noise.noise(p * 9 + shift)
        vertex.co = Vector([c * s for c, s in zip(p, size)])
    thing.location, thing.rotation_euler = place, (0, 0, seed)
    thing.data.materials.append(material)
    thing.data.shade_smooth()
    return thing


def ground(height, material, x=(-30, 30), y=(-12, 60), steps=(260, 260)):
    points, faces = [], []
    for j in range(steps[1] + 1):
        # Closer rows near the camera.
        v = y[0] + (y[1] - y[0]) * (j / steps[1]) ** 1.8
        for i in range(steps[0] + 1):
            u = x[0] + (x[1] - x[0]) * i / steps[0]
            points.append((u, v, height(u, v)))
    wide = steps[0] + 1
    for j in range(steps[1]):
        faces += [(j * wide + i, j * wide + i + 1, (j + 1) * wide + i + 1, (j + 1) * wide + i) for i in range(steps[0])]
    return mesh("ground", points, faces, material)


def ridge(distance, base, height, material, seed, wide=140, rough=0.06):
    """A line of mountains, with crests that catch the light."""
    points, faces, columns, rows = [], [], 320, 26
    for i in range(columns + 1):
        x = -wide / 2 + wide * i / columns
        top = base + height * (0.35 + 0.9 * abs(noise.fractal(Vector((x * rough, seed, 0)), 1.0, 2.1, 6)))
        for j in range(rows + 1):
            t = j / rows
            fold = noise.fractal(Vector((x * rough * 5, t * 2.5, seed)), 0.9, 2.0, 5)
            points.append((x + fold * 1.4, distance - (1 - t) * height * 0.9 + fold * height * 0.16, -2 + (top + 2) * t))
    for i in range(columns):
        for j in range(rows):
            a = i * (rows + 1) + j
            faces.append((a, a + rows + 1, a + rows + 2, a + 1))
    return mesh("ridge", points, faces, material)


def turned(profile, material, place=(0, 0, 0), around=96, name="turned"):
    """A shape turned on a lathe from its (radius, height) profile."""
    points, faces = [], []
    for r, z in profile:
        points += [(r * math.cos(2 * math.pi * k / around), r * math.sin(2 * math.pi * k / around), z) for k in range(around)]
    for j in range(len(profile) - 1):
        for k in range(around):
            m = (k + 1) % around
            faces.append((j * around + k, j * around + m, (j + 1) * around + m, (j + 1) * around + k))
    thing = mesh(name, points, faces, material)
    thing.location = place
    return thing


def smooth_profile(knots, steps=8):
    """More points along a profile, on a Catmull-Rom curve."""
    result = []
    for i in range(len(knots) - 1):
        p = [Vector(knots[max(0, min(len(knots) - 1, i + k))]) for k in (-1, 0, 1, 2)]
        for s in range(steps):
            t = s / steps
            q = 0.5 * ((2 * p[1]) + (p[2] - p[0]) * t + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * t * t + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * t ** 3)
            result.append((max(0.0, q.x), q.y))
    return [*result, knots[-1]]


def tube(path, radius, material, name="tube", resolution=6):
    """A tube along the points; `radius` is a number or one for each point."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution, curve.use_fill_caps = "3D", 1.0, resolution, True
    line = curve.splines.new("POLY")
    line.points.add(len(path) - 1)
    for index, (point, p) in enumerate(zip(line.points, path)):
        point.co = (*p, 1)
        point.radius = radius if isinstance(radius, (int, float)) else radius[index]
    line.use_smooth = True
    curve.materials.append(material)
    thing = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(thing)
    return thing


def sheet(size, place, material, turn=(math.pi / 2, 0, 0)):
    bpy.ops.mesh.primitive_plane_add(size=1, location=place, rotation=turn)
    thing = bpy.context.object
    thing.scale = (*size, 1)
    thing.data.materials.append(material)
    thing.visible_shadow = False
    return thing


def lamp(kind, place, color, power, size=0.5, target=None, **settings):
    data = bpy.data.lights.new("lamp", kind)
    data.color, data.energy = rgb(color)[:3], power
    if kind == "AREA":
        data.size = size
    elif kind == "SUN":
        data.angle = size
    else:
        data.shadow_soft_size = size
    for key, value in settings.items():
        setattr(data, key, value)
    thing = bpy.data.objects.new("lamp", data)
    thing.location = place
    if target is not None:
        thing.rotation_euler = (Vector(target) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(thing)
    return thing


def camera(place, target, lens, shift=(0, 0)):
    data = bpy.data.cameras.new("camera")
    data.lens, data.shift_x, data.shift_y, data.clip_end = lens, shift[0], shift[1], 500
    thing = bpy.data.objects.new("camera", data)
    thing.location = place
    thing.rotation_euler = (Vector(target) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(thing)
    bpy.context.scene.camera = thing


def sky(low, high, stars=0.0, glow=None, strength=1.0):
    """A gradient behind the scene, with stars and a band of light."""
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    n = Nodes.__new__(Nodes)
    n.tree = world.node_tree
    n.tree.nodes.clear()
    direction = n.add("TexCoord").outputs["Generated"]
    up = n.add("SeparateXYZ", {0: direction}).outputs[2]
    color = n.ramp(n.add("MapRange", {"Value": up, "From Min": -0.02, "From Max": 0.42}).outputs[0], (0.0, low), (1.0, high)).outputs[0]
    if glow:
        wave = n.add("TexNoise", {"Vector": n.add("Mapping", {"Vector": direction, "Scale": (2.2, 2.2, 7.0)}).outputs[0], "Scale": 1.4, "Detail": 7.0, "Distortion": 0.9}).outputs[0]
        band = n.ramp(wave, (0.46, "#000000"), (0.72, glow)).outputs[0]
        color = n.mix(1.0, color, band, "ADD")
    if stars:
        dots = n.add("TexVoronoi", {"Vector": direction, "Scale": 150.0}).outputs["Distance"]
        dots = n.add("MapRange", {"Value": dots, "From Min": 0.09, "From Max": 0.02, "To Max": stars}).outputs[0]
        some = n.add("TexNoise", {"Vector": direction, "Scale": 38.0}).outputs[0]
        dots = n.math("MULTIPLY", dots, n.add("MapRange", {"Value": some, "From Min": 0.5, "From Max": 0.68}).outputs[0])
        color = n.mix(1.0, color, n.add("CombineColor", {0: dots, 1: dots, 2: dots}).outputs[0], "ADD")
    shader = n.add("Background", {"Color": color, "Strength": strength}).outputs[0]
    n.tree.links.new(shader, n.tree.nodes.new("ShaderNodeOutputWorld").inputs["Surface"])
    bpy.context.scene.world = world


def sparks(center, spread, count, material, seed=1, size=(0.008, 0.024)):
    pick = random.Random(seed)
    for _ in range(count):
        place = [c + pick.gauss(0, s) for c, s in zip(center, spread)]
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=pick.uniform(*size), location=place)
        bpy.context.object.data.materials.append(material)


def pine(place, height, bark, needles, seed):
    pick = random.Random(seed)
    tube([(place[0], place[1], place[2]), (place[0], place[1], place[2] + height)], [height * 0.022, height * 0.004], bark)
    points, faces, layers = [], [], 15
    for layer in range(layers):
        t = layer / layers
        z, wide = place[2] + height * (0.14 + 0.84 * t), height * 0.2 * (1 - t) ** 0.85 + height * 0.012
        branches = 15 if t < 0.7 else 9
        for k in range(branches):
            angle = 2 * math.pi * (k + pick.random() * 0.7) / branches + layer
            long = wide * pick.uniform(0.75, 1.2)
            out, side = Vector((math.cos(angle), math.sin(angle), 0)), Vector((-math.sin(angle), math.cos(angle), 0))
            root = Vector((place[0], place[1], z))
            steps, start = 5, len(points)
            for s in range(steps + 1):
                u = s / steps
                middle = root + out * long * u - Vector((0, 0, long * 0.42 * u ** 1.4))
                half = long * 0.2 * math.sin(math.pi * (0.12 + 0.88 * u)) * (1 if s % 2 else 0.66)
                droop = Vector((0, 0, -half * 0.55))
                points += [middle - side * half + droop, middle + Vector((0, 0, half * 0.15)), middle + side * half + droop]
            for s in range(steps):
                a = start + s * 3
                faces += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
    mesh("pine", points, faces, needles, smooth=False)


def flame(place, height, wide, seed, strength=2.0):
    """Tongues of fire: thin at the rim, white at the heart."""
    n = Nodes("flame")
    t = n.add("SeparateXYZ", {0: n.add("TexCoord").outputs["Generated"]}).outputs[2]
    color = n.ramp(t, (0.0, "#ffe060"), (0.3, "#ffb400"), (0.65, "#ff7800"), (1.0, "#d03800")).outputs[0]
    facing = n.add("LayerWeight", {"Blend": 0.35}).outputs["Facing"]
    solid = n.math("MULTIPLY", n.math("SUBTRACT", 1.0, n.math("POWER", facing, 1.2)), n.add("MapRange", {"Value": t, "From Min": 1.0, "From Max": 0.45, "To Min": 0.15}).outputs[0])
    glow = n.add("Emission", {"Color": color, "Strength": strength}).outputs[0]
    shader = n.add("MixShader", {0: solid, 1: n.add("BsdfTransparent").outputs[0], 2: glow}).outputs[0]
    n.tree.links.new(shader, n.add("OutputMaterial").inputs["Surface"])
    pick = random.Random(seed)
    for k in range(9):
        tall = height * (1 if k == 0 else pick.uniform(0.35, 0.8))
        angle, away = pick.uniform(0, 6.3), 0 if k == 0 else wide * pick.uniform(0.3, 0.75)
        bend, phase = pick.uniform(-0.16, 0.16), pick.uniform(0, 6)
        profile = [(wide * 0.55 * (tall / height) ** 0.5 * math.sin(math.pi * min(1, (s / 30) ** 0.62)) * (1 - s / 30) ** 0.35 + 0.001, tall * s / 30) for s in range(31)]
        tongue = turned(profile, n.material, around=20)
        for vertex in tongue.data.vertices:
            u = vertex.co.z / tall
            vertex.co.x += tall * (bend * u ** 1.5 + 0.07 * u * math.sin(6 * u + phase))
            vertex.co.y += tall * 0.05 * u * math.sin(7 * u + phase * 2)
        tongue.location = (place[0] + away * math.cos(angle), place[1] + away * math.sin(angle), place[2])
        tongue.visible_shadow = False


def brazier(place, metal, seed, power):
    x, y, z = place
    turned(smooth_profile([(0.0, 0), (0.42, 0), (0.42, 0.08), (0.12, 0.2), (0.08, 0.9), (0.1, 1.35), (0.34, 1.5), (0.52, 1.75), (0.55, 1.85), (0.48, 1.84), (0.0, 1.62)]), metal, place)
    flame((x, y, z + 1.68), 1.05, 0.36, seed)
    lamp("POINT", (x, y - 0.1, z + 2.35), "#ff8a30", power, 0.25)
    sparks((x, y, z + 2.9), (0.2, 0.2, 0.4), 14, light_material("spark", "#ffa020", 3), seed, (0.005, 0.012))


def cloth(width, height, place, material, turn=0.0, waves=3.0, depth=0.07, tail=0.18, sway=0.0):
    """A hanging banner with a swallow tail; its UV map carries the emblem."""
    points, faces, across, down = [], [], 40, 60
    for j in range(down + 1):
        v = j / down
        for i in range(across + 1):
            u = i / across
            drop = height * v * (1 - tail * (1 - abs(2 * u - 1)))
            fold = depth * width * math.sin(u * waves * 2 * math.pi + v * 2.2) * (0.35 + v)
            points.append(((u - 0.5) * width + sway * v * v, fold - sway * 0.3 * v, -drop))
    for j in range(down):
        for i in range(across):
            a = j * (across + 1) + i
            faces.append((a, a + across + 1, a + across + 2, a + 1))
    thing = mesh("cloth", points, faces, material)
    layer = thing.data.uv_layers.new(name="UV")
    for loop in thing.data.loops:
        j, i = divmod(loop.vertex_index, across + 1)
        layer.data[loop.index].uv = (i / across, 1 + points[loop.vertex_index][2] / height)
    thing.location, thing.rotation_euler = place, (0, 0, turn)
    return thing


def banner_material(name, dark, light, border="#d8a64a", ratio=1.6, glow=0.0):
    """Cloth with a golden hem and the emblem of the app."""
    n = Nodes(name)
    uv = n.add("UVMap").outputs[0]
    place = n.add("SeparateXYZ", {0: uv})
    weave = n.add("TexNoise", {"Vector": n.add("TexCoord").outputs["Object"], "Scale": 9.0, "Detail": 8.0}).outputs[0]
    color = n.ramp(weave, (0.3, dark), (0.7, light)).outputs[0]
    side = n.math("ABSOLUTE", n.math("SUBTRACT", place.outputs[0], 0.5))
    hem = n.math("MULTIPLY", n.math("GREATER_THAN", side, 0.42), n.math("LESS_THAN", side, 0.465))
    color = n.mix(hem, color, rgb(border))
    square = n.add("Mapping", {"Vector": uv, "Location": (-0.14, 0.5 - 0.56 * ratio / 0.72 * 0.72, 0), "Scale": (1.28, 1.28 * ratio, 1)}).outputs[0]
    picture = n.add("TexImage", {"Vector": square}, extension="CLIP")
    picture.image = bpy.data.images.load(str(EMBLEM), check_existing=True)
    color = n.mix(picture.outputs["Alpha"], color, picture.outputs["Color"])
    normal = n.add("Bump", {"Height": weave, "Strength": 0.25, "Distance": 0.02}).outputs[0]
    inputs = {"Base Color": color, "Roughness": 0.85, "Normal": normal}
    if glow:
        inputs |= {"Emission Color": color, "Emission Strength": glow}
    return n.finish(n.add("BsdfPrincipled", inputs).outputs[0])


# ---- the scenes ------------------------------------------------------------

def camp():
    FOG.update(color="#17394a", near=20, far=80, most=0.92, top=9)
    sky("#1c4a52", "#050b1c", stars=2.2, glow="#0f6a55", strength=1.0)
    snow = surface("snow", "#5f7486", "#93a9b8", scale=0.9, rough=0.75, bump=0.5, worn=0.1)
    rock = surface("rock", "#1d2529", "#4b5960", scale=1.4, bump=0.9, edge="#8fa7b0")
    bark = surface("bark", "#1c120c", "#4a3221", scale=5, bump=0.9, stretch=(1, 1, 0.2), edge="#8a6642")
    needles = surface("needles", "#071a17", "#16423a", scale=2, bump=0.2, worn=0.0)
    hide = surface("hide", "#5a3520", "#c08a58", scale=1.9, rough=0.8, bump=0.5, edge="#e8bb80", glow=("#5a1a04", "#ff8a2a", 0.16))
    trim = surface("trim", "#1a5138", "#2f8a5e", scale=4, rough=0.8, bump=0.3, edge="#9fe0bd")
    gold = surface("gold", "#8a5a1a", "#e0ab4c", scale=6, rough=0.32, metal=1.0, bump=0.2, edge="#ffe6a8")

    def land(x, y):
        flat = min(1, max(0, (Vector((x, y - 1)).length - 4.5) / 8))
        low = 0.05 * noise.noise(Vector((x * 1.1, y * 1.1, 0))) + 0.02 * noise.noise(Vector((x * 4, y * 4, 2)))
        return low + flat * (0.8 * noise.noise(Vector((x * 0.13, y * 0.13, 5))) + 0.35) * (1.4 if y > 0 else 0.35)

    ground(land, snow)
    peak = surface("peak", "#24323c", "#8296a5", scale=0.16, rough=0.9, bump=1.0, edge="#d5e6ee", worn=0.5)
    ridge(62, 2.0, 17, peak, 3)
    ridge(44, 0.5, 8, peak, 11, rough=0.09)

    def tent(x, y, radius, height, turn, seed):
        pick = random.Random(seed)
        points, faces, around, up = [], [], 96, 40
        for j in range(up + 1):
            t = j / up
            for k in range(around + 1):
                # The opening stays between the two edges of the hide.
                angle = 0.24 * (1 - t) ** 1.3 + (2 * math.pi - 0.48 * (1 - t) ** 1.3) * k / around
                rib = abs(math.sin(angle * 5))
                r = radius * ((1 - t) ** 0.93 * (0.93 + 0.075 * (1 - rib)) + 0.055)
                r += radius * 0.03 * noise.noise(Vector((math.cos(angle) * 2, math.sin(angle) * 2, t * 4 + seed)))
                points.append((r * math.cos(angle), r * math.sin(angle), height * t))
        wide = around + 1
        for j in range(up):
            faces += [(j * wide + k, j * wide + k + 1, (j + 1) * wide + k + 1, (j + 1) * wide + k) for k in range(around)]
        body = mesh("tent", points, faces, hide)
        modifier(body, "SOLIDIFY", thickness=0.05)
        z = land(x, y) - 0.05
        parts = [body]
        for low, high in ((0.15, 0.225), (0.62, 0.68)):
            points, faces = [], []
            for k in range(around + 1):
                for t in (low, high):
                    angle = 0.24 * (1 - t) ** 1.3 + (2 * math.pi - 0.48 * (1 - t) ** 1.3) * k / around
                    r = radius * ((1 - t) ** 0.93 * (0.93 + 0.075 * (1 - abs(math.sin(angle * 5)))) + 0.062) + 0.035
                    points.append((r * math.cos(angle), r * math.sin(angle), height * t))
            faces = [(2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1) for k in range(around)]
            parts.append(modifier(mesh("trim", points, faces, trim), "SOLIDIFY", thickness=0.03))
        for k in range(10):
            angle = 2 * math.pi * k / 10 + 0.31
            lean = pick.uniform(0.9, 1.25)
            foot = Vector((math.cos(angle) * radius * 0.86, math.sin(angle) * radius * 0.86, 0))
            tip = Vector((-math.cos(angle) * radius * 0.23 * lean, -math.sin(angle) * radius * 0.23 * lean, height * (1.2 + 0.07 * lean)))
            parts.append(tube([foot, foot.lerp(tip, 0.5), tip], [0.05, 0.045, 0.028], bark))
        ring = [(radius * 0.1 * math.cos(a / 4), radius * 0.1 * math.sin(a / 4), height * (0.965 + a * 0.0006)) for a in range(76)]
        parts.append(tube(ring, 0.028, gold))
        for part in parts:
            part.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ part.matrix_world
        lamp("POINT", (x, y, z + height * 0.3), "#ff9238", radius * 95, 0.25)

    tent(-3.4, 1.6, 1.55, 3.1, -0.75, 1)
    tent(3.6, 1.9, 1.7, 3.4, -2.3, 2)
    tent(7.6, 6.5, 1.6, 3.2, -2.4, 3)
    tent(-7.4, 7.5, 1.5, 3.0, -0.9, 4)

    # The fire, on crossed logs in a ring of stones.
    pick = random.Random(4)
    for k in range(13):
        angle = 2 * math.pi * k / 13
        boulder((0.17, 0.15, 0.13), (0.78 * math.cos(angle), 0.78 * math.sin(angle), 0.07), rock, k + 1)
    ember = surface("ember", "#140a06", "#3a1a0c", scale=6, bump=0.9, glow=("#200400", "#ff5a10", 3.5))
    for k in range(7):
        angle = 2 * math.pi * k / 7 + pick.uniform(-0.2, 0.2)
        tube([(0.68 * math.cos(angle), 0.68 * math.sin(angle), 0.06), (-0.06 * math.cos(angle), -0.06 * math.sin(angle), 0.5)], [0.085, 0.07], ember if k % 2 else bark)
    flame((0, 0, 0.12), 1.65, 0.42, 8)
    lamp("POINT", (0, -0.1, 0.95), "#ff8a2c", 620, 0.35)
    lamp("POINT", (0, -0.6, 0.5), "#ff6a1c", 120, 0.2)
    sparks((0.15, 0, 2.0), (0.45, 0.4, 0.75), 60, light_material("spark", "#ffa020", 3), size=(0.005, 0.013))

    # The banner behind the fire.
    x, y = 0.95, 1.9
    tube([(x, y, 0), (x, y, 4.05)], 0.055, bark)
    tube([(x - 0.72, y - 0.05, 3.72), (x + 0.72, y - 0.05, 3.72)], 0.04, gold)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.11, location=(x, y, 4.12))
    bpy.context.object.data.materials.append(gold)
    cloth(1.2, 2.05, (x, y - 0.12, 3.7), banner_material("banner", "#0d3b29", "#1c6a48", ratio=1.7, glow=0.12), depth=0.05)

    for index, (px, py, tall) in enumerate([(-10.5, 6, 6.8), (-12.6, 9, 8.5), (-6.2, 11.5, 7.2), (-2.6, 13.5, 6.4), (2.2, 14, 7.6), (5.2, 12.5, 6.2),
                                            (10.8, 7.4, 7.6), (12.6, 4.6, 6.6), (14.2, 10, 9), (-15.5, 6, 7.5), (-18, 11, 9), (17.5, 7, 8), (-21, 8, 8), (-25, 12, 9.5),
                                            (8.6, 14, 8), (-13.5, 15, 9), (-9.5, 16, 8), (20, 13, 9.5), (-30, 13, 9)]):
        pine((px, py, land(px, py) - 0.1), tall, bark, needles, index)
    for k, (px, py, size) in enumerate([(-5.9, 0.2, 0.42), (6.1, 0.3, 0.5), (-1.9, -0.9, 0.2), (2.0, -1.1, 0.24), (-9.2, 3.4, 0.9), (9.8, 3.2, 0.95), (-12.5, 1.5, 0.7), (-17, 2.4, 1.0)]):
        boulder((size, size * 0.85, size * 0.7), (px, py, land(px, py) + size * 0.15), rock, k + 30)
    # Logs to sit on.
    for px, py, turn in ((-1.75, -0.35, 1.2), (1.8, -0.3, 1.95)):
        along = Vector((math.cos(turn), math.sin(turn), 0)) * 0.7
        tube([Vector((px, py, 0.17)) - along, Vector((px, py, 0.17)) + along], 0.17, bark)
    lamp("SUN", (0, 0, 20), "#8fd8d8", 0.9, 0.05, target=(9, 14, 0))
    for y, strength in ((8, 0.10), (13, 0.16)):
        sheet((60, 4.2), (0, y, 1.3), veil("mist", "#3f8f96", strength, along="both"))
    camera((0.4, -19, 1.9), (0.4, 0, 2.05), 33, (-0.215, 0.0))
    return {"exposure": 0.15, "bloom": 0.55}


def ruins(stones, runes, pick):
    """The gate: a ring of carved blocks around the light, on its steps."""
    radius, blocks = 2.25, 22
    for k in range(blocks):
        angle = 2 * math.pi * k / blocks + math.pi / blocks
        deep = 0.86 if k % 2 else 0.74
        place = (math.cos(angle) * (radius + 0.02 * (k % 3)), pick.uniform(-0.03, 0.03), 2.75 + math.sin(angle) * radius)
        stone((0.68, deep, 0.62), place, stones, k + 1, (0, -angle, 0), 0.1)
        if k % 2 == 0:
            x, z = math.cos(angle) * radius, 2.75 + math.sin(angle) * radius
            sign = [[(-1, -1), (0, 1), (1, -1)], [(-0.8, 1), (0.8, 0.2), (-0.8, -0.3), (0.8, -1)], [(0, -1), (0, 1), (0.9, 0.2)], [(-0.9, 0), (0, 1), (0.9, 0), (0, -1), (-0.9, 0)]][k // 2 % 4]
            turn = angle - math.pi / 2
            line = [(x + 0.13 * (a * math.cos(turn) - b * math.sin(turn)), -0.41, z + 0.13 * (a * math.sin(turn) + b * math.cos(turn))) for a, b in sign]
            tube(line, 0.022, runes)
    for step in range(4):
        wide = 6.4 - step * 0.85
        for part in range(5):
            stone((wide / 5 - 0.015, 3.0 - step * 0.5, 0.17), ((part - 2) * wide / 5, -0.15 + step * 0.12, 0.09 + step * 0.165), stones, 40 + step * 5 + part, rough=0.09)


def energy(radius):
    """The surface of the portal: light drawn into a whirl."""
    n = Nodes("energy")
    place = n.add("TexCoord").outputs["Object"]
    far = n.math("DIVIDE", n.add("VectorMath", {0: place}, operation="LENGTH").outputs["Value"], radius)
    turned_place = n.add("VectorRotate", {"Vector": place, "Axis": (0, 0, 1), "Angle": n.math("MULTIPLY", n.math("POWER", n.math("SUBTRACT", 1.0, far), 1.4), 7.5)}, rotation_type="AXIS_ANGLE").outputs[0]
    broad = n.add("TexNoise", {"Vector": turned_place, "Scale": 1.25, "Detail": 9.0, "Roughness": 0.6, "Distortion": 0.8}).outputs[0]
    fine = n.add("TexNoise", {"Vector": turned_place, "Scale": 4.5, "Detail": 7.0, "Roughness": 0.65, "Distortion": 1.6}).outputs[0]
    veins = n.math("SUBTRACT", 1.0, n.math("MULTIPLY", n.math("ABSOLUTE", n.math("SUBTRACT", fine, 0.5)), 9.0))
    veins = n.math("POWER", n.math("MAXIMUM", veins, 0.0), 2.0)
    heart = n.math("POWER", n.math("SUBTRACT", 1.0, n.math("MINIMUM", far, 1.0)), 2.6)
    rim = n.math("POWER", n.math("MINIMUM", far, 1.0), 9.0)
    value = n.math("ADD", n.math("MULTIPLY", n.add("MapRange", {"Value": broad, "From Min": 0.34, "From Max": 0.72}).outputs[0], 0.62), n.math("MULTIPLY", veins, 0.3))
    value = n.math("ADD", value, n.math("ADD", n.math("MULTIPLY", heart, 0.75), n.math("MULTIPLY", rim, 0.4)))
    color = n.ramp(n.math("MULTIPLY", value, 0.72), (0.0, "#01140f"), (0.28, "#04573f"), (0.52, "#12b57c"), (0.76, "#7df5b8"), (1.0, "#f2ffe6")).outputs[0]
    strength = n.math("ADD", 0.5, n.math("MULTIPLY", n.math("POWER", value, 2.0), 3.0))
    shader = n.add("Emission", {"Color": color, "Strength": strength}).outputs[0]
    n.tree.links.new(shader, n.add("OutputMaterial").inputs["Surface"])
    return n.material


def portal(wide=False):
    FOG.update(color="#0d3b3c", near=21, far=62, most=0.93, top=11)
    sky("#12494a", "#030a14", stars=1.6, glow="#0c5a4c", strength=0.9)
    pick = random.Random(7)
    stones = surface("stones", "#2a3436", "#66757a", scale=1.9, bump=0.9, edge="#c3d6d4", worn=0.55)
    mossy = surface("mossy", "#1c2a26", "#50645a", scale=1.3, bump=0.9, edge="#a7c7b5", worn=0.45)
    runes = light_material("runes", "#5dffc0", 7)
    earth = surface("earth", "#101a18", "#33443c", scale=1.1, rough=0.55, bump=0.9, worn=0.15)
    grass = surface("grass", "#0b2a1e", "#2f7050", scale=3, bump=0.1, worn=0)

    def land(x, y):
        flat = min(1, max(0, (Vector((x * 0.8, y)).length - 3.5) / 6))
        low = 0.07 * noise.noise(Vector((x * 0.9, y * 0.9, 1))) + 0.03 * noise.noise(Vector((x * 3.4, y * 3.4, 2)))
        return low + flat * (0.7 * noise.noise(Vector((x * 0.16, y * 0.16, 9))) + 0.2) * (1.5 if y > 0 else 0.4)

    ground(land, earth)
    ridge(58, 1.0, 19, mossy, 21, rough=0.07)
    ridge(38, 0.0, 9, mossy, 5, rough=0.1)
    ruins(stones, runes, pick)
    bpy.ops.mesh.primitive_circle_add(vertices=128, radius=2.02, fill_type="NGON", location=(0, 0.02, 2.75), rotation=(math.pi / 2, 0, 0))
    bpy.context.object.data.materials.append(energy(2.02))
    lamp("AREA", (0, -0.35, 2.75), "#38f0a4", 420, 3.4, target=(0, -10, 1.6), shape="DISK")
    lamp("AREA", (0, 0.4, 2.75), "#38f0a4", 260, 3.4, target=(0, 10, 2.5), shape="DISK")
    # Pillars, whole and broken.
    for index, (x, y, tall, lean) in enumerate([(-4.3, 0.3, 4.3, 0.02), (4.35, 0.4, 5.0, -0.03), (-6.9, 2.6, 3.0, 0.05), (7.0, 2.8, 5.6, 0.02), (-9.6, 5.4, 5.4, -0.04), (10.0, 6.2, 3.8, 0.05), (-13.6, 6.5, 4.4, 0.03), (-18, 9, 6, -0.02), (14.5, 9.5, 6, 0.02)]):
        z, left, block = land(x, y), tall, 0
        stone((1.35, 1.35, 0.4), (x, y, z + 0.15), stones, 90 + index, rough=0.1)
        while left > 0:
            part = min(left, pick.uniform(0.75, 1.15))
            stone((0.92, 0.92, part), (x + lean * block, y, z + 0.33 + (tall - left) + part / 2), stones if block % 2 else mossy, 120 + index * 9 + block, (0, lean, pick.uniform(-0.05, 0.05)), 0.1)
            left, block = left - part, block + 1
        if index in (1, 3, 4, 7):
            stone((1.3, 1.3, 0.36), (x + lean * block, y, z + 0.5 + tall), stones, 200 + index, (0, lean, 0.03), 0.1)
        if index < 2:
            for line in ([(-0.17, 1.55), (0, 1.8), (0.17, 1.55)], [(0, 1.8), (0, 2.6)], [(-0.17, 2.3), (0, 2.05), (0.17, 2.3)]):
                tube([(x + lean + a, y - 0.51, z + b) for a, b in line], 0.024, runes)
    for k in range(30):
        x, y = pick.uniform(-17, 13), pick.uniform(-3.2, 8)
        if abs(x) < 3.7 and y < 2.5:
            x = math.copysign(3.9 + pick.random() * 2, x)
        size = pick.uniform(0.12, 0.55)
        boulder((size * 1.2, size, size * 0.75), (x, y, land(x, y) + size * 0.1), mossy if k % 2 else stones, k)
    # Two fires at the foot of the steps.
    bronze = surface("bronze", "#5a3714", "#b07a34", scale=5, rough=0.4, metal=1.0, bump=0.25, edge="#ffd890")
    for x in (-3.55, 3.55):
        brazier((x, -1.7, land(x, -1.7)), bronze, int(x * 10) + 77, 170)
    # Pieces of the ruins held up by the light.
    for k in range(16):
        angle, far = pick.uniform(0.1, math.pi - 0.1), pick.uniform(3.1, 4.6)
        size = pick.uniform(0.1, 0.3)
        stone((size * 1.3, size, size), (math.cos(angle) * far, pick.uniform(-0.6, 0.9), 2.75 + math.sin(angle) * far * 0.74), stones, 300 + k, (pick.random() * 3, pick.random() * 3, 0), 0.2, cuts=8)
    points, faces = [], []
    for _ in range(5200):
        x, y = pick.uniform(-16, 12), pick.uniform(-6.5, 7)
        if abs(x) < 3.3 and -1.8 < y < 1.6 or noise.noise(Vector((x * 0.55, y * 0.55, 3))) < -0.02:
            continue
        tall, angle, bend, z = pick.uniform(0.1, 0.34), pick.uniform(0, 6.3), pick.uniform(0.03, 0.15), land(x, y) - 0.02
        side, out, start = Vector((math.cos(angle), math.sin(angle), 0)) * 0.014, Vector((-math.sin(angle), math.cos(angle), 0)) * bend, len(points)
        root = Vector((x, y, z))
        points += [root - side, root + side, root + out * 0.4 + side * 0.7 + Vector((0, 0, tall * 0.6)), root + out * 0.4 - side * 0.7 + Vector((0, 0, tall * 0.6)), root + out + Vector((0, 0, tall))]
        faces += [(start, start + 1, start + 2, start + 3), (start + 3, start + 2, start + 4)]
    mesh("grass", points, faces, grass, smooth=False)
    sparks((0, -0.6, 2.7), (1.9, 0.8, 1.3), 90, light_material("mote", "#5dffc0", 2.5), 5, (0.007, 0.021))
    lamp("SUN", (0, 0, 20), "#7fc6d8", 1.0, 0.05, target=(8, 12, 0))
    lamp("AREA", (-5, -9, 6), "#8fd0c8", 900, 5, target=(0, 0, 2))
    for y, strength in ((3.2, 0.16), (7, 0.2)):
        sheet((50, 3.4), (0, y, 0.9), veil("mist", "#2f9a86", strength, along="both"))
    if wide:
        camera((0, -12.4, 1.7), (0, 0, 2.95), 42, (0, 0))
    else:
        camera((0.6, -22, 2.0), (0, 0, 2.72), 31, (-0.225, 0.0))
    return {"exposure": 0.3, "bloom": 0.7}


def trophy():
    FOG.update(color="#1a2a22", near=16, far=38, most=0.75, top=14)
    sky("#0a1512", "#050908", strength=0.5)
    pick = random.Random(3)
    wall = surface("wall", "#1f2624", "#4d5650", scale=1.7, bump=0.9, edge="#a9b5a4", worn=0.45)
    marble = surface("marble", "#26302c", "#5f6d63", scale=1.5, rough=0.5, bump=0.45, edge="#d0d8c2", worn=0.5)
    gold = surface("gold", "#a8701f", "#f0bd58", scale=2.4, rough=0.24, metal=1.0, bump=0.09, edge="#fff0c0", worn=0.5)
    old = surface("old", "#6b4213", "#c78f38", scale=5, rough=0.36, metal=1.0, bump=0.25, edge="#ffe0a0", worn=0.5)
    n = Nodes("gem")
    gem = n.finish(n.add("BsdfPrincipled", {"Base Color": rgb("#047a44"), "Roughness": 0.08, "Coat Weight": 1.0, "Emission Color": rgb("#1dff9a"), "Emission Strength": 0.04}).outputs[0])
    n = Nodes("scales")
    cells = n.add("TexVoronoi", {"Vector": n.add("TexCoord").outputs["Object"], "Scale": 15.0}, feature="DISTANCE_TO_EDGE").outputs["Distance"]
    shine = n.ramp(cells, (0.0, "#02160d"), (0.12, "#0f7a4a"), (0.6, "#35d28a")).outputs[0]
    skin = n.finish(n.add("BsdfPrincipled", {"Base Color": shine, "Roughness": 0.25, "Metallic": 0.55, "Coat Weight": 0.6, "Normal": n.add("Bump", {"Height": n.math("MINIMUM", cells, 0.25), "Strength": 0.8, "Distance": 0.05}).outputs[0]}).outputs[0])

    # The hall: floor, wall of blocks, columns and arches.
    for i in range(-13, 9):
        for j in range(-4, 5):
            stone((1.48, 1.48, 0.2), (i * 1.5 + (0.75 if j % 2 else 0), j * 1.5, -0.1), marble, i * 11 + j, rough=0.03, cuts=8)
    for row in range(9):
        for i in range(-12, 8):
            stone((1.95, 0.6, 0.93), (i * 2 + (1 if row % 2 else 0), 7.4 + pick.uniform(-0.05, 0.05), 0.47 + row * 0.95), wall, row * 31 + i, rough=0.08, cuts=8)
    for x in (-13.6, -8.6, -3.6, 3.6, 8.6):
        turned(smooth_profile([(0.95, 0), (0.95, 0.35), (0.72, 0.5), (0.66, 0.75), (0.6, 3), (0.58, 6), (0.75, 6.3), (0.95, 6.5), (0.95, 7)]), marble, (x, 5.2, 0))
        turned(smooth_profile([(0.7, 0.6), (0.76, 0.66), (0.7, 0.74)]), old, (x, 5.2, 0))
    cloths = banner_material("hall banner", "#0c3626", "#1a6144", ratio=1.9, glow=0.05)
    for x in (-11.1, -6.1, 0, 6.1):
        tube([(x - 1.0, 6.7, 6.3), (x + 1.0, 6.7, 6.3)], 0.055, old)
        cloth(1.7, 3.9, (x, 6.65, 6.28), cloths, depth=0.045, waves=2.5)

    # The pedestal and the cup.
    for size, z in (((3.5, 2.6, 0.32), 0.16), ((2.7, 2.0, 0.3), 0.46), ((1.75, 1.45, 0.72), 0.96)):
        stone(size, (0, 0, z), marble, int(z * 100), rough=0.03, cuts=24)
    stone((1.95, 1.62, 0.16), (0, 0, 1.38), marble, 77, rough=0.03, cuts=24)
    for size, z in (((1.79, 1.49, 0.07), 0.72), ((1.79, 1.49, 0.07), 1.22)):
        stone(size, (0, 0, z), old, int(z * 90), rough=0.02, cuts=24)
    top = 1.46
    cup = [(0.0, 0.0), (0.6, 0.0), (0.62, 0.05), (0.58, 0.11), (0.44, 0.16), (0.28, 0.26), (0.15, 0.42), (0.12, 0.52), (0.19, 0.58), (0.21, 0.63), (0.15, 0.7), (0.13, 0.78), (0.3, 0.92), (0.55, 1.12),
           (0.71, 1.42), (0.75, 1.74), (0.76, 1.92), (0.82, 1.99), (0.83, 2.03), (0.78, 2.04), (0.72, 1.94), (0.69, 1.6), (0.5, 1.2), (0.0, 1.05)]
    turned(smooth_profile(cup), gold, (0, 0, top), 160, "cup")
    turned(smooth_profile([(0.735, 1.5), (0.785, 1.53), (0.785, 1.6), (0.75, 1.63)]), old, (0, 0, top), 160)
    turned(smooth_profile([(0.76, 1.8), (0.795, 1.82), (0.77, 1.85)]), old, (0, 0, top), 160)
    for side in (-1, 1):
        handle = []
        for s in range(61):
            t = s / 60
            angle = math.radians(118 - 262 * t)
            grow = 0.42 * (1 - 0.25 * t)
            handle.append((side * (0.98 + grow * 0.82 * math.cos(angle)), 0, top + 1.5 + grow * math.sin(angle)))
        tube(handle, [0.052 + 0.024 * math.sin(math.pi * s / 60) for s in range(61)], gold)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.075, location=(side * 1.33, 0, top + 1.62))
        bpy.context.object.data.materials.append(old)
    for k in range(12):
        angle = 2 * math.pi * k / 12 + math.pi / 2
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1 if k % 3 else 2, radius=0.062 if k % 3 else 0.1, location=(0.77 * math.cos(angle), 0.77 * math.sin(angle), top + 1.7))
        bpy.context.object.data.materials.append(gem)
    # The viper around the stem, its head raised in front of the cup.
    body, thick, count = [], [], 240
    for s in range(count):
        t = s / (count - 1)
        angle = 0.85 + t * 2 * math.pi * 2.6
        far = 0.98 - 0.62 * min(1, t * 1.25) ** 0.9 + max(0, t - 0.78) * 2.0
        body.append((far * math.cos(angle), far * math.sin(angle) * 0.9, top + 0.09 + 0.98 * t ** 1.9))
        thick.append(0.022 + 0.092 * math.sin(math.pi * min(1, t * 0.8 + 0.06)) ** 0.8)
    tube(body, thick, skin, resolution=10)
    end, before = Vector(body[-1]), Vector(body[-9])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=1, location=end)
    head = bpy.context.object
    for vertex in head.data.vertices:
        p = vertex.co
        broad = 0.125 * (1 - 0.42 * max(0, p.x)) * (1 + 0.22 * math.exp(-((p.x + 0.35) / 0.35) ** 2))
        vertex.co = (p.x * 0.27, p.y * broad * 1.3, p.z * 0.11 * (1 - 0.3 * max(0, p.x)))
    head.rotation_euler = (end - before).to_track_quat("X", "Z").to_euler()
    head.data.shade_smooth()
    head.data.materials.append(skin)
    for side in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.022, location=head.matrix_world @ Vector((0, 0, 0)))
        eye = bpy.context.object
        eye.location = end + head.rotation_euler.to_matrix() @ Vector((0.11, side * 0.105, 0.06))
        eye.data.materials.append(light_material("eye", "#ffd24a", 5))

    # Coins and gems around the pedestal.
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.105, depth=0.024)
    coin = bpy.context.object
    modifier(coin, "BEVEL", width=0.006, segments=2)
    coin.data.materials.append(old)
    coin.location = (0, 0, -5)
    for k in range(620):
        side = pick.choice((-1, 1))
        away = abs(pick.gauss(0, 0.62))
        x, y = side * (1.95 + pick.gauss(0, 0.5)), -1.0 + pick.gauss(0, 0.5)
        pile = max(0.0, 0.62 - 0.62 * math.hypot(abs(x) - 1.95, y + 1.0))
        copy = bpy.data.objects.new("coin", coin.data)
        modifier(copy, "BEVEL", width=0.006, segments=2)
        copy.location = (x, y, 0.02 + pile * pick.uniform(0.55, 1.0) + away * 0)
        tilt = 0.75 if pile > 0.05 else 0.06
        copy.rotation_euler = (pick.gauss(0, tilt), pick.gauss(0, tilt), 0)
        bpy.context.collection.objects.link(copy)
    for k in range(16):
        x = pick.choice((-1, 1)) * (1.95 + pick.gauss(0, 0.45))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=pick.uniform(0.05, 0.1), location=(x, -1.2 + pick.gauss(0, 0.35), 0.12 + max(0, 0.5 - abs(abs(x) - 1.95) * 0.8)))
        bpy.context.object.data.materials.append(gem)

    # Braziers at the sides and light from above.
    for x, y in ((-3.5, 0.9), (3.5, 0.9), (-8.6, 2.8)):
        brazier((x, y, 0), old, int(x * 10) + 90, 300)
    lamp("SPOT", (-1.2, -2.6, 8.5), "#fff0c8", 3800, 0.4, target=(0, 0, 2.2), spot_size=0.62, spot_blend=0.7)
    lamp("AREA", (3.2, -4.5, 3.2), "#ffe0b0", 420, 2.5, target=(0, 0, 2.4))
    lamp("AREA", (-3.8, -3.6, 2.6), "#8fe8c4", 260, 2.2, target=(0, 0, 2.4))
    lamp("AREA", (0, 4.0, 5.5), "#5fe8b8", 260, 2.5, target=(0, 0, 2.4))
    for x, turn, strength in ((-0.6, 0.12, 0.3), (0.7, -0.1, 0.22)):
        sheet((1.7, 9), (x, 1.6, 4.6), veil("beam", "#ffe9b8", strength, power=1.5), (math.pi / 2, turn, 0))
    sparks((0, -0.4, 2.8), (1.6, 0.8, 1.0), 60, light_material("dust", "#ffd890", 1.6), 9, (0.005, 0.012))
    camera((0.4, -14, 2.5), (0, 0, 2.02), 30, (-0.225, 0.0))
    return {"exposure": 0.45, "bloom": 0.5}


SCENES = {
    "camp": (camp, (1800, 400)),
    "portal": (portal, (1800, 400)),
    "trophy": (trophy, (1800, 400)),
    "portal-wide": (lambda: portal(True), (1920, 1120)),
}


def finish(picture, bloom):
    """A soft halo around what shines, more contrast and dark corners."""
    small = picture.resize((picture.width // 4, picture.height // 4), Image.BILINEAR)
    bright = small.point([max(0, int((v - 150) * 255 / 105)) for v in range(256)] * 3)
    halo = Image.new("RGB", small.size)
    for radius, weight in ((2, 0.5), (7, 0.45), (20, 0.5)):
        halo = ImageChops.add(halo, bright.filter(ImageFilter.GaussianBlur(radius)).point(lambda v, w=weight: int(v * w * bloom * 1.6)))
    picture = ImageChops.screen(picture, halo.resize(picture.size, Image.BICUBIC))
    picture = ImageEnhance.Color(ImageEnhance.Contrast(picture).enhance(1.06)).enhance(1.08)
    return picture.filter(ImageFilter.UnsharpMask(1.2, 45, 2))


def render(name, folder, draft):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    FOG.clear()
    build, (width, height) = SCENES[name]
    look = build()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples = "CPU", 24 if draft else 72
    scene.cycles.use_denoising, scene.cycles.adaptive_threshold = True, 0.05 if draft else 0.015
    scene.cycles.max_bounces, scene.cycles.transparent_max_bounces = 5, 24
    scene.cycles.sample_clamp_indirect = 4
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 50 if draft else 100
    scene.view_settings.view_transform, scene.view_settings.look = "AgX", "AgX - Medium High Contrast"
    scene.view_settings.exposure = look["exposure"]
    with tempfile.TemporaryDirectory() as work:
        scene.render.filepath = str(Path(work) / "render.png")
        bpy.ops.render.render(write_still=True)
        picture = Image.open(scene.render.filepath).convert("RGB")
    finish(picture, look["bloom"]).save(folder / f"{name}.jpg", quality=88, optimize=True)


def main():
    given = sys.argv[1:]
    draft = "--draft" in given
    folder = Path(given[given.index("--draft") + 1]) if draft else IMAGES
    folder.mkdir(parents=True, exist_ok=True)
    names = [name for name in given if name in SCENES]
    for name in names or SCENES:
        render(name, folder, draft)


if __name__ == "__main__":
    main()
