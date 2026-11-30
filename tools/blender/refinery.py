# Builds the refinery and the packager (v11 J7, J3's leftovers) into godot/art/refinery.glb, on the shared
# machine housing of tools/blender/machines.py (imported for its helpers; machines.glb is not re-exported):
# "refinery" (the housing with a lit heater window on its front, two tall domed tanks and a slim
# distilling column piped into them), "packager" (the housing under a hopper tank and a gantry, three
# canisters waiting on a filling plate) and "packager_head" (the filler the game stamps down onto the middle
# canister, as it does the constructor's press, from PRESS_TOP in game/base.gd).
# Each sits on one 2 m build cell in its own frame (y up, z out of its front); the game paints by material
# slot: "Panel", "Dark", "Trim", "Band", "Glow".
# Run: blender -b -P tools/blender/refinery.py -- [--preview out.png]
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import cyl, export, join, lathe, preview, torus  # noqa: E402
from machines import BAND, BAND_Y, DARK, DECK, PANEL, TRIM, front_wall, furnace_wall, housing, plate, side_wall, strut  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/refinery.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

PRESS_TOP = 2.3  # game/base.gd: where the packager's head rests; it stamps 0.45 m down
CAN_TOP = DECK + 0.22  # the canisters' lids


def tank(x, z, r, y1):
    """An upright tank standing on the deck at (x, z): a dark foot ring, an off-white shell to y1 under
    a domed cap, belted twice, once in the band's colour."""
    p = [cyl((x, DECK, z), (x, DECK + 0.12, z), r + 0.04, DARK, 24, bevel=0.01),
         cyl((x, DECK + 0.12, z), (x, y1, z), r, PANEL, 24, bevel=0.015)]
    dome = lathe([(0.0, y1 + r * 0.55), (r * 0.55, y1 + r * 0.45), (r * 0.9, y1 + r * 0.2), (r, y1), (0.0, y1)], PANEL, steps=24)
    dome.location = (x, -z, 0)
    p.append(dome)
    p += [torus((x, (DECK + y1) / 2, z), (0, 1, 0), r + 0.005, 0.035, BAND), torus((x, y1 - 0.12, z), (0, 1, 0), r + 0.005, 0.025, DARK)]
    return p


def refinery():
    p = housing(BAND_Y, (furnace_wall, side_wall, front_wall, side_wall))
    p += tank(-0.38, -0.36, 0.3, 2.85) + tank(0.38, -0.36, 0.3, 2.55)
    # The distilling column, ringed in trim, its head piped over into both tanks.
    p += [cyl((0.45, DECK, 0.4), (0.45, 3.3, 0.4), 0.13, PANEL, 16, bevel=0.01), cyl((0.45, 3.3, 0.4), (0.45, 3.38, 0.4), 0.16, DARK, 16)]
    p += [torus((0.45, y, 0.4), (0, 1, 0), 0.135, 0.022, TRIM) for y in (2.1, 2.5, 2.9)]
    p += [cyl((0.45, 3.15, 0.4), (-0.38, 3.15, -0.36), 0.045, DARK, 10), cyl((-0.38, 3.19, -0.36), (-0.38, 2.98, -0.36), 0.045, DARK, 10),
          cyl((0.45, 2.7, 0.4), (0.38, 2.7, 0.0), 0.045, DARK, 10), cyl((0.38, 2.7, 0.0), (0.38, 2.45, -0.12), 0.045, DARK, 10)]
    # A low pump between the tanks feeding the column.
    p += [plate((-0.2, DECK + 0.14, 0.32), (0.4, 0.24, 0.3), DARK, cut=0.03), cyl((0.0, DECK + 0.14, 0.4), (0.32, DECK + 0.14, 0.4), 0.05, DARK, 10)]
    return join("refinery", p)


def packager():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # The hopper at the back: a stand, a funnel and a lidded tank.
    p += [cyl((0, DECK, -0.42), (0, 2.0, -0.42), 0.12, DARK, 16), cyl((0, 2.0, -0.42), (0, 2.3, -0.42), 0.12, PANEL, 24, top=0.34),
          cyl((0, 2.3, -0.42), (0, 2.85, -0.42), 0.34, PANEL, 24, bevel=0.015), cyl((0, 2.85, -0.42), (0, 2.92, -0.42), 0.36, DARK, 24, bevel=0.01),
          torus((0, 2.55, -0.42), (0, 1, 0), 0.345, 0.03, BAND)]
    # The gantry over the filling plate, and the feed pipe from the hopper to it.
    for x in (-0.58, 0.58):
        p += [plate((x, 2.2, 0.3), (0.14, 1.2, 0.14), DARK, cut=0.02), plate((x, DECK + 0.04, 0.3), (0.24, 0.06, 0.24), DARK)]
    p += [plate((0, 2.82, 0.3), (1.3, 0.12, 0.2), DARK, cut=0.03), strut((0, 2.75, -0.2), (0, 2.82, 0.2), 0.08, 0.08, DARK)]
    # The filling plate, and three canisters on it (band-coloured plastic, dark lids).
    p.append(plate((0, DECK + 0.04, 0.3), (1.2, 0.08, 0.36), DARK, cut=0.015))
    for x in (-0.36, 0.0, 0.36):
        p += [cyl((x, DECK + 0.08, 0.3), (x, CAN_TOP - 0.03, 0.3), 0.1, BAND, 16, bevel=0.01), cyl((x, CAN_TOP - 0.03, 0.3), (x, CAN_TOP, 0.3), 0.06, DARK, 12)]
    join("packager", p)
    # The filler head about the point the game stamps down: a block on two guide rods with a nozzle.
    q = [plate((0, 0.12, 0.3), (0.38, 0.22, 0.3), PANEL, cut=0.03), plate((0, 0.01, 0.3), (0.3, 0.05, 0.24), DARK, cut=0.01),
         cyl((0, -0.015, 0.3), (0, -0.04, 0.3), 0.05, DARK, 12),
         plate((0, 0.12, 0.452), (0.2, 0.06, 0.01), BAND)]
    q += [cyl((x, 0.23, 0.3), (x, 0.66, 0.3), 0.025, PANEL, 8) for x in (-0.12, 0.12)]
    join("packager_head", q)


refinery()
packager()

lowest = min(v.co.z for v in bpy.data.objects["packager_head"].data.vertices)
assert PRESS_TOP - 0.45 + lowest >= CAN_TOP, "the packager's head would stamp through its canister"

if PREVIEW:
    preview(PREVIEW, [bpy.data.objects[n] for n in ("refinery", "packager")], 2.6, camera=(3.2, -6.0, 3.4), target=(0, 0, 1.6), lens=35)
export(OUT)
