# Builds the base's wall pieces after their concept renders into godot/art/base_pieces.glb: "wall"
# (art_refs/concepts/wall_panel.jpeg), "window" (wall_window.jpeg) and "airlock" (the same wall as a doorway).
# A wall is a prefab panel in a thick charcoal frame with chamfered corners, bolted all round, and a bar
# across it low down: above the bar, off-white plates divided by seams (status lights on some, a big inset
# plate in the middle) under an orange band, two tabs hanging from the top rail; below it, plates round a
# keypad with a lit screen and a light strip. A window wall has the same frame and keypad, and a thick
# framed window of nine panes where the plates and the band were. Both faces are the same, the plates sit
# back in the frame with the light core showing at the ends between the two frames, and clamps stand off
# each end.
# A piece stands as base.gd places it on the edge between two 2 m cells: 2 m wide along x (centred), 2.6 m
# tall from its foot at y = 0 and 0.2 m through along z (only bolts, clamps and the keypad stand out of
# that). The game keeps its own collision boxes and paints it by material slot: "Panel", "Dark", "Trim"
# (the orange band), "Glow" (lights) and "Glass".
# Also the floor plate, the roof panel and its ceiling lamp ("Lamp", a warm light), one cell each, and the
# airlock's two door leaves ("airlock_leaf_l", "airlock_leaf_r"): each half the doorway wide, its meeting
# edge at x = 0, so the game slides them apart into the wall's core.
# The storey pieces: "stairs" and "ramp" climb a storey (2.6 m) toward -z over two cells, from their foot
# cell's back edge (z = +1) to the next cell's far edge (z = -3); "beam" runs along the top of an edge;
# "roof_slope" covers a cell like a roof, rising 1 m toward -z.
# Run: blender -b -P tools/blender/base_pieces.py -- [--preview out_dir]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, export, g, join, link, material  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/base_pieces.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

PANEL = material("Panel", (0.58, 0.6, 0.62), 0.55, 0.15)
DARK = material("Dark", (0.04, 0.045, 0.055), 0.5, 0.5)
TRIM = material("Trim", (0.89, 0.27, 0.02), 0.5)
GLOW = material("Glow", (0.07, 0.95, 0.6), 0.3, emit=(0.07, 0.95, 0.6))
GLASS = material("Glass", (0.32, 0.69, 1.0), 0.05)
# See-through in the previews too (the game paints its own glass).
GLASS.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.3
GLASS.surface_render_method = "BLENDED"

W, H = 1.0, 2.6  # half the width, and the height
FRAME = 0.14  # the frame's width round the edge
BAR = (0.665, 0.765)  # the bar across, low down
CORE = 0.062  # the light core's half depth: it shows at the ends between the frames
BACK = 0.05  # the dark backing the plates stand on, which shows in their seams
FACE = 0.078  # how far out the plates' faces stand
RIM = 0.1  # how far out the frame stands: the piece's half depth


def to_object(bm, mat):
    mesh = bpy.data.meshes.new("Part")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Part", mesh))
    o.data.materials.append(mat)
    return o


def at(axis, p, q, s):
    """A game point from outline coordinates (p, q) and `s` along `axis`: (x, y) on z, (z, y) on x."""
    return (p, q, s) if axis == "z" else (s, q, p)


def slab(outline, axis, a, b, mat, chamfer=0.006, holes=(), segments=1):
    """A plate: `outline` [(p, q)] pushed along the game's `axis` from `a` to `b` (its face, its edges
    bevelled `chamfer` in `segments`; nothing is left at `a`, which sits on something). `holes` are outlines
    of as many points cut through it."""
    bm = bmesh.new()
    loops = [outline] + list(holes)
    backs = [[bm.verts.new(g(*at(axis, p, q, a))) for p, q in loop] for loop in loops]
    fronts = [[bm.verts.new(g(*at(axis, p, q, b))) for p, q in loop] for loop in loops]
    for k, (back, front) in enumerate(zip(backs, fronts)):
        n = len(back)
        for i in range(n):
            quad = (back[i], back[(i + 1) % n], front[(i + 1) % n], front[i])
            bm.faces.new(quad if k == 0 else quad[::-1])
    if holes:
        # The face round each hole: quads between the outline and the hole (as many points each).
        outer, inner = fronts
        n = len(outer)
        front = [bm.faces.new((outer[i], outer[(i + 1) % n], inner[(i + 1) % n], inner[i])) for i in range(n)]
    else:
        front = [bm.faces.new(fronts[0])]
    bm.normal_update()
    # Face the plate out along its axis toward b.
    toward = Vector(g(*at(axis, 0, 0, b - a))).normalized()
    if front[0].normal.dot(toward) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    if chamfer:
        # The face's own rim: edges with the face on one side only.
        faced = set(front)
        edges = [e for e in bm.edges if sum(f in faced for f in e.link_faces) == 1]
        bmesh.ops.bevel(bm, geom=edges, offset=chamfer, segments=segments, affect="EDGES", profile=0.5, clamp_overlap=True)
    return to_object(bm, mat)


def chamfered_rect(x0, y0, x1, y1, c):
    """A rectangle's outline with its corners cut off `c` (counter-clockwise)."""
    return [(x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c), (x0 + c, y0)]


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def hexagon(x, y, r):
    return [(x + r * math.cos(math.tau * i / 6 + 0.3), y + r * math.sin(math.tau * i / 6 + 0.3)) for i in range(6)]


def plates(s, cells):
    """Off-white plates on face `s`: cells [(x0, y0, x1, y1)], each a little in from its neighbours so the
    seams show, or outlines already in from theirs."""
    out = []
    for c in cells:
        outline = rect(c[0] + 0.007, c[1] + 0.007, c[2] - 0.007, c[3] - 0.007) if len(c) == 4 and not isinstance(c[0], tuple) else c
        out.append(slab(outline, "z", s * BACK, s * FACE, PANEL, 0.012))
    return out


def bolts(s, points):
    return [slab(hexagon(x, y, 0.026), "z", s * (RIM - 0.004), s * (RIM + 0.013), DARK, 0.0) for x, y in points]


def light(s, x, y, w, h, colours=(GLOW,), on=FACE):
    """A status light on face `s` of something standing out to `on`: a dark plate with lamps across it."""
    parts = [slab(rect(x - w / 2, y - h / 2, x + w / 2, y + h / 2), "z", s * (on - 0.004), s * (on + 0.006), DARK, 0.003)]
    lw = (w - 0.02) / len(colours) - 0.01
    for i, m in enumerate(colours):
        lx = x - w / 2 + 0.015 + i * (lw + 0.01)
        parts.append(slab(rect(lx, y - h / 2 + 0.012, lx + lw, y + h / 2 - 0.012), "z", s * (on + 0.004), s * (on + 0.009), m, 0.0))
    return parts


def frame(s, opening=None):
    """The charcoal frame on face `s`: the chamfered rim round the edge, the bar across, and bolts (a window's
    `opening`, a chamfered outline, is left out of the backing)."""
    parts = [slab(chamfered_rect(-W, 0, W, H, 0.075), "z", s * 0.04, s * RIM, DARK, 0.016,
                  holes=[chamfered_rect(-W + FRAME, FRAME, W - FRAME, H - FRAME, 0.035)], segments=2),
             slab(rect(-W + FRAME - 0.01, BAR[0], W - FRAME + 0.01, BAR[1]), "z", s * 0.04, s * (RIM - 0.006), DARK, 0.014, segments=2),
             # Dark behind the plates, so the seams between them show.
             slab(chamfered_rect(-W + FRAME - 0.01, FRAME - 0.01, W - FRAME + 0.01, H - FRAME + 0.01, 0.01), "z", s * (BACK - 0.008),
                  s * (BACK + 0.002), DARK, 0.0, holes=[opening] if opening else ())]
    rail = [(x, H - FRAME / 2) for x in (-0.76, -0.3, 0.2, 0.78)] + [(x, FRAME / 2) for x in (-0.76, -0.42, 0.62, 0.8)]
    sides = [(side * (W - FRAME / 2), y) for side in (-1, 1) for y in (0.36, 0.95, 1.5, 2.05)]
    bar = [(x, sum(BAR) / 2) for x in (-0.76, -0.44, 0.48, 0.78)]
    parts += bolts(s, rail + sides + bar)
    return parts


def lower(s):
    """Below the bar on face `s`: plates (the outer two cut off at the bottom corner) round a keypad, a light
    strip over it, and two dark feet."""
    y0, y1 = FRAME + 0.005, BAR[0] - 0.005
    x0, x1, cut = -W + FRAME + 0.005, W - FRAME - 0.005, 0.075
    parts = plates(s, [[(x0, y0 + cut), (x0 + cut, y0), (-0.67, y0), (-0.67, y1), (x0, y1)],
                       (-0.66, FRAME, -0.36, BAR[0]), (-0.36, FRAME, 0.54, BAR[0]),
                       [(0.545, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1), (0.545, y1)]])
    # The keypad: a housing standing proud over the bottom rail, its face set with keys and a lit screen.
    kx, ky = 0.16, 0.31
    parts.append(slab(chamfered_rect(kx - 0.21, ky - 0.23, kx + 0.21, ky + 0.2, 0.05), "z", s * (FACE - 0.01), s * (RIM + 0.012), DARK, 0.012))
    parts.append(slab(chamfered_rect(kx - 0.165, ky - 0.18, kx + 0.165, ky + 0.12, 0.03), "z", s * RIM, s * (RIM + 0.016), DARK, 0.006))
    for row in range(4):
        for col in range(3):
            x, y = kx - 0.135 + col * 0.05, ky + 0.075 - row * 0.06
            parts.append(slab(rect(x - 0.019, y - 0.022, x + 0.019, y + 0.022), "z", s * (RIM + 0.014), s * (RIM + 0.022), PANEL, 0.0))
    parts.append(slab(rect(kx + 0.03, ky - 0.01, kx + 0.14, ky + 0.1), "z", s * (RIM + 0.014), s * (RIM + 0.019), GLOW, 0.003))
    parts += light(s, kx - 0.04, BAR[0] - 0.05, 0.17, 0.05)
    parts.append(slab(rect(kx + 0.06, BAR[0] - 0.07, kx + 0.1, BAR[0] - 0.03), "z", s * FACE, s * (FACE + 0.008), DARK, 0.003))
    for x0, x1, y in ((-0.56, -0.41, 0.18), (0.6, 0.73, 0.2)):
        parts.append(slab(rect(x0, y - 0.05, x1, y + 0.05), "z", s * (FACE - 0.005), s * (FACE + 0.022), DARK, 0.008))
    return parts


def upper(s):
    """Above the bar on face `s`: plates in three rows of columns, the big middle one inset, status lights,
    the orange band, and two tabs hanging from the top rail."""
    x0, x1 = -W + FRAME, W - FRAME
    band = (1.81, 1.885)
    top, mid = H - FRAME, (BAR[1], band[0])
    cols = [x0, -0.675, -0.305, 0.495, 0.79, x1]
    parts = plates(s, [(cols[i], band[1], cols[i + 1], top) for i in range(5)])
    split = 1.085
    parts += plates(s, [(x0, mid[0], -0.675, mid[1]), (-0.675, split, -0.365, mid[1]), (-0.675, mid[0], -0.365, split),
                        (-0.365, split, 0.53, mid[1]), (-0.365, mid[0], 0.53, split), (0.53, split, 0.79, mid[1]),
                        (0.53, mid[0], 0.79, split), (0.79, mid[0], x1, mid[1])])
    # The big middle plate's inset panel.
    parts.append(slab(chamfered_rect(-0.31, split + 0.06, 0.475, mid[1] - 0.06, 0.03), "z", s * (FACE - 0.004), s * (FACE + 0.006), PANEL, 0.006))
    parts.append(slab(rect(x0 - 0.01, band[0], x1 + 0.01, band[1]), "z", s * (CORE - 0.005), s * (FACE + 0.006), TRIM, 0.004))
    parts += light(s, -0.5, 1.99, 0.19, 0.05, (GLOW, TRIM))
    parts += light(s, 0.665, 1.965, 0.17, 0.05, (GLOW, TRIM))
    parts += light(s, -0.51, 1.72, 0.12, 0.045)
    parts += light(s, 0.665, 1.72, 0.12, 0.045)
    parts += tabs(s, top)
    return parts


def tabs(s, top):
    """Two notched tabs hanging from the top rail on face `s`."""
    out = []
    for xa, xb in ((-0.58, -0.45), (0.6, 0.72)):
        notch = [(xa, top + 0.02), (xa, top - 0.14), (xa + 0.035, top - 0.14), (xa + 0.035, top - 0.08), (xb - 0.035, top - 0.08),
                 (xb - 0.035, top - 0.14), (xb, top - 0.14), (xb, top + 0.02)]
        out.append(slab(notch, "z", s * (FACE - 0.006), s * (RIM - 0.008), DARK, 0.006))
    return out


def clamps():
    """Clamp handles standing off each end: three on the left, two on the right between them, so that the
    ends of two walls in a row tuck into each other's frames."""
    out = []
    for side, spans in ((-1, ((2.0, 2.36), (1.08, 1.44), (0.18, 0.54))), (1, ((1.5, 1.8), (0.66, 0.96)))):
        for y0, y1 in spans:
            out.append(slab(chamfered_rect(-0.078, y0, 0.078, y1, 0.025), "x", side * (W - 0.01), side * (W + 0.014), DARK, 0.007))
            # A handle: two arms out from the end and a grip between them.
            for y in (y0 + 0.04, y1 - 0.04):
                out.append(box((side * (W + 0.03), y, 0), (0.04, 0.04, 0.11), DARK, bevel=0.0))
            out.append(box((side * (W + 0.061), (y0 + y1) / 2, 0), (0.024, y1 - y0 - 0.04, 0.11), DARK, bevel=0.0))
    return out


def core(cells):
    """The light core through the middle, as boxes [(x0, y0, x1, y1)] (it shows at the ends)."""
    return [box(((x0 + x1) / 2, (y0 + y1) / 2, 0), (x1 - x0, y1 - y0, 2 * CORE), PANEL, bevel=0.0) for x0, y0, x1, y1 in cells]


def finish(name, parts):
    """The piece `name` from its parts, shaded flat across its hard edges."""
    o = join(name, parts)
    for q in bpy.context.scene.objects:
        q.select_set(q == o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(30))
    return o


def wall():
    parts = core([(-W, 0, W, H)]) + clamps()
    for s in (1, -1):
        parts += frame(s) + lower(s) + upper(s)
    return finish("wall", parts)


# The window's frame (outside) and its opening, a little right of the middle as on the concept; the game's
# glass collision box spans 0.9 to 2.2 m up.
WINDOW = (-0.7, 0.79, 0.785, 2.37)
OPENING = (-0.61, 0.88, 0.695, 2.28)


def window_upper(s):
    """Above the bar on face `s` of a window wall: plates down each side and over the window, the orange band
    showing as a tab either side of it, the tabs from the top rail, and lights on the window frame."""
    x0, x1, top = -W + FRAME, W - FRAME, H - FRAME
    wx0, wy0, wx1, wy1 = WINDOW
    parts = plates(s, [(x0, BAR[1], wx0 + 0.005, top), (wx1 - 0.005, BAR[1], x1, top), (wx0, wy1 - 0.005, wx1, top)])
    for xa, xb in ((x0 - 0.01, wx0 + 0.01), (wx1 - 0.01, x1 + 0.01)):
        parts.append(slab(rect(xa, 1.81, xb, 1.885), "z", s * (CORE - 0.005), s * (FACE + 0.006), TRIM, 0.004))
    parts += tabs(s, top)
    for x, y, w, colours in ((0.05, wy1 - 0.045, 0.1, (GLOW,)), (0.56, wy1 - 0.045, 0.11, (GLOW, TRIM)), (0.05, wy0 + 0.045, 0.1, (GLOW,)),
                             (0.56, wy0 + 0.045, 0.11, (GLOW, TRIM))):
        parts += light(s, x, y, w, 0.04, colours, on=0.092)
    return parts


def window_frame():
    """The thick window frame through the wall, its corners cut, nine panes of glass in a grid of mullions
    (the middle pane the biggest)."""
    ox0, oy0, ox1, oy1 = OPENING
    parts = []
    for s in (1, -1):
        parts.append(slab(chamfered_rect(*WINDOW, 0.09), "z", 0.0, s * 0.092, DARK, 0.016,
                          holes=[chamfered_rect(*OPENING, 0.065)], segments=2))
        for f in (0.3, 0.71):
            x = ox0 + (ox1 - ox0) * f
            parts.append(slab(rect(x - 0.025, oy0 - 0.01, x + 0.025, oy1 + 0.01), "z", 0.0, s * 0.04, DARK, 0.008))
        for f in (0.27, 0.71):
            y = oy0 + (oy1 - oy0) * f
            parts.append(slab(rect(ox0 - 0.01, y - 0.025, ox1 + 0.01, y + 0.025), "z", 0.0, s * 0.04, DARK, 0.008))
        parts.append(slab(rect(ox0 - 0.01, oy0 - 0.01, ox1 + 0.01, oy1 + 0.01), "z", 0.0, s * 0.008, GLASS, 0.0))
    return parts


def window():
    wx0, wy0, wx1, wy1 = WINDOW
    # The core goes round the window, not through it.
    parts = core([(-W, 0, W, wy0 + 0.01), (-W, wy1 - 0.01, W, H), (-W, wy0, wx0 + 0.01, wy1), (wx1 - 0.01, wy0, W, wy1)])
    parts += clamps() + window_frame()
    for s in (1, -1):
        parts += frame(s, chamfered_rect(*WINDOW, 0.09)) + lower(s) + window_upper(s)
    return finish("window", parts)


# The airlock's doorway, matching the game's collision: posts 0.35 m wide each side and a lintel 0.35 m
# deep leave an opening 1.3 m wide and 2.25 m tall, which the game fills with its lit membrane.
DOOR = (0.65, 2.25)
JAMB = 0.1  # the door surround's width round the opening


def airlock_rim(s):
    """The charcoal rim on face `s` round the top and sides, its bottom rail only under the posts (the
    doorway reaches the floor), and its bolts."""
    f, ci, co, dx = FRAME, 0.035, 0.075, DOOR[0] + JAMB
    outline = [(-W, 0), (-dx, 0), (-dx, f), (-W + f, f), (-W + f, H - f - ci), (-W + f + ci, H - f), (W - f - ci, H - f),
               (W - f, H - f - ci), (W - f, f), (dx, f), (dx, 0), (W, 0), (W, H - co), (W - co, H), (-W + co, H), (-W, H - co)]
    parts = [slab(outline, "z", s * 0.04, s * RIM, DARK, 0.016, segments=2)]
    for side in (-1, 1):
        x0, x1 = sorted((side * (W - f + 0.01), side * dx))
        parts.append(slab(rect(x0, BAR[0], x1, BAR[1]), "z", s * 0.04, s * (RIM - 0.006), DARK, 0.014, segments=2))
        parts.append(slab(rect(x0, f - 0.01, x1, H - f + 0.01), "z", s * (BACK - 0.008), s * (BACK + 0.002), DARK, 0.0))
    parts.append(slab(rect(-dx, DOOR[1] + JAMB, dx, H - f + 0.01), "z", s * (BACK - 0.008), s * (BACK + 0.002), DARK, 0.0))
    rail = [(x, H - f / 2) for x in (-0.76, -0.3, 0.3, 0.76)]
    sides = [(side * (W - f / 2), y) for side in (-1, 1) for y in (0.36, 0.95, 1.5, 2.05)]
    return parts + bolts(s, rail + sides)


def airlock_face(s):
    """Face `s` of the posts and lintel: off-white plates up each post, the orange band across the lintel
    with a status light on it, a light strip on the left post and a keypad on the right one."""
    x0, dx, top = -W + FRAME, DOOR[0] + JAMB, H - FRAME
    lintel = DOOR[1] + JAMB
    parts = []
    for side in (-1, 1):
        a, b = sorted((side * -x0, side * dx))
        parts += plates(s, [(a, FRAME, b, BAR[0]), (a, BAR[1], b, 1.6), (a, 1.6, b, lintel)])
    parts.append(slab(rect(x0 - 0.01, lintel, -x0 + 0.01, top), "z", s * (CORE - 0.005), s * (FACE + 0.006), TRIM, 0.004))
    parts += light(s, 0.0, (lintel + top) / 2, 0.24, 0.06, (TRIM, GLOW, TRIM), on=FACE + 0.006)
    parts += light(s, -(W - FRAME + dx) / 2, 1.25, 0.06, 0.42)
    # The keypad: a housing standing proud over the right post, keys under a lit screen.
    kx, ky = (W - FRAME + dx) / 2, 1.22
    parts.append(slab(chamfered_rect(kx - 0.075, ky - 0.17, kx + 0.075, ky + 0.17, 0.03), "z", s * (FACE - 0.01), s * (RIM + 0.03), DARK, 0.01))
    parts.append(slab(rect(kx - 0.05, ky + 0.04, kx + 0.05, ky + 0.13), "z", s * (RIM + 0.028), s * (RIM + 0.034), GLOW, 0.003))
    for row in range(3):
        for col in range(2):
            x, y = kx - 0.025 + col * 0.05, ky - 0.01 - row * 0.05
            parts.append(slab(rect(x - 0.018, y - 0.018, x + 0.018, y + 0.018), "z", s * (RIM + 0.028), s * (RIM + 0.036), PANEL, 0.0))
    return parts


def door_surround():
    """The thick door surround through the wall, its top corners cut, standing out past the rim on both
    faces, with orange hazard stripes up the foot of each jamb and a dark sill across the floor."""
    w, h, j = DOOR[0], DOOR[1], JAMB
    outline = [(-w - j, 0), (-w, 0), (-w, h - 0.06), (-w + 0.06, h), (w - 0.06, h), (w, h - 0.06), (w, 0), (w + j, 0),
               (w + j, h + j - 0.09), (w + j - 0.09, h + j), (-w - j + 0.09, h + j), (-w - j, h + j - 0.09)]
    out = []
    for s in (1, -1):
        out.append(slab(outline, "z", 0.0, s * (RIM + 0.015), DARK, 0.018, segments=2))
        for side in (-1, 1):
            for k in range(4):
                y = 0.06 + k * 0.16
                stripe = [(side * w, y), (side * (w + j), y + 0.07), (side * (w + j), y + 0.14), (side * w, y + 0.07)]
                out.append(slab(stripe if side > 0 else stripe[::-1], "z", s * (RIM + 0.013), s * (RIM + 0.02), TRIM, 0.0))
    out.append(box((0, 0.012, 0), (2 * w, 0.024, 2 * (RIM + 0.015)), DARK, bevel=0.0))
    return out


LEAF = 0.03  # a door leaf's half thickness


def airlock_leaf(side):
    """One leaf of the airlock's door, reaching from its meeting edge at x = 0 to `side` (-1 left, +1 right)
    across half the doorway: a charcoal frame round off-white plates, a window high up beside the meeting
    edge, orange hazard stripes slanting across its foot, a pull handle and a dark seal down the meeting
    edge, the same on both faces."""
    w, h = DOOR[0] - 0.01, DOOR[1] - 0.01
    def xs(a, b):
        return sorted((side * a, side * b))
    x0, x1 = xs(0.0, w)
    win = (0.09, 1.42, 0.34, 1.98)
    wx0, wx1 = xs(win[0], win[2])
    parts = []
    for s in (1, -1):
        parts.append(slab(rect(x0, 0.0, x1, h), "z", 0.0, s * (LEAF - 0.006), DARK, 0.0))
        hole = rect(x0 + 0.05, 0.05, x1 - 0.05, h - 0.05)
        parts.append(slab(rect(x0, 0.0, x1, h), "z", s * (LEAF - 0.008), s * LEAF, DARK, 0.008, holes=[hole]))
        # Plates round the window, and one long one below, over the stripes.
        ex0, ex1 = xs(0.05, w - 0.05)
        cells = [(ex0, 0.42, ex1, 1.36),
                 (ex0, win[3] + 0.04, ex1, h - 0.05),
                 (ex0, 1.36, ex1, win[1] - 0.04)]
        cells += [(ex0, win[1] - 0.04, wx0 - 0.03, win[3] + 0.04), (wx1 + 0.03, win[1] - 0.04, ex1, win[3] + 0.04)]
        for c in cells:
            if c[2] - c[0] > 0.03:
                parts.append(slab(rect(c[0] + 0.005, c[1] + 0.005, c[2] - 0.005, c[3] - 0.005), "z", s * (LEAF - 0.01), s * (LEAF - 0.002), PANEL, 0.006))
        # The window: a dark frame standing proud round a pane.
        parts.append(slab(rect(wx0 - 0.03, win[1] - 0.03, wx1 + 0.03, win[3] + 0.03), "z", s * (LEAF - 0.008), s * (LEAF + 0.006), DARK, 0.006,
                          holes=[rect(wx0, win[1], wx1, win[3])]))
        # Hazard stripes slanting across the foot on a dark band.
        parts.append(slab(rect(ex0, 0.05, ex1, 0.4), "z", s * (LEAF - 0.01), s * (LEAF - 0.003), DARK, 0.0))
        for k in range(5):
            u = 0.02 + k * 0.14
            a, b = side * u, side * (u + 0.07)
            stripe = [(a, 0.08), (b, 0.08), (b + side * 0.18, 0.37), (a + side * 0.18, 0.37)]
            stripe = [(min(max(p, x0 + 0.06), x1 - 0.06), q) for p, q in stripe]
            if side < 0:
                stripe = stripe[::-1]
            parts.append(slab(stripe, "z", s * (LEAF - 0.004), s * (LEAF + 0.001), TRIM, 0.0))
        # A pull handle beside the meeting edge, on stand-offs.
        hx = side * 0.06
        parts.append(slab(rect(hx - 0.014, 0.95, hx + 0.014, 1.32), "z", s * (LEAF + 0.025), s * (LEAF + 0.04), PANEL, 0.006))
        for y in (0.98, 1.29):
            parts.append(slab(rect(hx - 0.01, y - 0.01, hx + 0.01, y + 0.01), "z", s * LEAF, s * (LEAF + 0.026), DARK, 0.0))
    sx0, sx1 = xs(0.0, 0.018)
    parts.append(slab(rect(sx0, 0.02, sx1, h - 0.02), "z", -(LEAF + 0.004), LEAF + 0.004, DARK, 0.0))
    parts.append(slab(rect(wx0, win[1], wx1, win[3]), "z", -0.006, 0.006, GLASS, 0.0))
    return finish("airlock_leaf_" + ("l" if side < 0 else "r"), parts)


def airlock():
    w, h = DOOR
    parts = core([(-W, 0, -w, H), (w, 0, W, H), (-w, h, w, H)]) + clamps() + door_surround()
    for s in (1, -1):
        parts += airlock_rim(s) + airlock_face(s)
    return finish("airlock", parts)



LAMP = material("Lamp", (1.0, 0.78, 0.5), 0.4, emit=(1.0, 0.78, 0.5))
C = 1.0  # half a build cell


def floor():
    """A floor plate for one 2 m cell, its top at y = 0: four off-white plates on a dark tray, their seams
    showing, dark slots across the middle and bolts at the plates' corners."""
    parts = [box((0, -0.11, 0), (2 * C, 0.18, 2 * C), DARK, bevel=0.0)]
    for x0, z0 in ((-C, -C), (0.0, -C), (-C, 0.0), (0.0, 0.0)):
        parts.append(box((x0 + C / 2, -0.02, z0 + C / 2), (C - 0.03, 0.04, C - 0.03), PANEL, bevel=0.006))
    parts += [box((0, 0.004, z * 0.12), (1.2, 0.008, 0.04), DARK, bevel=0.0) for z in (-1.5, -0.5, 0.5, 1.5)]
    parts += [box((x, 0.004, z), (0.035, 0.012, 0.035), DARK, bevel=0.0) for x in (-0.9, -0.1, 0.1, 0.9) for z in (-0.9, -0.1, 0.1, 0.9)]
    # Guide lights: a lit dot sunk at each plate's outer corner, so a row of floors reads as a lit walkway
    # in the dark (v12), and a dark kick strip round the tray's edge.
    parts += [box((x, 0.002, z), (0.06, 0.006, 0.06), GLOW, bevel=0.0) for x in (-0.94, 0.94) for z in (-0.94, 0.94)]
    parts += [box((0, -0.03, s * (C - 0.01)), (2 * C, 0.05, 0.02), DARK, bevel=0.0) for s in (-1, 1)]
    return finish("floor", parts)


def roof():
    """A roof panel over one cell, 0.05 m wider each side to lap its neighbours, from y = 0 up: ceiling
    plates underneath, a dark core, ribbed off-white plates on top and an orange strip across."""
    r = C + 0.05
    parts = [box((0, 0.075, 0), (2 * r, 0.09, 2 * r), DARK, bevel=0.0)]
    for x0, z0 in ((-r, -r), (0.0, -r), (-r, 0.0), (0.0, 0.0)):
        parts.append(box((x0 + r / 2, 0.015, z0 + r / 2), (r - 0.03, 0.03, r - 0.03), PANEL, bevel=0.005))
        parts.append(box((x0 + r / 2, 0.135, z0 + r / 2), (r - 0.03, 0.03, r - 0.03), PANEL, bevel=0.005))
    parts += [box((x, 0.165, 0), (0.05, 0.03, 2 * r - 0.04), DARK, bevel=0.006) for x in (-0.75, -0.25, 0.25, 0.75)]
    parts.append(box((0, 0.165, 0), (2 * r - 0.04, 0.035, 0.12), TRIM, bevel=0.006))
    return finish("roof", parts)


def roof_lamp():
    """A ceiling lamp hung under a roof panel: a dark housing round a warm lit face."""
    # v12: a bezel round the face and four bolts, so it reads as a fitting rather than a flat square.
    parts = [box((0, -0.025, 0), (0.5, 0.05, 0.5), DARK, bevel=0.01), box((0, -0.052, 0), (0.42, 0.006, 0.42), LAMP, bevel=0.0)]
    parts += [box((0, -0.056, s * 0.225), (0.5, 0.012, 0.03), PANEL, bevel=0.003) for s in (-1, 1)]
    parts += [box((s * 0.225, -0.056, 0), (0.03, 0.012, 0.42), PANEL, bevel=0.003) for s in (-1, 1)]
    parts += [box((x, -0.06, z), (0.025, 0.01, 0.025), DARK, bevel=0.0) for x in (-0.225, 0.225) for z in (-0.225, 0.225)]
    return finish("roof_lamp", parts)


def metal_wall():
    """A heavier wall in the same frame: dark-ribbed corrugated steel sheets above and below the bar, a
    riveted strap across the middle and the orange band high up."""
    parts = core([(-W, 0, W, H)]) + clamps()
    x0, x1 = -W + FRAME, W - FRAME
    for s in (1, -1):
        parts += frame(s)
        for y0, y1 in ((FRAME, BAR[0]), (BAR[1], H - FRAME)):
            parts.append(slab(rect(x0, y0, x1, y1), "z", s * BACK, s * (FACE - 0.03), PANEL, 0.0))
            n = int((x1 - x0) / 0.12)
            for i in range(n):
                x = x0 + 0.06 + i * (x1 - x0 - 0.12) / (n - 1)
                parts.append(slab(rect(x - 0.025, y0 + 0.01, x + 0.025, y1 - 0.01), "z", s * (FACE - 0.03), s * FACE, PANEL if i % 2 else DARK, 0.006))
        parts.append(slab(rect(x0 - 0.01, 1.45, x1 + 0.01, 1.55), "z", s * BACK, s * (FACE + 0.01), DARK, 0.01))
        parts += bolts(s, [(x, 1.5) for x in (-0.7, -0.35, 0.0, 0.35, 0.7)])
        parts.append(slab(rect(x0 - 0.01, 2.12, x1 + 0.01, 2.19), "z", s * (CORE - 0.005), s * (FACE + 0.006), TRIM, 0.004))
    return finish("metal_wall", parts)


def glass_wall():
    """A wall that is nearly all window: the frame and bar, a pane above the bar split by thin dark
    mullions, plates below it."""
    opening = chamfered_rect(-W + FRAME + 0.04, BAR[1] + 0.04, W - FRAME - 0.04, H - FRAME - 0.04, 0.03)
    parts = core([(-W, 0, -W + FRAME, H), (W - FRAME, 0, W, H), (-W, 0, W, BAR[1]), (-W, H - FRAME, W, H)]) + clamps()
    parts.append(slab(rect(-W + FRAME, BAR[1], W - FRAME, H - FRAME), "z", -0.012, 0.012, GLASS, 0.0))
    for s in (1, -1):
        parts += frame(s, opening) + lower(s)
        for x in (-0.28, 0.28):
            parts.append(slab(rect(x - 0.02, BAR[1], x + 0.02, H - FRAME), "z", s * 0.012, s * 0.05, DARK, 0.004))
        parts.append(slab(rect(-W + FRAME, 1.65, W - FRAME, 1.69), "z", s * 0.012, s * 0.05, DARK, 0.004))
    return finish("glass_wall", parts)


def half_wall():
    """A railing on the edge, 1.1 m high: a low plated wall in a dark frame, posts at both ends and a
    rounded top rail with the orange band under it."""
    top = 1.1
    parts = [box((0, top / 2, 0), (2 * W - 0.1, top - 0.1, 2 * CORE), PANEL, bevel=0.0)]
    for x in (-W + 0.06, W - 0.06):
        parts.append(box((x, top / 2, 0), (0.12, top, 0.16), DARK, bevel=0.02))
    parts += [box((0, top, 0), (2 * W, 0.08, 0.18), DARK, bevel=0.03), box((0, top - 0.09, 0), (2 * W - 0.14, 0.05, 0.15), TRIM, bevel=0.005),
              box((0, 0.05, 0), (2 * W, 0.1, 0.18), DARK, bevel=0.01)]
    for s in (1, -1):
        parts += plates(s, [(-W + 0.13, 0.12, -0.3, top - 0.14), (-0.3, 0.12, 0.3, top - 0.14), (0.3, 0.12, W - 0.13, top - 0.14)])
    return finish("half_wall", parts)


def doorway():
    """An open doorway between rooms: the airlock's surround without its leaves, 1.3 m clear."""
    parts = core([(-W, 0, -0.65, H), (0.65, 0, W, H), (-W, 2.2, W, H)]) + clamps()
    for s in (1, -1):
        parts += [slab(chamfered_rect(-W, 0, -0.65, H, 0.05), "z", s * 0.04, s * RIM, DARK, 0.012),
                  slab(chamfered_rect(0.65, 0, W, H, 0.05), "z", s * 0.04, s * RIM, DARK, 0.012),
                  slab(rect(-0.65, 2.2, 0.65, H - 0.02), "z", s * 0.04, s * RIM, DARK, 0.012),
                  slab(rect(-0.6, 2.25, 0.6, 2.32), "z", s * RIM, s * (RIM + 0.01), TRIM, 0.003)]
        parts += plates(s, [(-W + 0.06, 0.1, -0.71, 2.1), (0.71, 0.1, W - 0.06, 2.1)])
        parts += light(s, 0.82, 1.4, 0.14, 0.05)
    return finish("doorway", parts)


def metal_floor():
    """A grated steel floor: a dark tray under a grid of thin bars, a plated rim round it."""
    parts = [box((0, -0.11, 0), (2 * C, 0.18, 2 * C), DARK, bevel=0.0)]
    for side in range(4):
        q = side % 2
        size = (2 * C, 0.05, 0.14) if q == 0 else (0.14, 0.05, 2 * C)
        pos = (0, -0.02, (C - 0.07) * (1 if side < 2 else -1)) if q == 0 else ((C - 0.07) * (1 if side < 2 else -1), -0.02, 0)
        parts.append(box(pos, size, PANEL, bevel=0.006))
    for i in range(13):
        x = -C + 0.2 + i * (2 * C - 0.4) / 12
        parts.append(box((x, -0.015, 0), (0.025, 0.035, 2 * C - 0.3), PANEL, bevel=0.0))
    parts += [box((0, -0.03, z), (2 * C - 0.3, 0.02, 0.03), DARK, bevel=0.0) for z in (-0.5, 0.0, 0.5)]
    return finish("metal_floor", parts)


def glass_roof():
    """A skylight panel: the roof's dark frame round four glass panes split by a cross of ribs."""
    r = C + 0.05
    parts = [box((0, 0.075, 0), (2 * r, 0.03, 2 * r), GLASS, bevel=0.0)]
    for side in (-1, 1):
        parts += [box((side * (r - 0.06), 0.075, 0), (0.12, 0.15, 2 * r), DARK, bevel=0.01),
                  box((0, 0.075, side * (r - 0.06)), (2 * r, 0.15, 0.12), DARK, bevel=0.01)]
    parts += [box((0, 0.09, 0), (0.08, 0.12, 2 * r), DARK, bevel=0.01), box((0, 0.09, 0), (2 * r, 0.12, 0.08), DARK, bevel=0.01),
              box((0, 0.155, 0), (2 * r - 0.1, 0.02, 0.06), TRIM, bevel=0.004)]
    return finish("glass_roof", parts)


RUN = 4 * C  # stairs and ramps climb over two cells
SLOPE = math.atan2(H, RUN)


def along(t, lift=0.0):
    """The point a share `t` up a stair's or ramp's slope, `lift` over it: (z, y)."""
    return C - t * RUN, t * H + lift


def stringer(x0, x1, mat):
    """A dark side beam along a climb, from the floor at its foot to the storey's floor at its head."""
    return slab([(C, 0.0), (C - 0.45, 0.0), (C - RUN, H - 0.32), (C - RUN, H + 0.02), (C, 0.36)], "x", x0, x1, mat, 0.01)


def stairs():
    """Stairs up a storey: thirteen off-white treads with orange nosings on dark risers, between dark
    stringers, and two posts under the head."""
    n = 13
    rise, run = H / n, RUN / n
    parts = []
    for i in range(n):
        top = (i + 1) * rise
        z0 = C - i * run
        parts += [box((0, top - 0.03, z0 - run / 2), (1.66, 0.06, run + 0.01), PANEL, bevel=0.006),
                  box((0, top - 0.012, z0 - 0.025), (1.6, 0.026, 0.05), TRIM, bevel=0.004),
                  box((0, top - rise / 2 - 0.03, z0 - 0.02), (1.64, rise - 0.06, 0.03), DARK, bevel=0.0)]
    parts += [stringer(-0.97, -0.83, DARK), stringer(0.97, 0.83, DARK)]
    parts += [box((x, (H - 0.3) / 2, C - RUN + 0.2), (0.12, H - 0.3, 0.12), DARK, bevel=0.01) for x in (-0.9, 0.9)]
    return finish("stairs", parts)


def ramp():
    """A ramp up a storey: a plated deck ribbed for grip, orange edge strips, dark side beams and posts."""
    length = math.hypot(RUN, H)
    mid = along(0.5, -0.06)
    parts = [box((0, mid[1], mid[0]), (1.66, 0.12, length), PANEL, rot=(SLOPE, 0, 0), bevel=0.006)]
    for i in range(1, 16):
        z, y = along(i / 16, 0.01)
        parts.append(box((0, y, z), (1.5, 0.025, 0.05), DARK, rot=(SLOPE, 0, 0), bevel=0.0))
    for x in (-0.76, 0.76):
        z, y = along(0.5, 0.005)
        parts.append(box((x, y, z), (0.06, 0.02, length - 0.1), TRIM, rot=(SLOPE, 0, 0), bevel=0.0))
    parts += [stringer(-0.97, -0.83, DARK), stringer(0.97, 0.83, DARK)]
    parts += [box((x, (H - 0.3) / 2, C - RUN + 0.2), (0.12, H - 0.3, 0.12), DARK, bevel=0.01) for x in (-0.9, 0.9)]
    return finish("ramp", parts)


def beam():
    """A steel I-beam along the top of an edge: dark flanges and web, an orange stripe along the web, and
    bolted plates at its ends."""
    top, deep = H, 0.3
    parts = [box((0, top - 0.025, 0), (2 * W, 0.05, 0.2), DARK, bevel=0.008),
             box((0, top - deep + 0.025, 0), (2 * W, 0.05, 0.2), DARK, bevel=0.008),
             box((0, top - deep / 2, 0), (2 * W, deep - 0.1, 0.06), DARK, bevel=0.0)]
    for s in (1, -1):
        parts.append(box((0, top - deep / 2, s * 0.032), (2 * W - 0.4, 0.05, 0.006), TRIM, bevel=0.0))
        for x in (-W + 0.1, W - 0.1):
            parts.append(box((x, top - deep / 2, s * 0.04), (0.14, deep - 0.1, 0.02), PANEL, bevel=0.004))
            parts += [box((x, top - deep / 2 + d, s * 0.052), (0.03, 0.03, 0.012), DARK, bevel=0.0) for d in (-0.06, 0.06)]
    return finish("beam", parts)


ROOF_RISE = 1.0


def roof_slope():
    """A roof panel tilted to rise 1 m toward -z over one cell: ribbed off-white plates on a dark core, an
    orange strip at the eave, dark gables closing its sides and back, and a flat ceiling plate under it."""
    r = C + 0.05
    length = math.hypot(2 * r, ROOF_RISE)
    tilt = math.atan2(ROOF_RISE, 2 * r)
    parts = [box((0, 0.015, 0), (2 * r, 0.03, 2 * r), PANEL, bevel=0.005),
             box((0, ROOF_RISE / 2 + 0.09, 0), (2 * r, 0.1, length), DARK, rot=(tilt, 0, 0), bevel=0.0),
             box((0, ROOF_RISE / 2 + 0.15, 0), (2 * r - 0.06, 0.03, length - 0.04), PANEL, rot=(tilt, 0, 0), bevel=0.005)]
    for x in (-0.75, -0.25, 0.25, 0.75):
        parts.append(box((x, ROOF_RISE / 2 + 0.175, 0), (0.05, 0.03, length - 0.06), DARK, rot=(tilt, 0, 0), bevel=0.006))
    parts.append(box((0, 0.17, r - 0.06), (2 * r - 0.04, 0.035, 0.12), TRIM, rot=(tilt, 0, 0), bevel=0.006))
    for x0, x1 in ((-r, -r + 0.06), (r, r - 0.06)):
        parts.append(slab([(r, 0.0), (-r, 0.0), (-r, ROOF_RISE + 0.1)], "x", x0, x1, DARK, 0.0))
    parts.append(box((0, (ROOF_RISE + 0.1) / 2, -r + 0.03), (2 * r, ROOF_RISE + 0.1, 0.06), DARK, bevel=0.006))
    return finish("roof_slope", parts)


build = [wall(), window(), airlock(), airlock_leaf(-1), airlock_leaf(1), floor(), roof(), roof_lamp(),
         metal_wall(), glass_wall(), half_wall(), doorway(), metal_floor(), glass_roof(),
         stairs(), ramp(), beam(), roof_slope()]
for o in build:
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles")

# The concepts' camera, fitted to their silhouettes: round from the piece's +x end toward its face and up
# (degrees), its distance (m) from TARGET (a point in the piece's frame), and its lens (mm).
CAMERA = (110.0, 4.0, 2.2, 24.0)
TARGET = Vector((-0.093, 1.345, -0.121))


def studio(out_dir, pieces):
    """Each piece alone from the concepts' camera, in a light-grey studio under one sun, over nothing."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x = scene.render.resolution_y = 1024
    scene.render.film_transparent = True
    # Traced shadows and occlusion, so the seams between the plates read as they do on the concepts.
    scene.eevee.use_raytracing = True
    world = bpy.data.worlds.new("Studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.58, 0.58, 0.58, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7
    scene.world = world
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 4.0
    sun.data.angle = math.radians(15)
    sun.rotation_euler = Vector(g(-0.45, 0.75, 0.6)).to_track_quat("Z", "Y").to_euler()
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.data.lens = CAMERA[3]
    scene.camera = cam
    az, el = math.radians(CAMERA[0]), math.radians(CAMERA[1])
    target = Vector(g(*TARGET))
    cam.location = target + Vector(g(math.cos(el) * math.cos(az), math.sin(el), math.cos(el) * math.sin(az))) * CAMERA[2]
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    for o in pieces:
        for q in pieces:
            q.hide_render = q != o
        scene.render.filepath = "%s/%s.png" % (out_dir, o.name)
        bpy.ops.render.render(write_still=True)


if PREVIEW:
    studio(PREVIEW, build)
export(OUT)
