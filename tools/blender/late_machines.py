# Builds the late-game chain's four machines (v11 J8) into godot/art/late_machines.glb, on the shared
# machine housing of tools/blender/machines.py (imported for its helpers; machines.glb is not re-exported):
# "blender" (a lidded mixing vat with two feed hoppers) and "blender_head" (the drive head on its lid
# that the game turns), "converter" (two coil pylons either side of a crucible holding a glowing core)
# and "converter_rings" (the two tilted rings the game turns about the core), "accelerator" (a ring of
# beam pipe raised on four magnet pylons round a tall target column) and "accelerator_bunch" (the
# glowing particle bunch the game sends round the ring), "encoder" (a dark Holder monolith inlaid with
# glowing lines, on a stepped plinth) and "encoder_halo" (the ring of data slabs that turns about it).
# Each sits on one 2 m build cell in its own frame (y up, z out of its front); the moving parts are
# modelled where they sit, so the game adds them at the origin. Paint is by material slot: "Panel",
# "Dark", "Trim", "Band", "Glow".
# Run: blender -b -P tools/blender/late_machines.py -- [--preview out.png]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import cyl, export, join, lathe, preview, torus  # noqa: E402
from machines import BAND, BAND_Y, DARK, DECK, GLOW, PANEL, TRIM, front_wall, housing, plate, side_wall  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/late_machines.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

RING_Y = 2.55  # the accelerator's ring height
RING_R = 0.78  # and its radius


def ball(x, y, z, r, mat, steps=20):
    """A sphere of radius `r` at game point (x, y, z), lathed."""
    prof = [(0.0, y - r)] + [(r * math.sin(a), y - r * math.cos(a)) for a in (i * math.pi / 8 for i in range(1, 8))] + [(0.0, y + r)]
    o = lathe(prof, mat, steps=steps)
    o.location = (x, -z, 0)
    return o


def blender_machine():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # The vat: a foot ring, an off-white drum belted in the band's colour, a dark lid.
    p += [cyl((0, DECK, -0.1), (0, DECK + 0.1, -0.1), 0.62, DARK, 28, bevel=0.01),
          cyl((0, DECK + 0.1, -0.1), (0, 2.55, -0.1), 0.56, PANEL, 28, bevel=0.015),
          cyl((0, 2.55, -0.1), (0, 2.66, -0.1), 0.6, DARK, 28, bevel=0.015)]
    p += [torus((0, y, -0.1), (0, 1, 0), 0.565, 0.035, BAND) for y in (1.95, 2.35)]
    # Two feed hoppers on the front corners, funnels piped into the drum.
    for x in (-0.55, 0.55):
        p += [cyl((x, DECK, 0.55), (x, 2.1, 0.55), 0.06, DARK, 10),
              cyl((x, 2.1, 0.55), (x, 2.55, 0.55), 0.08, PANEL, 16, top=0.22),
              cyl((x, 2.55, 0.55), (x, 2.6, 0.55), 0.23, DARK, 16),
              cyl((x, 2.2, 0.55), (x * 0.55, 2.2, 0.25), 0.04, DARK, 8)]
    join("blender", p)
    # The drive head on the lid: a motor drum, two stubby blades and a trim cap.
    q = [cyl((0, 2.66, -0.1), (0, 2.95, -0.1), 0.2, PANEL, 20, bevel=0.012), cyl((0, 2.95, -0.1), (0, 3.02, -0.1), 0.12, TRIM, 16)]
    q += [plate((0, 2.78, -0.1), (0.9, 0.08, 0.14), DARK, cut=0.02), plate((0, 2.86, -0.1), (0.14, 0.06, 0.7), BAND, cut=0.015)]
    join("blender_head", q)


def converter():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # Two coil pylons, wound in band rings, capped in trim.
    for x in (-0.6, 0.6):
        p += [cyl((x, DECK, 0.0), (x, 3.0, 0.0), 0.12, DARK, 14), cyl((x, 3.0, 0.0), (x, 3.12, 0.0), 0.17, TRIM, 14)]
        p += [torus((x, y, 0.0), (0, 1, 0), 0.14, 0.04, BAND) for y in (1.9, 2.1, 2.3, 2.5, 2.7)]
    # The crucible on its pedestal, holding the glowing core.
    p += [cyl((0, DECK, 0), (0, 1.95, 0), 0.18, DARK, 16),
          lathe([(0.0, 1.95), (0.3, 1.98), (0.4, 2.15), (0.38, 2.22), (0.0, 2.1)], PANEL, steps=24),
          ball(0, 2.38, 0, 0.2, GLOW)]
    join("converter", p)
    # The two rings about the core, tilted against each other.
    q = []
    for tilt in (0.5, -0.5):
        q.append(torus((0, 2.38, 0), (math.sin(tilt), math.cos(tilt), 0), 0.38, 0.025, TRIM))
    q.append(torus((0, 2.38, 0), (0, 0.2, 1), 0.44, 0.02, DARK))
    join("converter_rings", q)


def accelerator():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # Four magnet pylons carrying the ring, each a band-coloured yoke.
    for a in range(4):
        ang = math.pi / 4 + a * math.pi / 2
        x, z = RING_R * math.cos(ang), RING_R * math.sin(ang)
        p += [cyl((x, DECK, z), (x, RING_Y - 0.12, z), 0.06, DARK, 10),
              plate((x, RING_Y, z), (0.26, 0.3, 0.26), BAND, rot=(0, 0, -ang), cut=0.03)]
    # The ring of beam pipe, a glowing line along its inside.
    p += [torus((0, RING_Y, 0), (0, 1, 0), RING_R, 0.09, PANEL), torus((0, RING_Y, 0), (0, 1, 0), RING_R - 0.085, 0.025, GLOW)]
    # The tall target column, fed from the ring by one pipe, a lit window at its head.
    p += [cyl((0, DECK, 0), (0, 3.2, 0), 0.16, PANEL, 18, bevel=0.01), cyl((0, 3.2, 0), (0, 3.3, 0), 0.2, DARK, 18),
          cyl((0, 2.9, 0), (0, 3.08, 0), 0.165, GLOW, 18), cyl((0, RING_Y, 0), (RING_R - 0.08, RING_Y, 0), 0.04, DARK, 8)]
    p += [torus((0, y, 0), (0, 1, 0), 0.165, 0.02, TRIM) for y in (2.0, 2.3)]
    join("accelerator", p)
    # The particle bunch, riding the ring.
    join("accelerator_bunch", [ball(0, RING_Y, RING_R, 0.11, GLOW, steps=12)])


def encoder():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # A stepped plinth and the Holders' dark monolith, inlaid with glowing lines down each face.
    p += [plate((0, DECK + 0.06, 0), (0.9, 0.12, 0.9), DARK, cut=0.02), plate((0, DECK + 0.18, 0), (0.65, 0.12, 0.65), TRIM, cut=0.02),
          plate((0, 2.5, 0), (0.38, 1.85, 0.38), DARK, cut=0.05)]
    for x, z, sx, sz in ((0, 0.192, 0.04, 0.01), (0, -0.192, 0.04, 0.01), (0.192, 0, 0.01, 0.04), (-0.192, 0, 0.01, 0.04)):
        p += [plate((x, 2.4, z), (sx, 1.3, sz), GLOW, cut=0.004), plate((x * 0.6 if x else 0.08, 2.95, z * 0.6 if z else 0.08), (0.06, 0.04, 0.06), GLOW, cut=0.004)]
    p.append(cyl((0, 3.42, 0), (0, 3.6, 0), 0.12, PANEL, 4, top=0.0))
    join("encoder", p)
    # The halo: six thin data slabs on a dark ring, turning about the monolith.
    q = [torus((0, 2.3, 0), (0, 1, 0), 0.62, 0.02, DARK)]
    for i in range(6):
        ang = i * math.pi / 3
        q.append(plate((0.62 * math.sin(ang), 2.3, 0.62 * math.cos(ang)), (0.22, 0.34, 0.04), BAND, rot=(0, 0, -ang), cut=0.015))
    join("encoder_halo", q)


blender_machine()
converter()
accelerator()
encoder()

if PREVIEW:
    names = ("blender", "converter", "accelerator", "encoder")
    moving = {"blender": "blender_head", "converter": "converter_rings", "accelerator": "accelerator_bunch", "encoder": "encoder_halo"}
    for n in names:
        bpy.data.objects[moving[n]].parent = bpy.data.objects[n]
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 2.6, camera=(1.5, -9.5, 4.5), target=(0, 0, 1.7), lens=35)
    for n in names:
        bpy.data.objects[moving[n]].parent = None
export(OUT)
