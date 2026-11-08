# Builds a Holders' wreck after art_refs/concepts/wreck.jpeg — a long hull broken open behind its cockpit:
# a flat-topped front section under a framed dark canopy, its nose torn into a crown of jagged plates and
# broad strakes swept back along both sides; bare ribs and loose conduits across the break; a thick
# collar and two blocky engine housings with notched nozzles; a rear strake snapped off and dropped
# beside it; rune lines cut into the skin — and a torn plate for the debris round it — into
# godot/art/wreck.glb. The hull lies along its own y axis, nose at +y, its top toward -z and the side the
# concept shows toward +x; the game tips it into the ground. Painted in game by slot: "Hull", "Burnt",
# "Dark" and "Rune", which glows.
# Run: blender -b -P tools/blender/wreck.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import arch, box, carved, cyl, export, g, join, lathe, link, material, preview, rounded, soft, surface, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/wreck.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(7)

HULL = material("Hull", (0.09, 0.085, 0.08), 0.5, 0.4)
BURNT = material("Burnt", (0.018, 0.016, 0.015), 0.9, 0.2)
DARK = material("Dark", (0.035, 0.037, 0.045), 0.15, 0.6)
RUNE = material("Rune", (0.5, 0.08, 0.025), 0.5, emit=(0.24, 0.042, 0.012))
UP = (0, 0, -1)  # the hull's top, in its own frame


def plate(outline, thick, mat):
    """A slab `thick` deep under the outline [(x, y, z)] (game frame), its top facing the hull's top."""
    bm = bmesh.new()
    top = [bm.verts.new(g(*p)) for p in outline]
    low = [bm.verts.new(g(x, y, z + thick)) for x, y, z in outline]
    n = len(outline)
    bm.faces.new(top)
    bm.faces.new(low)
    for k in range(n):
        bm.faces.new((top[k], top[(k + 1) % n], low[(k + 1) % n], low[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Plate")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Plate", mesh))
    o.data.materials.append(mat)
    return carved(o, 0.04)


def ribbon(points, normals, width, mat):
    """A thin strip `width` wide laid along `points` (game frame), standing just off the surface whose
    normals there are `normals`."""
    bm = bmesh.new()
    pairs = []
    for i, (p, n) in enumerate(zip(points, normals)):
        t = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        a = n.cross(t).normalized() * width / 2
        pairs.append([bm.verts.new(g(*(p + n * 0.012 + s * a))) for s in (-1, 1)])
    for (a0, a1), (b0, b1) in zip(pairs, pairs[1:]):
        bm.faces.new((a0, a1, b1, b0))
    mesh = bpy.data.meshes.new("Ribbon")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Ribbon", mesh))
    o.data.materials.append(mat)
    return o


def carve(target, strokes, toward):
    """Glowing rune lines on `target`: each stroke a polyline of game points, dropped onto its surface
    along `toward`."""
    out = []
    for stroke in strokes:
        hits = [surface(target, tuple(Vector(p) - Vector(toward) * 3.0), toward) for p in stroke]
        out.append(ribbon([h for h, _n in hits], [n for _h, n in hits], 0.07, RUNE))
    return out


def glyphs(center, across, along, count, size):
    """Strokes of `count` runes in a row from `center`, stepping `across`, each a few short bent lines in
    the plane of `across` and `along` (unit game vectors)."""
    strokes = []
    for i in range(count):
        c = Vector(center) + Vector(across) * i * size * 1.5
        u, v = Vector(across) * size, Vector(along) * size
        stem = random.uniform(-0.3, 0.3)
        strokes.append([c + u * stem - v * 0.5, c + u * stem + v * 0.1, c + u * (stem + random.choice((-0.4, 0.4))) + v * 0.5])
        k = random.choice((-1, 1))
        strokes.append([c + u * stem + v * random.uniform(-0.3, 0.2), c + u * (stem + k * 0.45) + v * random.uniform(-0.2, 0.4)])
    return strokes


# The front section: a flat-topped, round-shouldered hull narrowing to the torn nose, its open end dark.
FRONT = [(-0.5, 1.75, 1.15), (0.6, 1.76, 1.17), (2.0, 1.72, 1.15), (3.4, 1.62, 1.08), (4.6, 1.47, 0.98), (5.6, 1.32, 0.88)]
front = sweep([((0, y, 0), (sx, sy)) for y, sx, sy in FRONT], rounded(20, 3.0), HULL, up=UP)
front.data.materials.append(DARK)
for f in front.data.polygons:
    if f.center.z > 5.58 and f.normal.z > 0.9:
        f.material_index = 1
front = carved(front, 0.03)
parts = [front]
# The nose torn open: a crown of jagged plates round the dark hole, splayed out and forward.
for k in range(18):
    a = math.tau * k / 18 + random.uniform(-0.1, 0.1)
    out = Vector((math.cos(a) * 1.15, 0, -math.sin(a) * 0.76))
    base = Vector((0, 5.3, 0)) + out
    tip = base + Vector((0, random.uniform(0.3, 0.75), 0)) + out.normalized() * random.uniform(0.0, 0.25)
    parts.append(cyl(tuple(base), tuple(tip), random.uniform(0.22, 0.32), HULL, 4, top=random.uniform(0.15, 0.22), bevel=0.03))

# The canopy: dark glass in a raised frame on the hull's top, split by a bar off the centre line, and an
# arched band over the hull behind it.
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0, location=g(0, 2.6, -0.98))
glass = bpy.context.active_object
glass.scale = (1.02, 0.55, 2.05)
glass.data.materials.append(DARK)
bpy.ops.object.transform_apply(location=True, scale=True)
bpy.ops.object.shade_smooth()
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0, location=g(0, 2.57, -0.92))
frame = bpy.context.active_object
frame.scale = (1.26, 0.46, 2.3)
frame.data.materials.append(HULL)
bpy.ops.object.transform_apply(location=True, scale=True)
bpy.ops.object.shade_smooth()
parts += [glass, frame]
bar = [surface(glass, (0.22, y, -4.0), (0, 0, 1)) for y in [0.85 + i * 0.32 for i in range(12)]]
parts.append(sweep([(at + n * 0.02, (0.05, 0.045)) for at, n in bar], rounded(8, 3.0), HULL, up=UP))
band = [((math.cos(a) * 1.82, 0.0, -math.sin(a) * 1.22), (0.1, 0.3)) for a in [-0.25 + (math.pi + 0.5) * i / 14 for i in range(15)]]
parts.append(carved(sweep(band, rounded(8, 4.0), HULL, up=(0, 1, 0)), 0.03))

# Strakes swept back along both sides from the nose, the far one broader.
far = plate([(-1.5, 4.7, 0.0), (-2.2, 3.8, 0.02), (-2.9, 2.5, 0.04), (-3.5, 1.1, 0.06), (-3.85, -0.1, 0.08), (-3.95, -0.9, 0.08),
             (-3.4, -1.2, 0.08), (-2.8, -0.7, 0.06), (-1.7, -0.5, 0.04)], 0.2, HULL)
near = plate([(1.55, 4.4, 0.25), (2.4, 3.7, 0.27), (2.95, 2.5, 0.29), (3.2, 1.0, 0.31), (3.15, -0.3, 0.33), (2.75, -0.9, 0.33),
              (1.7, -0.6, 0.3)], 0.2, HULL)
parts += [far, near]

# The break: bare ribs arched over the charred trough left of the hull and a dark core, conduits
# running through.
parts.append(sweep([((0, -0.45, 0), (1.7, 1.12)), ((0, -2.05, 0), (1.7, 1.12))], arch(12, -0.35, 0.1), BURNT, up=(0, 0, 1)))
parts.append(cyl((0, -0.45, 0.25), (0, -2.05, 0.25), 1.1, BURNT, 20))
# Each rib: its height along the hull, the arc it still spans, how far it bulges and how far it has
# been bent back (more toward its free end).
for y, a0, a1, swell, bent in ((-0.75, -0.3, 3.45, 1.0, 0.0), (-1.1, -0.2, 2.2, 1.06, 0.25), (-1.45, 0.7, 3.4, 0.96, -0.15),
                               (-1.82, -0.25, 3.45, 1.03, 0.1)):
    arc = [((math.cos(a) * 1.78 * swell, y + bent * (a - a0) / (a1 - a0), -math.sin(a) * 1.25 * swell), (0.13, 0.085))
           for a in [a0 + (a1 - a0) * i / 10 for i in range(11)]]
    parts.append(soft(sweep(arc, rounded(8, 2.6), HULL, up=(0, 1, 0)), 1))
for a, sag in ((0.45, 0.08), (1.1, 0.2), (1.7, 0.12), (2.4, 0.25)):
    x, z = math.cos(a) * 1.25, -math.sin(a) * 0.95
    run = [((x, -0.4, z), (0.07, 0.07)), ((x * 1.02, -1.25, z + sag), (0.07, 0.07)), ((x, -2.1, z), (0.07, 0.07))]
    parts.append(soft(sweep(run, rounded(8, 2.0), BURNT, up=(0, 0, 1)), 1))

# The collar: a thick ring round the hull, dark inside.
collar = lathe([(1.76, -1.95), (1.83, -2.05), (1.86, -2.3), (1.86, -3.7), (1.82, -3.9)], HULL, steps=40, thickness=0.3)
parts += [collar, cyl((0, -2.1, 0), (0, -3.8, 0), 1.5, BURNT, 24)]

# The engine section: two rounded housings side by side, a slot in the top of each, and a nozzle out the
# back of each with a notched rim.
for side in (-1, 1):
    x = side * 0.8
    parts.append(box((x, -4.85, 0.0), (1.65, 2.1, 3.0), HULL, bevel=0.22))
    parts.append(box((x, -5.3, -1.48), (0.5, 0.5, 0.12), DARK, bevel=0.02))
    parts.append(box((x, -4.3, -1.5), (1.3, 0.7, 0.35), HULL, bevel=0.08))
    parts.append(cyl((x, -5.8, -0.1), (x, -6.7, -0.1), 0.62, HULL, 24, bevel=0.04))
    parts.append(cyl((x, -6.66, -0.1), (x, -6.72, -0.1), 0.46, DARK, 24))
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        c = Vector((x, -6.75, -0.1)) + Vector((math.cos(a), 0, math.sin(a))) * 0.54
        parts.append(box(tuple(c), (0.18, 0.14, 0.18), HULL, bevel=0.0))

# The rear strake on the near side, snapped at its root and dropped with its tip on the ground.
broken = plate([(1.9, -2.1, 0.55), (3.1, -2.3, 0.8), (4.3, -2.7, 1.05), (4.8, -3.5, 1.15), (3.6, -3.95, 0.9), (2.2, -3.75, 0.62),
                (2.4, -3.45, 0.64), (2.05, -3.15, 0.6), (2.3, -2.8, 0.62), (2.0, -2.45, 0.57)], 0.2, HULL)
parts.append(broken)

# Runes cut round the collar under a line that rings it, a seam round its middle; along the near side
# of the front section inside a panel's seams, and along each strake.
for y in (-2.25, -2.95):
    ring = [Vector((math.cos(a), 0, -math.sin(a))) for a in [i * math.tau / 40 for i in range(41)]]
    parts.append(ribbon([n * 1.865 + Vector((0, y, 0)) for n in ring], ring, 0.06, DARK))
parts += carve(collar, glyphs((-1.0, -2.55, -2.5), (1, 0, 0), (0, -1, 0), 6, 0.3), (0, 0, 1))
parts += carve(collar, glyphs((2.5, -2.55, -1.0), (0, 0, 1), (0, -1, 0), 5, 0.3), (-1, 0, 0))
parts += carve(collar, glyphs((2.5, -3.4, -1.1), (0, 0, 1), (0, -1, 0), 5, 0.3), (-1, 0, 0))
for side in (-1, 1):
    parts += carve(front, [[(side * 3.0, y, -0.72) for y in (4.6, 3.6, 2.6, 1.6, 0.6, -0.3)],
                           [(side * 3.0, 3.3, -0.72), (side * 3.0, 3.1, -0.2), (side * 3.0, 3.25, 0.3)],
                           [(side * 3.0, 0.9, -0.72), (side * 3.0, 0.7, -0.1), (side * 3.0, 0.85, 0.3)]], (-side, 0, 0))
parts += carve(front, glyphs((3.0, 2.55, -0.3), (0, -1, 0), (0, 0, -1), 5, 0.3), (-1, 0, 0))
parts += carve(near, [[(2.15, 2.9, -1.0), (2.5, 1.4, -1.0), (2.45, 0.0, -1.0), (2.1, -0.35, -1.0)]], (0, 0, 1))
parts += carve(far, [[(-2.2, 3.0, -1.0), (-2.75, 1.6, -1.0), (-3.0, 0.4, -1.0), (-2.7, -0.5, -1.0)]], (0, 0, 1))
parts += carve(broken, [[(2.6, -3.55, -1.0), (3.5, -3.6, -1.0), (4.3, -3.2, -1.0)]]
               + glyphs((2.8, -2.65, -1.0), (1, 0, 0), (0, 1, 0), 2, 0.28), (0, 0, 1))
for o in parts:
    o.select_set(False)
wreck = join("wreck", parts)

# A torn plate for the debris round it.
bpy.ops.mesh.primitive_grid_add(x_subdivisions=8, y_subdivisions=5, size=1.0)
debris = bpy.context.active_object
for v in debris.data.vertices:
    v.co.z = 0.15 * v.co.x * v.co.x + 0.06 * math.sin(v.co.y * 9.0)
    if v.co.x > 0.25:
        v.co.y *= 0.6 + random.uniform(0.0, 0.3)
solid = debris.modifiers.new("Thick", "SOLIDIFY")
solid.thickness = 0.06
bpy.context.view_layer.objects.active = debris
bpy.ops.object.modifier_apply(modifier="Thick")
debris.data.materials.append(HULL)
debris.name = debris.data.name = "wreck_plate"

if PREVIEW:
    wreck.rotation_euler = (0.25, 0.35, 0.8)
    preview(PREVIEW, [wreck], 0, camera=(9.0, -11.0, 6.0), target=(0, 0, 0.5), lens=30)
    wreck.rotation_euler = (0, 0, 0)
export(OUT)
print("wreck", len(wreck.data.polygons), "faces")
