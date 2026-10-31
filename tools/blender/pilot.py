# Builds the pilot — a pioneer engineer modelled from art_refs/player.jpeg: a muscular body grown from
# an anatomical skeleton, a sculpted head with short hair and stubble, an off-white panelled work suit
# over a charcoal undersuit, a chest plate, pauldrons and limb plates cut cleanly from the body and piped in orange, a tall helmet collar, a chest unit, a
# teal wrist display, a life-support pack, belt and holster, knee pads and tall boots — rigs it with named bones (automatic weights for everything that bends,
# rigid weights for hard parts), animates it, and exports godot/art/pilot.glb.
# Run: blender -b -P tools/blender/pilot.py -- [--preview out_dir] [--pose Action:frame]
import math
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise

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
SKIN = material("Skin", (0.7, 0.5, 0.38), 0.55)
SHELL = material("Shell", (0.82, 0.8, 0.74), 0.6)
UNDER = material("Under", (0.12, 0.125, 0.13), 0.7)
ORANGE = material("Orange", (0.9, 0.38, 0.06), 0.55)
TEAL = material("Teal", (0.25, 0.95, 0.85), 0.3, emit=(0.25, 0.95, 0.82), strength=3.0)
BOOT = material("Boot", (0.3, 0.31, 0.32), 0.65)
LEATHER = material("Leather", (0.3, 0.22, 0.14), 0.6)
METAL = material("Metal", (0.62, 0.63, 0.64), 0.35, 0.9)
DARK = material("Dark", (0.06, 0.06, 0.065), 0.5, 0.4)
EYE = material("Eye", (0.16, 0.1, 0.05), 0.15)
PUPIL = material("Pupil", (0.01, 0.01, 0.01), 0.1)
EYE_WHITE = material("EyeWhite", (0.85, 0.82, 0.78), 0.3)
HAIR = material("Hair", (0.05, 0.04, 0.035), 0.8)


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


SIDES = ((1, "L"), (-1, "R"))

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
    return abs(c.x) > 0.2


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


PIPE = (0.0075, ORANGE)


garments = []
# The chest plate: over chest, shoulders and upper back, its lower edge dipping to a V at the
# sternum, the arm holes cut clear; orange piping all round.
garments += panel("ChestPlate", lambda c: not on_arm(c) and c.z > 1.1,
                  [plane((0, 0, 1.19), (-0.32, 0, 1)), plane((0, 0, 1.19), (0.32, 0, 1)),
                   plane((0.185, 0, 0), (-1, 0, 0)), plane((-0.185, 0, 0), (1, 0, 0)), plane((0, 0, 1.445), (0, 0, -1))],
                  0.032, SHELL, 0.018, PIPE)
# The abdomen: an off-white plate down the front with the abs showing through.
garments += panel("Abs", lambda c: not on_arm(c) and c.y < 0 and 0.95 < c.z < 1.25,
                  [plane((0.105, 0, 0), (-1, 0, 0)), plane((-0.105, 0, 0), (1, 0, 0)), plane((0, 0, 1.24), (0, 0, -1)),
                   plane((0, 0, 0.995), (0, 0, 1)), plane((0, -0.02, 0), (0, -1, 0))],
                  0.01, SHELL, 0.008,
                  relief=lambda c: -0.006 * (math.exp(-(c.x / 0.006) ** 2)
                                             + max(math.exp(-((c.z - z) / 0.006) ** 2) for z in (1.06, 1.12, 1.18))))
# A back plate over the small of the back, piped like the chest plate.
garments += panel("Back", lambda c: not on_arm(c) and c.y > 0 and 0.95 < c.z < 1.3,
                  [plane((0.12, 0, 0), (-1, 0, 0)), plane((-0.12, 0, 0), (1, 0, 0)), plane((0, 0, 1.25), (0, 0, -1)),
                   plane((0, 0, 1.0), (0, 0, 1)), plane((0, 0.02, 0), (0, 1, 0))],
                  0.014, SHELL, 0.01, PIPE)
# Trunks over the hips, cut high on the thigh.
garments += panel("Trunks", lambda c: not on_arm(c) and 0.7 < c.z < 1.06,
                  [plane((0, 0, 1.03), (0, 0, -1)), plane((0.1, 0, 0.84), (-0.3, 0, 0.95)), plane((-0.1, 0, 0.84), (0.3, 0, 0.95))],
                  0.012, SHELL, 0.008)
for x, s in SIDES:
    # Upper arm and forearm plates, cut square across the limb.
    garments += panel("UpperArm" + s, lambda c, x=x: on_arm(c) and c.x * x > 0,
                      [arm_cut("delt2." + s, "elbow." + s, 1.205, True), arm_cut("delt2." + s, "elbow." + s, 1.34, False)],
                      0.02, SHELL, 0.012)
    garments += panel("Forearm" + s, lambda c, x=x: on_arm(c) and c.x * x > 0,
                      [arm_cut("elbow." + s, "wrist." + s, 0.99, True), arm_cut("elbow." + s, "wrist." + s, 1.125, False)],
                      0.018, SHELL, 0.012)
    # The thigh plate, its top following the trunks' leg line, an orange stripe slanting across it.
    garments += panel("Thigh" + s, lambda c, x=x: leg(c) and c.x * x > 0,
                      [plane((0, 0, 0.62), (0, 0, 1)), plane((x * 0.1, 0, 0.86), (x * 0.3, 0, -0.95))],
                      0.026, SHELL, 0.012, (0.006, UNDER))
    garments += panel("ThighStripe" + s, lambda c, x=x: leg(c) and c.x * x > 0 and c.y < 0.03,
                      [plane((0, 0, 0.74), (x * 0.5, 0, 1)), plane((0, 0, 0.775), (-x * 0.5, 0, -1)),
                       plane((x * 0.06, 0, 0), (x, 0, 0))],
                      0.0315, ORANGE, 0.006)
    # Shin plate between knee pad and boot.
    garments += panel("Shin" + s, lambda c, x=x: leg(c) and c.x * x > 0,
                      [plane((0, 0, 0.38), (0, 0, 1)), plane((0, 0, 0.5), (0, 0, -1))], 0.02, SHELL, 0.01)
    # Chunky grey boots, flat underneath where they meet the sole, a thick charcoal cuff closing the top, orange toe and heel caps.
    garments += panel("Boot" + s, lambda c, x=x: leg(c) and c.x * x > 0 and c.z < 0.5,
                      [plane((0, 0, 0.41), (0, 0, -1)), plane((0, 0, 0.075), (0, 0, 1))], 0.036, BOOT, 0.014)
    garments += panel("Cuff" + s, lambda c, x=x: leg(c) and c.x * x > 0 and c.z < 0.5,
                      [plane((0, 0, 0.37), (0, 0, 1)), plane((0, 0, 0.425), (0, 0, -1))], 0.044, UNDER, 0.046,
                      relief=lambda c: 0.004 * math.cos((c.z - 0.3975) / 0.0275 * math.pi / 2))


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
HEAD = Vector((0, -0.004, 1.665))
NECK_BASE = Vector((0, 0.004, 1.54))
HEAD_SCALE = 1.07

# The head: a skull wider than the strong jaw, a squared chin, cheekbones, a brow ridge, a straight nose
# and sunk eye sockets.
bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=64, radius=1.0)
head = bpy.context.active_object
for v in head.data.vertices:
    x, y, z = v.co.x, v.co.y, v.co.z
    front = max(0.0, -y)
    if z < 0.0:
        x *= 1.0 - 0.12 * (-z) ** 1.6
        y *= 1.0 - 0.1 * (-z)
        z *= 1.0 + 0.06 * front
    if y > 0.0:
        y *= 1.1
        z += 0.05 * y

    def g(cx, cz, wx, wz):
        return math.exp(-(((x - cx) / wx) ** 2 + ((z - cz) / wz) ** 2))

    # Nose: a narrow bridge, a rounded tip, flared wings.
    y -= front * (0.22 * g(0, -0.08, 0.1, 0.22) + 0.07 * g(0, -0.22, 0.09, 0.07))
    y -= front * 0.035 * (g(0.11, -0.26, 0.06, 0.05) + g(-0.11, -0.26, 0.06, 0.05))
    # A square chin, a heavy brow ridge, high cheekbones.
    y -= front * (0.11 * g(0, -0.74, 0.32, 0.15) + 0.1 * g(0, 0.3, 0.55, 0.07))
    y -= front * 0.065 * (g(0.48, -0.02, 0.16, 0.11) + g(-0.48, -0.02, 0.16, 0.11))
    # Deep-set eyes under the brow.
    y += front * 0.15 * (g(0.33, 0.14, 0.14, 0.09) + g(-0.33, 0.14, 0.14, 0.09))
    # Lips with a line between them, folds from nose to mouth, a dip under the lower lip.
    y -= front * 0.035 * g(0, -0.41, 0.2, 0.06)
    y += front * 0.018 * g(0, -0.44, 0.19, 0.018)
    y += front * 0.016 * (g(0.22, -0.32, 0.035, 0.12) + g(-0.22, -0.32, 0.035, 0.12))
    y += front * 0.02 * g(0, -0.56, 0.14, 0.04)
    v.co = (x * 0.084, y * 0.1, z * 0.118)
head.location = HEAD


def scalp(name, planes, mat, lift, thickness):
    """A layer grown from the head's own surface (in the head's frame), cut clean by `planes` and lifted
    off it by `lift(co)`."""
    bm = bmesh.new()
    bm.from_mesh(head.data)
    cut(bm, planes)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * lift(v.co)
    o = solid(mesh_object(name, bm, mat), thickness)
    bm.free()
    o.location = HEAD
    return rig_part(o, mat, "Head", 35)


# The hairline curves up at the temples; the sides and nape are cropped short.
HAIRLINE = [plane((0, 0, 0.03), (0.22, 0.4, 1)), plane((0, 0, 0.03), (-0.22, 0.4, 1)), plane((0, 0, 0.045), (0, 0, 1))]


def hair_lift(co):
    """Cropped close at the sides, longer and tufted on top."""
    top = max(0.0, min(1.0, (co.z - 0.02) / 0.08))
    # Thinning to nothing at the hairline, so it doesn't end in a helmet's edge.
    edge = max(0.0, min(1.0, min(no.dot(co - at) for at, no in HAIRLINE) / 0.02))
    return edge * (0.0035 + 0.009 * top + max(0.0, noise.noise(co * 150.0)) * 0.006 * top)


# The hairline runs from high on the forehead down to the nape. (Stubble, the faded sides and the lips
# are painted into the wear texture.)
# Faded short at the sides and back, fuller on top.
parts.append(scalp("Hair", HAIRLINE, HAIR, hair_lift, 0.006))
parts.append(rig_part(head, SKIN, "Head", 180))
for x, s in SIDES:
    e = HEAD + Vector((x * 0.031, -0.077, 0.014))
    parts.append(ball(e + Vector((0, -0.002, 0)), (0.0128, 0.0085, 0.0078), EYE_WHITE, "Head"))
    parts.append(ball(e + Vector((0, -0.0092, 0)), (0.0056, 0.0025, 0.0056), EYE, "Head"))
    parts.append(ball(e + Vector((0, -0.0108, 0)), (0.0025, 0.001, 0.0025), PUPIL, "Head"))
    parts.append(ball(e + Vector((0, -0.006, 0.017)), (0.019, 0.007, 0.0042), HAIR, "Head", rot=(0, -0.2 * x, 0)))
    parts.append(ball(HEAD + Vector((x * 0.083, 0.006, 0.0)), (0.012, 0.022, 0.032), SKIN, "Head"))

# The head is sculpted at true size, then scaled up a little about the neck, the way the sheet pushes
# heads for readability.
for o in parts:
    for v in o.data.vertices:
        v.co = NECK_BASE + (v.co - NECK_BASE) * HEAD_SCALE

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
parts.append(rig_part(rim, METAL, "Chest", 60))
for x, s in SIDES:
    parts.append(ball((x * 0.08, -0.113, 1.49), (0.008, 0.005, 0.008), TEAL, "Chest"))
parts.append(ring((0, 0.012, 1.46), (0, 0, 0), 0.128, 0.012, ORANGE, "Chest", (1.15, 1.08, 1.0)))

# Chest unit: a dark box with a teal screen, two dials and a status light.
parts.append(plate((0, -0.2, 1.33), (0.15, 0.03, 0.075), DARK, "Chest", 0.01, rot=(math.radians(-8), 0, 0)))
parts.append(plate((-0.02, -0.217, 1.335), (0.07, 0.006, 0.04), TEAL, "Chest", 0.004, rot=(math.radians(-8), 0, 0)))
parts.append(rod((0.045, -0.214, 1.335), (0.045, -0.222, 1.335), 0.014, METAL, "Chest", 16))
parts.append(ball((0.11, -0.19, 1.37), (0.009, 0.006, 0.009), TEAL, "Chest"))

# Big rounded pauldrons, an orange band across each and piping round the rim; ribbed undersuit down
# the flanks and at the elbows.
for x, s in SIDES:
    tilt = (0, math.radians(-22 * x), 0)
    parts += dome((0.232 * x, 0.0, 1.405), (0.106, 0.116, 0.094), [plane((0, 0, -0.035), (0, 0, 1))], SHELL,
                  "UpperArm." + s, 0.014, tilt, PIPE)
    parts += dome((0.232 * x, 0.0, 1.405), (0.108, 0.118, 0.096),
                  [plane((0, 0, -0.03), (0, 0, 1)), plane((x * 0.035, 0, 0), (x, 0, 0)), plane((x * 0.062, 0, 0), (-x, 0, 0))],
                  ORANGE, "UpperArm." + s, 0.004, tilt)
    for k in range(4):
        garments += panel("Rib%s%d" % (s, k), lambda c, x=x: not on_arm(c) and c.x * x > 0,
                          [plane((x * 0.125, 0, 0), (x, 0, 0)), plane((0, 0, 1.065 + k * 0.05), (0, 0, 1)),
                           plane((0, 0, 1.09 + k * 0.05), (0, 0, -1))], 0.012, UNDER, 0.012)
    el = Vector(POINTS["elbow." + s][0])
    for k in range(-2, 3):
        parts.append(ring(el + Vector((x * k * -0.004, 0, k * 0.017)), (0, math.radians(-15 * x), 0), 0.05, 0.0075, UNDER, "UpperArm." + s))
    # Knee pads: charcoal domes outlined in orange.
    kn = Vector(POINTS["knee." + s][0])
    parts += dome(kn + Vector((0, -0.035, 0.0)), (0.078, 0.062, 0.088), [plane((0, 0.012, 0), (0, -1, 0))], UNDER,
                  "LowerLeg." + s, 0.02, pipe=PIPE)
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

# Belt with pouches front and back, a thigh holster on the right.
garments += panel("Belt", lambda c: not on_arm(c) and 0.9 < c.z < 1.06,
                  [plane((0, 0, 0.952), (0, 0, 1)), plane((0, 0, 0.998), (0, 0, -1))], 0.026, LEATHER, 0.018,
                  relief=lambda c: 0.003 * math.cos((c.z - 0.975) / 0.023 * math.pi / 2))
parts.append(plate((0, -0.168, 0.975), (0.06, 0.014, 0.05), METAL, "Hips", 0.006))
parts.append(plate((0, -0.176, 0.975), (0.036, 0.006, 0.026), DARK, "Hips", 0.004))
for x, s in SIDES:
    for k, (dx, dy) in enumerate(((0.09, -0.15), (0.16, -0.06), (0.12, 0.12))):
        parts.append(plate((x * dx, dy, 0.955), (0.055, 0.035, 0.065), LEATHER, "Hips", 0.012, rot=(0, 0, math.atan2(dy, x * dx) + math.pi / 2)))
parts.append(plate((-0.16, -0.03, 0.82), (0.04, 0.08, 0.15), LEATHER, "UpperLeg.R", 0.014))
parts.append(ring((-0.106, -0.012, 0.79), (0, 0, 0), 0.1, 0.008, LEATHER, "UpperLeg.R", (1.0, 1.04, 1.0)))

# The life-support pack: a dark frame, two tall silver tanks strapped to it with valves on top, hoses
# looping up to the collar.
parts.append(plate((0, 0.19, 1.29), (0.27, 0.045, 0.31), UNDER, "Chest", 0.018))
for x, s in SIDES:
    parts.append(rod((x * 0.072, 0.265, 1.14), (x * 0.072, 0.265, 1.44), 0.064, METAL, "Chest", 28))
    parts.append(ball((x * 0.072, 0.265, 1.44), (0.064, 0.064, 0.036), METAL, "Chest"))
    parts.append(ball((x * 0.072, 0.265, 1.14), (0.064, 0.064, 0.036), METAL, "Chest"))
    for z in (1.2, 1.38):
        parts.append(ring((x * 0.072, 0.265, z), (0, 0, 0), 0.066, 0.009, DARK, "Chest"))
    parts.append(rod((x * 0.072, 0.265, 1.47), (x * 0.072, 0.265, 1.5), 0.016, DARK, "Chest", 12))
    parts.append(rod((x * 0.072, 0.265, 1.5), (x * 0.072, 0.265, 1.515), 0.024, METAL, "Chest", 12))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.068, minor_radius=0.012, major_segments=24, minor_segments=8)
    loop = bpy.context.active_object
    loop.rotation_euler = (0, math.pi / 2, 0)
    loop.location = (x * 0.072, 0.205, 1.53)
    parts.append(rig_part(loop, DARK, "Chest", 60))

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
arm_data = bpy.data.armatures.new("Rig")
rig = link(bpy.data.objects.new("Rig", arm_data))
select_only(rig)
bpy.ops.object.mode_set(mode="EDIT")
BONES = {"Hips": ("hips", "spine", None), "Spine": ("spine", "chest", "Hips"), "Chest": ("chest", "neck", "Spine"),
         "Neck": ("neck", "head", "Chest"), "Head": ("head", "head_top", "Neck")}
for _x, s in SIDES:
    BONES.update({
        "UpperArm." + s: ("shoulder." + s, "elbow." + s, "Chest"),
        "LowerArm." + s: ("elbow." + s, "wrist." + s, "UpperArm." + s),
        "Hand." + s: ("wrist." + s, "hand." + s, "LowerArm." + s),
        "UpperLeg." + s: ("thigh." + s, "knee." + s, "Hips"),
        "LowerLeg." + s: ("knee." + s, "ankle." + s, "UpperLeg." + s),
        "Foot." + s: ("ankle." + s, "toe." + s, "LowerLeg." + s),
    })
for name, (a, b, parent) in BONES.items():
    e = arm_data.edit_bones.new(name)
    e.head = J[a]
    e.tail = J[b]
    if parent:
        e.parent = arm_data.edit_bones[parent]
        e.use_connect = name.startswith(("Lower", "Hand", "Foot", "Spine", "Chest", "Neck", "Head"))
bpy.ops.armature.select_all(action="SELECT")
bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
bpy.ops.object.mode_set(mode="OBJECT")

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

# Animations, keyed on the bones at 30 fps. Bone X turns a limb: negative swings it forward (legs, arms,
# a leaning spine), positive folds a knee back; Y twists along the bone. Degrees; "Hips.z" bobs the body.
FPS = 30
bpy.context.scene.render.fps = FPS
for pb in rig.pose.bones:
    pb.rotation_mode = "XYZ"


def mirror(pose):
    out = {}
    for k, v in pose.items():
        if k.endswith(".L"):
            out[k[:-2] + ".R"] = v
        elif k.endswith(".R"):
            out[k[:-2] + ".L"] = v
        else:
            out[k] = v
    return out


def action(name, keys):
    """keys: [(frame, {bone: (x, y, z) degrees | "Hips.z": metres})]; the last frame closes a loop."""
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    bones = set()
    for _f, pose in keys:
        bones |= set(pose)
    for frame, pose in keys:
        for b in bones:
            if b == "Hips.z":
                pb = rig.pose.bones["Hips"]
                pb.location = (0, 0, 0)
                # The hips bone points up its own Y: a bob is along Y.
                pb.location.y = pose.get(b, 0.0)
                pb.keyframe_insert("location", frame=frame)
                continue
            pb = rig.pose.bones[b]
            x, y, z = pose.get(b, (0, 0, 0))
            pb.rotation_euler = (math.radians(x), math.radians(y), math.radians(z))
            pb.keyframe_insert("rotation_euler", frame=frame)
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
    rig.animation_data.action = None


# The arms are modelled held out from the body: every pose brings them in to hang at the sides (the
# clips' upper-arm angles are on top of this) and bends the elbows a little.
REST = {"UpperArm.L": (0, 0, 14), "UpperArm.R": (0, 0, -14), "LowerArm.L": (-12, 0, 0), "LowerArm.R": (-12, 0, 0)}


def pose(**kw):
    p = dict(REST)
    for k, v in kw.items():
        bone = k.replace("_L", ".L").replace("_R", ".R")
        p[bone] = tuple(a + b for a, b in zip(REST[bone], v)) if bone.startswith("UpperArm") else v
    return p


action("Idle", [
    (1, pose()),
    (30, pose(Chest=(-3, 0, 0), Neck=(2, 6, 0), UpperArm_L=(2, 0, -10), UpperArm_R=(2, 0, 10))),
    (61, pose()),
])
contact = pose(UpperLeg_L=(-28, 0, 0), LowerLeg_L=(6, 0, 0), Foot_L=(18, 0, 0), UpperLeg_R=(22, 0, 0),
               LowerLeg_R=(14, 0, 0), Foot_R=(-10, 0, 0), UpperArm_L=(20, 0, -8), UpperArm_R=(-22, 0, 8),
               Spine=(0, 6, 0), **{"Hips.z": -0.025})
passing = pose(UpperLeg_L=(-4, 0, 0), LowerLeg_L=(8, 0, 0), UpperLeg_R=(-6, 0, 0), LowerLeg_R=(48, 0, 0),
               Foot_R=(-15, 0, 0), **{"Hips.z": 0.012})
action("Walk", [(1, contact), (9, passing), (17, mirror(contact)), (25, mirror(passing)), (33, contact)])
stride = pose(UpperLeg_L=(-48, 0, 0), LowerLeg_L=(18, 0, 0), Foot_L=(20, 0, 0), UpperLeg_R=(32, 0, 0),
              LowerLeg_R=(70, 0, 0), UpperArm_L=(38, 0, -10), UpperArm_R=(-42, 0, 10), LowerArm_L=(-75, 0, 0),
              LowerArm_R=(-80, 0, 0), Spine=(-12, 10, 0), **{"Hips.z": -0.04})
float_ = pose(UpperLeg_L=(-10, 0, 0), LowerLeg_L=(30, 0, 0), UpperLeg_R=(-14, 0, 0), LowerLeg_R=(95, 0, 0),
              LowerArm_L=(-75, 0, 0), LowerArm_R=(-80, 0, 0), Spine=(-12, 0, 0), **{"Hips.z": 0.03})
action("Run", [(1, stride), (6, float_), (11, mirror(stride)), (16, mirror(float_)), (21, stride)])
action("Swing", [
    (1, pose()),
    (6, pose(UpperArm_R=(-155, 0, -12), LowerArm_R=(-70, 0, 0), Chest=(0, 16, 0), Spine=(5, 6, 0),
             UpperLeg_L=(-12, 0, 0), UpperArm_L=(-30, 0, -34))),
    (10, pose(UpperArm_R=(-35, 0, 4), LowerArm_R=(-8, 0, 0), Chest=(-8, -12, 0), Spine=(-14, -5, 0),
              UpperLeg_L=(-30, 0, 0), LowerLeg_L=(20, 0, 0), LowerLeg_R=(25, 0, 0), UpperArm_L=(20, 0, -29),
              **{"Hips.z": -0.04})),
    (17, pose()),
])
action("Jump", [
    (1, pose(UpperLeg_L=(-50, 0, 0), LowerLeg_L=(70, 0, 0), UpperLeg_R=(-20, 0, 0), LowerLeg_R=(45, 0, 0),
             UpperArm_L=(-40, 0, -49), UpperArm_R=(-40, 0, 49))),
    (11, pose(UpperLeg_L=(-45, 0, 0), LowerLeg_L=(65, 0, 0), UpperLeg_R=(-25, 0, 0), LowerLeg_R=(50, 0, 0),
              UpperArm_L=(-50, 0, -54), UpperArm_R=(-50, 0, 54))),
])
action("Block", [
    (1, pose(UpperArm_R=(-75, 0, -11), LowerArm_R=(-95, 0, 0), UpperArm_L=(-70, 0, 11), LowerArm_L=(-100, 0, 0),
             Spine=(-8, 0, 0), UpperLeg_L=(-15, 0, 0), LowerLeg_L=(15, 0, 0), LowerLeg_R=(20, 0, 0))),
    (11, pose(UpperArm_R=(-75, 0, -11), LowerArm_R=(-95, 0, 0), UpperArm_L=(-70, 0, 11), LowerArm_L=(-100, 0, 0),
              Spine=(-8, 0, 0), UpperLeg_L=(-15, 0, 0), LowerLeg_L=(15, 0, 0), LowerLeg_R=(20, 0, 0))),
])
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


def face_paint(nt, color):
    """`color` darkened by stubble along the jaw, chin and upper lip and by the cropped hair at the sides
    and back, tinted at the lips — all with soft edges, in the head's frame."""
    n = nt.nodes
    coord = n.new("ShaderNodeTexCoord")
    # Back into the frame the head was sculpted in, before it was scaled about the neck.
    from_neck = n.new("ShaderNodeVectorMath")
    from_neck.operation = "SUBTRACT"
    nt.links.new(coord.outputs["Object"], from_neck.inputs[0])
    from_neck.inputs[1].default_value = NECK_BASE
    unscale = n.new("ShaderNodeVectorMath")
    unscale.operation = "SCALE"
    nt.links.new(from_neck.outputs["Vector"], unscale.inputs[0])
    unscale.inputs["Scale"].default_value = 1.0 / HEAD_SCALE
    local = n.new("ShaderNodeVectorMath")
    local.operation = "ADD"
    nt.links.new(unscale.outputs["Vector"], local.inputs[0])
    local.inputs[1].default_value = NECK_BASE - HEAD
    xyz = n.new("ShaderNodeSeparateXYZ")
    nt.links.new(local.outputs["Vector"], xyz.inputs["Vector"])
    lx, ly, lz = xyz.outputs["X"], xyz.outputs["Y"], xyz.outputs["Z"]

    def math_node(op, a, b):
        m = n.new("ShaderNodeMath")
        m.operation = op
        for i, v in enumerate((a, b)):
            if isinstance(v, float):
                m.inputs[i].default_value = v
            else:
                nt.links.new(v, m.inputs[i])
        return m.outputs["Value"]

    def step(sock, a, b):
        m = n.new("ShaderNodeMapRange")
        m.clamp = True
        m.inputs["From Min"].default_value, m.inputs["From Max"].default_value = a, b
        nt.links.new(sock, m.inputs["Value"])
        return m.outputs["Result"]

    def tint(col, fac, rgb):
        mix = n.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        nt.links.new(fac, mix.inputs[0])
        nt.links.new(col, mix.inputs[6])
        mix.inputs[7].default_value = (*rgb, 1.0)
        return mix.outputs[2]

    on_head = step(lz, -0.125, -0.105)
    stubble = math_node("MULTIPLY", math_node("MULTIPLY", step(math_node("SUBTRACT", math_node("MULTIPLY", ly, 0.22), lz), 0.01, 0.026),
                                              step(ly, 0.04, 0.02)), on_head)
    speckle = n.new("ShaderNodeTexNoise")
    speckle.inputs["Scale"].default_value = 900.0
    nt.links.new(coord.outputs["Object"], speckle.inputs["Vector"])
    stubble = math_node("MULTIPLY", stubble, step(speckle.outputs["Fac"], 0.3, 0.6))
    fade = math_node("MULTIPLY", step(math_node("ADD", lz, math_node("MULTIPLY", ly, 0.8)), -0.004, 0.012), on_head)
    lip = math_node("MULTIPLY", math_node("MULTIPLY", step(math_node("ABSOLUTE", lx, 0.0), 0.024, 0.014),
                                          step(math_node("ABSOLUTE", math_node("ADD", lz, 0.052), 0.0), 0.011, 0.004)),
                    step(ly, -0.06, -0.075))
    color = tint(color, stubble, (0.36, 0.34, 0.36))
    color = tint(color, fade, (0.22, 0.19, 0.18))
    return tint(color, lip, (1.0, 0.72, 0.68))


baked = [m for m in body.data.materials if not m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value]
for m in baked:
    nt = m.node_tree
    out = nt.nodes["Material Output"]
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(face_paint(nt, wear_nodes(nt)) if m == SKIN else wear_nodes(nt), emit.inputs["Color"])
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
POSE = args[args.index("--pose") + 1] if "--pose" in args else "Idle:1"
rig.animation_data.action = bpy.data.actions[POSE.split(":")[0]]
bpy.context.scene.frame_set(int(POSE.split(":")[1]))

if PREVIEW:
    # A turntable sheet: front, three-quarter, side and back views on a grey floor, key and rim lit.
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.render.resolution_x = 540
    scene.render.resolution_y = 760
    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.36, 0.32, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.5
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=8)
    floor = bpy.context.active_object
    floor.data.materials.append(material("Floor", (0.35, 0.33, 0.32), 0.9))
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.5
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(45), 0, math.radians(-35))
    rim = link(bpy.data.objects.new("Rim", bpy.data.lights.new("Rim", "AREA")))
    rim.data.energy = 120
    rim.data.size = 2.0
    rim.location = (-1.5, 2.5, 2.4)
    rim.rotation_euler = (Vector((0, 0, 1.0)) - rim.location).to_track_quat("-Z", "Y").to_euler()
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.data.lens = 60
    scene.camera = cam
    for view, at in (("front", (0.0, -3.6, 1.15)), ("three_quarter", (2.4, -2.7, 1.25)), ("side", (3.6, 0.0, 1.15)),
                     ("back", (-0.6, 3.6, 1.2)), ("closeup", (0.7, -1.35, 1.6)), ("face", (0.22, -0.62, 1.69))):
        cam.location = at
        target = Vector((0, 0, {"closeup": 1.55, "face": 1.66}.get(view, 0.92)))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = "%s/%s.png" % (PREVIEW, view)
        bpy.ops.render.render(write_still=True)

select_only(rig)
body.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_apply=True, export_animations=True,
                          export_animation_mode="ACTIONS", export_image_format="JPEG")
print("wrote", OUT)
