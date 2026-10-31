# Builds the pilot — a pioneer engineer modelled from art_refs/player.jpeg: a muscular body grown from
# an anatomical skeleton, a sculpted head with short hair and stubble, an off-white panelled work suit
# over a charcoal undersuit, an armoured yoke with orange trim, a tall helmet collar, a chest unit, a
# teal wrist display, a life-support pack, belt and holster, knee pads and tall boots — rigs it with named bones (automatic weights for everything that bends,
# rigid weights for hard parts), animates it, and exports godot/art/pilot.glb.
# Run: blender -b -P tools/blender/pilot.py -- [--preview out_dir] [--pose Action:frame]
import math
import random
import sys

import bmesh
import bpy
from mathutils import Vector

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
EYE = material("Eye", (0.04, 0.03, 0.02), 0.1)
EYE_WHITE = material("EyeWhite", (0.85, 0.82, 0.78), 0.3)
LIP = material("Lip", (0.55, 0.33, 0.27), 0.5)
HAIR = material("Hair", (0.05, 0.04, 0.035), 0.8)
STUBBLE = material("Stubble", (0.32, 0.24, 0.2), 0.9)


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
        "shin." + s: ((0.113 * x, 0.01, 0.22), 0.04, 0.04), "ankle." + s: ((0.115 * x, 0.015, 0.09), 0.035, 0.035),
        "ball." + s: ((0.115 * x, -0.085, 0.035), 0.04, 0.034), "toe." + s: ((0.115 * x, -0.135, 0.03), 0.031, 0.026),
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
    """Which part of the suit the body's surface at `c` is: skin at the neck, off-white panels on the
    torso front and back, upper arms, forearms, thighs and shins, charcoal undersuit at the flanks and
    joints, grey boots."""
    if c.z > 1.46:
        return SKIN
    if c.z < 0.41 and not on_arm(c):
        return BOOT
    if on_arm(c):
        return SHELL if (1.215 < c.z < 1.43 or 0.985 < c.z < 1.135) else UNDER
    if c.z < 0.97:
        return SHELL if (0.6 < c.z < 0.95 or 0.42 < c.z < 0.5) else UNDER
    return SHELL if (abs(c.x) < 0.11 or c.z < 1.0) else UNDER


SLOTS = [SKIN, SHELL, UNDER, BOOT]
body.data.materials.clear()
for m in SLOTS:
    body.data.materials.append(m)
for f in body.data.polygons:
    f.material_index = SLOTS.index(suit_paint(f.center))

garments = [
    # The armoured yoke over chest, shoulders and upper back, with an orange edge showing under it.
    garment("YokeEdge", lambda c: 1.205 < c.z < 1.25 and not on_arm(c), 0.028, ORANGE, 0.0, 0.008),
    garment("Yoke", lambda c: 1.235 < c.z < 1.46 and not on_arm(c), 0.03, SHELL, 0.0, 0.01),
    # Tall grey boots to just under the knee, bulkier than the leg.
    garment("Boots", lambda c: c.z < 0.41 and not on_arm(c), 0.022, BOOT, 0.0, 0.008),
]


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

# The head: a skull wider than the strong jaw, a squared chin, cheekbones, a brow ridge, a straight nose
# and sunk eye sockets.
bpy.ops.mesh.primitive_uv_sphere_add(segments=56, ring_count=40, radius=1.0)
head = bpy.context.active_object
for v in head.data.vertices:
    x, y, z = v.co.x, v.co.y, v.co.z
    front = max(0.0, -y)
    if z < 0.0:
        x *= 1.0 - 0.2 * (-z) ** 1.6
        y *= 1.0 - 0.1 * (-z)
        z *= 1.0 + 0.06 * front
    if y > 0.0:
        y *= 1.1
        z += 0.05 * y

    def g(cx, cz, wx, wz):
        return math.exp(-(((x - cx) / wx) ** 2 + ((z - cz) / wz) ** 2))

    y -= front * (0.26 * g(0, -0.1, 0.12, 0.24) + 0.1 * g(0, -0.74, 0.34, 0.16) + 0.08 * g(0, 0.3, 0.6, 0.09))
    y -= front * 0.06 * (g(0.5, -0.02, 0.18, 0.13) + g(-0.5, -0.02, 0.18, 0.13))
    y += front * 0.12 * (g(0.33, 0.13, 0.14, 0.1) + g(-0.33, 0.13, 0.14, 0.1))
    y -= front * 0.03 * g(0, -0.42, 0.18, 0.06)
    v.co = (x * 0.084, y * 0.1, z * 0.118)
head.location = HEAD
parts.append(rig_part(head, SKIN, "Head", 180))
for x, s in SIDES:
    e = HEAD + Vector((x * 0.031, -0.081, 0.015))
    parts.append(ball(e, (0.0135, 0.008, 0.0095), EYE_WHITE, "Head"))
    parts.append(ball(e + Vector((0, -0.007, 0)), (0.0068, 0.003, 0.0068), EYE, "Head"))
    parts.append(rod(e + Vector((-x * 0.016, -0.007, 0.02)), e + Vector((x * 0.015, -0.004, 0.024)), 0.0042, HAIR, "Head", 8))
    parts.append(ball(HEAD + Vector((x * 0.083, 0.006, 0.0)), (0.012, 0.022, 0.032), SKIN, "Head"))
parts.append(ball(HEAD + Vector((0, -0.09, -0.05)), (0.022, 0.008, 0.0065), LIP, "Head"))

# Hair: short and dark, cropped close at the sides; stubble along the jaw.
parts.append(shell(HEAD + Vector((0, 0.006, 0.01)), (0.088, 0.104, 0.12), HAIR, "Head",
                   lambda c: c.z > 0.1 + 0.9 * max(0.0, -c.y - 0.15) - 0.35 * max(0.0, c.y) and not (c.y < -0.5 and c.z < 0.55), 0.012))
parts.append(shell(HEAD + Vector((0, -0.002, -0.002)), (0.0855, 0.1015, 0.1195), STUBBLE, "Head",
                   lambda c: c.z < -0.3 and c.y < 0.2 and not (abs(c.x) < 0.3 and -0.5 < c.z < -0.3 and c.y < -0.6), 0.003))

# The helmet collar: a tall charcoal neck ring, higher at the back, an orange lip underneath.
bpy.ops.mesh.primitive_torus_add(major_radius=0.105, minor_radius=0.032, major_segments=48, minor_segments=12)
collar = bpy.context.active_object
for v in collar.data.vertices:
    v.co.z += 0.03 * max(0.0, v.co.y / 0.105) + (0.012 if v.co.z > 0 else 0.0)
collar.scale = (1.18, 1.1, 1.3)
collar.location = (0, 0.012, 1.495)
parts.append(rig_part(collar, UNDER, "Chest", 40))
parts.append(ring((0, 0.012, 1.46), (0, 0, 0), 0.128, 0.012, ORANGE, "Chest", (1.15, 1.08, 1.0)))

# Chest unit: a dark box with a teal screen, two dials and a status light.
parts.append(plate((0, -0.2, 1.33), (0.15, 0.03, 0.075), DARK, "Chest", 0.01, rot=(math.radians(-8), 0, 0)))
parts.append(plate((-0.02, -0.217, 1.335), (0.07, 0.006, 0.04), TEAL, "Chest", 0.004, rot=(math.radians(-8), 0, 0)))
parts.append(rod((0.045, -0.214, 1.335), (0.045, -0.222, 1.335), 0.014, METAL, "Chest", 16))
parts.append(ball((0.11, -0.19, 1.37), (0.009, 0.006, 0.009), TEAL, "Chest"))

# Pauldrons with an orange diagonal stripe; ribbed undersuit down the flanks and at the elbows.
for x, s in SIDES:
    parts.append(shell((0.225 * x, 0.0, 1.42), (0.09, 0.1, 0.075), SHELL, "UpperArm." + s, lambda c: c.z > -0.2,
                       0.014, rot=(0, math.radians(-25 * x), 0)))
    parts.append(shell((0.226 * x, 0.0, 1.421), (0.091, 0.101, 0.076), ORANGE, "UpperArm." + s,
                       lambda c, x=x: abs(c.x * x * 0.7 + c.z * 0.7 - 0.55) < 0.12 and c.z > -0.2, 0.016, rot=(0, math.radians(-25 * x), 0)))
    for k in range(4):
        parts.append(plate((x * 0.15, -0.01, 1.08 + k * 0.05), (0.02, 0.17, 0.016), UNDER, "Spine", 0.006))
    el = Vector(POINTS["elbow." + s][0])
    for k in (-1, 0, 1):
        parts.append(ring(el + Vector((0, 0, k * 0.024)), (0, math.radians(-15 * x), 0), 0.05, 0.01, UNDER, "UpperArm." + s))
    # Knee pads with orange bands above and below; an orange stripe across the thigh.
    kn = Vector(POINTS["knee." + s][0])
    parts.append(shell(kn + Vector((0, -0.04, 0.0)), (0.075, 0.06, 0.08), UNDER, "LowerLeg." + s, lambda c: c.y < 0.35, 0.02))
    parts.append(ring(kn + Vector((0, 0.0, 0.09)), (0, 0, 0), 0.078, 0.012, ORANGE, "UpperLeg." + s, (1.0, 1.05, 1.0)))
    parts.append(ring(kn + Vector((0, 0.01, -0.075)), (0, 0, 0), 0.07, 0.011, ORANGE, "LowerLeg." + s, (1.0, 1.05, 1.0)))
    parts.append(plate((x * 0.145, -0.07, 0.8), (0.07, 0.012, 0.022), ORANGE, "UpperLeg." + s, 0.005,
                       rot=(0, math.radians(30 * x), math.radians(-25 * x))))
    # Boots: orange toe and heel caps, a dark sole, straps with buckles.
    parts.append(plate((x * 0.115, -0.03, 0.014), (0.11, 0.26, 0.028), DARK, "Foot." + s, 0.008))
    parts.append(shell((x * 0.115, -0.11, 0.05), (0.06, 0.06, 0.045), ORANGE, "Foot." + s, lambda c: c.y < 0.1 and c.z > -0.3, 0.012))
    parts.append(shell((x * 0.115, 0.04, 0.06), (0.055, 0.04, 0.05), ORANGE, "Foot." + s, lambda c: c.y > 0.2 and c.z > -0.3, 0.01))
    parts.append(ring((x * 0.113, 0.012, 0.405), (0, 0, 0), 0.066, 0.012, DARK, "LowerLeg." + s, (1.0, 1.08, 1.0)))

# Left forearm gauntlet: a chunky teal display wrapped round the forearm.
fl = Vector(POINTS["fore.L"][0]).lerp(Vector(POINTS["wrist.L"][0]), 0.45)
parts.append(rod(fl + Vector((-0.012, 0.004, 0.055)), fl + Vector((0.012, -0.004, -0.045)), 0.058, DARK, "LowerArm.L", 20))
parts.append(plate(fl + Vector((0.044, -0.025, 0.0)), (0.016, 0.06, 0.08), TEAL, "LowerArm.L", 0.006, rot=(0, math.radians(-14), math.radians(-30))))
parts.append(plate(fl + Vector((-0.01, -0.055, 0.0)), (0.05, 0.012, 0.07), TEAL, "LowerArm.L", 0.004, rot=(0, math.radians(-14), 0)))
for x, s in SIDES:
    wr = Vector(POINTS["wrist." + s][0])
    parts.append(ring(wr + Vector((0, 0, 0.035)), (0, math.radians(-12 * x), 0), 0.046, 0.012, UNDER, "LowerArm." + s))

# Belt with pouches front and back, a thigh holster on the right.
parts.append(ring((0, 0.0, 0.975), (0, 0, 0), 0.16, 0.022, LEATHER, "Hips", (1.12, 0.9, 1.0)))
parts.append(plate((0, -0.162, 0.975), (0.05, 0.012, 0.04), METAL, "Hips", 0.006))
for x, s in SIDES:
    for k, (dx, dy) in enumerate(((0.09, -0.15), (0.16, -0.06), (0.12, 0.12))):
        parts.append(plate((x * dx, dy, 0.955), (0.055, 0.035, 0.065), LEATHER, "Hips", 0.012, rot=(0, 0, math.atan2(dy, x * dx) + math.pi / 2)))
parts.append(plate((-0.16, -0.03, 0.82), (0.04, 0.08, 0.15), LEATHER, "UpperLeg.R", 0.014))
parts.append(ring((-0.106, -0.012, 0.79), (0, 0, 0), 0.1, 0.008, LEATHER, "UpperLeg.R", (1.0, 1.04, 1.0)))

# The life-support pack: a frame, two silver tanks, hoses looping up to the collar.
parts.append(plate((0, 0.185, 1.3), (0.24, 0.04, 0.26), UNDER, "Chest", 0.015))
for x, s in SIDES:
    parts.append(rod((x * 0.065, 0.25, 1.17), (x * 0.065, 0.25, 1.43), 0.055, METAL, "Chest", 24))
    parts.append(ball((x * 0.065, 0.25, 1.43), (0.055, 0.055, 0.03), METAL, "Chest"))
    parts.append(ball((x * 0.065, 0.25, 1.17), (0.055, 0.055, 0.03), METAL, "Chest"))
    parts.append(ring((x * 0.065, 0.25, 1.3), (0, 0, 0), 0.057, 0.008, DARK, "Chest"))
    parts.append(rod((x * 0.065, 0.25, 1.46), (x * 0.065, 0.25, 1.5), 0.012, DARK, "Chest", 10))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.06, minor_radius=0.011, major_segments=24, minor_segments=8)
    loop = bpy.context.active_object
    loop.rotation_euler = (0, math.pi / 2, 0)
    loop.location = (x * 0.065, 0.2, 1.52)
    parts.append(rig_part(loop, DARK, "Chest", 60))

# Gloves: fingerless charcoal gloves, bare fingertips.
for x, s in SIDES:
    wr = Vector(POINTS["wrist." + s][0])
    parts.append(rod(wr + Vector((0, 0, 0.025)), wr + Vector((0.005 * x, -0.002, -0.025)), 0.038, UNDER, "Hand." + s, 20, top=0.033))
    palm = wr + Vector((0.012 * x, -0.004, -0.06))
    parts.append(plate(palm, (0.032, 0.078, 0.078), UNDER, "Hand." + s, 0.014, rot=(0, math.radians(-10 * x), 0)))
    for f in range(4):
        base = palm + Vector((0.002 * x, -0.028 + f * 0.018, -0.036))
        mid = base + Vector((-0.002 * x, -0.006, -0.03 + abs(f - 1.5) * 0.004))
        tip = mid + Vector((-0.003 * x, -0.013, -0.022))
        parts.append(rod(base, mid, 0.0098, UNDER, "Hand." + s, 10))
        parts.append(rod(mid, tip, 0.0085, SKIN, "Hand." + s, 10, top=0.0075))
    th = palm + Vector((-0.014 * x, -0.032, 0.006))
    parts.append(rod(th, th + Vector((-0.012 * x, -0.02, -0.022)), 0.011, UNDER, "Hand." + s, 10))
    parts.append(rod(th + Vector((-0.012 * x, -0.02, -0.022)), th + Vector((-0.016 * x, -0.03, -0.035)), 0.0095, SKIN, "Hand." + s, 10))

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

# Everything that bends — body and clothes — gets weights from the bones' heat, as one mesh so the
# clothes bend exactly with the skin under them.
for o in bpy.context.scene.objects:
    o.select_set(False)
for g in garments:
    g.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
select_only(body)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")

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
                     ("back", (-0.6, 3.6, 1.2)), ("closeup", (0.7, -1.35, 1.6))):
        cam.location = at
        target = Vector((0, 0, 1.55 if view == "closeup" else 0.92))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = "%s/%s.png" % (PREVIEW, view)
        bpy.ops.render.render(write_still=True)

select_only(rig)
body.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_apply=True, export_animations=True,
                          export_animation_mode="ACTIONS")
print("wrote", OUT)
