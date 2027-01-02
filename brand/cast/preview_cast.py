"""Renders a contact sheet of one character: four views, then four frames of each clip.

Usage: Blender -b --factory-startup --python preview_cast.py -- MODEL.glb SHEET.png [TILE_PIXELS]
"""

import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

model_path, sheet_path, *options = sys.argv[sys.argv.index("--") + 1 :]
tile = int(options[0]) if options else 300

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=model_path)
armature = next(o for o in scene.objects if o.type == "ARMATURE")
meshes = [o for o in scene.objects if o.type == "MESH" and o.find_armature()]
for shape in [o for o in scene.objects if o.type == "MESH" and o not in meshes]:
    shape.hide_render = True
clips = sorted(bpy.data.actions, key=lambda a: a.name)

corners = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
low = Vector([min(c[i] for c in corners) for i in range(3)])
high = Vector([max(c[i] for c in corners) for i in range(3)])
size = high - low
center, reach = (low + high) / 2, max(size.z, math.hypot(size.x, size.y) * 0.9) * 1.1

camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", reach
scene.collection.objects.link(camera)
scene.camera = camera
for angles, strength in (((50, 0, -35), 3.0), ((70, 0, 50), 0.9)):
    light = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    light.data.energy, light.data.angle = strength, 0.3
    light.rotation_euler = [math.radians(a) for a in angles]
    scene.collection.objects.link(light)
scene.world = bpy.data.worlds.new("world")
scene.world.use_nodes = True
sky = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
sky.inputs[0].default_value, sky.inputs[1].default_value = (0.82, 0.88, 0.95, 1), 0.7
scene.render.engine = "BLENDER_EEVEE"
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = scene.render.resolution_y = tile


def shoot(yaw, pitch=12):
    """Renders from this angle and returns the pixels. Yaw 0 is the front."""
    yaw, pitch = math.radians(yaw), math.radians(pitch)
    offset = Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
    camera.location = center + offset * 6
    camera.rotation_euler = (-offset).to_track_quat("-Z", "Y").to_euler()
    path = os.path.join(tempfile.gettempdir(), f"cast-{os.getpid()}.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(path)
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(tile, tile, 4)
    bpy.data.images.remove(image)
    os.remove(path)
    return pixels


def rest():
    if armature.animation_data:
        armature.animation_data.action = None
        for track in armature.animation_data.nla_tracks:
            track.mute = True
    for bone in armature.pose.bones:
        bone.matrix_basis.identity()


rest()
rows = [[shoot(yaw) for yaw in (0, 40, 90, 180)]]
for clip in clips:
    rest()
    armature.animation_data.action = clip
    if clip.slots:
        armature.animation_data.action_slot = clip.slots[0]
    start, end = clip.frame_range
    row = []
    for step in range(4):
        scene.frame_set(round(start + (end - start) * step / 4))
        row.append(shoot(35))
    rows.append(row)
pixels = np.concatenate([np.concatenate(row, axis=1) for row in reversed(rows)], axis=0)
sheet = bpy.data.images.new("sheet", pixels.shape[1], pixels.shape[0])
sheet.pixels = pixels.ravel()
sheet.filepath_raw, sheet.file_format = sheet_path, "PNG"
sheet.save()
