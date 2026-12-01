# Renders the game's app icon and boot splash from the crashed landing pod (godot/art/pod.glb, built by
# pod.py): the icon is the pod three-quarters on, hatch lit, on a transparent ground (godot/art/icon.png,
# 256 px, and godot/art/icon.ico wrapping that PNG for the Windows export); the splash is the pod on a dusk
# horizon with the name above it (godot/art/splash.png, 1280 x 720).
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


def write_ico(png_path, ico_path):
    # An ICO may hold a PNG as is (Windows Vista on); 256 px is written as 0 in the directory entry.
    data = open(png_path, "rb").read()
    header = struct.pack("<HHH", 0, 1, 1)
    entry = struct.pack("<BBBBHHII", 0, 0, 0, 0, 1, 32, len(data), 6 + 16)
    with open(ico_path, "wb") as f:
        f.write(header + entry + data)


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

# Splash: the pod on a dusk horizon, the name above it.
scene = scene_with_pod()
sky(scene, (0.32, 0.16, 0.1, 1), 0.7)
bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -2.4))
ground = bpy.context.active_object
mat = bpy.data.materials.new("Ground")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.42, 0.27, 0.18, 1)
mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.95
ground.data.materials.append(mat)
bpy.ops.object.text_add(location=(0, 4, 5.6))
title = bpy.context.active_object
title.data.body = "OUTHOLD"
title.data.align_x = "CENTER"
title.data.size = 2.2
title.data.extrude = 0.05
title.rotation_euler = (math.radians(80), 0, 0)
title.visible_shadow = False
tmat = bpy.data.materials.new("Title")
tmat.use_nodes = True
nodes = tmat.node_tree.nodes
nodes["Principled BSDF"].inputs["Base Color"].default_value = (1.0, 0.55, 0.12, 1)
nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.45, 0.08, 1)
nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 2.0
title.data.materials.append(tmat)
scene.render.film_transparent = False
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
camera(scene, (0, -21, 2.0), (0, 0, 2.3), 35)
scene.render.filepath = ART + "splash.png"
bpy.ops.render.render(write_still=True)
