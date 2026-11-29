# Builds the habitat and terraforming devices after their concept renders (art_refs/concepts/*.jpeg) into
# godot/art/habitat.glb: the oxygen generator (two off-white tank modules round a lit teal band in a dark
# post cage on a plinth), and on one shared octagonal base unit (off-white panels under a dark rim,
# C-shaped straps bolted over its corners, a name plate, a readout and an indicator strip) the heater
# (glowing coils in a bar cage under a lit cap), the vent stack (a panelled stack railed at its corners
# and braced to the base) and the vegetube and tree spreader (a leafy plant in a glass tube under
# a finned lamp cap); and the algae generator (lit green water and coils behind framed windows between
# off-white panel bands, strapped at its corners, under the same finned cap); and the floodlight (a dark
# mast on the base unit, scaled down, with a lamp head looking straight down from the top).
# Each sits on its 2 m cell in its own frame (y up, z toward the front); the game scales the bigger tiers
# and paints by material slot: "Panel", "Dark", "Trim", "Glow", "Coil" (a heater's glowing coils),
# "Glass", "Leaf" and "Tank" (lit algae water).
# The floodlight's lamp face is painted "Coil", which the game lights warm white. The sunshade (Cinder's
# cooler, task K5) is a tilted panel sail on a mast over the base unit.
# Run: blender -b -P tools/blender/habitat.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, g, join, lathe, link, material, preview, rounded, select_only, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/habitat.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(5)

PANEL = material("Panel", (0.72, 0.68, 0.59), 0.55)
DARK = material("Dark", (0.1, 0.1, 0.105), 0.5, 0.3)
TRIM = material("Trim", (0.81, 0.17, 0.01), 0.5)
# Lit parts: a dark body under a saturated glow, so they keep their colour instead of washing out.
GLOW = material("Glow", (0.02, 0.3, 0.22), 0.3, emit=(0.0, 1.0, 0.7))
COIL = material("Coil", (0.25, 0.03, 0.0), 0.4, emit=(1.0, 0.12, 0.0))
GLASS = material("Glass", (0.7, 0.9, 0.85), 0.05)
LEAF = material("Leaf", (0.07, 0.22, 0.03), 0.6)
TANK = material("Tank", (0.0, 0.12, 0.01), 0.1, emit=(0.0, 0.5, 0.02))
# Glass and algae water are see-through, as the game paints them.
for m, alpha in ((GLASS, 0.08), (TANK, 0.55)):
    m.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = alpha
    m.surface_render_method = "BLENDED"
for m, strength in ((GLOW, 1.3), (COIL, 1.6), (TANK, 0.8)):
    m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = strength


def chamfered(hx, hz, c):
    """A loop round a rectangle of half-sizes `hx` by `hz` with its corners cut back `c`."""
    return [(hx, -hz + c), (hx, hz - c), (hx - c, hz), (-hx + c, hz), (-hx, hz - c), (-hx, -hz + c), (-hx + c, -hz), (hx - c, -hz)]


def octagon(a, c):
    """A loop round a square of half-width `a` with its corners cut back `c`: flat faces to ±x and ±z."""
    return chamfered(a, a, c)


def smooth(o, angle=35):
    """Smooth shading across edges up to `angle` degrees, sharp beyond."""
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(angle))
    return o


def bevelled(o, width):
    """Edges sharper than 30° rounded off `width` wide in two steps; gentle curves stay smooth."""
    select_only(o)
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = width
    bv.segments = 2
    bv.limit_method = "ANGLE"
    bv.angle_limit = math.radians(30)
    bpy.ops.object.modifier_apply(modifier="Bevel")
    return smooth(o)


def prism(loop, levels, mat, bevel=0.0):
    """A solid swept up the game's y through `levels` [(y, scale)] of `loop`, its edges bevelled `bevel`."""
    o = sweep([((0, y, 0), (s, s)) for y, s in levels], loop, mat, up=(0, 0, 1))
    return bevelled(o, bevel) if bevel else smooth(o)


def bend(path, r, steps=2):
    """`path` with each inner corner rounded off by a curve of about radius `r` (none for 0)."""
    pts = [Vector(p) for p in path]
    if not r:
        return pts
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        k = min(r, (b - a).length / 2, (c - b).length / 2)
        p0, p1 = b - (b - a).normalized() * k, b + (c - b).normalized() * k
        out += [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * b + t * t * p1 for t in (j / steps for j in range(steps + 1))]
    return out + [pts[-1]]


def round_loop(points, r, steps=2):
    """The closed loop through `points` with each corner rounded off by a curve of about radius `r`."""
    pts = [Vector(p) for p in points]
    out = []
    for i, cur in enumerate(pts):
        prev, nxt = pts[i - 1], pts[(i + 1) % len(pts)]
        p0, p1 = cur + (prev - cur).normalized() * r, cur + (nxt - cur).normalized() * r
        out += [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * cur + t * t * p1 for t in (j / steps for j in range(steps + 1))]
    return out


def bar(path, size, mat, up, sides=8, e=2.6, r=0.04):
    """A bar of rounded section `size` (across its bends, along `up`) along game-frame `path`, its corners
    bent round; `up` is square to the plane the path bends in."""
    return smooth(sweep([(p, size) for p in bend(path, r)], rounded(sides, e), mat, up=up), 50)


def hoop(points, size, mat, sides=8, e=2.0, axis=(0, 1, 0)):
    """A closed bar of section `size` (in its plane, along `axis`) through game-frame `points`, a loop
    lying square to `axis`."""
    at = [Vector(p) for p in points]
    axis = Vector(axis)
    n = len(at)
    bm = bmesh.new()
    rings = []
    for i in range(n):
        t = (at[(i + 1) % n] - at[i - 1]).normalized()
        out = t.cross(axis).normalized()
        rings.append([bm.verts.new(g(*(at[i] + out * u * size[0] + axis * v * size[1]))) for u, v in rounded(sides, e)])
    for i in range(n):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Hoop")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Hoop", mesh))
    o.data.materials.append(mat)
    return smooth(o, 60)


def octagon_hoop(y, a, c, size, mat, sides=8, r=0.03, steps=2):
    """A hoop round octagon(a, c) at height `y`, its corners rounded."""
    return hoop(round_loop([(u, y, v) for u, v in octagon(a, c)], r, steps), size, mat, sides)


def helix(cx, cz, radius, y0, y1, turns, thick, mat, start=0.0, sides=6):
    """A coil of round tube (`sides` round) wound `turns` times about a vertical axis at (cx, cz)."""
    steps = int(turns * 8)
    pts = []
    for i in range(steps + 1):
        f = i / steps
        a = start + f * turns * math.tau
        pts.append(((cx + math.cos(a) * radius, y0 + (y1 - y0) * f, cz + math.sin(a) * radius), (thick, thick)))
    return smooth(sweep(pts, rounded(sides, 2.0), mat, up=(0, 1, 0)), 70)


def bolt(at, normal, mat, r=0.014):
    """A bolt head on a surface at `at` facing `normal`."""
    at, n = Vector(at), Vector(normal).normalized()
    return smooth(cyl(tuple(at - n * 0.004), tuple(at + n * 0.009), r, mat, 6), 70)


def turned(p, angle):
    """Game point `p` turned `angle` radians about the y axis (from +z toward +x)."""
    x, y, z = p
    return (x * math.cos(angle) + z * math.sin(angle), y, -x * math.sin(angle) + z * math.cos(angle))


def placed(parts, s, y=0.0):
    """`parts` scaled by `s` about the origin and lifted `y`."""
    for o in parts:
        o.data.transform(Matrix.Translation((0, 0, y)) @ Matrix.Scale(s, 4))
    return parts


# The shared base unit at full size: its apothem, how far its corners are cut back, the top of its rim.
BASE_A, BASE_C, BASE_H = 0.66, 0.37, 0.62
# How far out its corner faces stand.
BASE_CORNER = (2 * BASE_A - BASE_C) / math.sqrt(2)
# The top of the vent's stack, squat as on its concept: the game's plume (base.gd _plume) should start here.
VENT_TOP = 2.1


def unit_base(s):
    """The octagonal base unit scaled by `s`: a dark plinth, an off-white panelled body with its top
    rolled in, a thick dark rim, C-shaped straps bolted over its four corners and bending in under the
    plinth and over the rim, a bolted name plate on the front with a readout and buttons above it and an
    indicator strip on the rim, plates on the sides and back, and indicator lights and a latch on the left."""
    a, c = BASE_A, BASE_C
    p = [prism(octagon(a - 0.02, c - 0.01), [(0.0, 0.97), (0.02, 1.0), (0.1, 1.0)], DARK),
         prism(octagon(a, c), [(0.09, 1.0), (0.42, 1.0), (0.47, 0.98), (0.51, 0.94)], PANEL, 0.012),
         prism(octagon(a - 0.03, c - 0.02), [(0.49, 0.95), (0.51, 1.0), (0.6, 1.0), (BASE_H, 0.96)], DARK)]
    for k in range(4):
        ang = math.pi / 4 + k * math.pi / 2
        d = Vector(turned((0, 0, 1), ang))
        rho = BASE_CORNER + 0.03
        path = [d * (rho - 0.1) + Vector((0, 0.03, 0)), d * rho + Vector((0, 0.03, 0)), d * rho + Vector((0, BASE_H - 0.02, 0)),
                d * (rho - 0.07) + Vector((0, BASE_H + 0.03, 0)), d * 0.5 + Vector((0, BASE_H + 0.03, 0))]
        p.append(bar(path, (0.028, 0.045), DARK, up=turned((1, 0, 0), ang), sides=6, r=0.06))
        for y in (0.2, 0.42):
            p.append(bolt(d * (rho + 0.028) + Vector((0, y, 0)), d, DARK, 0.017))
    # A name plate on the front, plain plates on the right and back.
    p.append(box((0, 0.26, a + 0.008), (0.44, 0.25, 0.03), DARK, bevel=0.008))
    for k in (1, 2):
        p.append(box(turned((0, 0.26, a + 0.008), k * math.pi / 2), (0.36, 0.25, 0.03), DARK, rot=(0, 0, k * math.pi / 2), bevel=0.0))
    for x in (-0.19, 0.19):
        for y in (0.165, 0.355):
            p.append(bolt((x, y, a + 0.023), (0, 0, 1), DARK, 0.011))
    # A readout and buttons on the rolled edge above the plate, an indicator strip and a button on the rim.
    tilt = (math.radians(-25), 0, 0)
    p.append(box((-0.08, 0.465, a - 0.012), (0.15, 0.055, 0.014), DARK, rot=tilt, bevel=0.0))
    p.append(box((-0.08, 0.466, a - 0.005), (0.11, 0.032, 0.006), GLOW, rot=tilt, bevel=0.0))
    p.append(box((0.08, 0.465, a - 0.012), (0.12, 0.055, 0.014), DARK, rot=tilt, bevel=0.0))
    p.append(cyl((0.105, 0.466, a - 0.012), (0.105, 0.474, a - 0.004), 0.018, PANEL, 8))
    for x in (0.05, 0.072):
        p.append(box((x, 0.466, a - 0.004), (0.016, 0.016, 0.006), PANEL, rot=tilt, bevel=0.0))
    p.append(box((0.0, 0.555, a - 0.025), (0.14, 0.032, 0.012), GLOW, bevel=0.0))
    p.append(box((0.11, 0.555, a - 0.025), (0.032, 0.032, 0.012), DARK, bevel=0.0))
    # On the left: a seam between its panels, indicator lights and a latch.
    p.append(box((-a - 0.001, 0.29, 0.0), (0.004, 0.38, 0.006), DARK, bevel=0.0))
    p.append(box((-a - 0.004, 0.28, 0.14), (0.012, 0.028, 0.06), DARK, bevel=0.0))
    p.append(box((-a - 0.008, 0.28, 0.125), (0.01, 0.014, 0.014), GLOW, bevel=0.0))
    p.append(box((-a - 0.008, 0.28, 0.155), (0.01, 0.014, 0.014), TRIM, bevel=0.0))
    p.append(box((-a - 0.01, 0.2, 0.14), (0.02, 0.06, 0.08), DARK, bevel=0.0))
    return placed(p, s)


def o2_generator():
    """Two off-white tank modules (a squared-off round section, edges rolled, a domed top) round a lit
    teal band between dark lips, a bolted name plate and grilles with handles on the front, indicator
    lights on the left, in four thick dark posts bending in to a square frame over the top, on a dark
    plinth with lit panels."""
    sq = rounded(20, 2.5)
    p = [prism(rounded(16, 3.4), [(0.0, 0.44), (0.04, 0.45), (0.05, 0.5), (0.18, 0.5), (0.22, 0.46)], DARK, 0.015)]
    # A turbine ring under the tank, seen between the posts.
    p.append(lathe([(0.37, 0.2), (0.37, 0.25), (0.31, 0.27), (0.2, 0.27), (0.2, 0.2)], PANEL, 24))
    p.append(cyl((0, 0.2, 0), (0, 0.28, 0), 0.19, DARK, 16))
    p.append(prism(sq, [(0.25, 0.35), (0.27, 0.4), (0.31, 0.44), (0.36, 0.455), (0.6, 0.455), (0.64, 0.445), (0.66, 0.425)], PANEL))
    p.append(prism(sq, [(0.64, 0.445), (0.66, 0.465), (0.69, 0.465), (0.7, 0.435)], DARK))
    p.append(prism(sq, [(0.695, 0.45), (0.825, 0.45)], GLOW))
    p.append(prism(sq, [(0.82, 0.435), (0.83, 0.465), (0.86, 0.465), (0.88, 0.445)], DARK))
    p.append(prism(sq, [(0.86, 0.425), (0.88, 0.445), (0.92, 0.455), (1.13, 0.455), (1.2, 0.44), (1.26, 0.405), (1.3, 0.34),
                        (1.325, 0.25), (1.335, 0.15)], PANEL))
    p.append(cyl((0, 1.325, 0), (0, 1.35, 0), 0.12, PANEL, 16))
    # Front: a bolted name plate under a grille with a handle; a framed grille with a handle below the band.
    p.append(box((0.08, 1.0, 0.46), (0.46, 0.27, 0.03), DARK, bevel=0.012))
    for x in (-0.12, 0.28):
        for y in (0.9, 1.1):
            p.append(bolt((x, y, 0.475), (0, 0, 1), DARK, 0.013))
    p.append(box((0.1, 1.2, 0.44), (0.27, 0.09, 0.03), DARK, bevel=0.0))
    p.append(bar([(-0.04, 1.14, 0.445), (-0.04, 1.27, 0.46), (0.24, 1.27, 0.46), (0.24, 1.14, 0.445)], (0.014, 0.019), PANEL,
                 up=(0, 0, 1), r=0.03))
    p.append(box((0.1, 0.46, 0.46), (0.38, 0.35, 0.03), DARK, bevel=0.015))
    p.append(box((0.12, 0.51, 0.475), (0.2, 0.13, 0.01), DARK, bevel=0.0))
    p.append(bar([(0.02, 0.32, 0.475), (0.02, 0.59, 0.485), (0.22, 0.59, 0.485), (0.22, 0.32, 0.475)], (0.014, 0.019), PANEL,
                 up=(0, 0, 1), r=0.03))
    # Left: indicator lights and a latch on the upper module, a lit tag on the lower one, panel seams.
    p.append(box((-0.46, 0.98, 0.2), (0.012, 0.03, 0.07), DARK, bevel=0.0))
    p.append(box((-0.465, 0.98, 0.185), (0.01, 0.016, 0.016), GLOW, bevel=0.0))
    p.append(box((-0.465, 0.98, 0.215), (0.01, 0.016, 0.016), TRIM, bevel=0.0))
    p.append(box((-0.465, 0.9, 0.2), (0.02, 0.07, 0.09), DARK, bevel=0.0))
    p.append(box((-0.46, 0.56, 0.24), (0.012, 0.04, 0.09), GLOW, bevel=0.0))
    for y0, y1 in ((0.36, 0.6), (0.92, 1.13)):
        p.append(box((-0.456, (y0 + y1) / 2, -0.02), (0.006, y1 - y0, 0.006), DARK, bevel=0.0))
        p.append(box((-0.02, (y0 + y1) / 2, 0.456), (0.006, y1 - y0, 0.006), DARK, bevel=0.0))
    p.append(box((-0.456, 0.5, -0.17), (0.006, 0.005, 0.3), DARK, bevel=0.0))
    # Lit panels on the plinth's front and left.
    p.append(box((0.12, 0.12, 0.535), (0.13, 0.045, 0.012), GLOW, bevel=0.0))
    p.append(box((0.28, 0.12, 0.535), (0.09, 0.06, 0.012), DARK, bevel=0.0))
    for i in range(4):
        p.append(box((-0.535, 0.12, -0.08 + i * 0.055), (0.012, 0.028, 0.035), GLOW if i in (0, 3) else DARK, bevel=0.0))
    # The cage: thick posts at the corners from the plinth, bending in to a square frame over the top.
    for k in range(4):
        ang = math.pi / 4 + k * math.pi / 2
        d = Vector(turned((0, 0, 1), ang))
        path = [d * 0.56 + Vector((0, 0.17, 0)), d * 0.56 + Vector((0, 1.24, 0)), d * 0.47 + Vector((0, 1.41, 0)),
                d * 0.43 + Vector((0, 1.41, 0))]
        p.append(bar(path, (0.058, 0.058), DARK, up=turned((1, 0, 0), ang), r=0.1))
        for y in (0.3, 0.95):
            p.append(bolt(d * 0.618 + Vector((0, y, 0)), d, DARK, 0.026))
        p.append(bolt(d * 0.43 + Vector((0, 1.465, 0)), (0, 1, 0), DARK, 0.02))
    p.append(hoop([(u * 0.305, 1.41, v * 0.305) for u, v in rounded(24, 6.0)], (0.058, 0.05), DARK, sides=8, e=3.0))
    join("o2_generator", p)


def heater():
    """The base unit under an octagonal cage of round bars, thick straps up its corners, glowing coils
    standing at its corners round a dark core, and a dark cap, sloped at its edge, with a raised frame round
    an off-white top and a lit ring."""
    p = unit_base(1.0)
    top = 1.48
    girth, chamfer = 0.5, 0.28
    for i in range(7):
        y = BASE_H + 0.05 + i * (top - BASE_H - 0.1) / 6
        p.append(octagon_hoop(y, girth, chamfer, (0.018, 0.018), DARK, sides=6, steps=1))
    corner = (2 * girth - chamfer) / math.sqrt(2)
    for k in range(4):
        for s in (-0.11, 0.11):
            p.append(bar([turned((s, y, girth + 0.02), k * math.pi / 2) for y in (BASE_H, top)], (0.018, 0.018), DARK,
                         up=turned((1, 0, 0), k * math.pi / 2), sides=6, e=2.0, r=0))
        ang = math.pi / 4 + k * math.pi / 2
        d = Vector(turned((0, 0, 1), ang))
        p.append(bar([d * (corner + 0.03) + Vector((0, y, 0)) for y in (BASE_H, top)], (0.03, 0.042), DARK,
                     up=turned((1, 0, 0), ang), r=0))
    # Coils at the corners round a dark core, standing on a dark disc.
    p.append(cyl((0, BASE_H, 0), (0, top, 0), 0.12, DARK, 12))
    p.append(cyl((0, BASE_H, 0), (0, BASE_H + 0.05, 0), 0.46, DARK, 16))
    for k in range(4):
        cx, _y, cz = turned((0, 0, 0.28), math.pi / 4 + k * math.pi / 2)
        p.append(helix(cx, cz, 0.12, BASE_H + 0.09, top - 0.07, 8, 0.026, COIL, start=k))
    # The cap: a dark slab sloping in at its edge, a raised frame round an off-white top, a lit ring.
    p.append(prism(octagon(0.55, 0.31), [(top - 0.02, 0.93), (top, 1.0), (top + 0.04, 1.0), (top + 0.1, 0.86)], DARK, 0.012))
    p.append(prism(octagon(0.36, 0.2), [(top + 0.09, 1.0), (top + 0.105, 1.0)], PANEL))
    p.append(octagon_hoop(top + 0.11, 0.41, 0.23, (0.06, 0.025), DARK, steps=1))
    p.append(hoop([(math.cos(a) * 0.1, top + 0.107, math.sin(a) * 0.1) for a in (i * math.tau / 20 for i in range(20))],
                  (0.016, 0.006), GLOW, sides=4))
    join("heater", p)


def vent():
    """The base unit with a squat octagonal stack of off-white panel sections between dark bands and
    clips, dark rails up its corners bending in to an open frame round the mouth, and four struts bracing
    it to the base's corners."""
    p = unit_base(1.0)
    top = VENT_TOP
    a, c = 0.24, 0.085
    p.append(lathe([(0.45, BASE_H - 0.01), (0.45, BASE_H + 0.04), (0.39, BASE_H + 0.07), (0.31, BASE_H + 0.07)], PANEL, 24))
    p.append(cyl((0, BASE_H, 0), (0, BASE_H + 0.1, 0), 0.32, DARK, 16))
    p.append(prism(octagon(a, c), [(BASE_H + 0.05, 1.0), (top - 0.05, 1.0)], PANEL, 0.012))
    for y in (BASE_H + 0.16, 1.2, 1.58):
        p.append(prism(octagon(a + 0.016, c + 0.005), [(y - 0.022, 1.0), (y + 0.022, 1.0)], DARK))
        for k in range(4):
            p.append(box(turned((0, y + 0.035, a + 0.012), k * math.pi / 2), (0.1, 0.05, 0.024), DARK, rot=(0, 0, k * math.pi / 2),
                         bevel=0.0))
    # The open mouth: a dark frame round the top, dark inside.
    p.append(octagon_hoop(top, a + 0.012, c + 0.012, (0.045, 0.055), DARK, steps=1))
    p.append(prism(octagon(a - 0.01, c - 0.01), [(top - 0.06, 1.0), (top - 0.025, 1.0)], DARK))
    rail = (2 * a - c) / math.sqrt(2) + 0.032
    for k in range(4):
        ang = math.pi / 4 + k * math.pi / 2
        d = Vector(turned((0, 0, 1), ang))
        up = turned((1, 0, 0), ang)
        p.append(bar([d * rail + Vector((0, BASE_H + 0.02, 0)), d * rail + Vector((0, top - 0.08, 0)),
                      d * (rail - 0.045) + Vector((0, top + 0.01, 0))], (0.032, 0.042), DARK, up=up, sides=6, r=0.05))
        # A strut from the base's corner up to the rail at the middle band, on a foot.
        foot = d * 0.56 + Vector((0, BASE_H + 0.04, 0))
        p.append(bar([foot, foot + Vector((0, 0.06, 0)), d * (rail + 0.025) + Vector((0, 1.16, 0)), d * (rail + 0.025) + Vector((0, 1.22, 0))],
                     (0.034, 0.042), DARK, up=up, sides=6))
        p.append(box(tuple(foot), (0.13, 0.06, 0.13), DARK, rot=(0, 0, ang), bevel=0.0))
    join("vent", p)


def leaf(base, heading, rise, length, width, droop):
    """A broad pointed leaf from `base`: out along `heading` (radians about y) and up by `rise`, folded
    along its midrib, its tip drooping by `droop`."""
    bm = bmesh.new()
    d = Vector((math.sin(heading), 0, math.cos(heading)))
    side = Vector((math.cos(heading), 0, -math.sin(heading)))
    base = Vector(base)
    rows = []
    for t, k in ((0.0, 0.0), (0.12, 0.75), (0.38, 1.0), (0.68, 0.72), (1.0, 0.0)):
        w = width * k
        mid = base + d * (length * t) + Vector((0, rise * t - droop * t * t, 0))
        fold = Vector((0, w * 0.3, 0))
        rows.append([bm.verts.new(g(*(mid + side * w + fold))), bm.verts.new(g(*mid)), bm.verts.new(g(*(mid - side * w + fold)))])
    for r0, r1 in zip(rows, rows[1:]):
        bm.faces.new((r0[0], r0[1], r1[1], r1[0]))
        bm.faces.new((r0[1], r0[2], r1[2], r1[1]))
    mesh = bpy.data.meshes.new("Leaf")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Leaf", mesh))
    o.data.materials.append(LEAF)
    return smooth(o, 80)


def plant(y0, height, reach):
    """A bushy leafy plant: stems rising from the soil at `y0` and leaning out, broad leaves along them
    reaching out about `reach` from its middle."""
    parts = []
    for s in range(7):
        heading = s * 2.4 + random.uniform(-0.3, 0.3)
        lean = reach * (0.1 if s == 0 else random.uniform(0.35, 0.6))
        h = height * (1.0 if s == 0 else random.uniform(0.45, 0.85))
        out = Vector((math.sin(heading), 0, math.cos(heading)))
        stem = [Vector((0, y0, 0)) + out * (lean * f ** 1.5) + Vector((0, h * f, 0)) for f in (0.0, 0.5, 1.0)]
        parts.append(smooth(sweep([(p, (0.01, 0.01)) for p in stem], rounded(4, 2.0), LEAF, up=(1, 0, 0)), 80))
        for i, f in enumerate((0.25, 0.45, 0.62, 0.78, 0.9, 1.0)):
            at = Vector((0, y0, 0)) + out * (lean * f ** 1.5) + Vector((0, h * f, 0))
            size = reach * (0.7 + 0.35 * random.random())
            parts.append(leaf(at, heading + (1.2 if i % 2 else -1.2) + random.uniform(-0.6, 0.6), 0.2 * size,
                              0.62 * size, 0.24 * size, 0.32 * size))
    return parts


def fin_cap():
    """A lamp cap on the origin: a dark ring with bolted lugs, an off-white housing rolled in at its top,
    four tall raised blocks over its corners, dark radiator fins in a ring between them, a lit panel
    underneath. Scale and lift it with placed()."""
    a, c = 0.42, 0.23
    p = [prism(octagon(a, c), [(0.0, 0.96), (0.015, 1.0), (0.075, 1.0)], DARK),
         prism(octagon(a - 0.012, c - 0.008), [(0.065, 1.0), (0.15, 1.0), (0.175, 0.93), (0.18, 0.85)], PANEL, 0.015),
         cyl((0, -0.004, 0), (0, 0.004, 0), a * 0.75, GLOW, 16)]
    for k in range(16):
        ang = (k + 0.5) * math.tau / 16
        p.append(box(turned((0, 0.215, a * 0.6), ang), (0.02, 0.11, a * 0.24), DARK, rot=(0, 0, ang), bevel=0.0))
    p.append(cyl((0, 0.15, 0), (0, 0.255, 0), a * 0.5, DARK, 12))
    corner = (2 * a - c) / math.sqrt(2)
    for k in range(4):
        ang = math.pi / 4 + k * math.pi / 2
        p.append(box(turned((0, 0.185, corner * 0.72), ang), (0.15, 0.23, corner * 0.56), PANEL, rot=(0, 0, ang), bevel=0.03))
        p.append(box(turned((0, 0.04, corner - 0.005), ang), (0.12, 0.08, 0.05), DARK, rot=(0, 0, ang), bevel=0.0))
        p.append(bolt(turned((0, 0.04, corner + 0.02), ang), turned((0, 0, 1), ang), DARK, 0.022))
    return p


def tube(name, tall):
    """A smaller base unit holding a glass tube with a plant growing in it under a finned lamp cap, its top
    at `tall` + 0.3 as the game's collision has it."""
    s = 0.9
    base = BASE_H * s
    cap = tall + 0.03
    p = unit_base(s)
    p.append(lathe([(0.41, base - 0.01), (0.41, base + 0.05), (0.33, base + 0.06), (0.33, base + 0.02), (0.0, base + 0.02)], DARK, 20))
    p.append(lathe([(0.345, base + 0.02), (0.345, cap + 0.01)], GLASS, 20, thickness=0.01))
    p += placed(fin_cap(), 0.9, cap)
    p += plant(base + 0.02, (cap - base) * 0.75, 0.29)
    join(name, p)


def algae_generator():
    """A box of off-white panel bands, the lower one bulging, round framed windows on lit algae water with
    coils standing in it, dark straps over its corners, a readout and indicator strip on the front, lights
    on the left, under a finned lamp cap."""
    w, d, c = 0.76, 0.42, 0.14

    def band(levels, mat, grow=0.0):
        return prism(chamfered(w + grow, d + grow, c + grow * 0.4), levels, mat)

    p = [band([(0.0, 0.97), (0.02, 1.0), (0.09, 1.0)], DARK, 0.02),
         band([(0.08, 0.99), (0.14, 1.03), (0.52, 1.03), (0.6, 0.97)], PANEL),
         band([(0.59, 1.0), (0.62, 1.0)], DARK),
         band([(0.6, 1.0), (1.32, 1.0)], TANK, -0.04),
         band([(1.31, 1.0), (1.34, 1.0)], DARK),
         band([(1.33, 0.99), (1.36, 1.0), (1.56, 1.0), (1.6, 0.97)], PANEL),
         band([(1.59, 1.0), (1.63, 1.0), (1.65, 0.97)], DARK, -0.03),
         band([(1.64, 1.0), (1.665, 1.0)], TANK, -0.22)]
    # Window frames on the four faces.
    for k, half, depth in ((0, w - c - 0.02, d), (1, d - c - 0.02, w), (2, w - c - 0.02, d), (3, d - c - 0.02, w)):
        frame = [turned((s * half, y, depth - 0.035), k * math.pi / 2) for s, y in ((-1, 0.65), (-1, 1.28), (1, 1.28), (1, 0.65))]
        p.append(hoop(round_loop(frame, 0.06, 1), (0.032, 0.028), DARK, sides=6, axis=turned((0, 0, 1), k * math.pi / 2)))
    # A readout and an indicator strip on the front, panel seams, lights and a latch on the left.
    front = d * 1.03
    p.append(box((0.0, 0.575, front - 0.006), (0.13, 0.03, 0.012), TANK, bevel=0.0))
    p.append(box((0.1, 0.575, front - 0.006), (0.03, 0.03, 0.012), DARK, bevel=0.0))
    p.append(box((-0.05, 0.48, front + 0.004), (0.13, 0.055, 0.012), DARK, bevel=0.0))
    p.append(box((-0.05, 0.48, front + 0.008), (0.1, 0.032, 0.006), GLOW, bevel=0.0))
    p.append(box((0.09, 0.48, front + 0.004), (0.11, 0.055, 0.012), DARK, bevel=0.0))
    for x in (-0.32, 0.32):
        p.append(box((x, 0.33, front + 0.001), (0.006, 0.4, 0.004), DARK, bevel=0.0))
        p.append(box((x, 1.46, d + 0.001), (0.006, 0.2, 0.004), DARK, bevel=0.0))
    p.append(box((-w * 1.03 - 0.004, 0.3, 0.12), (0.012, 0.028, 0.06), DARK, bevel=0.0))
    p.append(box((-w * 1.03 - 0.008, 0.3, 0.105), (0.01, 0.014, 0.014), GLOW, bevel=0.0))
    p.append(box((-w * 1.03 - 0.008, 0.3, 0.135), (0.01, 0.014, 0.014), TRIM, bevel=0.0))
    # Coils standing in the water.
    for x, z, k in ((-0.36, -0.12, 0), (-0.04, 0.12, 1), (0.36, 0.06, 2)):
        p.append(helix(x, z, 0.125, 0.68, 1.24, 5, 0.03, LEAF, start=k, sides=4))
    # Straps over the corners (which they hide, so the bands' corners are left unbevelled), following the
    # bulge of the lower band, bending in at top and bottom, bolted.
    for sx, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        out = Vector((sx, 0, sz)).normalized()
        corner = Vector((sx * (w - c * 0.5), 0, sz * (d - c * 0.5))) + out * 0.045
        bulge = out * 0.025
        path = [corner - out * 0.07 + Vector((0, 0.03, 0)), corner + bulge + Vector((0, 0.03, 0)), corner + bulge + Vector((0, 0.55, 0)),
                corner + Vector((0, 0.66, 0)), corner + Vector((0, 1.6, 0)), corner - out * 0.09 + Vector((0, 1.65, 0))]
        p.append(bar(path, (0.032, 0.05), DARK, up=(-out.z, 0, out.x), sides=6, r=0.05))
        p.append(bolt(corner + bulge + out * 0.032 + Vector((0, 0.3, 0)), out, DARK, 0.019))
        p.append(bolt(corner + out * 0.032 + Vector((0, 1.0, 0)), out, DARK, 0.019))
    p += placed(fin_cap(), 1.22, 1.65)
    join("algae_generator", p)


def floodlight():
    """The base unit at 0.55 scale, a dark mast with an off-white sleeve and orange band partway up, braced
    by four struts, a dark collar at its top carrying a square lamp head with a cut-cornered hood, cooling
    fins on its back and a lit face looking straight down; bolts on the collar and a cable down the mast.
    The lamp's face sits just under 3.3 m (VoidBuild.FLOODLIGHT_HEIGHT)."""
    s = 0.55
    p = unit_base(s)
    foot, top = BASE_H * s, 3.12
    p.append(cyl((0, foot - 0.02, 0), (0, top, 0), 0.065, DARK, 12))
    p.append(cyl((0, foot + 0.25, 0), (0, foot + 0.95, 0), 0.085, PANEL, 12, bevel=0.01))
    p.append(cyl((0, foot + 0.7, 0), (0, foot + 0.8, 0), 0.09, TRIM, 12))
    for k in range(4):
        d = Vector(turned((0, 0, 1), math.pi / 4 + k * math.pi / 2))
        p.append(bar([d * 0.3 + Vector((0, foot - 0.01, 0)), d * 0.07 + Vector((0, foot + 0.55, 0))], (0.02, 0.02), DARK,
                     up=(0, 1, 0), sides=6, r=0))
    p.append(cyl((0, top - 0.06, 0), (0, top + 0.06, 0), 0.11, DARK, 12, bevel=0.01))
    for k in range(4):
        p.append(bolt(turned((0, top, 0.112), k * math.pi / 2), turned((0, 0, 1), k * math.pi / 2), DARK, 0.012))
    # The head: a hood with cut corners, fins along its top, a lit face set into its underside.
    p.append(prism(chamfered(0.3, 0.3, 0.08), [(top + 0.04, 0.92), (top + 0.08, 1.0), (top + 0.2, 1.0), (top + 0.24, 0.9)], DARK, 0.01))
    for i in range(5):
        x = -0.2 + i * 0.1
        p.append(box((x, top + 0.27, 0.0), (0.02, 0.06, 0.48), DARK, bevel=0.0))
    p.append(prism(chamfered(0.26, 0.26, 0.06), [(top + 0.02, 1.0), (top + 0.045, 1.0)], COIL))
    p.append(prism(chamfered(0.3, 0.3, 0.08), [(top + 0.035, 1.0), (top + 0.05, 1.0)], PANEL))
    # A cable from the head down the mast into the base.
    p.append(bar([(0.09, top - 0.1, 0.0), (0.09, foot + 1.0, 0.0), (0.1, foot + 0.1, 0.05), (0.2, foot - 0.02, 0.12)], (0.014, 0.014),
                 DARK, up=(0, 0, 1), sides=6, r=0.05))
    join("floodlight", p)


def biodome():
    """The biodome: the base unit widened into a ring of soil, three bushy plants under a ribbed glass dome
    with a lit band round its foot and a finned lamp cap on top. Its dome top stands at 2.6."""
    p = unit_base(1.0)
    p.append(lathe([(0.0, BASE_H + 0.02), (0.62, BASE_H + 0.02), (0.62, BASE_H + 0.1), (0.0, BASE_H + 0.1)], DARK, 24))
    dome = [(0.6 * math.cos(t), BASE_H + 0.1 + 1.8 * math.sin(t)) for t in (i / 10 * math.pi / 2 for i in range(11))]
    p.append(lathe(dome, GLASS, 28, thickness=0.01))
    for k in range(6):
        a = k * math.tau / 6
        rib = [((math.cos(a) * r, y, math.sin(a) * r), (0.02, 0.02)) for r, y in dome[::2]]
        p.append(sweep(rib, rounded(6, 2.0), DARK))
    p.append(lathe([(0.6, BASE_H + 0.1), (0.64, BASE_H + 0.12), (0.64, BASE_H + 0.2), (0.6, BASE_H + 0.22)], GLOW, 28))
    p += placed(fin_cap(), 0.7, BASE_H + 1.9)
    for x, z, h in ((0.0, 0.0, 1.3), (0.3, -0.2, 0.9), (-0.28, 0.22, 1.0)):
        for o in plant(BASE_H + 0.1, h, 0.32):
            o.data.transform(Matrix.Translation((x, -z, 0)))
            p.append(o)
    join("biodome", p)


def insect_hive():
    """The insect hive: a tower of hexagonal comb drums on the base unit, each ringed with lit amber cells
    ("Coil"), narrowing upward under a dark cap with a landing ledge. Top at 2.4."""
    p = unit_base(0.9)
    y = BASE_H * 0.9
    for i, r in enumerate((0.5, 0.46, 0.42, 0.36)):
        h = 0.4
        p.append(cyl((0, y, 0), (0, y + h, 0), r, PANEL, 6, bevel=0.02))
        for k in range(6):
            for a in (k * math.tau / 6, k * math.tau / 6 + math.pi / 6):
                for j in (0.3, 0.7):
                    d = r * 0.8
                    p.append(cyl((math.cos(a) * d, y + h * j, math.sin(a) * d), (math.cos(a) * (r + 0.03), y + h * j, math.sin(a) * (r + 0.03)), 0.06, COIL, 6))
        p.append(cyl((0, y + h, 0), (0, y + h + 0.04, 0), r + 0.04, DARK, 6))
        y += h + 0.04
    p.append(cyl((0, y, 0), (0, y + 0.16, 0), 0.4, DARK, 6, top=0.1))
    p.append(box((0, BASE_H * 0.9 + 0.12, 0.55), (0.4, 0.03, 0.18), DARK, bevel=0.0))
    join("insect_hive", p)


def fish_farm():
    """The fish farm: a floating pen, a ring of off-white floats holding a dark net hung in lit water
    ("Tank"), a small pump house on one side with a lit band, and railings. It floats with its deck at 0.3."""
    p = [lathe([(0.95, 0.15), (1.05, 0.2), (1.05, 0.38), (0.95, 0.42), (0.85, 0.38), (0.85, 0.2)], PANEL, 32),
         lathe([(0.0, -0.4), (0.84, -0.4), (0.84, 0.25), (0.0, 0.25)], TANK, 32),
         lathe([(0.83, -0.45), (0.86, -0.45), (0.86, 0.3), (0.83, 0.3)], DARK, 32)]
    for k in range(8):
        a = k * math.tau / 8
        p.append(cyl((math.cos(a) * 1.0, 0.4, math.sin(a) * 1.0), (math.cos(a) * 1.0, 0.85, math.sin(a) * 1.0), 0.025, DARK, 8))
    p.append(lathe([(0.98, 0.82), (1.02, 0.82), (1.02, 0.86), (0.98, 0.86)], TRIM, 32))
    p += [box((0, 0.7, -1.05), (0.6, 0.6, 0.45), PANEL), box((0, 1.03, -1.05), (0.66, 0.06, 0.5), DARK, bevel=0.0),
          box((0, 0.75, -0.82), (0.4, 0.06, 0.02), GLOW, bevel=0.0)]
    join("fish_farm", p)


def animal_feeder():
    """The animal feeder: a long trough of lit fodder on dark legs, beside a tall banded silo with a
    chute down into it and a ladder up its side. Silo top at 2.8."""
    p = [box((0.25, 0.45, 0.25), (1.3, 0.3, 0.55), PANEL), box((0.25, 0.58, 0.25), (1.2, 0.04, 0.45), LEAF, bevel=0.0)]
    for x in (-0.3, 0.8):
        for z in (0.05, 0.45):
            p.append(box((x, 0.15, z), (0.08, 0.3, 0.08), DARK, bevel=0.0))
    p += [cyl((-0.45, 0.0, -0.45), (-0.45, 2.4, -0.45), 0.42, PANEL, 24, bevel=0.02),
          cyl((-0.45, 2.4, -0.45), (-0.45, 2.8, -0.45), 0.44, DARK, 24, top=0.08)]
    for y in (0.6, 1.4, 2.2):
        p.append(cyl((-0.45, y, -0.45), (-0.45, y + 0.08, -0.45), 0.44, TRIM, 24))
    p.append(cyl((-0.15, 1.2, -0.15), (0.2, 0.62, 0.2), 0.08, DARK, 10))
    for i in range(10):
        p.append(box((-0.45, 0.2 + i * 0.22, -0.89), (0.25, 0.025, 0.025), DARK, bevel=0.0))
    join("animal_feeder", p)


def sunshade():
    """The sunshade (Cinder's cooler): a dark mast on the base unit holding a wide square sail of off-white
    panels tilted toward the sun on a trim ring, its underside ribbed dark, with a lit band on the mast.
    Sail top near 3.4."""
    p = unit_base(1.0)
    p.append(cyl((0, BASE_H, 0), (0, 2.5, 0), 0.07, DARK, 10))
    p.append(cyl((0, 1.5, 0), (0, 1.6, 0), 0.09, GLOW, 10))
    p.append(cyl((0, 2.45, 0), (0, 2.6, 0), 0.16, TRIM, 16))
    # The sail, built flat about its centre and then tilted toward the sun as one piece.
    sail = [box((0, 0, 0), (2.2, 0.04, 2.2), PANEL, bevel=0.01)]
    for k in range(-2, 3):
        sail.append(box((k * 0.45, -0.035, 0), (0.04, 0.04, 2.2), DARK, bevel=0.0))
        sail.append(box((0, -0.035, k * 0.45), (2.2, 0.035, 0.035), DARK, bevel=0.0))
    sheet = join("sunshade_sail", sail)
    sheet.rotation_euler = (math.radians(28), 0, 0)
    sheet.location = (0, -0.05, 2.75)
    select_only(sheet)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    p.append(sheet)
    join("sunshade", p)


o2_generator()
heater()
vent()
tube("vegetube", 1.4)
tube("tree_spreader", 2.4)
algae_generator()
floodlight()
biodome()
insect_hive()
fish_farm()
animal_feeder()
sunshade()

if PREVIEW and "--only" in args:
    only = [bpy.data.objects[n] for n in args[args.index("--only") + 1].split(",")]
    for o in bpy.context.scene.objects:
        o.hide_render = o.type == "MESH" and o not in only
    preview(PREVIEW, only, 2.6, camera=(2.5, -9.0, 4.0), target=(0, 0, 1.1), lens=35)
elif PREVIEW:
    names = ["o2_generator", "heater", "vent", "vegetube", "tree_spreader", "algae_generator", "floodlight"]
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 2.0, camera=(2.0, -11.0, 4.5), target=(0, 0, 1.3), lens=35)
export(OUT)
