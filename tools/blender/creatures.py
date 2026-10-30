# Builds the creatures' body parts — bug bodies (short and long), a bug head, a stalker's scythes, leg
# segments, and the grazer's body, head and legs — as static meshes in godot/art/creatures.glb.
# The game assembles and animates them (game/creatures/creature.gd) and paints them by material slot:
# "Shell" (the kind's colour; on a head, the glow of a wind-up), "Under" (darker) and "Eye".
# Parts are laid out in the game's frame at size 1 (x right, y up, z forward); limbs run from 0 to 1 up
# their own y with a base radius of 1, and the game stretches them between joints.
# Run: blender -b -P tools/blender/creatures.py -- [--preview out.png]
import math
import sys

import bpy
from mathutils import Vector

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/creatures.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, rough, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = 2.0
    return m


SHELL = material("Shell", (0.42, 0.33, 0.27), 0.4)
UNDER = material("Under", (0.18, 0.14, 0.12), 0.7)
EYE = material("Eye", (1.0, 0.8, 0.2), 0.2, emit=(1.0, 0.8, 0.2))


def g(x, y, z):
    """A point in the game's frame (y up, z forward) in Blender's (z up, -y forward)."""
    return (x, -z, y)


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_all(o):
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def tube(points, mat, scale=(1, 1, 1), pivot=None, levels=2):
    """A smooth tube grown along `points` [(game xyz, radius)], squashed by `scale` about `pivot`."""
    mesh = bpy.data.meshes.new("Tube")
    mesh.from_pydata([g(*p) for p, _r in points], [(i, i + 1) for i in range(len(points) - 1)], [])
    o = link(bpy.data.objects.new("Tube", mesh))
    skin = o.modifiers.new("Skin", "SKIN")
    skin.use_smooth_shade = True
    for i, (_p, r) in enumerate(points):
        mesh.skin_vertices[0].data[i].radius = (r, r)
    mesh.skin_vertices[0].data[0].use_root = True
    o.modifiers.new("Smooth", "SUBSURF").levels = levels
    select_only(o)
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.shade_smooth()
    if scale != (1, 1, 1):
        at = Vector(g(*(pivot or (0, 0, 0))))
        for v in o.data.vertices:
            d = v.co - at
            # Scale is given in the game's frame: x, y (up), z (forward).
            v.co = at + Vector((d.x * scale[0], d.y * scale[2], d.z * scale[1]))
    o.data.materials.append(mat)
    return o


def blob(center, radii, mat, segments=20, rings=12):
    """An ellipsoid with game-frame radii."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=g(*center))
    o = bpy.context.active_object
    o.scale = (radii[0], radii[2], radii[1])
    apply_all(o)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


def spike(base, tip, radius, mat):
    """A cone from `base` to `tip`."""
    a, b = Vector(g(*base)), Vector(g(*tip))
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=radius, radius2=0.0, depth=(b - a).length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    apply_all(o)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


def under_belly(o, below):
    """Faces facing down past `below` (a -1..0 dot with up) take the Under material."""
    if UNDER.name not in [m.name for m in o.data.materials]:
        o.data.materials.append(UNDER)
    slot = [m.name for m in o.data.materials].index(UNDER.name)
    for f in o.data.polygons:
        if f.normal.z < below:
            f.material_index = slot


def join(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    return o


def bug_body(name, long):
    """Thorax and a three-segment abdomen: a dark core under overlapping shell plates, spines down the back."""
    y = 0.55
    core = tube([((0, y + 0.01, 0.34 * long), 0.13), ((0, y, 0.05 * long), 0.27), ((0, y + 0.01, -0.17 * long), 0.16),
                 ((0, y + 0.02, -0.3 * long), 0.28), ((0, y + 0.02, -0.44 * long), 0.22), ((0, y + 0.02, -0.58 * long), 0.23),
                 ((0, y + 0.02, -0.72 * long), 0.17), ((0, y + 0.02, -0.86 * long), 0.17), ((0, y + 0.02, -1.04 * long), 0.04)],
                UNDER, scale=(1.3, 0.85, 1.0), pivot=(0, y, 0))
    parts = [core]
    # The thorax's shield, raised at the front edge, and one plate on each abdomen segment.
    parts.append(blob((0, y + 0.08, 0.06 * long), (0.37, 0.18, 0.33 * long), SHELL))
    parts.append(blob((0, y + 0.13, 0.3 * long), (0.26, 0.1, 0.12), SHELL))
    for b in range(3):
        k = 1.0 - b * 0.2
        parts.append(blob((0, y + 0.08 * k + 0.02, (-0.31 - b * 0.28) * long), (0.38 * k, 0.17 * k, 0.17 * long), SHELL))
    for p in parts[1:]:
        under_belly(p, -0.35)
    # Spines along the back, raked back.
    for r in range(4):
        z = (0.12 - r * 0.29) * long
        top = y + 0.24 - r * 0.03
        parts.append(spike((0, top - 0.06, z), (0, top + 0.16 - r * 0.03, z - 0.09), 0.045, UNDER))
    # Little spurs along the sides of the abdomen plates.
    for side in (-1, 1):
        for b in range(3):
            k = 1.0 - b * 0.2
            z = (-0.31 - b * 0.28) * long
            parts.append(spike((side * 0.33 * k, y + 0.05, z), (side * 0.45 * k, y + 0.04, z - 0.1), 0.035, SHELL))
    if long > 1.0:
        # A stalker's scythes: a forearm reared up from the shoulders, a curved blade hooking down in front.
        for side in (-1, 1):
            parts.append(tube([((side * 0.16, y + 0.05, 0.38 * long), 0.06), ((side * 0.26, y + 0.42, 0.55 * long), 0.055)], UNDER))
            parts.append(tube([((side * 0.26, y + 0.42, 0.55 * long), 0.06), ((side * 0.25, y + 0.46, 0.75 * long), 0.05),
                               ((side * 0.23, y + 0.3, 0.98 * long), 0.035), ((side * 0.2, y + 0.06, 1.05 * long), 0.008)],
                              SHELL, scale=(0.35, 1.0, 1.0), pivot=(side * 0.25, y + 0.4, 0.75 * long)))
    return join(name, parts)


def bug_head():
    """A head about its own centre: a domed shell, clustered eyes, hooked mandibles and antennae."""
    parts = [blob((0, 0, 0), (0.22, 0.17, 0.23), SHELL), blob((0, 0.06, -0.03), (0.2, 0.12, 0.2), SHELL)]
    under_belly(parts[0], -0.5)
    for side in (-1, 1):
        parts.append(blob((side * 0.13, 0.07, 0.15), (0.065, 0.06, 0.06), EYE))
        parts.append(blob((side * 0.07, 0.13, 0.17), (0.03, 0.03, 0.03), EYE, 10, 6))
        parts.append(tube([((side * 0.09, -0.08, 0.14), 0.045), ((side * 0.17, -0.1, 0.28), 0.032),
                           ((side * 0.08, -0.12, 0.4), 0.01)], UNDER, levels=1))
        parts.append(tube([((side * 0.06, 0.15, 0.15), 0.014), ((side * 0.16, 0.34, 0.3), 0.01),
                           ((side * 0.28, 0.42, 0.18), 0.004)], UNDER, levels=1))
    return join("bug_head", parts)


def boss_crown():
    """A boss's crest, about the head's centre: horns sweeping back off the brow and tall spines down the
    back of the long body (placed at the body's origin, so both share one part)."""
    parts = []
    for side in (-1, 1):
        parts.append(tube([((side * 0.1, 0.12, 0.08), 0.05), ((side * 0.2, 0.32, -0.02), 0.04),
                           ((side * 0.26, 0.48, -0.24), 0.025), ((side * 0.24, 0.52, -0.42), 0.006)], UNDER, levels=1))
        parts.append(tube([((side * 0.17, 0.05, 0.02), 0.035), ((side * 0.32, 0.14, -0.08), 0.025),
                           ((side * 0.4, 0.2, -0.24), 0.005)], UNDER, levels=1))
    parts.append(tube([((0, 0.15, 0.1), 0.045), ((0, 0.34, 0.0), 0.03), ((0, 0.42, -0.18), 0.006)], SHELL, levels=1))
    return join("boss_crown", parts)


def limb(name, points, mat, extras=(), base=1.0):
    """A limb up the game's y from 0 to 1, rescaled so its base radius is 1 (the game sets the real one)."""
    o = tube([((0, z, 0), r) for z, r in points], mat, levels=1)
    o = join(name, [o, *extras]) if extras else o
    o.name = o.data.name = name
    for v in o.data.vertices:
        v.co.x /= base
        v.co.y /= base
    return o


def bug_legs():
    limb("bug_leg_upper", [(0.0, 0.11), (0.5, 0.11), (0.9, 0.085), (1.0, 0.075)], SHELL,
         [blob((0, 1.0, 0), (0.1, 0.09, 0.1), UNDER, 12, 8)], base=0.11)
    spines = [spike((0.06, 0.32, 0), (0.17, 0.42, 0), 0.025, SHELL), spike((0.04, 0.6, 0), (0.12, 0.7, 0), 0.02, SHELL)]
    limb("bug_leg_lower", [(0.0, 0.1), (0.3, 0.085), (0.8, 0.045), (1.0, 0.01)], UNDER, spines, base=0.1)


def grazer():
    y = 0.95
    body = tube([((0, y + 0.08, -0.78), 0.05), ((0, y + 0.05, -0.5), 0.33), ((0, y - 0.04, -0.05), 0.4),
                 ((0, y + 0.02, 0.38), 0.37), ((0, y + 0.25, 0.62), 0.17), ((0, y + 0.55, 0.76), 0.11),
                 ((0, y + 0.76, 0.87), 0.095)], SHELL, scale=(1.05, 1.0, 1.0), pivot=(0, y, 0))
    # A shaggy ridge of a mane down the neck and over the shoulders.
    mane = [spike((0, y + 0.18 + i * 0.12, 0.45 + i * 0.08), (0, y + 0.3 + i * 0.12, 0.38 + i * 0.08), 0.06, UNDER) for i in range(5)]
    tail = tube([((0, y + 0.05, -0.75), 0.04), ((0, y - 0.25, -0.88), 0.05)], UNDER, levels=1)
    join("grazer_body", [body, tail, *mane])
    head = tube([((0, 0.02, -0.12), 0.11), ((0, 0.0, 0.05), 0.1), ((0, -0.04, 0.2), 0.07)], SHELL, scale=(0.95, 1.0, 1.0))
    parts = [head]
    for side in (-1, 1):
        parts.append(blob((side * 0.09, 0.06, 0.06), (0.03, 0.03, 0.03), EYE, 10, 6))
        parts.append(spike((side * 0.07, 0.08, -0.12), (side * 0.17, 0.2, -0.22), 0.035, SHELL))
        parts.append(tube([((side * 0.04, 0.1, -0.05), 0.022), ((side * 0.1, 0.24, -0.18), 0.016), ((side * 0.07, 0.36, -0.12), 0.006)],
                          UNDER, levels=1))
    parts.append(blob((0, -0.05, 0.22), (0.06, 0.04, 0.03), UNDER, 12, 8))
    join("grazer_head", parts)
    limb("grazer_leg_upper", [(0.0, 0.16), (0.45, 0.1), (1.0, 0.075)], SHELL, base=0.16)
    hoof = [tube([((0, 0.9, 0), 0.075), ((0, 1.0, 0), 0.08)], UNDER, levels=1)]
    limb("grazer_leg_lower", [(0.0, 0.08), (0.5, 0.05), (0.9, 0.055)], SHELL, hoof, base=0.08)


bug_body("bug_body", 1.0)
bug_body("bug_body_long", 1.5)
bug_head()
boss_crown()
bug_legs()
grazer()
for o in bpy.context.scene.objects:
    o.location = (0, 0, 0)
    print(o.name, len(o.data.vertices), "verts")

if PREVIEW:
    # Lay the parts out as the game assembles a crawler, a stalker and a grazer.
    def put(name, at, scale=(1, 1, 1), rot=(0, 0, 0)):
        src = bpy.data.objects[name]
        o = link(bpy.data.objects.new(name + "_show", src.data))
        o.location = at
        o.scale = scale
        o.rotation_euler = rot
        return o

    def bug(x, long, pairs):
        put("bug_body_long" if long > 1 else "bug_body", (x, 0, 0))
        put("bug_head", (x, -0.42 * long, 0.61))
        for i in range(pairs):
            for side in (-1, 1):
                hip = Vector((x + side * 0.28, -(0.15 - i * 0.32) * long, 0.55))
                knee = hip + Vector((side * 0.42, -0.05 * (1 - i), 0.28))
                foot = Vector((x + side * 0.62, -0.12 * (1 - i) * long, 0.0))
                for a, b, r, n in ((hip, knee, 0.055, "bug_leg_upper"), (knee, foot, 0.04, "bug_leg_lower")):
                    d = b - a
                    put(n, a, (r, r, d.length), d.to_track_quat("Z", "Y").to_euler())

    bug(-2.6, 1.0, 3)
    bug(0.0, 1.5, 2)
    put("grazer_body", (2.8, 0, 0))
    put("grazer_head", (2.8, -0.98, 1.75))
    for zf in (0.45, -0.45):
        for side in (-1, 1):
            hip = Vector((2.8 + side * 0.25, -zf, 0.85))
            knee = hip + Vector((0, -0.06, -0.45))
            foot = Vector((hip.x, -zf, 0.0))
            for a, b, r, n in ((hip, knee, 0.07, "grazer_leg_upper"), (knee, foot, 0.05, "grazer_leg_lower")):
                d = b - a
                put(n, a, (r, r, d.length), d.to_track_quat("Z", "Y").to_euler())
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.render.resolution_x = 1280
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
    cam.location = (3.0, -8.0, 3.2)
    cam.rotation_euler = (Vector((0.0, 0, 0.6)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 38
    scene.camera = cam
    for o in bpy.context.scene.objects:
        o.hide_render = o.type == "MESH" and "_show" not in o.name
    scene.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
    for o in list(bpy.context.scene.objects):
        if "_show" in o.name or o.type != "MESH":
            bpy.data.objects.remove(o)

for o in bpy.context.scene.objects:
    o.select_set(o.type == "MESH")
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_apply=True, export_animations=False)
print("wrote", OUT)
