# Builds the pilot: a smooth body grown from a stick skeleton (skin + subdivision), hard-suit parts on
# top, a named rig with automatic weights for the body and rigid weights for the parts, then exports
# godot/art/pilot.glb. Run: blender -b -P tools/blender/pilot.py -- [--preview out.png]
import math
import sys

import bpy
from mathutils import Vector

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/pilot.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)


# Materials. "Shell" is the hard suit, recoloured in game by the suit worn.
def material(name, color, rough, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = 1.5
    return m


SUIT = material("Suit", (0.16, 0.18, 0.22), 0.8)
SHELL = material("Shell", (0.86, 0.87, 0.88), 0.4, 0.15)
DARK = material("Dark", (0.06, 0.065, 0.075), 0.55, 0.4)
ACCENT = material("Accent", (0.95, 0.45, 0.08), 0.5)
VISOR = material("Visor", (0.02, 0.08, 0.1), 0.05, 0.6, emit=(0.15, 0.7, 0.6))

# The skeleton the body grows from: joint -> (position, skin radius x, y). Facing -Y, Z up, metres.
J = {
    "hips": ((0, 0, 0.97), 0.15, 0.11),
    "spine": ((0, 0.01, 1.13), 0.135, 0.1),
    "chest": ((0, 0.0, 1.31), 0.17, 0.115),
    "neck": ((0, 0.01, 1.49), 0.06, 0.06),
    "head": ((0, 0.0, 1.6), 0.07, 0.07),
}
for s, x in (("L", 1), ("R", -1)):
    J.update({
        "shoulder." + s: ((0.2 * x, 0.01, 1.43), 0.07, 0.07),
        "elbow." + s: ((0.31 * x, 0.03, 1.17), 0.055, 0.055),
        "wrist." + s: ((0.37 * x, 0.0, 0.94), 0.042, 0.042),
        "hand." + s: ((0.39 * x, -0.01, 0.86), 0.045, 0.035),
        "thigh." + s: ((0.1 * x, 0.0, 0.92), 0.1, 0.1),
        "knee." + s: ((0.11 * x, -0.01, 0.52), 0.07, 0.072),
        "ankle." + s: ((0.11 * x, 0.02, 0.11), 0.058, 0.058),
        "toe." + s: ((0.11 * x, -0.1, 0.05), 0.045, 0.03),
    })
EDGES = [("hips", "spine"), ("spine", "chest"), ("chest", "neck"), ("neck", "head")]
for s in ("L", "R"):
    EDGES += [("chest", "shoulder." + s), ("shoulder." + s, "elbow." + s), ("elbow." + s, "wrist." + s),
              ("wrist." + s, "hand." + s), ("hips", "thigh." + s), ("thigh." + s, "knee." + s),
              ("knee." + s, "ankle." + s), ("ankle." + s, "toe." + s)]


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


# The body: skin modifier over the skeleton, smoothed, applied.
names = list(J)
mesh = bpy.data.meshes.new("Body")
mesh.from_pydata([J[n][0] for n in names], [(names.index(a), names.index(b)) for a, b in EDGES], [])
body = link(bpy.data.objects.new("Pilot", mesh))
skin = body.modifiers.new("Skin", "SKIN")
skin.use_smooth_shade = True
for i, n in enumerate(names):
    v = mesh.skin_vertices[0].data[i]
    v.radius = (J[n][1], J[n][2])
    v.use_root = n == "hips"
body.modifiers.new("Smooth", "SUBSURF").levels = 2
select_only(body)
bpy.ops.object.convert(target="MESH")
body.data.materials.append(SUIT)
bpy.ops.object.shade_smooth()

# The rig: named bones from joint to joint.
arm_data = bpy.data.armatures.new("Rig")
rig = link(bpy.data.objects.new("Rig", arm_data))
select_only(rig)
bpy.ops.object.mode_set(mode="EDIT")
BONES = {"Hips": ("hips", "spine", None), "Spine": ("spine", "chest", "Hips"), "Chest": ("chest", "neck", "Spine"),
         "Neck": ("neck", "head", "Chest")}
for s in ("L", "R"):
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
    e.head = J[a][0]
    e.tail = J[b][0]
    if parent:
        e.parent = arm_data.edit_bones[parent]
        e.use_connect = name.startswith(("Lower", "Hand", "Foot", "Spine", "Chest", "Neck"))
head_bone = arm_data.edit_bones.new("Head")
head_bone.head = J["head"][0]
head_bone.tail = (0, 0, 1.78)
head_bone.parent = arm_data.edit_bones["Neck"]
head_bone.use_connect = True
# Roll the limbs so each bends about its own X: knees and elbows fold the natural way.
bpy.ops.armature.select_all(action="SELECT")
bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
bpy.ops.object.mode_set(mode="OBJECT")

# Body weights from the bones' heat.
select_only(body)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")


# Hard-suit parts, each riding one bone rigidly.
def part(prim, mat, bone, loc, scale=(1, 1, 1), rot=(0, 0, 0), bevel=0.0, **kw):
    getattr(bpy.ops.mesh, "primitive_" + prim + "_add")(location=loc, rotation=rot, **kw)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 3
        bpy.ops.object.modifier_apply(modifier="Bevel")
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    g = o.vertex_groups.new(name=bone)
    g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o


parts = [
    # Helmet, visor, and a ring where it seals onto the suit.
    part("uv_sphere", SHELL, "Head", (0, 0.005, 1.66), (1.0, 1.04, 1.08), segments=32, ring_count=16, radius=0.165),
    part("uv_sphere", VISOR, "Head", (0, -0.1, 1.665), (0.8, 0.5, 0.5), segments=32, ring_count=16, radius=0.165),
    part("torus", DARK, "Head", (0, -0.115, 1.665), (1.08, 1.0, 1.0), rot=(math.pi / 2, 0, 0), major_radius=0.128, minor_radius=0.016),
    part("torus", DARK, "Neck", (0, 0.005, 1.5), (1.0, 1.0, 1.0), major_radius=0.1, minor_radius=0.03),
    part("cylinder", DARK, "Head", (0.12, 0.06, 1.8), (1, 1, 1), radius=0.008, depth=0.18),
    # Chest plate and the life-support pack with its tanks.
    part("cube", SHELL, "Chest", (0, -0.105, 1.31), (0.18, 0.045, 0.14), bevel=0.03),
    part("cube", SHELL, "Spine", (0, -0.1, 1.13), (0.13, 0.03, 0.06), bevel=0.02),
    part("cube", ACCENT, "Chest", (0, -0.137, 1.34), (0.06, 0.01, 0.025), bevel=0.005),
    part("cube", DARK, "Chest", (0, 0.17, 1.3), (0.16, 0.08, 0.2), bevel=0.03),
    part("cylinder", SHELL, "Chest", (0.075, 0.25, 1.3), (1, 1, 1), radius=0.055, depth=0.36),
    part("cylinder", SHELL, "Chest", (-0.075, 0.25, 1.3), (1, 1, 1), radius=0.055, depth=0.36),
    # A belt.
    part("torus", DARK, "Hips", (0, 0.0, 1.02), (1.08, 0.82, 1.0), major_radius=0.145, minor_radius=0.03),
]
for s, x in (("L", 1), ("R", -1)):
    parts += [
        part("uv_sphere", SHELL, "UpperArm." + s, (0.215 * x, 0.01, 1.46), (1.25, 1.1, 0.8), radius=0.085),
        part("cylinder", SHELL, "LowerArm." + s, (0.345 * x, 0.015, 1.04), (1, 1, 1), rot=(0, -0.25 * x, 0), radius=0.055, depth=0.16),
        part("uv_sphere", DARK, "Hand." + s, (0.39 * x, -0.01, 0.87), (0.9, 0.75, 1.15), radius=0.055),
        part("cube", SHELL, "UpperLeg." + s, (0.105 * x, -0.07, 0.74), (0.07, 0.03, 0.12), bevel=0.02),
        part("uv_sphere", SHELL, "LowerLeg." + s, (0.11 * x, -0.07, 0.52), (1, 0.6, 1.1), radius=0.065),
        part("cube", SHELL, "LowerLeg." + s, (0.11 * x, -0.06, 0.3), (0.06, 0.025, 0.13), bevel=0.02),
        part("torus", ACCENT, "UpperArm." + s, (0.26 * x, 0.02, 1.3), (1, 1, 1), rot=(0, 0.4 * x, 0), major_radius=0.06, minor_radius=0.012),
        part("cube", DARK, "Foot." + s, (0.11 * x, -0.04, 0.07), (0.07, 0.14, 0.07), bevel=0.03),
        part("cube", ACCENT, "Foot." + s, (0.11 * x, -0.17, 0.08), (0.06, 0.02, 0.03), bevel=0.01),
    ]
# One skinned mesh: the parts join the body, keeping their bone groups.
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
POSE = args[args.index("--pose") + 1] if "--pose" in args else None
if POSE:
    rig.animation_data.action = bpy.data.actions[POSE.split(":")[0]]
    bpy.context.scene.frame_set(int(POSE.split(":")[1]))

if PREVIEW:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.render.resolution_x = 720
    scene.render.resolution_y = 720
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.42, 0.33, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.location = (1.6, -2.6, 1.45)
    look = Vector((0, 0, 0.95)) - cam.location
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 55
    scene.camera = cam
    scene.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)

select_only(rig)
body.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_apply=True, export_animations=True,
                          export_animation_mode="ACTIONS")
print("wrote", OUT)
