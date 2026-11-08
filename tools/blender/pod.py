# Builds the crashed landing pod after art_refs/concepts/crash_pod.jpeg — a squat cone turned on a lathe in
# three off-white tiers between thick grey bands, over a charcoal heat-shield ring, orange stripes on the
# lowest and highest tier, a capped top with a stubby antenna; a big round hatch lit teal from inside
# with its door swung open on two hinges, six portholes round the middle tier, panel seams up each tier,
# a bolted thruster block on each side and four slab legs splayed out of brackets — and a torn hull plate
# for the debris round it.
# Exports godot/art/pod.glb; parts are in the pod's own frame (y along its axis, hatch facing +z) and
# painted in game by material slot: "Hull", "Scorch", "Dark", "Accent", "Glow".
# Run: blender -b -P tools/blender/pod.py -- [--preview out.png]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, carved, cyl, export, g, join, lathe, link, material, preview, select_only, surface  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/pod.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

HULL = material("Hull", (0.92, 0.85, 0.72), 0.45, 0.1)
SCORCH = material("Scorch", (0.03, 0.03, 0.028), 0.4, 0.5)
DARK = material("Dark", (0.1, 0.1, 0.1), 0.45, 0.6)
ACCENT = material("Accent", (0.85, 0.3, 0.035), 0.5)
# A soft emission, so the teal reads instead of blowing out to white.
GLOW = material("Glow", (0.05, 0.85, 0.75), 0.3, emit=(0.0, 0.36, 0.31))

# The hull's profile up its axis, (radius, height): heat shield, lower tier, a grooved band, middle tier,
# another band, top tier, and the rim round the recessed cap.
PROFILE = [(0.0, -2.36), (2.11, -2.36), (2.28, -2.33), (2.34, -2.24), (2.36, -2.04), (2.36, -1.7), (2.33, -1.62), (2.28, -1.59),
           (2.2, -1.58), (2.17, -1.3), (2.11, -1.0), (2.04, -0.75), (1.95, -0.475), (1.87, -0.25), (1.82, -0.145), (1.72, 0.02),
           (1.76, 0.03), (1.77, 0.06), (1.75, 0.18), (1.72, 0.2), (1.73, 0.22), (1.71, 0.26), (1.67, 0.28),
           (1.62, 0.28), (1.56, 0.4), (1.45, 0.62), (1.33, 0.86), (1.19, 1.1),
           (1.22, 1.11), (1.24, 1.15), (1.22, 1.3), (1.19, 1.32), (1.2, 1.34), (1.18, 1.41), (1.14, 1.43),
           (1.09, 1.43), (1.08, 1.44), (1.0, 1.58), (0.9, 1.76), (0.79, 1.95), (0.66, 2.14),
           (0.69, 2.15), (0.7, 2.19), (0.69, 2.25), (0.65, 2.28), (0.57, 2.28), (0.54, 2.24), (0.53, 2.2), (0.0, 2.2)]
# Which heights of the hull take which paint (a later range over an earlier one): the shield and the lip
# round its top, the stripes, the bands and the cap.
PAINT = [(-9.0, -1.585, SCORCH), (-1.65, -1.585, DARK), (-0.475, -0.145, ACCENT), (1.44, 1.58, ACCENT), (0.02, 0.28, DARK),
         (1.1, 1.43, DARK), (2.14, 9.0, DARK)]
HATCH_Y = -0.72


def turned(section, center, axis, mat, steps=32):
    """A ring of the closed cross-section `section` [(radius, height)] turned about game `axis` through
    game point `center`."""
    axis = Vector(axis).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    bm = bmesh.new()
    rings = []
    for i in range(steps):
        a = math.tau * i / steps
        out = u * math.cos(a) + v * math.sin(a)
        rings.append([bm.verts.new(g(*(Vector(center) + out * r + axis * h))) for r, h in section])
    n = len(section)
    for r0, r1 in zip(rings, rings[1:] + rings[:1]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Turned")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Turned", mesh))
    select_only(o)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    o.data.materials.append(mat)
    return o


def slab(outline, width, angle, mat):
    """A slab `width` thick across, its side `outline` [(radius, height)] in the upright plane at
    `angle` round the axis (from the hatch, toward +x)."""
    out, side = Vector((math.sin(angle), 0, math.cos(angle))), Vector((math.cos(angle), 0, -math.sin(angle)))
    bm = bmesh.new()
    loops = [[bm.verts.new(g(*(out * r + Vector((0, y, 0)) + side * s * width / 2))) for r, y in outline] for s in (-1, 1)]
    n = len(outline)
    bm.faces.new(loops[0])
    bm.faces.new(loops[1])
    for k in range(n):
        bm.faces.new((loops[0][k], loops[0][(k + 1) % n], loops[1][(k + 1) % n], loops[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Slab")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Slab", mesh))
    o.data.materials.append(mat)
    return carved(o, 0.03)


class Spot:
    """A point on the hull at `angle` round the axis (from the hatch, toward +x) and height `y`, with the
    hull's normal there, the directions up its slope and across it, and the Blender euler that stands a
    box's depth along the normal."""

    def __init__(self, hull, angle, y):
        self.at, self.n = surface(hull, (math.sin(angle) * 5, y, math.cos(angle) * 5), (-math.sin(angle), 0, -math.cos(angle)))
        tilt = math.asin(max(-1.0, min(1.0, self.n.y)))
        self.side = Vector((math.cos(angle), 0, -math.sin(angle)))
        self.up = self.n.cross(self.side).normalized()
        self.rot = (-tilt, 0, angle)

    def __call__(self, out, up=0.0, across=0.0):
        """A game point `out` along the normal, `up` the slope and `across` it from the spot."""
        return tuple(self.at + self.n * out + self.up * up + self.side * across)


# The hull: turned, painted by height, and a lit doorway sunk into it behind the hatch.
hull = lathe(PROFILE, HULL)
select_only(hull)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
for _lo, _hi, mat in PAINT:
    if mat.name not in hull.data.materials:
        hull.data.materials.append(mat)
slots = [m.name for m in hull.data.materials]
for f in hull.data.polygons:
    for lo, hi, mat in PAINT:
        if lo < f.center.z < hi:
            f.material_index = slots.index(mat.name)
hatch = Spot(hull, 0.0, HATCH_Y)
doorway = cyl(hatch(0.4), hatch(-0.5), 0.46, GLOW, 32)
cut = hull.modifiers.new("Doorway", "BOOLEAN")
cut.operation = "DIFFERENCE"
cut.solver = "EXACT"
cut.material_mode = "TRANSFER"
cut.object = doorway
select_only(hull)
bpy.ops.object.modifier_apply(modifier="Doorway")
bpy.data.objects.remove(doorway)
parts = [hull]

# The hatch: a thick stepped frame, two hinges on its left, the door swung out on them.
# Its inner wall stands just inside the doorway's, so the two never fight.
FRAME = [(0.44, -0.1), (0.44, 0.06), (0.48, 0.12), (0.57, 0.12), (0.59, 0.1), (0.62, 0.15), (0.7, 0.15), (0.74, 0.1),
         (0.75, -0.3)]
parts.append(turned(FRAME, hatch(0.0), hatch.n, DARK, 40))
hinge = Vector(hatch(0.16, 0.0, -0.78))
for h in (-0.32, 0.32):
    parts.append(cyl(tuple(hinge + hatch.up * (h - 0.11)), tuple(hinge + hatch.up * (h + 0.11)), 0.06, DARK, 12))
    parts.append(box(tuple(hinge + hatch.up * h + hatch.side * 0.1), (0.2, 0.16, 0.06), DARK, rot=hatch.rot, bevel=0.015))
# Swung about the hinge by OPEN radians: its face turns from the hull's normal toward the right.
OPEN = math.radians(100)
door_out = hatch.n * math.cos(OPEN) - hatch.side * math.sin(OPEN)
door_at = hinge + (hatch.side * math.cos(OPEN) + hatch.n * math.sin(OPEN)) * 0.6
DOOR = [(0.42, -0.05), (0.42, 0.04), (0.45, 0.08), (0.52, 0.08), (0.56, 0.04), (0.56, -0.05), (0.52, -0.08), (0.45, -0.08)]
parts.append(turned(DOOR, tuple(door_at), door_out, DARK, 36))
parts.append(cyl(tuple(door_at - door_out * 0.04), tuple(door_at + door_out * 0.04), 0.43, GLOW, 36))

# Panel seams up each tier, clear of the hatch, thrusters and leg brackets: (bottom, top, angles).
SEAMS = [(-1.56, 0.0, (0.52, 2.04, math.pi, -1.87, -1.08)), (0.3, 1.08, [math.pi / 6 + k * math.pi / 3 for k in range(6)]),
         (1.45, 2.12, [0.26 + k * math.pi / 3 for k in range(6)])]
for lo, hi, angles in SEAMS:
    for a in angles:
        s = Spot(hull, a, (lo + hi) / 2)
        parts.append(box(s(0.0), (0.018, (hi - lo) / s.up.y, 0.018), DARK, rot=s.rot, bevel=0.0))

# Portholes round the middle tier: a thick rim round teal glass.
RIM = [(0.19, -0.12), (0.19, 0.05), (0.22, 0.08), (0.27, 0.08), (0.3, 0.05), (0.3, -0.12)]
for k in range(6):
    s = Spot(hull, k * math.pi / 3, 0.71)
    parts.append(turned(RIM, s(0.0), s.n, DARK, 24))
    parts.append(cyl(s(-0.06), s(0.03), 0.195, GLOW, 24))

# A thruster block on each side: a plate on the hull, a deep lower block and a shallower upper one with
# a spine down both, bolts at their corners.
for side in (-1, 1):
    s = Spot(hull, 0.09 + side * math.pi / 2, -1.25)
    parts.append(box(s(0.0), (0.74, 1.1, 0.14), DARK, rot=s.rot, bevel=0.03))
    parts.append(box(s(0.16, -0.2), (0.62, 0.52, 0.32), DARK, rot=s.rot, bevel=0.06))
    parts.append(box(s(0.12, 0.26), (0.58, 0.4, 0.24), DARK, rot=s.rot, bevel=0.06))
    parts.append(box(s(0.3, 0.0), (0.22, 0.92, 0.12), DARK, rot=s.rot, bevel=0.03))
    for u, a, out in ((-0.38, -0.23, 0.32), (-0.38, 0.23, 0.32), (-0.04, -0.23, 0.32), (-0.04, 0.23, 0.32), (0.38, -0.22, 0.24),
                      (0.38, 0.22, 0.24)):
        parts.append(cyl(s(out - 0.02, u, a), s(out + 0.03, u, a), 0.04, DARK, 8))

# Four slab legs splayed out to the ground, each from a bracket on the lower tier.
for k in range(4):
    a = 0.87 + k * math.pi / 2
    s = Spot(hull, a, -1.0)
    r = math.hypot(s.at.x, s.at.z)
    parts.append(box(s(0.03), (0.78, 0.6, 0.18), DARK, rot=s.rot, bevel=0.03))
    parts.append(slab([(r - 0.1, -0.85), (r + 0.32, -0.85), (r + 1.12, -2.45), (r + 0.7, -2.45)], 0.56, a, HULL))

# The antenna: a stub on the cap toward the back right, a pipe leaning out of it.
base = Vector((math.sin(2.35) * 0.36, 2.16, math.cos(2.35) * 0.36))
parts.append(cyl(tuple(base), tuple(base + Vector((0, 0.2, 0))), 0.18, DARK, 16))
parts.append(cyl(tuple(base + Vector((0, 0.1, 0))), tuple(base + Vector((0.17, 0.72, -0.07))), 0.085, DARK, 12))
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
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
plate.data.materials.append(HULL)
plate.name = plate.data.name = "pod_plate"

if PREVIEW:
    preview(PREVIEW, [pod], 0, camera=(5.0, -13.0, 6.0), target=(0, 0, 0.2), lens=40)
export(OUT)
print("pod", len(pod.data.polygons), "faces")
