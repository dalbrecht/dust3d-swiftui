"""Renders the whole cast turning on a shared stage: 4 seconds of idle, then 4 seconds of each character's other clip.

Usage: Blender -b --factory-startup --python turntable.py -- MODELS_DIR OUTPUT [still]
OUTPUT is a .mp4, or with "still" a .png of the first frame with every character at a three-quarter angle.
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

models, output, *options = sys.argv[sys.argv.index("--") + 1 :]
is_still = "still" in options
RATE, HALF = 24, 96
CAST = (("alien", "cheer", -1.95), ("camel", "walk", -0.62), ("cockatoo", "fly", 0.72), ("dragon", "dance", 2.05))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps, scene.frame_start, scene.frame_end = RATE, 1, 2 * HALF


def linear_color(hex_color):
    channels = [int(hex_color[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels], 1)


def add_strip(track, clip, start, end):
    length = clip.frame_range[1] - clip.frame_range[0]
    strip = track.strips.new(clip.name, start, clip)
    if clip.slots:
        strip.action_slot = clip.slots[0]
    strip.repeat = (end - start) / length


for name, move, x in CAST:
    before, known = set(scene.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(Path(models) / f"{name}.glb"))
    added = set(scene.objects) - before
    armature = next(o for o in added if o.type == "ARMATURE")
    for shape in added:
        if shape.type == "MESH" and not shape.find_armature():
            shape.hide_render = True
    clips = {clip.name.split(".")[0]: clip for clip in set(bpy.data.actions) - known}
    armature.animation_data.action = None
    for track in list(armature.animation_data.nla_tracks):
        armature.animation_data.nla_tracks.remove(track)
    add_strip(armature.animation_data.nla_tracks.new(), clips["idle"], 1, HALF + 1)
    add_strip(armature.animation_data.nla_tracks.new(), clips[move], HALF + 1, 2 * HALF + 1)
    stand = bpy.data.objects.new(f"{name} stand", None)
    scene.collection.objects.link(stand)
    for shape in added:
        if shape.parent is None:
            shape.parent = stand
    stand.location.x = x
    start = math.radians(28)
    stand.rotation_euler.z = start
    if not is_still:
        for frame in range(1, 2 * HALF + 1):
            stand.rotation_euler.z = start + 2 * math.pi * (frame - 1) / (2 * HALF)
            stand.keyframe_insert("rotation_euler", index=2, frame=frame)

bend, wall = 1.5, 3.0
profile = [(-30, 0), *((wall + math.sin(a) * bend, bend - math.cos(a) * bend) for a in (math.pi / 64 * k for k in range(33))), (wall + bend, 30)]
mesh = bpy.data.meshes.new("stage")
mesh.from_pydata([(x, y, z) for y, z in profile for x in (-30, 30)], [], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(profile) - 1)])
stage = bpy.data.objects.new("stage", mesh)
scene.collection.objects.link(stage)
paint = bpy.data.materials.new("stage")
paint.use_nodes = True
shader = next(n for n in paint.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
shader.inputs["Base Color"].default_value, shader.inputs["Roughness"].default_value = linear_color("#3f93e8"), 0.9
mesh.materials.append(paint)

camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
scene.collection.objects.link(camera)
camera.location = (0, -11, 2.6)
camera.rotation_euler = (Vector((0.05, 0, 0.55)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.lens = 72
scene.camera = camera
for location, energy, size in (((-4, -5, 6), 520, 2.5), ((5, -7, 3), 160, 6), ((4, 3, 5), 220, 2)):
    light = bpy.data.lights.new("light", "AREA")
    light.energy, light.size, light.shape = energy, size, "DISK"
    holder = bpy.data.objects.new("light", light)
    scene.collection.objects.link(holder)
    holder.location = location
    holder.rotation_euler = (Vector((0, 0, 0.5)) - holder.location).to_track_quat("-Z", "Y").to_euler()
scene.world = bpy.data.worlds.new("world")
scene.world.use_nodes = True
sky = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
sky.inputs[0].default_value, sky.inputs[1].default_value = (1, 0.97, 0.94, 1), 0.55

scene.render.engine = "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 64 if is_still else 16
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x, scene.render.resolution_y = (1920, 760) if is_still else (1280, 508)
scene.render.filepath = output
if is_still:
    bpy.ops.render.render(write_still=True)
else:
    scene.render.image_settings.media_type = "VIDEO"
    scene.render.image_settings.file_format = "FFMPEG"
    scene.render.ffmpeg.format, scene.render.ffmpeg.codec = "MPEG4", "H264"
    scene.render.ffmpeg.constant_rate_factor = "HIGH"
    bpy.ops.render.render(animation=True)
