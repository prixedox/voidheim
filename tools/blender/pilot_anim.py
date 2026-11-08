# The pilot's rig, clips, preview sheet and export, shared by the build scripts that make a pilot body
# (pilot.py models one; pilot_scan.py takes a scanned one): bones named as the game expects, keyed at
# 30 fps, exported to godot/art/pilot.glb with the body as "Pilot".
import math

import bpy
from mathutils import Vector

SIDES = ((1, "L"), (-1, "R"))
FPS = 30


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def make_rig(J):
    """The armature from joint positions `J` (name -> point; see BONES for the names)."""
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
    return rig


def add_actions(rig, rest):
    """The game's clips — Idle, Walk, Run, Swing, Jump, Block — on `rig`. `rest` is the pose every clip
    starts from (bone -> degrees): it brings the modelled arms in to hang at the sides."""
    # Animations, keyed on the bones at 30 fps. Bone X turns a limb: negative swings it forward (legs, arms,
    # a leaning spine), positive folds a knee back; Y twists along the bone. Degrees; "Hips.z" bobs the body.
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



    def pose(**kw):
        p = dict(rest)
        for k, v in kw.items():
            bone = k.replace("_L", ".L").replace("_R", ".R")
            p[bone] = tuple(a + b for a, b in zip(rest[bone], v)) if bone.startswith("UpperArm") else v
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


def show_action(rig, spec):
    """Pose `rig` at "Action:frame"."""
    rig.animation_data.action = bpy.data.actions[spec.split(":")[0]]
    bpy.context.scene.frame_set(int(spec.split(":")[1]))


def preview(out_dir, floor_material):
    """A turntable sheet: front, three-quarter, side, back, chest and face views, key and rim lit."""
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
    floor.data.materials.append(floor_material)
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
        scene.render.filepath = "%s/%s.png" % (out_dir, view)
        bpy.ops.render.render(write_still=True)


def export(rig, meshes, path, image_format="JPEG"):
    select_only(rig)
    for m in meshes:
        m.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_animations=True,
                              export_animation_mode="ACTIONS", export_image_format=image_format)
    print("wrote", path)
