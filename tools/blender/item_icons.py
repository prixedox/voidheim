# Renders the item icons (v13 Y1): one faceted stand-in model for each kind of item ItemIcon knows (gear a
# blade, food a round, a stim a vial, a module a cut gem, a kit a strapped crate, ore a rough lump, a bar an
# ingot, a part a bolted plate, anything else a canister), in a fixed light and three-quarter angle on a
# transparent ground, in pale grey with dark details, so the game tints each item's icon its own colour
# (ItemIcon.color_of) and the dark parts stay dark. Writes godot/art/icons/<kind>.png, 128 px.
# Run: blender -b -P tools/blender/item_icons.py
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, link, material  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/icons/"
SIZE = 128


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.render.film_transparent = True
    scene.render.resolution_x = SIZE
    scene.render.resolution_y = SIZE
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.62, 0.66, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.35
    scene.world = world
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(50), 0, math.radians(-40))
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.6
    cam.location = (3.0, -4.0, 3.2)
    cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return scene


def flat_all():
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            for p in o.data.polygons:
                p.use_smooth = False


def lump(mat, seed):
    """A rough, faceted lump: an icosphere with its points pushed in and out."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.85, location=(0, 0, 0))
    o = bpy.context.active_object
    rng = random.Random(seed)
    for v in o.data.vertices:
        v.co *= rng.uniform(0.75, 1.15)
    o.scale = (1.15, 0.95, 0.8)
    o.data.materials.append(mat)
    return o


def frustum(at, r_low, r_top, depth, verts, mat, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r_low, radius2=r_top, depth=depth, location=at, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    o.data.materials.append(mat)
    return o


def shape(kind, pale, dark):
    if kind == "ore":
        lump(pale, 3)
    elif kind == "bar":
        frustum((0, 0, 0), 0.9, 0.62, 0.55, 4, pale, scale=(1.4, 0.7, 1.0), rot=(0, 0, math.radians(45)))
    elif kind == "part":
        box((0, 0, 0), (1.9, 0.16, 1.3), pale)
        for x in (-0.65, 0.65):
            for z in (-0.4, 0.4):
                cyl((x, 0.06, z), (x, 0.16, z), 0.11, dark, verts=6)
    elif kind == "gear":
        tilt = math.radians(40)
        d = Vector((math.sin(tilt), 0, math.cos(tilt)))
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=d * 0.35, rotation=(0, tilt, 0))
        blade = bpy.context.active_object
        blade.scale = (0.4, 0.1, 1.7)
        blade.data.materials.append(pale)
        frustum(tuple(d * 1.4), 0.28, 0.0, 0.4, 4, pale, rot=(0, tilt, 0))
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=d * -0.45, rotation=(0, tilt, 0))
        guard = bpy.context.active_object
        guard.scale = (1.0, 0.2, 0.18)
        guard.data.materials.append(dark)
        frustum(tuple(d * -0.85), 0.14, 0.14, 0.7, 6, dark, rot=(0, tilt, 0))
    elif kind == "food":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.8, location=(0, 0, 0))
        o = bpy.context.active_object
        o.scale = (1.0, 1.0, 0.85)
        o.data.materials.append(pale)
        frustum((0.15, 0.1, 0.72), 0.22, 0.0, 0.5, 4, dark, rot=(math.radians(20), 0, 0))
    elif kind == "stim":
        cyl((0, -0.9, 0), (0, 0.55, 0), 0.38, pale, verts=8)
        cyl((0, 0.55, 0), (0, 0.95, 0), 0.26, dark, verts=8)
        cyl((0, -0.9, 0), (0, -1.15, 0), 0.08, dark, verts=6)
    elif kind == "module":
        frustum((0, 0, 0.3), 0.85, 0.0, 0.9, 6, pale)
        frustum((0, 0, -0.45), 0.0, 0.85, 0.6, 6, pale)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.95, minor_radius=0.07, major_segments=12, minor_segments=4, location=(0, 0, -0.15))
        bpy.context.active_object.data.materials.append(dark)
    elif kind == "kit":
        box((0, 0, 0), (1.8, 1.2, 1.3), pale)
        box((0, 0, 0), (1.84, 1.24, 0.16), dark)
        box((0, 0, 0), (0.16, 1.24, 1.34), dark)
    else:
        cyl((0, -0.85, 0), (0, 0.75, 0), 0.62, pale, verts=8)
        cyl((0, 0.75, 0), (0, 0.95, 0), 0.4, dark, verts=8)
        cyl((0, -0.2, 0), (0, 0.1, 0), 0.64, dark, verts=8)


def main():
    os.makedirs(OUT, exist_ok=True)
    for kind in ["gear", "food", "stim", "module", "kit", "ore", "bar", "part", "other"]:
        scene = fresh()
        pale = material("Pale", (0.82, 0.82, 0.82), 0.7)
        dark = material("Dark", (0.08, 0.08, 0.09), 0.6)
        shape(kind, pale, dark)
        flat_all()
        scene.render.filepath = OUT + kind + ".png"
        bpy.ops.render.render(write_still=True)
        print("icon", kind)


main()
