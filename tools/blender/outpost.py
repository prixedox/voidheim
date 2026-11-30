# Builds the abandoned outpost you can walk into into godot/art/outpost.glb (it replaces points.py's shut
# "outpost", which stays in points.glb unused so the other points' meshes are not re-exported): a prefab
# shelter 4 m by 3 m standing on its origin, y up, its front (+z) open where the sliding door was pushed
# aside on its rail. Inside, on a dark deck: the supply locker against the back wall (left, its lid strip
# glowing while there is something to find), a cot along the right wall and a shelf with a dead terminal.
# Outside, as before: crates stacked by the left wall and a mast toppled across the roof.
# Walls are 0.12 m thick; the doorway is 1.1 m wide and 2.1 m high, from x 0.05 to 1.15.
# Painted in game by the points' slots: "Hull", "Trim", "Dark", "Light".
# Run: blender -b -P tools/blender/outpost.py -- [--preview out.png] [--out path]
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, carved, cyl, export, join, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/outpost.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

HULL = material("Hull", (0.62, 0.62, 0.6), 0.45, 0.2)
TRIM = material("Trim", (0.85, 0.32, 0.06), 0.4, 0.1)
DARK = material("Dark", (0.03, 0.03, 0.035), 0.6, 0.6)
LIGHT = material("Light", (1.0, 0.55, 0.2), 0.3, emit=(1.0, 0.5, 0.15))

W, D, H, T = 4.0, 3.0, 2.5, 0.12
DOOR_L, DOOR_R, DOOR_H = 0.05, 1.15, 2.1


def outpost():
    parts = [box((0, 0.05, 0), (W, 0.1, D), DARK, bevel=0.0)]
    # The shell: back, sides, the front either side of the doorway and over it, and the roof.
    parts.append(carved(box((0, H / 2, -D / 2 + T / 2), (W, H, T), HULL, bevel=0.0), 0.03))
    for side in (-1, 1):
        parts.append(carved(box((side * (W / 2 - T / 2), H / 2, 0), (T, H, D), HULL, bevel=0.0), 0.03))
    front = D / 2 - T / 2
    left = -W / 2
    parts.append(carved(box(((left + DOOR_L) / 2, H / 2, front), (DOOR_L - left, H, T), HULL, bevel=0.0), 0.03))
    parts.append(carved(box(((DOOR_R + W / 2) / 2, H / 2, front), (W / 2 - DOOR_R, H, T), HULL, bevel=0.0), 0.03))
    parts.append(carved(box(((DOOR_L + DOOR_R) / 2, (DOOR_H + H) / 2, front), (DOOR_R - DOOR_L, H - DOOR_H, T), HULL, bevel=0.0), 0.03))
    parts.append(box((0, H + 0.05, 0), (W + 0.3, 0.12, D + 0.3), DARK))
    # Ribs down the front, the doorway's orange frame, and the door slid aside on its rail.
    for x in (-1.3, -0.04, 1.3):
        parts.append(box((x, H / 2, D / 2 + 0.01), (0.08, H, 0.04), DARK))
    for x in (DOOR_L - 0.03, DOOR_R + 0.03):
        parts.append(box((x, DOOR_H / 2, D / 2 + 0.01), (0.06, DOOR_H, 0.05), TRIM))
    parts.append(box(((DOOR_L + DOOR_R) / 2, DOOR_H + 0.03, D / 2 + 0.01), (DOOR_R - DOOR_L + 0.12, 0.06, 0.05), TRIM))
    parts.append(box((1.35, DOOR_H + 0.12, D / 2 + 0.06), (2.2, 0.06, 0.06), DARK))
    parts.append(box((1.6, 1.05, D / 2 + 0.07), (0.9, 2.0, 0.05), TRIM, bevel=0.01))
    parts.append(box((0.6, DOOR_H + 0.25, D / 2 + 0.04), (0.4, 0.1, 0.04), LIGHT))
    parts.append(box((-1.3, 1.6, D / 2 + 0.02), (0.8, 0.5, 0.03), DARK))
    # Inside: the locker by the back wall, left of centre, strapped orange with a glowing lid strip.
    parts.append(carved(box((-1.0, 0.4, -0.95), (1.0, 0.6, 0.55), HULL, bevel=0.0), 0.03))
    for x in (-1.35, -0.65):
        parts.append(box((x, 0.4, -0.95), (0.08, 0.62, 0.57), TRIM))
    parts.append(box((-1.0, 0.71, -0.82), (0.6, 0.03, 0.12), LIGHT))
    # A cot along the right wall, and a shelf with a dead terminal on the left.
    parts.append(box((1.45, 0.42, -0.35), (0.75, 0.1, 1.9), HULL))
    parts.append(box((1.45, 0.5, -0.35), (0.65, 0.08, 1.8), TRIM, bevel=0.02))
    for x in (1.15, 1.75):
        for z in (-1.2, 0.5):
            parts.append(box((x, 0.21, z), (0.05, 0.32, 0.05), DARK, bevel=0.0))
    parts.append(box((-1.65, 1.1, 0.35), (0.45, 0.05, 1.2), HULL))
    parts.append(box((-1.65, 1.35, 0.3), (0.3, 0.45, 0.35), DARK))
    # Outside: crates by the left wall and the toppled mast.
    for i, (x, z) in enumerate(((-2.5, 0.6), (-2.6, -0.4), (-2.45, 0.1))):
        parts.append(carved(box((x, 0.3 + 0.6 * (i == 2), z), (0.7, 0.6, 0.7), TRIM if i == 1 else HULL, bevel=0.0), 0.03))
    parts.append(cyl((1.6, 2.6, -1.2), (-1.8, 3.3, 0.6), 0.05, DARK, verts=8))
    parts.append(cyl((-1.8, 3.3, 0.6), (-2.2, 3.1, 0.9), 0.12, HULL, verts=10))
    return join("outpost", parts)


made = [outpost()]
if PREVIEW:
    preview(PREVIEW, made, 5.0, camera=(3.5, -8.0, 3.5), target=(0, 0, 1.0), lens=32)
export(OUT)
for o in made:
    print(o.name, len(o.data.polygons), "faces")
