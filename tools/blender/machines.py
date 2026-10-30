# Builds the factory machines' housings — miner, smelter, constructor, assembler and storage chest — and
# their moving parts (the miner's auger, the constructor's press head, the assembler's arms) into
# godot/art/machines.glb. Each sits on one 2 m build cell in its own frame (y up, z out of its front);
# the game moves the moving parts and paints everything by material slot: "Panel", "Dark", "Trim" and
# "Band" (the colour that tells the machines apart).
# Run: blender -b -P tools/blender/machines.py -- [--preview out.png]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/machines.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

PANEL = material("Panel", (0.78, 0.79, 0.8), 0.55, 0.15)
DARK = material("Dark", (0.22, 0.23, 0.26), 0.5, 0.5)
TRIM = material("Trim", (0.95, 0.55, 0.15), 0.5)
BAND = material("Band", (0.85, 0.65, 0.2), 0.5)

W = 1.7  # the housing's width on a 2 m cell


def housing(h, band_at):
    """The shared body: a dark plinth, a beveled shell with corner posts, a coloured band, a front
    hatch with vents, side vents and a pipe run up one corner."""
    p = [box((0, 0.08, 0), (W + 0.06, 0.16, W + 0.06), DARK, bevel=0.03),
         box((0, 0.16 + (h - 0.16) / 2, 0), (W - 0.08, h - 0.16, W - 0.08), PANEL, bevel=0.06),
         box((0, band_at, 0), (W - 0.02, 0.16, W - 0.02), BAND, bevel=0.02),
         box((0, h + 0.02, 0), (W - 0.2, 0.06, W - 0.2), DARK, bevel=0.02)]
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * (W / 2 - 0.05), h / 2 + 0.08, z * (W / 2 - 0.05)), (0.14, h - 0.1, 0.14), DARK, bevel=0.02))
    # The front hatch, framed, with its vents and a grab handle.
    p.append(box((0, 0.5, W / 2 - 0.02), (0.78, 0.6, 0.06), DARK, bevel=0.015))
    p.append(box((0, 0.5, W / 2 + 0.01), (0.68, 0.5, 0.02), TRIM, bevel=0.008))
    for i in range(4):
        p.append(box((0, 0.36 + i * 0.09, W / 2 + 0.025), (0.5, 0.035, 0.02), DARK, bevel=0.0))
    # Vents down each side, and a pipe run up the back corner.
    for x in (-1, 1):
        for i in range(3):
            p.append(box((x * (W / 2 - 0.03), 0.45 + i * 0.12, 0), (0.03, 0.05, 0.7), DARK, bevel=0.0))
    p.append(cyl((-W / 2 + 0.2, 0.16, -W / 2 - 0.02), (-W / 2 + 0.2, h - 0.1, -W / 2 - 0.02), 0.05, DARK, 12))
    for y in (0.4, h - 0.3):
        p.append(box((-W / 2 + 0.2, y, -W / 2 + 0.01), (0.14, 0.05, 0.08), PANEL, bevel=0.01))
    return p


def miner():
    h = 1.8
    p = housing(h, h * 0.7)
    # A derrick over the top: four struts leaning in to a bearing collar round the shaft.
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(cyl((x * 0.6, h + 0.05, z * 0.6), (x * 0.18, h + 0.75, z * 0.18), 0.04, DARK, 8))
    p.append(cyl((0, h + 0.75, 0), (0, h + 0.85, 0), 0.22, TRIM, 20, bevel=0.01))
    # An ore chute out of the side.
    p.append(box((W / 2 + 0.15, 1.0, 0.2), (0.35, 0.12, 0.45), DARK, rot=(0, -0.35, 0), bevel=0.02))
    join("miner", p)
    # The auger: a spiral flight round a tapering bit, turned and bobbed by the game.
    q = [cyl((0, 0.35, 0), (0, -0.45, 0), 0.08, DARK, 12, top=0.0)]
    for i in range(10):
        a = i * 0.9
        y = 0.3 - i * 0.07
        r = 0.3 - i * 0.022
        q.append(box((math.cos(a) * r * 0.55, y, math.sin(a) * r * 0.55), (r, 0.03, 0.09), TRIM, rot=(0.25, 0, -a), bevel=0.005))
    join("miner_drill", q)


def smelter():
    h = 1.8
    p = housing(h, h * 0.7)
    # A tapering stack with bands and a cap, and a heat-shield hood over the mouth.
    p.append(cyl((0.35, h, -0.35), (0.35, h + 1.3, -0.35), 0.28, DARK, 20, top=0.2))
    for y in (h + 0.4, h + 1.0):
        p.append(cyl((0.35, y, -0.35), (0.35, y + 0.06, -0.35), 0.26 - (y - h) * 0.06, PANEL, 20))
    p.append(cyl((0.35, h + 1.3, -0.35), (0.35, h + 1.4, -0.35), 0.24, DARK, 20, top=0.12))
    p.append(box((0, 1.28, W / 2 + 0.08), (0.8, 0.08, 0.22), DARK, rot=(-0.35, 0, 0), bevel=0.015))
    join("smelter_m", p)


def constructor():
    h = 1.8
    p = housing(h, h * 0.7)
    # A gantry over the top that the press head rides in.
    for x in (-1, 1):
        p.append(box((x * 0.55, h + 0.5, 0), (0.12, 1.0, 0.12), DARK, bevel=0.015))
    p.append(box((0, h + 1.02, 0), (1.25, 0.14, 0.18), DARK, bevel=0.02))
    p.append(box((0, h + 0.04, 0), (0.7, 0.06, 0.7), TRIM, bevel=0.01))
    join("constructor", p)
    # The press head: a block with a die below, hydraulic rod above.
    q = [box((0, 0, 0), (0.5, 0.4, 0.5), DARK, bevel=0.03), box((0, -0.24, 0), (0.42, 0.08, 0.42), PANEL, bevel=0.01),
         cyl((0, 0.2, 0), (0, 0.85, 0), 0.06, TRIM, 12)]
    join("constructor_press", q)


def assembler():
    h = 1.8
    p = housing(h, h * 0.7)
    p.append(cyl((0, h, 0), (0, h + 0.15, 0), 0.36, DARK, 24, bevel=0.015))
    join("assembler", p)
    # Two arms off a turning hub, each ending in a dropped gripper.
    q = [cyl((0, 0, 0), (0, 0.2, 0), 0.2, TRIM, 20, bevel=0.01)]
    for s in (-1, 1):
        q.append(box((s * 0.45, 0.12, 0), (0.8, 0.09, 0.12), DARK, bevel=0.02))
        q.append(cyl((s * 0.85, 0.12, 0), (s * 0.85, -0.18, 0), 0.04, PANEL, 10))
        for f in (-1, 1):
            q.append(box((s * 0.85 + f * 0.05, -0.24, 0), (0.025, 0.12, 0.07), TRIM, bevel=0.006))
    join("assembler_arms", q)


def chest():
    h = 1.0
    p = [box((0, 0.06, 0), (W, 0.12, W * 0.8), DARK, bevel=0.02),
         box((0, 0.48, 0), (W - 0.08, 0.72, W * 0.8 - 0.08), PANEL, bevel=0.04),
         box((0, 0.9, 0), (W, 0.16, W * 0.8), BAND, bevel=0.03)]
    # Ribs round the crate, latches and handles.
    for x in (-0.55, 0.0, 0.55):
        p.append(box((x, 0.5, 0), (0.08, 0.76, W * 0.8 + 0.01), DARK, bevel=0.01))
    for x in (-0.3, 0.3):
        p.append(box((x, 0.8, W * 0.4 + 0.02), (0.12, 0.14, 0.04), TRIM, bevel=0.01))
    for x in (-1, 1):
        p.append(box((x * (W / 2 + 0.01), 0.6, 0), (0.04, 0.06, 0.4), DARK, bevel=0.01))
    join("chest", p)


miner()
smelter()
constructor()
assembler()
chest()

if PREVIEW:
    names = ["miner", "smelter_m", "constructor", "assembler", "chest"]
    objs = [bpy.data.objects[n] for n in names]
    preview(PREVIEW, objs, 2.3, camera=(2.5, -10.0, 4.5), target=(0, 0, 1.2), lens=35)
export(OUT)
