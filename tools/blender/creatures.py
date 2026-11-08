# Builds the creatures' body parts, each after its concept render in art_refs/concepts/ — the crawler, the
# stalker (a body, head, two-part scythes and legs), the grazer, the Rift Queen, the Ember Titan and the Rime
# Wyrm (a head, segments and a tail) — as static meshes in godot/art/creatures.glb.
# The game assembles and animates them (game/creatures/creature.gd) and paints them by material slot:
# "Shell" (the kind's colour; on a head, the glow of a wind-up), "Under" (the core and joints: darker, or
# lava, ice or magma glow), "Eye", and a few of a kind's own ("Blade", "Mane", "Horn", "Hoof", "Glow",
# "Ice", "Cap"). Parts carry their wear in vertex colours (grime in red, scuffs in green), which the game's
# surface shader reads; the grazer's darker hide and stripes are painted into the same red.
# Parts are laid out in the game's frame at size 1 (x right, y up, z forward); limbs run from 0 to 1 up
# their own y with a base radius of 1, and the game stretches them between joints.
# Run: blender -b -P tools/blender/creatures.py -- [--preview out.png]
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import RIDGED, arch, carved, horn, rounded, smoothstep, soft, surface, sweep, torus, wear  # noqa: E402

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
BLADE = material("Blade", (0.6, 0.6, 0.55), 0.35)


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


def limb_parts(name, parts, length, radius=LEG_RADIUS):
    """Joins a limb modelled at its real `length` along y, wears it, and scales it to 0..1 with a base
    `radius` of 1."""
    o = wear(join(name, parts))
    for v in o.data.vertices:
        v.co.x /= radius
        v.co.y /= radius
        v.co.z /= length
    return o


def arc(n, a0, a1, thick, e=2.2):
    """A plate's cross-section over the angles `a0`..`a1` of a superellipse of radius 1 (0 is +u, a quarter
    turn is +v), a band `thick` deep (a fraction of the radius)."""
    def f(c):
        return math.copysign(abs(c) ** (2 / e), c)
    outer = [(f(math.cos(t)), f(math.sin(t))) for t in (a0 + (a1 - a0) * i / (n - 1) for i in range(n))]
    return outer + [(u * (1 - thick), v * (1 - thick)) for u, v in reversed(outer)]


def turned(o, angle, axis="X"):
    """`o` turned `angle` about the game's x axis (positive tips +z down) or its y axis ("Z" in Blender's frame)."""
    o.data.transform(Matrix.Rotation(angle, 4, axis))
    return o


# The stalker, after art_refs/concepts/stalker.jpeg: a mantis of blue-grey plates — a long abdomen of
# overlapping bands with spines raked back along its top and flanks, a short thorax on four long legs, a
# chest reared up into a long neck under a narrow head of six eyes, and two scythes held high, each a
# spined arm with a pale serrated blade folded down from its elbow.

STALKER_TAIL, STALKER_WAIST = -1.2, -0.1


def stalker_abdomen(z):
    """The abdomen's centre height, half width and half height at `z`: a long egg, fullest toward the
    front, its tail drooping a little."""
    u = min(1.0, max(0.0, (z - STALKER_TAIL) / (STALKER_WAIST - STALKER_TAIL)))
    s = max(0.0, math.sin(math.pi * u ** 1.2)) ** 0.5
    return [0.62 + 0.1 * math.sin(math.pi * 0.85 * u), max(0.03, 0.24 * s), max(0.025, 0.2 * s)]


# The chest's path up from the thorax to the neck under the head: (y, z, half width, half depth).
STALKER_CHEST = [(0.68, 0.06, 0.2, 0.19), (0.83, 0.16, 0.18, 0.16), (0.99, 0.21, 0.15, 0.13), (1.15, 0.24, 0.11, 0.095),
                 (1.3, 0.28, 0.075, 0.068), (1.44, 0.34, 0.062, 0.058)]


def along(path, f):
    """The point `f` of the way along `path` (a list of equal-length tuples), between its entries."""
    i = min(int(f * (len(path) - 1)), len(path) - 2)
    t = f * (len(path) - 1) - i
    return [a + (b - a) * t for a, b in zip(path[i], path[i + 1])]


def stalker_body():
    """Abdomen, thorax and the chest reared up from it, standing at the origin and facing +z."""
    # A dark core inside the plates fills the gaps between them.
    belly = [((0, y, z), (sx * 0.94, sy * 0.94)) for z in (-1.19, -1.12, -0.95, -0.78, -0.6, -0.42, -0.25, -0.12)
             for y, sx, sy in [stalker_abdomen(z)]]
    belly += [((0, 0.65, 0.0), (0.19, 0.17)), ((0, 0.67, 0.1), (0.19, 0.17))]
    core = [soft(sweep(belly, rounded(12), UNDER), 1),
            soft(sweep([((0, y, z), (sx * 0.92, sy * 0.92)) for y, z, sx, sy in STALKER_CHEST], rounded(12), UNDER,
                       up=(0, 0.7, -0.7)), 1)]
    # The abdomen: seven bands, each a broad plate over the top and a smaller plate low down each flank,
    # sloping up to a lip that overlaps the next.
    plates = []
    for b in range(7):
        z0 = STALKER_WAIST - 0.02 - b * 0.155
        top, sides = [], []
        for f, m in ((0.0, 0.88), (0.25, 0.98), (0.8, 1.03), (1.0, 0.9)):
            z = z0 - 0.17 * f
            y, sx, sy = stalker_abdomen(z)
            top.append(((0, y, z), (sx * m, sy * m)))
            sides.append(((0, y, z), (sx * m * 0.97, sy * m * 0.97)))
        plates.append(carved(sweep(top, arch(16, 0.5, 0.16), SHELL), 0.012))
        for a0, a1 in ((-1.55, -0.62), (math.pi + 0.62, math.pi + 1.55)):
            plates.append(carved(sweep(sides, arc(6, a0, a1, 0.16), SHELL), 0.01))
    # The thorax: a shield over the top and a plate down each side, where the legs come out.
    shield = [((0, 0.66, 0.16 - 0.3 * f), (0.22 * m, 0.19 * m)) for f, m in ((0.0, 0.86), (0.2, 0.97), (0.7, 1.0), (1.0, 0.9))]
    plates.append(carved(sweep(shield, arch(16, 0.25, 0.18), SHELL), 0.012))
    for a0, a1 in ((-1.2, -0.35), (math.pi + 0.35, math.pi + 1.2)):
        plates.append(carved(sweep([(p, (s[0] * 0.97, s[1] * 0.97)) for p, s in shield], arc(6, a0, a1, 0.18), SHELL), 0.01))
    # The chest: four plates stacked up it, each lapping over the one above.
    for i in range(4):
        ring = []
        for f, m in ((0.0, 0.92), (0.3, 1.02), (0.8, 1.05), (1.0, 0.95)):
            y, z, sx, sy = along(STALKER_CHEST, (i + 1.1 * f) / 4.0)
            ring.append(((0, y, z), (sx * m, sy * m)))
        plates.append(carved(sweep(ring, rounded(18, 2.4), SHELL, up=(0, 0.7, -0.7)), 0.012))
    plates = join("stalker_plates", plates)
    # Spines raked back along the top of the abdomen and its flanks, and two short ones at its tip.
    spines = []
    for b in range(1, 6):
        z = STALKER_WAIST - 0.11 - b * 0.155
        y, sx, sy = stalker_abdomen(z)
        base, _n = surface(plates, (0, y + 0.5, z), (0, -1, 0))
        k = 1.0 - 0.1 * abs(b - 2.5)
        spines.append(horn(base - Vector((0, 0.03, 0)), base + Vector((0, 0.06 * k, -0.01)), base + Vector((0, 0.09 * k, -0.08 * k)),
                           0.036, SHELL, 0.28))
        for side in (-1, 1):
            base, _n = surface(plates, (side * (sx + 0.4), y + sy * 0.4, z), (-side, 0, 0))
            spines.append(spike(base - Vector((side * 0.02, 0, 0)), base + Vector((side * 0.045, 0.03, -0.085)), 0.024, SHELL))
    tip = stalker_abdomen(STALKER_TAIL)[0]
    for side in (-1, 1):
        spines.append(spike((side * 0.01, tip, STALKER_TAIL + 0.04), (side * 0.06, tip + 0.02, STALKER_TAIL - 0.1), 0.022, SHELL))
    return wear(join("stalker_body", [*core, plates, *spines]))


# Where the stalker's head sits on its neck (creature.gd puts it there).
STALKER_NECK = (0, 1.47, 0.38)


def stalker_head():
    """The head about where it meets the neck, hung forward and down: a long narrow helmet with a hood swept
    back over the neck, three eyes down each side of the face under the hood, and fangs hooked down under
    the snout with small teeth between them."""
    # Modelled level, along +z from the back of the skull to the snout, then tipped down.
    shape = [(-0.1, 0.06, 0.06, 0.06), (-0.03, 0.055, 0.09, 0.09), (0.06, 0.04, 0.1, 0.09), (0.15, 0.015, 0.088, 0.075),
             (0.23, -0.005, 0.068, 0.06), (0.3, -0.02, 0.045, 0.042)]
    skull = carved(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in shape], rounded(16, 2.6), SHELL), 0.012)
    hood = carved(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in ((0.25, -0.005, 0.05, 0.05), (0.15, 0.02, 0.092, 0.082),
                                                                     (0.03, 0.05, 0.1, 0.095), (-0.08, 0.08, 0.075, 0.085),
                                                                     (-0.17, 0.13, 0.035, 0.05), (-0.22, 0.17, 0.012, 0.02))],
                        arch(12, 0.1, 0.4), SHELL), 0.01)
    parts = [skull, hood]
    for side in (-1, 1):
        # Three eyes in a row down the side of the face, the middle one biggest.
        for y, z, r in ((0.045, 0.1, 0.015), (0.03, 0.15, 0.02), (0.01, 0.2, 0.015)):
            at, n = surface(skull, (side * 0.4, y + 0.04, z + 0.2), (-side * 0.4, -0.04, -0.2))
            parts.append(blob(at - n * r * 0.45, (r, r, r), EYE, 12, 6))
            parts.append(torus(at - n * r * 0.1, n, r * 1.1, r * 0.3, SHELL))
        # A fang hooked down and in under the snout, and short teeth beside it.
        parts.append(horn((side * 0.05, -0.03, 0.25), (side * 0.065, -0.1, 0.3), (side * 0.03, -0.15, 0.27), 0.024, SHELL, 0.25))
        for x in (0.012, 0.032):
            parts.append(spike((side * x, -0.03, 0.27), (side * x * 0.8, -0.095, 0.285), 0.011, BLADE))
    # A dark mouth between the fangs, and a jaw under it.
    parts.append(soft(sweep([((0, -0.03, 0.18), (0.05, 0.022)), ((0, -0.04, 0.28), (0.04, 0.022))], rounded(10), UNDER), 1))
    parts.append(carved(sweep([((0, -0.04, z), (sx, 0.03)) for z, sx in ((0.0, 0.05), (0.12, 0.06), (0.22, 0.045))],
                              rounded(10, 2.4), SHELL), 0.008))
    head = turned(join("stalker_head", parts), math.radians(28))
    head.data.transform(Matrix.Scale(0.85, 4))
    return wear(head)


# A scythe's arm, shoulder to elbow, and its blade, elbow to tip.
ARM_LENGTH, BLADE_LENGTH = 0.46, 0.62
# The blade's back down from the elbow (y, z) and its depth front to back there.
BLADE_PATH = [(0.0, 0.03, 0.045), (-0.12, 0.08, 0.05), (-0.27, 0.11, 0.046), (-0.41, 0.1, 0.036), (-0.52, 0.055, 0.024),
              (-BLADE_LENGTH, -0.03, 0.007)]
# A blade's section: a lens with its back rounded (+v) and its edge sharp (-v).
BLADE_SECTION = [(1.0, 0.0), (0.7, 0.6), (0.0, 1.0), (-0.7, 0.6), (-1.0, 0.0), (-0.5, -0.8), (0.0, -1.15), (0.5, -0.8)]


def stalker_scythe():
    """A right scythe in two parts the game swings: the arm up from the shoulder at the origin to the
    elbow at (0, ARM_LENGTH, 0), spined down its front, and the blade hung from the elbow, its pale
    serrated edge facing back toward the arm and its tip hooked back."""
    arm = carved(sweep([((0, y, z), (su, sv)) for y, z, su, sv in ((-0.02, 0.0, 0.06, 0.06), (0.08, 0.012, 0.072, 0.07),
                                                                  (0.26, 0.022, 0.066, 0.066), (ARM_LENGTH - 0.05, 0.012, 0.055, 0.058),
                                                                  (ARM_LENGTH + 0.01, 0.0, 0.046, 0.048))],
                       RIDGED, SHELL, up=(0, 0, 1)), 0.01)
    parts = [arm, soft(sweep([((0, -0.06, 0), (0.066, 0.066)), ((0, 0.02, 0), (0.066, 0.066))], rounded(14), UNDER, up=(0, 0, 1)), 1)]
    for i in range(4):
        y = 0.13 + i * 0.07
        parts.append(spike((0, y, 0.05), (0, y - 0.02, 0.115), 0.016, BLADE))
    wear(join("stalker_arm", parts))
    blade = carved(sweep([((0, y, z), (0.016 + d * 0.15, d)) for y, z, d in BLADE_PATH], BLADE_SECTION, BLADE, up=(0, 0, 1)), 0.006)
    parts = [blade, soft(sweep([((0, 0.03, 0), (0.058, 0.058)), ((0, -0.05, 0), (0.058, 0.058))], rounded(14), UNDER, up=(0, 0, 1)), 1)]
    # Armour down the back of the blade near the elbow.
    parts.append(carved(sweep([((0, y, z + 0.012), (0.03, d * 0.75)) for y, z, d in BLADE_PATH[:4]], arch(8, 0.5, 0.35),
                              SHELL, up=(0, 0, 1)), 0.008))
    # Teeth down the edge, raked up toward the elbow.
    for i in range(6):
        y, z, d = along(BLADE_PATH, 0.25 + i * 0.11)
        edge = z - d * 1.1
        parts.append(spike((0, y, edge + 0.01), (0, y + 0.022, edge - 0.036), 0.014, BLADE))
    wear(join("stalker_blade", parts))


# A stalker's thigh and shin at their real lengths, and the radius they are modelled at.
STALKER_THIGH, STALKER_SHIN, STALKER_LEG = 0.45, 0.73, 0.085


def stalker_legs():
    """A thigh (a dark hip socket, the thigh, a dark knee ring) and a long shin ending in a blunt foot past a
    dark ankle ring, each along its own y as limb_parts lays limbs out."""
    hip = soft(sweep([((0, -0.03, 0), (0.09, 0.09)), ((0, 0.05, 0), (0.09, 0.09))], rounded(14), UNDER, up=(1, 0, 0)), 1)
    thigh = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((0.03, 0.066, 0.062), (0.1, 0.08, 0.075), (0.26, 0.076, 0.072),
                                                                   (STALKER_THIGH - 0.1, 0.084, 0.08),
                                                                   (STALKER_THIGH - 0.06, 0.064, 0.06))],
                         RIDGED, SHELL, up=(1, 0, 0)), 0.014)
    knee = soft(sweep([((0, STALKER_THIGH - 0.08, 0), (0.08, 0.08)), ((0, STALKER_THIGH + 0.03, 0), (0.08, 0.08))],
                      rounded(14), UNDER, up=(1, 0, 0)), 1)
    limb_parts("stalker_leg_upper", [hip, thigh, knee], STALKER_THIGH, STALKER_LEG)
    shin = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((0.0, 0.064, 0.06), (0.07, 0.084, 0.08), (0.2, 0.082, 0.078),
                                                                 (STALKER_SHIN - 0.3, 0.064, 0.06), (STALKER_SHIN - 0.2, 0.054, 0.05),
                                                                 (STALKER_SHIN - 0.17, 0.046, 0.043))],
                        RIDGED, SHELL, up=(1, 0, 0)), 0.014)
    ankle = soft(sweep([((0, STALKER_SHIN - 0.19, 0), (0.058, 0.058)), ((0, STALKER_SHIN - 0.13, 0), (0.058, 0.058))], rounded(14),
                       UNDER, up=(1, 0, 0)), 1)
    foot = carved(sweep([((0, y, z), (sz, sx)) for y, z, sz, sx in ((STALKER_SHIN - 0.15, 0.0, 0.062, 0.056),
                                                                    (STALKER_SHIN - 0.08, 0.01, 0.072, 0.062),
                                                                    (STALKER_SHIN - 0.006, 0.018, 0.062, 0.054),
                                                                    (STALKER_SHIN, 0.018, 0.04, 0.034))],
                        rounded(10, 3.0), SHELL, up=(1, 0, 0)), 0.01)
    limb_parts("stalker_leg_lower", [shin, ankle, foot], STALKER_SHIN, STALKER_LEG)


# The grazer, after art_refs/concepts/grazer.jpeg: a deep, round-bellied goat of smooth sandy hide with
# darker stripes over its back and a pale belly and throat, a thick neck under a short black mane, a round
# head with big dark eyes, small ears and horns swept back, and thick legs on cloven hooves.


def blobs(name, elements, mat, resolution=0.03):
    """A smooth body melted together from ellipsoids [(game centre, game half-axes)]: each one blends into
    those it overlaps."""
    mb = bpy.data.metaballs.new(name)
    mb.resolution = mb.render_resolution = resolution
    mb.threshold = 0.6
    o = link(bpy.data.objects.new(name, mb))
    for at, (rx, ry, rz) in elements:
        e = mb.elements.new()
        e.type = "ELLIPSOID"
        e.co = g(*at)
        e.stiffness = 2.0
        # A lone element of radius 1 shows a surface 0.575 out (at this threshold and stiffness).
        e.radius = 1.0
        e.size_x, e.size_y, e.size_z = rx / 0.575, rz / 0.575, ry / 0.575
    select_only(o)
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.active_object
    o.name = o.data.name = name
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


def darkened(o, shade):
    """Darkens `o`'s wear colours (red, which the shader multiplies the colour by) by `shade(point,
    normal)` (game frame) at each vertex: 0 leaves it, 1 makes it black."""
    colors = o.data.color_attributes["Wear"]
    for i, v in enumerate(o.data.vertices):
        r, gr, b, a = colors.data[i].color
        dark = shade(Vector((v.co.x, v.co.z, -v.co.y)), Vector((v.normal.x, v.normal.z, -v.normal.y)))
        colors.data[i].color = (r * (1.0 - dark), gr, b, a)
    return o


def stripe(p, phase, low, high):
    """1 on a stripe banded along `phase` (in turns) at game point `p`, 0 between them and below the
    height `low` (stripes are full above `high`)."""
    band = 0.5 + 0.5 * math.sin(2 * math.pi * phase + 1.6 * noise.noise(p * 4.0))
    return smoothstep(0.68, 0.92, band) * smoothstep(low, high, p.y)


MANE = material("Mane", (0.03, 0.03, 0.03), 0.9)
HORN = material("Horn", (0.45, 0.4, 0.36), 0.45)
HOOF = material("Hoof", (0.22, 0.2, 0.18), 0.55)

# Where the grazer's head meets its neck (creature.gd puts it there), and how much darker its hide is than
# the pale of its belly.
GRAZER_NECK = (0, 1.34, 0.58)
GRAZER_HIDE = 0.2


def grazer_body():
    """Trunk, neck and tail in one smooth hide, standing at the origin and facing +z, with a mane of black
    tufts down the top of the neck."""
    body = blobs("grazer_body", [((0, 0.86, -0.4), (0.28, 0.3, 0.27)), ((0, 0.74, -0.06), (0.34, 0.33, 0.38)),
                                 ((0, 0.84, 0.27), (0.3, 0.34, 0.27)), ((0, 1.0, 0.2), (0.21, 0.16, 0.26)),
                                 ((0, 0.96, -0.22), (0.25, 0.16, 0.36)), ((0, 1.06, 0.42), (0.19, 0.2, 0.18)),
                                 ((0, 1.18, 0.5), (0.165, 0.17, 0.16)), ((0, 1.29, 0.56), (0.14, 0.15, 0.14)),
                                 ((-0.18, 0.72, -0.4), (0.13, 0.22, 0.19)), ((0.18, 0.72, -0.4), (0.13, 0.22, 0.19)),
                                 ((-0.19, 0.74, 0.3), (0.11, 0.2, 0.14)), ((0.19, 0.74, 0.3), (0.11, 0.2, 0.14)),
                                 ((0, 0.92, -0.66), (0.045, 0.1, 0.05))], SHELL, 0.025)
    mane = []
    for i in range(32):
        f = i / 31
        # Along the top of the neck from behind the head down to the withers.
        at = Vector(GRAZER_NECK) + (Vector((0, 1.02, 0.16)) - Vector(GRAZER_NECK)) * f + Vector((0, 0.09 - 0.04 * f, -0.07))
        for x in (-0.036, -0.012, 0.012, 0.036):
            base = at + Vector((x, -0.02 * abs(x) / 0.036, 0))
            tip = base + Vector((x * 1.44 + noise.noise(base * 31.0) * 0.024, 0.168 - 0.072 * f, -0.072 - 0.036 * f))
            mane.append(spike(base, tip, 0.034, MANE))
    # The hide is the pale of the belly darkened, so the two blend: pale under the belly, rising up the
    # chest, and down the front of the throat; stripes over the back.
    return darkened(wear(join("grazer_body", [body, *mane])), lambda p, n: GRAZER_HIDE * (1.0 - max(
        smoothstep(0.62 + 0.2 * smoothstep(-0.3, 0.45, p.z), 0.5 + 0.2 * smoothstep(-0.3, 0.45, p.z), p.y),
        smoothstep(0.3, 0.42, p.z) * smoothstep(0.1, 0.35, n.z) * smoothstep(0.55, 0.3, n.y) * smoothstep(1.32, 1.22, p.y)))
        + 0.4 * stripe(p, p.z * 6.0 - p.y * 2.2 + 0.5 * noise.noise(p * 2.0), 0.72, 0.98))


def grazer_head():
    """The head about where it meets the neck: a round skull and a short soft muzzle, big dark eyes, small
    ears, horns swept back and up from the crown, and a black forelock between them."""
    head = blobs("grazer_head", [((0, 0.06, 0.0), (0.13, 0.13, 0.14)), ((0, 0.02, 0.1), (0.115, 0.11, 0.12)),
                                 ((0, -0.03, 0.2), (0.075, 0.07, 0.085)), ((-0.06, -0.01, 0.08), (0.065, 0.075, 0.075)),
                                 ((0.06, -0.01, 0.08), (0.065, 0.075, 0.075)), ((0, -0.06, 0.12), (0.07, 0.045, 0.09))], SHELL, 0.02)
    parts = [head]
    for side in (-1, 1):
        at, n = surface(head, (side * 0.5, 0.05, 0.22), (-side * 0.5, -0.02, -0.15))
        parts.append(blob(at - n * 0.02, (0.04, 0.04, 0.04), EYE, 16, 10))
        parts.append(torus(at - n * 0.008, n, 0.04, 0.01, SHELL))
        # A small ear out to the side behind the eye, and a horn swept back and up off the crown.
        parts.append(horn((side * 0.08, 0.08, -0.06), (side * 0.15, 0.1, -0.09), (side * 0.21, 0.09, -0.08), 0.04, SHELL, 0.4))
        parts.append(horn((side * 0.055, 0.12, 0.01), (side * 0.09, 0.27, -0.06), (side * 0.15, 0.31, -0.2), 0.052, HORN, 0.38))
        parts.append(blob((side * 0.022, -0.025, 0.282), (0.012, 0.01, 0.01), UNDER, 8, 6))
    for i in range(12):
        x, z = (i % 3 - 1) * 0.02, -0.04 + (i // 3) * 0.025
        parts.append(spike((x, 0.12, z), (x * 1.6, 0.21, z - 0.06), 0.02, MANE))
    head = join("grazer_head", parts)
    head.data.transform(Matrix.Scale(1.45, 4))
    # The hide darkened from the pale of the muzzle and the throat, as on the body.
    return darkened(wear(head), lambda p, n: GRAZER_HIDE * smoothstep(0.32, 0.22, p.z) * smoothstep(-0.45, -0.2, n.y))


# A grazer's upper and lower leg at their real lengths, and the radius they are modelled at.
GRAZER_THIGH, GRAZER_SHIN, GRAZER_LEG = 0.27, 0.35, 0.12


def grazer_legs():
    """A thick upper leg tapering to the knee, and a lower leg down to a cloven hoof — two dark toes and a
    dew claw behind — each along its own y as limb_parts lays limbs out."""
    upper = soft(sweep([((0, y, z), (r, r)) for y, z, r in ((-0.08, 0.0, 0.15), (0.06, 0.0, 0.145), (0.16, 0.005, 0.12),
                                                            (GRAZER_THIGH - 0.03, 0.0, 0.1), (GRAZER_THIGH + 0.03, -0.005, 0.096))],
                       rounded(12), SHELL, up=(1, 0, 0)), 1)
    darkened(limb_parts("grazer_leg_upper", [upper], GRAZER_THIGH, GRAZER_LEG), lambda p, n: GRAZER_HIDE)
    shin = soft(sweep([((0, y, z), (rz, rx)) for y, z, rz, rx in ((-0.04, 0.0, 0.1, 0.098), (0.06, 0.005, 0.088, 0.084),
                                                                (0.18, 0.005, 0.08, 0.077), (GRAZER_SHIN - 0.11, 0.012, 0.09, 0.086),
                                                                (GRAZER_SHIN - 0.07, 0.0, 0.084, 0.082),
                                                                (GRAZER_SHIN - 0.04, -0.008, 0.088, 0.086))],
                      rounded(12), SHELL, up=(1, 0, 0)), 1)
    parts = [shin]
    # A vertical limb's z points back in the game, so the toes are toward -z and the dew claw +z.
    for x in (-0.04, 0.04):
        parts.append(blob((x, GRAZER_SHIN - 0.026, -0.035), (0.044, 0.038, 0.08), HOOF, 12, 8))
    parts.append(blob((0, GRAZER_SHIN - 0.09, 0.078), (0.028, 0.022, 0.028), HOOF, 8, 6))
    # Dusky lower down, toward the hooves.
    darkened(limb_parts("grazer_leg_lower", parts, GRAZER_SHIN, GRAZER_LEG), lambda p, n: GRAZER_HIDE + 0.25 * smoothstep(0.2, 0.85, p.y))


# The Rift Queen, after art_refs/concepts/boss_queen.jpeg: a huge crimson bug, low and wide — a great egg of
# an abdomen in seven banded plates, a tall blunt spine up from each and magma-red light in the seams
# between them, an armoured thorax on six long legs with black joints, two massive scythe arms, and a head
# crowned with a ribbed crest and swept-back horns over a cluster of glowing eyes and hooked mandibles.

GLOW = material("Glow", (0.9, 0.2, 0.1), 0.6, emit=(1.0, 0.3, 0.12))
QUEEN_TAIL, QUEEN_WAIST = -1.45, -0.12


def queen_abdomen(z):
    """The abdomen's centre height, half width and half height at `z`: a fat egg behind the thorax."""
    u = min(1.0, max(0.0, (z - QUEEN_TAIL) / (QUEEN_WAIST - QUEEN_TAIL)))
    s = max(0.0, math.sin(math.pi * (0.04 + 0.9 * u))) ** 0.5
    return [0.68 + 0.06 * math.sin(math.pi * u), max(0.04, 0.5 * s), max(0.035, 0.42 * s)]


# The thorax along its length, evenly spaced: (z, centre height, half width, half height).
QUEEN_THORAX = [(-0.42, 0.66, 0.34, 0.3), (-0.2, 0.67, 0.42, 0.33), (0.02, 0.68, 0.43, 0.33), (0.24, 0.68, 0.38, 0.3),
                (0.46, 0.7, 0.24, 0.2)]


def queen_body():
    """Abdomen and thorax at the origin, facing +z."""
    # Under the abdomen's plates the core glows; under the thorax's it is black.
    core = [soft(sweep([((0, y, z), (sx * 0.94, sy * 0.94)) for z in (-1.44, -1.38, -1.2, -0.95, -0.7, -0.45, -0.3, -0.14)
                        for y, sx, sy in [queen_abdomen(z)]], rounded(14), GLOW), 1),
            soft(sweep([((0, y, z), (sx * 0.93, sy * 0.93)) for z, y, sx, sy in QUEEN_THORAX], rounded(14), UNDER), 1)]
    plates = []
    for b in range(7):
        z0 = -0.3 - b * 0.165
        band = []
        for f, m in ((0.0, 0.86), (0.25, 0.97), (0.8, 1.03), (1.0, 0.9)):
            z = z0 - 0.16 * f
            y, sx, sy = queen_abdomen(z)
            band.append(((0, y, z), (sx * m, sy * m)))
        plates.append(carved(sweep(band, rounded(20, 2.3), SHELL), 0.016))
    # The thorax: a shield over the top, lipped at the back, and a plate down each flank.
    shield = []
    for f, m in ((0.0, 0.9), (0.12, 1.0), (0.3, 1.01), (0.5, 1.02), (0.7, 1.03), (0.88, 1.04), (1.0, 0.95)):
        z = 0.46 - 0.88 * f
        y, sx, sy = along([r[1:] for r in QUEEN_THORAX], (z + 0.42) / 0.88)
        shield.append(((0, y, z), (sx * m, sy * m)))
    plates.append(carved(sweep(shield, arch(18, 0.3, 0.16), SHELL), 0.016))
    for a0, a1 in ((-1.5, -0.4), (math.pi + 0.4, math.pi + 1.5)):
        plates.append(carved(sweep([(p, (s[0] * 0.97, s[1] * 0.97)) for p, s in shield], arc(7, a0, a1, 0.16), SHELL), 0.014))
    plates = join("queen_plates", plates)
    # A tall blunt spine up from the top of each of the first six bands, tallest in the middle.
    spines = []
    for b in range(6):
        z = -0.38 - b * 0.165
        y, sx, sy = queen_abdomen(z)
        base, _n = surface(plates, (0, y + 1.0, z), (0, -1, 0))
        h = 0.22 + 0.2 * math.sin(math.pi * (b + 1) / 7)
        spines.append(horn(base - Vector((0, 0.05, 0)), base + Vector((0, h * 0.55, -0.02)), base + Vector((0, h, -0.08)),
                           0.07, SHELL, 0.6))
    return wear(join("queen_body", [*core, plates, *spines]))


# Where the queen's head sits on her thorax (creature.gd puts it there).
QUEEN_NECK = (0, 0.8, 0.58)


def queen_head():
    """The head about where it meets the thorax: a carved skull fronted by a cluster of glowing eyes, a
    ribbed crest fanned up and back, horns sweeping up and out on each side, and hooked mandibles."""
    shape = [(-0.12, 0.02, 0.13, 0.11), (-0.04, 0.03, 0.17, 0.14), (0.06, 0.02, 0.16, 0.13), (0.14, -0.01, 0.13, 0.11),
             (0.2, -0.04, 0.09, 0.08)]
    skull = carved(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in shape], rounded(18, 2.6), SHELL), 0.014)
    parts = [skull]
    # Eyes: two rows of big ones down the face and small ones round them.
    for x, y, r in ((0.035, 0.1, 0.03), (0.04, 0.035, 0.034), (0.03, -0.03, 0.026), (0.09, 0.12, 0.018), (0.1, 0.06, 0.02),
                    (0.085, 0.0, 0.016), (0.07, -0.06, 0.014)):
        for side in (-1, 1):
            at, n = surface(skull, (side * x, y, 0.6), (0, 0, -1))
            parts.append(blob(at - n * r * 0.4, (r, r, r), EYE, 12, 6))
            parts.append(torus(at - n * r * 0.1, n, r * 1.12, r * 0.3, SHELL))
    # The crest: ribbed blades fanned up and back from the brow.
    for k in range(-2, 3):
        a = math.radians(19 * k)
        tip = Vector((math.sin(a) * 0.3, 0.42 - 0.08 * abs(k), -0.2 - 0.03 * abs(k)))
        base = Vector((math.sin(a) * 0.05, 0.1, 0.02))
        path = [base + (tip - base) * f for f in (0.0, 0.35, 0.7, 1.0)]
        widths = [0.06, 0.09, 0.095, 0.05]
        parts.append(carved(sweep([(p, (w, 0.024)) for p, w in zip(path, widths)], rounded(10, 3.0), SHELL, up=(0, 0.3, 1)), 0.008))
    for side in (-1, 1):
        # Two great horns sweeping up, back and out, a shorter one out over the cheek, and a hooked mandible.
        parts.append(horn((side * 0.12, 0.1, -0.02), (side * 0.3, 0.32, -0.08), (side * 0.4, 0.52, -0.3), 0.05, SHELL, 0.2))
        parts.append(horn((side * 0.15, 0.04, 0.0), (side * 0.38, 0.12, -0.02), (side * 0.52, 0.3, -0.16), 0.045, SHELL, 0.2))
        parts.append(horn((side * 0.13, -0.03, 0.06), (side * 0.27, -0.04, 0.12), (side * 0.36, 0.04, 0.12), 0.03, SHELL, 0.25))
        parts.append(horn((side * 0.06, -0.08, 0.14), (side * 0.12, -0.18, 0.24), (side * 0.04, -0.26, 0.2), 0.034, SHELL, 0.25))
        parts.append(horn((side * 0.03, -0.08, 0.16), (side * 0.04, -0.15, 0.2), (side * 0.02, -0.19, 0.17), 0.016, UNDER, 0.3))
    head = turned(join("queen_head", parts), math.radians(-10))
    head.data.transform(Matrix.Scale(1.4, 4))
    return wear(head)


# The queen's scythes: the arm, shoulder to elbow, and the blade down from the elbow.
QUEEN_ARM, QUEEN_BLADE_LENGTH = 0.6, 0.95
QUEEN_BLADE = [(0.0, 0.05, 0.1), (-0.18, 0.13, 0.115), (-0.4, 0.17, 0.1), (-0.62, 0.14, 0.08), (-0.8, 0.05, 0.05),
               (-QUEEN_BLADE_LENGTH, -0.08, 0.014)]


def queen_scythe():
    """A right scythe, as the stalker's: the arm up from the shoulder at the origin to the elbow at
    (0, QUEEN_ARM, 0), and a heavy hooked blade hung from the elbow, its edge serrated and lit from within
    by glowing slits."""
    arm = carved(sweep([((0, y, z), (su, sv)) for y, z, su, sv in ((-0.03, 0.0, 0.08, 0.08), (0.1, 0.015, 0.1, 0.095),
                                                                  (0.3, 0.025, 0.092, 0.09), (QUEEN_ARM - 0.06, 0.015, 0.078, 0.08),
                                                                  (QUEEN_ARM + 0.01, 0.0, 0.065, 0.066))],
                       RIDGED, SHELL, up=(0, 0, 1)), 0.014)
    parts = [arm, soft(sweep([((0, -0.08, 0), (0.09, 0.09)), ((0, 0.03, 0), (0.09, 0.09))], rounded(14), UNDER, up=(0, 0, 1)), 1)]
    # Glowing slits down the front of the arm, between ridges.
    for i in range(4):
        y = 0.14 + i * 0.08
        parts.append(blob((0, y, 0.085), (0.04, 0.012, 0.02), GLOW, 10, 6))
    wear(join("queen_arm", parts))
    blade = carved(sweep([((0, y, z), (0.03 + d * 0.2, d)) for y, z, d in QUEEN_BLADE], BLADE_SECTION, SHELL, up=(0, 0, 1)), 0.01)
    parts = [blade, soft(sweep([((0, 0.04, 0), (0.08, 0.08)), ((0, -0.07, 0), (0.08, 0.08))], rounded(14), UNDER, up=(0, 0, 1)), 1)]
    for i in range(7):
        y, z, d = along(QUEEN_BLADE, 0.18 + i * 0.1)
        edge = z - d * 1.1
        parts.append(spike((0, y, edge + 0.015), (0, y + 0.03, edge - 0.05), 0.022, SHELL))
        if i < 4:
            parts.append(blob((0, y - 0.03, edge + 0.02), (0.022, 0.03, 0.012), GLOW, 8, 6))
    wear(join("queen_blade", parts))


# A queen's thigh and shin (with its foot) at their real lengths, and the radius they are modelled at.
QUEEN_THIGH, QUEEN_SHIN, QUEEN_LEG = 0.63, 1.0, 0.08


def queen_legs():
    """A thigh (a black hip socket, the thigh, a black knee ring) and a long shin past a black ankle ring
    to a pointed foot, each along its own y as limb_parts lays limbs out."""
    hip = soft(sweep([((0, -0.04, 0), (0.1, 0.1)), ((0, 0.07, 0), (0.1, 0.1))], rounded(14), UNDER, up=(1, 0, 0)), 1)
    thigh = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((0.04, 0.075, 0.07), (0.14, 0.095, 0.09), (0.35, 0.09, 0.088),
                                                                   (QUEEN_THIGH - 0.12, 0.096, 0.094), (QUEEN_THIGH - 0.07, 0.07, 0.068))],
                         RIDGED, SHELL, up=(1, 0, 0)), 0.016)
    knee = soft(sweep([((0, QUEEN_THIGH - 0.1, 0), (0.085, 0.085)), ((0, QUEEN_THIGH + 0.03, 0), (0.085, 0.085))], rounded(14),
                      UNDER, up=(1, 0, 0)), 1)
    limb_parts("queen_leg_upper", [hip, thigh, knee], QUEEN_THIGH, QUEEN_LEG)
    shin = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((0.0, 0.075, 0.07), (0.1, 0.098, 0.094), (0.35, 0.094, 0.09),
                                                                 (QUEEN_SHIN - 0.42, 0.078, 0.074), (QUEEN_SHIN - 0.28, 0.07, 0.066),
                                                                 (QUEEN_SHIN - 0.25, 0.058, 0.055))],
                        RIDGED, SHELL, up=(1, 0, 0)), 0.016)
    ankle = soft(sweep([((0, QUEEN_SHIN - 0.27, 0), (0.06, 0.06)), ((0, QUEEN_SHIN - 0.2, 0), (0.06, 0.06))], rounded(14), UNDER,
                       up=(1, 0, 0)), 1)
    foot = carved(sweep([((0, y, 0), (sz, sx)) for y, sz, sx in ((QUEEN_SHIN - 0.22, 0.066, 0.062), (QUEEN_SHIN - 0.15, 0.07, 0.066),
                                                                 (QUEEN_SHIN - 0.05, 0.04, 0.038), (QUEEN_SHIN, 0.012, 0.012))],
                        RIDGED, SHELL, up=(1, 0, 0)), 0.01)
    limb_parts("queen_leg_lower", [shin, ankle, foot], QUEEN_SHIN, QUEEN_LEG)


# The Ember Titan, after art_refs/concepts/boss_titan.jpeg: a hulking six-legged beast of black basalt
# plates with lava glowing in the cracks between them — a great humped back crowned with four curved horns,
# a heavy head slung low in front with two huge horns curling forward round its glowing eyes and open maw,
# and thick pillar legs on clawed feet. Its plates are cut from smooth cores by cracked(), and the cores,
# painted Under, are the lava in the cracks.


def chamfered(o, width):
    """Flat facets meeting at a single bevel: carved() for parts too many to round finely."""
    select_only(o)
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = width
    bv.segments = 1
    bv.limit_method = "ANGLE"
    bv.angle_limit = math.radians(30)
    bpy.ops.object.modifier_apply(modifier="Bevel")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32))
    return o


def coarse(o, faces):
    """`o` decimated to about `faces` faces."""
    d = o.modifiers.new("Coarse", "DECIMATE")
    d.ratio = min(1.0, faces / len(o.data.polygons))
    select_only(o)
    bpy.ops.object.modifier_apply(modifier="Coarse")
    return o


def spread(o, count, seed):
    """`count` points on `o`'s surface spread evenly: each the vertex farthest from those already taken."""
    verts = [v.co.copy() for v in o.data.vertices]
    points = [verts[random.Random(seed).randrange(len(verts))]]
    near = [(v - points[0]).length_squared for v in verts]
    for _ in range(count - 1):
        i = max(range(len(verts)), key=near.__getitem__)
        points.append(verts[i])
        near = [min(d, (v - verts[i]).length_squared) for d, v in zip(near, verts)]
    return points


def cracked(base, seeds, depth, gap, variety=0, bare=None):
    """Rock plates over `base` (a closed mesh, the core): its surface cut into cells round `seeds` (points
    from spread()), each lifted `depth` (give or take, as `variety` seeds) off it on walls down to it, with
    a gap of `gap` between neighbours where the core shows; `bare(point)` (game frame) leaves a cell's patch
    open. The core is raised under the plates to fill the cracks. Returns the plates."""
    me = base.data
    rng = random.Random(variety)
    reach = 3.2 * math.sqrt(sum(p.area for p in me.polygons) / len(seeds) / math.pi)
    whole = bmesh.new()
    whole.from_mesh(me)
    whole.faces.ensure_lookup_table()
    centres = [f.calc_center_median() for f in whole.faces]
    plates = []
    for i, s in enumerate(seeds):
        if bare and bare(Vector((s.x, s.z, -s.y))):
            continue
        bm = whole.copy()
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[k] for k, c in enumerate(centres) if (c - s).length > reach], context="FACES")
        for j, t in enumerate(seeds):
            if j != i and (t - s).length < reach * 1.2:
                n = (t - s).normalized()
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(s + t) / 2 - n * gap / 2,
                                       plane_no=n, clear_outer=True)
        if not bm.faces:
            bm.free()
            continue
        # Only the piece the cell's point is on (a cell may reach round a thin part to its far side).
        start = min(bm.faces, key=lambda f: (f.calc_center_median() - s).length)
        piece, todo = {start}, [start]
        while todo:
            for e in todo.pop().edges:
                for f in e.link_faces:
                    if f not in piece:
                        piece.add(f)
                        todo.append(f)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in piece], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        # Lifted off the core, a little domed.
        lift = depth * rng.uniform(0.75, 1.25)
        r = max((v.co - s).length for v in bm.verts) or 1.0
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * lift * (1.0 + 0.3 * (1.0 - min(1.0, (v.co - s).length / r)) ** 2)
        mesh = bpy.data.meshes.new("Plate")
        bm.to_mesh(mesh)
        bm.free()
        o = link(bpy.data.objects.new("Plate", mesh))
        o.data.materials.append(SHELL)
        # Walls down to the core; the plate's underside would never show.
        walls = o.modifiers.new("Walls", "SOLIDIFY")
        walls.thickness = lift
        walls.offset = -1.0
        walls.use_rim_only = True
        select_only(o)
        bpy.ops.object.modifier_apply(modifier="Walls")
        plates.append(chamfered(o, depth * 0.3))
    whole.free()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * depth * 0.35
    bm.to_mesh(me)
    bm.free()
    return plates


def titan_body():
    """The humped body at the origin, facing +z, with four curved horns up from its back."""
    core = coarse(blobs("titan_body", [((0, 1.15, -0.15), (0.55, 0.46, 0.55)), ((0, 1.27, 0.12), (0.6, 0.45, 0.38)),
                                       ((-0.5, 1.12, 0.22), (0.3, 0.35, 0.3)), ((0.5, 1.12, 0.22), (0.3, 0.35, 0.3)),
                                       ((-0.36, 0.95, -0.45), (0.26, 0.3, 0.26)), ((0.36, 0.95, -0.45), (0.26, 0.3, 0.26)),
                                       ((0, 0.85, -0.05), (0.42, 0.28, 0.5)), ((0, 1.02, 0.4), (0.38, 0.32, 0.22))], UNDER, 0.05), 520)
    plates = join("titan_plates", cracked(core, spread(core, 66, 1), 0.06, 0.035, 1))
    horns = []
    for x, z, h in ((0.17, 0.12, 0.48), (0.45, -0.1, 0.38)):
        for side in (-1, 1):
            base, n = surface(plates, (side * x, 3.0, z), (0, -1, 0))
            horns.append(horn(base - n * 0.06, base + Vector((side * 0.05, h * 0.7, 0.06)), base + Vector((side * 0.12, h, -0.16)),
                              0.11, SHELL, 0.22))
    return wear(join("titan_body", [core, plates, *horns]))


# Where the titan's head sits on its body (creature.gd puts it there).
TITAN_NECK = (0, 0.98, 0.64)


def titan_head():
    """The head about where it meets the body: a heavy plated skull under a jutting brow, eyes glowing in
    the shadow of it, a maw open on its lava, and two huge horns curling out and forward round the face."""
    core = coarse(blobs("titan_head", [((0, 0.06, -0.02), (0.24, 0.22, 0.24)), ((0, -0.08, 0.14), (0.2, 0.15, 0.16)),
                                       ((0, 0.13, 0.1), (0.24, 0.09, 0.13)), ((-0.16, -0.03, 0.04), (0.12, 0.14, 0.14)),
                                       ((0.16, -0.03, 0.04), (0.12, 0.14, 0.14)), ((0, -0.17, 0.06), (0.16, 0.08, 0.14))], UNDER, 0.03), 300)
    # Cells mirrored side to side, so the face is symmetrical, and one on the mouth left open on the lava.
    seeds = [p for p in spread(core, 30, 2) if p.x > 0.05]
    mouth = min((v.co for v in core.data.vertices), key=lambda c: (c - Vector(g(0, -0.13, 0.4))).length)
    seeds += [Vector((-p.x, p.y, p.z)) for p in seeds] + [mouth]
    at_mouth = Vector((mouth.x, mouth.z, -mouth.y))
    plates = join("titan_head_plates", cracked(core, seeds, 0.045, 0.028, 2, bare=lambda p: (p - at_mouth).length < 0.01))
    parts = [core, plates]
    for side in (-1, 1):
        at, n = surface(plates, (side * 0.1, 0.07, 1.0), (0, 0, -1))
        parts.append(blob(at + n * 0.004, (0.055, 0.032, 0.03), EYE, 12, 8))
        # Fangs down from the top of the maw and up from its bottom, over the lava.
        for (x, y), reach in (((0.04, 0.07), -0.08), ((0.07, -0.07), 0.06)):
            base = at_mouth + Vector((side * x, y, -0.01))
            parts.append(horn(base, base + Vector((0, reach * 0.5, 0.03)), base + Vector((-side * 0.005, reach, 0.04)), 0.024, SHELL, 0.25))
        parts.append(horn((side * 0.2, 0.15, -0.02), (side * 0.7, 0.36, -0.06), (side * 0.55, -0.12, 0.4), 0.15, SHELL, 0.16))
    head = join("titan_head", parts)
    head.data.transform(Matrix.Scale(1.45, 4))
    return wear(head)


# A titan's thigh and shin (with its foot) at their real lengths, and the radius they are modelled at.
TITAN_THIGH, TITAN_SHIN, TITAN_LEG = 0.38, 0.96, 0.2


def titan_legs():
    """A thick plated thigh, and a pillar of a shin widening to a foot of three blunt claws, each along its
    own y as limb_parts lays limbs out."""
    core = coarse(soft(sweep([((0, y, 0), (r, r)) for y, r in ((-0.16, 0.2), (-0.06, 0.27), (0.12, 0.28), (TITAN_THIGH, 0.24),
                                                             (TITAN_THIGH + 0.09, 0.19))], rounded(14), UNDER, up=(1, 0, 0)), 1), 150)
    limb_parts("titan_leg_upper", [core, *cracked(core, spread(core, 10, 3), 0.045, 0.028, 3)], TITAN_THIGH, TITAN_LEG)
    core = coarse(soft(sweep([((0, y, z), (r, r)) for y, z, r in ((-0.08, 0.0, 0.18), (0.06, 0.0, 0.23), (0.32, 0.0, 0.21),
                                                                 (TITAN_SHIN - 0.26, -0.01, 0.23), (TITAN_SHIN - 0.13, -0.04, 0.28),
                                                                 (TITAN_SHIN - 0.03, -0.05, 0.29), (TITAN_SHIN, -0.05, 0.24))],
                             rounded(14), UNDER, up=(1, 0, 0)), 1), 160)
    parts = [core, *cracked(core, spread(core, 12, 4), 0.045, 0.028, 4)]
    # A vertical limb's z points back in the game, so the claws reach toward -z.
    for x in (-0.17, 0.0, 0.17):
        base = Vector((x, TITAN_SHIN - 0.11, -0.24 + abs(x) * 0.3))
        parts.append(horn(base, base + Vector((x * 0.25, 0.05, -0.12)), base + Vector((x * 0.4, 0.11, -0.24)), 0.085, SHELL, 0.3))
    limb_parts("titan_leg_lower", parts, TITAN_SHIN, TITAN_LEG)


# The Rime Wyrm, after art_refs/concepts/boss_wyrm.jpeg: a long larva of pale ice blocks, each segment a ring
# of bevelled blocks over a deep blue glow, clusters of ice crystals along its back and a pair of short
# legs under each; a white helmet of a head with glowing eyes down its sides over a jaw of ice fangs and two
# great mandibles, and a capped, fanged tail. The game strings the segments out along a wave.

ICE = material("Ice", (0.6, 0.85, 1.0), 0.1)
CAP = material("Cap", (0.85, 0.88, 0.9), 0.35)
# A segment's centre above the ground, its half width and half height, and the spacing of segments.
WYRM_HEIGHT, WYRM_WIDTH, WYRM_DEPTH, WYRM_STEP = 0.29, 0.22, 0.2, 0.2
# The blocks round a segment, by the angles they span (0 is out to the side, a quarter turn is up).
WYRM_BLOCKS = [(math.pi / 2 - 0.42, math.pi / 2 + 0.42), (0.38, math.pi / 2 - 0.5), (math.pi / 2 + 0.5, math.pi - 0.38),
               (-0.6, 0.3), (math.pi - 0.3, math.pi + 0.6)]


def wyrm_blocks(z0, z1, scale=1.0):
    """A ring of flat ice slabs from `z0` back to `z1`, bevelled, the front of each tucked in."""
    blocks = []
    for a0, a1 in WYRM_BLOCKS:
        ring = [((0, WYRM_HEIGHT, z0 + (z1 - z0) * f), (WYRM_WIDTH * m * scale, WYRM_DEPTH * m * scale))
                for f, m in ((0.0, 0.9), (0.2, 1.0), (1.0, 1.0))]
        blocks.append(carved(sweep(ring, arc(2, a0, a1, 0.3, 3.0), SHELL), 0.016))
    return blocks


def frosted(o):
    """Ice keeps little grime and no dust: `o`'s wear (red the light left in its crevices, green the lack
    of scuffs) softened toward clean."""
    colors = o.data.color_attributes["Wear"]
    for c in colors.data:
        r, gr, b, a = c.color
        c.color = (1.0 - (1.0 - r) * 0.5, 1.0 - (1.0 - gr) * 0.2, b, a)
    return o


def crystal(base, tip, r, mat):
    """A six-sided crystal from `base` to a point at `tip`."""
    a, b = Vector(base), Vector(tip)
    d = b - a
    up = d.orthogonal()
    return chamfered(sweep([(a - d * 0.1, (r * 0.8, r * 0.8)), (a + d * 0.65, (r, r)), (b, (r * 0.08, r * 0.08))],
                           rounded(6, 2.0), mat, up=up), 0.006)


def wyrm_segment(name, seed):
    """A body segment about its own middle on the ground: a ring of blocks, a cluster of crystals up its
    back, and a short leg down each side."""
    rng = random.Random(seed)
    core = soft(sweep([((0, WYRM_HEIGHT, z), (WYRM_WIDTH * 0.9, WYRM_DEPTH * 0.9)) for z in (-0.13, 0.13)], rounded(12), UNDER), 1)
    # A gap between one segment's blocks and the next's, where the glow shows.
    parts = [core, *wyrm_blocks(WYRM_STEP / 2 - 0.02, -WYRM_STEP / 2 + 0.02)]
    top = WYRM_HEIGHT + WYRM_DEPTH
    for _ in range(rng.randint(6, 9)):
        x, z = rng.uniform(-0.09, 0.09), rng.uniform(-0.07, 0.06)
        h = rng.uniform(0.12, 0.28) * (1.0 - abs(x) * 3.0)
        base = Vector((x, top - 0.03 - abs(x) * 0.3, z))
        parts.append(crystal(base, base + Vector((x * 1.8 + rng.uniform(-0.03, 0.03), h, -h * rng.uniform(0.2, 0.6))),
                             rng.uniform(0.026, 0.044), ICE))
    for side in (-1, 1):
        # A thigh out from under the blocks to a knee, and a shin down to a blunt foot.
        parts.append(soft(sweep([((side * 0.13, WYRM_HEIGHT - 0.08, 0.0), (0.056, 0.056)),
                                 ((side * 0.22, WYRM_HEIGHT - 0.09, 0.005), (0.054, 0.054)),
                                 ((side * 0.29, WYRM_HEIGHT - 0.11, 0.01), (0.05, 0.05))], rounded(8), SHELL, up=(0, 0, 1)), 1))
        parts.append(carved(sweep([((side * 0.29, WYRM_HEIGHT - 0.08, 0.01), (0.052, 0.046)), ((side * 0.31, 0.08, 0.02), (0.044, 0.04)),
                                   ((side * 0.32, 0.0, 0.03), (0.03, 0.026))], rounded(8, 2.6), SHELL, up=(0, 0, 1)), 0.01))
    return frosted(wear(join(name, parts)))


def wyrm_head():
    """The head about where it meets the first segment, on the ground: a smooth white helmet over a dark
    jaw ringed with ice fangs, three glowing eyes down each side of it, and two mandibles."""
    cap = carved(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in ((-0.06, 0.29, 0.2, 0.17), (0.06, 0.3, 0.21, 0.17),
                                                                   (0.18, 0.28, 0.2, 0.15), (0.28, 0.24, 0.16, 0.12),
                                                                   (0.34, 0.2, 0.1, 0.08))],
                       arch(16, 0.4, 0.35), CAP), 0.014)
    jaw = soft(sweep([((0, y, z), (sx, sy)) for z, y, sx, sy in ((-0.08, 0.25, 0.17, 0.14), (0.1, 0.21, 0.17, 0.12),
                                                                (0.24, 0.17, 0.12, 0.09), (0.3, 0.15, 0.07, 0.06))], rounded(12), UNDER), 1)
    parts = [cap, jaw, *wyrm_blocks(0.0, -0.1, 1.04)]
    # Fangs round the rim of the jaw, longest at the front.
    for i in range(9):
        a = math.pi * (0.1 + 0.8 * i / 8)
        x, z = math.cos(a) * 0.13, 0.17 + math.sin(a) * 0.14
        h = 0.06 + 0.05 * math.sin(a)
        parts.append(crystal((x, 0.16, z), (x * 1.1, 0.16 - h, z + 0.02), 0.016, ICE))
    for side in (-1, 1):
        # Three eyes down the side of the helmet near its front, the middle one biggest.
        for y, z, r in ((0.27, 0.13, 0.022), (0.25, 0.19, 0.03), (0.23, 0.25, 0.022)):
            at, n = surface(cap, (side * 0.5, y, z + 0.1), (-side * 0.5, 0, -0.1))
            parts.append(blob(at - n * r * 0.3, (r, r, r), EYE, 12, 6))
        # A mandible: out of the jaw's side, forward and hooked in.
        parts.append(horn((side * 0.12, 0.15, 0.2), (side * 0.17, 0.1, 0.36), (side * 0.07, 0.06, 0.46), 0.03, ICE, 0.15))
    return frosted(wear(join("wyrm_head", parts)))


def wyrm_tail():
    """The tail about where it meets the last segment, on the ground: a shorter ring of blocks tapering to
    a white cap, with a fringe of ice fangs under it."""
    core = soft(sweep([((0, WYRM_HEIGHT - 0.02 * f, -0.2 * f), (WYRM_WIDTH * (0.9 - 0.3 * f), WYRM_DEPTH * (0.9 - 0.3 * f)))
                       for f in (0.0, 0.5, 1.0)], rounded(12), UNDER), 1)
    cap = carved(sweep([((0, WYRM_HEIGHT - 0.03, z), (sx, sy)) for z, sx, sy in ((-0.08, 0.17, 0.15), (-0.18, 0.15, 0.13),
                                                                                (-0.26, 0.1, 0.09), (-0.3, 0.05, 0.05))],
                       arch(14, 0.3, 0.35), CAP), 0.012)
    parts = [core, cap, *wyrm_blocks(0.02, -0.1, 0.96)]
    for i in range(5):
        x = (i - 2) * 0.05
        parts.append(crystal((x, WYRM_HEIGHT - 0.12, -0.24 + abs(x) * 0.4), (x * 1.2, 0.05, -0.27 + abs(x) * 0.4), 0.016, ICE))
    return frosted(wear(join("wyrm_tail", parts)))


crawler_body()
crawler_head()
crawler_legs()
stalker_body()
stalker_head()
stalker_scythe()
stalker_legs()
grazer_body()
grazer_head()
grazer_legs()
queen_body()
queen_head()
queen_scythe()
queen_legs()
titan_body()
titan_head()
titan_legs()
for i in range(3):
    wyrm_segment("wyrm_segment_%d" % i, i)
wyrm_head()
wyrm_tail()
for o in bpy.context.scene.objects:
    o.location = (0, 0, 0)
    print(o.name, len(o.data.vertices), "verts")

if PREVIEW:
    # Lay out a crawler as the game assembles one, the other creatures' bodies with their heads on, and a
    # short wyrm in a straight line.
    def put(name, at, scale=(1, 1, 1), rot=(0, 0, 0)):
        src = bpy.data.objects[name]
        o = link(bpy.data.objects.new(name + "_show", src.data))
        o.location = at
        o.scale = scale
        o.rotation_euler = rot
        return o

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

    crawler(-4.0)
    for x, kind, neck in ((-1.6, "stalker", STALKER_NECK), (0.8, "grazer", GRAZER_NECK), (3.6, "queen", QUEEN_NECK),
                          (7.0, "titan", TITAN_NECK)):
        put(kind + "_body", (x, 0, 0))
        put(kind + "_head", Vector(g(*neck)) + Vector((x, 0, 0)))
    for i, name in enumerate(["wyrm_head", *["wyrm_segment_%d" % (k % 3) for k in range(5)], "wyrm_tail"]):
        put(name, (10.0, (i - 0.5 if 0 < i < 6 else min(i, 5)) * WYRM_STEP, 0))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.render.resolution_x = 1600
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
    cam.location = (3.3, -17.0, 5.5)
    cam.rotation_euler = (Vector((3.3, 0, 0.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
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
