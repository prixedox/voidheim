# Renders the game's app icon from the crashed landing pod (godot/art/pod.glb, built by
# pod.py): the icon is the pod three-quarters on, hatch lit, on a transparent ground (godot/art/icon.png,
# 256 px, and godot/art/icon.ico holding it at every size Windows asks for, for the Windows export). The
# boot splash is the key image (godot/art/key_art.png, v13 Y2), captured from the title: --capture=key_art.
# Run: blender -b -P tools/blender/icon.py
import math
import os
import struct
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import link  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
ART = ROOT + "/godot/art/"


def scene_with_pod():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=ART + "pod.glb")
    pods = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    # The pod is y-up in its glb; Blender's importer turns that to z-up already. Tilt it as it lies crashed.
    for o in pods:
        o.rotation_euler = (math.radians(4), math.radians(-8), math.radians(20))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.view_settings.view_transform = "AgX"
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.5
    sun.data.color = (1.0, 0.86, 0.7)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-35))
    rim = link(bpy.data.objects.new("Rim", bpy.data.lights.new("Rim", "SUN")))
    rim.data.energy = 1.5
    rim.data.color = (0.5, 0.8, 1.0)
    rim.rotation_euler = (math.radians(70), 0, math.radians(160))
    return scene


def camera(scene, at, target, lens):
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.location = at
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scene.camera = cam


def sky(scene, colour, strength):
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = colour
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = strength
    scene.world = world


ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)


def write_ico(png_path, ico_path):
    # An ICO may hold PNGs as they are (Windows Vista on): one per size Windows asks for (the export warns
    # of any missing), scaled down from the 256 px render; 256 is written as 0 in the directory entry.
    import os
    import tempfile
    pngs = []
    for size in ICO_SIZES:
        if size == 256:
            pngs.append(open(png_path, "rb").read())
            continue
        image = bpy.data.images.load(png_path)
        image.scale(size, size)
        tmp = os.path.join(tempfile.gettempdir(), "outhold_icon_%d.png" % size)
        image.filepath_raw = tmp
        image.file_format = "PNG"
        image.save()
        bpy.data.images.remove(image)
        pngs.append(open(tmp, "rb").read())
        os.remove(tmp)
    header = struct.pack("<HHH", 0, 1, len(pngs))
    offset = 6 + 16 * len(pngs)
    entries = b""
    for size, data in zip(ICO_SIZES, pngs):
        side = 0 if size == 256 else size
        entries += struct.pack("<BBBBHHII", side, side, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    with open(ico_path, "wb") as f:
        f.write(header + entries + b"".join(pngs))


# Icon: transparent, square, the pod filling it.
scene = scene_with_pod()
sky(scene, (0.6, 0.45, 0.35, 1), 0.5)
scene.render.film_transparent = True
scene.render.resolution_x = 256
scene.render.resolution_y = 256
camera(scene, (8.4, -8.4, 4.6), (0, 0, -0.1), 50)
scene.render.filepath = ART + "icon.png"
bpy.ops.render.render(write_still=True)
write_ico(ART + "icon.png", ART + "icon.ico")
