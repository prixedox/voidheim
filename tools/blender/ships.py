# Builds the ship blocks — armour, cockpit, thruster housings (ion and chemical nozzles), gyro, battery,
# reactor, cargo, hydrogen tank, wheel, connector and landing gear — into godot/art/ships.glb. Each is
# one 2.5 m block about its own centre; thrusters' nozzles point down -y (the game turns them).
# Painted in game by slot: "Hull", "Dark", "Trim", "Glass", "Glow", "Ion", "Cargo", "Tyre".
# Run: blender -b -P tools/blender/ships.py -- [--preview out.png]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, finish, g, join, lathe, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/ships.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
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
    panel_cube("armor", HULL)


def cockpit():
    """A hull base with a sloped, framed canopy rising to the front (-z) and an orange trim line."""
    p = [box((0, -B * 0.19, 0), (B * 0.98, B * 0.6, B * 0.98), HULL, bevel=0.06),
         box((0, B * 0.11, 0), (B * 0.99, 0.12, B * 0.99), TRIM, bevel=0.01)]
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=g(0, B * 0.12, -B * 0.05))
    dome = bpy.context.active_object
    dome.scale = (B * 0.44, B * 0.46, B * 0.36)
    p.append(finish(dome, GLASS, smooth=True))
    for x in (-0.35, 0.35):
        p.append(cyl((x * B, B * 0.14, -B * 0.42), (x * B * 0.5, B * 0.45, B * 0.1), 0.05, DARK, 8))
    p.append(cyl((0, B * 0.14, -B * 0.48), (0, B * 0.47, 0.0), 0.05, DARK, 8))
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


def gyro():
    """Three gimbal rings round a ball, inside an open frame."""
    p = frame(B * 0.92, 0.18, DARK)
    for axis in range(3):
        bpy.ops.mesh.primitive_torus_add(major_radius=B * 0.4, minor_radius=0.05, major_segments=40, minor_segments=6)
        ring = bpy.context.active_object
        ring.rotation_euler = [(0, 0, 0), (math.pi / 2, 0, 0), (0, math.pi / 2, 0)][axis]
        p.append(finish(ring, TRIM, smooth=True))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=B * 0.3)
    p.append(finish(bpy.context.active_object, HULL, smooth=True))
    join("gyro", p)


def battery():
    p = [box((0, 0, 0), (B * 0.95, B * 0.95, B * 0.95), DARK, bevel=0.08)]
    for i in range(3):
        y = -B * 0.25 + i * B * 0.25
        for s in (-1, 1):
            p.append(box((0, y, s * B * 0.48), (B * 0.7, 0.1, 0.04), GLOW, bevel=0.0))
            p.append(box((s * B * 0.48, y, 0), (0.04, 0.1, B * 0.7), GLOW, bevel=0.0))
    for x in (-1, 1):
        p.append(cyl((x * B * 0.25, H - 0.02, 0), (x * B * 0.25, H + 0.12, 0), 0.12, TRIM, 12))
    join("battery", p)


def reactor():
    p = [box((0, 0, 0), (B * 0.95, B * 0.95, B * 0.95), HULL, bevel=0.08)]
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * B * 0.42, 0, z * B * 0.42), (0.22, B * 0.97, 0.22), DARK, bevel=0.02))
    p.append(cyl((0, -B * 0.5, 0), (0, B * 0.5, 0), B * 0.3, GLOW, 24))
    for y in (-0.3, 0.0, 0.3):
        p.append(cyl((0, y * B - 0.05, 0), (0, y * B + 0.05, 0), B * 0.32, DARK, 24))
    join("reactor", p)


def cargo():
    p = [box((0, 0, 0), (B * 0.97, B * 0.97, B * 0.97), CARGO, bevel=0.06)]
    # Corrugated sides and a dark frame along every edge.
    for axis in (0, 2):
        for s in (-1, 1):
            for i in range(5):
                c = [0.0, 0.0, 0.0]
                c[axis] = s * (H + 0.01)
                c[2 - axis] = -B * 0.32 + i * B * 0.16
                size = [0.06, B * 0.8, 0.06]
                p.append(box(tuple(c), tuple(size), CARGO, bevel=0.01))
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * H * 0.97, 0, z * H * 0.97), (0.14, B * 0.99, 0.14), DARK, bevel=0.02))
        for y in (-1, 1):
            p.append(box((x * H * 0.97, y * H * 0.97, 0), (0.14, 0.14, B * 0.99), DARK, bevel=0.02))
            p.append(box((0, y * H * 0.97, x * H * 0.97), (B * 0.99, 0.14, 0.14), DARK, bevel=0.02))
    join("cargo", p)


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
    for axis in range(3):
        for s in (-1, 1):
            bpy.ops.mesh.primitive_torus_add(major_radius=B * 0.34, minor_radius=0.06, major_segments=32, minor_segments=6)
            ring = bpy.context.active_object
            loc = [0.0, 0.0, 0.0]
            loc[axis] = s * B * 0.46
            ring.location = loc
            ring.rotation_euler = [(0, math.pi / 2, 0), (math.pi / 2, 0, 0), (0, 0, 0)][axis]
            p.append(finish(ring, TRIM, smooth=True))
    join("connector", p)


def landing_gear():
    p = [box((0, B * 0.35, 0), (B * 0.9, B * 0.2, B * 0.9), DARK, bevel=0.04)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            top = (sx * B * 0.3, B * 0.3, sz * B * 0.3)
            knee = (sx * B * 0.4, 0.0, sz * B * 0.4)
            foot = (sx * B * 0.38, -B * 0.42, sz * B * 0.38)
            p.append(cyl(top, knee, 0.09, HULL, 10))
            p.append(cyl(knee, foot, 0.07, DARK, 10))
            p.append(cyl((foot[0], foot[1] - 0.04, foot[2]), (foot[0], foot[1] - 0.12, foot[2]), 0.28, TRIM, 16))
            p.append(cyl((sx * B * 0.15, B * 0.28, sz * B * 0.15), knee, 0.04, DARK, 8))
    join("landing_gear", p)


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

if PREVIEW:
    names = ["armor", "cockpit", "thruster", "thruster_ion", "gyro", "battery", "reactor", "cargo", "hydrogen_tank", "wheel",
             "connector", "landing_gear"]
    preview(PREVIEW, [bpy.data.objects[n] for n in names], 3.0, camera=(3.0, -24.0, 9.0), target=(0, 0, 0), lens=35)
export(OUT)
