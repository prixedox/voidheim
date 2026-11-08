# Builds the creatures' body parts — the crawler's body, head and legs (after art_refs/concepts/crawler.jpeg),
# the long bug body of stalkers and bosses with its head, a stalker's scythes and leg segments, and the
# grazer's body, head and legs — as static meshes in godot/art/creatures.glb.
# The game assembles and animates them (game/creatures/creature.gd) and paints them by material slot:
# "Shell" (the kind's colour; on a head, the glow of a wind-up), "Under" (darker) and "Eye". The crawler's
# parts also carry their wear in vertex colours (grime in red, scuffs in green), which the game's surface
# shader reads.
# Parts are laid out in the game's frame at size 1 (x right, y up, z forward); limbs run from 0 to 1 up
# their own y with a base radius of 1, and the game stretches them between joints.
# Run: blender -b -P tools/blender/creatures.py -- [--preview out.png]
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import RIDGED, arch, carved, horn, rounded, soft, surface, sweep, torus, wear  # noqa: E402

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


# The crawler, after art_refs/concepts/crawler.jpeg: a low, six-legged bug under thick plates carved
# with flat facets and softly bevelled edges — a shield and two spined plates over the thorax, a banded
# abdomen — dark joints and gaps between them, a head of eight amber eyes over hooked mandibles, and
# chunky legs of a thigh, a shin and a claw.


# The crawler's outline along its length, at size 1: (z, centre height, half width, half height).
THORAX = [(-0.17, 0.5, 0.41, 0.29), (0.0, 0.5, 0.43, 0.31), (0.34, 0.5, 0.43, 0.31), (0.5, 0.51, 0.4, 0.29),
          (0.63, 0.53, 0.32, 0.22), (0.71, 0.56, 0.22, 0.14)]


def thorax(z):
    """The thorax's centre height, half width and half height at `z`."""
    for (z0, *a), (z1, *b) in zip(THORAX, THORAX[1:]):
        if z0 <= z <= z1:
            f = (z - z0) / (z1 - z0)
            return [p + (q - p) * f for p, q in zip(a, b)]
    raise ValueError("z %.2f is off the thorax" % z)


def abdomen(z):
    """The abdomen's centre height, half width and half height at `z`: an egg behind the thorax."""
    s = max(0.0, 1.0 - ((z + 0.52) / 0.57) ** 2) ** 0.42
    return [0.6, max(0.04, 0.42 * s), max(0.03, 0.34 * s)]


def crawler_body():
    """Thorax and abdomen on the ground at the origin, facing +z."""
    # A dark core just inside the plates fills the gaps between them.
    core = [(z, *[k * m for k, m in zip(thorax(z), (1, 0.95, 0.95))]) for z in (0.68, 0.6, 0.45, 0.25, 0.05, -0.12)]
    core += [(z, *[k * m for k, m in zip(abdomen(z), (1, 0.95, 0.95))]) for z in (-0.3, -0.52, -0.75, -0.9, -0.98)]
    parts = [soft(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in core], rounded(12), UNDER), 1)]
    # The thorax: a shield over the front, its lip arched over the head, and two plates behind; each
    # plate rises from its front edge to a lip at the back, a little apart from the next.
    for front, back in ((0.71, 0.13), (0.11, -0.03), (-0.05, -0.17)):
        plate = []
        for f, m in ((0.0, 0.9), (0.15, 0.98), (0.5, 1.0), (0.85, 1.02), (1.0, 0.94)):
            z = front + (back - front) * f
            y, sx, sy = thorax(z)
            plate.append(((0, y, z), (sx * m, sy * m)))
        parts.append(carved(sweep(plate, arch(8, 0.12, 0.17), SHELL), 0.018))
    # The abdomen: six bands round an egg, each sloping up to a lip and dropping to the next.
    for b in range(6):
        z0, z1 = -0.12 - b * 0.16, -0.12 - (b + 1) * 0.16 + 0.03
        band = []
        for f, m in ((0.0, 0.8), (0.2, 0.95), (0.6, 1.0), (0.85, 1.02), (1.0, 0.84)):
            z = z0 + (z1 - z0) * f
            y, sx, sy = abdomen(z)
            band.append(((0, y, z), (sx * m, sy * m)))
        parts.append(carved(sweep(band, rounded(14, 2.3), SHELL), 0.016))
    # Short thick spines, raked back, a pair on each thorax plate.
    plates = join("crawler_plates", parts[1:4])
    for z in (0.24, 0.05, -0.1):
        for side in (-1, 1):
            base, _n = surface(plates, (side * 0.18, 1.5, z), (0, -1, 0))
            parts.append(horn(base - Vector((0, 0.04, 0)), base + Vector((side * 0.02, 0.15, -0.01)),
                              base + Vector((side * 0.04, 0.21, -0.13)), 0.064, SHELL, 0.55))
    return wear(join("crawler_body", [parts[0], plates, *parts[4:]]))


def crawler_head():
    """The head about its own centre: a carved shell, eight eyes in rimmed sockets, a dark mouth ring,
    two thick hooked mandibles and small teeth between them."""
    shape = [(-0.19, 0.03, 0.14, 0.12), (-0.1, 0.03, 0.21, 0.17), (0.0, 0.02, 0.24, 0.19), (0.1, 0.0, 0.23, 0.18),
             (0.16, -0.02, 0.2, 0.155), (0.2, -0.03, 0.13, 0.11)]
    head = carved(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in shape], rounded(12, 2.8), SHELL), 0.02)
    parts = [head]
    # Eight eyes: a big pair low on the face, a pair above, and two on each side.
    for side in (-1, 1):
        for d, r in (((0.26, -0.08, 1.0), 0.06), ((0.45, 0.33, 0.88), 0.042), ((0.85, -0.02, 0.62), 0.048), ((0.68, 0.45, 0.5), 0.032)):
            at, n = surface(head, (side * d[0], d[1], d[2]), (-side * d[0], -d[1], -d[2]))
            parts.append(blob(at - n * r * 0.35, (r, r, r), EYE, 16, 10))
            parts.append(torus(at - n * r * 0.15, n, r * 1.1, r * 0.32, SHELL))
    parts.append(torus((0, -0.13, 0.13), (0, -0.6, 0.8), 0.11, 0.04, UNDER))
    for side in (-1, 1):
        # A mandible: forward and out from the mouth, down, then hooked back in, with a tooth inside.
        path = [(0.1, -0.12, 0.12), (0.19, -0.14, 0.27), (0.22, -0.21, 0.41), (0.19, -0.3, 0.47), (0.13, -0.35, 0.44), (0.07, -0.36, 0.36)]
        widths = [0.09, 0.09, 0.08, 0.062, 0.038, 0.01]
        parts.append(carved(sweep([((side * x, y, z), (w, w * 0.8)) for (x, y, z), w in zip(path, widths)], RIDGED, SHELL,
                                  up=(side, 0, 0)), 0.01))
        parts.append(horn((side * 0.21, -0.25, 0.43), (side * 0.17, -0.27, 0.41), (side * 0.12, -0.29, 0.37), 0.032, SHELL, 0.3))
        # Teeth: a short blunt one and a thin curved palp.
        parts.append(horn((side * 0.04, -0.13, 0.16), (side * 0.04, -0.22, 0.19), (side * 0.04, -0.28, 0.18), 0.036, SHELL, 0.5))
        parts.append(horn((side * 0.08, -0.14, 0.15), (side * 0.095, -0.26, 0.22), (side * 0.065, -0.33, 0.19), 0.026, SHELL, 0.4))
    return wear(join("crawler_head", parts))


THIGH, SHIN, LEG_RADIUS = 0.56, 0.8, 0.08


def crawler_legs():
    """A thigh (a dark hip socket, the thigh, a dark knee ring) and a shin ending in a claw hooked inward,
    each along its own y at its real length (THIGH, SHIN) and divided by LEG_RADIUS (the game stretches
    them between the joints). A limb's x points out of the bend of the leg, so the claw hooks to -x."""
    hip = soft(sweep([((0, -0.02, 0), (0.085, 0.085)), ((0, 0.06, 0), (0.085, 0.085))], rounded(16, 2.0), UNDER, up=(1, 0, 0)), 1)
    # Sections run (y along the limb, half its depth front to back, half its width out of the bend).
    thigh = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((0.04, 0.065, 0.06), (0.12, 0.08, 0.072), (0.3, 0.086, 0.078),
                                                                   (THIGH - 0.16, 0.094, 0.086), (THIGH - 0.11, 0.098, 0.09),
                                                                   (THIGH - 0.08, 0.07, 0.064))],
                         RIDGED, SHELL, up=(1, 0, 0)), 0.012)
    knee = soft(sweep([((0, THIGH - 0.1, 0), (0.08, 0.08)), ((0, THIGH + 0.02, 0), (0.08, 0.08))], rounded(16, 2.0), UNDER,
                      up=(1, 0, 0)), 1)
    limb_parts("crawler_leg_upper", [hip, thigh, knee], THIGH)
    shin = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((-0.01, 0.075, 0.068), (0.08, 0.11, 0.098), (0.28, 0.12, 0.108),
                                                                 (0.48, 0.104, 0.094), (SHIN - 0.26, 0.085, 0.077),
                                                                 (SHIN - 0.22, 0.1, 0.092), (SHIN - 0.2, 0.076, 0.07))],
                        RIDGED, SHELL, up=(1, 0, 0)), 0.012)
    claw = soft(sweep([((x, y, 0), (r, r)) for x, y, r in ((0.0, SHIN - 0.26, 0.066), (-0.008, SHIN - 0.15, 0.06),
                                                          (-0.03, SHIN - 0.07, 0.04), (-0.055, SHIN - 0.018, 0.018),
                                                          (-0.062, SHIN, 0.005))],
                      rounded(10, 2.2), SHELL, up=(1, 0, 0)), 1)
    limb_parts("crawler_leg_lower", [shin, claw], SHIN)


def limb_parts(name, parts, length):
    """Joins a limb modelled at its real `length` along y, wears it, and scales it to 0..1 with a base
    radius of 1."""
    o = wear(join(name, parts))
    for v in o.data.vertices:
        v.co.x /= LEG_RADIUS
        v.co.y /= LEG_RADIUS
        v.co.z /= length
    return o


crawler_body()
crawler_head()
crawler_legs()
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
        put("bug_body_long", (x, 0, 0))
        put("bug_head", (x, -0.42 * long, 0.61))
        for i in range(pairs):
            for side in (-1, 1):
                hip = Vector((x + side * 0.28, -(0.15 - i * 0.32) * long, 0.55))
                knee = hip + Vector((side * 0.42, -0.05 * (1 - i), 0.28))
                foot = Vector((x + side * 0.62, -0.12 * (1 - i) * long, 0.0))
                for a, b, r, n in ((hip, knee, 0.055, "bug_leg_upper"), (knee, foot, 0.04, "bug_leg_lower")):
                    d = b - a
                    put(n, a, (r, r, d.length), d.to_track_quat("Z", "Y").to_euler())

    def crawler(x):
        """As creature.gd lays one out: each limb stretched between its joints by _limb's basis, a left
        leg its right one's mirror image."""
        put("crawler_body", (x, 0, 0))
        put("crawler_head", (x, -0.72, 0.43))
        to_blender = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
        for hz, knee, foot in ((0.38, (0.38, 0.32, 0.26), (0.62, -0.36, 0.62)), (0.17, (0.46, 0.32, 0.02), (0.86, -0.36, 0.04)),
                               (-0.04, (0.38, 0.32, -0.28), (0.62, -0.36, -0.66))):
            for side in (-1, 1):
                hip = Vector((side * 0.36, 0.36, hz))
                joints = [hip, hip + Vector((side * knee[0], knee[1], knee[2])), hip + Vector((side * foot[0], foot[1], foot[2]))]
                for a, b, name in ((joints[0], joints[1], "crawler_leg_upper"), (joints[1], joints[2], "crawler_leg_lower")):
                    d = b - a
                    up = d.normalized()
                    ref = Vector((0, 0, -1)) if abs(up.z) < 0.9 else Vector((1, 0, 0))
                    across = up.cross(ref).normalized()
                    basis = Matrix((across * LEG_RADIUS * (-1 if d.x < 0 else 1), d, across.cross(up) * LEG_RADIUS)).transposed()
                    o = put(name, (0, 0, 0))
                    o.matrix_world = Matrix.Translation(Vector(g(*a)) + Vector((x, 0, 0))) @ (to_blender @ basis @ to_blender.transposed()).to_4x4()

    crawler(-2.6)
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
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_apply=True, export_animations=False,
                          export_vertex_color="ACTIVE")
print("wrote", OUT)
