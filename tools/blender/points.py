# Builds the points of interest scattered across a world into godot/art/points.glb, each standing on its
# origin with y up in the game's frame:
# - "beacon": a signal mast on a splayed tripod over a battery box, a dish and a lamp at its head;
# - "supply_cache": a rugged drop crate strapped shut, a spare canister lashed beside it;
# - "probe": a crashed lander, its body crumpled to one side, a heat shield cracked under it, legs
#   buckled and its antenna snapped;
# - "cave_mouth": a heap of boulders arched over a dark opening into the ground;
# - "supply_drop": a drop capsule come down hard, tipped in its crater, its orange chute spread behind;
# - "survey_tower": a Holder survey mast, a lattice tower with a sensor dome and a lamp on top;
# - "outpost": an abandoned prefab shelter, its door shut, a fallen mast and crates by the wall.
# Painted in game by slot: "Hull" (the white-grey casing), "Trim" (the orange frontier paint), "Dark"
# (bare metal and the cave's darkness), "Light" (glows while there is something to find) and "Rock".
# Run: blender -b -P tools/blender/points.py -- [--preview out.png] [--out path]
import math
import os
import random
import sys

import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, carved, cyl, export, join, lathe, material, preview, soft, torus, wear  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/points.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(11)

HULL = material("Hull", (0.62, 0.62, 0.6), 0.45, 0.2)
TRIM = material("Trim", (0.85, 0.32, 0.06), 0.4, 0.1)
DARK = material("Dark", (0.03, 0.03, 0.035), 0.6, 0.6)
LIGHT = material("Light", (1.0, 0.55, 0.2), 0.3, emit=(1.0, 0.5, 0.15))
ROCK = material("Rock", (0.3, 0.27, 0.25), 0.9)


def beacon():
    parts = []
    for i in range(3):
        a = 2 * math.pi * i / 3
        foot = (math.cos(a) * 1.1, 0.0, math.sin(a) * 1.1)
        parts.append(cyl(foot, (0, 1.6, 0), 0.05, DARK, verts=10))
        parts.append(box((foot[0], 0.05, foot[2]), (0.28, 0.1, 0.28), DARK))
    parts.append(box((0, 0.35, 0), (0.7, 0.55, 0.5), HULL, bevel=0.03))
    parts.append(box((0, 0.35, 0.26), (0.5, 0.12, 0.03), TRIM))
    parts.append(cyl((0, 0.6, 0), (0, 4.0, 0), 0.07, HULL, verts=12))
    for y in (1.4, 2.3, 3.2):
        parts.append(cyl((0, y, 0), (0, y + 0.12, 0), 0.12, TRIM, verts=12))
    # A dish turned out to one side, on a short arm.
    parts.append(cyl((0, 3.3, 0), (0.45, 3.45, 0), 0.03, DARK, verts=8))
    dish = lathe([(0.0, 0.0), (0.18, 0.02), (0.34, 0.08), (0.42, 0.15)], HULL, steps=24, thickness=0.02)
    dish.rotation_euler = (0, math.radians(-70), 0)
    dish.location = (0.5, 0, 3.5)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    parts.append(dish)
    parts.append(cyl((0, 4.0, 0), (0, 4.2, 0), 0.16, DARK, verts=16))
    parts.append(soft(cyl((0, 4.2, 0), (0, 4.5, 0), 0.12, LIGHT, verts=12), 1))
    parts.append(cyl((0, 4.5, 0), (0, 4.55, 0), 0.16, DARK, verts=16))
    parts.append(torus((0, 4.35, 0), (0, 1, 0), 0.17, 0.02, DARK))
    return join("beacon", parts)


def supply_cache():
    parts = [carved(box((0, 0.45, 0), (1.5, 0.9, 0.95), HULL, bevel=0.0), 0.06)]
    for x in (-0.5, 0.5):
        parts.append(box((x, 0.45, 0), (0.12, 0.94, 0.99), TRIM, bevel=0.01))
    parts.append(box((0, 0.91, 0), (1.3, 0.04, 0.75), DARK))
    for x in (-0.78, 0.78):
        parts.append(box((x, 0.6, 0), (0.06, 0.08, 0.4), DARK))
    parts.append(box((0, 0.6, 0.49), (0.3, 0.12, 0.02), LIGHT))
    # A spare canister lying beside it, lashed to the crate.
    parts.append(soft(cyl((0.9, 0.22, 0.8), (-0.3, 0.22, 0.85), 0.2, TRIM, verts=16), 1))
    parts.append(cyl((-0.3, 0.22, 0.85), (-0.42, 0.22, 0.855), 0.08, DARK, verts=10))
    return join("supply_cache", parts)


def probe():
    body = lathe([(0.0, 0.0), (0.55, 0.05), (0.62, 0.3), (0.55, 0.65), (0.3, 0.9), (0.0, 0.95)], HULL, steps=32)
    # Crumpled on its downhill side where it hit.
    for v in body.data.vertices:
        if v.co.x > 0.2:
            v.co.x -= 0.25 * (v.co.x - 0.2) * (1.0 + noise.noise(v.co * 4.0))
            v.co.z += 0.05 * noise.noise(v.co * 6.0 + Vector((3, 0, 0)))
    wear(body)
    parts = [body]
    shield = lathe([(0.0, -0.08), (0.72, 0.0), (0.7, 0.06), (0.0, 0.02)], DARK, steps=32)
    parts.append(shield)
    parts.append(torus((0, 0.45, 0), (0, 1, 0), 0.6, 0.04, TRIM))
    parts.append(box((0, 0.5, 0.58), (0.22, 0.16, 0.04), LIGHT))
    # Legs, two buckled under it and one still braced.
    for i, bend in enumerate((0.0, 0.5, 0.9)):
        a = 2 * math.pi * i / 3 + 0.4
        hip = (math.cos(a) * 0.5, 0.25, math.sin(a) * 0.5)
        knee = (math.cos(a) * 0.95, 0.15 - bend * 0.1, math.sin(a) * 0.95)
        foot = (math.cos(a + bend) * 1.15, -0.05, math.sin(a + bend) * 1.15)
        parts.append(cyl(hip, knee, 0.035, DARK, verts=8))
        parts.append(cyl(knee, foot, 0.03, DARK, verts=8))
        parts.append(cyl(foot, (foot[0], foot[1] + 0.04, foot[2]), 0.1, HULL, verts=12))
    # The snapped antenna, its broken end hanging.
    parts.append(cyl((0, 0.9, 0), (0.1, 1.5, 0.05), 0.025, DARK, verts=8))
    parts.append(cyl((0.1, 1.5, 0.05), (0.45, 1.35, 0.2), 0.02, DARK, verts=8))
    return join("probe", parts)


def cave_mouth():
    parts = []
    # Boulders heaped in an arch over the opening and spilling out to either side.
    for i in range(15):
        t = i / 14
        a = math.pi * t
        r = random.uniform(0.7, 1.15)
        at = (math.cos(a) * 2.2, math.sin(a) * 2.0 - 0.2, random.uniform(-0.3, 0.4))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=(at[0], -at[2], at[1]))
        rock = bpy.context.active_object
        for v in rock.data.vertices:
            v.co *= 1.0 + 0.3 * noise.noise(v.co * 1.7 + Vector((i, 0, 0)))
        rock.scale = (random.uniform(0.9, 1.3), random.uniform(0.8, 1.2), random.uniform(0.7, 1.0))
        bpy.context.view_layer.objects.active = rock
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        rock.data.materials.append(ROCK)
        parts.append(carved(rock, 0.05))
    for x in (-3.4, 3.2):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.8, location=(x, 0.4, 0.2))
        rock = bpy.context.active_object
        rock.data.materials.append(ROCK)
        parts.append(carved(rock, 0.05))
    # The dark of the tunnel, set back in the arch and sloping down into the ground.
    hole = lathe([(0.0, 0.0), (1.6, 0.0)], DARK, steps=24)
    hole.scale = (1.0, 1.0, 1.15)
    hole.rotation_euler = (math.radians(80), 0, 0)
    hole.location = (0, 0.6, 0.6)
    bpy.context.view_layer.objects.active = hole
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    parts.append(hole)
    out = join("cave_mouth", parts)
    wear(out, 0.4)
    return out


def supply_drop():
    # Built upright, then tipped over into its crater as one piece.
    pod = [lathe([(0.0, 0.0), (0.55, 0.05), (0.75, 0.5), (0.75, 1.4), (0.5, 1.75), (0.0, 1.8)], HULL, steps=28)]
    for y in (0.7, 1.2):
        pod.append(cyl((0, y, 0), (0, y + 0.14, 0), 0.77, TRIM, verts=28))
    pod.append(box((0, 1.0, 0.74), (0.3, 0.12, 0.06), LIGHT))
    for i in range(3):
        a = 2 * math.pi * i / 3
        pod.append(box((math.cos(a) * 0.72, 0.25, math.sin(a) * 0.72), (0.08, 0.5, 0.35), DARK, rot=(0, -a, 0)))
    capsule = join("supply_drop_pod", pod)
    capsule.rotation_euler = (math.radians(70), 0, math.radians(15))
    capsule.location = (0, 0.6, 0.35)
    bpy.context.view_layer.objects.active = capsule
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    wear(capsule)
    parts = [capsule]
    # The chute: a sheet of orange cloth crumpled over the ground behind the capsule.
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=14, y_subdivisions=14, size=3.2, location=(0.4, 2.2, 0.05))
    chute = bpy.context.active_object
    for v in chute.data.vertices:
        v.co.z = 0.18 * max(0.0, noise.noise(v.co * 1.3 + Vector((5, 1, 0))) + 0.3)
    chute.data.materials.append(TRIM)
    parts.append(soft(chute, 1))
    for x in (-0.6, 0.6):
        parts.append(cyl((x * 0.4, 0.6, -0.5), (x * 1.4, 0.05, -1.8), 0.012, DARK, verts=4))
    return join("supply_drop", parts)


def survey_tower():
    parts = []
    top = 7.4
    for i in range(4):
        a = math.pi / 2 * i + math.pi / 4
        foot = (math.cos(a) * 1.0, 0.0, math.sin(a) * 1.0)
        head = (math.cos(a) * 0.35, top, math.sin(a) * 0.35)
        parts.append(cyl(foot, head, 0.06, DARK, verts=8))
        parts.append(box((foot[0], 0.08, foot[2]), (0.35, 0.16, 0.35), HULL))
    for k in range(6):
        y0, y1 = k * top / 6, (k + 1) * top / 6
        r0, r1 = 1.0 - 0.65 * y0 / top, 1.0 - 0.65 * y1 / top
        for i in range(4):
            a0 = math.pi / 2 * i + math.pi / 4
            a1 = a0 + math.pi / 2
            parts.append(cyl((math.cos(a0) * r0, y0, math.sin(a0) * r0), (math.cos(a1) * r1, y1, math.sin(a1) * r1), 0.025, DARK, verts=6))
    parts.append(cyl((0, top, 0), (0, top + 0.25, 0), 0.6, HULL, verts=20))
    parts.append(cyl((0, top + 0.05, 0), (0, top + 0.15, 0), 0.62, TRIM, verts=20))
    dome = lathe([(0.45, 0.0), (0.42, 0.2), (0.25, 0.4), (0.0, 0.46)], HULL, steps=20)
    dome.location = (0, 0, top + 0.25)
    bpy.context.view_layer.objects.active = dome
    bpy.ops.object.transform_apply(location=True)
    parts.append(dome)
    parts.append(soft(cyl((0, top + 0.7, 0), (0, top + 0.9, 0), 0.1, LIGHT, verts=12), 1))
    parts.append(box((0, 0.5, 0), (0.6, 0.8, 0.5), HULL, bevel=0.03))
    parts.append(box((0, 0.6, 0.26), (0.35, 0.1, 0.03), TRIM))
    return join("survey_tower", parts)


def outpost():
    parts = [carved(box((0, 1.25, 0), (4.0, 2.5, 3.0), HULL, bevel=0.0), 0.08)]
    parts.append(box((0, 2.55, 0), (4.3, 0.12, 3.3), DARK))
    for x in (-1.0, 0.0, 1.0):
        parts.append(box((x * 1.3, 1.25, 1.51), (0.08, 2.5, 0.04), DARK))
    parts.append(box((0.6, 1.0, 1.52), (0.9, 2.0, 0.06), TRIM, bevel=0.01))
    parts.append(box((0.6, 2.15, 1.55), (0.4, 0.1, 0.04), LIGHT))
    parts.append(box((-1.3, 1.6, 1.53), (0.8, 0.5, 0.03), DARK))
    for i, (x, z) in enumerate(((-2.5, 0.6), (-2.6, -0.4), (-2.45, 0.1))):
        parts.append(carved(box((x, 0.3 + 0.6 * (i == 2), z), (0.7, 0.6, 0.7), TRIM if i == 1 else HULL, bevel=0.0), 0.03))
    # A mast that toppled across the roof.
    parts.append(cyl((1.6, 2.6, -1.2), (-1.8, 3.3, 0.6), 0.05, DARK, verts=8))
    parts.append(cyl((-1.8, 3.3, 0.6), (-2.2, 3.1, 0.9), 0.12, HULL, verts=10))
    return join("outpost", parts)


made = [beacon(), supply_cache(), probe(), cave_mouth(), supply_drop(), survey_tower(), outpost()]
if PREVIEW:
    preview(PREVIEW, made, 5.0, camera=(1.0, -22.0, 6.0), target=(0, 0, 1.8), lens=32)
export(OUT)
for o in made:
    print(o.name, len(o.data.polygons), "faces")
