# Builds the walk-in cave into godot/art/cave.glb (it replaces features.py's "cave" mound, which stays in
# features.glb unused so the other features' meshes are not re-exported): a rock hill set into a slope, its
# mouth facing +z, and inside it a tunnel into a main chamber with two passages off the back, the left to a
# low den strewn with bones, the right to a grotto of glowing crystals. Ore veins glint in the walls.
# Modelled in metres about the floor of the halls at y = 0; the mesh has no floor: the ground is the floor
# (TerrainGen levels it there, see RegionFeatures.CAVE_HALLS, which this layout must match), and the hall
# shapes reach a little below it so dug ground shows rock, not a gap.
# Painted in game by slot: "Rock" (the world's tint), "Vein", "Crystal", "Bone"; grime baked into vertex
# colours.
# Run: blender -b -P tools/blender/cave.py -- [--preview out.png] [--out path]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import cyl, export, g, join, link, material, preview, select_only, wear  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
# --layout picks one of LAYOUTS (RegionFeatures.CAVE_LAYOUTS): 0 -> cave.glb, 1 -> cave_b.glb, 2 -> cave_c.glb.
LAYOUT = int(args[args.index("--layout") + 1]) if "--layout" in args else 0
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/" + ["cave.glb", "cave_b.glb", "cave_c.glb"][LAYOUT]
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

ROCK = material("Rock", (0.4, 0.37, 0.35), 0.9)
VEIN = material("Vein", (0.75, 0.45, 0.2), 0.35, 0.8, emit=(0.25, 0.12, 0.03))
CRYSTAL = material("Crystal", (0.35, 0.85, 0.95), 0.15, emit=(0.15, 0.6, 0.75))
BONE = material("Bone", (0.78, 0.74, 0.64), 0.7)

# The halls in the game's frame: (from x, z), (to x, z), radius at the floor, height of the roof. The same
# as RegionFeatures.CAVE_HALLS (which leaves out the heights).
# Every layout keeps this order: mouth tunnel, main chamber, den passage, den, grotto passage, grotto.
LAYOUTS = [
    [
        ((0.0, 16.0), (0.5, 5.0), 2.4, 3.6),      # the mouth tunnel
        ((0.5, 0.0), (0.5, 0.0), 7.0, 6.5),       # the main chamber
        ((-4.0, -4.0), (-8.5, -10.5), 2.0, 3.2),  # the passage to the den
        ((-10.0, -13.5), (-10.0, -13.5), 5.0, 4.5),  # the den
        ((5.0, -4.5), (9.5, -9.0), 1.9, 3.0),     # the passage to the grotto
        ((11.0, -12.0), (11.0, -12.0), 4.5, 5.0),  # the grotto
    ],
    [  # den off the right, grotto off the left
        ((0.0, 16.0), (0.5, 5.0), 2.4, 3.6),
        ((0.5, 0.0), (0.5, 0.0), 7.0, 6.5),
        ((5.0, -4.0), (9.0, -10.0), 2.0, 3.2),
        ((10.5, -13.5), (10.5, -13.5), 5.0, 4.5),
        ((-4.0, -4.5), (-8.5, -9.0), 1.9, 3.0),
        ((-10.0, -12.0), (-10.0, -12.0), 4.5, 5.0),
    ],
    [  # a long passage straight back to a deep den, the grotto off the left
        ((0.0, 16.0), (0.5, 5.0), 2.4, 3.6),
        ((0.5, 0.0), (0.5, 0.0), 7.0, 6.5),
        ((0.5, -6.0), (0.5, -14.0), 2.1, 3.3),
        ((0.5, -19.0), (0.5, -19.0), 5.2, 4.8),
        ((-6.0, -2.0), (-11.0, -4.0), 1.9, 3.0),
        ((-15.0, -5.5), (-15.0, -5.5), 4.5, 5.0),
    ],
]
HALLS = LAYOUTS[LAYOUT]
# The rock round them: this much wall to the sides and over the roof, and down to SKIRT below the floor so a
# downhill side never shows a gap. The mouth tunnel's rock stops at MOUTH_ROCK (z), so the tunnel opens.
WALL, ROOF, SKIRT, MOUTH_ROCK = 3.5, 3.0, 10.0, 9.0
# The halls' walls stand straight this high before their roofs curve over.
WALK = 2.0


def blob(at, rx, ry, rz, segments=10, rings=6):
    """An ellipsoid in the game's frame centred at `at`, radii along x, y (up) and z."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=g(*at))
    o = bpy.context.active_object
    o.scale = (rx, rz, ry)
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def beads(a, b, step=1.0):
    """Points every `step` metres from `a` to `b` (x, z), ends included."""
    a, b = Vector(a), Vector(b)
    n = max(1, math.ceil((b - a).length / step))
    return [a.lerp(b, i / n) for i in range(n + 1)]


def modifier(o, kind, **props):
    select_only(o)
    m = o.modifiers.new(kind, kind)
    for k, v in props.items():
        setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=m.name)


def rough(o, amount, scale, seed):
    off = Vector((seed * 3.7, seed * 1.9, seed * 6.1))
    o.data.update()
    for v in o.data.vertices:
        v.co += v.normal * amount * noise.noise(v.co * scale + off)


def solid(name, parts, voxel):
    """`parts` joined and remeshed into one closed shape (their union)."""
    o = join(name, parts)
    modifier(o, "REMESH", mode="VOXEL", voxel_size=voxel)
    return o


def hill():
    parts = []
    for i, (a, b, r, h) in enumerate(HALLS):
        if i == 0:
            a = (a[0], MOUTH_ROCK)
        for p in beads(a, b, 1.5):
            parts.append(blob((p.x, 0.0, p.y), r + WALL, h + ROOF, r + WALL))
            bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=r + WALL, depth=SKIRT, location=g(p.x, -SKIRT / 2, p.y))
            parts.append(bpy.context.active_object)
    o = solid("cave", parts, 0.6)
    rough(o, 0.9, 0.12, 21)
    rough(o, 0.35, 0.45, 22)
    return o


def hollow():
    """The halls: walls standing straight to WALK over the floor (so there is headroom where halls meet),
    domed over that, and reaching below the floor."""
    parts = []
    for a, b, r, h in HALLS:
        for p in beads(a, b, 0.8):
            parts.append(blob((p.x, WALK, p.y), r, h - WALK, r))
            bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=WALK + 2.5, location=g(p.x, (WALK - 2.5) / 2, p.y))
            parts.append(bpy.context.active_object)
    o = solid("hollow", parts, 0.35)
    rough(o, 0.22, 0.6, 23)
    return o


def carve(o, cutter):
    select_only(o)
    m = o.modifiers.new("Cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.object = cutter
    m.solver = "MANIFOLD"
    bpy.ops.object.modifier_apply(modifier="Cut")
    bpy.data.objects.remove(cutter)


def tidy(o, triangles):
    modifier(o, "DECIMATE", ratio=min(1.0, triangles / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons))))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-5)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    o.data.materials.clear()
    o.data.materials.append(ROCK)
    for f in o.data.polygons:
        f.material_index = 0
    wear(o, reach=1.2)
    return o


def wall_point(hall, angle, y, sink=0.15):
    """A point on chamber `hall`'s wall `y` up, round from +x by `angle`, sunk `sink` into the rock."""
    (x, z), _, r, h = HALLS[hall]
    across = r * math.sqrt(max(0.0, 1.0 - (max(0.0, y - WALK) / (h - WALK)) ** 2)) + sink
    return (x + math.cos(angle) * across, y, z + math.sin(angle) * across)


def hall_gap(x, z):
    """How far (x, z) lies outside every hall (m; 0 or less in one), as RegionFeatures.hall_gap."""
    gap = math.inf
    for a, b, r, _h in HALLS:
        a, b, p = Vector(a), Vector(b), Vector((x, z))
        ab = b - a
        t = 0.0 if ab.length_squared == 0 else max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        gap = min(gap, (p - a.lerp(b, t)).length - r)
    return gap


def veins():
    """Lumps of ore half sunk in the walls of the main chamber and the den."""
    out = []
    for i, (hall, angle, y, size) in enumerate([(1, 2.4, 1.6, 0.6), (1, 0.5, 2.6, 0.5), (1, -2.2, 1.1, 0.7), (1, 3.6, 3.2, 0.45),
                                                (3, 1.3, 1.4, 0.55), (3, -0.4, 2.2, 0.5), (1, -0.9, 0.7, 0.5)]):
        at = wall_point(hall, angle, y)
        # A spot another hall carved open has no wall left to hold a vein (cave_b's den passage).
        if hall_gap(at[0], at[2]) < -0.3:
            continue
        # Turned about its own centre, then set in the wall: turned after, it swung round the cave's origin.
        o = blob((0.0, 0.0, 0.0), size * 1.6, size * 0.5, size * 1.1, 10, 6)
        o.rotation_euler = (0.3 * i, 0.5 * i, angle)
        select_only(o)
        bpy.ops.object.transform_apply(rotation=True)
        o.location = g(*at)
        bpy.ops.object.transform_apply(location=True)
        rough(o, 0.12, 2.5, 30 + i)
        o.data.materials.append(VEIN)
        out.append(o)
    return out


def crystals():
    """Six-sided crystals glowing from the grotto's floor and walls, leaning out of the rock."""
    out = []
    cx, cz = HALLS[5][0]
    for i in range(14):
        a = i * 2.39996
        wall = i % 3 != 0
        d = (3.6 + 0.4 * (i % 2)) if wall else 1.2 + 0.25 * i
        base = (cx + math.cos(a) * d, -0.2 if not wall else 0.3 + 0.5 * (i % 4), cz + math.sin(a) * d)
        length = 0.8 + 0.35 * ((i * 7) % 5)
        lean = Vector((-math.cos(a), 1.4, -math.sin(a))).normalized() if wall else Vector((math.cos(a) * 0.3, 1.0, math.sin(a) * 0.3)).normalized()
        tip = Vector(base) + lean * length
        mid = Vector(base) + lean * length * 0.78
        r = 0.12 + 0.05 * (i % 3)
        out.append(cyl(base, tuple(mid), r, CRYSTAL, verts=6))
        out.append(cyl(tuple(mid), tuple(tip), r, CRYSTAL, verts=6, top=0.01))
    return out


def bones():
    """The den's litter: curved ribs standing out of the ground and a scatter of long bones."""
    out = []
    cx, cz = HALLS[3][0]
    for i in range(5):
        x = cx - 1.2 + i * 0.55
        for side in (-1, 1):
            pts = [(x, -0.1, cz + side * 0.2), (x + 0.05, 0.55, cz + side * 0.55), (x + 0.1, 0.95, cz + side * 0.35)]
            out.append(cyl(pts[0], pts[1], 0.05, BONE, verts=6))
            out.append(cyl(pts[1], pts[2], 0.045, BONE, verts=6, top=0.02))
    for i in range(6):
        a = i * 1.7
        p = (cx + 2.0 * math.cos(a), 0.06, cz + 2.0 * math.sin(a))
        q = (p[0] + 0.7 * math.cos(a + 1.2), 0.08, p[2] + 0.7 * math.sin(a + 1.2))
        out.append(cyl(p, q, 0.045, BONE, verts=6))
        out.append(blob(q, 0.09, 0.07, 0.09, 8, 5))
        out[-1].data.materials.append(BONE)
    return out


rock = hill()
carve(rock, hollow())
print("carved", len(rock.data.polygons), "faces", flush=True)
rough(rock, 0.1, 0.9, 24)
rock = tidy(rock, 14000)
made = [join("cave", [rock] + veins() + crystals() + bones())]
print("cave", sum(len(f.vertices) - 2 for f in made[0].data.polygons), "triangles")
if PREVIEW:
    preview(PREVIEW, made, 0.0, camera=(28.0, -46.0, 22.0), target=(0, 0, 0.0), lens=30)
export(OUT)
