# Builds the dressing that sets the new worlds' creatures apart from the kinds whose bodies they wear, and
# the canopy glider, into godot/art/dressing.glb:
# - bloat_sac_0..2: the Spore Bloater's three swollen sacs on its abdomen (they pulse in the game);
# - vine_frond_0..3: the Vine Lurker's leafy fronds hanging off its back (they sway);
# - shard_cluster: the Shard Mite's crystals up its back;
# - hulk_plating and hulk_visor: the Hulk Drone's armour plates and the visor across its head;
# - bloom_crown: the Bloom Mother's crown of petals on her head;
# - core_plating: the Hulk Core's armour plates and the core ring glowing on its back;
# - glider_body, glider_wing and glider_tail: the canopy glider of Verdance, a ray-like flyer;
# - borer_auger and borer_ridge: a borer's spiral auger over its mandibles (anchored on its axis, about
#   which it turns in the game) and the spade plates down its back that shove the ground aside;
# - scuttler_bundle: the Rag Scuttler's hoard on its back, a rag sack bristling with scrap;
# - spitter_sac: a spitter's glowing gland on its shoulders with a spout to its mouth (anchored at its
#   base: it swells through the wind-up);
# - sentry_turret: the Hulk Sentry's gun housing, barrel and sight on the crawler's back;
# - hound_spines: a pack hound's ragged mane of spines down the stalker's neck and back.
# Each part is laid out in the game's frame at size 1 on the creature part it dresses (read from
# godot/art/creatures.glb so they sit on its surface), and its node sits at its anchor: the base a sac
# swells from, the root a frond or a wing turns about, or the head it rides (hulk_visor, bloom_crown, in
# the head's own frame). The glider faces +z, centred on its body; its right wing runs out along +x.
# Material slots: "Under", "Sac", "Frond", "Crystal", "Plate", "Visor", "Petal", "Core", "Shell",
# "Membrane", "Eye", "Rag", "Spine".
# Run: blender -b -P tools/blender/dressing.py -- [--preview out.png [--second]] [--out path]
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import carved, export, g, horn, join, material, rounded, soft, surface, sweep, wear  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/dressing.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

UNDER = material("Under", (0.2, 0.15, 0.2), 0.7)
SAC = material("Sac", (0.55, 0.85, 0.3), 0.3, emit=(0.3, 0.6, 0.15))
FROND = material("Frond", (0.2, 0.42, 0.22), 0.8)
CRYSTAL = material("Crystal", (0.5, 0.7, 1.0), 0.1, emit=(0.2, 0.4, 0.9))
PLATE = material("Plate", (0.3, 0.32, 0.36), 0.35, 0.8)
VISOR = material("Visor", (0.2, 0.6, 1.0), 0.15, emit=(0.2, 0.55, 1.0))
PETAL = material("Petal", (0.55, 0.25, 0.6), 0.6, emit=(0.15, 0.5, 0.35))
CORE = material("Core", (0.3, 0.7, 1.0), 0.2, emit=(0.3, 0.7, 1.0))
SHELL = material("Shell", (0.35, 0.25, 0.45), 0.7)
MEMBRANE = material("Membrane", (0.3, 0.75, 0.6), 0.6, emit=(0.05, 0.25, 0.2))
EYE = material("Eye", (0.6, 1.0, 0.7), 0.2, emit=(0.6, 1.0, 0.7))
RAG = material("Rag", (0.45, 0.38, 0.3), 0.9)
SPINE = material("Spine", (0.8, 0.75, 0.7), 0.4)
ROUND = rounded(10, 2.2)

# The creature parts the dressing sits on, read in for their surfaces and left out of the export.
bpy.ops.import_scene.gltf(filepath=ROOT + "/godot/art/creatures.glb")
BASE = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH"}
for o in BASE.values():
    o.location = (0, 0, 0)


def top(part, x, z):
    """The point on `part`'s upper surface over game (x, z), and its normal."""
    return surface(BASE[part], (x, 5.0, z), (0, -1, 0))


def side(part, y, z, s):
    """The point on `part`'s side `s` (-1 left, 1 right) at game height `y`, and its normal."""
    return surface(BASE[part], (s * 5.0, y, z), (-s, 0, 0))


def anchored(o, at):
    """`o` with its node at game point `at` and its mesh about it."""
    o.data.transform(Matrix.Translation(-Vector(g(*at))))
    o.location = g(*at)
    return o


def bloat_sacs():
    """Three bulging sacs up the crawler's abdomen, each a swollen bladder on a short collar, veined."""
    out = []
    for i, (x, z, r) in enumerate(((0.0, -0.55, 0.26), (-0.2, -0.82, 0.19), (0.22, -0.78, 0.17))):
        at, n = top("crawler_body", x, z)
        at -= n * 0.04
        c = at + n * r * 0.85
        sac = soft(sweep([(at, (r * 0.45, r * 0.45)), (at + n * r * 0.25, (r * 0.85, r * 0.85)), (c, (r, r)),
                          (at + n * r * 1.6, (r * 0.7, r * 0.7)), (at + n * r * 1.85, (r * 0.2, r * 0.2))], ROUND, SAC, up=n.orthogonal()), 2)
        collar = soft(sweep([(at - n * 0.03, (r * 0.55, r * 0.55)), (at + n * r * 0.2, (r * 0.5, r * 0.5))], ROUND, UNDER, up=n.orthogonal()), 1)
        veins = []
        for k in range(4):
            a = k * math.pi / 2 + i
            d = n.orthogonal().normalized()
            d = Matrix.Rotation(a, 3, n) @ d
            veins.append(horn(at + d * r * 0.4, c + d * r * 1.02, at + n * r * 1.7 + d * r * 0.3, 0.018, UNDER, end=0.5))
        out.append(anchored(wear(join("bloat_sac_%d" % i, [sac, collar, *veins])), at))
    return out


def vine_fronds():
    """Four long leafy fronds from the stalker's back, each a stem curling down a side with blades off it."""
    out = []
    rng = random.Random(4)
    for i, (z, s) in enumerate(((-0.35, 1), (-0.35, -1), (-0.8, 1), (-0.8, -1))):
        at, n = top("stalker_body", s * 0.08, z)
        out_dir = Vector((s, 0.25, -0.15)).normalized()
        pts = [at, at + out_dir * 0.25 + Vector((0, 0.08, 0)), at + out_dir * 0.45 + Vector((s * 0.05, -0.2, -0.1)),
               at + out_dir * 0.5 + Vector((s * 0.08, -0.55, -0.15))]
        stem = soft(sweep([(p, (0.03 * (1 - k * 0.2), 0.03 * (1 - k * 0.2))) for k, p in enumerate(pts)], ROUND, FROND, up=(0, 0, 1)), 1)
        parts = [stem]
        for k in range(5):
            f = 0.2 + k * 0.17
            p = pts[1].lerp(pts[3], f) if f > 0.33 else pts[0].lerp(pts[1], f * 3)
            leaf_dir = Vector((s * rng.uniform(0.5, 1.0), rng.uniform(-0.6, 0.1), rng.uniform(-0.6, 0.6))).normalized()
            length = rng.uniform(0.18, 0.3)
            parts.append(soft(sweep([(p, (0.01, 0.03)), (p + leaf_dir * length * 0.45, (0.012, 0.06)), (p + leaf_dir * length, (0.005, 0.01))],
                                    ROUND, FROND, up=leaf_dir.orthogonal()), 1))
        out.append(anchored(wear(join("vine_frond_%d" % i, parts)), at))
    return out


def crystal(base, tip, r, mat):
    a, b = Vector(base), Vector(tip)
    d = b - a
    return sweep([(a - d * 0.15, (r * 0.8, r * 0.8)), (a + d * 0.6, (r, r)), (b, (r * 0.06, r * 0.06))], rounded(6, 2.0), mat, up=d.orthogonal())


def shard_cluster():
    """Crystals breaking out along the crawler's back: tall ones down its spine, short ones splayed out."""
    rng = random.Random(7)
    parts = []
    for z in (0.35, 0.1, -0.2, -0.5, -0.8):
        for x in (-0.22, 0.0, 0.22):
            if x != 0.0 and rng.random() < 0.35:
                continue
            at, n = top("crawler_body", x, z)
            lean = Vector((x * 1.6 + rng.uniform(-0.15, 0.15), 1.0, rng.uniform(-0.3, 0.1))).normalized()
            h = (0.42 if x == 0.0 else 0.24) * rng.uniform(0.75, 1.2)
            parts.append(crystal(at - n * 0.05, at + lean * h, 0.055 if x == 0.0 else 0.04, CRYSTAL))
    return wear(join("shard_cluster", parts))


def plate(at, n, along, w, h, mat, curve=0.25):
    """A thick curved plate on a surface point, `w` across and `h` along `along`."""
    across = n.cross(along).normalized()
    pts = []
    for k in range(5):
        t = k / 4 - 0.5
        pts.append((at + across * t * w + n * (0.05 - curve * w * t * t), (h * 0.5, 0.025)))
    return soft(sweep(pts, rounded(8, 4.0), mat, up=n), 1)


def hulk_plating():
    """Armour bolted over the stalker's abdomen and chest: overlapping plates down the back and two over
    each flank."""
    parts = []
    for z in (-0.2, -0.45, -0.7, -0.95):
        at, n = top("stalker_body", 0.0, z)
        parts.append(plate(at, n, Vector((0, 0, 1)), 0.5, 0.26, PLATE))
    for z in (-0.35, -0.75):
        for s in (-1, 1):
            at, n = side("stalker_body", 0.75, z, s)
            parts.append(plate(at, n, Vector((0, 0, 1)), 0.28, 0.32, PLATE, 0.6))
    return wear(join("hulk_plating", parts))


def hulk_visor():
    """A band of glowing visor across the front of the stalker's head, in the head's frame, under a brow."""
    at, n = surface(BASE["stalker_head"], (0, 0.04, 2.0), (0, 0, -1))
    pts = [(at + Vector((s * 0.11, -0.01 * abs(s), -0.06 * s * s)) + n * 0.015, (0.02, 0.035)) for s in (-1.0, -0.5, 0.0, 0.5, 1.0)]
    band = soft(sweep(pts, rounded(8, 3.0), VISOR, up=(0, 1, 0)), 1)
    brow = soft(sweep([(p + Vector((0, 0.05, 0.005)), (0.018, 0.03)) for p, _s in pts], rounded(8, 3.0), PLATE, up=(0, 1, 0)), 1)
    return join("hulk_visor", [band, brow])


def bloom_crown():
    """A ring of fleshy petals opening out of the top of the queen's head, glowing at their hearts, round a
    cluster of stamens."""
    at, n = top("queen_head", 0.0, -0.05)
    parts = []
    for k in range(9):
        a = k / 9 * math.tau
        d = Vector((math.cos(a), 0.0, math.sin(a)))
        base = at + d * 0.16
        bend = base + d * 0.25 + Vector((0, 0.24, 0))
        tip = base + d * 0.46 + Vector((0, 0.3, 0))
        parts.append(soft(sweep([(base, (0.06, 0.02)), (bend, (0.12, 0.03)), (tip, (0.05, 0.01))], ROUND, PETAL, up=d.cross(Vector((0, 1, 0)))), 1))
    for k in range(6):
        a = k / 6 * math.tau + 0.3
        d = Vector((math.cos(a), 0.0, math.sin(a)))
        parts.append(horn(at, at + d * 0.08 + Vector((0, 0.3, 0)), at + d * 0.16 + Vector((0, 0.5, 0)), 0.03, CORE, end=0.8))
    return wear(join("bloom_crown", parts))


def core_plating():
    """The Hulk Core's armour: broad plates over its hump and shoulders, and a ring of glowing core set in
    its back behind them."""
    parts = []
    for x, z in ((0.0, 0.35), (-0.45, 0.15), (0.45, 0.15), (0.0, -0.3), (-0.5, -0.4), (0.5, -0.4)):
        at, n = top("titan_body", x, z)
        parts.append(plate(at, n, Vector((0, 0, 1)), 0.7, 0.42, PLATE, 0.2))
    at, n = top("titan_body", 0.0, 0.0)
    ring = soft(sweep([(at + n * 0.05 + Vector((math.cos(a) * 0.32, 0, math.sin(a) * 0.32)), (0.07, 0.07))
                       for a in (k / 16 * math.tau for k in range(17))], ROUND, CORE, up=(0, 1, 0)), 1)
    hub = soft(sweep([(at - n * 0.05, (0.2, 0.2)), (at + n * 0.12, (0.18, 0.18)), (at + n * 0.2, (0.06, 0.06))], ROUND, PLATE, up=(0, 0, 1)), 1)
    return wear(join("core_plating", [*parts, ring, hub]))


def glider():
    """The canopy glider: a flat ray-like body, a blunt head with four eyes over a mouth, broad wings of
    membrane on ribs, and a long whip of a tail."""
    body = soft(sweep([((0, 0, 0.75), (0.05, 0.04)), ((0, 0.02, 0.62), (0.16, 0.1)), ((0, 0.03, 0.35), (0.26, 0.14)), ((0, 0.02, 0.0), (0.28, 0.13)),
                       ((0, 0.0, -0.35), (0.18, 0.09)), ((0, 0.0, -0.55), (0.06, 0.05))], ROUND, SHELL), 2)
    ridge = soft(sweep([((0, 0.14, 0.4), (0.02, 0.03)), ((0, 0.17, 0.1), (0.04, 0.05)), ((0, 0.13, -0.3), (0.02, 0.03))], ROUND, UNDER, up=(0, 0, 1)), 1)
    eyes = []
    for s in (-1, 1):
        for x, z in ((0.07, 0.62), (0.12, 0.54)):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.028, location=g(s * x, 0.07, z))
            e = bpy.context.active_object
            e.data.materials.append(EYE)
            eyes.append(e)
    parts = [wear(join("glider_body", [body, ridge, *eyes]))]
    # The wing from its root at x 0.22: a membrane between three ribs, swept back to a point.
    ribs = []
    for z0, tip in ((0.25, (1.4, 0.06, -0.05)), (0.0, (1.25, 0.03, -0.45)), (-0.25, (0.6, 0.0, -0.55))):
        ribs.append(horn((0.2, 0.0, z0), ((0.2 + tip[0]) * 0.5, 0.08, (z0 + tip[2]) * 0.5), tip, 0.03, SHELL, end=0.3))
    membrane = soft(sweep([((0.2, 0.0, 0.0), (0.008, 0.32)), ((0.6, 0.05, -0.1), (0.008, 0.36)), ((1.0, 0.05, -0.22), (0.006, 0.28)),
                           ((1.38, 0.04, -0.2), (0.004, 0.12))], ROUND, MEMBRANE, up=(0, 0, 1)), 1)
    parts.append(anchored(wear(join("glider_wing", [membrane, *ribs])), (0.2, 0.0, 0.0)))
    tail = soft(sweep([((0, 0, -0.5), (0.05, 0.04)), ((0, 0.02, -0.9), (0.03, 0.025)), ((0, 0.05, -1.4), (0.015, 0.015)), ((0, 0.04, -1.8), (0.005, 0.005))],
                      ROUND, SHELL), 1)
    fin = soft(sweep([((0, 0.05, -1.55), (0.12, 0.005)), ((0, 0.05, -1.7), (0.08, 0.004)), ((0, 0.04, -1.8), (0.01, 0.002))], ROUND, MEMBRANE, up=(1, 0, 0)), 1)
    parts.append(anchored(join("glider_tail", [tail, fin]), (0.0, 0.0, -0.5)))
    return parts


# Where the crawler's head sits on its body (Creature._build_crawler), and the front of its face.
CRAWLER_NECK = Vector((0, 0.43, 0.72))


def borer_auger():
    """A spiral auger jutting from over the crawler's mandibles: a cone wound with a raised flute, on a
    collar. Its node is on its axis at the collar, the axis along +z."""
    face, _n = surface(BASE["crawler_head"], (0, 0.16, 5.0), (0, 0, -1))
    base = CRAWLER_NECK + Vector((0, 0.16, max(face.z, 0.3)))
    length = 0.75
    cone = soft(sweep([(base + Vector((0, 0, k * length)), (0.15 * (1 - k) + 0.01, 0.15 * (1 - k) + 0.01)) for k in (0.0, 0.3, 0.6, 0.9, 1.0)],
                      rounded(12, 2.0), PLATE, up=(0, 1, 0)), 1)
    collar = soft(sweep([(base + Vector((0, 0, -0.08)), (0.13, 0.13)), (base + Vector((0, 0, 0.02)), (0.17, 0.17))], rounded(12, 2.0), UNDER, up=(0, 1, 0)), 1)
    flute = []
    for k in range(22):
        t = k / 21
        a = t * math.tau * 2.5
        r = 0.15 * (1 - t) + 0.025
        flute.append((base + Vector((math.cos(a) * r, math.sin(a) * r, t * length * 0.95)), (0.02 * (1 - t) + 0.006, 0.012)))
    thread = soft(sweep(flute, rounded(6, 2.0), PLATE, up=(0, 0, 1)), 1)
    return anchored(wear(join("borer_auger", [cone, collar, thread])), base)


def borer_ridge():
    """Spade plates down the crawler's back, each tipped up at its rear edge, the way a shovel throws."""
    parts = []
    for i, z in enumerate((0.3, 0.02, -0.28, -0.58)):
        at, n = top("crawler_body", 0.0, z)
        w = 0.36 - i * 0.04
        parts.append(plate(at + n * 0.02, n, Vector((0, 0.35, 1)).normalized(), w, 0.24, PLATE, 0.35))
        parts.append(horn(at + n * 0.04, at + n * 0.14 + Vector((0, 0, -0.08)), at + n * 0.2 + Vector((0, 0, -0.2)), 0.04, PLATE, end=0.3))
    return wear(join("borer_ridge", parts))


def scuttler_bundle():
    """A lumpy sack of rags lashed on the crawler's back, rods and a bent plate of scrap sticking out."""
    rng = random.Random(11)
    at, n = top("crawler_body", 0.0, -0.3)
    sack = soft(sweep([(at - n * 0.05 + Vector((0, 0, 0.35)), (0.12, 0.08)), (at + n * 0.15 + Vector((0, 0, 0.2)), (0.3, 0.2)),
                       (at + n * 0.22 + Vector((0.03, 0, -0.1)), (0.34, 0.24)), (at + n * 0.16 + Vector((0, 0, -0.42)), (0.26, 0.18)),
                       (at + n * 0.02 + Vector((0, 0, -0.6)), (0.1, 0.07))], rounded(10, 2.2), RAG, up=n), 2)
    knot = soft(sweep([(at + n * 0.28 + Vector((0, 0, 0.12)), (0.06, 0.06)), (at + n * 0.42 + Vector((0.04, 0, 0.2)), (0.04, 0.03))], ROUND, RAG, up=(0, 0, 1)), 1)
    lash = []
    for z in (0.1, -0.25):
        lash.append(soft(sweep([(at + Vector((s * 0.36, -0.12 + 0.3 * math.cos(s * 1.2), z)), (0.018, 0.018)) for s in (-1.0, -0.6, 0.0, 0.6, 1.0)],
                               ROUND, RAG, up=(0, 0, 1)), 1))
    scrap = []
    for k in range(4):
        base = at + n * 0.2 + Vector((rng.uniform(-0.15, 0.15), 0, rng.uniform(-0.35, 0.1)))
        tip = base + Vector((rng.uniform(-0.25, 0.25), rng.uniform(0.25, 0.45), rng.uniform(-0.35, -0.05)))
        scrap.append(horn(base, base.lerp(tip, 0.5) + Vector((0.03, 0, 0)), tip, 0.022, PLATE, end=0.9))
    sheet = plate(at + n * 0.3 + Vector((0.12, 0, -0.2)), Vector((0.5, 1, 0.2)).normalized(), Vector((0, 0.3, 1)).normalized(), 0.22, 0.16, PLATE, 0.6)
    return wear(join("scuttler_bundle", [sack, knot, *lash, *scrap, sheet]))


def spitter_sac():
    """A spitter's gland: a round glowing bladder on the crawler's shoulders, a ribbed collar at its base
    and a spout running forward over the head to its mouth. Anchored at its base."""
    at, n = top("crawler_body", 0.0, 0.12)
    r = 0.24
    sac = soft(sweep([(at - n * 0.03, (r * 0.5, r * 0.5)), (at + n * r * 0.4, (r * 0.95, r * 0.9)), (at + n * r * 1.0 + Vector((0, 0, 0.03)), (r, r * 0.95)),
                      (at + n * r * 1.6, (r * 0.65, r * 0.6)), (at + n * r * 1.9, (r * 0.15, r * 0.15))], ROUND, SAC, up=(0, 0, 1)), 2)
    collar = soft(sweep([(at - n * 0.04, (r * 0.62, r * 0.62)), (at + n * 0.06, (r * 0.58, r * 0.58))], ROUND, UNDER, up=(0, 0, 1)), 1)
    face, _n = surface(BASE["crawler_head"], (0, 0.2, 5.0), (0, 0, -1))
    mouth = CRAWLER_NECK + face + Vector((0, -0.02, -0.04))
    spout = horn(at + n * r * 0.8 + Vector((0, 0, r * 0.7)), (at + mouth) * 0.5 + Vector((0, 0.22, 0)), mouth, 0.06, UNDER, end=0.6)
    return anchored(wear(join("spitter_sac", [sac, collar, spout])), at)


def sentry_turret():
    """The Hulk Sentry's gun on the crawler's back: a squat round housing on a ring, a long barrel with a
    muzzle brake run out over the head, and a glowing sight on the housing's front."""
    at, n = top("crawler_body", 0.0, -0.1)
    ring = soft(sweep([(at - n * 0.03, (0.3, 0.3)), (at + n * 0.06, (0.28, 0.28))], rounded(16, 2.0), PLATE, up=(0, 0, 1)), 1)
    house = soft(sweep([(at + n * 0.05 + Vector((0, 0, -0.28)), (0.18, 0.12)), (at + n * 0.14 + Vector((0, 0, -0.12)), (0.26, 0.16)),
                        (at + n * 0.15 + Vector((0, 0, 0.12)), (0.25, 0.15)), (at + n * 0.1 + Vector((0, 0, 0.3)), (0.15, 0.1))],
                       rounded(10, 3.5), PLATE, up=(0, 1, 0)), 1)
    muzzle = at + n * 0.17 + Vector((0, 0.04, 1.15))
    barrel = carved(sweep([(at + n * 0.17 + Vector((0, 0, 0.25)), (0.05, 0.05)), (muzzle, (0.04, 0.04))], rounded(10, 2.0), PLATE, up=(0, 1, 0)))
    brake = carved(sweep([(muzzle + Vector((0, 0, -0.12)), (0.07, 0.07)), (muzzle + Vector((0, 0, 0.02)), (0.07, 0.07))], rounded(8, 3.0), PLATE, up=(0, 1, 0)))
    sight = soft(sweep([(at + n * 0.28 + Vector((0.12, 0, 0.18)), (0.05, 0.035)), (at + n * 0.28 + Vector((0.12, 0, 0.3)), (0.045, 0.03))],
                       rounded(8, 3.0), VISOR, up=(0, 1, 0)), 1)
    return wear(join("sentry_turret", [ring, house, barrel, brake, sight]))


def hound_spines():
    """A ragged mane of spines from the stalker's chest down its back, longest over the shoulders, raked
    back, a pair splayed out at each row."""
    rng = random.Random(5)
    parts = []
    for i, z in enumerate((0.15, -0.05, -0.25, -0.45, -0.65, -0.85)):
        h = (0.38 if i < 2 else 0.3 - i * 0.03) * rng.uniform(0.85, 1.15)
        for x in (0.0, -0.1, 0.1):
            at, n = top("stalker_body", x, z)
            lean = Vector((x * 3.0, 1.0, -0.9)).normalized()
            k = 1.0 if x == 0.0 else 0.65
            parts.append(horn(at - n * 0.03, at + lean * h * k * 0.5 + Vector((0, 0.04, 0)), at + lean * h * k, 0.035 * k, SPINE, end=0.15))
    return wear(join("hound_spines", parts))


made = [*bloat_sacs(), *vine_fronds(), shard_cluster(), hulk_plating(), hulk_visor(), bloom_crown(), core_plating(), *glider(), borer_auger(), borer_ridge(), scuttler_bundle(), spitter_sac(), sentry_turret(),
        hound_spines()]
for o in made:
    print(o.name, sum(len(f.vertices) - 2 for f in o.data.polygons), "triangles")

if PREVIEW:
    # Each dressing on the part it dresses, heads at their necks, the glider with both wings.
    def show(src, at, scale=(1, 1, 1)):
        o = bpy.data.objects.new(src.name + "_show", src.data)
        bpy.context.scene.collection.objects.link(o)
        o.location = Vector(src.location) + Vector(at)
        o.scale = scale
        return o

    shows = []
    first = ((-6.0, "crawler", None, None, ["bloat_sac_0", "bloat_sac_1", "bloat_sac_2"]),
             (-3.6, "crawler", None, None, ["shard_cluster"]),
             (-1.2, "stalker", "stalker_head", (0, 1.47, 0.38), [f"vine_frond_{i}" for i in range(4)]),
             (1.0, "stalker", "stalker_head", (0, 1.47, 0.38), ["hulk_plating"]),
             (3.6, "queen", "queen_head", (0, 0.8, 0.58), []),
             (7.4, "titan", "titan_head", (0, 0.98, 0.64), ["core_plating"]))
    # --second: the borers', scuttler's, spitters', sentry's and hounds' dressing instead.
    second = ((-6.0, "crawler", "crawler_head", (0, 0.43, 0.72), ["borer_auger", "borer_ridge"]),
              (-3.6, "crawler", "crawler_head", (0, 0.43, 0.72), ["scuttler_bundle"]),
              (-1.2, "crawler", "crawler_head", (0, 0.43, 0.72), ["spitter_sac"]),
              (1.0, "crawler", "crawler_head", (0, 0.43, 0.72), ["sentry_turret"]),
              (3.6, "stalker", "stalker_head", (0, 1.47, 0.38), ["hound_spines"]))
    for x, body, head, neck, dress in second if "--second" in args else first:
        shows.append(show(BASE[body + "_body"], (x, 0, 0)))
        for name in dress:
            shows.append(show(bpy.data.objects[name], (x, 0, 0)))
        if head:
            shows.append(show(BASE[head], Vector(g(*neck)) + Vector((x, 0, 0))))
        if "hulk_plating" in dress:
            shows.append(show(bpy.data.objects["hulk_visor"], Vector(g(*neck)) + Vector((x, 0, 0))))
        if body == "queen":
            shows.append(show(bpy.data.objects["bloom_crown"], Vector(g(*neck)) + Vector((x, 0, 0))))
    if "--second" not in args:
        for w in ("glider_body", "glider_tail", "glider_wing"):
            shows.append(show(bpy.data.objects[w], (10.5, 0, 1.0)))
        shows.append(show(bpy.data.objects["glider_wing"], (10.5 - 0.4, 0, 1.0), (-1, 1, 1)))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 640
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.42, 0.33, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    scene.collection.objects.link(sun)
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    cam.location = (2.2, -13.0, 5.0)
    cam.rotation_euler = (Vector((2.2, 0, 0.9)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 22
    scene.camera = cam
    for o in scene.objects:
        o.hide_render = o.type == "MESH" and "_show" not in o.name
    scene.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
    for o in shows:
        bpy.data.objects.remove(o)

for o in BASE.values():
    bpy.data.objects.remove(o)
export(OUT)
