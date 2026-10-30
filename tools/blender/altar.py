# Builds a boss's summoning altar — a tapering carved obelisk on stepped plinths with glowing rune bands
# and a pointed cap, and a weathered standing stone for the ring round it — into godot/art/altar.glb.
# Painted in game by slot: "Stone" and "Rune".
# Run: blender -b -P tools/blender/altar.py -- [--preview out.png]
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/altar.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(11)

STONE = material("Stone", (0.24, 0.21, 0.23), 0.9)
RUNE = material("Rune", (0.9, 0.3, 0.2), 0.5, emit=(1.0, 0.3, 0.15))


def rough(o, amount):
    """Weathers a stone: every vertex nudged a little, the same nudge for vertices that share a spot."""
    for v in o.data.vertices:
        k = (round(v.co.x, 2), round(v.co.y, 2), round(v.co.z, 2))
        r = random.Random(hash(k))
        v.co.x += r.uniform(-amount, amount)
        v.co.y += r.uniform(-amount, amount)
        v.co.z += r.uniform(-amount, amount) * 0.5


def subdivided(o, cuts):
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.subdivide(number_cuts=cuts)
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


# The obelisk: two stepped plinths, a tapering shaft, rune bands with glyph notches, a pointed cap.
p = [box((0, 0.12, 0), (1.5, 0.24, 1.5), STONE, bevel=0.04), box((0, 0.34, 0), (1.15, 0.2, 1.15), STONE, bevel=0.04)]
p.append(cyl((0, 0.44, 0), (0, 2.85, 0), 0.52, STONE, 4, top=0.36, bevel=0.03))
p[-1].rotation_euler = (0, 0, math.pi / 4)
for y, r in ((1.0, 0.49), (2.2, 0.42)):
    p.append(cyl((0, y - 0.06, 0), (0, y + 0.06, 0), r, RUNE, 4))
    p[-1].rotation_euler = (0, 0, math.pi / 4)
    # Glyphs cut into each face just above the band.
    for i in range(4):
        a = i * math.pi / 2
        for k in (-1, 0, 1):
            gx, gz = math.sin(a) * (r * 0.72 - 0.0), math.cos(a) * (r * 0.72)
            side = (math.cos(a), -math.sin(a))
            h = 0.22 if k == 0 else 0.14
            p.append(box((gx + side[0] * k * 0.12, y + 0.18 + h / 2, gz + side[1] * k * 0.12), (0.04, h, 0.04), RUNE, bevel=0.0))
p.append(cyl((0, 2.85, 0), (0, 3.4, 0), 0.38, STONE, 4, top=0.0, bevel=0.01))
p[-1].rotation_euler = (0, 0, math.pi / 4)
obelisk = join("altar", p)
bpy.context.view_layer.objects.active = obelisk
bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

# A standing stone: a slab subdivided and weathered, thicker at the foot, a chipped top.
slab = box((0, 1.2, 0), (0.75, 2.4, 0.4), STONE, bevel=0.0)
subdivided(slab, 3)
for v in slab.data.vertices:
    t = v.co.z / 2.4
    v.co.x *= 1.1 - 0.25 * t
    v.co.y *= 1.15 - 0.3 * t
    if t > 0.95:
        v.co.z -= 0.25 * max(0.0, v.co.x)
rough(slab, 0.035)
bpy.context.view_layer.objects.active = slab
bpy.ops.object.shade_flat()
slab.name = slab.data.name = "altar_stone"

if PREVIEW:
    preview(PREVIEW, [obelisk, slab], 1.6, camera=(1.5, -5.0, 2.4), target=(0, 0, 1.4), lens=35)
export(OUT)
