# Builds the Holder vault pieces into godot/art/vault.glb (v11 plan, task O1). A vault is rooms on an 8 m
# grid, 4 m high, put together in game from these pieces, each modelled in metres in the game's frame
# (y up) about its own centre unless said:
# - "vault_floor": an 8 m deck of grated panels with amber guide strips (top at y 0);
# - "vault_ceiling": the matching ceiling with a dim light panel (bottom at y 0);
# - "vault_wall": a ribbed wall 8 m wide, 4 m high, facing +z (foot at y 0);
# - "vault_door": the same wall with a framed doorway through it;
# - "vault_hatch": the round entry hatch on the surface, in a raised collar with a marker mast;
# - "vault_ladder": the ladder in the entry room, up into the shaft;
# - "vault_locker": the loot locker; "vault_terminal": the console holding the vault's record;
# - "vault_vent": a floor grate that bursts steam (a trap).
# Painted in game by slot: "Panel", "Dark", "Trim", "Glow", "Screen".
# Run: blender -b -P tools/blender/vault.py -- [--preview out.png] [--out path]
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/vault.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

PANEL = material("Panel", (0.2, 0.22, 0.25), 0.55, 0.6)
DARK = material("Dark", (0.07, 0.075, 0.085), 0.7, 0.5)
TRIM = material("Trim", (0.75, 0.45, 0.12), 0.5, 0.4)
GLOW = material("Glow", (1.0, 0.6, 0.2), 0.4, emit=(0.9, 0.45, 0.1))
SCREEN = material("Screen", (0.2, 0.8, 0.6), 0.3, emit=(0.1, 0.6, 0.45))
R = 8.0
H = 4.0


def floor():
    p = [box((0, -0.15, 0), (R, 0.3, R), DARK, bevel=0.02)]
    for i in range(4):
        for j in range(4):
            p.append(box((-3 + i * 2, 0.01, -3 + j * 2), (1.85, 0.04, 1.85), PANEL, bevel=0.02))
    for s in (-1, 1):
        p.append(box((s * 3.6, 0.04, 0), (0.1, 0.03, R * 0.9), GLOW, bevel=0.0))
    return join("vault_floor", p)


def ceiling():
    p = [box((0, 0.15, 0), (R, 0.3, R), DARK, bevel=0.02)]
    for x in (-2, 2):
        p.append(box((x, 0.0, 0), (0.3, 0.12, R * 0.95), PANEL, bevel=0.01))
    p.append(box((0, -0.03, 0), (1.2, 0.06, 1.2), GLOW, bevel=0.0))
    return join("vault_ceiling", p)


def ribs(opening):
    """A wall's ribs, skipping where a doorway `opening` metres wide cuts through."""
    p = []
    for i in range(9):
        x = -4 + i * 1.0
        if abs(x) < opening / 2 + 0.3:
            continue
        p.append(box((x, H / 2, 0.24), (0.14, H, 0.12), PANEL, bevel=0.01))
    p.append(box((0, 0.12, 0.25), (R, 0.24, 0.14), TRIM, bevel=0.0))
    return p


def wall():
    p = [box((0, H / 2, 0), (R, H, 0.4), DARK, bevel=0.02)] + ribs(0.0)
    return join("vault_wall", p)


def door():
    w, h = 2.4, 3.0
    side = (R - w) / 2
    p = [box((-(w / 2 + side / 2), H / 2, 0), (side, H, 0.4), DARK, bevel=0.02),
         box((w / 2 + side / 2, H / 2, 0), (side, H, 0.4), DARK, bevel=0.02),
         box((0, (H + h) / 2, 0), (w, H - h, 0.4), DARK, bevel=0.02)]
    for s in (-1, 1):
        p.append(box((s * (w / 2 + 0.1), h / 2, 0.0), (0.2, h, 0.55), TRIM, bevel=0.02))
    p.append(box((0, h + 0.1, 0.0), (w + 0.4, 0.2, 0.55), TRIM, bevel=0.02))
    p.append(box((0, h + 0.35, 0.3), (0.8, 0.1, 0.04), GLOW, bevel=0.0))
    return join("vault_door", p + ribs(w))


def hatch():
    p = [cyl((0, -0.6, 0), (0, 0.5, 0), 1.6, PANEL, verts=32, bevel=0.04),
         cyl((0, 0.5, 0), (0, 0.62, 0), 1.2, DARK, verts=32),
         cyl((0, 0.62, 0), (0, 0.7, 0), 0.25, TRIM, verts=16)]
    for i in range(8):
        import math
        a = i / 8 * math.tau
        p.append(box((math.cos(a) * 1.35, 0.52, math.sin(a) * 1.35), (0.3, 0.08, 0.12), TRIM, rot=(0, -a, 0), bevel=0.0))
    p.append(cyl((1.3, 0.5, -0.9), (1.3, 3.2, -0.9), 0.06, PANEL, verts=8))
    p.append(cyl((1.3, 3.2, -0.9), (1.3, 3.45, -0.9), 0.14, GLOW, verts=12))
    return join("vault_hatch", p)


def ladder():
    p = []
    for s in (-1, 1):
        p.append(box((s * 0.3, H / 2 + 0.5, 0), (0.07, H + 1.0, 0.07), PANEL, bevel=0.0))
    for i in range(12):
        p.append(box((0, 0.3 + i * 0.38, 0), (0.6, 0.05, 0.05), TRIM, bevel=0.0))
    return join("vault_ladder", p)


def locker():
    p = [box((0, 0.7, 0), (1.4, 1.4, 0.8), PANEL, bevel=0.04),
         box((0, 0.7, 0.41), (1.2, 1.2, 0.04), DARK, bevel=0.01),
         box((0.45, 0.75, 0.45), (0.08, 0.3, 0.06), TRIM, bevel=0.0),
         box((0, 1.25, 0.43), (0.6, 0.05, 0.02), GLOW, bevel=0.0)]
    return join("vault_locker", p)


def terminal():
    p = [box((0, 0.5, 0), (0.9, 1.0, 0.6), PANEL, bevel=0.03),
         box((0, 1.2, -0.1), (0.9, 0.6, 0.12), DARK, bevel=0.02, rot=(-0.35, 0, 0)),
         box((0, 1.21, -0.03), (0.75, 0.45, 0.02), SCREEN, bevel=0.0, rot=(-0.35, 0, 0)),
         box((0, 1.0, 0.25), (0.8, 0.06, 0.25), TRIM, bevel=0.0)]
    return join("vault_terminal", p)


def vent():
    p = [box((0, 0.02, 0), (1.6, 0.06, 1.6), DARK, bevel=0.01)]
    for i in range(6):
        p.append(box((-0.6 + i * 0.24, 0.06, 0), (0.08, 0.04, 1.4), TRIM, bevel=0.0))
    return join("vault_vent", p)


pieces = [floor(), ceiling(), wall(), door(), hatch(), ladder(), locker(), terminal(), vent()]
for o in pieces:
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles")
if PREVIEW:
    preview(PREVIEW, pieces, 9.0, camera=(6.0, -60.0, 14.0), target=(0, 0, 1.0), lens=35)
export(OUT)
