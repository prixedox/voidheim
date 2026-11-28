# Builds the harmless wildlife of a living world into godot/art/wildlife.glb: the grazer (a shaggy,
# heavy-shouldered herd animal with a low-slung head, two backswept horns, tapering legs ending in dark
# hooves and a tufted tail) and the bird (a gull-like glider: a slim body, long swept wings with dark tips
# and a forked tail). Each faces +z in the game's frame; the grazer stands with its hooves at y 0, the
# bird is centred on its body with its wings level so the game can beat them by scaling on y.
# Run: blender -b -P tools/blender/wildlife.py -- [--preview out.png]
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import export, horn, join, material, preview, rounded, soft, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/wildlife.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

FUR = material("Fur", (0.3, 0.2, 0.12), 0.95)
MANE = material("Mane", (0.17, 0.11, 0.07), 0.95)
HOOF = material("Hoof", (0.05, 0.045, 0.04), 0.6)
HORN = material("Horn", (0.55, 0.5, 0.4), 0.5)
FEATHER = material("Feather", (0.85, 0.85, 0.82), 0.7)
TIP = material("Tip", (0.12, 0.12, 0.13), 0.7)
ROUND = rounded(10, 2.2)


def grazer():
    # The body: hump over the shoulders, sloping to narrower hips.
    body = sweep([((0, 0.95, -0.7), (0.2, 0.2)), ((0, 1.0, -0.5), (0.32, 0.3)), ((0, 1.02, -0.1), (0.36, 0.34)),
                  ((0, 1.1, 0.3), (0.38, 0.4)), ((0, 1.08, 0.55), (0.32, 0.36)), ((0, 0.98, 0.72), (0.2, 0.22))], ROUND, FUR)
    mane = sweep([((0, 1.32, -0.05), (0.18, 0.08)), ((0, 1.42, 0.3), (0.24, 0.14)), ((0, 1.3, 0.62), (0.16, 0.1))], ROUND, MANE)
    neck = sweep([((0, 1.05, 0.6), (0.18, 0.2)), ((0, 0.92, 0.85), (0.15, 0.16)), ((0, 0.8, 0.98), (0.13, 0.14))], ROUND, FUR, up=(0, 0, -1))
    head = sweep([((0, 0.82, 0.95), (0.13, 0.14)), ((0, 0.74, 1.1), (0.12, 0.12)), ((0, 0.64, 1.25), (0.09, 0.08)), ((0, 0.6, 1.3), (0.06, 0.05))],
                 ROUND, FUR, up=(0, 1, 0))
    parts = [soft(body), soft(mane), soft(neck), soft(head)]
    for side in (-1, 1):
        parts.append(horn((side * 0.08, 0.9, 1.0), (side * 0.22, 1.0, 0.92), (side * 0.2, 1.02, 0.72), 0.04, HORN))
        for z, top in ((0.42, 0.95), (-0.5, 0.9)):
            x = side * 0.17
            parts.append(soft(sweep([((x, top, z), (0.09, 0.1)), ((x, 0.55, z + 0.02), (0.06, 0.06)), ((x, 0.2, z), (0.045, 0.045)),
                                     ((x, 0.08, z + 0.01), (0.05, 0.05))], ROUND, FUR, up=(0, 0, 1)), 1))
            parts.append(soft(sweep([((x, 0.09, z + 0.01), (0.055, 0.055)), ((x, 0.0, z + 0.02), (0.06, 0.06))], ROUND, HOOF, up=(0, 0, 1)), 1))
    parts.append(soft(sweep([((0, 0.98, -0.72), (0.04, 0.04)), ((0, 0.75, -0.82), (0.03, 0.03)), ((0, 0.55, -0.84), (0.06, 0.06))], ROUND, MANE,
                            up=(0, 0, -1)), 1))
    return join("grazer", parts)


def bird():
    body = soft(sweep([((0, 0, 0.3), (0.03, 0.03)), ((0, 0, 0.18), (0.06, 0.06)), ((0, 0, -0.05), (0.065, 0.06)), ((0, 0, -0.25), (0.03, 0.025))],
                      ROUND, FEATHER), 1)
    parts = [body]
    for side in (-1, 1):
        wing = sweep([((side * 0.04, 0.0, 0.08), (0.02, 0.11)), ((side * 0.35, 0.04, 0.04), (0.015, 0.1)), ((side * 0.6, 0.03, -0.05), (0.012, 0.07))],
                     ROUND, FEATHER, up=(0, 0, 1))
        tip = sweep([((side * 0.6, 0.03, -0.05), (0.012, 0.07)), ((side * 0.78, 0.0, -0.14), (0.008, 0.035))], ROUND, TIP, up=(0, 0, 1))
        parts += [soft(wing, 1), soft(tip, 1)]
        parts.append(soft(sweep([((0, 0, -0.22), (0.01, 0.04)), ((side * 0.06, 0, -0.36), (0.006, 0.025))], ROUND, FEATHER, up=(0, 0, 1)), 1))
    return join("bird", parts)


animals = [grazer(), bird()]
for o in animals:
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles")
if PREVIEW:
    preview(PREVIEW, animals, 2.0, camera=(2.2, -4.0, 1.8), target=(0, 0, 0.7), lens=40)
export(OUT)
