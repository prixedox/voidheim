# Builds the habitat and terraforming devices — oxygen generator, heater, vent stack, vegetube and tree
# spreader, algae generator — into godot/art/habitat.glb. Each sits on its 2 m cell in its own frame
# (y up); the game scales the bigger tiers and paints by material slot: "Panel", "Dark", "Trim",
# "Glow", "Coil" (a heater's glowing rings), "Glass", "Leaf" and "Tank" (lit algae water).
# Run: blender -b -P tools/blender/habitat.py -- [--preview out.png]
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, finish, g, join, lathe, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/habitat.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(5)

PANEL = material("Panel", (0.78, 0.79, 0.8), 0.55, 0.15)
DARK = material("Dark", (0.22, 0.23, 0.26), 0.5, 0.5)
TRIM = material("Trim", (0.95, 0.55, 0.15), 0.5)
GLOW = material("Glow", (0.3, 1.0, 0.8), 0.3, emit=(0.3, 1.0, 0.8))
COIL = material("Coil", (1.0, 0.35, 0.1), 0.4, emit=(1.0, 0.35, 0.1))
GLASS = material("Glass", (0.7, 0.95, 0.8), 0.05)
LEAF = material("Leaf", (0.25, 0.6, 0.25), 0.8)
TANK = material("Tank", (0.3, 0.9, 0.4), 0.1, emit=(0.2, 0.8, 0.3))


def torus(y, major, minor, mat, segments=32):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segments, minor_segments=8,
                                     location=g(0, y, 0))
    return finish(bpy.context.active_object, mat, smooth=True)


def o2_generator():
    """A pressure tank on feet, banded, a lit ring of vents round its middle, a valve wheel and gauge."""
    p = [lathe([(0.0, 0.12), (0.36, 0.12), (0.4, 0.25), (0.4, 1.15), (0.33, 1.32), (0.12, 1.4), (0.0, 1.4)], PANEL)]
    for i in range(3):
        a = i * math.tau / 3
        p.append(box((math.sin(a) * 0.3, 0.07, math.cos(a) * 0.3), (0.14, 0.14, 0.14), DARK, bevel=0.02))
    for y in (0.35, 1.08):
        p.append(cyl((0, y - 0.03, 0), (0, y + 0.03, 0), 0.415, DARK, 32))
    p.append(torus(0.72, 0.42, 0.04, GLOW))
    p.append(cyl((0, 1.38, 0), (0, 1.55, 0), 0.04, DARK, 10))
    p.append(torus(1.55, 0.1, 0.015, TRIM, 20))
    p.append(cyl((0.3, 0.9, 0.28), (0.34, 0.9, 0.32), 0.07, DARK, 16))
    p.append(cyl((0.33, 0.9, 0.31), (0.345, 0.9, 0.325), 0.055, GLOW, 16))
    join("o2_generator", p)


def heater():
    """A banded hexagonal base with grilles, a core pillar and glowing coils inside a cage of struts."""
    p = [cyl((0, 0, 0), (0, 0.45, 0), 0.82, DARK, 6, top=0.74, bevel=0.03), cyl((0, 0.45, 0), (0, 0.52, 0), 0.76, PANEL, 6)]
    for i in range(6):
        a = i * math.tau / 6 + math.tau / 12
        for k in range(3):
            p.append(box((math.sin(a) * 0.73, 0.14 + k * 0.1, math.cos(a) * 0.73), (0.5, 0.04, 0.03), PANEL, rot=(0, 0, a), bevel=0.0))
    p.append(cyl((0, 0.52, 0), (0, 1.15, 0), 0.12, DARK, 16))
    for i in range(4):
        r = 0.42 - i * 0.06
        p.append(torus(0.6 + i * 0.13, r, 0.035, COIL))
    for i in range(6):
        a = i * math.tau / 6
        p.append(cyl((math.sin(a) * 0.55, 0.52, math.cos(a) * 0.55), (math.sin(a) * 0.3, 1.2, math.cos(a) * 0.3), 0.025, DARK, 6))
    p.append(cyl((0, 1.18, 0), (0, 1.24, 0), 0.34, DARK, 6, top=0.2))
    join("heater", p)


def vent():
    """A tall flared stack on a braced base: flanges, an orange band, a cap on struts over the mouth."""
    p = [box((0, 0.15, 0), (1.2, 0.3, 1.2), DARK, bevel=0.04),
         lathe([(0.55, 0.3), (0.5, 0.5), (0.4, 1.0), (0.33, 3.6), (0.36, 3.8), (0.36, 3.95), (0.3, 3.95), (0.28, 3.6), (0.0, 3.6)], PANEL)]
    for y, r in ((1.2, 0.39), (2.4, 0.36)):
        p.append(cyl((0, y - 0.04, 0), (0, y + 0.04, 0), r + 0.03, DARK, 24))
    p.append(cyl((0, 3.0 - 0.06, 0), (0, 3.0 + 0.06, 0), 0.37, TRIM, 24))
    for i in range(4):
        a = i * math.tau / 4 + math.pi / 4
        p.append(cyl((math.sin(a) * 0.75, 0.3, math.cos(a) * 0.75), (math.sin(a) * 0.38, 1.6, math.cos(a) * 0.38), 0.035, DARK, 8))
    for i in range(3):
        a = i * math.tau / 3
        p.append(cyl((math.sin(a) * 0.3, 3.95, math.cos(a) * 0.3), (math.sin(a) * 0.3, 4.15, math.cos(a) * 0.3), 0.02, DARK, 6))
    p.append(cyl((0, 4.15, 0), (0, 4.22, 0), 0.5, DARK, 24, top=0.1))
    join("vent", p)


def plant(height, spread):
    """A leafy cluster: blades fanned out from the soil, bending over as they rise."""
    leaves = []
    for i in range(14):
        a = i * 2.4
        h = height * random.uniform(0.6, 1.0)
        bpy.ops.mesh.primitive_plane_add(size=1.0)
        leaf = bpy.context.active_object
        for v in leaf.data.vertices:
            t = v.co.y + 0.5
            v.co.x *= 0.12 * (1.0 - 0.7 * t)
            v.co.z = t * h
            v.co.y = (t * t) * spread * 0.6
        leaf.rotation_euler = (0, 0, a)
        leaves.append(finish(leaf, LEAF, smooth=True))
    return leaves


def tube(name, tall):
    """A planter, a glass tube, a lamp cap with a lit ring, and a plant growing inside."""
    p = [box((0, 0.1, 0), (1.0, 0.2, 1.0), DARK, bevel=0.03), cyl((0, 0.2, 0), (0, 0.4, 0), 0.4, PANEL, 32),
         cyl((0, 0.4, 0), (0, 0.42, 0), 0.38, DARK, 32)]
    p.append(lathe([(0.42, 0.4), (0.42, 0.2 + tall), (0.0, 0.2 + tall)], GLASS))
    p.append(box((0, 0.26 + tall, 0), (0.9, 0.12, 0.9), PANEL, bevel=0.03))
    p.append(torus(0.19 + tall, 0.3, 0.025, GLOW))
    for x in (-1, 1):
        p.append(cyl((x * 0.44, 0.2, 0.44 * x), (x * 0.44, 0.2 + tall, 0.44 * x), 0.03, DARK, 8))
    leaves = plant(tall * 0.55, 0.32)
    for leaf in leaves:
        leaf.location.z += 0.42
    p += leaves
    join(name, p)


def algae_generator():
    """A framed tank of lit algae water with pipes running to a manifold on top and a pump at its side."""
    p = [box((0, 0.12, 0), (1.6, 0.25, 1.0), DARK, bevel=0.03), box((0, 0.95, 0), (1.36, 1.36, 0.76), TANK, bevel=0.02)]
    for x in (-0.7, 0.7):
        for z in (-0.4, 0.4):
            p.append(box((x, 0.95, z), (0.08, 1.45, 0.08), DARK, bevel=0.01))
    p.append(box((0, 1.7, 0), (1.5, 0.1, 0.9), PANEL, bevel=0.02))
    for x in (-0.4, 0.0, 0.4):
        p.append(cyl((x, 1.75, 0), (x, 1.95, 0), 0.05, DARK, 10))
    p.append(cyl((-0.5, 1.95, 0), (0.5, 1.95, 0), 0.06, TRIM, 12))
    p.append(box((0.9, 0.45, 0), (0.25, 0.4, 0.4), PANEL, bevel=0.03))
    p.append(cyl((0.9, 0.65, 0), (0.9, 1.95, 0), 0.05, DARK, 10))
    p.append(cyl((0.9, 1.95, 0), (0.5, 1.95, 0), 0.05, DARK, 10))
    join("algae_generator", p)


o2_generator()
heater()
vent()
tube("vegetube", 1.4)
tube("tree_spreader", 2.4)
algae_generator()

if PREVIEW:
    names = ["o2_generator", "heater", "vent", "vegetube", "tree_spreader", "algae_generator"]
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 2.0, camera=(2.0, -11.0, 4.5), target=(0, 0, 1.3), lens=35)
export(OUT)
