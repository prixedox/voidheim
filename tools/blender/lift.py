# Builds the conveyor lift (v11 J9) into godot/art/lift.glb, with the shared machine helpers of
# tools/blender/machines.py (imported for them; machines.glb is not re-exported): "lift", a square tower
# from a belt's deck on its storey up to a belt's deck on the storey above (STOREY over it), open front
# and back at both decks, a dark vertical belt carrying trays up its middle, slotted side walls with a
# band, and a drive housing on the cap with a status lamp.
# It sits on one 2 m build cell in its own frame (y up, z out of its front); the game paints by material
# slot: "Panel", "Dark", "Trim", "Band", "Glow".
# Run: blender -b -P tools/blender/lift.py -- [--preview out.png]
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import cyl, export, join, preview  # noqa: E402
from machines import BAND, DARK, GLOW, PANEL, TRIM, plate  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/lift.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

STOREY = 2.6  # sim/build.gd WALL_HEIGHT: the next storey's floor over this one's
DECK = 0.26  # a belt's deck over its floor (game/base.gd)
TOP = STOREY + 0.55  # the tower's cap
POST = 0.72


def mouth(y):
    """A short belt deck through the tower at height y, open front and back, with side channels."""
    return [plate((0, y - 0.05, 0), (1.3, 0.1, 1.9), DARK, cut=0.01)] + \
        [plate((x * 0.7, y - 0.06, 0), (0.1, 0.14, 1.9), PANEL) for x in (-1, 1)] + \
        [plate((x * 0.76, y - 0.04, 0), (0.012, 0.04, 1.8), TRIM, cut=0.004) for x in (-1, 1)]


def lift():
    p = [plate((0, 0.05, 0), (1.66, 0.1, 1.66), DARK, cut=0.02)]
    # Four corner posts to the cap, and the cap itself.
    p += [plate((x * POST, TOP / 2, z * POST), (0.14, TOP, 0.14), PANEL, cut=0.02) for x in (-1, 1) for z in (-1, 1)]
    p += [plate((0, TOP + 0.04, 0), (1.62, 0.08, 1.62), PANEL, cut=0.02)]
    # Side walls between the posts, slotted, a band round the middle.
    for x in (-1, 1):
        for y0, y1 in ((DECK + 0.25, 1.1), (1.4, STOREY - 0.1)):
            p.append(plate((x * 0.75, (y0 + y1) / 2, 0), (0.05, y1 - y0, 1.3), PANEL))
        p.append(plate((x * 0.78, 1.25, 0), (0.03, 0.22, 1.42), BAND, cut=0.006))
    # Ties across the front and back over each mouth.
    p += [plate((0, y, z * POST), (1.3, 0.1, 0.08), DARK) for y in (DECK + 0.6, STOREY + DECK + 0.6) for z in (-1, 1)]
    # The decks the belts run into, below and above, and the vertical belt between them with its trays.
    p += mouth(DECK) + mouth(STOREY + DECK)
    p += [plate((0, (DECK + STOREY + DECK) / 2, -0.05), (0.7, STOREY, 0.08), DARK, cut=0.01)]
    p += [plate((0, y, 0.08), (0.62, 0.04, 0.22), TRIM, cut=0.006) for y in (0.7, 1.15, 1.6, 2.05, 2.5)]
    p += [cyl((-0.4, y, -0.05), (0.4, y, -0.05), 0.09, PANEL, 14) for y in (DECK + 0.15, STOREY + DECK - 0.1)]
    # The drive on the cap: a motor drum, its housing and a lamp.
    p += [plate((0, TOP + 0.25, -0.2), (0.7, 0.34, 0.5), PANEL, cut=0.03), cyl((-0.39, TOP + 0.25, -0.2), (0.39, TOP + 0.25, -0.2), 0.14, DARK, 16),
          plate((0, TOP + 0.43, -0.2), (0.5, 0.03, 0.36), BAND, cut=0.006), cyl((0.5, TOP + 0.08, 0.5), (0.5, TOP + 0.2, 0.5), 0.05, GLOW, 10)]
    return join("lift", p)


lift()

if PREVIEW:
    preview(PREVIEW, [bpy.data.objects["lift"]], 2.6, camera=(3.5, -5.5, 3.2), target=(0, 0, 1.6), lens=35)
export(OUT)
