"""Renders icon artwork as a full square. build_icons.swift cuts the icon shape.

Each icon is one whole character standing free on a smooth colored sweep, turned a little to show its depth.
Mote3D's creature has one finished eye and one that is still dots and sticks. The Viewer creature is finished.
The "small" drawings are framed closer with heavier features, for 16 and 32 pixel icons.

Usage: Blender -b --factory-startup --python icon_scene.py -- APP SIZE OUTPUT.png PIXELS [BACKGROUND]
APP is mote3d or viewer. SIZE is large or small. BACKGROUND is a hex color to try.
"""

import math
import sys

import addon_utils
import bpy
from mathutils import Vector

BACKGROUNDS = {"mote3d": "#7b57f0", "viewer": "#1c7fe2"}
LIME, ORANGE, INK = "#b4ea3c", "#ff6a1a", "#15121f"

app, size, output_path, pixels, *options = sys.argv[sys.argv.index("--") + 1 :]
if app not in BACKGROUNDS or size not in ("large", "small"):
    sys.exit("APP must be mote3d or viewer, and SIZE must be large or small.")
is_small = size == "small"
background_color = options[0] if options else BACKGROUNDS[app]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def linear_color(hex_color):
    channels = [int(hex_color[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels], 1)


def material(name, color, roughness=0.4, subsurface=0.0, coat=0.0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    shader = next(n for n in result.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = linear_color(color)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Subsurface Weight"].default_value = subsurface
    shader.inputs["Subsurface Scale"].default_value = 0.15
    shader.inputs["Coat Weight"].default_value = coat
    return result


lime = material("lime", LIME, 0.34, 0.2, 0.4)
white, ink = material("white", "#ffffff", 0.25, 0, 0.5), material("ink", INK, 0.2, 0, 0.6)
orange = material("orange", ORANGE, 0.36, 0, 0.3)
smile_thickness = 0.14 if is_small else 0.1


def finish(shape, surface):
    shape.data.materials.append(surface)
    bpy.context.view_layer.objects.active = shape
    bpy.ops.object.shade_smooth()
    return shape


def sphere(center, radius, surface):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=radius, location=center)
    return finish(bpy.context.object, surface)


def cylinder(start, end, radius, surface, bevel=0.0):
    start, end = Vector(start), Vector(end)
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=(end - start).length, location=(start + end) / 2, vertices=96)
    shape = bpy.context.object
    shape.rotation_mode = "QUATERNION"
    shape.rotation_quaternion = (end - start).to_track_quat("Z", "Y")
    if bevel:
        add_bevel(shape, bevel)
    return finish(shape, surface)


def add_bevel(shape, width):
    edge = shape.modifiers.new("edge", "BEVEL")
    edge.width, edge.segments = width, 8
    shape.modifiers.new("normals", "WEIGHTED_NORMAL")


def eye(center, radius):
    sphere(center, radius, white)
    x, y, z = center
    sphere((x + radius * 0.08, y - radius * 0.62, z), radius * 0.62, ink)
    sphere((x - radius * 0.14, y - radius * 1.16, z + radius * 0.26), radius * 0.15, white)


def smile(shape, center, radius):
    """Lays a smile on the shape. Each point is moved forward to the surface behind it."""
    bpy.context.view_layer.update()
    to_shape = shape.matrix_world.inverted()
    path = []
    for step in range(41):
        angle = math.pi * (1.08 + 0.84 * step / 40)
        x, z = center[0] + math.cos(angle) * radius, center[1] + math.sin(angle) * radius * 0.85
        was_hit, location, _, _ = shape.ray_cast(to_shape @ Vector((x, -10, z)), to_shape.to_3x3() @ Vector((0, 1, 0)))
        if not was_hit:
            raise RuntimeError(f"The smile misses the shape at {x:.2f}, {z:.2f}.")
        path.append((x, (shape.matrix_world @ location).y - smile_thickness * 0.25, z))
    curve = bpy.data.curves.new("smile", "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution = "3D", smile_thickness, 12
    line = curve.splines.new("POLY")
    line.points.add(len(path) - 1)
    for point, position in zip(line.points, path):
        point.co = (*position, 1)
    line.use_smooth = True
    curve.materials.append(ink)
    bpy.context.collection.objects.link(bpy.data.objects.new("smile", curve))
    for end in (path[0], path[-1]):
        sphere(end, smile_thickness, ink)


def creature(has_both_eyes):
    eye_height = 2.85
    left = [(-0.6, 0, 2.0, 0.46), (-0.74, 0, 2.35, 0.42), (-0.82, -0.05, eye_height, 0.68)]
    right = [(-x, y, z, radius) for x, y, z, radius in left] if has_both_eyes else [(0.58, 0, 1.88, 0.42)]
    shape = bpy.data.metaballs.new("creature")
    shape.resolution = shape.render_resolution = 0.045
    shape.threshold = 0.35
    for x, y, z, radius in [(0, 0, 0.55, 1.55), (0, 0, 0.85, 1.45), (0, -0.05, 1.35, 1.2), *left, *right]:
        element = shape.elements.new()
        element.co, element.radius = (x, y, z), radius * 1.32
    shape.materials.append(lime)
    body = bpy.data.objects.new("creature", shape)
    bpy.context.collection.objects.link(body)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.convert(target="MESH")
    body = bpy.context.object
    for side in (-1, 1) if has_both_eyes else (-1,):
        eye((side * 0.84, -0.38, eye_height + 0.03), 0.48 if is_small else 0.43)
    return body


def group(before, location=(0, 0, 0), turn=0.0, scale=1.0):
    """Moves everything made since before as one piece."""
    holder = bpy.data.objects.new("group", None)
    bpy.context.collection.objects.link(holder)
    for shape in set(bpy.data.objects) - before - {holder}:
        if shape.parent is None:
            shape.parent = holder
    holder.location, holder.rotation_euler, holder.scale = location, (0, 0, turn), (scale,) * 3


def build_creature():
    before = set(bpy.data.objects)
    smile(creature(has_both_eyes=app == "viewer"), (0, 1.3), 0.5)
    if app == "mote3d":
        dots = [((0.56, -0.72, 1.98), 0.3), ((0.95, -0.4, 2.92), 0.46)] if is_small else [
            ((0.48, -0.88, 1.82), 0.28), ((0.7, -0.66, 2.38), 0.25), ((0.98, -0.4, 3.02), 0.46)
        ]
        for (start, _), (end, _) in zip(dots, dots[1:]):
            cylinder(start, end, 0.16 if is_small else 0.13, white)
        for center, radius in dots:
            sphere(center, radius, orange)
    group(before, turn=0.2, scale=1.06)


def sweep(color):
    """A floor that curves up into a wall, so the background has no edge."""
    radius, wall = 2.5, 3.5
    profile = [(-20, 0), *((wall + math.sin(a) * radius, radius - math.cos(a) * radius)
                           for a in (math.pi / 2 * step / 32 for step in range(33))), (wall + radius, 20)]
    vertices = [(x, y, z) for y, z in profile for x in (-20, 20)]
    faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(profile) - 1)]
    mesh = bpy.data.meshes.new("sweep")
    mesh.from_pydata(vertices, [], faces)
    shape = bpy.data.objects.new("sweep", mesh)
    bpy.context.collection.objects.link(shape)
    finish(shape, material("sweep", color, 0.85))


def area_light(location, energy, size, color):
    light = bpy.data.lights.new("light", "AREA")
    light.shape, light.energy, light.size, light.color = "DISK", energy, size, linear_color(color)[:3]
    holder = bpy.data.objects.new("light", light)
    bpy.context.collection.objects.link(holder)
    holder.location = location
    holder.rotation_euler = (Vector((0, 0, 1.6)) - holder.location).to_track_quat("-Z", "Y").to_euler()


sweep(background_color)
build_creature()

camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
bpy.context.collection.objects.link(camera)
camera.location = (0, -13, 4.2)
camera.rotation_euler = (Vector((0.05, 0, 1.62)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.lens = 112 if is_small else 100
scene.camera = camera

area_light((-5, -5, 7.5), 900, 1.5, "#fff4e4")
area_light((5, -9, 2.5), 110, 6.0, "#fff0f6")
area_light((4.5, 3.2, 5.5), 450, 1.5, "#ffffff")
scene.world = bpy.data.worlds.new("world")
scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value, background.inputs[1].default_value = (1, 0.97, 0.94, 1), 0.4

addon_utils.enable("cycles")
scene.render.engine = "CYCLES"
devices = bpy.context.preferences.addons["cycles"].preferences
devices.compute_device_type = "METAL"
devices.get_devices()
for device in devices.devices:
    device.use = True
scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "GPU", 64, True
scene.cycles.seed = 1
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = scene.render.resolution_y = int(pixels)
scene.render.filepath = output_path
bpy.ops.render.render(write_still=True)
