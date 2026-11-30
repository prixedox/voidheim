# Builds the casters and shields into godot/art/arms.glb, one mesh per item id.
# Casters (bolt_caster, rail_caster) are laid out like the drills, as the hand holds them: the grip at the
# origin, the barrel pointing +z, the top +y. The bolt caster is a stubby crossbow-like launcher: a boxy
# receiver on a pistol grip, a short barrel with two coil rings and a bolt magazine under it. The rail
# caster is longer, two parallel rails with glowing coils between them and a heat sink fin stack on top.
# Shields (iron_shield, cobalt_shield, titanium_shield) are strapped to the left forearm: the forearm runs
# along the shield's y axis at the origin, the face looks out along +x. The iron one is a round riveted
# plate on a frame, the cobalt one a taller kite with a raised boss, the titanium one a curved tower
# shield with resin-amber light strips.
# Run: blender -b -P tools/blender/arms.py -- [--preview out.png] [--out path]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/arms.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

CHARCOAL = material("Charcoal", (0.05, 0.05, 0.047), 0.6)
GRAPHITE = material("Graphite", (0.13, 0.13, 0.13), 0.5)
STEEL = material("Steel", (0.3, 0.3, 0.3), 0.4, 0.85)
COPPER = material("Copper", (0.4, 0.1, 0.02), 0.45, 0.6)
IRON = material("Iron", (0.22, 0.21, 0.2), 0.55, 0.7)
COBALT = material("Cobalt", (0.06, 0.11, 0.24), 0.45, 0.35)
TITANIUM = material("Titanium", (0.42, 0.44, 0.46), 0.35, 0.7)
HIDE = material("Hide", (0.25, 0.15, 0.08), 0.85)
AMBER = material("Amber", (0.8, 0.4, 0.05), 0.3, emit=(0.5, 0.2, 0.02))
TEAL = material("Glow", (0.1, 0.9, 0.75), 0.3, emit=(0.06, 0.55, 0.45))
CARBON = material("Carbon", (0.025, 0.025, 0.028), 0.25, 0.2)
PLASMA = material("Plasma", (0.5, 0.15, 0.9), 0.3, emit=(0.3, 0.08, 0.6))


def bolt_caster():
    parts = [
        box((0, -0.06, -0.01), (0.034, 0.12, 0.05), CHARCOAL, rot=(math.radians(-14), 0, 0)),  # grip
        box((0, 0.03, 0.06), (0.06, 0.07, 0.2), GRAPHITE),  # receiver
        box((0, 0.072, 0.05), (0.04, 0.016, 0.12), STEEL),  # top rail
        cyl((0, 0.03, 0.16), (0, 0.03, 0.34), 0.017, STEEL, verts=16),  # barrel
        box((0, -0.012, 0.13), (0.04, 0.05, 0.07), COPPER),  # magazine
        box((0, -0.02, 0.035), (0.008, 0.03, 0.012), STEEL),  # trigger
    ]
    for z in (0.22, 0.29):
        parts.append(cyl((0, 0.03, z - 0.012), (0, 0.03, z + 0.012), 0.028, COPPER, verts=16))
    # Bow limbs: the bolt is thrown by a coil, but the frame still flares like a crossbow's.
    for side in (-1, 1):
        parts.append(box((side * 0.08, 0.035, 0.3), (0.11, 0.014, 0.02), IRON, rot=(0, math.radians(side * 18), 0)))
    return join("bolt_caster", parts)


def rail_caster(name="rail_caster", body=TITANIUM, coil=TEAL):
    parts = [
        box((0, -0.06, -0.01), (0.036, 0.12, 0.05), CHARCOAL, rot=(math.radians(-14), 0, 0)),
        box((0, 0.03, 0.04), (0.07, 0.08, 0.24), body),
        box((0, 0.04, -0.12), (0.05, 0.06, 0.14), GRAPHITE),  # stock
    ]
    for side in (-1, 1):
        parts.append(box((side * 0.022, 0.04, 0.32), (0.012, 0.03, 0.36), STEEL))
    for i in range(5):
        z = 0.2 + i * 0.065
        parts.append(box((0, 0.04, z), (0.032, 0.022, 0.02), coil))
    for i in range(6):
        parts.append(box((0, 0.085 + 0.0, -0.04 + i * 0.03), (0.06, 0.03, 0.006), GRAPHITE))  # heat sink fins
    return join(name, parts)


def round_shield():
    parts = [cyl((0, 0, 0), (0.025, 0, 0), 0.3, IRON, verts=28, bevel=0.006),
             cyl((0.025, 0, 0), (0.05, 0, 0), 0.08, STEEL, verts=20, top=0.05),  # boss
             cyl((-0.004, 0, 0), (0.028, 0, 0), 0.31, GRAPHITE, verts=28, top=0.31)]
    for i in range(10):
        a = i / 10 * math.tau
        parts.append(cyl((0.024, math.cos(a) * 0.26, math.sin(a) * 0.26), (0.034, math.cos(a) * 0.26, math.sin(a) * 0.26), 0.014, STEEL, verts=8))
    parts.append(box((-0.02, 0, 0), (0.02, 0.22, 0.06), HIDE))  # forearm strap
    return join("iron_shield", parts)


def kite_shield():
    parts = []
    # A kite: rows of plates narrowing toward the bottom.
    rows = [(0.34, 0.24), (0.22, 0.27), (0.1, 0.27), (-0.02, 0.24), (-0.14, 0.19), (-0.26, 0.13), (-0.36, 0.07)]
    for y, w in rows:
        parts.append(box((0, y, 0), (0.03, 0.125, w * 2), COBALT, bevel=0.008))
    parts.append(box((0.02, 0.0, 0), (0.02, 0.72, 0.04), COPPER, bevel=0.005))  # spine
    parts.append(box((0.02, 0.12, 0), (0.02, 0.04, 0.46), COPPER, bevel=0.005))  # cross
    parts.append(cyl((0.02, 0.12, 0), (0.06, 0.12, 0), 0.07, STEEL, verts=20, top=0.035))
    parts.append(box((-0.025, 0.05, 0), (0.02, 0.22, 0.06), HIDE))
    return join("cobalt_shield", parts)


def tower_shield(name="titanium_shield", slat=TITANIUM, strip=AMBER):
    parts = []
    # A curved tower: vertical slats on an arc, wrapping round the arm.
    for i in range(-3, 4):
        a = i * 0.16
        x, z = math.cos(a) * 0.5 - 0.5, math.sin(a) * 0.5
        parts.append(box((x, 0.02, z), (0.03, 0.9, 0.082), slat, rot=(0, 0, -a), bevel=0.008))
    for y in (-0.36, 0.4):
        parts.append(box((0.01, y, 0), (0.03, 0.04, 0.6), GRAPHITE, bevel=0.006))
    for z in (-0.12, 0.12):
        parts.append(box((0.03, 0.02, z), (0.012, 0.6, 0.02), strip, bevel=0.003))
    parts.append(box((-0.03, 0.02, 0), (0.02, 0.22, 0.06), HIDE))
    return join(name, parts)


# The late chain's tier 6 (v11 J10): the rail caster and tower shield in carbon with violet plasma light.
arms = [bolt_caster(), rail_caster(), round_shield(), kite_shield(), tower_shield(),
        rail_caster("plasma_caster", CARBON, PLASMA), tower_shield("composite_shield", CARBON, PLASMA)]
for o in arms:
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles")
if PREVIEW:
    preview(PREVIEW, arms, 0.75, camera=(2.6, -2.6, 0.9), target=(0, 0, 0.0), lens=40)
export(OUT)
