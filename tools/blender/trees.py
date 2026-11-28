# Builds the trees into godot/art/trees.glb, after the art prompts' "alien_tree" (docs/art-reference-prompts.md;
# no concept render yet):
# - "alien_tree": a thick trunk twisting up and forking into three limbs under one lumpy, rounded canopy;
# - "conifer": a twisted, ridged trunk under five drooping tiers with scalloped edges, narrowing to a point.
# Each stands on its root at y = 0 (game frame), about 7 m tall at unit scale; vegetation.gd's trunk colliders
# match their trunks (the conifer's 0.4 m round at the foot, the alien tree's 0.64 m). They are painted by
# vertex colour, which the game's plant shader reads: bark darker at the foot, leaves dark underneath and deep in the crown, light
# where they face the sky. The game sways them by height, so nothing hangs below its root.
# Run: blender -b -P tools/blender/trees.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import export, g, join, link, material, preview, select_only  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/trees.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

# The game paints with its own shader; this only shows the colours in previews.
PLANT = material("Plant", (1, 1, 1), 0.85)
PLANT.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, 1, 1, 1)
attr = PLANT.node_tree.nodes.new("ShaderNodeVertexColor")
attr.layer_name = "Color"
PLANT.node_tree.links.new(attr.outputs["Color"], PLANT.node_tree.nodes["Principled BSDF"].inputs["Base Color"])

# The old hand-coded trees' colours, which the plant shader is tuned for.
BARK = ((0.22, 0.15, 0.12), (0.36, 0.26, 0.2))
LEAF = ((0.08, 0.2, 0.1), (0.3, 0.48, 0.2))
NEEDLE = ((0.05, 0.18, 0.11), (0.2, 0.42, 0.22))


def mix(a, b, t):
    t = min(1.0, max(0.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def obj(bm, name):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new(name, mesh))
    o.data.materials.append(PLANT)
    return o


def tube(path, radii, twist, ridges, rng):
    """A trunk or limb through game points `path` [xyz], `radii` round at each, its cross-section ridged in
    `ridges` lobes and turned `twist` radians from end to end, so the bark reads as twisted."""
    bm = bmesh.new()
    pts = [Vector(p) for p in path]
    n = 2 * ridges
    rings = []
    side = Vector((1, 0, 0))
    for i, (p, r) in enumerate(zip(pts, radii)):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (side - side.dot(t) * t).normalized()
        v = t.cross(u)
        turn = twist * i / (len(pts) - 1)
        ring = []
        for k in range(n):
            a = math.tau * k / n + turn
            rr = r * (1.0 if k % 2 == 0 else 0.82) * (1.0 + 0.05 * rng.uniform(-1, 1))
            ring.append(bm.verts.new(g(*(p + (u * math.cos(a) + v * math.sin(a)) * rr))))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(bm, "Bark")


def paint(o, colour):
    """Vertex colours from `colour(point, normal)` (game frame)."""
    me = o.data
    colors = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, v in enumerate(me.vertices):
        p, nrm = Vector((v.co.x, v.co.z, -v.co.y)), Vector((v.normal.x, v.normal.z, -v.normal.y))
        colors.data[i].color = (*colour(p, nrm), 1.0)
    me.color_attributes.active_color = colors
    return o


def bark(top):
    return lambda p, n: mix(*BARK, p.y / top)


def thin(o, triangles):
    select_only(o)
    d = o.modifiers.new("Decimate", "DECIMATE")
    d.ratio = min(1.0, triangles / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons)))
    bpy.ops.object.modifier_apply(modifier="Decimate")
    return o


def alien_tree():
    rng = random.Random(41)
    # The trunk leans, kinks and twists up to the fork.
    trunk = [(0.0, -0.2, 0.0), (0.05, 0.8, 0.02), (0.18, 1.8, -0.05), (0.12, 2.7, 0.1), (0.25, 3.4, 0.05)]
    parts = [paint(tube(trunk, (0.64, 0.52, 0.44, 0.4, 0.38), 2.6, 5, rng), bark(6.0))]
    fork = Vector(trunk[-1])
    blobs = [(Vector((0.3, 5.6, 0.0)), 1.7)]
    for k in range(3):
        a = math.tau * k / 3 + 0.4
        out = Vector((math.cos(a), 0, math.sin(a)))
        end = fork + out * 1.5 + Vector((0, 1.6, 0))
        mid = fork + out * 0.5 + Vector((0, 1.0, 0))
        parts.append(paint(tube([fork - Vector((0, 0.3, 0)), mid, end], (0.32, 0.25, 0.17), 1.2, 4, rng), bark(6.0)))
        blobs.append((end + out * 0.4 + Vector((0, 0.5, 0)), 1.25 + 0.2 * rng.random()))
    # The crown: lumpy balls merged into one rounded canopy.
    bm = bmesh.new()
    for c, r in blobs:
        ball = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)["verts"]
        for v in ball:
            nrm = v.co.normalized()
            v.co = Vector(g(*c)) + Vector((v.co.x, v.co.y, v.co.z * 0.9)) * (1.0 + 0.14 * noise.noise(nrm * 2.2 + Vector(g(*c))))
    crown = obj(bm, "Crown")
    select_only(crown)
    r = crown.modifiers.new("Remesh", "REMESH")
    r.mode, r.voxel_size = "VOXEL", 0.12
    bpy.ops.object.modifier_apply(modifier="Remesh")
    thin(crown, 520)
    centre = Vector((0.3, 5.4, 0.0))
    paint(crown, lambda p, n: mix(*LEAF, 0.5 + 0.45 * n.y + 0.25 * ((p - centre).length - 1.8)))
    o = join("alien_tree", parts + [crown])
    bpy.ops.object.shade_smooth()
    return o


def conifer():
    rng = random.Random(7)
    trunk = [(0.0, -0.2, 0.0), (0.04, 2.0, 0.0), (0.0, 4.5, 0.03), (0.02, 7.4, 0.0)]
    parts = [paint(tube(trunk, (0.42, 0.3, 0.17, 0.06), 1.2, 4, rng), bark(7.5))]
    # Tiers: skirts drooping from a narrow collar to a scalloped rim, smaller toward the top.
    for k in range(5):
        y = 2.5 + k * 1.1
        rim = 2.25 - k * 0.36
        drop = 1.25 - k * 0.1
        lobes, steps = 7, 14
        turn = k * 0.6
        bm = bmesh.new()
        rings = []
        for out, down in ((0.06, -0.25), (0.45, 0.2), (0.85, 0.65), (1.0, 1.0)):
            ring = []
            for s in range(steps):
                a = math.tau * s / steps + turn
                scallop = 1.0 + (0.1 * math.cos(lobes * (a - turn)) if out > 0.5 else 0.0)
                rr = rim * out * scallop
                ring.append(bm.verts.new(g(math.cos(a) * rr, y - drop * down + (0.15 * math.cos(lobes * (a - turn)) if out == 1.0 else 0.0),
                                           math.sin(a) * rr)))
            rings.append(ring)
        # Its underside, back up to the collar, so it reads solid from below.
        under = [bm.verts.new(g(math.cos(math.tau * s / steps + turn) * rim * 0.3, y - drop * 0.55, math.sin(math.tau * s / steps + turn) * rim * 0.3))
                 for s in range(steps)]
        rings.append(under)
        tip = bm.verts.new(g(0, y + 0.3, 0))
        for s in range(steps):
            j = (s + 1) % steps
            bm.faces.new((tip, rings[0][j], rings[0][s]))
            for r0, r1 in zip(rings, rings[1:]):
                bm.faces.new((r0[s], r0[j], r1[j], r1[s]))
        bm.faces.new(under)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        tier = obj(bm, "Tier")
        paint(tier, lambda p, n, y=y, rim=rim: mix(*NEEDLE, 0.35 + 0.5 * n.y + 0.35 * Vector((p.x, 0, p.z)).length / rim))
        parts.append(tier)
    o = join("conifer", parts)
    select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    return o


CAP = ((0.28, 0.1, 0.32), (0.75, 0.45, 0.62))
STALK = ((0.55, 0.5, 0.42), (0.82, 0.78, 0.68))
GLOW_BULB = ((0.2, 0.55, 0.45), (0.55, 1.0, 0.8))


def giant_mushroom():
    """Verdance's forest tree: a pale, ridged stalk leaning up 6 m to a broad violet cap, its underside
    darker gills, spotted paler on top."""
    rng = random.Random(77)
    stalk = [(0.0, -0.2, 0.0), (0.1, 1.5, 0.05), (0.25, 3.2, -0.05), (0.3, 4.8, 0.08), (0.28, 5.6, 0.05)]
    parts = [paint(tube(stalk, (0.75, 0.55, 0.48, 0.46, 0.5), 0.8, 7, rng), lambda p, n: mix(*STALK, p.y / 6.0))]
    bm = bmesh.new()
    rings, n = [], 24
    profile = [(0.0, 6.9), (1.2, 6.8), (2.2, 6.45), (2.9, 5.9), (3.1, 5.55), (2.6, 5.5), (1.4, 5.62), (0.45, 5.7)]
    for r, y in profile:
        ring = []
        for k in range(n):
            a = math.tau * k / n
            wob = 1.0 + 0.06 * math.sin(a * 5 + r)
            ring.append(bm.verts.new(g(0.28 + math.cos(a) * r * wob, y, 0.05 + math.sin(a) * r * wob)))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    cap = obj(bm, "Cap")
    centre = Vector((0.28, 6.0, 0.05))

    def cap_colour(p, nrm):
        if nrm.y < -0.2:
            return mix(*CAP, 0.05)
        spot = 0.5 + 0.5 * math.sin(p.x * 3.1) * math.cos(p.z * 2.7)
        return mix(*CAP, 0.45 + 0.4 * nrm.y + (0.35 if spot > 0.92 else 0.0))
    paint(cap, cap_colour)
    o = join("giant_mushroom", parts + [cap])
    bpy.ops.object.shade_smooth()
    return o


def spore_stalk():
    """A cluster of three tall thin stalks, each crowned with a glowing bulb, for Verdance's undergrowth."""
    rng = random.Random(5)
    parts = []
    for k, (x, z, h) in enumerate(((0.0, 0.0, 3.2), (0.6, 0.3, 2.4), (-0.4, 0.5, 2.0))):
        path = [(x, -0.1, z), (x + 0.1, h * 0.5, z - 0.05), (x + 0.2, h, z + 0.05)]
        parts.append(paint(tube(path, (0.12, 0.09, 0.07), 0.5, 4, rng), lambda p, n: mix(*STALK, p.y / 3.0)))
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.28 if k == 0 else 0.2)
        bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(g(x + 0.2, h + 0.15, z + 0.05)))
        bulb = obj(bm, "Bulb")
        paint(bulb, lambda p, n: mix(*GLOW_BULB, 0.5 + 0.5 * n.y))
        parts.append(bulb)
    o = join("spore_stalk", parts)
    bpy.ops.object.shade_smooth()
    return o


build = [alien_tree(), conifer(), giant_mushroom(), spore_stalk()]
for o in build:
    top = max(v.co.z for v in o.data.vertices)
    low = min(v.co.z for v in o.data.vertices)
    tris = sum(len(f.vertices) - 2 for f in o.data.polygons)
    print(o.name, tris, "triangles, %.2f m tall" % top)
    # Thousands are instanced at once.
    assert tris < 1000, "%s is too heavy to scatter by the thousand" % o.name
    assert low > -0.25, "%s hangs below its root" % o.name

if PREVIEW:
    preview(PREVIEW, build, 6.0, camera=(3.0, -18.0, 5.0), target=(0, 0, 3.6), lens=35)
export(OUT)
