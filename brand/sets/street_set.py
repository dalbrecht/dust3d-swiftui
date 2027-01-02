"""Renders the block party street without its cast and with a transparent sky.

street.json holds the camera, the light and the places where characters stand. The website reads the same file.

Usage: Blender -b --factory-startup --python street_set.py -- wide|phone OUTPUT.webp [PERCENT] [SAMPLES]
"""

import json
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

FOLDER = Path(__file__).resolve().parent
variant, output_path, *options = sys.argv[sys.argv.index("--") + 1 :]
percent = int(options[0]) if options else 100
samples = int(options[1]) if len(options) > 1 else 96
everything = json.loads((FOLDER / "street.json").read_text())
layout = everything[variant]
is_phone = variant == "phone"

PAINT = {
    "red": "#f4451e", "orange": "#ff6a00", "pink": "#ee1f8a", "violet": "#7b57f0", "blue": "#1c7fe2", "green": "#1f9a48",
    "lime": "#c9e250", "yellow": "#ffc21a",
}
GROUND_IN_SUN, INK, WOOD, GLASS, AIR = "#d6cfc1", "#15121f", "#e6ab66", "#fff3d1", "#a5dcff"

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def channels(color):
    return [int(color[i : i + 2], 16) for i in (1, 3, 5)]


def mix(color, other, amount):
    return "#" + "".join(f"{round(a + (b - a) * amount):02x}" for a, b in zip(channels(color), channels(other)))


surfaces = {}


def paint(color, roughness=0.85, coat=0.0):
    key = (color, roughness, coat)
    if key not in surfaces:
        surface = bpy.data.materials.new(color)
        surface.use_nodes = True
        shader = next(n for n in surface.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (v / 255 for v in channels(color))]
        shader.inputs["Base Color"].default_value = (*linear, 1)
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Coat Weight"].default_value = coat
        surfaces[key] = surface
    return surfaces[key]


def gloss(color):
    return paint(color, 0.36, 0.3)


def add_bevel(shape, width, segments=3):
    bevel = shape.modifiers.new("edge", "BEVEL")
    bevel.width, bevel.segments = width, segments


def box(center, size, surface, bevel=0.0, spin=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    shape = bpy.context.object
    shape.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    shape.rotation_euler.z = spin
    if bevel:
        add_bevel(shape, bevel, 4)
    shape.data.materials.append(surface)
    return shape


def prism(outline, front, depth, surface, bevel=0.012):
    """Pushes an outline in X and Z back from the front."""
    count = len(outline)
    points = [(x, y, z) for y in (front, front + depth) for x, z in outline]
    faces = [tuple(range(count)), tuple(range(2 * count - 1, count - 1, -1))]
    faces += [(i, i + count, (i + 1) % count + count, (i + 1) % count) for i in range(count)]
    mesh = bpy.data.meshes.new("prism")
    mesh.from_pydata(points, [], faces)
    shape = bpy.data.objects.new("prism", mesh)
    scene.collection.objects.link(shape)
    bpy.context.view_layer.objects.active = shape
    shape.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    shape.select_set(False)
    if bevel:
        add_bevel(shape, bevel, 2)
    mesh.materials.append(surface)
    return shape


def smooth(shape, surface):
    bpy.ops.object.shade_smooth()
    shape.data.materials.append(surface)
    return shape


def sphere(center, radius, surface):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=radius, location=center)
    return smooth(bpy.context.object, surface)


def stick(start, end, radius, surface):
    start, end = Vector(start), Vector(end)
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=(end - start).length, location=(start + end) / 2, vertices=32)
    shape = bpy.context.object
    shape.rotation_mode = "QUATERNION"
    shape.rotation_quaternion = (end - start).to_track_quat("Z", "Y")
    return smooth(shape, surface)


def drum(center, radius, height, surface):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=height, location=(*center, height / 2), vertices=96)
    shape = bpy.context.object
    add_bevel(shape, 0.05, 4)
    shape.modifiers.new("normals", "WEIGHTED_NORMAL")
    return smooth(shape, surface)


def window(x, z, width, height, front, wall, glass):
    """A frame set into the wall, glass behind it and a sill below."""
    box((x, front - 0.002, z), (width + 0.07, 0.02, height + 0.07), paint(mix(wall, INK, 0.42)))
    box((x + 0.02, front - 0.014, z - 0.02), (width - 0.01, 0.02, height - 0.01), paint(glass, 0.5))
    box((x, front - 0.05, z - height / 2 - 0.05), (width + 0.16, 0.13, 0.05), paint(mix(wall, "#ffffff", 0.35)), 0.01)


def building(rng, x, width, height, front, color, haze, has_door):
    wall = mix(color, AIR, haze)
    roof = rng.choice(["flat", "peak", "step", "peak"])
    outline = [(x, 0), (x, height)]
    if roof == "peak":
        outline.append((x + width / 2, height + width * 0.24))
    if roof == "step":
        outline += [(x + width * k, height + rise) for k, rise in ((0.27, 0), (0.27, 0.42), (0.73, 0.42), (0.73, 0))]
    outline += [(x + width, height), (x + width, 0)]
    prism(outline, front, 1.5, paint(wall))

    columns = 3 if width > 1.9 else 2
    floor = 1.18 if has_door else 0.55
    while floor + 0.3 < height:
        for column in range(columns):
            glass = mix(GLASS if rng.random() < 0.7 else PAINT["yellow"], AIR, haze)
            window(x + width * (column + 0.5) / columns, floor, 0.3, 0.38, front, wall, glass)
        floor += 0.72
    if has_door:
        middle = x + width / 2
        box((middle, front - 0.005, 0.36), (0.42, 0.03, 0.72), paint(mix(color, INK, 0.5)), 0.01)
        box((middle + 0.13, front - 0.03, 0.36), (0.045, 0.03, 0.045), gloss(PAINT["yellow"]), 0.01)
        cloth = rng.choice([c for c in PAINT.values() if c != color])
        stripes = 6
        for i in range(stripes):
            left = middle - 0.42 + 0.84 * i / stripes
            stripe = paint(cloth if i % 2 == 0 else "#fffaf0")
            shade = prism([(left, 0), (left + 0.14, 0), (left + 0.14, 0.36), (left, 0.36)], 0, 0.02, stripe, 0)
            shade.location, shade.rotation_euler.x = (0, front - 0.3, 0.72), math.radians(-52)
        for side in (-1, 1):
            if width > 1.5:
                window(middle + side * width * 0.33, 0.45, 0.26, 0.3, front, wall, GLASS)


def row(seed, front, half_width, low, high, width, haze=0.0, has_doors=False):
    rng = random.Random(seed)
    x, bag, last = -half_width, [], None
    while x < half_width:
        # Every color is used once before any is used again.
        bag = bag or list(PAINT.values())
        color = rng.choice([c for c in bag if c != last] or bag)
        bag.remove(color)
        last = color
        span = width * rng.uniform(0.82, 1.25)
        building(rng, x, span, rng.uniform(low, high), front + rng.uniform(-0.1, 0.1), color, haze, has_doors)
        x += span + 0.05


def tree(x, y, height, radius, color):
    stick((x, y, 0), (x, y, height), 0.045, paint(WOOD, 0.6))
    sphere((x, y, height + radius * 0.75), radius, gloss(color))


font = bpy.data.fonts.load(str(FOLDER.parent / "wordmark" / "rubik-latin-900-normal.woff2"))


def letters(words, colors, half_width, y, bottom):
    """Stands painted letters on a shelf, as large as fits between -half_width and half_width."""
    shapes, gaps, colors = [], [], iter(colors)
    for i, letter in enumerate(words):
        if letter == " ":
            gaps[-1] = 0.34
            continue
        text = bpy.data.curves.new(letter, "FONT")
        text.body, text.font, text.size = letter, font, 1
        text.extrude, text.bevel_depth, text.bevel_resolution = 0.1, 0.018, 3
        text.materials.append(gloss(PAINT[next(colors)]))
        shape = bpy.data.objects.new(letter, text)
        scene.collection.objects.link(shape)
        shapes.append(shape)
        gaps.append(0.045)
    bpy.context.view_layer.update()
    size = 2 * half_width / (sum(shape.dimensions.x for shape in shapes) + sum(gaps[:-1]))
    x = -half_width
    for i, (shape, gap) in enumerate(zip(shapes, gaps)):
        left, width = min(c[0] for c in shape.bound_box), shape.dimensions.x
        tilt = 0.04 * (1 if i % 2 else -1)
        shape.scale = (size, size, size)
        shape.rotation_euler = (math.pi / 2, tilt, random.Random(i).uniform(-0.1, 0.1))
        shape.location = (x - left * size, y, bottom)
        bpy.context.view_layer.update()
        # A tilted letter stands on its lowest corner.
        shape.location.z += bottom - min((shape.matrix_world @ Vector(c)).z for c in shape.bound_box)
        x += (width + gap) * size


def shelf(half_width, y, top):
    box((0, y, top - 0.09), (half_width * 2, 0.62, 0.18), paint(WOOD, 0.6), 0.03)


def tower(x, y, colors, size):
    for i, color in enumerate(colors):
        box((x, y, size * (i + 0.5)), (size * 0.97, size * 0.9, size * 0.985), gloss(PAINT[color]), 0.05, 0.05 * (i - 1))


def dots(x, y, scale, colors):
    """An unfinished creature: balls and sticks."""
    places = [(0, 0.5, 0.2), (0, 1.2, 0.17), (0, 1.85, 0.15), (-0.75, 1.15, 0.12), (-1.2, 1.7, 0.1), (0.75, 1.15, 0.12),
              (1.2, 1.7, 0.1), (-0.42, 2.75, 0.13), (0.42, 2.75, 0.13)]
    lift = (places[0][2] * 1.25 - places[0][1]) * scale
    at = [(x + a * scale, y, b * scale + lift) for a, b, _ in places]
    for a, b in ((0, 1), (1, 2), (1, 3), (3, 4), (1, 5), (5, 6), (2, 7), (2, 8)):
        stick(at[a], at[b], 0.036, paint(WOOD, 0.6))
    for i, (spot, place) in enumerate(zip(at, places)):
        sphere(spot, place[2] * scale * 1.25, gloss(PAINT[colors[i % len(colors)]]))


def confetti(seed, count, half_width, near, far):
    rng = random.Random(seed)
    for _ in range(count):
        place = (rng.uniform(-half_width, half_width), rng.uniform(near, far), 0.012)
        bpy.ops.mesh.primitive_cylinder_add(radius=rng.uniform(0.04, 0.085), depth=0.018, location=place, vertices=24)
        bpy.context.object.data.materials.append(paint(rng.choice(list(PAINT.values()))))


RAINBOW = ["red", "violet", "green", "blue", "pink", "orange"] * 3
# Darker than the page's ground, because the sun brightens it to the same color.
box((0, 4, -0.1), (70, 40, 0.2), paint(GROUND_IN_SUN))
center, size, height = (layout["stage"][k] for k in ("center", "size", "height"))
box((*center, height / 2), (*size, height), gloss(PAINT["violet"]), 0.07)

if is_phone:
    row(5, 7.4, 7, 2.5, 3.3, 2.1, 0.5)
    row(8, 4.9, 6, 1.8, 2.5, 1.9, 0.2)
    row(21, 2.7, 5, 1.0, 1.7, 1.7, 0.0, True)
    for x in (-3.1, 3.1):
        tower(x, 1.2, ("blue", "yellow", "red"), 1.14)
    shelf(3.95, 1.2, 3.6)
    letters("BUILD A", RAINBOW, 2.95, 1.2, 4.98)
    for x in (-3.1, 3.1):
        box((x * 1.13, 1.2, 4.2), (0.42, 0.5, 1.18), gloss(PAINT["lime"]), 0.05)
    shelf(3.85, 1.2, 4.98)
    letters("CREATURE", RAINBOW, 3.12, 1.2, 3.6)
    dots(0.25, -2.0, 0.34, ["red", "blue", "yellow"])
    confetti(2, 46, 4, -4.4, -1.7)
else:
    row(5, 7.6, 16, 2.3, 3.2, 2.3, 0.5)
    row(8, 5.0, 13.5, 1.8, 2.5, 2.0, 0.2)
    row(21, 2.7, 11.5, 1.05, 1.75, 1.8, 0.0, True)
    for x in (-6.05, 6.05):
        tower(x, 1.2, ("blue", "yellow", "red"), 1.14)
    shelf(6.75, 1.2, 3.6)
    letters("BUILD A CREATURE", RAINBOW, 6.45, 1.2, 3.6)
    tree(-7.35, 0.1, 0.95, 0.42, PAINT["green"])
    tree(7.6, 0.5, 1.1, 0.5, PAINT["lime"])
    tree(-8.3, 0.9, 1.2, 0.55, PAINT["orange"])
    drum(layout["drum"]["center"], layout["drum"]["radius"], layout["drum"]["height"], gloss(PAINT["green"]))
    dots(1.42, -2.0, 0.34, ["red", "blue", "yellow"])
    confetti(2, 90, 8, -5.0, -1.7)

camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
scene.collection.objects.link(camera)
view = layout["camera"]
camera.location = view["position"]
camera.data.lens, camera.data.sensor_width, camera.data.sensor_fit = view["lens"], 36, "HORIZONTAL"
camera.rotation_euler = (Vector(view["target"]) - Vector(view["position"])).to_track_quat("-Z", "Y").to_euler()
scene.camera = camera

sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
scene.collection.objects.link(sun)
sun.data.energy, sun.data.angle, sun.data.color = 2.9, 0.16, (1, 0.95, 0.87)
sun.rotation_euler = Vector(everything["light"]).to_track_quat("Z", "Y").to_euler()
scene.world = bpy.data.worlds.new("sky")
scene.world.use_nodes = True
sky = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
sky.inputs[0].default_value, sky.inputs[1].default_value = (0.86, 0.93, 1, 1), 0.72

render = scene.render
render.engine = "CYCLES"
scene.cycles.samples, scene.cycles.use_denoising = samples, True
scene.cycles.max_bounces = 6
preferences = bpy.context.preferences.addons["cycles"].preferences
preferences.compute_device_type = "METAL"
preferences.get_devices()
for device in preferences.devices:
    device.use = device.type == "METAL"
scene.cycles.device = "GPU"
render.film_transparent = True
scene.view_settings.view_transform = "Standard"
render.resolution_x, render.resolution_y = layout["size"]
render.resolution_percentage = percent
render.image_settings.file_format, render.image_settings.color_mode = "WEBP", "RGBA"
render.image_settings.quality = 82
render.filepath = str(Path(output_path).resolve())
bpy.ops.render.render(write_still=True)
