# Builds the crafting stations after their concept renders (art_refs/concepts/fabricator.jpeg, smelter.jpeg)
# into godot/art/stations.glb: the fabricator (a workbench of two pedestals framed in padded off-white
# bumpers piped in orange, drawers in their fronts and a braced panel at the end, under a dark top with
# lit strips and a notch at the front where an angled screen console hangs, a jointed robot arm with a
# two-fingered gripper and a toolbox on top) and the smelter (a riveted barrel vault on a chamfered
# plinth, banded in orange, its arched mouth glowing in a thick frame over a hearth sill, a screen on its
# side, a tall banded stack at its back right corner and an ore hopper with a grate on its left shoulder).
# Parts are in the station's own frame (y up, z toward the player's side, metres) and painted in game by
# material slot: "Metal", "Dark", "Screen", "Hot", "Accent", "Copper".
# Run: blender -b -P tools/blender/stations.py -- [--preview out.png]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
from kit import box, cyl, export, g, join, lathe, link, material, preview, rounded, select_only, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/stations.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)


METAL = material("Metal", (0.74, 0.69, 0.6), 0.5, 0.05)
DARK = material("Dark", (0.15, 0.15, 0.16), 0.55, 0.3)
# Lit parts: a dark body under a saturated glow, so they keep their colour instead of washing out.
SCREEN = material("Screen", (0.02, 0.3, 0.22), 0.2, emit=(0.0, 1.0, 0.7))
HOT = material("Hot", (0.6, 0.15, 0.0), 0.5, emit=(1.0, 0.3, 0.0))
ACCENT = material("Accent", (0.68, 0.16, 0.02), 0.5, 0.1)
COPPER = material("Copper", (0.68, 0.16, 0.02), 0.45, 0.3)
for m, strength in ((SCREEN, 1.3), (HOT, 2.5)):
    m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = strength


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


def pad(center, size, mat, r=0.03):
    """A padded block: a box with every edge rounded off `r`."""
    return bevelled(box(center, size, mat, bevel=0.0), r)


def bend(path, r, steps=2):
    """`path` with each inner corner rounded off by a curve of about radius `r`."""
    pts = [Vector(p) for p in path]
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        k = min(r, (b - a).length / 2, (c - b).length / 2)
        p0, p1 = b - (b - a).normalized() * k, b + (c - b).normalized() * k
        out += [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * b + t * t * p1 for t in (j / steps for j in range(steps + 1))]
    return out + [pts[-1]]


def bar(path, size, mat, up, sides=8, e=2.4, r=0.03):
    """A bar of rounded section `size` (across its bends, along `up`) along game-frame `path`, its corners
    bent round; `up` is square to the plane the path bends in."""
    return smooth(sweep([(p, size) for p in bend(path, r)], rounded(sides, e), mat, up=up), 50)


def round_loop(points, r, steps=2):
    """The closed loop through `points` with each corner rounded off by a curve of about radius `r`."""
    pts = [Vector(p) for p in points]
    out = []
    for i, cur in enumerate(pts):
        prev, nxt = pts[i - 1], pts[(i + 1) % len(pts)]
        p0, p1 = cur + (prev - cur).normalized() * r, cur + (nxt - cur).normalized() * r
        out += [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * cur + t * t * p1 for t in (j / steps for j in range(steps + 1))]
    return out


def hoop(points, size, mat, axis, sides=6, e=2.0):
    """A closed bar of section `size` (in its plane, along `axis`) through game-frame `points`, a loop
    lying square to `axis`."""
    at = [Vector(p) for p in points]
    axis = Vector(axis).normalized()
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


def piping(points, mat, normal, r=0.04):
    """Round orange piping round the closed outline `points`, lying square to `normal`."""
    return hoop(round_loop(points, r), (0.012, 0.012), mat, normal)


def bolt(at, normal, mat, r=0.012):
    """A bolt head on a surface at `at` facing `normal`."""
    at, n = Vector(at), Vector(normal).normalized()
    return smooth(cyl(tuple(at - n * 0.003), tuple(at + n * 0.008), r, mat, 6), 70)


def moved(parts, offset):
    """`parts` moved by game-frame `offset`."""
    for o in parts:
        o.data.transform(Matrix.Translation(g(*offset)))
    return parts


def pedestal(x0, x1, top, outer):
    """A pedestal from `x0` to `x1`, full depth, up to `top`, its outer end at `outer` (x0 or x1): a dark
    core framed by padded off-white bumpers (posts in three blocks at its outer corners, rails along its
    top and bottom edges), orange piping round each dark face inside the frame, two drawers with handles
    in its front, and a braced panel in its outer end."""
    zf, t, rail = 0.45, 0.17, 0.12
    s = 1 if outer == x1 else -1
    inner = x0 if outer == x1 else x1
    post = outer - s * t / 2
    p = [box(((x0 + x1) / 2, top / 2, 0), (x1 - x0 - 0.04, top - 0.02, 2 * zf - 0.06), DARK, bevel=0.0)]
    for z in (-zf + t / 2, zf - t / 2):
        for y0, y1 in ((0.0, 0.27), (0.28, 0.54), (0.55, top)):
            p.append(pad((post, (y0 + y1) / 2, z), (t, y1 - y0 - 0.01, t), METAL, 0.05))
    # Rails along the front and back from the posts to the inner end, and across the outer end, their
    # tops flush with the posts'.
    run = (inner + post - s * t / 2) / 2, abs(inner - post) - t / 2 - 0.005
    for y0, y1 in ((0.0, rail), (top - rail, top)):
        for z in (-zf + 0.045, zf - 0.045):
            p.append(pad((run[0], (y0 + y1) / 2, z), (run[1], y1 - y0, 0.09), METAL, 0.04))
        p.append(pad((outer - s * 0.045, (y0 + y1) / 2, 0), (0.09, y1 - y0, 2 * zf - 2 * t - 0.01), METAL, 0.04))
    # Orange piping round the dark faces, just inside the frame.
    xa, xb = sorted((post - s * (t / 2 + 0.012), inner + s * 0.025))
    ya, yb = rail + 0.012, top - rail - 0.012
    p.append(piping([(xa, ya, zf - 0.02), (xa, yb, zf - 0.02), (xb, yb, zf - 0.02), (xb, ya, zf - 0.02)], COPPER, (0, 0, 1)))
    za, zb = -zf + t + 0.012, zf - t - 0.012
    p.append(piping([(outer - s * 0.02, ya, za), (outer - s * 0.02, yb, za), (outer - s * 0.02, yb, zb), (outer - s * 0.02, ya, zb)],
                    COPPER, (1, 0, 0)))
    # Two drawers in the front, a handle on each.
    cx, w = (xa + xb) / 2, xb - xa - 0.04
    for y in (0.26, 0.49):
        p.append(pad((cx, y, zf - 0.035), (w, 0.21, 0.07), METAL, 0.03))
        p.append(bar([(cx - 0.11, y + 0.01, zf), (cx - 0.1, y - 0.02, zf + 0.04), (cx + 0.1, y - 0.02, zf + 0.04),
                      (cx + 0.11, y + 0.01, zf)], (0.016, 0.016), DARK, up=(0, 0.8, 0.6), r=0.02))
    # A braced panel in the outer end, inside the bumpers: a frame and an X of dark ribs, bolted.
    xe = outer - s * 0.03
    for (za_, ya_), (zb_, yb_) in (((-0.2, 0.19), (0.2, 0.58)), ((-0.2, 0.58), (0.2, 0.19))):
        p.append(bar([(xe, ya_, za_), (xe, yb_, zb_)], (0.025, 0.035), DARK, up=(1, 0, 0), sides=4, e=2.0, r=0))
    p.append(hoop(round_loop([(xe, 0.16, -0.25), (xe, 0.61, -0.25), (xe, 0.61, 0.25), (xe, 0.16, 0.25)], 0.03), (0.025, 0.025),
                  DARK, (1, 0, 0), sides=4))
    for y in (0.19, 0.58):
        for z in (-0.23, 0.23):
            p.append(bolt((xe + s * 0.025, y, z), (s, 0, 0), METAL))
    return p


def arm_joint(at, axis, r, length):
    """A joint of the arm: an off-white drum along `axis` with dark caps and orange rings at its ends."""
    a, d = Vector(at), Vector(axis).normalized() * length / 2
    p = [smooth(cyl(tuple(a - d), tuple(a + d), r, METAL, 16, bevel=0.012), 40)]
    for s in (-1, 1):
        p.append(smooth(cyl(tuple(a + d * s), tuple(a + d * s * 1.25), r * 0.62, DARK, 16, bevel=0.008), 40))
        p.append(cyl(tuple(a + d * s * 0.9), tuple(a + d * s * 1.04), r * 1.04, ACCENT, 16))
    return p


def arm_link(a, b, r):
    """A link of the arm: a rounded off-white limb from `a` to `b` with a dark band and orange rings near
    its ends."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    p = [bevelled(cyl(tuple(a), tuple(b), r, METAL, 16), 0.02),
         cyl(tuple(a + d * 0.06), tuple(a + d * 0.12), r * 1.04, DARK, 16)]
    for t in (0.13, 0.85):
        at = a + (b - a) * t
        p.append(cyl(tuple(at - d * 0.008), tuple(at + d * 0.008), r * 1.06, ACCENT, 16))
    return p


def fabricator():
    top = 0.82
    p = pedestal(-0.9, -0.3, top, -0.9) + pedestal(0.38, 0.9, top, 0.9)
    # The knee space between the pedestals: a dark back wall and an apron under the top.
    p.append(box((0.04, 0.44, -0.4), (0.72, 0.6, 0.1), DARK, bevel=0.0))
    p.append(box((0.04, 0.67, -0.05), (0.72, 0.12, 0.62), DARK, bevel=0.0))
    # The top: dark, notched back at the front between the pedestals, a raised panel, lit strips and
    # dashes, bolts at its corners, orange piping round its edge.
    for x0, x1, z0, z1 in ((-0.86, -0.28, -0.4, 0.4), (0.38, 0.86, -0.4, 0.4), (-0.3, 0.4, -0.4, 0.2)):
        p.append(box(((x0 + x1) / 2, top - 0.045, (z0 + z1) / 2), (x1 - x0, 0.09, z1 - z0), DARK, bevel=0.012))
    outline = [(-0.8, -0.34), (-0.8, 0.34), (-0.3, 0.34), (-0.28, 0.18), (0.38, 0.18), (0.4, 0.34), (0.8, 0.34), (0.8, -0.34)]
    p.append(piping([(x, top - 0.002, z) for x, z in outline], COPPER, (0, 1, 0), r=0.06))
    p.append(box((-0.47, top - 0.002, -0.01), (0.5, 0.006, 0.46), DARK, bevel=0.0))
    for (x, z), (w, d) in (((-0.46, -0.29), (0.46, 0.025)), ((-0.74, 0.12), (0.025, 0.22)), ((-0.4, 0.29), (0.24, 0.025)),
                           ((0.6, 0.29), (0.2, 0.022)), ((0.12, 0.1), (0.03, 0.03))):
        p.append(box((x, top, z), (w, 0.006, d), SCREEN, bevel=0.0))
    for i in range(4):
        p.append(box((-0.72 + i * 0.045, top, -0.26), (0.025, 0.006, 0.012), SCREEN, bevel=0.0))
        p.append(box((-0.08 + i * 0.04, top, 0.12), (0.022, 0.006, 0.012), SCREEN, bevel=0.0))
        p.append(box((0.22 + i * 0.04, top, -0.28), (0.022, 0.006, 0.012), SCREEN, bevel=0.0))
    for x, z in ((-0.68, 0.3), (-0.68, -0.3), (0.68, 0.3), (0.68, -0.3), (-0.34, 0.3)):
        p.append(bolt((x, top - 0.005, z), (0, 1, 0), METAL, 0.014))
    # The console hung in the notch: a dark housing tilted up toward you, a big screen, a small one,
    # buttons and a dial.
    tilt = (math.radians(-35), 0, 0)
    c = Vector((0.05, 0.64, 0.33))
    face = Vector((0, math.sin(math.radians(35)), math.cos(math.radians(35))))
    p.append(bevelled(box(tuple(c), (0.62, 0.42, 0.1), DARK, rot=tilt, bevel=0.0), 0.025))
    p.append(box(tuple(c + face * 0.051 + Vector((-0.06, 0.0, 0.0))), (0.33, 0.25, 0.01), SCREEN, rot=tilt, bevel=0.0))
    p.append(box(tuple(c + face * 0.046 + Vector((0.16, 0.07, -0.05))), (0.07, 0.05, 0.01), SCREEN, rot=tilt, bevel=0.0))
    for dx, dy in ((0.14, 0.0), (0.18, 0.0), (0.14, -0.035), (0.18, -0.035)):
        p.append(box(tuple(c + face * 0.048 + Vector((dx, dy * 0.82, -dy * 0.57))), (0.03, 0.025, 0.012), METAL, rot=tilt, bevel=0.0))
    p.append(cyl(tuple(c + face * 0.04 + Vector((0.165, -0.06, 0.042))), tuple(c + face * 0.055 + Vector((0.165, -0.06, 0.042))),
                 0.03, METAL, 12))
    # The arm at the back: a turntable, a shoulder, an upright link, an elbow, a forearm reaching over the
    # bench, a wrist and a gripper of two hooked fingers.
    base = Vector((0.5, top, -0.2))
    p.append(cyl(tuple(base), tuple(base + Vector((0, 0.02, 0))), 0.19, ACCENT, 24))
    p.append(smooth(cyl(tuple(base + Vector((0, 0.02, 0))), tuple(base + Vector((0, 0.06, 0))), 0.17, DARK, 24, bevel=0.01), 40))
    p.append(bevelled(cyl(tuple(base + Vector((0, 0.06, 0))), tuple(base + Vector((0, 0.13, 0))), 0.13, METAL, 24), 0.02))
    axis = (0, 0, 1)
    joints = [base + Vector((0.03, 0.2, 0)), base + Vector((0.1, 0.55, 0)), base + Vector((-0.2, 0.66, 0.04)),
              base + Vector((-0.46, 0.55, 0.1))]
    for j in joints[:3]:
        p += arm_joint(j, axis, 0.1, 0.2)
    p += arm_link(base + Vector((0, 0.1, 0)), joints[0], 0.085)
    for a, b in zip(joints, joints[1:]):
        p += arm_link(a, b, 0.08)
    # The gripper: a palm block and two fingers hooking in at their tips.
    wrist, down = joints[3], (joints[3] - joints[2]).normalized()
    side = down.cross(Vector(axis)).normalized()
    p.append(pad(tuple(wrist + down * 0.06), (0.18, 0.14, 0.15), METAL, 0.035))
    for s in (-1, 1):
        root = wrist + down * 0.12 + side * s * 0.055
        p.append(bar([root, root + down * 0.09 + side * s * 0.035, root + down * 0.18 + side * s * 0.005,
                      root + down * 0.21 - side * s * 0.035], (0.028, 0.04), DARK, up=axis, r=0.03))
    # The toolbox at the front right: a dark tray, an orange band, an off-white lid with a handle, latches.
    tb = Vector((0.65, top, 0.15))
    p.append(pad(tuple(tb + Vector((0, 0.07, 0))), (0.42, 0.14, 0.3), DARK, 0.025))
    p.append(box(tuple(tb + Vector((0, 0.145, 0))), (0.43, 0.024, 0.31), ACCENT, bevel=0.008))
    p.append(pad(tuple(tb + Vector((0, 0.21, 0))), (0.42, 0.12, 0.3), METAL, 0.04))
    p.append(bar([tb + Vector((-0.11, 0.25, 0)), tb + Vector((-0.11, 0.33, 0)), tb + Vector((0.11, 0.33, 0)), tb + Vector((0.11, 0.25, 0))],
                 (0.022, 0.022), DARK, up=(0, 0, 1), r=0.045))
    for x in (-0.11, 0.11):
        p.append(cyl(tuple(tb + Vector((x, 0.26, 0))), tuple(tb + Vector((x, 0.28, 0))), 0.035, ACCENT, 12))
        p.append(box(tuple(tb + Vector((x * 0.9, 0.145, 0.155))), (0.055, 0.09, 0.024), METAL, bevel=0.006))
    return join("fabricator", p)


def arch_section(half, wall, n=6):
    """A barrel vault's cross-section (u across, v up from its foot): straight walls `wall` high under a
    half circle of radius `half`, listed round from the top so its mirror points pair up."""
    right = [(half * math.cos(a), wall + half * math.sin(a)) for a in (math.pi / 2 - (i + 0.5) * math.pi / 2 / n for i in range(n))]
    right.append((half, 0.0))
    return right + [(-u, v) for u, v in reversed(right)]


def arch_path(cx, half, wall, y0, z, n=8):
    """Points up one wall, over the arch and down the other at depth `z`, for a band or a frame."""
    pts = [(cx - half, y0, z)]
    pts += [(cx - half * math.cos(a), y0 + wall + half * math.sin(a), z) for a in (math.pi * i / n for i in range(n + 1))]
    return pts + [(cx + half, y0, z)]


# Where the smelter's stack stands: the game's smoke (station.gd) should rise from its mouth, 2.3 up.
STACK = (0.66, 0.0, -0.5)


def smelter():
    p = []
    plinth = 0.2
    # The plinth: a thick slab with its corners cut, wide round the furnace.
    s = [(1.05, -0.95), (1.05, 0.95), (0.95, 1.05), (-0.95, 1.05), (-1.05, 0.95), (-1.05, -0.95), (-0.95, -1.05), (0.95, -1.05)]
    p.append(bevelled(sweep([((0, 0, 0), (1, 1)), ((0, plinth, 0), (1, 1))], s, DARK, up=(0, 0, 1)), 0.03))
    # The vault: a barrel from the mouth back, its walls rising from the plinth.
    cx, half, wall, front, back = -0.02, 0.64, 0.4, 0.72, -0.66
    p.append(bevelled(sweep([((cx, plinth, front), (1, 1)), ((cx, plinth, back), (1, 1))], arch_section(half, wall), DARK,
                            up=(0, 1, 0)), 0.03))
    # Orange bands over the vault and along its foot, rivets along the bands.
    for z in (front - 0.07, 0.035, back + 0.06):
        p.append(bar(arch_path(cx, half + 0.02, wall, plinth + 0.02, z), (0.027, 0.055), COPPER, up=(0, 0, 1), sides=6, r=0))
        for i in range(1, 8):
            a = math.pi * i / 8
            at = Vector((cx - (half + 0.046) * math.cos(a), plinth + wall + (half + 0.046) * math.sin(a), z))
            p.append(bolt(at, (-math.cos(a), math.sin(a), 0), METAL, 0.015))
    for sgn in (-1, 1):
        p.append(bar([(cx + sgn * (half + 0.016), plinth + 0.06, front - 0.05), (cx + sgn * (half + 0.016), plinth + 0.06, back + 0.03)],
                     (0.02, 0.04), COPPER, up=(1, 0, 0), sides=6, r=0))
    # Seams between the vault's plates.
    for a in (math.pi * 0.28, math.pi * 0.5, math.pi * 0.72):
        u = math.cos(a)
        at = Vector((cx + (half + 0.002) * u, plinth + wall + (half + 0.002) * math.sin(a), 0))
        p.append(bar([at + Vector((0, 0, front - 0.13)), at + Vector((0, 0, back + 0.09))], (0.006, 0.008), DARK,
                     up=(u, math.sin(a), 0), sides=4, e=2.0, r=0))
    # The mouth: a glowing arched opening in a thick dark frame and an orange arch, a hearth sill in front
    # with a molten spill at its edge.
    mh, mw = 0.37, 0.28
    p.append(sweep([((cx, plinth + 0.05, front + 0.005), (1, 1)), ((cx, plinth + 0.05, front - 0.04), (1, 1))],
                   arch_section(mh, mw), HOT, up=(0, 1, 0)))
    p.append(bar(arch_path(cx, mh + 0.045, mw, plinth + 0.05, front + 0.05), (0.05, 0.075), DARK, up=(0, 0, 1), sides=6, r=0))
    p.append(bar(arch_path(cx, mh + 0.13, mw + 0.02, plinth + 0.035, front + 0.01), (0.024, 0.036), COPPER, up=(0, 0, 1), sides=6, r=0))
    p.append(box((cx, plinth + 0.06, front + 0.06), (2 * mh, 0.02, 0.11), HOT, bevel=0.0))
    p.append(bevelled(box((cx, plinth + 0.035, front + 0.12), (0.84, 0.07, 0.28), DARK, bevel=0.0), 0.022))
    p.append(box((cx + 0.22, plinth + 0.071, front + 0.22), (0.13, 0.004, 0.09), HOT, bevel=0.0))
    # A screen in a dark housing low on the vault's right wall.
    sx = cx + half + 0.03
    p.append(bevelled(box((sx, plinth + 0.33, 0.4), (0.07, 0.3, 0.22), DARK, bevel=0.0), 0.015))
    p.append(box((sx + 0.037, plinth + 0.38, 0.4), (0.006, 0.12, 0.15), SCREEN, bevel=0.0))
    p.append(box((sx + 0.037, plinth + 0.25, 0.4), (0.006, 0.028, 0.13), METAL, bevel=0.0))
    # The stack at the back right corner: a wide foot, a narrower shaft, a flared mouth with a thick rim,
    # orange bands round each.
    stack = [lathe([(0.32, 0.0), (0.32, 1.3), (0.34, 1.32), (0.34, 1.4), (0.28, 1.42), (0.28, 1.92), (0.3, 1.95), (0.34, 2.22),
                    (0.34, 2.28), (0.26, 2.3), (0.24, 2.12), (0.0, 2.12)], DARK, 24)]
    for y0, y1, r in ((0.3, 0.42, 0.335), (1.25, 1.37, 0.35), (2.02, 2.13, 0.34)):
        stack.append(lathe([(r - 0.05, y0), (r, y0), (r, y1), (r - 0.05, y1), (r - 0.05, y0)], COPPER, 24))
    p += moved(stack, STACK)
    # The hopper on the left shoulder: a neck with an orange collar, a funnel, a box with a grate on top and
    # a screen in front.
    loop = [(1.0, -0.6), (1.0, 0.6), (0.6, 1.0), (-0.6, 1.0), (-1.0, 0.6), (-1.0, -0.6), (-0.6, -1.0), (0.6, -1.0)]
    hopper = [cyl((0, 0.7, 0), (0, 1.3, 0), 0.13, DARK, 16), cyl((0, 1.15, 0), (0, 1.24, 0), 0.165, COPPER, 16),
              bevelled(sweep([((0, 1.28, 0), (0.16, 0.16)), ((0, 1.58, 0), (0.34, 0.34))], loop, DARK, up=(0, 0, 1)), 0.015),
              bevelled(sweep([((0, 1.58, 0), (0.35, 0.35)), ((0, 1.83, 0), (0.35, 0.35))], loop, DARK, up=(0, 0, 1)), 0.02),
              hoop(round_loop([(u * 0.33, 1.85, v * 0.33) for u, v in loop], 0.03), (0.04, 0.035), DARK, (0, 1, 0))]
    for i in range(-2, 3):
        hopper.append(box((i * 0.095, 1.84, 0), (0.018, 0.02, 0.58), METAL, bevel=0.0))
        hopper.append(box((0, 1.84, i * 0.095), (0.58, 0.02, 0.018), METAL, bevel=0.0))
    hopper.append(box((0, 1.7, 0.352), (0.23, 0.15, 0.012), DARK, bevel=0.004))
    hopper.append(box((0, 1.7, 0.358), (0.19, 0.11, 0.008), SCREEN, bevel=0.0))
    p += moved(hopper, (-0.56, 0.05, -0.02))
    return join("smelter", p)


def tool_rack():
    """The fabricator's first extension: a pegboard on two dark legs hung with tools (a wrench, a hammer, a
    saw), a bench shelf under it with a vice, and a lit tag on top."""
    p = [box((x, 0.9, 0), (0.08, 1.8, 0.1), DARK, bevel=0.015) for x in (-0.7, 0.7)]
    p += [box((0, 1.25, -0.02), (1.4, 0.9, 0.04), METAL, bevel=0.01), box((0, 1.72, -0.02), (1.44, 0.06, 0.08), ACCENT, bevel=0.01),
          box((0, 0.7, 0.15), (1.36, 0.06, 0.4), METAL, bevel=0.01), box((0, 0.67, 0.36), (1.3, 0.03, 0.01), ACCENT, bevel=0.0)]
    for x in range(-5, 6):
        for y in range(4):
            p.append(cyl((x * 0.12, 0.92 + y * 0.2, 0.0), (x * 0.12, 0.92 + y * 0.2, 0.02), 0.012, DARK, 6))
    p += [box((-0.45, 1.3, 0.03), (0.06, 0.45, 0.02), DARK, bevel=0.005), box((-0.45, 1.52, 0.03), (0.16, 0.06, 0.02), DARK, bevel=0.005),
          box((-0.1, 1.25, 0.03), (0.05, 0.4, 0.02), COPPER, bevel=0.005), box((-0.1, 1.46, 0.03), (0.2, 0.08, 0.04), DARK, bevel=0.01),
          box((0.35, 1.25, 0.03), (0.4, 0.15, 0.01), METAL, bevel=0.002), box((0.35, 1.36, 0.035), (0.42, 0.06, 0.03), DARK, bevel=0.005),
          box((0.4, 0.82, 0.2), (0.25, 0.18, 0.2), DARK, bevel=0.02), cyl((0.4, 0.82, 0.31), (0.4, 0.82, 0.45), 0.02, METAL, 8),
          box((0, 1.86, 0.0), (0.3, 0.1, 0.05), DARK, bevel=0.01), box((0, 1.86, 0.026), (0.22, 0.05, 0.005), SCREEN, bevel=0.0)]
    return join("tool_rack", p)


def lathe_station():
    """The second extension, a precision lathe: a dark bed on two cabinet feet, a headstock with its chuck,
    a tailstock, a work bar between them, a guard and a screen."""
    p = [box((x, 0.38, 0), (0.42, 0.76, 0.6), METAL, bevel=0.03) for x in (-0.6, 0.6)]
    p += [box((x, 0.38, 0.305), (0.3, 0.04, 0.01), ACCENT, bevel=0.0) for x in (-0.6, 0.6)]
    p += [box((0, 0.84, 0), (1.7, 0.16, 0.4), DARK, bevel=0.02), box((-0.65, 1.1, 0), (0.4, 0.38, 0.44), METAL, bevel=0.04),
          cyl((-0.44, 1.1, 0), (-0.36, 1.1, 0), 0.14, DARK, 16, bevel=0.01), box((0.55, 1.04, 0), (0.24, 0.26, 0.3), METAL, bevel=0.03),
          cyl((0.43, 1.08, 0), (0.36, 1.08, 0), 0.04, DARK, 10), cyl((-0.36, 1.1, 0), (0.36, 1.1, 0), 0.035, COPPER, 12),
          box((0, 1.3, -0.2), (0.7, 0.3, 0.02), METAL, bevel=0.005), box((-0.65, 1.33, 0.225), (0.24, 0.14, 0.01), SCREEN, bevel=0.0)]
    return join("lathe", p)


def galley():
    """The galley: a counter of off-white cabinets on a dark plinth, a dark hob on top with a glowing ring
    under a pot, a prep board, a hood with a lit strip over it and a utensil rail."""
    p = [box((0, 0.05, 0), (1.6, 0.1, 0.7), DARK, bevel=0.02), box((0, 0.48, 0), (1.56, 0.76, 0.66), METAL, bevel=0.03),
         box((0, 0.9, 0), (1.64, 0.06, 0.72), DARK, bevel=0.015), box((0, 0.5, 0.335), (1.4, 0.03, 0.01), ACCENT, bevel=0.0)]
    for x in (-0.4, 0.4):
        p += [box((x, 0.5, 0.336), (0.7, 0.6, 0.01), METAL, bevel=0.005), box((x, 0.72, 0.35), (0.2, 0.03, 0.03), DARK, bevel=0.005)]
    p += [cyl((-0.35, 0.93, 0), (-0.35, 0.945, 0), 0.18, HOT, 24), cyl((-0.35, 0.945, 0), (-0.35, 1.2, 0), 0.17, METAL, 24, bevel=0.01),
          cyl((-0.35, 1.2, 0), (-0.35, 1.23, 0), 0.18, DARK, 24, bevel=0.005), cyl((-0.35, 1.23, 0), (-0.35, 1.27, 0), 0.03, DARK, 8),
          box((0.35, 0.945, 0.05), (0.5, 0.03, 0.35), COPPER, bevel=0.01), box((0.3, 0.98, 0.05), (0.12, 0.05, 0.08), ACCENT, bevel=0.01),
          box((0, 1.75, -0.22), (1.5, 0.12, 0.3), METAL, bevel=0.02), box((0, 1.68, -0.1), (1.3, 0.02, 0.04), SCREEN, bevel=0.0)]
    for x in (-0.72, 0.72):
        p.append(box((x, 1.32, -0.32), (0.06, 0.82, 0.06), DARK, bevel=0.008))
    p.append(cyl((-0.6, 1.45, -0.3), (0.6, 1.45, -0.3), 0.012, DARK, 8))
    for x in (0.1, 0.25, 0.4):
        p.append(box((x, 1.35, -0.29), (0.03, 0.2, 0.01), METAL, bevel=0.002))
    return join("galley", p)


fab = fabricator()
smelt = smelter()
rack = tool_rack()
lathe_bench = lathe_station()
kitchen = galley()

if PREVIEW:
    preview(PREVIEW, [rack, lathe_bench, kitchen], 2.6)
export(OUT)
