# Builds the ship blocks — armour, cockpit, thruster housings (ion and chemical nozzles), gyro, battery,
# reactor, cargo, hydrogen tank, wheel, connector, landing gear, the N1–N3 blocks and the large-grid only docking port, large refinery, large cargo and station assembler —
# into godot/art/ships.glb. Each is
# one 2.5 m block about its own centre; thrusters' nozzles point down -y (the game turns them).
# Painted in game by slot: "Hull", "Dark", "Trim", "Glass", "Glow", "Ion", "Cargo", "Tyre", "Furnace".
# Run: blender -b -P tools/blender/ships.py -- [--preview out.png [--new | --large | --late]] [--out path]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, finish, g, join, lathe, link, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/ships.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

HULL = material("Hull", (0.72, 0.73, 0.75), 0.45, 0.4)
DARK = material("Dark", (0.2, 0.21, 0.24), 0.4, 0.6)
TRIM = material("Trim", (0.95, 0.55, 0.15), 0.5)
GLASS = material("Glass", (0.25, 0.55, 0.7), 0.05, 0.3)
GLOW = material("Glow", (0.3, 1.0, 0.8), 0.3, emit=(0.3, 1.0, 0.8))
ION = material("Ion", (0.2, 0.25, 0.35), 0.3, emit=(0.3, 0.6, 1.0))
CARGO = material("Cargo", (0.55, 0.5, 0.35), 0.65, 0.2)
TYRE = material("Tyre", (0.08, 0.08, 0.09), 0.95)
FURNACE = material("Furnace", (1.0, 0.45, 0.1), 0.4, emit=(1.0, 0.4, 0.08))
# v12: instrument screens inside the cockpit (painted in game with a scrolling glow) and the blinking
# hazard lamps on connectors and landing gear.
SCREEN = material("Screen", (0.1, 0.35, 0.4), 0.2, emit=(0.2, 0.9, 1.0))
LAMP = material("Lamp", (1.0, 0.6, 0.15), 0.3, emit=(1.0, 0.6, 0.15))

B = 2.5
H = B / 2


def panel_cube(name, mat, inset=0.12):
    """A beveled block with an inset panel on each face and dark seams round it."""
    p = [box((0, 0, 0), (B * 0.98, B * 0.98, B * 0.98), mat, bevel=0.08)]
    for axis in range(3):
        for s in (-1, 1):
            c = [0.0, 0.0, 0.0]
            c[axis] = s * (H - 0.01)
            size = [B * 0.7, B * 0.7, B * 0.7]
            size[axis] = 0.04
            p.append(box(tuple(c), tuple(size), DARK, bevel=0.0))
            c[axis] = s * (H + 0.005)
            size = [B * 0.64, B * 0.64, B * 0.64]
            size[axis] = 0.03
            p.append(box(tuple(c), tuple(size), mat, bevel=0.01))
    return join(name, p)


def armor():
    obj = panel_cube("armor", HULL)
    # v12 greebles: a few bolts at each top panel's corners and a small vent, so plain hull isn't bare.
    p = [obj]
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(cyl((sx * B * 0.28, H + 0.02, sz * B * 0.28), (sx * B * 0.28, H + 0.06, sz * B * 0.28), 0.05, DARK, 8))
    for i in range(3):
        p.append(box((B * 0.12, H + 0.035, -B * 0.1 + i * 0.12), (B * 0.24, 0.03, 0.05), DARK, bevel=0.0))
    return join("armor", p)


def cockpit():
    """A hull base with a sloped, framed canopy rising to the front (-z) and an orange trim line."""
    p = [box((0, -B * 0.19, 0), (B * 0.98, B * 0.6, B * 0.98), HULL, bevel=0.06),
         # v14 V2: the cabin floor dark, the orange trim a band round its edge only (a whole orange slab lit
         # by the sun through the canopy glared in the pilot's view).
         box((0, B * 0.11, 0), (B * 0.97, 0.11, B * 0.97), DARK, bevel=0.01)]
    for sx, sz, w, d in [(0, 1, B * 0.99, 0.1), (0, -1, B * 0.99, 0.1), (1, 0, 0.1, B * 0.99), (-1, 0, 0.1, B * 0.99)]:
        p.append(box((sx * (B * 0.99 - 0.1) / 2, B * 0.11, sz * (B * 0.99 - 0.1) / 2), (w, 0.12, d), TRIM, bevel=0.01))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=g(0, B * 0.12, -B * 0.05))
    dome = bpy.context.active_object
    dome.scale = (B * 0.44, B * 0.46, B * 0.36)
    p.append(finish(dome, GLASS, smooth=True))
    for x in (-0.35, 0.35):
        p.append(cyl((x * B, B * 0.14, -B * 0.42), (x * B * 0.5, B * 0.45, B * 0.1), 0.05, DARK, 8))
    p.append(cyl((0, B * 0.14, -B * 0.48), (0, B * 0.47, 0.0), 0.05, DARK, 8))
    # v12, inside the canopy: a console sloping up at the front with three screens, a seat behind it, and
    # side panels with switch rows, so the pilot's own view sees a lit cabin.
    p.append(box((0, B * 0.2, -B * 0.3), (B * 0.62, B * 0.16, B * 0.16), DARK, rot=(math.radians(-30), 0, 0), bevel=0.02))
    for x in (-0.2, 0.0, 0.2):
        p.append(box((x * B, B * 0.24, -B * 0.36), (B * 0.17, B * 0.1, 0.02), SCREEN, rot=(math.radians(-30), 0, 0), bevel=0.0))
    p.append(box((0, B * 0.18, B * 0.12), (B * 0.32, B * 0.06, B * 0.3), DARK, bevel=0.03))
    p.append(box((0, B * 0.36, B * 0.26), (B * 0.32, B * 0.36, B * 0.06), DARK, rot=(math.radians(10), 0, 0), bevel=0.03))
    for sx in (-1, 1):
        p.append(box((sx * B * 0.36, B * 0.2, -B * 0.1), (0.05, B * 0.12, B * 0.36), DARK, bevel=0.01))
        for i in range(4):
            p.append(box((sx * B * 0.34, B * 0.24, -B * 0.22 + i * B * 0.08), (0.02, 0.05, 0.05), [GLOW, LAMP][i % 2], bevel=0.0))
    obj = join("cockpit", p)
    # The dome's lower half sits inside the base; nothing else to trim.
    return obj


def thruster(name, nozzle_mat, throat, mouth):
    """A housing plate with vents, a collar and a bell nozzle pointing down."""
    p = [box((0, B * 0.25, 0), (B * 0.8, B * 0.4, B * 0.8), HULL, bevel=0.06)]
    for i in range(4):
        p.append(box((0, B * 0.18 + i * 0.12, B * 0.405), (B * 0.5, 0.05, 0.03), DARK, bevel=0.0))
    p.append(cyl((0, B * 0.05, 0), (0, -B * 0.02, 0), B * throat * 1.25, DARK, 24))
    p.append(lathe([(B * throat, 0.0), (B * (throat + mouth) / 2, -B * 0.25), (B * mouth, -B * 0.5),
                    (B * mouth * 0.92, -B * 0.5), (B * throat * 0.8, 0.0)], nozzle_mat, steps=32))
    p.append(cyl((0, -B * 0.44, 0), (0, -B * 0.5, 0), B * mouth + 0.03, TRIM, 32))
    return join(name, p)


def frame(size, thick, mat):
    """The twelve edges of a cube, as beams."""
    h = size / 2
    p = []
    for a in (-1, 1):
        for b in (-1, 1):
            p += [box((0, a * h, b * h), (size, thick, thick), mat, bevel=0.02),
                  box((a * h, 0, b * h), (thick, size, thick), mat, bevel=0.02),
                  box((a * h, b * h, 0), (thick, thick, size), mat, bevel=0.02)]
    return p


def gyro(name="gyro", ring_mat=TRIM):
    """Three gimbal rings round a ball, inside an open frame."""
    p = frame(B * 0.92, 0.18, DARK)
    for axis in range(3):
        bpy.ops.mesh.primitive_torus_add(major_radius=B * 0.4, minor_radius=0.05, major_segments=40, minor_segments=6)
        ring = bpy.context.active_object
        ring.rotation_euler = [(0, 0, 0), (math.pi / 2, 0, 0), (0, math.pi / 2, 0)][axis]
        p.append(finish(ring, ring_mat, smooth=True))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=B * 0.3)
    p.append(finish(bpy.context.active_object, HULL, smooth=True))
    join(name, p)


def battery(name="battery", strip_mat=GLOW):
    p = [box((0, 0, 0), (B * 0.95, B * 0.95, B * 0.95), DARK, bevel=0.08)]
    for i in range(3):
        y = -B * 0.25 + i * B * 0.25
        for s in (-1, 1):
            p.append(box((0, y, s * B * 0.48), (B * 0.7, 0.1, 0.04), strip_mat, bevel=0.0))
            p.append(box((s * B * 0.48, y, 0), (0.04, 0.1, B * 0.7), strip_mat, bevel=0.0))
    for x in (-1, 1):
        p.append(cyl((x * B * 0.25, H - 0.02, 0), (x * B * 0.25, H + 0.12, 0), 0.12, TRIM, 12))
    join(name, p)


def reactor(name="reactor", core_mat=GLOW):
    p = [box((0, 0, 0), (B * 0.95, B * 0.95, B * 0.95), HULL, bevel=0.08)]
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * B * 0.42, 0, z * B * 0.42), (0.22, B * 0.97, 0.22), DARK, bevel=0.02))
    p.append(cyl((0, -B * 0.5, 0), (0, B * 0.5, 0), B * 0.3, core_mat, 24))
    for y in (-0.3, 0.0, 0.3):
        p.append(cyl((0, y * B - 0.05, 0), (0, y * B + 0.05, 0), B * 0.32, DARK, 24))
    join(name, p)


def cargo(name="cargo", body_mat=CARGO, frame_mat=DARK):
    p = [box((0, 0, 0), (B * 0.97, B * 0.97, B * 0.97), body_mat, bevel=0.06)]
    # Corrugated sides and a dark frame along every edge.
    for axis in (0, 2):
        for s in (-1, 1):
            for i in range(5):
                c = [0.0, 0.0, 0.0]
                c[axis] = s * (H + 0.01)
                c[2 - axis] = -B * 0.32 + i * B * 0.16
                size = [0.06, B * 0.8, 0.06]
                p.append(box(tuple(c), tuple(size), body_mat, bevel=0.01))
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * H * 0.97, 0, z * H * 0.97), (0.14, B * 0.99, 0.14), frame_mat, bevel=0.02))
        for y in (-1, 1):
            p.append(box((x * H * 0.97, y * H * 0.97, 0), (0.14, 0.14, B * 0.99), frame_mat, bevel=0.02))
            p.append(box((0, y * H * 0.97, x * H * 0.97), (B * 0.99, 0.14, 0.14), frame_mat, bevel=0.02))
    join(name, p)


def hydrogen_tank():
    p = [lathe([(0.0, -B * 0.48), (B * 0.3, -B * 0.45), (B * 0.44, -B * 0.3), (B * 0.45, 0.0), (B * 0.44, B * 0.3),
                (B * 0.3, B * 0.45), (0.0, B * 0.48)], HULL)]
    for y in (-0.15, 0.15):
        p.append(cyl((0, y * B - 0.04, 0), (0, y * B + 0.04, 0), B * 0.46, TRIM, 32))
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * B * 0.4, 0, z * B * 0.4), (0.12, B * 0.95, 0.12), DARK, bevel=0.02))
    join("hydrogen_tank", p)


def wheel():
    p = [box((0, B * 0.15, 0), (B * 0.5, B * 0.3, B * 0.5), DARK, bevel=0.04),
         cyl((0, B * 0.05, 0), (0, -B * 0.2, 0), 0.08, HULL, 10)]
    tyre = lathe([(B * 0.3, -B * 0.17), (B * 0.4, -B * 0.17), (B * 0.43, -B * 0.1), (B * 0.43, B * 0.1), (B * 0.4, B * 0.17),
                  (B * 0.3, B * 0.17)], TYRE, steps=32)
    hub = cyl((0, -B * 0.185, 0), (0, B * 0.185, 0), B * 0.3, HULL, 16)
    cap = cyl((0, -B * 0.19, 0), (0, B * 0.19, 0), B * 0.12, TRIM, 12)
    spun = join("wheel_spun", [tyre, hub, cap])
    # The wheel turns about x, below the mount.
    spun.rotation_euler = (0, math.pi / 2, 0)
    spun.location = g(0, -B * 0.25, 0)
    bpy.context.view_layer.objects.active = spun
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    p.append(spun)
    join("wheel", p)


def connector():
    p = [box((0, 0, 0), (B * 0.9, B * 0.9, B * 0.9), DARK, bevel=0.08)]
    rings = []
    for axis in range(3):
        for s in (-1, 1):
            bpy.ops.mesh.primitive_torus_add(major_radius=B * 0.34, minor_radius=0.06, major_segments=32, minor_segments=6)
            ring = bpy.context.active_object
            loc = [0.0, 0.0, 0.0]
            loc[axis] = s * B * 0.46
            ring.location = loc
            ring.rotation_euler = [(0, math.pi / 2, 0), (math.pi / 2, 0, 0), (0, 0, 0)][axis]
            rings.append(finish(ring, TRIM, smooth=True))
    # v12: the rings are their own mesh so the game turns them while the connector reaches for a partner.
    join("connector_rings", rings)
    p.append(box((0, B * 0.46, 0), (0.2, 0.06, 0.2), LAMP, bevel=0.01))
    join("connector", p)


def landing_gear():
    p = [box((0, B * 0.35, 0), (B * 0.9, B * 0.2, B * 0.9), DARK, bevel=0.04)]
    # v12: the legs are their own mesh, which the game folds up into the plate in flight; the plate keeps a
    # hazard lamp on each side.
    for sx in (-1, 1):
        p.append(box((sx * B * 0.46, B * 0.35, 0), (0.04, 0.1, 0.3), LAMP, bevel=0.0))
    plate = join("landing_gear", p)
    p = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            top = (sx * B * 0.3, B * 0.3, sz * B * 0.3)
            knee = (sx * B * 0.4, 0.0, sz * B * 0.4)
            foot = (sx * B * 0.38, -B * 0.42, sz * B * 0.38)
            p.append(cyl(top, knee, 0.09, HULL, 10))
            p.append(cyl(knee, foot, 0.07, DARK, 10))
            p.append(cyl((foot[0], foot[1] - 0.04, foot[2]), (foot[0], foot[1] - 0.12, foot[2]), 0.28, TRIM, 16))
            p.append(cyl((sx * B * 0.15, B * 0.28, sz * B * 0.15), knee, 0.04, DARK, 8))
    join("landing_gear_legs", p)
    return plate


def heavy_armor(name="heavy_armor", body_mat=DARK, plate_mat=HULL):
    """Armour twice as thick: a darker block with raised plates on every face and bolts at their corners."""
    p = [box((0, 0, 0), (B * 0.98, B * 0.98, B * 0.98), body_mat, bevel=0.1)]
    for axis in range(3):
        for s in (-1, 1):
            c = [0.0, 0.0, 0.0]
            c[axis] = s * (H + 0.02)
            size = [B * 0.8, B * 0.8, B * 0.8]
            size[axis] = 0.08
            p.append(box(tuple(c), tuple(size), plate_mat, bevel=0.03))
            for u in (-1, 1):
                for v in (-1, 1):
                    q = [0.0, 0.0, 0.0]
                    q[axis] = s * (H + 0.07)
                    q[(axis + 1) % 3] = u * B * 0.32
                    q[(axis + 2) % 3] = v * B * 0.32
                    bsize = [0.12, 0.12, 0.12]
                    bsize[axis] = 0.04
                    p.append(box(tuple(q), tuple(bsize), body_mat, bevel=0.01))
    join(name, p)


def armor_slope():
    """A wedge: full at the top (+y) and back, sloping down to a thin edge at the front, so the slope faces
    down (-y) and forward; the game turns it to face the block's direction."""
    import bmesh
    bm = bmesh.new()
    pts = [(-H, H, -H), (H, H, -H), (-H, H, H), (H, H, H), (-H, -H, -H), (H, -H, -H)]
    v = [bm.verts.new(g(*q)) for q in pts]
    for f in [(0, 1, 3, 2), (0, 4, 5, 1), (2, 3, 5, 4), (0, 2, 4), (1, 5, 3)]:
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("armor_slope")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("armor_slope", mesh))
    o = finish(o, HULL, bevel=0.06)
    o.name = o.data.name = "armor_slope"


def window():
    """A framed pane: dark edges round a big glass panel on each side face, hull caps top and bottom."""
    p = frame(B * 0.96, 0.2, DARK)
    p += [box((0, 0, 0), (B * 0.86, B * 0.86, B * 0.86), GLASS, bevel=0.02)]
    p += [box((0, s * (H - 0.08), 0), (B * 0.9, 0.16, B * 0.9), HULL, bevel=0.03) for s in (-1, 1)]
    join("window", p)


def light():
    """A small lamp block: a hull base with a glowing dome lens on top."""
    p = [box((0, -B * 0.3, 0), (B * 0.9, B * 0.35, B * 0.9), HULL, bevel=0.06)]
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=B * 0.25, location=g(0, -B * 0.12, 0))
    dome = bpy.context.active_object
    dome.scale = (1.0, 1.0, 0.6)
    p.append(finish(dome, GLOW, smooth=True))
    p.append(cyl((0, -B * 0.14, 0), (0, -B * 0.1, 0), B * 0.28, TRIM, 24))
    join("light", p)


def ship_solar():
    """A flat tray of dark blue cells in a hull frame on top of a thin block."""
    p = [box((0, -B * 0.35, 0), (B * 0.96, B * 0.25, B * 0.96), HULL, bevel=0.05)]
    for i in range(3):
        for j in range(3):
            p.append(box(((i - 1) * B * 0.3, -B * 0.2, (j - 1) * B * 0.3), (B * 0.28, 0.04, B * 0.28), ION, bevel=0.0))
    join("ship_solar", p)


def antenna():
    """A mast with a dish and a blinking tip on a squat base."""
    p = [box((0, -B * 0.35, 0), (B * 0.7, B * 0.3, B * 0.7), HULL, bevel=0.05),
         cyl((0, -B * 0.2, 0), (0, B * 0.48, 0), 0.06, DARK, 10),
         cyl((0, B * 0.48, 0), (0, B * 0.52, 0), 0.1, GLOW, 10)]
    p.append(lathe([(0.0, B * 0.05), (B * 0.32, B * 0.18), (B * 0.3, B * 0.2), (0.0, B * 0.08)], HULL, steps=24))
    p.append(cyl((0, B * 0.12, 0), (0, B * 0.3, 0), 0.03, DARK, 8))
    join("antenna", p)


def medical_bay():
    """A hull block with a glass-fronted pod bed lit green inside and a red cross panel on top."""
    p = [box((0, 0, 0), (B * 0.97, B * 0.97, B * 0.97), HULL, bevel=0.08),
         box((0, -B * 0.05, H - 0.02), (B * 0.7, B * 0.5, 0.06), GLASS, bevel=0.02),
         box((0, -B * 0.2, H - 0.15), (B * 0.6, 0.1, 0.2), GLOW, bevel=0.0)]
    p += [box((0, H + 0.01, 0), (B * 0.5, 0.03, B * 0.14), TRIM, bevel=0.0), box((0, H + 0.01, 0), (B * 0.14, 0.03, B * 0.5), TRIM, bevel=0.0)]
    join("medical_bay", p)


def ship_drill():
    """A hull housing with a motor collar; the bit is its own mesh so the game can spin it."""
    p = [box((0, B * 0.25, 0), (B * 0.85, B * 0.5, B * 0.85), HULL, bevel=0.06),
         cyl((0, B * 0.02, 0), (0, -B * 0.06, 0), B * 0.36, DARK, 24),
         cyl((0, -B * 0.06, 0), (0, -B * 0.1, 0), B * 0.3, TRIM, 24)]
    for s in (-1, 1):
        p.append(box((s * B * 0.43, B * 0.25, 0), (0.05, B * 0.3, B * 0.5), DARK, bevel=0.0))
    join("ship_drill", p)
    # The bit: a fluted cone pointing down -y, spun about y.
    bit = [lathe([(B * 0.26, -B * 0.1), (B * 0.18, -B * 0.3), (B * 0.08, -B * 0.5), (0.02, -B * 0.62), (0.0, -B * 0.62)], DARK, steps=24)]
    # Two helical flutes winding down to the point.
    for start in (0.0, math.pi):
        for i in range(14):
            t = i / 14
            a = start + t * 2.4 * math.pi
            r = B * (0.25 - t * 0.19)
            bit.append(box((math.cos(a) * r, -B * (0.12 + t * 0.44), math.sin(a) * r), (0.09, 0.07, 0.3 - t * 0.15), TRIM, rot=(0.35, -a, 0), bevel=0.0))
    join("ship_drill_bit", bit)


def ship_refinery():
    """A furnace block: glowing ore slot, a hopper on top, a short stack and dark ribs."""
    p = [box((0, 0, 0), (B * 0.95, B * 0.95, B * 0.95), DARK, bevel=0.08),
         box((0, -B * 0.15, H - 0.02), (B * 0.5, B * 0.16, 0.06), FURNACE, bevel=0.0),
         lathe([(B * 0.36, H + 0.4), (B * 0.12, H), (B * 0.11, H), (B * 0.34, H + 0.4)], HULL, steps=4),
         cyl((B * 0.3, H, -B * 0.3), (B * 0.3, H + 0.7, -B * 0.3), 0.16, HULL, 16),
         cyl((B * 0.3, H + 0.6, -B * 0.3), (B * 0.3, H + 0.72, -B * 0.3), 0.19, TRIM, 16)]
    for y in (-0.25, 0.0, 0.25):
        for s in (-1, 1):
            p.append(box((s * B * 0.48, y * B, 0), (0.06, 0.12, B * 0.8), HULL, bevel=0.0))
    join("ship_refinery", p)


def oxygen_tank():
    """Two upright white bottles with blue bands in a frame, a gauge on the front."""
    p = frame(B * 0.92, 0.14, DARK)
    for x in (-1, 1):
        p.append(cyl((x * B * 0.2, -B * 0.36, 0), (x * B * 0.2, B * 0.36, 0), B * 0.2, HULL, 24))
        for y in (-0.38, 0.38):
            p.append(lathe([(B * 0.2, y * B * 0.95), (B * 0.12, y * B * 1.08), (0.0, y * B * 1.1)], HULL, steps=24))
        for y in (-0.2, 0.2):
            p.append(cyl((x * B * 0.2, y * B - 0.05, 0), (x * B * 0.2, y * B + 0.05, 0), B * 0.205, ION, 24))
    p.append(cyl((0, B * 0.1, H - 0.1), (0, B * 0.1, H + 0.02), 0.14, GLOW, 16, ))
    join("oxygen_tank", p)


def turret():
    """A low armoured ring base; the head is its own mesh so the game can aim it."""
    p = [box((0, -B * 0.3, 0), (B * 0.95, B * 0.38, B * 0.95), HULL, bevel=0.06),
         cyl((0, -B * 0.11, 0), (0, B * 0.0, 0), B * 0.38, DARK, 28),
         cyl((0, B * 0.0, 0), (0, B * 0.04, 0), B * 0.33, TRIM, 28)]
    join("turret", p)
    # The head: a dome with twin barrels pointing -z (the way Godot's look_at faces).
    head = [lathe([(B * 0.3, 0.0), (B * 0.3, B * 0.12), (B * 0.22, B * 0.26), (0.0, B * 0.3)], HULL, steps=28)]
    for x in (-1, 1):
        head.append(cyl((x * 0.18, B * 0.13, -B * 0.1), (x * 0.18, B * 0.13, -B * 0.62), 0.07, DARK, 12))
        head.append(cyl((x * 0.18, B * 0.13, -B * 0.55), (x * 0.18, B * 0.13, -B * 0.64), 0.09, TRIM, 12))
    head.append(box((0, B * 0.2, B * 0.18), (0.4, 0.2, 0.3), DARK, bevel=0.03))
    head.append(box((0, B * 0.26, -B * 0.15), (0.2, 0.08, 0.12), GLOW, bevel=0.0))
    join("turret_head", head)


def docking_port():
    """Large-grid only (shown at twice this size): a hull block with a round docking collar on each face,
    a dark recess inside each collar and green guide lamps round the side ones."""
    p = [box((0, 0, 0), (B * 0.96, B * 0.96, B * 0.96), HULL, bevel=0.08)]
    for axis in range(3):
        for s in (-1, 1):
            c = [0.0, 0.0, 0.0]
            c[axis] = s * (H - 0.03)
            a, b = list(c), list(c)
            a[axis], b[axis] = s * (H - 0.08), s * (H + 0.02)
            p.append(cyl(tuple(a), tuple(b), B * 0.36, DARK, 32))
            bpy.ops.mesh.primitive_torus_add(major_radius=B * 0.38, minor_radius=0.09, major_segments=40, minor_segments=8)
            ring = bpy.context.active_object
            ring.location = g(*c)
            ring.rotation_euler = [(0, math.pi / 2, 0), (0, 0, 0), (math.pi / 2, 0, 0)][axis]
            p.append(finish(ring, TRIM, smooth=True))
            # A hatch across the recess: two dark bars in hull.
            for bar in range(2):
                size = [B * 0.6, B * 0.6, B * 0.6]
                size[axis] = 0.04
                size[[1, 2, 1][axis] if bar == 0 else [2, 0, 0][axis]] = 0.08
                q = list(c)
                q[axis] = s * (H + 0.01)
                p.append(box(tuple(q), tuple(size), HULL, bevel=0.0))
            if axis != 1:
                for u in (-1, 1):
                    for v in (-1, 1):
                        q = [0.0, 0.0, 0.0]
                        q[axis] = s * (H + 0.01)
                        q[2 - axis if axis != 1 else 0] = u * B * 0.4
                        q[1] = v * B * 0.4
                        size = [0.1, 0.1, 0.1]
                        size[axis] = 0.04
                        p.append(box(tuple(q), tuple(size), GLOW, bevel=0.0))
    join("docking_port", p)


def large_refinery():
    """Large-grid only: a wide furnace block with two glowing ore slots, twin stacks and a hopper, ribbed."""
    p = [box((0, 0, 0), (B * 0.96, B * 0.96, B * 0.96), DARK, bevel=0.08)]
    for x in (-0.22, 0.22):
        p.append(box((x * B, -B * 0.2, H - 0.02), (B * 0.32, B * 0.14, 0.06), FURNACE, bevel=0.0))
        p.append(box((x * B, -B * 0.2, H + 0.02), (B * 0.36, 0.05, 0.06), HULL, bevel=0.0))
    p.append(lathe([(B * 0.3, H + 0.35), (B * 0.1, H), (B * 0.09, H), (B * 0.28, H + 0.35)], HULL, steps=4))
    for x in (-0.3, 0.3):
        p.append(cyl((x * B, H, -B * 0.32), (x * B, H + 0.9, -B * 0.32), 0.14, HULL, 16))
        p.append(cyl((x * B, H + 0.8, -B * 0.32), (x * B, H + 0.92, -B * 0.32), 0.17, TRIM, 16))
    for y in (-0.3, -0.1, 0.1, 0.3):
        for s in (-1, 1):
            p.append(box((s * B * 0.485, y * B, 0), (0.05, 0.08, B * 0.85), HULL, bevel=0.0))
    p.append(cyl((-B * 0.49, B * 0.2, -B * 0.3), (-B * 0.49, B * 0.2, B * 0.3), 0.08, TRIM, 10))
    join("large_refinery", p)


def large_cargo():
    """Large-grid only: a bulk hold, hull-framed with a heavy door on each side and orange load stripes."""
    p = [box((0, 0, 0), (B * 0.97, B * 0.97, B * 0.97), CARGO, bevel=0.06)]
    for axis in (0, 2):
        for s in (-1, 1):
            c = [0.0, 0.0, 0.0]
            c[axis] = s * (H + 0.01)
            size = [B * 0.66, B * 0.74, B * 0.66]
            size[axis] = 0.05
            p.append(box(tuple(c), tuple(size), HULL, bevel=0.01))
            c[axis] = s * (H + 0.04)
            size = [0.04, B * 0.72, 0.04]
            p.append(box(tuple(c), tuple(size), DARK, bevel=0.0))
            for y in (-0.42, 0.42):
                c[1] = y * B
                size = [B * 0.9, 0.08, B * 0.9]
                size[axis] = 0.04
                p.append(box(tuple(c), tuple(size), TRIM, bevel=0.0))
            c[1] = 0.0
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * H * 0.95, 0, z * H * 0.95), (0.22, B * 0.99, 0.22), HULL, bevel=0.03))
        for y in (-1, 1):
            p.append(box((x * H * 0.95, y * H * 0.95, 0), (0.22, 0.22, B * 0.99), HULL, bevel=0.03))
            p.append(box((0, y * H * 0.95, x * H * 0.95), (B * 0.99, 0.22, 0.22), HULL, bevel=0.03))
    join("large_cargo", p)


def station_assembler():
    """Large-grid only: an open hull-framed bay with a glowing work bed, an orange two-jointed arm over it,
    a parts hopper on top and a dark control panel with lit keys on the front."""
    p = frame(B * 0.96, 0.2, HULL)
    p.append(box((0, -B * 0.42, 0), (B * 0.94, B * 0.14, B * 0.94), DARK, bevel=0.04))
    p.append(box((0, -B * 0.34, 0), (B * 0.6, 0.04, B * 0.6), GLOW, bevel=0.0))
    p.append(box((0, B * 0.44, 0), (B * 0.94, B * 0.1, B * 0.94), DARK, bevel=0.03))
    p.append(lathe([(B * 0.28, H + 0.45), (B * 0.12, H), (B * 0.11, H), (B * 0.26, H + 0.45)], CARGO, steps=4))
    # The arm hangs from the roof: a shoulder, an upper arm, an elbow, a forearm and a glowing tool tip.
    p.append(cyl((B * 0.25, B * 0.39, B * 0.2), (B * 0.25, B * 0.3, B * 0.2), 0.22, DARK, 16))
    p.append(cyl((B * 0.25, B * 0.3, B * 0.2), (B * 0.05, B * 0.05, B * 0.05), 0.11, TRIM, 12))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.17, location=g(B * 0.05, B * 0.05, B * 0.05))
    p.append(finish(bpy.context.active_object, DARK, smooth=True))
    p.append(cyl((B * 0.05, B * 0.05, B * 0.05), (-B * 0.08, -B * 0.22, -B * 0.05), 0.09, TRIM, 12))
    p.append(cyl((-B * 0.08, -B * 0.22, -B * 0.05), (-B * 0.1, -B * 0.28, -B * 0.06), 0.05, GLOW, 10))
    # The control panel on the front (+z), with three rows of lit keys.
    p.append(box((-B * 0.3, -B * 0.18, B * 0.47), (B * 0.3, B * 0.36, 0.08), DARK, bevel=0.02))
    for row in range(3):
        for col in range(3):
            p.append(box((-B * 0.38 + col * B * 0.08, -B * 0.08 - row * B * 0.08, B * 0.515), (B * 0.05, B * 0.04, 0.02), GLOW if (row + col) % 2 else TRIM, bevel=0.0))
    join("station_assembler", p)


armor()
cockpit()
thruster("thruster_ion", ION, 0.2, 0.36)
thruster("thruster", DARK, 0.26, 0.42)
gyro()
battery()
reactor()
cargo()
hydrogen_tank()
wheel()
connector()
landing_gear()
heavy_armor()
armor_slope()
window()
light()
ship_solar()
antenna()
medical_bay()
ship_drill()
ship_refinery()
oxygen_tank()
turret()
docking_port()
large_refinery()
large_cargo()
station_assembler()
# The late blocks (v11 J10): the early blocks' shapes in the late chain's colours: composite armour dark
# with trim-orange plates, the plasma thruster a glowing bell, the servo gyro ion-blue rings, the
# supercapacitor ion-blue strips, the fusion reactor a furnace core, reinforced cargo in hull plating.
heavy_armor("composite_armor", DARK, TRIM)
thruster("thruster_plasma", GLOW, 0.28, 0.46)
gyro("servo_gyro", ION)
battery("supercapacitor", ION)
reactor("fusion_reactor", FURNACE)
cargo("reinforced_cargo", HULL, TRIM)

if PREVIEW and "--large" in args:
    names = ["docking_port", "large_refinery", "large_cargo", "station_assembler"]
    for o in bpy.data.objects:
        o.hide_render = o.name not in names
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 3.5, camera=(4.0, -12.0, 3.5), target=(0, 0, 0), lens=35)
elif PREVIEW and "--late" in args:
    names = ["composite_armor", "thruster_plasma", "servo_gyro", "supercapacitor", "fusion_reactor", "reinforced_cargo"]
    for o in bpy.data.objects:
        o.hide_render = o.name not in names
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 3.5, camera=(4.0, -16.0, 4.0), target=(0, 0, 0), lens=35)
elif PREVIEW and "--new" in args:
    names = ["ship_drill", "ship_refinery", "oxygen_tank", "turret"]
    # Shown as fitted: the bit and the turret head ride on their bases, everything else is hidden.
    rides = {"ship_drill_bit": "ship_drill", "turret_head": "turret"}
    for child, base in rides.items():
        bpy.data.objects[child].parent = bpy.data.objects[base]
    for o in bpy.data.objects:
        o.hide_render = o.name not in names + list(rides)
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 3.5, camera=(4.0, -14.0, 3.0), target=(0, 0, 0), lens=35)
    for child in rides:
        bpy.data.objects[child].parent = None
elif PREVIEW:
    names = ["armor", "cockpit", "thruster", "thruster_ion", "gyro", "battery", "reactor", "cargo", "hydrogen_tank", "wheel",
             "connector", "landing_gear"]
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 3.0, camera=(3.0, -24.0, 9.0), target=(0, 0, 0), lens=35)
export(OUT)
