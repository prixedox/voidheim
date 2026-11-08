# Builds the pilot by hand after the concept renders (art_refs/concepts/player.jpeg and player_back.jpeg):
# a broad body in a bulky off-white hard suit over a charcoal undersuit — a chest plate lined in orange
# with a glowing screen, pauldrons and arm, thigh and shin plates rimmed in charcoal, ribbed undersuit at
# the flanks and elbows, big black knee pads, grey work boots with orange toe caps, a charcoal belt with
# pouches and a wrench, a teal wrist display, and a life-support pack with two banded tanks, coiled hoses
# and teal lights. The head is the generated model's (art_refs/models/player.glb), whose face no hand
# model matches. Rigs it with named bones (automatic weights for everything that bends, rigid weights for
# hard parts), animates it, and exports godot/art/pilot.glb.
# Run: blender -b -P tools/blender/pilot.py -- [--preview out_dir] [--pose Action:frame]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
from pilot_anim import SIDES, add_actions, export, make_rig, preview, show_action  # noqa: E402
from pilot_paint import paint_concept  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/pilot.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(3)


def material(name, color, rough, metal=0.0, emit=None, strength=1.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = strength
    return m


# "Shell" is the suit's off-white panelling: the game recolours it by the suit worn.
# Colours read off the concept render (linear).
SKIN = material("Skin", (0.42, 0.24, 0.16), 0.55)
SHELL = material("Shell", (0.62, 0.6, 0.54), 0.6)
UNDER = material("Under", (0.065, 0.066, 0.06), 0.75)
ORANGE = material("Orange", (0.5, 0.17, 0.04), 0.55)
TEAL = material("Teal", (0.1, 0.95, 0.8), 0.3, emit=(0.1, 0.95, 0.78), strength=3.0)
BOOT = material("Boot", (0.2, 0.2, 0.185), 0.7)
WEBBING = material("Webbing", (0.075, 0.076, 0.068), 0.8)
METAL = material("Metal", (0.62, 0.63, 0.64), 0.35, 0.9)
DARK = material("Dark", (0.035, 0.035, 0.032), 0.35, 0.2)
# The pack and its tanks are painted like the suit but keep their colour whatever suit is worn.
TANK = material("Tank", (0.6, 0.59, 0.53), 0.5)
CASE = material("Case", (0.28, 0.28, 0.26), 0.5, 0.3)


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_modifiers(o):
    select_only(o)
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)



# The skeleton the body grows from: name -> (position, girth across, girth front to back). Facing -y,
# z up, metres; a broad-shouldered, muscular build about 1.8 m tall.
POINTS = {
    "pelvis": ((0, 0.0, 0.93), 0.17, 0.125), "lower": ((0, 0.0, 1.0), 0.152, 0.112),
    "waist": ((0, 0.0, 1.07), 0.142, 0.106), "abs": ((0, -0.006, 1.14), 0.152, 0.114),
    "ribs": ((0, -0.01, 1.22), 0.178, 0.128), "chest": ((0, -0.016, 1.31), 0.2, 0.138),
    "upper": ((0, -0.004, 1.39), 0.19, 0.122), "trap": ((0, 0.008, 1.45), 0.125, 0.092),
    "neck": ((0, 0.008, 1.5), 0.063, 0.064), "neck_top": ((0, 0.004, 1.56), 0.054, 0.056),
}
LINKS = [("pelvis", "lower"), ("lower", "waist"), ("waist", "abs"), ("abs", "ribs"), ("ribs", "chest"),
         ("chest", "upper"), ("upper", "trap"), ("trap", "neck"), ("neck", "neck_top")]
for x, s in SIDES:
    POINTS.update({
        "delt." + s: ((0.215 * x, 0.0, 1.415), 0.076, 0.076), "delt2." + s: ((0.245 * x, 0.004, 1.35), 0.07, 0.07),
        "bicep." + s: ((0.268 * x, 0.012, 1.27), 0.063, 0.063), "lowbi." + s: ((0.284 * x, 0.016, 1.21), 0.05, 0.05),
        "elbow." + s: ((0.298 * x, 0.02, 1.16), 0.043, 0.043), "fore." + s: ((0.314 * x, 0.012, 1.1), 0.053, 0.053),
        "fore2." + s: ((0.334 * x, 0.005, 1.03), 0.043, 0.043), "wrist." + s: ((0.355 * x, 0.0, 0.96), 0.032, 0.032),
        "hip." + s: ((0.1 * x, 0.0, 0.9), 0.1, 0.1), "quad." + s: ((0.105 * x, -0.014, 0.78), 0.093, 0.093),
        "quad2." + s: ((0.108 * x, -0.01, 0.65), 0.073, 0.073), "knee." + s: ((0.108 * x, -0.01, 0.53), 0.056, 0.056),
        "calf." + s: ((0.11 * x, 0.022, 0.42), 0.066, 0.066), "calf2." + s: ((0.112 * x, 0.016, 0.32), 0.052, 0.052),
        "shin." + s: ((0.113 * x, 0.01, 0.22), 0.04, 0.04), "ankle." + s: ((0.115 * x, 0.015, 0.09), 0.042, 0.042),
        "ball." + s: ((0.115 * x, -0.085, 0.05), 0.05, 0.036), "toe." + s: ((0.115 * x, -0.14, 0.046), 0.042, 0.03),
    })
    LINKS += [("upper", "delt." + s), ("delt." + s, "delt2." + s), ("delt2." + s, "bicep." + s),
              ("bicep." + s, "lowbi." + s), ("lowbi." + s, "elbow." + s), ("elbow." + s, "fore." + s),
              ("fore." + s, "fore2." + s), ("fore2." + s, "wrist." + s),
              ("pelvis", "hip." + s), ("hip." + s, "quad." + s), ("quad." + s, "quad2." + s),
              ("quad2." + s, "knee." + s), ("knee." + s, "calf." + s), ("calf." + s, "calf2." + s),
              ("calf2." + s, "shin." + s), ("shin." + s, "ankle." + s), ("ankle." + s, "ball." + s),
              ("ball." + s, "toe." + s)]

# The suit is bulky: the body under it is grown thicker than a bare one would be.
BULK = {"delt": 1.2, "bicep": 1.2, "lowbi": 1.2, "elbow": 1.2, "fore": 1.18, "wrist": 1.1, "hip": 1.12, "quad": 1.12,
        "knee": 1.12, "calf": 1.12, "shin": 1.08, "pelvis": 1.1, "lower": 1.1, "waist": 1.1, "abs": 1.1, "ribs": 1.1,
        "chest": 1.1, "upper": 1.1, "trap": 1.1}
for n, (co, wide, deep) in list(POINTS.items()):
    k = BULK.get(n.split(".")[0].rstrip("0123456789"), 1.0)
    POINTS[n] = (co, wide * k, deep * k)

# The body: a skin modifier over the skeleton, subdivided smooth, applied.
names = list(POINTS)
mesh = bpy.data.meshes.new("Body")
mesh.from_pydata([POINTS[n][0] for n in names], [(names.index(a), names.index(b)) for a, b in LINKS], [])
body = link(bpy.data.objects.new("Pilot", mesh))
body.modifiers.new("Skin", "SKIN")
for i, n in enumerate(names):
    mesh.skin_vertices[0].data[i].radius = (POINTS[n][1], POINTS[n][2])
    mesh.skin_vertices[0].data[i].use_root = n == "pelvis"
body.modifiers.new("Smooth", "SUBSURF").levels = 2
select_only(body)
bpy.ops.object.convert(target="MESH")
# The skin modifier can wind faces inward; turn them all out, so clothes cut from it push outward.
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.shade_smooth()
body.data.materials.append(SKIN)


SEGMENTS = [(Vector(POINTS[a][0]), Vector(POINTS[b][0])) for a, b in LINKS]


def outward(co):
    """Which way is out from the body at `co`: away from the nearest stretch of skeleton. (The skin
    modifier's own normals can't be trusted to all point out.)"""
    best, out = None, Vector((0, 0, 1))
    for a, b in SEGMENTS:
        ab = b - a
        t = max(0.0, min(1.0, (co - a).dot(ab) / ab.length_squared))
        d = co - (a + ab * t)
        if best is None or d.length < best:
            best, out = d.length, d
    return out.normalized()


def garment(name, keep, offset, mat, wrinkle=0.0, thickness=0.006):
    """Clothing cut from the body's own surface: the part `keep` (a test on each vertex) accepts, pushed
    out along its normals by `offset`, creased by noise, given a little thickness."""
    o = body.copy()
    o.data = body.data.copy()
    o.name = name
    link(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
    for v in bm.verts:
        crease = wrinkle * math.sin(v.co.z * 70.0 + 5.0 * math.sin(v.co.x * 25.0 + v.co.y * 20.0))
        v.co += outward(v.co) * (offset + crease)
    bm.to_mesh(o.data)
    bm.free()
    sol = o.modifiers.new("Thick", "SOLIDIFY")
    sol.thickness = thickness
    sol.offset = -1.0
    apply_modifiers(o)
    bpy.ops.object.shade_smooth()
    o.data.materials.clear()
    o.data.materials.append(mat)
    return o


def on_arm(c):
    """Out past the torso: the arms hang well clear of the hips below the shoulders."""
    return abs(c.x) > (0.2 if c.z > 1.05 else 0.28)


def arm_z(c):
    return on_arm(c) and c.z > 0.985


def leg(c):
    return not on_arm(c) and c.z < 0.97


def suit_paint(c):
    """Bare skin at the neck, charcoal undersuit everywhere the plates and boots don't cover."""
    return SKIN if c.z > 1.46 else UNDER


SLOTS = [SKIN, UNDER]
body.data.materials.clear()
for m in SLOTS:
    body.data.materials.append(m)
for f in body.data.polygons:
    f.material_index = SLOTS.index(suit_paint(f.center))


def plane(co, no):
    """A cut that keeps what lies on the side `no` points to."""
    return Vector(co), Vector(no).normalized()


def cut(bm, planes):
    """Clean straight-line cuts, so plate edges are smooth curves on the body rather than stair-steps
    along its faces."""
    for co, no in planes:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no,
                               clear_inner=True)


def mesh_object(name, bm, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    o = link(bpy.data.objects.new(name, me))
    o.data.materials.append(mat)
    return o


def solid(o, thickness):
    sol = o.modifiers.new("Thick", "SOLIDIFY")
    sol.thickness = thickness
    sol.offset = -1.0
    sol.use_rim = True
    apply_modifiers(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    return o


def piping(name, bm, radius, mat):
    """A rounded bead along every open edge of a plate, like the orange trim round the sheet's panels."""
    edges = [e for e in bm.edges if e.is_boundary]
    verts = list({v for e in edges for v in e.verts})
    index = {v: i for i, v in enumerate(verts)}
    me = bpy.data.meshes.new(name)
    me.from_pydata([v.co.copy() for v in verts], [(index[e.verts[0]], index[e.verts[1]]) for e in edges], [])
    o = link(bpy.data.objects.new(name, me))
    select_only(o)
    bpy.ops.object.convert(target="CURVE")
    o.data.bevel_depth = radius
    o.data.bevel_resolution = 2
    o.data.use_fill_caps = True
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.shade_smooth()
    o.data.materials.clear()
    o.data.materials.append(mat)
    return o


def panel(name, region, planes, offset, mat, thickness=0.01, pipe=None, relief=None):
    """A suit plate cut from the body's surface — the faces `region` accepts, trimmed by `planes` —
    lifted off it by `offset` (plus `relief`, a bump map), given thickness and, with `pipe` (radius,
    material), a bead along its edges. Returns the pieces; they bend with the body."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not region(f.calc_center_median())], context="FACES")
    cut(bm, planes)
    assert bm.faces, "plate %s: its region and cuts leave nothing of the body" % name
    for v in bm.verts:
        v.co += outward(v.co) * (offset + (relief(v.co) if relief else 0.0))
    pieces = [solid(mesh_object(name, bm, mat), thickness)]
    if pipe:
        pieces.append(piping(name + "Pipe", bm, *pipe))
    bm.free()
    return pieces


def arm_cut(a, b, z, keep_up):
    """A cut square across the arm segment from skeleton point `a` to `b`, at height `z`."""
    a, b = Vector(POINTS[a][0]), Vector(POINTS[b][0])
    d = (b - a).normalized()
    return plane(a + d * ((z - a.z) / d.z), -d if keep_up else d)


# Plates are rimmed in charcoal; orange runs only under the chest plate and round the collar.
RIM = (0.0075, UNDER)


garments = []
# The chest plate: over chest, shoulders and upper back, its lower edge dipping to a V at the
# sternum, the arm holes cut clear; an orange line runs under its lower edge.
garments += panel("ChestPlate", lambda c: not on_arm(c) and c.z > 1.1,
                  [plane((0, 0, 1.19), (-0.32, 0, 1)), plane((0, 0, 1.19), (0.32, 0, 1)),
                   plane((0.185, 0, 0), (-1, 0, 0)), plane((-0.185, 0, 0), (1, 0, 0)), plane((0, 0, 1.445), (0, 0, -1))],
                  0.032, SHELL, 0.018, RIM)
for x, s in SIDES:
    garments += panel("ChestLine" + s, lambda c: not on_arm(c) and c.z > 1.1,
                      [plane((0, 0, 1.174), (-0.32 * x, 0, 1)), plane((0, 0, 1.19), (0.32 * x, 0, -1)), plane((0, 0, 0), (x, 0, 0)),
                       plane((0.185 * x, 0, 0), (-x, 0, 0))], 0.03, ORANGE, 0.018)
# The abdomen: a smooth off-white plate down the front, charcoal at the flanks.
garments += panel("Abs", lambda c: not on_arm(c) and c.y < 0 and 0.95 < c.z < 1.25,
                  [plane((0.11, 0, 0), (-1, 0, 0)), plane((-0.11, 0, 0), (1, 0, 0)), plane((0, 0, 1.24), (0, 0, -1)),
                   plane((0, 0, 0.995), (0, 0, 1)), plane((0, -0.02, 0), (0, -1, 0))],
                  0.014, SHELL, 0.01, RIM)
# A back plate over the small of the back, rimmed like the chest plate.
garments += panel("Back", lambda c: not on_arm(c) and c.y > 0 and 0.95 < c.z < 1.3,
                  [plane((0.12, 0, 0), (-1, 0, 0)), plane((-0.12, 0, 0), (1, 0, 0)), plane((0, 0, 1.25), (0, 0, -1)),
                   plane((0, 0, 1.0), (0, 0, 1)), plane((0, 0.02, 0), (0, 1, 0))],
                  0.014, SHELL, 0.01, RIM)
# Charcoal trunks over the hips, cut high on the thigh, and an off-white plate over the groin.
garments += panel("Trunks", lambda c: not on_arm(c) and 0.7 < c.z < 1.06,
                  [plane((0, 0, 1.03), (0, 0, -1)), plane((0.1, 0, 0.84), (-0.3, 0, 0.95)), plane((-0.1, 0, 0.84), (0.3, 0, 0.95))],
                  0.012, UNDER, 0.008)
garments += panel("Groin", lambda c: not on_arm(c) and c.y < 0 and 0.72 < c.z < 0.97,
                  [plane((0, 0, 0.95), (0, 0, -1)), plane((0.085, 0, 0), (-1, 0, 0)), plane((-0.085, 0, 0), (1, 0, 0)),
                   plane((0, 0, 0.8), (0.6, 0, 1)), plane((0, 0, 0.8), (-0.6, 0, 1))],
                  0.022, SHELL, 0.01, RIM)
for x, s in SIDES:
    # Upper arm and forearm plates, cut square across the limb.
    garments += panel("UpperArm" + s, lambda c, x=x: on_arm(c) and c.x * x > 0,
                      [arm_cut("delt2." + s, "elbow." + s, 1.205, True), arm_cut("delt2." + s, "elbow." + s, 1.34, False)],
                      0.02, SHELL, 0.012)
    garments += panel("Forearm" + s, lambda c, x=x: on_arm(c) and c.x * x > 0,
                      [arm_cut("elbow." + s, "wrist." + s, 0.99, True), arm_cut("elbow." + s, "wrist." + s, 1.125, False)],
                      0.018, SHELL, 0.012)
    # The thigh plate, its top following the trunks' leg line.
    garments += panel("Thigh" + s, lambda c, x=x: leg(c) and c.x * x > 0,
                      [plane((0, 0, 0.62), (0, 0, 1)), plane((x * 0.1, 0, 0.86), (x * 0.3, 0, -0.95))],
                      0.026, SHELL, 0.012, (0.006, UNDER))
    # Shin plate between knee pad and boot.
    garments += panel("Shin" + s, lambda c, x=x: leg(c) and c.x * x > 0,
                      [plane((0, 0, 0.31), (0, 0, 1)), plane((0, 0, 0.5), (0, 0, -1))], 0.02, SHELL, 0.01)
    # Chunky grey boots, flat underneath where they meet the sole, a thick charcoal cuff closing the top, orange toe and heel caps.
    garments += panel("Boot" + s, lambda c, x=x: leg(c) and c.x * x > 0 and c.z < 0.5,
                      [plane((0, 0, 0.34), (0, 0, -1)), plane((0, 0, 0.075), (0, 0, 1))], 0.036, BOOT, 0.014)
    garments += panel("Cuff" + s, lambda c, x=x: leg(c) and c.x * x > 0 and c.z < 0.5,
                      [plane((0, 0, 0.3), (0, 0, 1)), plane((0, 0, 0.355), (0, 0, -1))], 0.044, UNDER, 0.046,
                      relief=lambda c: 0.004 * math.cos((c.z - 0.3275) / 0.0275 * math.pi / 2))


def rig_part(o, mat, bone, smooth_angle=40):
    """A hard part riding one bone rigidly."""
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
    o.data.materials.clear()
    o.data.materials.append(mat)
    g = o.vertex_groups.new(name=bone)
    g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o


def bevel(o, width, segments=3):
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = width
    bv.segments = segments
    bv.limit_method = "ANGLE"
    apply_modifiers(o)


def plate(loc, size, mat, bone, round_=0.01, rot=(0, 0, 0), taper=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    o = bpy.context.active_object
    select_only(o)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.subdivide(number_cuts=2)
    bpy.ops.object.mode_set(mode="OBJECT")
    for v in o.data.vertices:
        v.co.x *= size[0] * (1.0 + taper * v.co.z)
        v.co.y *= size[1]
        v.co.z *= size[2]
    bevel(o, round_, 3)
    o.rotation_euler = rot
    o.location = loc
    return rig_part(o, mat, bone)


def ball(loc, radii, mat, bone, rot=(0, 0, 0), segments=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, radius=1.0)
    o = bpy.context.active_object
    o.scale = radii
    o.rotation_euler = rot
    o.location = loc
    return rig_part(o, mat, bone, 80)


def rod(a, b, radius, mat, bone, verts=16, top=None):
    a, b = Vector(a), Vector(b)
    if top is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=(b - a).length)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=top, depth=(b - a).length)
    o = bpy.context.active_object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    o.location = (a + b) / 2
    return rig_part(o, mat, bone)


def ring(loc, rot, major, minor, mat, bone, scale=(1, 1, 1), segments=40):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segments, minor_segments=10)
    o = bpy.context.active_object
    o.scale = scale
    o.rotation_euler = rot
    o.location = loc
    return rig_part(o, mat, bone, 60)


def dome(loc, radii, planes, mat, bone, thickness=0.012, rot=(0, 0, 0), pipe=None):
    """A rigid plate cut from an ellipsoid at `loc`; `planes` are in the ellipsoid's own frame (metres,
    before `rot`). With `pipe` (radius, material), a bead round its rim. Returns the pieces."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    cut(bm, planes)
    pieces = [solid(mesh_object("Dome", bm, mat), thickness)]
    if pipe:
        pieces.append(piping("DomePipe", bm, *pipe))
    bm.free()
    for o in pieces:
        o.rotation_euler = rot
        o.location = loc
        rig_part(o, o.data.materials[0], bone, 60)
    return pieces


def cap(src, planes, mat, bone, grow=1.06, thickness=0.012):
    """A cap over part of the rigid part `src`: its surface grown by `grow` about its centre and cut by
    `planes` (world frame), like the toe cap over a boot."""
    bm = bmesh.new()
    bm.from_mesh(src.data)
    centre = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    for v in bm.verts:
        v.co = centre + (v.co - centre) * grow
    cut(bm, planes)
    assert bm.faces, "cap over %s: the cuts leave nothing" % src.name
    o = solid(mesh_object("Cap", bm, mat), thickness)
    bm.free()
    return rig_part(o, mat, bone, 60)


def shell(loc, radii, mat, bone, keep, thickness=0.01, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=1.0)
    o = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    for v in o.data.vertices:
        v.co.x *= radii[0]
        v.co.y *= radii[1]
        v.co.z *= radii[2]
    sol = o.modifiers.new("Thick", "SOLIDIFY")
    sol.thickness = thickness
    sol.offset = -1.0
    apply_modifiers(o)
    bevel(o, thickness * 0.4, 2)
    o.rotation_euler = rot
    o.location = loc
    return rig_part(o, mat, bone, 60)


parts = []
# The head is the generated model's (art_refs/models/player.glb: TRELLIS.2 run on the concept render):
# stood 1.8 m tall between its boots like the pilot, cut off above its collar and kept whole without the
# collar's scraps, its textured material its own. It turns with the head and the neck under it.
SCAN = ROOT + "/art_refs/models/player.glb"
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=SCAN)
scanned = [o for o in bpy.data.objects if o not in before]
head = next(o for o in scanned if o.type == "MESH")
world = head.matrix_world.copy()
head.parent = None
head.matrix_world = world
for o in scanned:
    if o != head:
        bpy.data.objects.remove(o)
select_only(head)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bm = bmesh.new()
bm.from_mesh(head.data)
lo = Vector((min(v.co.x for v in bm.verts), min(v.co.y for v in bm.verts), min(v.co.z for v in bm.verts)))
hi = Vector((max(v.co.x for v in bm.verts), max(v.co.y for v in bm.verts), max(v.co.z for v in bm.verts)))
scale = 1.8 / (hi.z - lo.z)
boots = [v.co for v in bm.verts if (v.co.z - lo.z) * scale < 0.3]
foot = Vector(((lo.x + hi.x) / 2, (min(c.y for c in boots) + max(c.y for c in boots)) / 2, lo.z))
for v in bm.verts:
    v.co = (v.co - foot) * scale
# The generated surface is split along its texture seams; welded, the head is one piece. Its texture is
# a soft copy of the concept render, so the render is painted back on before the head is cut out.
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
bm.to_mesh(head.data)
bm.free()
paint_concept(head)
bm = bmesh.new()
bm.from_mesh(head.data)


def on_head(c):
    """The head above the collar, and the neck down inside it."""
    r = math.hypot(c.x, c.y)
    return (c.z > 1.555 and r < 0.135 and c.y < 0.16) or (c.z > 1.49 and r < 0.085)


bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(on_head(v.co) for v in f.verts)], context="FACES")
# Only the biggest connected piece: the head, not the scraps of collar that fell inside the cut.
islands, seen = [], set()
for f in bm.faces:
    if f in seen:
        continue
    island, todo = [], [f]
    seen.add(f)
    while todo:
        g = todo.pop()
        island.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h not in seen:
                    seen.add(h)
                    todo.append(h)
    islands.append(island)
islands.sort(key=len)
bmesh.ops.delete(bm, geom=[f for island in islands[:-1] for f in island], context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(head.data)
bm.free()
assert len(head.data.polygons) > 2000, "the head cut from %s has only %d faces" % (SCAN, len(head.data.polygons))
head.name = head.data.name = "PilotHead"
select_only(head)
bpy.ops.object.shade_smooth()
for bone in ("Neck", "Head"):
    head.vertex_groups.new(name=bone)
for v in head.data.vertices:
    up = min(1.0, max(0.0, (v.co.z - 1.56) / 0.06))
    head.vertex_groups["Head"].add([v.index], up, "REPLACE")
    head.vertex_groups["Neck"].add([v.index], 1.0 - up, "REPLACE")

# The helmet collar: a tall charcoal neck ring, higher at the back, with a grey metal rim on top, two
# teal status lights at the front and an orange lip underneath.
bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.112, depth=0.07, end_fill_type="NOTHING")
collar = bpy.context.active_object
for v in collar.data.vertices:
    if v.co.z > 0:
        v.co.z += 0.025 * max(0.0, v.co.y / 0.112)
collar.scale = (1.16, 1.08, 1.0)
collar.location = (0, 0.012, 1.485)
select_only(collar)
solid(collar, 0.024)
bevel(collar, 0.006, 2)
parts.append(rig_part(collar, UNDER, "Chest", 40))
bpy.ops.mesh.primitive_torus_add(major_radius=0.1, minor_radius=0.011, major_segments=48, minor_segments=10)
rim = bpy.context.active_object
for v in rim.data.vertices:
    v.co.z += 0.025 * max(0.0, v.co.y / 0.1)
rim.scale = (1.16, 1.08, 1.0)
rim.location = (0, 0.012, 1.52)
parts.append(rig_part(rim, BOOT, "Chest", 60))
parts.append(ring((0, 0.012, 1.46), (0, 0, 0), 0.128, 0.012, ORANGE, "Chest", (1.15, 1.08, 1.0)))


def on_surface(o, at, toward):
    """Where a ray from `at` along `toward` first meets `o`."""
    bpy.context.view_layer.update()
    hit, where, _normal, _face = o.ray_cast(Vector(at), Vector(toward).normalized())
    assert hit, "nothing of %s from %s toward %s" % (o.name, at, toward)
    return where


chest_plate = next(g for g in garments if g.name == "ChestPlate")
# Chest unit: a grey case standing off the plate, a big glowing teal screen, a column of buttons.
front = on_surface(chest_plate, (0, -1, 1.335), (0, 1, 0)).y
parts.append(plate((0, front - 0.012, 1.335), (0.17, 0.035, 0.115), CASE, "Chest", 0.012, rot=(math.radians(-8), 0, 0)))
parts.append(plate((-0.015, front - 0.031, 1.338), (0.105, 0.006, 0.07), TEAL, "Chest", 0.006, rot=(math.radians(-8), 0, 0)))
for k in range(3):
    parts.append(plate((0.062, front - 0.031, 1.36 - k * 0.022), (0.016, 0.008, 0.014), DARK, "Chest", 0.003,
                       rot=(math.radians(-8), 0, 0)))

# Big rounded pauldrons, an orange band across each and piping round the rim; ribbed undersuit down
# the flanks and at the elbows.
for x, s in SIDES:
    tilt = (0, math.radians(-22 * x), 0)
    parts += dome((0.236 * x, 0.0, 1.405), (0.112, 0.12, 0.1), [plane((0, 0, -0.04), (0, 0, 1))], SHELL,
                  "UpperArm." + s, 0.016, tilt, RIM)
    for k in range(4):
        garments += panel("Rib%s%d" % (s, k), lambda c, x=x: not on_arm(c) and c.x * x > 0,
                          [plane((x * 0.125, 0, 0), (x, 0, 0)), plane((0, 0, 1.065 + k * 0.05), (0, 0, 1)),
                           plane((0, 0, 1.09 + k * 0.05), (0, 0, -1))], 0.012, UNDER, 0.012)
    el = Vector(POINTS["elbow." + s][0])
    for k in range(-2, 3):
        parts.append(ring(el + Vector((x * k * -0.004, 0, k * 0.017)), (0, math.radians(-15 * x), 0), 0.05, 0.0075, UNDER, "UpperArm." + s))
    # Knee pads: big glossy black domes rimmed in charcoal.
    kn = Vector(POINTS["knee." + s][0])
    parts += dome(kn + Vector((0, -0.036, 0.005)), (0.085, 0.062, 0.095), [plane((0, 0.015, 0), (0, -1, 0))], DARK,
                  "LowerLeg." + s, 0.022, pipe=RIM)
    # The boot's foot is rigid, like a real work boot: a rounded grey shoe the shaft sinks into, orange
    # toe and heel caps, a thick dark sole.
    shoe = plate((x * 0.115, -0.068, 0.068), (0.15, 0.285, 0.105), BOOT, "Foot." + s, 0.045)
    parts.append(shoe)
    parts.append(cap(shoe, [plane((0, -0.15, 0), (0, -1, -0.5))], ORANGE, "Foot." + s))
    parts.append(cap(shoe, [plane((0, 0.035, 0), (0, 1, -0.3))], ORANGE, "Foot." + s))
    parts.append(plate((x * 0.115, -0.068, 0.016), (0.162, 0.3, 0.032), DARK, "Foot." + s, 0.012))

# Left forearm gauntlet: a chunky teal display wrapped round the forearm.
fl = Vector(POINTS["fore.L"][0]).lerp(Vector(POINTS["wrist.L"][0]), 0.45)
parts.append(rod(fl + Vector((-0.012, 0.004, 0.055)), fl + Vector((0.012, -0.004, -0.045)), 0.058, DARK, "LowerArm.L", 20))
parts.append(plate(fl + Vector((0.044, -0.025, 0.0)), (0.016, 0.06, 0.08), TEAL, "LowerArm.L", 0.006, rot=(0, math.radians(-14), math.radians(-30))))
parts.append(plate(fl + Vector((-0.01, -0.055, 0.0)), (0.05, 0.012, 0.07), TEAL, "LowerArm.L", 0.004, rot=(0, math.radians(-14), 0)))
for x, s in SIDES:
    wr = Vector(POINTS["wrist." + s][0])
    parts.append(ring(wr + Vector((0, 0, 0.035)), (0, math.radians(-12 * x), 0), 0.046, 0.012, UNDER, "LowerArm." + s))

# A charcoal webbing belt with a buckle and pouches all round; a wrench strapped to the right thigh.
garments += panel("Belt", lambda c: not on_arm(c) and 0.9 < c.z < 1.06,
                  [plane((0, 0, 0.952), (0, 0, 1)), plane((0, 0, 0.998), (0, 0, -1))], 0.026, WEBBING, 0.018,
                  relief=lambda c: 0.003 * math.cos((c.z - 0.975) / 0.023 * math.pi / 2))
belt = next(g for g in garments if g.name == "Belt")
buckle = on_surface(belt, (0, -1, 0.975), (0, 1, 0)).y
parts.append(plate((0, buckle - 0.004, 0.975), (0.07, 0.014, 0.05), METAL, "Hips", 0.006))
parts.append(plate((0, buckle - 0.012, 0.975), (0.04, 0.006, 0.026), DARK, "Hips", 0.004))
for x, s in SIDES:
    for angle in (22, 55, 125):
        out = Vector((math.sin(math.radians(angle)) * x, -math.cos(math.radians(angle)), 0))
        # Hung from the belt (which rides up a little over the hips), standing off it.
        at = on_surface(belt, Vector((0, 0, 0.985)) + out, -out) + out * 0.022
        at.z = 0.955
        parts.append(plate(at, (0.06, 0.04, 0.075), WEBBING, "Hips", 0.012, rot=(0, 0, math.atan2(out.y, out.x) + math.pi / 2)))
thigh = Vector(POINTS["quad.R"][0])
side = thigh.x - POINTS["quad.R"][1] - 0.035
parts.append(ring((thigh.x, thigh.y, 0.8), (0, 0, 0), 0.142, 0.009, WEBBING, "UpperLeg.R", (1.0, 1.05, 1.0)))
parts.append(rod((side, -0.03, 0.7), (side, -0.03, 0.85), 0.012, METAL, "UpperLeg.R", 12))
parts.append(ring((side, -0.03, 0.872), (0, math.pi / 2, 0), 0.024, 0.009, METAL, "UpperLeg.R", segments=20))
parts.append(ring((side, -0.03, 0.69), (0, math.pi / 2, 0), 0.016, 0.007, METAL, "UpperLeg.R", segments=20))

# The life-support pack, after the back of the concept: a panelled off-white case in a charcoal frame
# with a grey control module under it, lit teal; two tanks beside it banded in orange, with valves on
# top; and black hoses coiling from the case down round to the foot of each tank.


def hose(points, radius, mat, bone):
    """A rubber hose through `points`, curving smoothly."""
    cu = bpy.data.curves.new("Hose", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 3
    cu.use_fill_caps = True
    spline = cu.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for bp, p in zip(spline.bezier_points, points):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    o = link(bpy.data.objects.new("Hose", cu))
    select_only(o)
    bpy.ops.object.convert(target="MESH")
    return rig_part(o, mat, bone, 60)


back = on_surface(chest_plate, (0, 1, 1.3), (0, -1, 0)).y
y = back + 0.07
parts.append(plate((0, y - 0.005, 1.27), (0.31, 0.12, 0.42), UNDER, "Chest", 0.02))
parts.append(plate((0, y + 0.01, 1.32), (0.27, 0.12, 0.25), TANK, "Chest", 0.016))
parts.append(plate((0, y + 0.072, 1.37), (0.2, 0.008, 0.01), UNDER, "Chest", 0.003))
parts.append(plate((0, y + 0.072, 1.27), (0.2, 0.008, 0.01), UNDER, "Chest", 0.003))
parts.append(plate((0, y + 0.012, 1.13), (0.25, 0.11, 0.11), CASE, "Chest", 0.014))
for k in (-1, 0, 1):
    parts.append(plate((k * 0.045, y + 0.068, 1.125), (0.026, 0.006, 0.05), TEAL, "Chest", 0.003))
parts.append(plate((0, y, 1.5), (0.12, 0.08, 0.05), UNDER, "Chest", 0.012))
for x, s in SIDES:
    parts.append(ball((x * 0.1, y + 0.066, 1.2), (0.022, 0.008, 0.022), TEAL, "Chest"))
    t = Vector((x * 0.2, y + 0.015, 0))
    parts.append(rod(t + Vector((0, 0, 1.15)), t + Vector((0, 0, 1.43)), 0.058, TANK, "Chest", 28))
    parts.append(ball(t + Vector((0, 0, 1.43)), (0.058, 0.058, 0.03), TANK, "Chest"))
    parts.append(ball(t + Vector((0, 0, 1.15)), (0.058, 0.058, 0.03), TANK, "Chest"))
    for z in (1.21, 1.37):
        parts.append(rod(t + Vector((0, 0, z - 0.016)), t + Vector((0, 0, z + 0.016)), 0.061, ORANGE, "Chest", 28))
    parts.append(rod(t + Vector((0, 0, 1.455)), t + Vector((0, 0, 1.5)), 0.015, METAL, "Chest", 12))
    parts.append(rod(t + Vector((0, 0, 1.5)), t + Vector((0, 0, 1.515)), 0.024, METAL, "Chest", 12))
    parts.append(hose([Vector((x * 0.11, y + 0.075, 1.24)), Vector((x * 0.17, y + 0.12, 1.16)), Vector((x * 0.27, y + 0.1, 1.11)),
                       Vector((x * 0.29, y + 0.02, 1.15)), t + Vector((x * 0.05, 0.0, 1.17))], 0.017, DARK, "Chest"))

# Gloves: big fingerless charcoal gloves with a padded back, bare fingertips; a little oversized, like
# the sheet's.
H = 1.18
for x, s in SIDES:
    wr = Vector(POINTS["wrist." + s][0])
    parts.append(rod(wr + Vector((0, 0, 0.025)), wr + Vector((0.005 * x, -0.002, -0.025)), 0.04, UNDER, "Hand." + s, 20, top=0.036))
    palm = wr + Vector((0.012 * x, -0.004, -0.06)) + Vector((0, 0, -0.01))
    parts.append(plate(palm, (0.034 * H, 0.078 * H, 0.078 * H), UNDER, "Hand." + s, 0.016, rot=(0, math.radians(-10 * x), 0)))
    parts.append(plate(palm + Vector((x * 0.022, 0, 0.004)), (0.014, 0.07 * H, 0.06 * H), DARK, "Hand." + s, 0.006,
                       rot=(0, math.radians(-10 * x), 0)))
    for f in range(4):
        base = palm + Vector((0.002 * x, (-0.028 + f * 0.018) * H, -0.036 * H))
        mid = base + Vector((-0.002 * x, -0.006, -0.03 + abs(f - 1.5) * 0.004)) * H
        tip = mid + Vector((-0.003 * x, -0.013, -0.022)) * H
        parts.append(rod(base, mid, 0.0098 * H, UNDER, "Hand." + s, 10))
        parts.append(rod(mid, tip, 0.0085 * H, SKIN, "Hand." + s, 10, top=0.0075 * H))
    th = palm + Vector((-0.014 * x, -0.032, 0.006)) * H
    parts.append(rod(th, th + Vector((-0.012 * x, -0.02, -0.022)) * H, 0.011 * H, UNDER, "Hand." + s, 10))
    parts.append(rod(th + Vector((-0.012 * x, -0.02, -0.022)) * H, th + Vector((-0.016 * x, -0.03, -0.035)) * H, 0.0095 * H, SKIN, "Hand." + s, 10))

# The rig: bones from joint to joint, named as the game's animations expect.
J = {"hips": (0, 0, 0.97), "spine": (0, 0, 1.14), "chest": (0, 0, 1.31), "neck": (0, 0.008, 1.49), "head": (0, 0.0, 1.6),
     "head_top": (0, 0.0, 1.78)}
for x, s in SIDES:
    J.update({"shoulder." + s: (0.19 * x, 0.0, 1.42), "elbow." + s: (0.298 * x, 0.02, 1.16), "wrist." + s: (0.355 * x, 0.0, 0.96),
              "hand." + s: (0.375 * x, -0.005, 0.86), "thigh." + s: (0.1 * x, 0.0, 0.9), "knee." + s: (0.108 * x, -0.01, 0.53),
              "ankle." + s: (0.115 * x, 0.015, 0.09), "toe." + s: (0.115 * x, -0.12, 0.03)})
rig = make_rig(J)
head.parent = rig
head.modifiers.new("Rig", "ARMATURE").object = rig

# The body gets weights from the bones' heat; every plate copies the weights of the skin under it, so
# it bends exactly with it (heat weighting on the plates themselves fails on their thin shells).
select_only(body)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
for g in garments:
    select_only(g)
    tr = g.modifiers.new("Weights", "DATA_TRANSFER")
    tr.object = body
    tr.use_vert_data = True
    tr.data_types_verts = {"VGROUP_WEIGHTS"}
    tr.vert_mapping = "POLYINTERP_NEAREST"
    tr.layers_vgroup_select_src = "ALL"
    tr.layers_vgroup_select_dst = "NAME"
    bpy.ops.object.datalayout_transfer(modifier=tr.name)
    bpy.ops.object.modifier_apply(modifier=tr.name)
    # A plate on one leg or arm can sit nearer the other limb's skin (inside the thighs): it must not
    # follow that limb's bones.
    mean_x = sum(v.co.x for v in g.data.vertices) / len(g.data.vertices)
    if abs(mean_x) > 0.04:
        other = ".R" if mean_x > 0 else ".L"
        for vg in [vg for vg in g.vertex_groups if vg.name.endswith(other)]:
            g.vertex_groups.remove(vg)
        bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    unweighted = sum(1 for v in g.data.vertices if not any(e.weight > 0 for e in v.groups))
    assert not unweighted, "plate %s: %d vertices got no bone weights (it reaches across to another limb)" % (g.name, unweighted)
for o in bpy.context.scene.objects:
    o.select_set(False)
for g in garments:
    g.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()

# One skinned mesh: the hard parts join the body, keeping their bone groups.
for o in bpy.context.scene.objects:
    o.select_set(False)
for p in parts:
    p.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()

# The arms are modelled held out from the body: every pose brings them in to hang at the sides (the
# clips' upper-arm angles are on top of this) and bends the elbows a little.
add_actions(rig, {"UpperArm.L": (0, 0, 14), "UpperArm.R": (0, 0, -14), "LowerArm.L": (-12, 0, 0), "LowerArm.R": (-12, 0, 0)})

# Wear: one texture over the whole pilot, baked in the rest pose — grime in the seams and crevices,
# dirty blotches, dust thickening toward the boots. It multiplies each material's own colour, so the
# game can still recolour the suit.
WEAR_SIZE = 2048
GRIME = (0.38, 0.32, 0.26, 1.0)
select_only(body)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002)
bpy.ops.object.mode_set(mode="OBJECT")
wear = bpy.data.images.new("PilotWear", WEAR_SIZE, WEAR_SIZE)


def wear_nodes(nt):
    """The wear multiplier as a colour socket: white where clean, toward GRIME where dirty."""
    n = nt.nodes
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = 0.06
    coord = n.new("ShaderNodeTexCoord")
    blotch = n.new("ShaderNodeTexNoise")
    blotch.inputs["Scale"].default_value = 9.0
    blotch.inputs["Detail"].default_value = 8.0
    blotch.inputs["Roughness"].default_value = 0.65
    nt.links.new(coord.outputs["Object"], blotch.inputs["Vector"])
    xyz = n.new("ShaderNodeSeparateXYZ")
    nt.links.new(coord.outputs["Object"], xyz.inputs["Vector"])

    def remap(sock, a, b, lo, hi):
        m = n.new("ShaderNodeMapRange")
        m.clamp = True
        m.inputs["From Min"].default_value, m.inputs["From Max"].default_value = a, b
        m.inputs["To Min"].default_value, m.inputs["To Max"].default_value = lo, hi
        nt.links.new(sock, m.inputs["Value"])
        return m.outputs["Result"]

    def times(a, b):
        m = n.new("ShaderNodeMath")
        m.operation = "MULTIPLY"
        nt.links.new(a, m.inputs[0])
        nt.links.new(b, m.inputs[1])
        return m.outputs["Value"]

    clean = times(times(remap(ao.outputs["AO"], 0.2, 1.0, 0.1, 1.0),
                        remap(blotch.outputs["Fac"], 0.46, 0.64, 1.0, 0.5)),
                  remap(xyz.outputs["Z"], 0.0, 0.75, 0.62, 1.0))
    mix = n.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(clean, mix.inputs[0])
    mix.inputs[6].default_value = GRIME
    mix.inputs[7].default_value = (1.0, 1.0, 1.0, 1.0)
    return mix.outputs[2]


baked = [m for m in body.data.materials if not m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value]
for m in baked:
    nt = m.node_tree
    out = nt.nodes["Material Output"]
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(wear_nodes(nt), emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    img = nt.nodes.new("ShaderNodeTexImage")
    img.image = wear
    nt.nodes.active = img
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
rig.data.pose_position = "REST"
select_only(body)
bpy.ops.object.bake(type="EMIT", margin=4)
rig.data.pose_position = "POSE"
wear.pack()
# Each material's colour now multiplies the wear texture (the glTF exporter writes this as a base-colour
# texture with the colour as its factor).
for m in baked:
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img = nt.nodes.active
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(img.outputs["Color"], mul.inputs[6])
    mul.inputs[7].default_value = bsdf.inputs["Base Color"].default_value[:]
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], nt.nodes["Material Output"].inputs["Surface"])

# Previews show a named action at a frame: --pose Walk:1
show_action(rig, args[args.index("--pose") + 1] if "--pose" in args else "Idle:1")
if PREVIEW:
    preview(PREVIEW, material("Floor", (0.35, 0.33, 0.32), 0.9))
export(rig, [body, head], OUT)
