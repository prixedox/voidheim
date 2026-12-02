# Moves the weighted pilot onto the shared engine's 17-bone skeleton, so the engine's BodyMesh drives it
# with the same motion capture and poses as Come Up's people (see ../engine/tools/people/make_person.py,
# which does the same for MakeHuman bodies). The engine's rest pose has the arms and legs hanging
# straight down and every bone at an identity rest rotation, facing -Z in Godot.
from math import pi

import bpy
from glb_joints import reorder_joints
from mathutils import Matrix, Vector

ENGINE_BONES = [
    "Pelvis", "Spine", "Chest", "Neck", "Head",
    "L_UpperArm", "L_Forearm", "L_Hand", "R_UpperArm", "R_Forearm", "R_Hand",
    "L_Thigh", "L_Shin", "L_Foot", "R_Thigh", "R_Shin", "R_Foot",
]
PARENT = {
    "Spine": "Pelvis", "Chest": "Spine", "Neck": "Chest", "Head": "Neck",
    "L_UpperArm": "Chest", "L_Forearm": "L_UpperArm", "L_Hand": "L_Forearm",
    "R_UpperArm": "Chest", "R_Forearm": "R_UpperArm", "R_Hand": "R_Forearm",
    "L_Thigh": "Pelvis", "L_Shin": "L_Thigh", "L_Foot": "L_Shin",
    "R_Thigh": "Pelvis", "R_Shin": "R_Thigh", "R_Foot": "R_Shin",
}
# Engine bone -> the pilot rig bone (pilot_anim.make_rig) whose head is its joint and whose weights it takes.
FROM = {"Pelvis": "Hips", "Spine": "Spine", "Chest": "Chest", "Neck": "Neck", "Head": "Head"}
for _side in ("L", "R"):
    FROM.update({_side + "_UpperArm": "UpperArm." + _side, _side + "_Forearm": "LowerArm." + _side,
                 _side + "_Hand": "Hand." + _side, _side + "_Thigh": "UpperLeg." + _side,
                 _side + "_Shin": "LowerLeg." + _side, _side + "_Foot": "Foot." + _side})
# Bones swung to hang straight down before binding, parents first.
STRAIGHTEN = ["UpperArm.L", "LowerArm.L", "Hand.L", "UpperArm.R", "LowerArm.R", "Hand.R",
              "UpperLeg.L", "LowerLeg.L", "UpperLeg.R", "LowerLeg.R"]
# The pilot faces -Y in Blender (+Z in Godot); the engine's people face -Z, so it turns round.
TURN = Matrix.Rotation(pi, 4, "Z")


def to_engine(rig, body, out_path):
    """Re-poses `body` (skinned to the pilot `rig`) into the engine's rest pose, binds it to the engine
    skeleton and exports it to `out_path` without animations."""
    _straighten(rig)
    joints = {name: TURN @ rig.matrix_world @ rig.pose.bones[src].head for name, src in FROM.items()}
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    for mod in list(body.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    world = body.matrix_world.copy()
    body.parent = None
    body.data.transform(TURN @ world)
    body.matrix_world = Matrix.Identity(4)
    bpy.data.objects.remove(rig)
    skeleton = _build_skeleton(joints)
    _rebind(body, skeleton)
    bpy.ops.object.select_all(action="DESELECT")
    skeleton.select_set(True)
    body.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out_path, use_selection=True, export_format="GLB",
                              export_animations=False, export_skins=True, export_yup=True,
                              export_apply=False, export_image_format="JPEG")
    reorder_joints(out_path, ENGINE_BONES)
    print("wrote", out_path)
    return skeleton


def _straighten(rig):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    down = Vector((0, 0, -1))
    for name in STRAIGHTEN:
        pb = rig.pose.bones[name]
        bpy.context.view_layer.update()
        turn = (pb.tail - pb.head).normalized().rotation_difference(down).to_matrix().to_4x4()
        head = pb.head.copy()
        pb.matrix = Matrix.Translation(head) @ turn @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")


def _build_skeleton(joints):
    data = bpy.data.armatures.new("Skeleton")
    skeleton = bpy.data.objects.new("Skeleton", data)
    bpy.context.scene.collection.objects.link(skeleton)
    bpy.context.view_layer.objects.active = skeleton
    bpy.ops.object.mode_set(mode="EDIT")
    for name in ENGINE_BONES:
        bone = data.edit_bones.new(name)
        bone.head = joints[name]
        # Straight up with no roll: the rest rotation in Godot is the identity, as BodyMesh's poses expect.
        bone.tail = joints[name] + Vector((0, 0, 0.08))
        bone.roll = 0.0
        if name in PARENT:
            bone.parent = data.edit_bones[PARENT[name]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return skeleton


def _rebind(mesh, skeleton):
    """Renames the pilot rig's vertex groups to the engine's bones and binds the mesh to `skeleton`."""
    to_engine_name = {src: name for name, src in FROM.items()}
    for g in mesh.vertex_groups:
        assert g.name in to_engine_name, "pilot vertex group %s has no engine bone" % g.name
        g.name = to_engine_name[g.name]
    mod = mesh.modifiers.new("Skeleton", "ARMATURE")
    mod.object = skeleton
    mesh.parent = skeleton
