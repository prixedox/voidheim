# Shared helpers for the build scripts that model hard-surface props (stations, machines): materials,
# the game-frame conversion, beveled boxes and cylinders, joining, a preview render and the glb export.
import math

import bpy
from mathutils import Vector


def material(name, color, rough, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = 3.0
    return m


def g(x, y, z):
    """A point in the game's frame (y up, z toward the player) in Blender's."""
    return (x, -z, y)


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def finish(o, mat, bevel=0.0, smooth=False):
    if bevel:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bv.limit_method = "ANGLE"
        select_only(o)
        bpy.ops.object.modifier_apply(modifier="Bevel")
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    o.data.materials.append(mat)
    return o


def box(center, size, mat, rot=(0, 0, 0), bevel=0.012):
    """A box with game-frame centre and size; `rot` is Blender euler."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=g(*center), rotation=rot)
    o = bpy.context.active_object
    o.scale = (size[0], size[2], size[1])
    return finish(o, mat, bevel)


def cyl(a, b, radius, mat, verts=20, top=None, bevel=0.0):
    """A cylinder, or a cone frustum with `top` radius, from game point `a` to `b`."""
    a, b = Vector(g(*a)), Vector(g(*b))
    if top is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=(b - a).length, location=(a + b) / 2)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=top, depth=(b - a).length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return finish(o, mat, bevel)


def join(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = o.data.name = name
    return o


def preview(path, objs, spacing, camera=(2.0, -5.5, 3.0), target=(0, 0, 1.0), lens=35):
    """Renders `objs` side by side `spacing` apart to `path`, then puts them back at the origin."""
    scene = bpy.context.scene
    for i, o in enumerate(objs):
        o.location = ((i - (len(objs) - 1) / 2) * spacing, 0, 0)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.42, 0.33, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.location = camera
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in objs:
        o.location = (0, 0, 0)


def export(path):
    for o in bpy.context.scene.objects:
        o.select_set(o.type == "MESH")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_animations=False)
    print("wrote", path)


def lathe(profile, mat, steps=48, thickness=0.0):
    """A shell turned about the game's y axis from `profile` [(radius, y)], faces turned outward and,
    with `thickness`, given walls so open ends don't show through."""
    mesh = bpy.data.meshes.new("Lathe")
    mesh.from_pydata([(r, 0, y) for r, y in profile], [(i, i + 1) for i in range(len(profile) - 1)], [])
    o = link(bpy.data.objects.new("Lathe", mesh))
    screw = o.modifiers.new("Lathe", "SCREW")
    screw.steps = screw.render_steps = steps
    screw.use_merge_vertices = True
    screw.use_smooth_shade = True
    select_only(o)
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    if thickness:
        solid = o.modifiers.new("Walls", "SOLIDIFY")
        solid.thickness = thickness
        bpy.ops.object.modifier_apply(modifier="Walls")
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o
