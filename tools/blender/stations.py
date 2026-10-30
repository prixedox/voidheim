# Builds the crafting stations — the fabricator (a braced workbench with drawers, an angled screen, a
# jointed arm with a gripper, a toolbox, a vise and a coil of cable) and the smelter (a banded furnace on
# a plinth with an arched glowing mouth, a hopper and a capped stack) — into godot/art/stations.glb.
# Parts are in the station's own frame (y up, z toward the player's side, metres) and painted in game
# by material slot: "Metal", "Dark", "Screen", "Hot", "Accent", "Copper".
# Run: blender -b -P tools/blender/stations.py -- [--preview out.png]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
from kit import box, cyl, finish, g, join, material, preview, export  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/stations.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)


METAL = material("Metal", (0.55, 0.57, 0.6), 0.45, 0.6)
DARK = material("Dark", (0.2, 0.2, 0.22), 0.6, 0.4)
SCREEN = material("Screen", (0.2, 0.9, 0.8), 0.2, emit=(0.2, 0.9, 0.8))
HOT = material("Hot", (1.0, 0.45, 0.1), 0.5, emit=(1.0, 0.45, 0.1))
ACCENT = material("Accent", (0.85, 0.3, 0.15), 0.6, 0.2)
COPPER = material("Copper", (0.9, 0.55, 0.2), 0.4, 0.6)


def fabricator():
    p = []
    # The bench: a thick top with a dark inset work surface, legs braced front to back, a drawer unit.
    p.append(box((0, 0.9, 0), (1.8, 0.08, 0.9), METAL, bevel=0.02))
    p.append(box((0.1, 0.945, 0.05), (1.5, 0.012, 0.7), DARK, bevel=0.0))
    for x in (-0.82, 0.82):
        for z in (-0.37, 0.37):
            p.append(box((x, 0.43, z), (0.07, 0.86, 0.07), DARK))
        p.append(box((x, 0.18, 0), (0.05, 0.05, 0.74), DARK))
        p.append(box((x, 0.82, 0), (0.05, 0.06, 0.74), DARK))
    p.append(box((0, 0.18, -0.37), (1.6, 0.05, 0.05), DARK))
    p.append(box((0.48, 0.6, 0.05), (0.55, 0.5, 0.7), METAL, bevel=0.015))
    for i in range(3):
        y = 0.76 - i * 0.16
        p.append(box((0.48, y, 0.405), (0.5, 0.13, 0.02), DARK, bevel=0.006))
        p.append(box((0.48, y, 0.425), (0.16, 0.025, 0.025), METAL, bevel=0.005))
    # The screen on an angled stand at the back, its readout lines, a bezel.
    p.append(box((-0.4, 1.0, -0.36), (0.12, 0.1, 0.1), DARK))
    p.append(box((-0.4, 1.1, -0.38), (0.05, 0.2, 0.05), DARK))
    tilt = (math.radians(-15), 0, 0)
    p.append(box((-0.4, 1.32, -0.37), (0.8, 0.52, 0.05), DARK, rot=tilt, bevel=0.02))
    p.append(box((-0.4, 1.32, -0.34), (0.7, 0.43, 0.01), SCREEN, rot=tilt, bevel=0.0))
    for i in range(4):
        y = 1.44 - i * 0.075
        z = -0.335 + (1.44 - y) * math.tan(math.radians(15))
        p.append(box((-0.47 + i * 0.03, y, z), (0.48 - i * 0.07, 0.02, 0.004), DARK, rot=tilt, bevel=0.0))
    # The arm: a turret base, two jointed links and a gripper reaching over the bench.
    p.append(cyl((0.62, 0.94, -0.25), (0.62, 1.02, -0.25), 0.11, DARK, 24, bevel=0.01))
    p.append(cyl((0.62, 1.02, -0.25), (0.62, 1.1, -0.25), 0.07, METAL, 20))
    joints = [(0.62, 1.12, -0.25), (0.55, 1.62, -0.12), (0.3, 1.38, 0.12)]
    for a, b in zip(joints, joints[1:]):
        p.append(cyl(a, b, 0.04, METAL, 12))
    for j in joints:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.06, location=g(*j))
        p.append(finish(bpy.context.active_object, ACCENT, smooth=True))
    p.append(cyl((0.3, 1.38, 0.12), (0.28, 1.26, 0.14), 0.03, DARK, 10))
    for s in (-1, 1):
        p.append(box((0.28 + s * 0.035, 1.21, 0.14), (0.015, 0.09, 0.03), DARK, bevel=0.004))
    # A toolbox, a coil of cable, a vise at the bench's edge.
    p.append(box((-0.1, 1.04, 0.18), (0.42, 0.18, 0.22), ACCENT, bevel=0.02))
    p.append(box((-0.1, 1.15, 0.18), (0.2, 0.03, 0.03), DARK, bevel=0.008))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.035, major_segments=24, minor_segments=8,
                                     location=g(-0.62, 0.985, 0.2))
    p.append(finish(bpy.context.active_object, COPPER, smooth=True))
    p.append(box((0.82, 0.99, 0.35), (0.1, 0.1, 0.16), DARK, bevel=0.01))
    p.append(box((0.82, 1.06, 0.35), (0.14, 0.05, 0.05), METAL, bevel=0.01))
    return join("fabricator", p)


def smelter():
    p = []
    # A square plinth, the furnace's tapering body, iron bands, a lip at the top.
    p.append(box((0, 0.08, 0), (1.9, 0.16, 1.9), DARK, bevel=0.03))
    p.append(cyl((0, 0.16, 0), (0, 1.6, 0), 0.88, DARK, 32, top=0.66, bevel=0.02))
    for y in (0.4, 1.15):
        r = 0.88 - (y - 0.16) / 1.44 * 0.22 + 0.025
        p.append(cyl((0, y - 0.05, 0), (0, y + 0.05, 0), r, METAL, 32, bevel=0.01))
        for i in range(8):
            a = i * math.tau / 8
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=0.025,
                                                 location=g(math.sin(a) * (r + 0.005), y, math.cos(a) * (r + 0.005)))
            p.append(finish(bpy.context.active_object, DARK, smooth=True))
    p.append(cyl((0, 1.6, 0), (0, 1.7, 0), 0.72, METAL, 32, bevel=0.02))
    # The mouth: an arched iron frame round a glowing opening, a sill below.
    p.append(box((0, 0.55, 0.78), (0.72, 0.56, 0.16), METAL, bevel=0.03))
    p.append(box((0, 0.53, 0.86), (0.54, 0.4, 0.02), HOT, bevel=0.0))
    p.append(cyl((-0.27, 0.83, 0.86), (0.27, 0.83, 0.86), 0.06, METAL, 16))
    p.append(box((0, 0.24, 0.92), (0.7, 0.05, 0.24), METAL, bevel=0.01))
    # The stack: a flared base, the pipe, a band, a cap on struts.
    p.append(cyl((0, 1.7, 0), (0, 1.9, 0), 0.32, METAL, 24, top=0.2))
    p.append(cyl((0, 1.9, 0), (0, 2.75, 0), 0.19, METAL, 24, top=0.17))
    p.append(cyl((0, 2.3, 0), (0, 2.36, 0), 0.205, DARK, 24))
    for i in range(3):
        a = i * math.tau / 3
        p.append(cyl((math.sin(a) * 0.15, 2.72, math.cos(a) * 0.15), (math.sin(a) * 0.15, 2.92, math.cos(a) * 0.15), 0.015, DARK, 6))
    p.append(cyl((0, 2.92, 0), (0, 2.98, 0), 0.3, DARK, 24, top=0.05))
    # A hopper on the shoulder for feeding ore.
    p.append(cyl((0.35, 1.7, -0.25), (0.45, 2.05, -0.3), 0.12, DARK, 4, top=0.26, bevel=0.01))
    return join("smelter", p)


fab = fabricator()
smelt = smelter()

if PREVIEW:
    preview(PREVIEW, [fab, smelt], 2.6)
export(OUT)
