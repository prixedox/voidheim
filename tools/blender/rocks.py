# Builds the resource nodes' rocks into godot/art/rocks.glb, after the art prompts' "boulder", "ore_deposit"
# and "crystal_cluster" (docs/art-reference-prompts.md; no concept renders yet). Four shapes, which
# node_look.gd gives the twelve node kinds:
# - "boulder": a big rounded stone, chiselled flat in places and split by cracks;
# - "outcrop": a taller, more angular stone run through with ore veins, ore nuggets bulging out of it;
# - "cluster": a low stone with thick six-sided crystals growing out of it, splayed;
# - "mound": a low heap of sand, rippled by the wind.
# Each is unit-sized about its foot at y = 0 (a little of it below, as the game sinks nodes into the ground),
# about 0.65 m round and 0.5 to 1.2 m tall; the game scales it by the node's size. Painted in game by slot:
# "Rock", "Vein" and "Crystal"; grime and scuffs are baked into vertex colours for the surface shader.
# Run: blender -b -P tools/blender/rocks.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import carved, export, g, join, link, material, preview, select_only, wear  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/rocks.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

ROCK = material("Rock", (0.36, 0.35, 0.37), 0.85)
VEIN = material("Vein", (0.62, 0.3, 0.12), 0.6, 0.3)
CRYSTAL = material("Crystal", (0.6, 0.85, 1.0), 0.1, emit=(0.2, 0.4, 0.5))

FOOT = -0.12  # how far below y = 0 a rock reaches, so it sits into a slope


def blob(seed, radius, height, lumps, cuts, flare=0.0, subdivisions=2):
    """A stone: a sphere `radius` round and `height` tall pushed in and out by noise `lumps` deep, its foot cut
    flat at FOOT and chiselled by `cuts` planes [(normal, how far out along it)], game frame; `flare` widens it
    toward its foot, so it stands on the ground rather than balancing on it."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    off = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    for v in bm.verts:
        n = v.co.normalized()
        push = 1.0 + lumps * (noise.noise(n * 1.3 + off) + 0.5 * noise.noise(n * 3.1 + off))
        wide = radius * push * (1.0 + flare * (0.5 - 0.5 * n.z))
        v.co = Vector((n.x * wide, n.y * wide, (n.z * 0.5 + 0.5) * height * push + FOOT * 0.5))
    for normal, at in [((0, -1, 0), -FOOT)] + list(cuts):
        normal = Vector(g(*normal)).normalized()
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        out = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=normal * at, plane_no=normal, clear_outer=True)
        edges = [e for e in out["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        bmesh.ops.holes_fill(bm, edges=edges)
    mesh = bpy.data.meshes.new("Stone")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Stone", mesh))
    o.data.materials.append(ROCK)
    return o


def remesh(o, voxel=0.028):
    """Even triangles all over, edges softened a little, so cracks and veins have vertices to work with."""
    select_only(o)
    r = o.modifiers.new("Remesh", "REMESH")
    r.mode = "VOXEL"
    r.voxel_size = voxel
    bpy.ops.object.modifier_apply(modifier="Remesh")
    return o


def crack(o, seed, origin, normal, width, depth, length):
    """Splits `o` along the plane through game point `origin` square to `normal`: a groove `width` across and
    `depth` deep, fading out `length` from `origin` (raggedly)."""
    origin, normal = Vector(g(*origin)), Vector(g(*normal)).normalized()
    off = Vector((seed * 2.3, seed * 9.1, seed * 4.4))
    for v in o.data.vertices:
        # The crack wanders a little, so it reads as a split, not a cut.
        d = abs((v.co - origin).dot(normal) + 0.03 * noise.noise(v.co * 6.0 + off))
        if d >= width:
            continue
        along = (v.co - origin - normal * (v.co - origin).dot(normal)).length
        fade = max(0.0, 1.0 - along / (length * (1.0 + 0.3 * noise.noise(v.co * 2.0 + off))))
        v.co -= v.normal * depth * (1.0 - d / width) ** 2 * min(1.0, fade * 3.0)


def decimate(o, triangles):
    select_only(o)
    d = o.modifiers.new("Decimate", "DECIMATE")
    d.ratio = min(1.0, triangles / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons)))
    bpy.ops.object.modifier_apply(modifier="Decimate")
    return o


def finish_rock(o, name):
    """Shaded flat across its chiselled edges and smooth over its curves, worn, and named."""
    select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    wear(o, reach=0.15)
    o.name = o.data.name = name
    return o


def boulder():
    cuts = [((0.8, 0.45, 0.3), 0.62), ((-0.6, 0.6, -0.4), 0.66), ((0.1, 0.3, -1.0), 0.64), ((-0.9, 0.15, 0.5), 0.66)]
    o = remesh(blob(1, 0.66, 0.88, 0.12, cuts, flare=0.15))
    crack(o, 1, (0.1, 0.5, 0.2), (1.0, 0.15, -0.35), 0.045, 0.07, 0.55)
    crack(o, 2, (-0.25, 0.6, -0.1), (0.3, 0.1, 1.0), 0.035, 0.05, 0.35)
    return finish_rock(decimate(o, 1400), "boulder")


def outcrop():
    cuts = [((0.9, 0.3, 0.2), 0.45), ((-0.7, 0.45, -0.3), 0.5), ((0.2, 0.25, -1.0), 0.42), ((-0.4, 0.2, 1.0), 0.47),
            ((0.3, 1.0, 0.4), 1.0), ((-0.5, 1.0, -0.2), 1.02)]
    o = remesh(blob(3, 0.52, 1.25, 0.18, cuts, flare=0.5), 0.02)
    crack(o, 3, (0.3, 0.35, 0.0), (1.0, 0.2, 0.3), 0.035, 0.05, 0.5)
    # Veins: bands where a noise field crosses zero, painted with the ore on the fine mesh, before it's
    # thinned, so their edges stay clean.
    o.data.materials.append(VEIN)
    off = Vector((4.0, 1.0, 9.0))
    for p in o.data.polygons:
        c = p.center
        if abs(noise.noise(Vector((c.x * 1.4, c.y * 1.4, c.z * 0.9)) + off)) < 0.07:
            p.material_index = 1
    o = decimate(o, 1600)
    nuggets = []
    rng = random.Random(5)
    for k in range(7):
        a = rng.uniform(0, math.tau)
        y = rng.uniform(0.25, 0.95)
        nuggets.append(nugget(o, rng, (math.cos(a), y, math.sin(a)), 0.07 + 0.03 * rng.random()))
    o = join("outcrop", [o] + nuggets)
    return finish_rock(o, "outcrop")


def nugget(rock, rng, toward, r):
    """A lump of ore half sunk into `rock` where a ray in from `toward` (game, at its height) meets it."""
    start = Vector((toward[0] * 2.0, toward[1], toward[2] * 2.0))
    bpy.context.view_layer.update()
    hit, at, normal, _ = rock.ray_cast(Vector(g(*start)), Vector(g(-toward[0], 0, -toward[2])).normalized())
    assert hit, "no rock at %s" % (toward,)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    for v in bm.verts:
        v.co *= 1.0 + 0.35 * rng.uniform(-1, 1)
    bmesh.ops.translate(bm, verts=bm.verts, vec=at - normal * r * 0.35)
    mesh = bpy.data.meshes.new("Nugget")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Nugget", mesh))
    o.data.materials.append(VEIN)
    return carved(o, 0.01)


def prism(base, tip, r, rng):
    """A thick six-sided crystal from game point `base` (sunk in the rock) to a point at `tip`, its shoulder
    where the point starts a little under it, faces a little uneven."""
    base, tip = Vector(base), Vector(tip)
    axis = (tip - base).normalized()
    side = axis.orthogonal().normalized()
    other = axis.cross(side)
    shoulder = tip - axis * r * 1.6
    bm = bmesh.new()
    rings = []
    for at, k in ((base, 1.0), (shoulder, 0.96)):
        ring = []
        for i in range(6):
            a = math.tau * i / 6 + 0.2
            rr = r * k * (1.0 + 0.12 * rng.uniform(-1, 1) if i % 2 else 1.0)
            ring.append(bm.verts.new(g(*(at + (side * math.cos(a) + other * math.sin(a)) * rr))))
        rings.append(ring)
    point = bm.verts.new(g(*tip))
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        bm.faces.new((rings[1][i], rings[1][j], point))
    bm.faces.new(rings[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Prism")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Prism", mesh))
    o.data.materials.append(CRYSTAL)
    return carved(o, 0.012)


def cluster():
    cuts = [((0.7, 0.6, 0.2), 0.45), ((-0.5, 0.7, -0.5), 0.45), ((0.0, 1.0, 0.0), 0.45)]
    o = remesh(blob(5, 0.64, 0.62, 0.15, cuts))
    o = decimate(o, 900)
    rng = random.Random(9)
    # One big crystal leaning up out of the middle, the rest splayed round it, shorter toward the edge.
    crystals = [prism((0.0, 0.1, 0.0), (0.12, 1.22, -0.06), 0.15, rng)]
    for k in range(6):
        a = math.tau * k / 6 + rng.uniform(-0.3, 0.3)
        out = rng.uniform(0.18, 0.32)
        base = (math.cos(a) * out, 0.2, math.sin(a) * out)
        lean = rng.uniform(0.5, 0.9)
        h = rng.uniform(0.45, 0.8)
        tip = (base[0] + math.cos(a) * lean * h, base[1] + h, base[2] + math.sin(a) * lean * h)
        crystals.append(prism(base, tip, rng.uniform(0.07, 0.11), rng))
    return finish_rock(join("cluster", [o] + crystals), "cluster")


def mound():
    """A low sand heap, wind ripples running across it."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        n = v.co.normalized()
        push = 1.0 + 0.1 * noise.noise(n * 1.5 + Vector((3, 3, 3)))
        x, z, y = n.x * 0.72 * push, n.y * 0.72 * push, max(n.z, -0.2) * 0.5 * push
        y += 0.012 * math.sin((x * 0.8 + z * 0.6) * 38.0) * max(0.0, n.z)
        v.co = Vector((x, z, y + 0.06))
    mesh = bpy.data.meshes.new("Mound")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Mound", mesh))
    o.data.materials.append(ROCK)
    select_only(o)
    bpy.ops.object.shade_smooth()
    o = decimate(o, 1000)
    bpy.ops.object.shade_smooth()
    wear(o, reach=0.1)
    o.name = o.data.name = "mound"
    return o


build = [boulder(), outcrop(), cluster(), mound()]
for o in build:
    top = max(v.co.z for v in o.data.vertices)
    out = max(Vector((v.co.x, v.co.y)).length for v in o.data.vertices)
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles, %.2f m tall, %.2f m round" % (top, out))
    # The game's collision is a sphere 0.75 round about 0.35 up, at unit size.
    assert top < 1.3 and out < 0.85, "%s outgrows its collision" % o.name

if PREVIEW:
    preview(PREVIEW, build, 1.8, camera=(1.0, -7.5, 3.0), target=(0, 0, 0.45), lens=35)
export(OUT)
