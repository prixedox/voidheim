# Builds the terrain landmarks into godot/art/landmarks.glb: big rock forms that break up the plains and let
# you steer by sight (v9 plan, task 15). Three shapes:
# - "mesa": a flat-topped butte, its walls stepped in strata bands, a skirt of scree at its foot;
# - "arch": a rock arch, two weathered legs joined by a span you can walk under;
# - "spire": a tall leaning pillar of stacked strata.
# Each is modelled about its foot at y = 0, unit-ish in size (a mesa 2 wide and 0.7 tall, an arch 1.3 wide
# and 0.7 tall, a spire 1 tall); the game scales them by tens of metres. A little reaches below y = 0 so
# they sit into slopes. Painted in game by the slot "Rock"; grime is baked into vertex colours.
# Run: blender -b -P tools/blender/landmarks.py -- [--preview out.png]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import export, link, material, preview, select_only, wear  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/landmarks.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

ROCK = material("Rock", (0.4, 0.37, 0.35), 0.9)
SINK = 0.06


def strata(z, bands, depth):
    """How far a wall steps in at height `z`: sharp ledges every 1/`bands`, each `depth` deep."""
    f = (z * bands) % 1.0
    return depth * (1.0 - min(1.0, f * 6.0))


def column(name, radius, height, rings, segments, shape):
    """A closed column: rings of `segments` points from below the ground to `height`, each pushed out to
    `shape(angle, z)` × `radius`, capped flat at both ends."""
    bm = bmesh.new()
    loops = []
    for i in range(rings + 1):
        z = -SINK + (height + SINK) * i / rings
        loop = []
        for j in range(segments):
            a = math.tau * j / segments
            r = radius * shape(a, z)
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
    o.data.materials.append(ROCK)
    return o


def rough(o, amount, scale, seed):
    """Pushes every vertex along its normal by noise, so faces read as broken rock."""
    off = Vector((seed * 3.7, seed * 1.9, seed * 6.1))
    o.data.update()
    for v in o.data.vertices:
        v.co += v.normal * amount * noise.noise(v.co * scale + off)


def remesh(o, voxel):
    select_only(o)
    r = o.modifiers.new("Remesh", "REMESH")
    r.mode = "VOXEL"
    r.voxel_size = voxel
    bpy.ops.object.modifier_apply(modifier="Remesh")


def decimate(o, triangles):
    select_only(o)
    d = o.modifiers.new("Decimate", "DECIMATE")
    d.ratio = min(1.0, triangles / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons)))
    bpy.ops.object.modifier_apply(modifier="Decimate")


def finish(o, name, reach):
    # Decimation can leave loose or collapsed vertices, which have no normal to bake wear along.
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


def mesa():
    def shape(a, z):
        lumps = 1.0 + 0.18 * noise.noise(Vector((math.cos(a) * 1.6, math.sin(a) * 1.6, z * 2.0)))
        # A scree slope at the foot, steep enough to read as rubble, not a brim.
        skirt = 0.22 * max(0.0, 1.0 - z / 0.3) ** 1.5
        return lumps - strata(z, 5.0, 0.08) + skirt
    o = column("mesa", 1.0, 0.7, 70, 96, shape)
    remesh(o, 0.025)
    rough(o, 0.025, 7.0, 1)
    decimate(o, 3200)
    return finish(o, "mesa", 0.12)


def spire():
    lean = Vector((0.12, 0.05, 0.0))

    def shape(a, z):
        taper = 1.0 - 0.55 * z
        lumps = 1.0 + 0.18 * noise.noise(Vector((math.cos(a) * 2.0, math.sin(a) * 2.0, z * 3.0 + 4.0)))
        skirt = 0.45 * max(0.0, 1.0 - z / 0.22) ** 1.5
        return taper * lumps - strata(z, 7.0, 0.07) + skirt
    o = column("spire", 0.17, 1.0, 80, 48, shape)
    for v in o.data.vertices:
        v.co += lean * max(0.0, v.co.z) ** 1.5
    remesh(o, 0.016)
    rough(o, 0.012, 12.0, 2)
    decimate(o, 2200)
    return finish(o, "spire", 0.06)


def arch():
    # A half torus standing on the ground, its legs swelling toward their feet.
    bpy.ops.mesh.primitive_torus_add(major_radius=0.55, minor_radius=0.13, major_segments=72, minor_segments=24,
                                     rotation=(math.pi / 2, 0, 0))
    o = bpy.context.active_object
    select_only(o)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -SINK - 0.1),
                           plane_no=(0, 0, -1), clear_outer=True)
    for v in bm.verts:
        # Feet flare out; the span thins a little at its crown.
        foot = max(0.0, 1.0 - (v.co.z + SINK) / 0.35) ** 2
        centre = Vector((0.55 * (1 if v.co.x > 0 else -1), 0.0, v.co.z)) if v.co.z < 0.1 else None
        if centre is not None:
            v.co += (v.co - centre) * foot * 1.2
        crown = max(0.0, v.co.z - 0.45) / 0.25
        v.co.z -= 0.04 * crown
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    bm.to_mesh(o.data)
    bm.free()
    o.data.materials.append(ROCK)
    remesh(o, 0.016)
    rough(o, 0.02, 9.0, 3)
    decimate(o, 2600)
    return finish(o, "arch", 0.08)


build = [mesa(), arch(), spire()]
for o in build:
    top = max(v.co.z for v in o.data.vertices)
    out = max(Vector((v.co.x, v.co.y)).length for v in o.data.vertices)
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles, %.2f tall, %.2f round" % (top, out))

if PREVIEW:
    preview(PREVIEW, build, 2.8, camera=(0.0, -7.5, 2.2), target=(0, 0, 0.35), lens=35)
export(OUT)
