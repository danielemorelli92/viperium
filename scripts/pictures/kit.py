"""Nodes, noise, meshes, light and camera for the pictures of the addon.

Everything is modelled here with Blender as a Python module (`pip install bpy`):
no shape, texture or picture comes from the game or from anyone else.
"""

from __future__ import annotations

import contextlib
import itertools
import math

import bpy
import numpy as np
from mathutils import Matrix, Vector

Socket = bpy.types.NodeSocket
FOG: dict = {}
VIEW: dict = {}


def rgb(color, alpha=1.0):
    """A color as written for the screen, in the linear values of the render."""
    if not isinstance(color, str):
        return (*color[:3], alpha)
    channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels], alpha)


def dice(seed):
    """Chances that are always the same for a seed."""
    return np.random.default_rng(int(abs(seed) * 7 + (seed < 0)))


# ---- noise -----------------------------------------------------------------

_pick = np.random.default_rng(11)
_order = np.tile(_pick.permutation(256), 3)
_slopes = _pick.normal(size=(256, 3))
_slopes /= np.linalg.norm(_slopes, axis=1, keepdims=True)
_chance = _pick.random((256, 4))


def _hash(cell):
    return _order[_order[_order[cell[..., 0] & 255] + (cell[..., 1] & 255)] + (cell[..., 2] & 255)]


def perlin(points):
    points = np.asarray(points, float)
    cell = np.floor(points).astype(int)
    part = points - cell
    ease = part ** 3 * (part * (part * 6 - 15) + 10)
    total = 0.0
    for corner in itertools.product((0, 1), repeat=3):
        weight = np.prod(np.where(corner, ease, 1 - ease), -1)
        total = total + weight * (_slopes[_hash(cell + corner)] * (part - corner)).sum(-1)
    return total * 1.55


def fbm(points, octaves=5, gain=0.5, ridged=False):
    """Noise in many sizes, about -1 to 1; ridged noise makes crests, 0 to 1."""
    points = np.asarray(points, float)
    total, weight, high = 0.0, 0.0, 1.0
    for octave in range(octaves):
        layer = perlin(points * 2.03 ** octave + octave * 17.3)
        total = total + high * ((1 - np.abs(layer)) ** 2 if ridged else layer)
        weight, high = weight + high, high * gain
    return total / weight


def cells(points):
    """Distance to the nearest seed and to the second, and four chances of the nearest."""
    points = np.asarray(points, float)
    base = np.floor(points).astype(int)
    first = np.full(points.shape[:-1], 9.0)
    second, owner = first.copy(), np.zeros(points.shape[:-1], int)
    for step in itertools.product((-1, 0, 1), repeat=3):
        cell = base + step
        code = _hash(cell)
        far = np.linalg.norm(cell + _chance[code][..., :3] - points, axis=-1)
        near = far < first
        second = np.where(near, first, np.minimum(second, far))
        owner, first = np.where(near, code, owner), np.where(near, far, first)
    return first, second, _chance[owner]


# ---- nodes -----------------------------------------------------------------

class Nodes:
    """A material written as expressions."""

    def __init__(self, name="matter", tree=None):
        if tree is None:
            self.material = bpy.data.materials.new(name)
            self.material.use_nodes = True
            tree = self.material.node_tree
        self.tree = tree
        self.tree.nodes.clear()

    def add(self, kind, inputs=None, out=0, **settings):
        node = self.tree.nodes.new("ShaderNode" + kind)
        for key, value in settings.items():
            setattr(node, key, value)
        for key, value in (inputs or {}).items():
            self.put(node.inputs[key], value)
        return node if out is None else node.outputs[out]

    def put(self, socket, value):
        if isinstance(value, Socket):
            self.tree.links.new(value, socket)
        elif value is not None:
            socket.default_value = rgb(value) if isinstance(value, str) else value

    def math(self, operation, *values, clamp=False):
        return self.add("Math", dict(enumerate(values)), operation=operation, use_clamp=clamp)

    def plus(self, *values):
        total = values[0]
        for value in values[1:]:
            total = self.math("ADD", total, value)
        return total

    def times(self, *values):
        total = values[0]
        for value in values[1:]:
            total = self.math("MULTIPLY", total, value)
        return total

    def span(self, value, low, high, start=0.0, stop=1.0, smooth=False):
        return self.add("MapRange", {"Value": value, "From Min": low, "From Max": high, "To Min": start, "To Max": stop},
                        interpolation_type="SMOOTHSTEP" if smooth else "LINEAR")

    def mix(self, amount, a, b, blend="MIX"):
        node = self.add("Mix", out=None, data_type="RGBA", blend_type=blend)
        for name, value in (("Factor_Float", amount), ("A_Color", a), ("B_Color", b)):
            self.put(next(s for s in node.inputs if s.identifier == name), value)
        return next(s for s in node.outputs if s.identifier == "Result_Color")

    def ramp(self, value, *stops):
        node = self.add("ValToRGB", {0: value}, out=None)
        band = node.color_ramp
        while len(band.elements) < len(stops):
            band.elements.new(0.5)
        for element, (place, color) in zip(band.elements, stops):
            element.position, element.color = place, rgb(color)
        return node.outputs[0]

    def noise(self, place, scale, detail=5.0, rough=0.55, warp=0.0):
        return self.add("TexNoise", {"Vector": place, "Scale": scale, "Detail": detail, "Roughness": rough, "Distortion": warp})

    def flat(self, place=None):
        """Coordinates laid on the side of a block that a point is on."""
        coordinates = self.add("TexCoord", out=None)
        x, y, z = self.add("SeparateXYZ", {0: place or coordinates.outputs["Object"]}, out=None).outputs
        a, b, c = [self.math("ABSOLUTE", s) for s in self.add("SeparateXYZ", {0: coordinates.outputs["Normal"]}, out=None).outputs]
        level = self.math("GREATER_THAN", c, self.math("MAXIMUM", self.math("MAXIMUM", a, b), 0.72))
        side = self.math("GREATER_THAN", a, b)
        across = self.plus(self.times(side, y), self.times(self.math("SUBTRACT", 1.0, side), x))
        across = self.plus(self.times(level, x), self.times(self.math("SUBTRACT", 1.0, level), across))
        up = self.plus(self.times(level, y), self.times(self.math("SUBTRACT", 1.0, level), z))
        return self.add("CombineXYZ", {0: across, 1: up, 2: 0.0})

    def shine(self, color, strength):
        return self.add("Emission", {"Color": color, "Strength": strength})

    def finish(self, shader, fog=1.0):
        """The surface behind the air of the scene: by distance, height and side of the light."""
        if FOG and fog:
            place = self.add("NewGeometry", out=None).outputs
            far = self.add("CameraData", out="View Distance")
            thick = self.math("SUBTRACT", 1.0, self.math("EXPONENT", self.math("DIVIDE", self.span(far, FOG["near"], FOG["near"] + 1000, 0, -1000), FOG["range"])))
            high = self.add("SeparateXYZ", {0: place["Position"]}, out=2)
            low = self.math("EXPONENT", self.math("DIVIDE", self.math("MAXIMUM", self.math("SUBTRACT", high, FOG["floor"]), 0.0), -FOG["top"]))
            amount = self.times(thick, self.span(low, 0, 1, FOG["above"], 1.0), FOG["most"] * fog)
            color = self.mix(low, rgb(FOG["high"]), rgb(FOG["low"]))
            if FOG.get("sun"):
                toward = self.math("MULTIPLY", self.add("VectorMath", {0: place["Incoming"], 1: Vector(FOG["sun"])}, out="Value", operation="DOT_PRODUCT"), -1.0)
                halo = self.math("POWER", self.math("MAXIMUM", toward, 0.0), FOG["tight"])
                color = self.mix(self.times(halo, FOG["halo"]), color, rgb(FOG["shine"]))
            path = self.add("LightPath", out=None).outputs
            seen = self.math("MAXIMUM", path["Is Camera Ray"], path["Is Glossy Ray"])
            shader = self.add("MixShader", {0: self.times(amount, seen), 1: shader, 2: self.shine(color, FOG["bright"])})
        self.tree.links.new(shader, self.add("OutputMaterial", out=None).inputs["Surface"])
        return self.material


def fog(low, high=None, near=25, range=60, most=0.95, top=8, floor=0.0, above=0.55, bright=1.0, shine=None, halo=0.8, tight=60):
    """The air: its color at the ground and above, where it starts and how fast it thickens."""
    FOG.clear()
    FOG.update(low=low, high=high or low, near=near, range=range, most=most, top=top, floor=floor, above=above, bright=bright,
               shine=shine, halo=halo, tight=tight)


# ---- materials -------------------------------------------------------------

def matter(*colors, scale=1.0, rough=0.85, metal=0.0, bump=0.5, stretch=(1, 1, 1), pattern=None, size=(1.0, 0.5), gap=0.03,
           joint="#0a0a0a", top=None, dirt=None, glow=None, worn=None, vary=0.25, detail=6.0, coat=0.0, soft=0.0, air=1.0):
    """A surface in a few colors, from the dark to the light one.

    pattern  "bricks", "planks" or "tiles", of the given size with this gap
    top      (color, amount) of what lies on what looks up: snow, moss, sand, ash
    dirt     (color, height) that climbs from the ground
    glow     (color, strength, share) of light in the cracks
    worn     color of the edges
    vary     how much each object, and each brick, differs from the others
    """
    n = Nodes()
    coordinates = n.add("TexCoord", out=None).outputs
    place = n.add("Mapping", {"Vector": coordinates["Object"], "Scale": stretch})
    chance = n.add("ObjectInfo", out="Random")
    place = n.add("VectorMath", {0: place, 1: n.add("CombineXYZ", {0: n.times(chance, 71.0), 1: n.times(chance, 37.0), 2: 0.0})}, operation="ADD")
    broad = n.noise(place, scale, detail, 0.6)
    value = n.span(broad, 0.3, 0.7)
    height = broad
    if pattern:
        flat = n.flat()
        wide, tall = size
        shift = n.add("VectorMath", {0: flat, 1: n.add("CombineXYZ", {0: n.times(n.noise(flat, 1.6 / tall, 2.0), tall * 0.12), 1: n.times(n.noise(flat, 2.1 / tall, 2.0), tall * 0.12), 2: 0.0})}, operation="ADD")
        brick = n.add("TexBrick", {"Vector": shift, "Color1": (0, 0, 0, 1), "Color2": (1, 1, 1, 1), "Mortar": (0.5, 0.5, 0.5, 1), "Scale": 1.0,
                                   "Mortar Size": gap, "Mortar Smooth": 0.3, "Bias": 0.0, "Brick Width": wide, "Row Height": tall}, out=None)
        each = n.add("SeparateXYZ", {0: brick.outputs[0]})
        value = n.plus(n.times(value, 0.62), n.times(each, 0.38))
        solid = n.math("SUBTRACT", 1.0, brick.outputs[1])
        height = n.plus(n.times(broad, 0.35), n.times(solid, 0.75), n.times(each, 0.12))
    stops = [(0.08 + 0.84 * i / max(1, len(colors) - 1), c) for i, c in enumerate(colors)]
    color = n.ramp(value, *stops)
    if pattern:
        color = n.mix(brick.outputs[1], color, rgb(joint))
    if vary:
        tint = n.span(chance, 0, 1, 1 - vary, 1 + vary)
        color = n.mix(1.0, color, n.add("CombineXYZ", {0: tint, 1: tint, 2: tint}), "MULTIPLY")
    geometry = n.add("NewGeometry", out=None).outputs
    if worn:
        color = n.mix(n.span(geometry["Pointiness"], 0.51, 0.58, 0, 0.8), color, rgb(worn))
    if dirt:
        world = n.add("SeparateXYZ", {0: geometry["Position"]}, out=2)
        color = n.mix(n.times(n.span(n.plus(world, n.times(broad, dirt[1])), dirt[1] * 1.6, dirt[1] * 0.4), 0.85), color, rgb(dirt[0]))
    if top:
        up = n.add("SeparateXYZ", {0: geometry["Normal"]}, out=2)
        lies = n.plus(up, n.times(n.math("SUBTRACT", broad, 0.5), 1.1))
        lies = n.span(lies, 1.02 - top[1], 1.2 - top[1], smooth=True)
        color = n.mix(lies, color, rgb(top[0]))
        height = n.plus(height, n.times(lies, 0.4))
    fine = n.noise(place, scale * 6, 3.0, 0.6)
    normal = n.add("Bump", {"Height": n.plus(height, n.times(fine, 0.25)), "Strength": bump, "Distance": 0.12 / max(scale, 0.05) ** 0.5})
    inputs = {"Base Color": color, "Roughness": n.span(fine, 0.2, 0.8, max(0.02, rough - 0.12), min(1.0, rough + 0.12)), "Metallic": metal, "Normal": normal, "Coat Weight": coat}
    if soft:
        inputs |= {"Subsurface Weight": soft, "Subsurface Scale": 0.4}
    if glow:
        edge = n.add("TexVoronoi", {"Vector": n.add("VectorMath", {0: place, 1: n.add("VectorMath", {0: n.add("TexNoise", {"Vector": place, "Scale": scale * 1.7, "Detail": 3.0}, out=1), 1: (0.9 / scale,) * 3}, operation="MULTIPLY")}, operation="ADD"), "Scale": scale * 1.1}, feature="DISTANCE_TO_EDGE")
        share = glow[2] if len(glow) > 2 else 0.5
        vein = n.times(n.math("POWER", n.span(edge, 0.16 * share, 0.0), 2.0), n.span(broad, 0.62 - share * 0.4, 0.7 - share * 0.3))
        inputs |= {"Emission Color": rgb(glow[0]), "Emission Strength": n.times(vein, glow[1])}
    return n.finish(n.add("BsdfPrincipled", inputs), air)


def lit(color, strength, rim=None):
    """Something that shines by itself; `rim` is its color at the borders."""
    n = Nodes()
    if rim:
        color = n.mix(n.math("POWER", n.add("LayerWeight", {"Blend": 0.5}, out="Facing"), 1.4), rgb(color), rgb(rim))
    return n.finish(n.shine(rgb(color) if isinstance(color, str) else color, strength), 0.6)


def gem(color, light, strength=0.6, rough=0.12):
    """Crystal: dark facets that catch the light, lit from inside towards the edges."""
    n = Nodes()
    facing = n.add("LayerWeight", {"Blend": 0.4}, out="Facing")
    inside = n.noise(n.add("Mapping", {"Vector": n.add("TexCoord", out="Object"), "Scale": (1.0, 1.0, 0.35)}), 0.9, 2.0, 0.5, 0.4)
    side = n.span(n.add("SeparateXYZ", {0: n.add("NewGeometry", out="True Normal")}, out=0), -1, 1, 0.25, 1.0)
    glow = n.times(n.plus(n.math("POWER", facing, 1.3), n.times(n.span(inside, 0.4, 0.75), 0.45), n.times(side, 0.4)), strength)
    return n.finish(n.add("BsdfPrincipled", {"Base Color": rgb(color), "Roughness": rough, "Coat Weight": 1.0, "Coat Roughness": 0.05, "Emission Color": rgb(light), "Emission Strength": glow}), 0.8)


def glass(tint="#dff8f0", edge=0.9):
    """Thin glass: clear in the middle, bright where it turns away."""
    n = Nodes()
    side = n.math("POWER", n.add("LayerWeight", {"Blend": 0.32}, out="Facing"), 1.9)
    shell = n.add("MixShader", {0: n.times(side, edge), 1: n.add("BsdfTransparent", {"Color": rgb("#f4fffb")}), 2: n.add("BsdfGlossy", {"Color": rgb(tint), "Roughness": 0.06})})
    n.tree.links.new(n.add("AddShader", {0: shell, 1: n.shine(rgb(tint), n.times(side, 0.16))}), n.add("OutputMaterial", out=None).inputs["Surface"])
    return n.material


def water(deep, foam="#9fc4cc", rough=0.08, waves=0.5, scale=1.0, stretch=(0.35, 1.0, 1.0), shine=None, froth=0.0):
    """A dark surface that mirrors what stands on it, broken by waves."""
    n = Nodes()
    place = n.add("Mapping", {"Vector": n.add("NewGeometry", out="Position"), "Scale": stretch})
    wave = n.plus(n.noise(place, 1.1 * scale, 4.0, 0.6, 0.5), n.times(n.noise(place, 4.6 * scale, 3.0, 0.6), 0.3))
    color = rgb(deep)
    if froth:
        color = n.mix(n.span(n.noise(place, 2.2 * scale, 6.0, 0.7, 1.5), 0.62 - froth * 0.12, 0.74 - froth * 0.12), color, rgb(foam))
    normal = n.add("Bump", {"Height": wave, "Strength": waves, "Distance": 0.35 / scale})
    inputs = {"Base Color": color, "Roughness": rough, "Specular IOR Level": 0.9, "Coat Weight": 0.6, "Coat Roughness": rough * 0.6, "Normal": normal}
    if shine:
        inputs |= {"Emission Color": rgb(shine[0]), "Emission Strength": n.times(n.span(wave, 0.45, 0.95), shine[1])}
    return n.finish(n.add("BsdfPrincipled", inputs))


def lava(share=0.5, scale=0.45, strength=5.0, crust="#120806", flow=(1, 1, 1), warp=1.2):
    """Molten rock under a broken crust; `share` is how much of it shines."""
    n = Nodes()
    place = n.add("Mapping", {"Vector": n.add("NewGeometry", out="Position"), "Scale": flow})
    broad = n.noise(place, scale, 6.0, 0.58, warp)
    net = n.add("TexVoronoi", {"Vector": n.add("VectorMath", {0: place, 1: n.add("VectorMath", {0: n.add("TexNoise", {"Vector": place, "Scale": scale * 2.2, "Detail": 4.0}, out=1), 1: (1.1 / scale,) * 3}, operation="MULTIPLY")}, operation="ADD"), "Scale": scale * 1.6}, feature="DISTANCE_TO_EDGE")
    heat = n.plus(n.span(broad, 0.66 - share * 0.4, 0.86 - share * 0.4), n.times(n.span(net, 0.09, 0.0), 0.75))
    color = n.ramp(heat, (0.0, crust), (0.12, "#5a0f02"), (0.35, "#d23a06"), (0.62, "#ff8a1a"), (1.0, "#ffe08a"))
    normal = n.add("Bump", {"Height": n.math("MULTIPLY", heat, -1.0), "Strength": 0.8, "Distance": 0.3})
    return n.finish(n.add("BsdfPrincipled", {"Base Color": rgb(crust), "Roughness": 0.55, "Normal": normal, "Emission Color": color, "Emission Strength": n.times(n.math("POWER", n.math("MINIMUM", heat, 1.0), 1.4), strength)}), 0.8)


def cloth(dark, light, hem=None, sign=None, glow=0.0, air=1.0):
    """Cloth with folds; `hem` is the color of its border, `sign` a function that paints on it."""
    n = Nodes()
    uv = n.add("SeparateXYZ", {0: n.add("TexCoord", out="UV")}, out=None).outputs
    weave = n.noise(n.add("TexCoord", out="Object"), 3.0, 6.0)
    color = n.ramp(weave, (0.3, dark), (0.7, light))
    side = n.math("ABSOLUTE", n.math("SUBTRACT", uv[0], 0.5))
    if hem:
        color = n.mix(n.times(n.math("GREATER_THAN", side, 0.4), n.math("LESS_THAN", side, 0.46)), color, rgb(hem))
        color = n.mix(n.times(n.math("GREATER_THAN", uv[1], 0.9), n.math("LESS_THAN", uv[1], 0.95)), color, rgb(hem))
    if sign:
        color = n.mix(sign[1](n, n.math("SUBTRACT", uv[0], 0.5), n.math("SUBTRACT", uv[1], 0.5)), color, rgb(sign[0]))
    inputs = {"Base Color": color, "Roughness": 0.9, "Normal": n.add("Bump", {"Height": weave, "Strength": 0.3, "Distance": 0.05})}
    if glow:
        inputs |= {"Emission Color": color, "Emission Strength": glow}
    return n.finish(n.add("BsdfPrincipled", inputs), air)


def sheer(color, strength, shape):
    """Light or smoke on a card: `shape` gives how thick it is from the place on the card, -1 to 1 and 0 to 1."""
    n = Nodes()
    uv = n.add("SeparateXYZ", {0: n.add("TexCoord", out="UV")}, out=None).outputs
    amount = shape(n, n.span(uv[0], 0, 1, -1, 1), uv[1])
    path = n.add("LightPath", out=None).outputs
    amount = n.times(amount, n.math("MAXIMUM", path["Is Camera Ray"], path["Is Glossy Ray"]))
    glow = n.shine(color if isinstance(color, Socket) else rgb(color), n.times(amount, strength))
    shader = n.add("AddShader", {0: glow, 1: n.add("BsdfTransparent")})
    n.tree.links.new(shader, n.add("OutputMaterial", out=None).inputs["Surface"])
    return n.material


# ---- meshes ----------------------------------------------------------------

_open: list = []


def link(thing):
    bpy.context.scene.collection.objects.link(thing)
    if _open:
        _open[-1].append(thing)
    return thing


@contextlib.contextmanager
def group(x=0.0, y=0.0, z=0.0, turn=0.0, scale=1.0, lean=0.0, tip=0.0):
    """What is made inside is then moved, turned and scaled as one thing."""
    _open.append([])
    try:
        yield _open[-1]
    finally:
        made = _open.pop()
        size = scale if isinstance(scale, tuple) else (scale,) * 3
        move = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Rotation(tip, 4, "X") @ Matrix.Diagonal((*size, 1))
        for thing in made:
            thing.matrix_world = move @ thing.matrix_world
        if _open:
            _open[-1].extend(made)


def mesh(points, faces, material, smooth=True, uv=None, name="shape"):
    points = np.asarray(points, np.float32).reshape(-1, 3)
    data = bpy.data.meshes.new(name)
    if isinstance(faces, np.ndarray):
        count, corners = faces.shape
        data.vertices.add(len(points))
        data.vertices.foreach_set("co", points.ravel())
        data.loops.add(count * corners)
        data.loops.foreach_set("vertex_index", faces.astype(np.int32).ravel())
        data.polygons.add(count)
        data.polygons.foreach_set("loop_start", np.arange(0, count * corners, corners, dtype=np.int32))
        data.update(calc_edges=True)
    else:
        data.from_pydata(points.tolist(), [], faces)
        data.update()
    if material is not None:
        data.materials.append(material)
    if smooth:
        data.shade_smooth()
    if uv is not None:
        order = np.zeros(len(data.loops), np.int32)
        data.loops.foreach_get("vertex_index", order)
        data.uv_layers.new(name="UV").data.foreach_set("uv", np.asarray(uv, np.float32)[order].ravel())
    return link(bpy.data.objects.new(name, data))


def quads(across, down, closed=False):
    """The faces of a grid of points, `across` + 1 a row (or `across` when it closes)."""
    wide = across if closed else across + 1
    i, j = np.meshgrid(np.arange(across), np.arange(down))
    i, j, k = i.ravel(), j.ravel(), (i.ravel() + 1) % wide
    return np.stack([j * wide + i, j * wide + k, (j + 1) * wide + k, (j + 1) * wide + i], -1)


def skin(shape, across, down, material, smooth=True, closed=False, name="skin"):
    """A surface from a function of two shares, 0 to 1, that gives x, y and z."""
    u = np.arange(across if closed else across + 1) / across
    v = np.linspace(0, 1, down + 1)
    u, v = np.meshgrid(u, v)
    points = np.stack(np.broadcast_arrays(*shape(u, v)), -1)
    return mesh(points, quads(across, down, closed), material, smooth, np.stack([u, v], -1).reshape(-1, 2), name)


def turned(profile, material, around=40, x=0.0, y=0.0, z=0.0, smooth=True, wobble=0.0, seed=0, sides=None):
    """A shape turned on a lathe from its (radius, height) knots."""
    profile = np.asarray(profile, float)
    angle = np.linspace(0, 2 * math.pi, (sides or around), endpoint=False) + (math.pi / sides if sides else 0)
    r, h = profile[:, :1], profile[:, 1:]
    points = np.stack(np.broadcast_arrays(r * np.cos(angle), r * np.sin(angle), h), -1)
    if wobble:
        points[..., :2] *= 1 + wobble * fbm(points * 1.3 / max(1e-6, profile[:, 0].max()) + seed * 5.1, 4)[..., None]
    points += (x, y, z)
    return mesh(points, quads(len(angle), len(profile) - 1, True), material, smooth and not sides)


def curve(knots, steps=8):
    """More points along knots, on a smooth curve."""
    knots = [np.asarray(k, float) for k in knots]
    result = []
    for i in range(len(knots) - 1):
        a, b, c, d = (knots[max(0, min(len(knots) - 1, i + k))] for k in (-1, 0, 1, 2))
        for s in range(steps):
            t = s / steps
            result.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array([*result, knots[-1]])


def tube(path, radius, material, around=10, wobble=0.0, seed=0, flat=1.0, smooth=True, caps=True):
    """A tube along points; `radius` is a number or one for each point, `flat` squashes it."""
    path = np.asarray(path, float)
    radius = np.broadcast_to(np.asarray(radius, float), len(path)) if np.ndim(radius) == 0 else np.interp(np.linspace(0, 1, len(path)), np.linspace(0, 1, len(radius)), radius)
    along = np.gradient(path, axis=0)
    along /= np.maximum(np.linalg.norm(along, axis=1, keepdims=True), 1e-9)
    side = np.zeros_like(path)
    start = np.array([0, 0, 1.0]) if abs(along[0, 2]) < 0.9 else np.array([1.0, 0, 0])
    for i, direction in enumerate(along):
        start = start - direction * start.dot(direction)
        start /= max(np.linalg.norm(start), 1e-9)
        side[i] = start
    over = np.cross(along, side)
    angle = np.linspace(0, 2 * math.pi, around, endpoint=False)[None, :, None]
    ring = np.cos(angle) * side[:, None] + np.sin(angle) * over[:, None] * flat
    points = path[:, None] + ring * radius[:, None, None]
    if wobble:
        points += ring * (radius[:, None] * wobble * fbm(points / max(radius.max(), 1e-6) * 0.7 + seed * 3.7, 4))[..., None]
    faces = quads(around, len(path) - 1, True)
    if caps:
        points = np.concatenate([points.reshape(-1, 3), path[:1], path[-1:]])
        ring, last = np.arange(around), (len(path) - 1) * around
        first, end = len(points) - 2, len(points) - 1
        cap = np.concatenate([np.stack([ring, np.full(around, first), np.full(around, first), (ring + 1) % around], -1),
                              np.stack([last + ring, last + (ring + 1) % around, np.full(around, end), np.full(around, end)], -1)])
        return mesh(points, [tuple(dict.fromkeys(face)) for face in np.concatenate([faces, cap]).tolist()], material, smooth)
    return mesh(points, faces, material, smooth)


_balls: dict = {}


def ball(level):
    """The points and faces of a sphere of small triangles."""
    if level not in _balls:
        import bmesh
        shape = bmesh.new()
        bmesh.ops.create_icosphere(shape, subdivisions=level, radius=1)
        shape.verts.ensure_lookup_table()
        _balls[level] = np.array([v.co[:] for v in shape.verts]), np.array([[v.index for v in f.verts] for f in shape.faces])
        shape.free()
    return _balls[level]


def sphere(x, y, z, radius, material, level=3, smooth=True):
    points, faces = ball(level)
    size = np.broadcast_to(np.asarray(radius, float), 3)
    return mesh(points * size + (x, y, z), faces, material, smooth)


def rock(x, y, z, size, material, seed=0, level=4, facets=10, rough=0.12, turn=None):
    """A boulder cut in flat faces, with a little wear."""
    pick = dice(seed + 1000)
    points, faces = ball(level)
    points = points * (1 + 0.35 * fbm(points * 0.9 + seed * 3.3, 2)[:, None])
    for _ in range(facets):
        way = pick.normal(size=3)
        way /= np.linalg.norm(way)
        over = points @ way - pick.uniform(0.5, 0.85)
        points = points - np.maximum(over, 0)[:, None] * way * 0.93
    points = points * (1 + rough * fbm(points * 3 + seed, 4)[:, None])
    angle = pick.uniform(0, 6.3) if turn is None else turn
    size = np.broadcast_to(np.asarray(size, float), 3)
    spin = np.array([[math.cos(angle), -math.sin(angle), 0], [math.sin(angle), math.cos(angle), 0], [0, 0, 1]])
    return mesh(points @ spin.T * size + (x, y, z), faces, material)


def block(x, y, z, size, material, chip=0.0, seed=0, turn=0.0, taper=1.0, cuts=6, bevel=None):
    """A block that stands on z; `chip` breaks its edges and bends its faces."""
    wide, deep, tall = size
    if not chip:
        edge = min(size) * 0.04 if bevel is None else bevel
        half = np.array([[a, b, c] for c in (0, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], float)
        half[:, :2] *= np.where(half[:, 2:] > 0, taper, 1.0)
        points = half * (wide / 2, deep / 2, tall)
        thing = mesh(points, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], material, False)
        if edge:
            soften = thing.modifiers.new("BEVEL", "BEVEL")
            soften.width, soften.segments = edge, 2
    else:
        line = np.linspace(-1, 1, cuts + 1)
        points, faces = [], []
        for axis in range(3):
            for sign in (-1, 1):
                a, b = np.meshgrid(line, line)
                side = np.zeros((*a.shape, 3))
                side[..., axis], side[..., (axis + 1) % 3], side[..., (axis + 2) % 3] = sign, a, b
                face = quads(cuts, cuts) + len(points) * (cuts + 1) ** 2
                points.append(side.reshape(-1, 3))
                faces.append(face if sign > 0 else face[:, ::-1])
        points = np.concatenate(points)
        size = np.array(size, float)
        inner = np.clip(points * size / 2, -size / 2 + min(size) * 0.16, size / 2 - min(size) * 0.16)
        away = points * size / 2 - inner
        length = np.maximum(np.linalg.norm(away, axis=1, keepdims=True), 1e-9)
        points = inner + away / length * np.minimum(length, min(size) * 0.17 * (1 - 0.45 * np.maximum(0, fbm(points * size / max(size) * 2 + seed * 7.7, 3)))[:, None])
        points += np.stack([fbm(points * 1.3 / max(size) * 2 + seed * 3.1 + 9 * k, 3) for k in range(3)], -1) * chip * min(size) * 0.5
        points[:, :2] *= 1 + (taper - 1) * (points[:, 2:] / tall + 0.5)
        points[:, 2] += tall / 2
        thing = mesh(points, np.concatenate(faces), material)
        weld = thing.modifiers.new("WELD", "WELD")
        weld.merge_threshold = min(size) * 0.01
    thing.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    return thing


def plate(outline, holes, deep, material, bevel=0.03, x=0.0, y=0.0, z=0.0, turn=0.0):
    """A flat shape drawn as (x, z) points, with holes, as thick as `deep` and seen from the front."""
    data = bpy.data.curves.new("plate", "CURVE")
    data.dimensions, data.fill_mode, data.extrude, data.bevel_depth, data.bevel_resolution = "2D", "BOTH", max(0.001, deep / 2 - bevel), bevel, 1
    for line in (outline, *holes):
        spline = data.splines.new("POLY")
        spline.points.add(len(line) - 1)
        spline.points.foreach_set("co", np.array([(a, b, 0, 1) for a, b in line], np.float32).ravel())
        spline.use_cyclic_u = True
    # As a mesh, so that its sides and its faces take the same patterns as the blocks.
    source = bpy.data.objects.new("plate", data)
    bpy.context.scene.collection.objects.link(source)
    shape = bpy.data.meshes.new_from_object(source.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(source)
    shape.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
    shape.materials.clear()
    shape.materials.append(material)
    thing = link(bpy.data.objects.new("plate", shape))
    thing.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    return thing


def card(x, y, z, wide, tall, material, turn=0.0, lean=0.0, tip=0.0):
    """A flat card that stands on z and looks at the front."""
    thing = mesh([(-wide / 2, 0, 0), (wide / 2, 0, 0), (wide / 2, 0, tall), (-wide / 2, 0, tall)], [(0, 1, 2, 3)], material, False, [(0, 0), (1, 0), (1, 1), (0, 1)], "card")
    thing.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Rotation(tip, 4, "X")
    thing.visible_shadow = thing.visible_diffuse = False
    return thing


def clones(shape, places):
    """Copies of a thing at (x, y, z, turn, scale)."""
    for x, y, z, turn, scale in places:
        size = scale if isinstance(scale, tuple) else (scale,) * 3
        copy = link(bpy.data.objects.new(shape.name, shape.data))
        for change in shape.modifiers:
            added = copy.modifiers.new(change.name, change.type)
            for key in ("width", "segments", "merge_threshold"):
                if hasattr(change, key):
                    setattr(added, key, getattr(change, key))
        copy.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((*size, 1)) @ shape.matrix_world


# ---- light, sky and camera -------------------------------------------------

def lamp(x, y, z, color, power, size=0.4, reach=None):
    data = bpy.data.lights.new("lamp", "POINT")
    data.color, data.energy, data.shadow_soft_size = rgb(color)[:3], power, size
    if reach:
        data.use_custom_distance, data.cutoff_distance = True, reach
    thing = link(bpy.data.objects.new("lamp", data))
    thing.location = (x, y, z)
    thing.visible_camera = thing.visible_glossy = False
    return thing


def panel(place, target, color, power, size, tall=None):
    """A soft light from a rectangle that looks at the target."""
    data = bpy.data.lights.new("panel", "AREA")
    data.color, data.energy, data.size = rgb(color)[:3], power, size
    if tall:
        data.shape, data.size_y = "RECTANGLE", tall
    thing = link(bpy.data.objects.new("panel", data))
    thing.matrix_world = Matrix.Translation(place) @ (Vector(target) - Vector(place)).to_track_quat("-Z", "Y").to_matrix().to_4x4()
    thing.visible_camera = thing.visible_glossy = False
    return thing


def sun(toward, color, power, soft=0.04):
    """Parallel light that travels along `toward`."""
    data = bpy.data.lights.new("sun", "SUN")
    data.color, data.energy, data.angle = rgb(color)[:3], power, soft
    thing = link(bpy.data.objects.new("sun", data))
    thing.matrix_world = Vector(toward).to_track_quat("-Z", "Y").to_matrix().to_4x4()
    return thing


def ambient(above, below=None, strength=1.0):
    """The light that comes from everywhere: from the sky and from the ground."""
    world = bpy.data.worlds.new("air")
    world.use_nodes = True
    n = Nodes(tree=world.node_tree)
    up = n.add("SeparateXYZ", {0: n.add("TexCoord", out="Generated")}, out=2)
    color = n.mix(n.span(up, -0.35, 0.6, smooth=True), rgb(below or above), rgb(above))
    n.tree.links.new(n.add("Background", {"Color": color, "Strength": strength}), n.add("OutputWorld", out=None).inputs["Surface"])
    bpy.context.scene.world = world


def shot(tall=10.0, far=34.0, eye=2.2, horizon=0.28, focus=0.66, aspect=6.0, look=0.0):
    """The camera in front of the subject, which stands at 0, 0 and at `focus` of the width.

    tall     what the frame holds in height at the subject
    horizon  how high the line of the eyes runs in the frame
    look     moves the camera to a side, for a view at an angle
    """
    data = bpy.data.cameras.new("camera")
    wide = tall * aspect
    data.sensor_fit, data.sensor_width, data.lens = "HORIZONTAL", 36, 36 * far / wide
    data.shift_x, data.shift_y = 0.5 - focus - look / wide, (0.5 - horizon) / aspect
    data.clip_start, data.clip_end = 0.1, 5000
    thing = bpy.data.objects.new("camera", data)
    thing.matrix_world = Matrix.Translation((look, -far, eye)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    bpy.context.scene.collection.objects.link(thing)
    bpy.context.scene.camera = thing
    VIEW.clear()
    VIEW.update(tall=tall, far=far, eye=eye, horizon=horizon, focus=focus, aspect=aspect, look=look)


def spot(across, up, y=0.0):
    """The point of the scene seen at these shares of the frame, at depth y."""
    v = VIEW
    size = (y + v["far"]) / v["far"]
    return Vector((v["look"] + (across - v["focus"]) * v["tall"] * v["aspect"] * size - v["look"] * size, y, v["eye"] + (up - v["horizon"]) * v["tall"] * size))


def backdrop(*stops, y=900, clouds=None, glow=None, disc=None, stars=0.0, rays=0.0, seed=0.0, strength=1.0):
    """The sky, painted on a sheet behind everything, in shares of the frame.

    stops   (height, color) from the bottom of the frame to its top
    clouds  (color of their light, color of their dark, how many 0-1, stretch)
    glow    ((across, up), color, size, strength) of the light behind the scene
    disc    ((across, up), color, radius, strength) of the moon or the sun
    """
    v = VIEW
    n = Nodes()
    uv = n.add("SeparateXYZ", {0: n.add("TexCoord", out="UV")}, out=None).outputs
    across, up = n.span(uv[0], 0, 1, -0.3, 1.3), n.span(uv[1], 0, 1, -0.6, 1.6)
    flat = n.add("CombineXYZ", {0: n.times(across, v["aspect"]), 1: up, 2: seed})
    band = n.ramp(n.span(up, 0, 1), *stops)
    warm = 0.0
    if glow:
        (gx, gy), gcolor, gsize, gpower = glow
        away = n.math("SQRT", n.plus(n.math("POWER", n.times(n.math("SUBTRACT", across, gx), v["aspect"]), 2.0), n.math("POWER", n.math("SUBTRACT", up, gy), 2.0)))
        warm = n.plus(n.math("EXPONENT", n.times(away, -3.2 / gsize)), n.times(n.math("EXPONENT", n.times(away, -9.0 / gsize)), 0.8))
        band = n.mix(1.0, band, n.mix(n.math("MINIMUM", warm, 1.0), (0, 0, 0, 1), rgb(gcolor)), "ADD") if gpower >= 1 else n.mix(n.times(warm, gpower), band, rgb(gcolor))
    if stars:
        dots = n.add("TexVoronoi", {"Vector": flat, "Scale": 26.0}, out="Distance")
        some = n.noise(flat, 9.0, 2.0)
        dot = n.times(n.span(dots, 0.055, 0.0), n.span(some, 0.5, 0.75), n.span(up, 0.25, 0.7), stars)
        band = n.mix(1.0, band, n.add("CombineXYZ", {0: dot, 1: dot, 2: dot}), "ADD")
    if disc:
        (dx, dy), dcolor, dsize, dpower = disc
        away = n.math("SQRT", n.plus(n.math("POWER", n.times(n.math("SUBTRACT", across, dx), v["aspect"]), 2.0), n.math("POWER", n.math("SUBTRACT", up, dy), 2.0)))
        face = n.times(n.span(away, dsize * 1.03, dsize * 0.95, smooth=True), n.span(n.noise(flat, 3.2 / dsize * 0.2, 5.0, 0.6), 0.35, 0.65, 0.72, 1.08), dpower)
        halo = n.times(n.math("EXPONENT", n.times(away, -1.6 / dsize)), dpower * 0.35)
        band = n.mix(n.math("MINIMUM", face, 1.0), n.mix(n.math("MINIMUM", halo, 1.0), band, rgb(dcolor), "SCREEN"), n.mix(1.0, rgb(dcolor), n.add("CombineXYZ", {0: face, 1: face, 2: face}), "MULTIPLY"))
    if clouds:
        light, dark, many, long = clouds
        place = n.add("Mapping", {"Vector": flat, "Scale": (1.0 / long, 1.0, 1.0)})
        puff = n.noise(place, 2.6, 8.0, 0.58, 0.7)
        edge = 0.68 - many * 0.36
        cover = n.span(puff, edge, edge + 0.16, smooth=True)
        inside = n.span(n.noise(n.add("VectorMath", {0: place, 1: (0.03, -0.07, 0.0)}, operation="ADD"), 2.6, 8.0, 0.58, 0.7), edge + 0.02, edge + 0.3)
        shade = n.mix(inside, rgb(light), rgb(dark))
        if glow:
            shade = n.mix(n.math("MINIMUM", n.times(warm, 0.75), 1.0), shade, rgb(glow[1]))
        band = n.mix(n.times(cover, 0.92), band, shade)
    if rays and glow:
        angle = n.math("ARCTAN2", n.math("SUBTRACT", up, gy), n.times(n.math("SUBTRACT", across, gx), v["aspect"]))
        beam = n.noise(n.add("CombineXYZ", {0: n.times(angle, 4.0), 1: seed, 2: 0.0}), 2.0, 3.0)
        band = n.mix(1.0, band, n.mix(n.times(n.span(beam, 0.5, 0.75), warm, rays), (0, 0, 0, 1), rgb(gcolor)), "ADD")
    low, high = spot(-0.3, -0.6, y), spot(1.3, 1.6, y)
    n.tree.links.new(n.shine(band, strength), n.add("OutputMaterial", out=None).inputs["Surface"])
    thing = mesh([(low.x, y, low.z), (high.x, y, low.z), (high.x, y, high.z), (low.x, y, high.z)], [(0, 1, 2, 3)], n.material, False, [(0, 0), (1, 0), (1, 1), (0, 1)], "sky")
    thing.visible_diffuse = thing.visible_shadow = False


def new_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    FOG.clear()
    _open.clear()


def render(path, wide, tall, samples, threads=0):
    """The scene as linear values of light, in an array of rows from the top."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    cycles = scene.cycles
    cycles.device, cycles.samples, cycles.use_denoising = "CPU", samples, True
    cycles.denoiser, cycles.denoising_prefilter = "OPENIMAGEDENOISE", "FAST"
    cycles.adaptive_threshold = 0.02
    cycles.max_bounces, cycles.diffuse_bounces, cycles.glossy_bounces, cycles.transmission_bounces, cycles.transparent_max_bounces = 4, 2, 2, 2, 24
    cycles.sample_clamp_indirect, cycles.sample_clamp_direct = 3, 0
    cycles.caustics_reflective = cycles.caustics_refractive = False
    if threads:
        scene.render.threads_mode, scene.render.threads = "FIXED", threads
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = wide, tall, 100
    # The frame keeps its own shape, 6 to 1 for the wide pictures, whatever the texture holds.
    squeeze = wide / tall / VIEW["aspect"]
    scene.render.pixel_aspect_x, scene.render.pixel_aspect_y = max(1.0, 1 / squeeze), max(1.0, squeeze)
    scene.view_settings.view_transform = "Raw"
    settings = scene.render.image_settings
    settings.file_format, settings.color_depth = "OPEN_EXR", "16"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(str(path))
    values = np.empty(wide * tall * 4, np.float32)
    picture.pixels.foreach_get(values)
    return values.reshape(tall, wide, 4)[::-1, :, :3].copy()
