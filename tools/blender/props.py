# Builds each world's own ground scatter into godot/art/props.glb (v12, world looks), placed by
# game/world_props.gd square by square round the player:
# - Outhold: "basalt_stack", a knot of six-sided basalt columns;
# - Cinder: "obsidian_spire", a black glassy spike with shards at its foot, and "lava_vent", a low cone
#   with a glowing throat;
# - Rime: "ice_spike", a splay of blue ice blades, and "snowdrift", a long wind-combed heap of snow;
# - Verdance: "glow_caps", a ring of small mushrooms with glowing caps, and "coral_fungus", an orange fan
#   of branching fungus;
# - the Shard Belt: "shard_crystal", a splay of grey-violet crystal, and two drifting pieces that hang in the
#   air overhead, "debris_rock" and "debris_plate" (a bent Holder hull plate).
# Each is about unit-sized about its foot at y = 0 (a little below, so it sits into a slope); the game scales
# it. Materials carry their own colour (and glow), so the game uses them as they come.
# Run: blender -b -P tools/blender/props.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import export, join, link, material, preview, select_only  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/props.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

BASALT = material("Basalt", (0.13, 0.12, 0.12), 0.8)
OBSIDIAN = material("Obsidian", (0.03, 0.025, 0.035), 0.12, 0.25)
LAVA = material("Lava", (1.0, 0.3, 0.05), 0.6, emit=(1.0, 0.32, 0.04))
CINDER_ROCK = material("CinderRock", (0.2, 0.1, 0.08), 0.9)
ICE = material("Ice", (0.62, 0.82, 1.0), 0.05, emit=(0.05, 0.12, 0.2))
SNOW = material("Snow", (0.9, 0.93, 1.0), 0.75)
STALK = material("Stalk", (0.78, 0.74, 0.66), 0.7)
GLOW_CAP = material("GlowCap", (0.2, 0.9, 0.8), 0.4, emit=(0.1, 0.8, 0.7))
FUNGUS = material("Fungus", (0.95, 0.45, 0.12), 0.6)
SHARD = material("Shard", (0.55, 0.5, 0.75), 0.1, 0.1, emit=(0.08, 0.05, 0.16))
DEBRIS = material("Debris", (0.33, 0.32, 0.34), 0.85)
HULL = material("Hull", (0.42, 0.44, 0.46), 0.45, 0.7)

FOOT = -0.1


def mesh_object(name, bm, mat, smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new(name, mesh))
    o.data.materials.append(mat)
    select_only(o)
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    return o


def blade(base, tip, r, sides, mat, rng, name="blade"):
    """A tapered `sides`-sided blade from Blender point `base` to `tip`, `r` round at its foot."""
    bm = bmesh.new()
    axis = (Vector(tip) - Vector(base))
    length = axis.length
    rot = axis.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=sides, radius1=r, radius2=r * 0.04, depth=length)
    for v in bm.verts:
        v.co.x *= 1.0 + rng.uniform(-0.2, 0.2)
        v.co.z += length / 2
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(base)) @ rot, verts=bm.verts)
    return mesh_object(name, bm, mat)


def lump(name, radius, squash, rough, mat, seed, stretch=1.0, smooth=True, subdivisions=3):
    """A lumpy stone `radius` round, `squash` as tall as wide, pushed in and out by noise `rough` deep."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    off = Vector((seed * 1.7, seed * 0.3, seed * 2.1))
    for v in bm.verts:
        n = v.co.normalized()
        push = 1.0 + rough * noise.noise(n * 1.8 + off) + rough * 0.4 * noise.noise(n * 5.0 + off)
        v.co = Vector((n.x * radius * stretch * push, n.y * radius * push, n.z * radius * squash * push))
    return mesh_object(name, bm, mat, smooth)


def foot(o, z=FOOT):
    """Sets `o` so its lowest point is at `z`."""
    low = min(v.co.z for v in o.data.vertices)
    for v in o.data.vertices:
        v.co.z += z - low
    return o


def basalt_stack():
    rng = random.Random(11)
    parts = []
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = 0.0 if i == 0 else rng.uniform(0.22, 0.42)
        h = rng.uniform(0.6, 1.7) * (1.3 if i == 0 else 1.0)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.17, radius2=0.17, depth=h)
        # A slanted top, as a broken column has.
        for v in bm.verts:
            if v.co.z > 0:
                v.co.z += 0.08 * v.co.x / 0.17 * rng.uniform(-1, 1)
        bmesh.ops.transform(bm, matrix=Matrix.Translation((math.cos(a) * d, math.sin(a) * d, h / 2 + FOOT)), verts=bm.verts)
        parts.append(mesh_object("col", bm, BASALT))
    return join("basalt_stack", parts)


def obsidian_spire():
    rng = random.Random(23)
    parts = [blade((0, 0, FOOT), (0.12, 0.05, 2.6), 0.42, 5, OBSIDIAN, rng)]
    for i in range(5):
        a = i / 5 * math.tau + rng.uniform(-0.4, 0.4)
        d = rng.uniform(0.35, 0.6)
        base = (math.cos(a) * d, math.sin(a) * d, FOOT)
        lean = rng.uniform(0.25, 0.5)
        tip = (base[0] * (1 + lean), base[1] * (1 + lean), rng.uniform(0.35, 0.9))
        parts.append(blade(base, tip, rng.uniform(0.07, 0.13), 4, OBSIDIAN, rng))
    return join("obsidian_spire", parts)


def lava_vent():
    bm = bmesh.new()
    # A low cone with a crater: rings out from the throat, the top folded down into it.
    rings = [(0.22, 0.18), (0.32, 0.42), (0.6, 0.3), (0.95, 0.1), (1.15, FOOT)]
    segs = 24
    verts = []
    for r, z in rings:
        ring = []
        for s in range(segs):
            a = s / segs * math.tau
            wob = 1.0 + 0.12 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, r * 3)))
            ring.append(bm.verts.new((math.cos(a) * r * wob, math.sin(a) * r * wob, z)))
        verts.append(ring)
    for k in range(len(verts) - 1):
        for s in range(segs):
            bm.faces.new((verts[k][s], verts[k][(s + 1) % segs], verts[k + 1][(s + 1) % segs], verts[k + 1][s]))
    cone = mesh_object("vent_cone", bm, CINDER_ROCK, smooth=True)
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=segs, radius=0.24)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0, 0.2)), verts=bm.verts)
    throat = mesh_object("vent_throat", bm, LAVA, smooth=True)
    return join("lava_vent", [cone, throat])


def ice_spike():
    rng = random.Random(37)
    parts = []
    for i in range(6):
        a = i / 6 * math.tau + rng.uniform(-0.3, 0.3)
        d = 0.0 if i == 0 else rng.uniform(0.1, 0.3)
        lean = 0.15 if i == 0 else rng.uniform(0.3, 0.7)
        h = rng.uniform(0.9, 1.9) * (1.3 if i == 0 else 1.0)
        base = (math.cos(a) * d, math.sin(a) * d, FOOT)
        tip = (math.cos(a) * (d + lean * h), math.sin(a) * (d + lean * h), h)
        parts.append(blade(base, tip, rng.uniform(0.09, 0.16), 5, ICE, rng))
    return join("ice_spike", parts)


def snowdrift():
    o = lump("snowdrift", 0.9, 0.28, 0.18, SNOW, 3, stretch=1.9)
    # Wind-combed: the lee side long and low, the windward side steep.
    for v in o.data.vertices:
        if v.co.z < 0:
            v.co.z *= 0.2
        if v.co.x > 0:
            v.co.z *= 1.0 - 0.35 * min(1.0, v.co.x / 1.6)
    return foot(o)


def mushroom(at, height, cap, lean, rng):
    x, y = at
    tip = (x + lean[0], y + lean[1], height)
    stalk_bm = bmesh.new()
    axis = Vector(tip) - Vector((x, y, FOOT))
    bmesh.ops.create_cone(stalk_bm, cap_ends=True, segments=8, radius1=cap * 0.28, radius2=cap * 0.18, depth=axis.length)
    for v in stalk_bm.verts:
        v.co.z += axis.length / 2
    bmesh.ops.transform(stalk_bm, matrix=Matrix.Translation((x, y, FOOT)) @ axis.to_track_quat("Z", "Y").to_matrix().to_4x4(), verts=stalk_bm.verts)
    stalk = mesh_object("stalk", stalk_bm, STALK, smooth=True)
    cap_bm = bmesh.new()
    bmesh.ops.create_uvsphere(cap_bm, u_segments=12, v_segments=6, radius=cap)
    for v in cap_bm.verts:
        v.co.z = max(v.co.z, -cap * 0.15) * 0.55
    bmesh.ops.transform(cap_bm, matrix=Matrix.Translation(tip), verts=cap_bm.verts)
    top = mesh_object("cap", cap_bm, GLOW_CAP, smooth=True)
    return [stalk, top]


def glow_caps():
    rng = random.Random(41)
    parts = mushroom((0, 0), 0.75, 0.32, (0.05, 0.0), rng)
    for i in range(6):
        a = i / 6 * math.tau + rng.uniform(-0.4, 0.4)
        d = rng.uniform(0.3, 0.6)
        h = rng.uniform(0.2, 0.5)
        parts += mushroom((math.cos(a) * d, math.sin(a) * d), h, rng.uniform(0.09, 0.18), (math.cos(a) * 0.06, math.sin(a) * 0.06), rng)
    return join("glow_caps", parts)


def coral_fungus():
    rng = random.Random(53)
    parts = []

    def branch(base, direction, length, r, depth):
        tip = Vector(base) + Vector(direction).normalized() * length
        parts.append(blade(tuple(base), tuple(tip), r, 6, FUNGUS, rng, "fork"))
        if depth == 0:
            return
        for k in range(2):
            d = Vector(direction).normalized()
            side = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized() * 0.6
            branch(Vector(base) + (tip - Vector(base)) * 0.7, d + side + Vector((0, 0, 0.3)), length * 0.62, r * 0.6, depth - 1)

    for i in range(3):
        a = i / 3 * math.tau
        branch((0, 0, FOOT), (math.cos(a) * 0.35, math.sin(a) * 0.35, 1.0), 0.75, 0.09, 2)
    return join("coral_fungus", parts)


def shard_crystal():
    rng = random.Random(61)
    parts = []
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = 0.0 if i == 0 else rng.uniform(0.08, 0.25)
        lean = 0.1 if i == 0 else rng.uniform(0.35, 0.8)
        h = rng.uniform(0.5, 1.3) * (1.5 if i == 0 else 1.0)
        base = (math.cos(a) * d, math.sin(a) * d, FOOT)
        tip = (math.cos(a) * (d + lean * h), math.sin(a) * (d + lean * h), h)
        parts.append(blade(base, tip, rng.uniform(0.08, 0.15), 6, SHARD, rng))
    return join("shard_crystal", parts)


def debris_rock():
    o = lump("debris_rock", 0.5, 0.75, 0.32, DEBRIS, 9, stretch=1.3, smooth=False, subdivisions=2)
    return o


def debris_plate():
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=6, y_segments=4, size=0.6)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.06)
    # Bent and torn: curled at one end, ragged at the other.
    for v in bm.verts:
        v.co.z += 0.18 * (v.co.x / 0.6) ** 2 + 0.05 * noise.noise(v.co * 4.0)
        if v.co.x < -0.45:
            v.co.y *= 0.7 + 0.3 * noise.noise(v.co * 6.0)
    o = mesh_object("debris_plate", bm, HULL)
    return o


build = [basalt_stack(), obsidian_spire(), foot(lava_vent()), ice_spike(), snowdrift(), glow_caps(), coral_fungus(),
         shard_crystal(), debris_rock(), debris_plate()]
for o in build:
    top = max(v.co.z for v in o.data.vertices)
    out = max(Vector((v.co.x, v.co.y)).length for v in o.data.vertices)
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles, %.2f m tall, %.2f m round" % (top, out))

if PREVIEW:
    preview(PREVIEW, build, 2.6, camera=(0.0, -16.0, 4.0), target=(0, 0, 0.6), lens=35)
export(OUT)
