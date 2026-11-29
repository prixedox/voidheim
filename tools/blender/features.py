# Builds the regions' signature places into godot/art/features.glb (v11 plan, task I6), each modelled in
# metres about its foot at y = 0, a little sunk below so it sits into slopes:
# - "geyser": a sinter mound stepped in pale terraces round a dark throat;
# - "fumarole": a small broken rock cone crusted yellow round its smoking vent;
# - "crystal": a cluster of tall six-sided crystals, glowing from within;
# - "cave": a hollow rock mound with a walk-in mouth, its inside a dark hall about 7 m across;
# - "meteorite": a lumpy, scorched iron rock with glowing seams, half buried.
# Painted in game by slot: "Rock", "Sinter", "Vent", "Sulphur", "Crystal", "Meteor", "Ember"; grime is baked
# into vertex colours.
# Run: blender -b -P tools/blender/features.py -- [--preview out.png] [--out path]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import cyl, export, join, link, material, preview, select_only, wear  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/features.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

ROCK = material("Rock", (0.4, 0.37, 0.35), 0.9)
SINTER = material("Sinter", (0.85, 0.72, 0.55), 0.8)
VENT = material("Vent", (0.06, 0.05, 0.05), 0.95)
SULPHUR = material("Sulphur", (0.85, 0.75, 0.15), 0.8)
CRYSTAL = material("Crystal", (0.35, 0.85, 0.95), 0.15, emit=(0.15, 0.6, 0.75))
METEOR = material("Meteor", (0.13, 0.11, 0.1), 0.6, 0.6)
EMBER = material("Ember", (1.0, 0.4, 0.1), 0.5, emit=(1.0, 0.35, 0.05))
SINK = 0.3


def column(name, radius, height, rings, segments, shape, mat):
    """A closed column of rings from below the ground to `height`, each pushed out to `shape(a, z)` ×
    `radius` (z runs 0 … 1 up the column), capped flat at both ends. Blender frame: z is up."""
    bm = bmesh.new()
    loops = []
    for i in range(rings + 1):
        t = i / rings
        z = -SINK + (height + SINK) * t
        loop = []
        for j in range(segments):
            a = math.tau * j / segments
            r = radius * shape(a, max(0.0, z / height))
            loop.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
        loops.append(loop)
    for i in range(rings):
        for j in range(segments):
            k = (j + 1) % segments
            bm.faces.new((loops[i][j], loops[i][k], loops[i + 1][k], loops[i + 1][j]))
    bm.faces.new(list(reversed(loops[0])))
    bm.faces.new(loops[-1])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new(name, mesh))
    o.data.materials.append(mat)
    return o


def rough(o, amount, scale, seed):
    off = Vector((seed * 3.7, seed * 1.9, seed * 6.1))
    o.data.update()
    for v in o.data.vertices:
        v.co += v.normal * amount * noise.noise(v.co * scale + off)


def modifier(o, kind, **props):
    select_only(o)
    m = o.modifiers.new(kind, kind)
    for k, v in props.items():
        setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=m.name)


def carve(o, cutter):
    """Takes `cutter` out of `o` and deletes the cutter."""
    select_only(o)
    m = o.modifiers.new("Cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.object = cutter
    m.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier="Cut")
    bpy.data.objects.remove(cutter)


def tidy(o, name, reach, triangles):
    modifier(o, "DECIMATE", ratio=min(1.0, triangles / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons))))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-5)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    wear(o, reach=reach)
    o.name = o.data.name = name
    return o


def geyser():
    def shape(a, z):
        terrace = 0.12 * (1.0 - min(1.0, ((z * 4.0) % 1.0) * 5.0))
        lumps = 1.0 + 0.12 * noise.noise(Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, z * 2.0)))
        return (1.0 - 0.75 * z ** 0.8) * lumps - terrace
    o = column("geyser", 2.4, 1.1, 30, 48, shape, SINTER)
    modifier(o, "REMESH", mode="VOXEL", voxel_size=0.08)
    rough(o, 0.05, 2.5, 3)
    throat = cyl((0, 0.7, 0), (0, 1.4, 0), 0.38, VENT, verts=16)
    carve(o, throat)
    o = tidy(o, "geyser", 0.3, 2200)
    pool = cyl((0, 0.68, 0), (0, 0.72, 0), 0.36, VENT, verts=16)
    return join("geyser", [o, pool])


def fumarole():
    def shape(a, z):
        lumps = 1.0 + 0.25 * noise.noise(Vector((math.cos(a) * 2.0, math.sin(a) * 2.0, z * 3.0 + 7.0)))
        return (1.0 - 0.6 * z) * lumps
    o = column("fumarole", 0.9, 1.3, 26, 32, shape, ROCK)
    modifier(o, "REMESH", mode="VOXEL", voxel_size=0.06)
    rough(o, 0.06, 3.0, 5)
    carve(o, cyl((0, 0.9, 0), (0, 1.6, 0), 0.2, VENT, verts=12))
    o = tidy(o, "fumarole", 0.15, 1200)
    crust = []
    for i in range(7):
        a = i / 7 * math.tau
        crust.append(cyl((math.cos(a) * 0.32, 1.2, math.sin(a) * 0.32), (math.cos(a) * 0.36, 1.28, math.sin(a) * 0.36), 0.12, SULPHUR, verts=6))
    return join("fumarole", [o] + crust)


def crystal():
    parts = []
    for i, (x, z, h, r, lean) in enumerate([(0, 0, 4.2, 0.45, 0.0), (0.9, 0.3, 2.8, 0.35, 0.25), (-0.7, 0.5, 3.1, 0.38, -0.2),
                                           (0.2, -0.9, 2.2, 0.3, 0.3), (-0.4, -0.6, 1.6, 0.26, -0.35), (1.1, -0.6, 1.3, 0.22, 0.4)]):
        tip = (x + lean * h * 0.35, h, z + lean * h * 0.2)
        body = cyl((x, -SINK, z), (x + lean * h * 0.25, h * 0.8, z + lean * h * 0.15), r, CRYSTAL, verts=6)
        point = cyl((x + lean * h * 0.25, h * 0.8, z + lean * h * 0.15), tip, r, CRYSTAL, verts=6, top=0.02)
        parts += [body, point]
    base = column("crystal_base", 1.6, 0.45, 8, 24, lambda a, z: (1.0 - 0.5 * z) * (1.0 + 0.2 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 1.0)))), ROCK)
    rough(base, 0.08, 2.0, 9)
    return join("crystal", parts + [base])


def cave():
    def shape(a, z):
        lumps = 1.0 + 0.14 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, z * 1.5 + 2.0)))
        return math.sqrt(max(0.0, 1.0 - z * z)) * 0.9 * lumps + 0.15
    o = column("cave", 10.0, 7.0, 36, 64, shape, ROCK)
    modifier(o, "REMESH", mode="VOXEL", voxel_size=0.35)
    rough(o, 0.4, 0.35, 11)
    # The hall inside, and the mouth facing +z in the game's frame (-y in Blender's).
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=(0, 0, 0.4))
    hall = bpy.context.active_object
    hall.scale = (6.6, 6.6, 4.6)
    # An arched mouth: a cylinder lying along the way in, its axis low so it opens like a tunnel.
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=3.0, depth=9.0, location=(0, -7.5, 0.8), rotation=(math.pi / 2, 0, 0))
    mouth = bpy.context.active_object
    mouth.scale = (1.0, 1.25, 1.0)
    carve(o, hall)
    carve(o, mouth)
    # Re-mesh after cutting so the cut edges break up like the rest of the rock.
    modifier(o, "REMESH", mode="VOXEL", voxel_size=0.3)
    rough(o, 0.25, 0.5, 12)
    return tidy(o, "cave", 0.6, 5200)


def meteorite():
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=1.4, location=(0, 0, 0.5))
    o = bpy.context.active_object
    o.scale = (1.2, 0.95, 0.8)
    select_only(o)
    bpy.ops.object.transform_apply(scale=True)
    rough(o, 0.35, 0.9, 13)
    rough(o, 0.08, 4.0, 14)
    o.data.materials.append(METEOR)
    o = tidy(o, "meteorite_rock", 0.2, 1600)
    seams = []
    for i in range(5):
        a = i / 5 * math.tau + 0.3
        seams.append(cyl((math.cos(a) * 0.6, 0.6 + 0.3 * math.sin(a * 2), math.sin(a) * 0.5), (math.cos(a) * 1.55, 0.7, math.sin(a) * 1.25), 0.07, EMBER, verts=6))
    return join("meteorite", [o] + seams)


models = [geyser(), fumarole(), crystal(), cave(), meteorite()]
for m in models:
    print(m.name, sum(len(f.vertices) - 2 for f in m.data.polygons), "triangles")
if PREVIEW:
    preview(PREVIEW, models, 12.0, camera=(10.0, -62.0, 16.0), target=(0, 0, 2.0), lens=35)
export(OUT)
