# Builds a boss's summoning altar after art_refs/concepts/altar.jpeg — a carved obelisk with chamfered edges,
# swelling from a narrow foot and tapering to a bevelled top under a small cap block, two bands of glowing
# runes round it with carved panels between, on a stepped plinth (a thick slab and a third one ringed with
# glowing runes, a plain step between, a bevelled pedestal on top) — and a standing stone for the ring
# round it after art_refs/concepts/standing_stone.jpeg: a rough tapering pillar under a bevelled top with
# a glowing horned glyph on the face it turns outward (+x) — into godot/art/altar.glb.
# Painted in game by slot: "Stone" and "Rune".
# Run: blender -b -P tools/blender/altar.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, g, join, link, material, preview, select_only, surface, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/altar.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(11)

STONE = material("Stone", (0.08, 0.076, 0.071), 0.85)
# A low emission, so the runes stay orange instead of blowing out to white.
RUNE = material("Rune", (0.5, 0.08, 0.025), 0.5, emit=(0.24, 0.042, 0.012))


def hewn(o, width):
    """Flat faces meeting at narrow chamfers, as stone is cut by hand (and cheaper than rounded edges)."""
    select_only(o)
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = width
    bv.segments = 1
    bv.limit_method = "ANGLE"
    bv.angle_limit = math.radians(30)
    bpy.ops.object.modifier_apply(modifier="Bevel")
    bpy.ops.object.shade_flat()
    return o


def panels(o, y0, y1, depth):
    """Sinks a framed panel into each broad face of `o` between heights `y0` and `y1` (its faces there
    must span exactly that), for carvings."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    faces = [f for f in bm.faces if y0 < f.calc_center_median().z < y1 and max(abs(f.normal.x), abs(f.normal.y)) > 0.95]
    bmesh.ops.inset_individual(bm, faces=faces, thickness=0.045, depth=-depth)
    bm.to_mesh(o.data)
    bm.free()
    return o


def chamfered(c):
    """A square's outline with its corners cut back to `c` (a fraction of the half-width)."""
    return [(1, c), (c, 1), (-c, 1), (-1, c), (-1, -c), (-c, -1), (c, -1), (1, -c)]


def strokes_mesh(segments, mat):
    """Flat strips, each (a, b, normal, width) lying just off the surface with that normal from game
    point a to b, facing out along it: glowing lines cut into the stone."""
    bm = bmesh.new()
    for a, b, n, w in segments:
        a, b, n = Vector(a), Vector(b), Vector(n)
        side = n.cross(b - a).normalized() * w / 2
        # Ends stretched by half a width so strokes meeting at an angle close up.
        d = (b - a).normalized() * w / 2
        lift = n * 0.006
        quad = [a - d - side + lift, b + d - side + lift, b + d + side + lift, a - d + side + lift]
        bm.faces.new([bm.verts.new(g(*p)) for p in quad])
    mesh = bpy.data.meshes.new("Strokes")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Strokes", mesh))
    o.data.materials.append(mat)
    return o


def glyph_row(center, across, up, count, size, width):
    """Segments [(a, b)] of `count` runes in a row centred on game point `center` on a face, `across` and
    `up` its unit directions: each rune a stem with a hook, a bar or a slant off it."""
    out = []
    c0 = Vector(center) - Vector(across) * size * 0.55 * (count - 1)
    for i in range(count):
        c = c0 + Vector(across) * size * 1.1 * i
        u, v = Vector(across) * size * 0.5, Vector(up) * size
        x = random.uniform(-0.4, 0.4)
        out.append((c + u * x - v * 0.5, c + u * x + v * 0.5))
        for _ in range(random.choice((1, 2))):
            y = random.uniform(-0.4, 0.4)
            k = random.choice((-1, 1))
            out.append((c + u * x + v * y, c + u * (x + k) + v * max(-0.5, min(0.5, y + random.uniform(-0.45, 0.45)))))
    return [(a, b, width) for a, b in out]


def faces_of_square(half, y):
    """For each face of a square of half-width `half` round the y axis: a point on it at height `y`, its
    outward normal and the direction across it (left to right seen from outside)."""
    out = []
    for k in range(4):
        a = k * math.pi / 2
        n = Vector((math.sin(a), 0, math.cos(a)))
        across = Vector((math.cos(a), 0, -math.sin(a)))
        out.append((n * half + Vector((0, y, 0)), n, across))
    return out


# The plinth: a thick slab and a smaller one, each ringed with a row of runes, a plain step between them
# and a bevelled pedestal on top.
PLINTH = [(1.88, 0.0, 0.22), (1.5, 0.22, 0.39), (1.12, 0.39, 0.54), (0.84, 0.54, 0.82)]
parts = [box((0, (y0 + y1) / 2, 0), (w, y1 - y0, w), STONE, bevel=0.035 if i < 3 else 0.07) for i, (w, y0, y1) in enumerate(PLINTH)]
lines = []
for (w, y0, y1), count in ((PLINTH[0], 10), (PLINTH[2], 7)):
    for at, n, across in faces_of_square(w / 2, (y0 + y1) / 2):
        lines += [(a, b, n, wd) for a, b, wd in glyph_row(at, across, (0, 1, 0), count, (y1 - y0) * 0.66, 0.022)]

# The obelisk: an octagon of chamfered faces, narrow at its foot, widest at the lower band, tapering to a
# bevelled top, and a small cap block.
SHAFT = [(0.8, 0.33), (1.05, 0.365), (1.32, 0.39), (1.71, 0.38), (2.28, 0.33), (2.55, 0.31), (3.23, 0.23), (3.31, 0.18)]
shaft = sweep([((0, y, 0), (h, h)) for y, h in SHAFT], chamfered(0.8), STONE, up=(0, 0, 1))
# Panels sunk into the faces for the carvings between the bands and the ornament under them.
shaft = hewn(panels(panels(shaft, 1.71, 2.28, 0.03), 1.05, 1.32, 0.02), 0.012)
parts += [shaft, box((0, 3.37, 0), (0.33, 0.12, 0.33), STONE, bevel=0.025)]


def shaft_half(y):
    """The obelisk's half-width at height `y`."""
    for (y0, h0), (y1, h1) in zip(SHAFT, SHAFT[1:]):
        if y0 <= y <= y1:
            return h0 + (h1 - h0) * (y - y0) / (y1 - y0)
    raise ValueError("height %.2f is off the obelisk" % y)


# Two rune bands: a glowing line above and below a row of runes on each face.
for lo, hi in ((1.34, 1.66), (2.29, 2.53)):
    for y in (lo, hi):
        half = shaft_half(y) + 0.004
        ring = [Vector((half * px, y, half * pz)) for px, pz in chamfered(0.8)]
        lines += [(a, b, Vector((a.x + b.x, 0, a.z + b.z)).normalized(), 0.02) for a, b in zip(ring, ring[1:] + ring[:1])]
    for at, n, across in faces_of_square(shaft_half((lo + hi) / 2), (lo + hi) / 2):
        lines += [(a, b, n, wd) for a, b, wd in glyph_row(at, across, (0, 1, 0), 3, (hi - lo) * 0.42, 0.018)]
# A horned figure raised in each sunk panel, as (across, up) segments in the panel's own units.
RELIEF = [((0, 0.28), (0, 0.4)), ((0, 0.36), (-0.18, 0.5)), ((0, 0.36), (0.18, 0.5)), ((0, 0.25), (0, -0.15)), ((-0.3, 0.2), (0.3, 0.2)),
          ((-0.3, 0.2), (-0.32, -0.05)), ((0.3, 0.2), (0.32, -0.05)), ((0, -0.15), (-0.18, -0.5)), ((0, -0.15), (0.18, -0.5))]
for _at, n, across in faces_of_square(0.0, 0.0):
    for ends in RELIEF:
        # Each end on the sunk face at its own height, which leans in with the taper.
        a, b = [n * (shaft_half(2.0 + v * 0.42) - 0.018) + across * u * 0.42 + Vector((0, 2.0 + v * 0.42, 0)) for u, v in ends]
        parts.append(cyl(tuple(a), tuple(b), 0.02, STONE, 4))
parts.append(strokes_mesh(lines, RUNE))
obelisk = join("altar", parts)

# A standing stone: a rough pillar tapering to a bevelled top, broader across its glyph face (+x).
STONE_RINGS = [(0.0, 0.42, 0.48), (0.25, 0.41, 0.47), (1.2, 0.35, 0.39), (2.38, 0.27, 0.29), (2.47, 0.22, 0.24)]
slab = sweep([((0, y, 0), (hx, hz)) for y, hx, hz in STONE_RINGS], chamfered(0.82), STONE, up=(0, 0, 1))
for v in slab.data.vertices:
    # Chipped and uneven, the same nudge for points that share a spot; the foot stays flat on the ground.
    r = random.Random(hash((round(v.co.x, 2), round(v.co.y, 2), round(v.co.z, 2))))
    v.co.x += r.uniform(-0.035, 0.035)
    v.co.y += r.uniform(-0.035, 0.035)
    if v.co.z > 0.01:
        v.co.z += r.uniform(-0.02, 0.02)
slab = hewn(slab, 0.02)
# The glyph: a horned figure, its arms bent down and legs splayed, as polylines in the face's own
# (across, up) units; each mirrored about the figure's spine.
HALF_FIGURE = [[(0.12, 0.3), (0.3, 0.42), (0.28, 0.55)], [(0.0, 0.36), (0.1, 0.26), (0.0, 0.14)], [(0.0, 0.08), (0.32, 0.08), (0.42, -0.1),
               (0.36, -0.3)], [(0.0, -0.2), (0.18, -0.2), (0.22, -0.38), (0.34, -0.5)]]
FIGURE = [[(s * u, v) for u, v in line] for line in HALF_FIGURE for s in (-1, 1)] + [[(0.0, 0.14), (0.0, -0.2)]]
y0, scale = 1.48, 0.62
glyph = []
for (u0, v0), (u1, v1) in [seg for line in FIGURE for seg in zip(line, line[1:])]:
    # Dropped onto the rough face itself, so no stroke sinks into a bump or floats over a dip.
    ends = [surface(slab, (2.0, y0 + v * scale, -u * scale), (-1, 0, 0)) for u, v in ((u0, v0), (u1, v1))]
    glyph.append((ends[0][0], ends[1][0], (ends[0][1] + ends[1][1]).normalized(), 0.032))
standing = join("altar_stone", [slab, strokes_mesh(glyph, RUNE)])

if PREVIEW:
    preview(PREVIEW, [obelisk, standing], 1.6, camera=(1.5, -5.0, 2.4), target=(0, 0, 1.4), lens=35)
export(OUT)
for o in (obelisk, standing):
    print(o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "triangles")
