# Builds the hand drills after their concept renders into godot/art/drills.glb, one mesh per tier named by
# its item id: hand_drill (art_refs/concepts/drill_basic.jpeg: an orange body with charcoal panels and a
# stepped steel bit), cobalt_drill (drill_cobalt.jpeg: the same drill, a little bigger, in blue steel with
# copper piping and a fluted twin bit) and plasma_drill (drill_plasma.jpeg: white and charcoal with a
# glowing teal emitter in a cage of slotted cooling fins).
# All three share one chunky pistol-drill body: a chamfered housing with a lit screen on top and a bolted
# collar in front, a carry handle over the back, a charcoal frame down each side round a big panel and a
# small one with two status lights, a bumper running down into a ridged skid under the front, and a long
# pistol grip on a capped butt with a trigger before it.
# A drill is laid out in the game's frame with its grip at the origin, as the hand holds it: the bit points
# +z, the top +y. Each keeps its own materials; the game shows them as they are.
# Run: blender -b -P tools/blender/drills.py -- [--preview out_dir]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, carved, cyl, export, g, join, lathe, link, material, rounded, select_only, soft, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/drills.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

CHARCOAL = material("Charcoal", (0.05, 0.05, 0.047), 0.6)
GRAPHITE = material("Graphite", (0.13, 0.13, 0.13), 0.5)
TEAL = material("Teal", (0.02, 0.5, 0.38), 0.3, emit=(0.015, 0.16, 0.12))
GLOW = material("Glow", (0.1, 0.9, 0.75), 0.3, emit=(0.06, 0.55, 0.45))
# Per drill: the body's colour, and the parts that differ from it (None: the body's).
PALETTES = {
    "hand_drill": {"body": material("Orange", (0.66, 0.13, 0.012), 0.55), "grip": CHARCOAL, "handle": None, "skid": CHARCOAL,
                   "panel": CHARCOAL, "small_panel": CHARCOAL, "collar": None, "trim": None,
                   "bit": material("Steel", (0.25, 0.25, 0.25), 0.4, 0.85)},
    "cobalt_drill": {"body": material("Cobalt", (0.06, 0.11, 0.24), 0.45, 0.35), "grip": None, "handle": None, "skid": None,
                     "panel": None, "small_panel": None, "collar": None, "trim": material("Copper", (0.4, 0.1, 0.02), 0.45, 0.4),
                     "bit": material("BlueSteel", (0.12, 0.2, 0.4), 0.4, 0.7)},
    "plasma_drill": {"body": material("White", (0.66, 0.66, 0.62), 0.5), "grip": CHARCOAL, "handle": GRAPHITE, "skid": None,
                     "panel": None, "small_panel": CHARCOAL, "collar": GRAPHITE, "trim": material("Amber", (0.6, 0.18, 0.03), 0.5),
                     "crystal": material("Crystal", (0.005, 0.2, 0.17), 0.25, emit=(0.004, 0.07, 0.06))},
    # Verdance's titanium: the cobalt drill's twin bit on a pale titanium body, dark panels, resin-amber trim.
    "titanium_drill": {"body": material("Titanium", (0.42, 0.44, 0.46), 0.35, 0.7), "grip": CHARCOAL, "handle": GRAPHITE, "skid": CHARCOAL,
                       "panel": GRAPHITE, "small_panel": CHARCOAL, "collar": GRAPHITE, "trim": material("Resin", (0.7, 0.35, 0.04), 0.3),
                       "bit": material("DarkSteel", (0.08, 0.08, 0.09), 0.35, 0.9)},
    # The belt's iridium: a gunmetal body, glowing blue trim, the twin bit in black steel.
    "iridium_drill": {"body": material("Iridium", (0.12, 0.13, 0.16), 0.3, 0.85), "grip": CHARCOAL, "handle": GRAPHITE, "skid": CHARCOAL,
                      "panel": GRAPHITE, "small_panel": CHARCOAL, "collar": GRAPHITE, "trim": material("Ion", (0.05, 0.3, 0.9), 0.3, emit=(0.02, 0.15, 0.6)),
                      "bit": material("BlackSteel", (0.05, 0.05, 0.06), 0.3, 0.9)},
    # The late chain's composite (v11 J10): a carbon-weave body, titanium panels, a violet plasma trim.
    "composite_drill": {"body": material("Carbon", (0.025, 0.025, 0.028), 0.25, 0.2), "grip": CHARCOAL, "handle": GRAPHITE, "skid": CHARCOAL,
                        "panel": material("TitaniumPanel", (0.42, 0.44, 0.46), 0.35, 0.7), "small_panel": GRAPHITE, "collar": GRAPHITE,
                        "trim": material("Plasma", (0.5, 0.15, 0.9), 0.3, emit=(0.3, 0.08, 0.6)),
                        "bit": material("AlloySteel", (0.3, 0.31, 0.33), 0.3, 0.9)},
}
# How big each drill is held, against the size it is modelled at (the cobalt drill is the bigger one).
SIZES = {"hand_drill": 0.82, "cobalt_drill": 0.92, "plasma_drill": 0.85, "titanium_drill": 0.97, "iridium_drill": 1.0, "composite_drill": 1.02}

# The body's stations from its back to its front: (z, bottom, top, half width, top chamfer, bottom chamfer).
# A case under the handle at the back; forward of the trigger the bottom drops into the motor housing,
# whose top edges are cut back in broad chamfers.
BODY = [(0.0, 0.05, 0.15, 0.054, 0.012, 0.012), (0.014, 0.046, 0.155, 0.058, 0.012, 0.012), (0.046, 0.042, 0.155, 0.058, 0.012, 0.012),
        (0.086, 0.012, 0.155, 0.058, 0.012, 0.012), (0.15, 0.004, 0.155, 0.058, 0.014, 0.012), (0.19, 0.0, 0.158, 0.06, 0.032, 0.014),
        (0.322, -0.008, 0.16, 0.062, 0.034, 0.02), (0.343, 0.0, 0.152, 0.057, 0.03, 0.02)]
# The motor's axis: the collar, the bit and the emitter turn about it from the housing's front.
AXIS_Y = 0.076
FRONT_Z = 0.343
# The grip's top, where it meets the body, and its rake back from upright; the butt it ends in.
GRIP_TOP = Vector((0.0, 0.05, 0.052))
RAKE = Vector((0, -math.cos(0.06), -math.sin(0.06)))
BUTT = GRIP_TOP + RAKE * 0.205
# Where the hand closes on the grip, in the body's frame: the drill is moved so this is the origin.
GRIP = GRIP_TOP + RAKE * 0.055


def half_width(z):
    """The body's half width at `z`."""
    for (z0, *_a, w0, _c0, _d0), (z1, *_b, w1, _c1, _d1) in zip(BODY, BODY[1:]):
        if z0 <= z <= z1:
            return w0 + (w1 - w0) * (z - z0) / (z1 - z0)
    raise ValueError("z %.3f is off the body" % z)


def to_object(bm, mat):
    mesh = bpy.data.meshes.new("Part")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Part", mesh))
    o.data.materials.append(mat)
    return o


def loft(stations, mat):
    """The body: a ring per station (a box chamfered along its top and bottom edges), joined by quads and
    closed at each end."""
    bm = bmesh.new()
    rings = []
    for z, yb, yt, w, ct, cb in stations:
        ring = [(w, yb + cb), (w, yt - ct), (w - ct, yt), (ct - w, yt), (-w, yt - ct), (-w, yb + cb), (cb - w, yb), (w - cb, yb)]
        rings.append([bm.verts.new(g(x, y, z)) for x, y in ring])
    n = len(rings[0])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    for r in (rings[0], rings[-1]):
        bm.faces.new(r)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return carved(to_object(bm, mat), 0.004)


def plate(outline, axis, a, b, mat, bevel=0.0015):
    """A flat plate: `outline` [(p, q)] pushed along the game's `axis` from `a` to `b`, where (p, q) are
    (z, y) across x, (x, z) across y and (x, y) across z."""
    def at(p, q, s):
        return {"x": (s, q, p), "y": (p, s, q), "z": (p, q, s)}[axis]
    bm = bmesh.new()
    lo = [bm.verts.new(g(*at(p, q, a))) for p, q in outline]
    hi = [bm.verts.new(g(*at(p, q, b))) for p, q in outline]
    bm.faces.new(lo)
    bm.faces.new(hi[::-1])
    n = len(outline)
    for i in range(n):
        bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = to_object(bm, mat)
    return chamfered(o, bevel) if bevel else o


def chamfered(o, width):
    """Hard edges cut back in one flat bevel: cheaper than carved()'s rounded ones, for small parts."""
    select_only(o)
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = width
    bv.segments = 1
    bv.limit_method = "ANGLE"
    bv.angle_limit = math.radians(30)
    bpy.ops.object.modifier_apply(modifier="Bevel")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    return o


def rounded_loop(points, r):
    """A closed outline through `points` with every corner rounded off over about `r`."""
    pts = [Vector(p) for p in points]
    out = []
    for i, b in enumerate(pts):
        a, c = pts[i - 1], pts[(i + 1) % len(pts)]
        k = min(r, (b - a).length / 2, (c - b).length / 2)
        p0, p1 = b + (a - b).normalized() * k, b + (c - b).normalized() * k
        out += [tuple((1 - t) ** 2 * p0 + 2 * (1 - t) * t * b + t * t * p1) for t in (0.0, 0.5, 1.0)]
    return out


def rrect(cp, cq, w, h, r):
    """A rounded rectangle's outline about (cp, cq), `w` by `h`, its corners of radius `r`."""
    return rounded_loop([(cp + w / 2, cq + h / 2), (cp - w / 2, cq + h / 2), (cp - w / 2, cq - h / 2), (cp + w / 2, cq - h / 2)], r)


def bend(points, r, n=3):
    """A path through `points` with each inner corner rounded off over about `r`, in `n` steps."""
    pts = [Vector(p) for p in points]
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        k = min(r, (b - a).length / 2, (c - b).length / 2)
        p0, p1 = b + (a - b).normalized() * k, b + (c - b).normalized() * k
        out += [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * b + t * t * p1 for t in (i / n for i in range(n + 1))]
    return out + [pts[-1]]


def strip(points, w, t, mat, up, r=0.01):
    """A band `w` wide along `points`, `t` thick toward `up`, its corners rounded over `r`."""
    o = sweep([(p, (w / 2, t / 2)) for p in bend(points, r)], rounded(8, 6), mat, up=up)
    select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    return o


def on_side(side, zy, lift=0.0):
    """Points (z, y) on a side of the body, `lift` out from it."""
    return [(side * (half_width(z) + lift), y, z) for z, y in zy]


def body(p):
    """The shared body, in its own frame (z from its back, y from the housing's floor)."""
    dark = CHARCOAL
    parts = [loft(BODY, p["body"])]
    # The carry handle: two posts and a thick bar over the back.
    parts.append(carved(sweep([(q, (0.015, 0.017)) for q in bend([(0, 0.14, 0.033), (0, 0.198, 0.033), (0, 0.198, 0.171), (0, 0.14, 0.171)], 0.028, 4)],
                              rounded(8, 3.5), p["handle"] or p["body"], up=(1, 0, 0)), 0.004))
    # The screen on top, in a dark bezel.
    parts.append(plate(rrect(0, 0.272, 0.05, 0.058, 0.008), "y", 0.152, 0.17, dark, 0.002))
    parts.append(plate(rrect(0, 0.272, 0.036, 0.043, 0.005), "y", 0.168, 0.172, TEAL, 0.0))
    for side in (-1, 1):
        # The side frame: a raised rail along the top, and a band down the back and along the bottom that
        # steps down past the trigger and runs on as a bumper to the skid.
        parts.append(strip(on_side(side, [(0.19, 0.142), (0.012, 0.142)], 0.002), 0.02, 0.014, dark, up=(side, 0, 0)))
        parts.append(strip(on_side(side, [(0.009, 0.142), (0.009, 0.06), (0.13, 0.06), (0.17, 0.03), (0.27, 0.018), (0.324, 0.006), (0.343, -0.012)]),
                           0.014, 0.01, dark, up=(side, 0, 0), r=0.016))
        # In the frame, a big panel cut back at its upper front and stepped along the bumper, and a small one
        # with two status lights.
        big = rounded_loop([(0.262, 0.1), (0.244, 0.116), (0.106, 0.116), (0.106, 0.075), (0.15, 0.075), (0.186, 0.045), (0.262, 0.045)], 0.005)
        x = side * 0.0595
        parts.append(plate(big, "x", x - side * 0.004, x + side * 0.0035, p["panel"] or p["body"]))
        parts.append(plate(rrect(0.062, 0.103, 0.062, 0.053, 0.007), "x", x - side * 0.004, x + side * 0.0035, p["small_panel"] or p["body"]))
        for y in (0.12, 0.088):
            parts.append(plate(rrect(0.041, y, 0.012, 0.005, 0.0024), "x", x, x + side * 0.0048, TEAL, 0.0))
        parts.append(plate(rrect(0.267, 0.102, 0.017, 0.009, 0.004), "x", side * 0.058, side * 0.0645, TEAL, 0.0))
        # A light on the housing's top chamfer, near its front.
        parts.append(box((side * 0.0455, 0.1435, 0.315), (0.014, 0.005, 0.008), TEAL, rot=(0, side * math.pi / 4, 0), bevel=0.0015))
        # A button over the trigger.
        parts.append(plate(rrect(0.125, 0.037, 0.026, 0.011, 0.0055), "x", side * 0.056, side * 0.0635, dark))
        # The motor housing's seams, piped on the bigger drills.
        seam = p["trim"] or dark
        parts.append(strip(on_side(side, [(0.276, 0.1), (0.276, 0.054), (0.343, 0.054)], 0.0007), 0.0025, 0.002, seam, up=(side, 0, 0), r=0.004))
        if p["trim"]:
            # Piping round the panels.
            loop = [(0.271, 0.106), (0.251, 0.126), (0.025, 0.127), (0.021, 0.068), (0.136, 0.068), (0.176, 0.037), (0.271, 0.037), (0.271, 0.106)]
            parts.append(strip(on_side(side, loop, 0.0005), 0.003, 0.003, p["trim"], up=(side, 0, 0), r=0.008))
    # The skid under the motor housing, ridged slantwise down its sides.
    parts.append(plate(rrect(0.29, -0.018, 0.12, 0.046, 0.012), "x", -0.053, 0.053, p["skid"] or p["body"], 0.004))
    for i in range(4):
        z = 0.25 + i * 0.022
        for side in (-1, 1):
            parts.append(plate([(z, -0.036), (z + 0.009, -0.036), (z + 0.019, -0.004), (z + 0.01, -0.004)], "x", side * 0.051, side * 0.0565, dark, 0.001))
    # The grip on a capped butt, and the trigger before it in a guard grown from the body.
    path = [(GRIP_TOP + RAKE * d, (w, dep)) for d, w, dep in ((0.0, 0.024, 0.042), (0.06, 0.025, 0.044), (0.14, 0.026, 0.049), (0.172, 0.026, 0.051))]
    parts.append(soft(sweep(path, rounded(12, 2.6), p["grip"] or p["body"], up=(0, 0, 1)), 1))
    cap = [(GRIP_TOP + RAKE * d, (w, dep)) for d, w, dep in ((0.165, 0.029, 0.054), (0.205, 0.03, 0.057))]
    parts.append(carved(sweep(cap, rounded(12, 3), p["body"], up=(0, 0, 1)), 0.005))
    parts.append(plate(rrect(BUTT.z - 0.022, BUTT.y - 0.002, 0.036, 0.012, 0.004), "x", -0.014, 0.014, dark, 0.001))
    parts.append(plate(rounded_loop([(0.08, 0.035), (0.08, -0.015), (0.094, -0.042), (0.118, -0.042), (0.128, -0.005), (0.14, 0.035)], 0.008),
                       "x", -0.031, 0.031, p["body"], 0.005))
    parts.append(carved(sweep([(q, (0.01, 0.011)) for q in bend([(0, 0.008, 0.126), (0, -0.012, 0.142), (0, -0.04, 0.136)], 0.02, 4)],
                              rounded(8, 3), dark, up=(1, 0, 0)), 0.003))
    return parts


def axis_parts(objs, z0):
    """Parts built up the game's y from the origin, turned onto the motor's axis from `z0` forward."""
    for o in objs:
        o.rotation_euler = (math.radians(90), 0, 0)
        o.location = g(0, AXIS_Y, z0)
        select_only(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return objs


def collar(p, bolts):
    """The flange the bit turns in, bolted round its face (the bolts ringed in piping on the bigger drills)."""
    m = p["collar"] or p["body"]
    parts = [cyl((0, AXIS_Y, FRONT_Z - 0.01), (0, AXIS_Y, FRONT_Z + 0.017), 0.077, m, 32, bevel=0.004),
             cyl((0, AXIS_Y, FRONT_Z + 0.015), (0, AXIS_Y, FRONT_Z + 0.022), 0.064, m, 32, bevel=0.002)]
    for i in range(bolts):
        a = math.tau * (i + 0.5) / bolts
        at = Vector((math.cos(a) * 0.0705, AXIS_Y + math.sin(a) * 0.0705, FRONT_Z + 0.016))
        parts.append(cyl(at, at + Vector((0, 0, 0.005)), 0.0052, CHARCOAL, 6))
        if p["trim"]:
            parts.append(cyl(at - Vector((0, 0, 0.001)), at + Vector((0, 0, 0.0025)), 0.0074, p["trim"], 10))
    return parts


def basic_front(p):
    """The hand drill's bit: five steel discs, each a little narrower, stepping out to a faceted point."""
    rings, ring_len, r0 = 5, 0.0155, 0.056
    profile = [(0.0, 0.0), (r0 * 0.8, 0.0)]
    for i in range(rings):
        r = r0 * (1 - 0.32 * i / rings)
        y = i * ring_len
        profile += [(r * 0.84, y + 0.001), (r, y + ring_len * 0.3), (r, y + ring_len * 0.6), (r * 0.8, y + ring_len * 0.97)]
    profile += [(r0 * 0.45, rings * ring_len), (0.0, rings * ring_len)]
    bit = lathe(profile, p["bit"], steps=24)
    tip = cyl((0, rings * ring_len - 0.002, 0), (0, rings * ring_len + 0.028, 0), 0.026, p["bit"], 6, top=0.0)
    return collar(p, 8) + axis_parts([bit, tip], FRONT_Z + 0.02)


def auger(r0, r1, length, pitch, mat):
    """A fluted auger up the game's y from the origin: a cone from radius `r0` to `r1` over `length` with a
    deep thread winding round it `pitch` apart, closed flat at the base and blunted to a point."""
    turns, rows = 24, 40
    bm = bmesh.new()
    grid = []
    for j in range(rows + 1):
        t = j / rows
        y = t * length
        row = []
        for i in range(turns):
            a = math.tau * i / turns
            phase = (y / pitch + a / math.tau) % 1.0
            # Lands full out over most of the turn, dipping into a groove; the end rounds off.
            ridge = 1.0 - 0.42 * max(0.0, 1.0 - abs(phase - 0.5) / 0.36) ** 1.2
            r = (r0 + (r1 - r0) * t) * ridge * min(1.0, (1.0 - t) / 0.15 + 0.45)
            row.append(bm.verts.new(g(math.cos(a) * r, y, math.sin(a) * r)))
        grid.append(row)
    for lo, hi in zip(grid, grid[1:]):
        for i in range(turns):
            bm.faces.new((lo[i], lo[(i + 1) % turns], hi[(i + 1) % turns], hi[i]))
    bm.faces.new(grid[0])
    tip = bm.verts.new(g(0, length + r1 * 0.35, 0))
    for i in range(turns):
        bm.faces.new((grid[-1][i], grid[-1][(i + 1) % turns], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = to_object(bm, mat)
    select_only(o)
    bpy.ops.object.shade_smooth()
    return o


def cobalt_front(p):
    """The cobalt drill's twin bit: a fat fluted auger cut in two along its length, the halves apart."""
    full = auger(0.058, 0.03, 0.1, 0.021, p["bit"])
    halves = []
    for sign in (1, -1):
        bm = bmesh.new()
        bm.from_mesh(full.data)
        # Cut along the axis; turned onto the motor's axis, the halves lie one over the other.
        cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, sign, 0),
                                     clear_inner=True)
        bmesh.ops.edgeloop_fill(bm, edges=[e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
        for v in bm.verts:
            v.co.y += sign * 0.011
        halves.append(to_object(bm, p["bit"]))
    bpy.data.objects.remove(full)
    return collar(p, 8) + axis_parts(halves, FRONT_Z + 0.02)


def hexagon(cx, cy, r):
    return [(cx + r * math.cos(math.tau * i / 6), cy + r * math.sin(math.tau * i / 6)) for i in range(6)]


def plasma_front(p):
    """The plasma drill's emitter: a honeycomb of teal crystals lit from within, caged in six white cooling
    fins curling in over it from a dark collar, each fin slotted; and a light on the butt."""
    parts = collar(p, 0)
    z0 = FRONT_Z + 0.018
    for i in range(7):
        a = math.tau * i / 6
        c = Vector((0.0, AXIS_Y, 0.0)) + (Vector((math.cos(a), math.sin(a), 0)) * 0.04 if i < 6 else Vector())
        reach = 0.084 if i == 6 else 0.078
        parts.append(cyl((c.x, c.y, z0), (c.x, c.y, z0 + reach), 0.0205, p["crystal"], 6, bevel=0.003))
        parts.append(plate(hexagon(c.x, c.y, 0.0135), "z", z0 + reach - 0.001, z0 + reach + 0.0012, GLOW, 0.0))
    for k in range(6):
        a = math.radians(30 + 60 * k)
        radial, across = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        path = [(0.064, -0.004), (0.074, 0.014), (0.074, 0.052), (0.066, 0.072), (0.06, 0.076)]
        pts = [Vector((0, AXIS_Y, z0)) + radial * r + Vector((0, 0, dz)) for r, dz in path]
        parts.append(chamfered(sweep([(q, (0.008, 0.022)) for q in bend(pts, 0.016, 3)], rounded(8, 6), p["body"], up=tuple(across)), 0.003))
        # A slot through its outer face, and its inner edge piped.
        slot = Vector((0, AXIS_Y, z0 + 0.033)) + radial * 0.0795
        parts.append(box(tuple(slot), (0.016, 0.008, 0.03), CHARCOAL, rot=(0, -(a - math.pi / 2), 0), bevel=0.003))
        parts.append(strip([tuple(q - radial * 0.008) for q in pts[1:4]], 0.03, 0.002, p["trim"], up=tuple(radial), r=0.016))
    parts.append(plate(rrect(BUTT.z - 0.026, BUTT.y + 0.018, 0.016, 0.006, 0.0025), "x", -0.03, 0.03, TEAL, 0.0))
    return parts


def build(name, front):
    p = PALETTES[name]
    o = join(name, body(p) + front(p))
    # The hand closes on the grip: that point is the origin.
    for v in o.data.vertices:
        v.co = (v.co - Vector(g(*GRIP))) * SIZES[name]
    return o


# The concepts' camera, fitted to their silhouettes: round from the drill's left side toward its front and
# up (degrees), its distance (m) from TARGET (a point in the body's frame), and its lens (mm).
CAMERA = (30.9, 16.0, 1.186, 85.0)
TARGET = Vector((0.0654, 0.0593, 0.279))


def studio(out_dir, drills):
    """Each drill alone from the concepts' camera, in a light-grey studio under one sun."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x = scene.render.resolution_y = 1024
    world = bpy.data.worlds.new("Studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.58, 0.58, 0.58, 1)
    scene.world = world
    # Rendered over nothing, so it can be laid on the concept's own grey.
    scene.render.film_transparent = True
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.0
    sun.data.angle = math.radians(20)
    sun.rotation_euler = Vector(g(0.35, 0.8, 0.5)).to_track_quat("Z", "Y").to_euler()
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.data.lens = CAMERA[3]
    scene.camera = cam
    az, el = math.radians(CAMERA[0]), math.radians(CAMERA[1])
    for o in drills:
        for q in drills:
            q.hide_render = q != o
        # Each fills the frame as on its concept, whatever its size.
        target = Vector(g(*(TARGET - GRIP))) * SIZES[o.name]
        cam.location = target + Vector(g(math.cos(el) * math.cos(az), math.sin(el), math.cos(el) * math.sin(az))) * CAMERA[2] * SIZES[o.name]
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = "%s/%s.png" % (out_dir, o.name)
        bpy.ops.render.render(write_still=True)


drills = [build("hand_drill", basic_front), build("cobalt_drill", cobalt_front), build("plasma_drill", plasma_front),
          build("titanium_drill", cobalt_front), build("iridium_drill", cobalt_front),
          build("composite_drill", cobalt_front)]
for d in drills:
    print(d.name, sum(len(f.vertices) - 2 for f in d.data.polygons), "triangles")
if PREVIEW:
    studio(PREVIEW, drills)
export(OUT)
