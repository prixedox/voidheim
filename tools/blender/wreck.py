# Builds a Holders' wreck — a long hull broken across its middle, the skin torn back from bare ribs and
# stringers, a dark canopy at the nose, swept fins (one snapped short), an engine block with three
# nozzles and scattered torn plates — into godot/art/wreck.glb. The hull lies along its own y axis,
# nose at +y; the game tips it into the ground. Painted in game by slot: "Hull", "Burnt", "Dark".
# Run: blender -b -P tools/blender/wreck.py -- [--preview out.png]
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, lathe, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/wreck.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(7)

HULL = material("Hull", (0.5, 0.48, 0.46), 0.7, 0.4)
BURNT = material("Burnt", (0.12, 0.1, 0.1), 0.9, 0.2)
DARK = material("Dark", (0.05, 0.06, 0.07), 0.15, 0.6)


def torn(o, at, below):
    """Rips the edge of hull section `o` at height `at`: the rim's vertices pulled ragged."""
    for v in o.data.vertices:
        if abs(v.co.z - at) < 0.12:
            v.co.z += (-1 if below else 1) * random.uniform(0.0, 0.7)


# The hull in two pieces, broken across the middle.
front = lathe([(0.25, 0.8), (2.15, 0.8), (2.2, 2.0), (2.0, 3.6), (1.55, 4.6), (0.9, 5.3), (0.0, 5.6)], HULL, thickness=0.08)
rear = lathe([(0.0, -4.7), (1.9, -4.7), (2.1, -4.3), (2.2, -3.0), (2.2, -0.6), (0.25, -0.6)], HULL, thickness=0.08)
torn(front, 0.8, below=False)
torn(rear, -0.6, below=True)
parts = [front, rear]
# Bare ribs and a few bent stringers across the break.
for y in (-0.3, 0.2, 0.6):
    bpy.ops.mesh.primitive_torus_add(major_radius=2.1, minor_radius=0.07, major_segments=32, minor_segments=6,
                                     location=(0, 0, y))
    rib = bpy.context.active_object
    parts.append(rib)
    rib.data.materials.append(BURNT)
for a in (0.3, 1.4, 2.6, 4.0, 5.2):
    x, z = math.cos(a) * 2.05, math.sin(a) * 2.05
    parts.append(cyl((x, -0.7, z), (x * 0.95, 0.9 - 0.3 * math.sin(a * 3), z * 0.95 + 0.15), 0.05, BURNT, 6))
# Panel bands along the hull, scorched round the break.
for y in (-3.6, -2.2, 2.2, 3.5):
    r = 2.2 if y < 3 else 1.95
    parts.append(cyl((0, y - 0.05, 0), (0, y + 0.05, 0), r + 0.03, BURNT, 48))
# A dark canopy blister near the nose, on the side that ends up on top (game -z, Blender +y).
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0, location=(0, 1.75, 3.6))
canopy = bpy.context.active_object
canopy.scale = (0.75, 0.55, 1.2)
canopy.data.materials.append(DARK)
parts.append(canopy)
# Swept fins on the rear section, one snapped off short.
for side, span in ((-1, 2.6), (1, 1.2)):
    fin = box((side * (2.1 + span / 2), -3.0, 0), (span, 0.15, 1.8), HULL, rot=(0, 0, 0), bevel=0.04)
    for v in fin.data.vertices:
        # Swept back toward the tail, more at the tip.
        t = abs(v.co.x) - 2.1
        v.co.z -= max(0.0, t) * 0.5
    parts.append(fin)
# The engine block and its three nozzles.
parts.append(cyl((0, -4.7, 0), (0, -5.6, 0), 1.85, BURNT, 32, top=1.6))
for i in range(3):
    a = i * math.tau / 3 + 0.4
    x, z = math.cos(a) * 0.85, math.sin(a) * 0.85
    parts.append(cyl((x, -5.6, z), (x, -6.4, z), 0.45, DARK, 20, top=0.62))
# Stubby antenna masts on the spine.
for y, h in ((1.4, 0.9), (-1.8, 0.6)):
    parts.append(cyl((0, y, -2.15), (0.15, y - 0.2, -2.15 - h), 0.04, BURNT, 6))
for o in parts:
    o.select_set(False)
wreck = join("wreck", parts)

# A torn plate for the debris round it.
bpy.ops.mesh.primitive_grid_add(x_subdivisions=8, y_subdivisions=5, size=1.0)
plate = bpy.context.active_object
for v in plate.data.vertices:
    v.co.z = 0.15 * v.co.x * v.co.x + 0.06 * math.sin(v.co.y * 9.0)
    if v.co.x > 0.25:
        v.co.y *= 0.6 + random.uniform(0.0, 0.3)
solid = plate.modifiers.new("Thick", "SOLIDIFY")
solid.thickness = 0.06
bpy.context.view_layer.objects.active = plate
bpy.ops.object.modifier_apply(modifier="Thick")
plate.data.materials.append(HULL)
plate.name = plate.data.name = "wreck_plate"

if PREVIEW:
    wreck.rotation_euler = (0.25, 0.35, 0.8)
    preview(PREVIEW, [wreck], 0, camera=(9.0, -11.0, 6.0), target=(0, 0, 0.5), lens=30)
    wreck.rotation_euler = (0, 0, 0)
export(OUT)
