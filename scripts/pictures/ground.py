"""A ground seen from above: a height and a color at each pixel, which Blender lights from a side.

Needs Blender as a Python module (`pip install bpy`): no shape or picture comes from the game or from anyone else.
"""

from __future__ import annotations

import math

import bpy
import numpy as np
from mathutils import Matrix, Vector
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

UNIT = 10.0  # pixels in a unit of the scene
LEAN = 0.03  # how far to the north a unit of height shows: the camera looks from a little to the south
MARGIN = 34  # pixels drawn past the borders


def rgb(color):
    """A color as written for the screen, in the linear values of the render."""
    channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels], 1.0)


def dice(seed):
    """Chances that are always the same for a seed."""
    return np.random.default_rng(seed * 7)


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


def add(tree, kind, inputs, **settings):
    """A node of a material or of the air; an input is a value or the output of another node."""
    node = tree.nodes.new("ShaderNode" + kind)
    for name, value in settings.items():
        setattr(node, name, value)
    for key, value in inputs.items():
        socket = next(s for s in node.inputs if s.identifier == key) if kind == "Mix" else node.inputs[key]
        if isinstance(value, bpy.types.NodeSocket):
            tree.links.new(value, socket)
        else:
            socket.default_value = value
    return node


class Ground:
    """What a ground shows at each of its places: `high`, its height, and `paint`, its color."""

    def __init__(self, wide, tall, seed=0, fine=0.9):
        self.wide, self.tall, self.seed = wide, tall, seed
        across, down = int((wide + 2 * MARGIN) * fine) + 1, int((tall + 2 * MARGIN) * fine) + 1
        self.u, self.v = np.meshgrid(np.arange(across) / fine - MARGIN, np.arange(down) / fine - MARGIN)
        self.high, self.paint = np.zeros(self.u.shape), np.zeros((*self.u.shape, 3))

    def noise(self, size, octaves=5, seed=0, ridged=False):
        """Noise in many sizes, about -1 to 1; ridged noise makes crests, 0 to 1. `size` is in pixels."""
        total, weight, high = 0.0, 0.0, 1.0
        for octave in range(octaves):
            grid = dice(seed * 13 + self.seed * 101 + octave + 7).uniform(-1.9, 1.9, (64, 64))
            grain = size / 2.03 ** octave
            layer = map_coordinates(grid, [self.v / grain + octave * 3.7, self.u / grain + octave * 5.1], order=3, mode="grid-wrap")
            total = total + high * ((1 - np.minimum(np.abs(layer), 1)) ** 2 if ridged else layer)
            weight, high = weight + high, high * 0.5
        return total / weight

    def stones(self, size, seed=0):
        """Broken ground: 0 in the cracks and 1 on the stones, and two chances for each stone."""
        bend = [0.35 * self.noise(size * 1.6, 3, seed + k) for k in (11, 12)]
        across, up = self.u / size + bend[0], self.v / size * 1.15 + bend[1]
        rows, columns = np.arange(math.floor(up.min()) - 1, math.ceil(up.max()) + 2), np.arange(math.floor(across.min()) - 1, math.ceil(across.max()) + 2)
        pick = dice(seed + 90)
        x, y = np.meshgrid(columns, rows)
        seeds = np.stack([x.ravel(), y.ravel()], -1) + pick.random((x.size, 2))
        far, which = cKDTree(seeds).query(np.stack([across.ravel(), up.ravel()], -1), k=2, workers=-1)
        return ease(far[:, 1] - far[:, 0], 0.02, 0.3).reshape(across.shape), pick.random((x.size, 2))[which[:, 0]].reshape(*across.shape, 2)

    def light(self, path, samples):
        """The ground under a sun from the upper left, in linear values of light: an array of rows from the top."""
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.lay()
        air()
        sun((0.72, -0.42, -0.62), 3.4, 0.08)
        self.watch()
        return render(path, self.wide, self.tall, samples)

    def lay(self):
        """The ground as a sheet of the scene."""
        points = np.stack([(self.u - self.wide / 2) / UNIT, (self.tall / 2 - self.v) / UNIT - self.high * LEAN, self.high], -1)
        down, across = self.u.shape
        i, j = (grid.ravel() for grid in np.meshgrid(np.arange(across - 1), np.arange(down - 1)))
        faces = np.stack([(j + 1) * across + i, (j + 1) * across + i + 1, j * across + i + 1, j * across + i], -1)
        data = bpy.data.meshes.new("ground")
        data.vertices.add(self.u.size)
        data.vertices.foreach_set("co", points.astype(np.float32).ravel())
        data.loops.add(faces.size)
        data.loops.foreach_set("vertex_index", faces.astype(np.int32).ravel())
        data.polygons.add(len(faces))
        data.polygons.foreach_set("loop_start", np.arange(0, faces.size, 4, dtype=np.int32))
        data.update(calc_edges=True)
        data.shade_smooth()
        paint = np.concatenate([np.clip(self.paint, 0, 1), np.ones_like(self.high)[..., None]], -1)
        data.color_attributes.new("paint", "FLOAT_COLOR", "POINT").data.foreach_set("color", paint.astype(np.float32).ravel())
        material = bpy.data.materials.new("ground")
        material.use_nodes = True
        tree = material.node_tree
        tree.nodes.clear()
        color = add(tree, "Attribute", {}, attribute_name="paint").outputs["Color"]
        surface = add(tree, "BsdfPrincipled", {"Base Color": color, "Roughness": 0.9}).outputs[0]
        add(tree, "OutputMaterial", {"Surface": surface})
        data.materials.append(material)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("ground", data))

    def watch(self):
        """The camera over the ground, which fills the frame."""
        lean = math.atan(LEAN)
        data = bpy.data.cameras.new("camera")
        data.type, data.sensor_fit, data.ortho_scale = "ORTHO", "HORIZONTAL", self.wide / UNIT
        data.clip_start, data.clip_end = 0.1, 1000
        thing = bpy.data.objects.new("camera", data)
        thing.matrix_world = Matrix.Translation((0, -200 * math.sin(lean), 200 * math.cos(lean))) @ Matrix.Rotation(lean, 4, "X")
        scene = bpy.context.scene
        scene.collection.objects.link(thing)
        scene.camera = thing
        # Seen from a side the ground is a little less tall: its pixels are stretched back.
        scene.render.pixel_aspect_x, scene.render.pixel_aspect_y = 1 / math.cos(lean), 1.0


def air():
    """The light that comes from everywhere, half as strong from below."""
    world = bpy.data.worlds.new("air")
    world.use_nodes = True
    tree = world.node_tree
    tree.nodes.clear()
    place = add(tree, "TexCoord", {}).outputs["Generated"]
    up = add(tree, "SeparateXYZ", {0: place}).outputs[2]
    share = add(tree, "MapRange", {"Value": up, "From Min": -0.35, "From Max": 0.6, "To Min": 0.0, "To Max": 1.0}, interpolation_type="SMOOTHSTEP").outputs[0]
    mix = add(tree, "Mix", {"Factor_Float": share, "A_Color": rgb("#808080"), "B_Color": rgb("#ffffff")}, data_type="RGBA")
    color = next(s for s in mix.outputs if s.identifier == "Result_Color")
    add(tree, "OutputWorld", {"Surface": add(tree, "Background", {"Color": color, "Strength": 0.55}).outputs[0]})
    bpy.context.scene.world = world


def sun(toward, power, soft):
    """Parallel light that travels along `toward`."""
    data = bpy.data.lights.new("sun", "SUN")
    data.energy, data.angle = power, soft
    thing = bpy.data.objects.new("sun", data)
    thing.matrix_world = Vector(toward).to_track_quat("-Z", "Y").to_matrix().to_4x4()
    bpy.context.scene.collection.objects.link(thing)


def render(path, wide, tall, samples):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    cycles = scene.cycles
    cycles.device, cycles.samples, cycles.use_denoising = "CPU", samples, True
    cycles.denoiser, cycles.denoising_prefilter = "OPENIMAGEDENOISE", "FAST"
    cycles.adaptive_threshold = 0.02
    cycles.max_bounces, cycles.diffuse_bounces, cycles.glossy_bounces, cycles.transmission_bounces, cycles.transparent_max_bounces = 4, 2, 2, 2, 24
    cycles.sample_clamp_indirect, cycles.sample_clamp_direct = 3, 0
    cycles.caustics_reflective = cycles.caustics_refractive = False
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = wide, tall, 100
    scene.view_settings.view_transform = "Raw"
    settings = scene.render.image_settings
    settings.file_format, settings.color_depth = "OPEN_EXR", "16"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(str(path))
    values = np.empty(wide * tall * 4, np.float32)
    picture.pixels.foreach_get(values)
    return values.reshape(tall, wide, 4)[::-1, :, :3].copy()
