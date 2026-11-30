# Builds the Holders' Beacon (the v11 megaproject, J6) into godot/art/beacon.glb, in the machines' style
# (off-white panels, charcoal frames, an orange trim line, teal lights), as five parts the game shows
# one by one as the phases are paid: "beacon_site" (the plinth and survey stakes, from the moment it is
# placed), "beacon_footing" (an anchored ring footing), "beacon_lattice" (a three-legged lattice mast
# 15 m tall), "beacon_core" (the core housing at the top) and "beacon_crown"
# (the emitter crown, the last phase: lit). It stands on one 2 m build cell in its own frame (y up, z out
# of its front); the footing reaches past the cell, the mast's legs stand inside it.
# The game paints by material slot: "Panel", "Dark", "Trim", "Glow".
# Run: blender -b -P tools/blender/beacon.py -- [--preview out.png]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, lathe, material, preview, torus  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/beacon.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

PANEL = material("Panel", (0.62, 0.58, 0.5), 0.55)
DARK = material("Dark", (0.075, 0.075, 0.08), 0.5, 0.3)
TRIM = material("Trim", (0.6, 0.2, 0.03), 0.5)
GLOW = material("Glow", (0.08, 0.8, 0.69), 0.3, emit=(0.08, 0.8, 0.69))

TOP = 15.0  # where the lattice ends and the core sits
LEGS = 3


def leg_at(i, y):
    """Where leg `i` stands at height `y`: 0.85 m out at the foot, closing to 0.38 m at the top."""
    r = 0.85 + (0.38 - 0.85) * (y / TOP)
    a = math.tau * i / LEGS + math.pi / 2
    return (r * math.cos(a), y, r * math.sin(a))


def site():
    """A low round plinth with a trim line and three survey stakes where the legs will stand."""
    p = [lathe([(0.0, 0.0), (0.98, 0.0), (0.98, 0.18), (0.9, 0.24), (0.0, 0.24)], DARK, steps=40),
         lathe([(0.0, 0.24), (0.86, 0.24), (0.86, 0.27), (0.0, 0.27)], PANEL, steps=40),
         torus((0, 0.2, 0), (0, 1, 0), 0.97, 0.025, TRIM)]
    for i in range(LEGS):
        x, _, z = leg_at(i, 0.0)
        p += [cyl((x, 0.27, z), (x, 0.9, z), 0.03, TRIM, 8), box((x, 0.95, z), (0.12, 0.06, 0.02), TRIM, bevel=0.0)]
    return join("beacon_site", p)


def footing():
    """The footing: a broad stepped ring anchored by six buttresses, and three leg shoes on the plinth."""
    p = [lathe([(1.0, 0.0), (1.6, 0.0), (1.6, 0.22), (1.35, 0.38), (1.0, 0.38)], PANEL, steps=48, thickness=0.0),
         torus((0, 0.3, 0), (0, 1, 0), 1.48, 0.03, TRIM)]
    for k in range(6):
        a = math.tau * k / 6 + math.pi / 6
        c, s = math.cos(a), math.sin(a)
        p.append(box((1.75 * c, 0.2, 1.75 * s), (0.36, 0.4, 0.2), DARK, rot=(0, 0, -a), bevel=0.02))
    for i in range(LEGS):
        x, _, z = leg_at(i, 0.27)
        p += [box((x, 0.42, z), (0.34, 0.3, 0.34), DARK, bevel=0.03), box((x, 0.58, z), (0.26, 0.04, 0.26), TRIM, bevel=0.0)]
    return join("beacon_footing", p)


def lattice():
    """Three legs from the shoes to TOP, braced by rings and zig-zag struts, with a ladder of lights."""
    p = []
    for i in range(LEGS):
        p.append(cyl(leg_at(i, 0.55), leg_at(i, TOP), 0.07, DARK, 10))
    y = 0.55
    step = 1.6
    while y + step <= TOP + 0.01:
        for i in range(LEGS):
            a, b = leg_at(i, y), leg_at((i + 1) % LEGS, y + step)
            p.append(cyl(a, b, 0.025, PANEL, 6))
            p.append(cyl(leg_at(i, y + step), leg_at((i + 1) % LEGS, y + step), 0.03, PANEL, 6))
        y += step
    for i in range(LEGS):
        for h in (3.0, 7.0, 11.0):
            x, yy, z = leg_at(i, h)
            p.append(box((x * 1.12, yy, z * 1.12), (0.08, 0.08, 0.08), GLOW, bevel=0.0))
    p.append(torus((0, 5.0, 0), (0, 1, 0), 0.7, 0.04, TRIM))
    return join("beacon_lattice", p)


def core():
    """The core: a squat capsule on a collar at the mast's top, ribbed, with six ports round its waist."""
    p = [lathe([(0.0, TOP - 0.1), (0.55, TOP - 0.1), (0.62, TOP + 0.1), (0.0, TOP + 0.1)], DARK, steps=36),
         lathe([(0.0, TOP + 0.1), (0.7, TOP + 0.15), (0.92, TOP + 0.55), (0.95, TOP + 1.0), (0.85, TOP + 1.45),
                (0.5, TOP + 1.75), (0.0, TOP + 1.82)], PANEL, steps=40)]
    p += [torus((0, TOP + 0.55 + 0.3 * k, 0), (0, 1, 0), 0.93 - 0.02 * k, 0.02, DARK) for k in range(3)]
    for k in range(6):
        a = math.tau * k / 6
        p.append(box((0.95 * math.cos(a), TOP + 0.85, 0.95 * math.sin(a)), (0.08, 0.22, 0.22), GLOW, rot=(0, 0, -a), bevel=0.0))
    p.append(torus((0, TOP + 1.2, 0), (0, 1, 0), 0.9, 0.025, TRIM))
    return join("beacon_core", p)


def crown():
    """The emitter: four curved vanes round a glowing lens on the core's top, pointing at the sky."""
    p = [cyl((0, TOP + 1.8, 0), (0, TOP + 2.2, 0), 0.32, DARK, 24),
         lathe([(0.0, TOP + 2.2), (0.28, TOP + 2.22), (0.3, TOP + 2.35), (0.0, TOP + 2.55)], GLOW, steps=32)]
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4
        c, s = math.cos(a), math.sin(a)
        p += [cyl((0.4 * c, TOP + 1.85, 0.4 * s), (0.75 * c, TOP + 2.6, 0.75 * s), 0.05, PANEL, 8),
              cyl((0.75 * c, TOP + 2.6, 0.75 * s), (0.6 * c, TOP + 3.3, 0.6 * s), 0.04, PANEL, 8),
              box((0.6 * c, TOP + 3.32, 0.6 * s), (0.1, 0.06, 0.1), GLOW, bevel=0.0)]
    p.append(torus((0, TOP + 2.0, 0), (0, 1, 0), 0.36, 0.03, TRIM))
    return join("beacon_crown", p)


parts = [site(), footing(), lattice(), core(), crown()]

if PREVIEW:
    preview(PREVIEW, parts, 0.0, camera=(9.0, -22.0, 9.0), target=(0, 0, 8.0), lens=30)
export(OUT)
