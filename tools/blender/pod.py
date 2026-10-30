# Builds the crashed landing pod — a capsule turned on a lathe (scorched heat shield, conical hull,
# rounded nose), ribs and an orange band, a recessed hatch lit from inside with its door hanging open,
# portholes, thruster blocks, fins, a snapped antenna — and a torn hull plate for the debris around it.
# Exports godot/art/pod.glb; parts are in the pod's own frame (y along its axis, hatch facing +z) and
# painted in game by material slot: "Hull", "Scorch", "Dark", "Accent", "Glow".
# Run: blender -b -P tools/blender/pod.py -- [--preview out.png]
import math
import sys

import bpy
from mathutils import Vector

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/pod.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)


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


HULL = material("Hull", (0.86, 0.87, 0.88), 0.4, 0.3)
SCORCH = material("Scorch", (0.12, 0.1, 0.09), 0.8, 0.2)
DARK = material("Dark", (0.06, 0.065, 0.075), 0.5, 0.5)
ACCENT = material("Accent", (0.95, 0.45, 0.08), 0.5)
GLOW = material("Glow", (0.3, 1.0, 0.8), 0.3, emit=(0.3, 1.0, 0.8))


def g(x, y, z):
    """A point in the game's frame (y up the pod's axis, z out of the hatch) in Blender's."""
    return (x, -z, y)


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def finish(o, mat, bevel=0.0, smooth=True):
    if bevel:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        select_only(o)
        bpy.ops.object.modifier_apply(modifier="Bevel")
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


def box(center, size, mat, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=g(*center), rotation=rot)
    o = bpy.context.active_object
    o.scale = (size[0], size[2], size[1])
    return finish(o, mat, bevel, smooth=False)


def cyl(a, b, radius, mat, verts=16, cap_radius=None):
    """A cylinder (or cone, with cap_radius) from game point `a` to `b`."""
    a, b = Vector(g(*a)), Vector(g(*b))
    if cap_radius is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=(b - a).length, location=(a + b) / 2)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=cap_radius, depth=(b - a).length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return finish(o, mat)


def ring(y, radius, width, mat):
    """A band round the hull at height `y`, standing just proud of it."""
    return cyl((0, y - width / 2, 0), (0, y + width / 2, 0), radius, mat, 48)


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


# The hull, turned from a profile of (radius, height up the axis).
PROFILE = [(0.0, -2.2), (1.5, -2.2), (1.62, -2.08), (1.6, -1.95), (1.42, -1.88), (1.4, -1.6), (1.38, -0.6),
           (1.3, 0.4), (1.12, 1.3), (0.85, 1.85), (0.55, 2.15), (0.36, 2.3), (0.36, 2.42), (0.0, 2.45)]
mesh = bpy.data.meshes.new("Lathe")
mesh.from_pydata([(r, 0, h) for r, h in PROFILE], [(i, i + 1) for i in range(len(PROFILE) - 1)], [])
hull = link(bpy.data.objects.new("Hull", mesh))
screw = hull.modifiers.new("Lathe", "SCREW")
screw.steps = 48
screw.render_steps = 48
screw.use_merge_vertices = True
screw.use_smooth_shade = True
select_only(hull)
bpy.ops.object.convert(target="MESH")
# The lathe's winding leaves the faces pointing in: turn them out.
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
hull = finish(hull, HULL)
# The heat shield below the hull's lip is scorched black.
hull.data.materials.append(SCORCH)
for f in hull.data.polygons:
    if f.center.z < -1.86:
        f.material_index = 1
parts = [hull]
# Ribs, the orange band, the docking collar at the nose.
parts += [ring(-1.6, 1.42, 0.07, DARK), ring(-0.6, 1.4, 0.06, DARK), ring(1.3, 1.14, 0.06, DARK),
          ring(-1.1, 1.405, 0.16, ACCENT), ring(2.36, 0.39, 0.1, DARK)]
# The hatch: a dark frame proud of the hull, the lit doorway inside, the door swung open on its hinge.
parts += [box((0, 0.35, 1.18), (1.15, 1.45, 0.36), DARK, bevel=0.05),
          box((0, 0.35, 1.365), (0.86, 1.16, 0.02), GLOW, bevel=0.0),
          box((0.83, 0.35, 1.62), (0.86, 1.16, 0.08), HULL, rot=(0, 0, 1.1), bevel=0.03)]
for y in (-0.05, 0.75):
    parts.append(cyl((0.45, y, 1.35), (0.62, y, 1.35), 0.04, DARK, 8))
# Portholes round the other side.
for a in (2.3, 3.0, 3.7):
    n = Vector((math.sin(a), 0, math.cos(a)))
    c = n * 1.31 + Vector((0, 0.5, 0))
    parts.append(cyl(tuple(c), tuple(c + n * 0.08), 0.2, DARK, 20))
    parts.append(cyl(tuple(c + n * 0.06), tuple(c + n * 0.09), 0.14, GLOW, 20))
# Four thruster blocks with their nozzles round the shoulder.
for i in range(4):
    a = i * math.pi / 2 + math.pi / 4
    n = Vector((math.sin(a), 0, math.cos(a)))
    c = n * 1.1 + Vector((0, 1.35, 0))
    side = Vector((math.cos(a), 0, -math.sin(a)))
    block = box(tuple(c + n * 0.06), (0.3, 0.28, 0.18), HULL, rot=(0, 0, a), bevel=0.04)
    parts.append(block)
    for s in (-1, 1):
        base = c + n * 0.1 + side * s * 0.15
        parts.append(cyl(tuple(base), tuple(base + side * s * 0.1), 0.035, DARK, 10, cap_radius=0.055))
# Fins round the base, one bent by the landing.
for i in range(3):
    a = math.tau * i / 3 + 0.5
    fin = box((math.cos(a) * 1.45, -1.35, math.sin(a) * 1.45), (0.08, 1.1, 0.6), SCORCH,
              rot=(0, 0.35 if i == 1 else 0.0, -a + math.pi / 2), bevel=0.02)
    parts.append(fin)
# The antenna: a snapped mast leaning off the nose, a small dish beside it.
parts.append(cyl((0.25, 2.2, 0.15), (0.75, 3.35, 0.7), 0.035, DARK, 8))
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.22, location=g(-0.42, 2.0, 0.2))
dish = bpy.context.active_object
dish.scale = (1, 1, 0.3)
dish.rotation_euler = (0.4, -0.6, 0)
parts.append(finish(dish, HULL))
pod = join("pod", parts)

# Debris: a torn, bent hull plate.
bpy.ops.mesh.primitive_grid_add(x_subdivisions=6, y_subdivisions=4, size=1.0)
plate = bpy.context.active_object
for v in plate.data.vertices:
    v.co.z = 0.18 * v.co.x * v.co.x + 0.05 * math.sin(v.co.y * 7.0)
    if v.co.x > 0.3 and v.co.y > 0.1:
        v.co.x -= 0.15
plate.scale = (0.8, 0.55, 1.0)
solid = plate.modifiers.new("Thick", "SOLIDIFY")
solid.thickness = 0.04
select_only(plate)
bpy.ops.object.modifier_apply(modifier="Thick")
finish(plate, HULL, smooth=False)
plate.name = plate.data.name = "pod_plate"

if PREVIEW:
    scene = bpy.context.scene
    show = link(bpy.data.objects.new("show", pod.data))
    show.rotation_euler = (0, math.pi / 2, 0.5)
    show.location = (0, 0, 1.0)
    pod.hide_render = plate.hide_render = True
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
    cam.location = (3.0, -7.5, 3.0)
    cam.rotation_euler = (Vector((0, 0, 1.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 35
    scene.camera = cam
    scene.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(show)

for o in bpy.context.scene.objects:
    o.select_set(o.type == "MESH")
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_apply=True, export_animations=False)
print("wrote", OUT, len(pod.data.vertices), "verts")
