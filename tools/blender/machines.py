# Builds the factory machines' housings — miner, smelter, constructor, assembler and storage chest — and
# their moving parts (the miner's auger, the constructor's press head, the assembler's arms), and the
# power pieces (battery bank, solar panel, wind turbine tower and its rotor), the landing pad and the
# cargo rocket that stands on it, into
# godot/art/machines.glb. Each sits on one 2 m build cell in its own frame (y up, z out of its front);
# the game moves the moving parts and paints everything by material slot: "Panel", "Dark", "Trim" and
# "Band" (the colour that tells the machines apart), "Glow" (charge lights) and "Cell" (solar cells).
# Run: blender -b -P tools/blender/machines.py -- [--preview out.png]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, lathe, material, preview  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/machines.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

PANEL = material("Panel", (0.78, 0.79, 0.8), 0.55, 0.15)
DARK = material("Dark", (0.22, 0.23, 0.26), 0.5, 0.5)
TRIM = material("Trim", (0.95, 0.55, 0.15), 0.5)
BAND = material("Band", (0.85, 0.65, 0.2), 0.5)
GLOW = material("Glow", (0.3, 1.0, 0.8), 0.3, emit=(0.3, 1.0, 0.8))
CELL = material("Cell", (0.1, 0.14, 0.3), 0.15, 0.6)

W = 1.7  # the housing's width on a 2 m cell


def housing(h, band_at):
    """The shared body: a dark plinth, a beveled shell with corner posts, a coloured band, a front
    hatch with vents, side vents and a pipe run up one corner."""
    p = [box((0, 0.08, 0), (W + 0.06, 0.16, W + 0.06), DARK, bevel=0.03),
         box((0, 0.16 + (h - 0.16) / 2, 0), (W - 0.08, h - 0.16, W - 0.08), PANEL, bevel=0.06),
         box((0, band_at, 0), (W - 0.02, 0.16, W - 0.02), BAND, bevel=0.02),
         box((0, h + 0.02, 0), (W - 0.2, 0.06, W - 0.2), DARK, bevel=0.02)]
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(box((x * (W / 2 - 0.05), h / 2 + 0.08, z * (W / 2 - 0.05)), (0.14, h - 0.1, 0.14), DARK, bevel=0.02))
    # The front hatch, framed, with its vents and a grab handle.
    p.append(box((0, 0.5, W / 2 - 0.02), (0.78, 0.6, 0.06), DARK, bevel=0.015))
    p.append(box((0, 0.5, W / 2 + 0.01), (0.68, 0.5, 0.02), TRIM, bevel=0.008))
    for i in range(4):
        p.append(box((0, 0.36 + i * 0.09, W / 2 + 0.025), (0.5, 0.035, 0.02), DARK, bevel=0.0))
    # Vents down each side, and a pipe run up the back corner.
    for x in (-1, 1):
        for i in range(3):
            p.append(box((x * (W / 2 - 0.03), 0.45 + i * 0.12, 0), (0.03, 0.05, 0.7), DARK, bevel=0.0))
    p.append(cyl((-W / 2 + 0.2, 0.16, -W / 2 - 0.02), (-W / 2 + 0.2, h - 0.1, -W / 2 - 0.02), 0.05, DARK, 12))
    for y in (0.4, h - 0.3):
        p.append(box((-W / 2 + 0.2, y, -W / 2 + 0.01), (0.14, 0.05, 0.08), PANEL, bevel=0.01))
    return p


def miner():
    h = 1.8
    p = housing(h, h * 0.7)
    # A derrick over the top: four struts leaning in to a bearing collar round the shaft.
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(cyl((x * 0.6, h + 0.05, z * 0.6), (x * 0.18, h + 0.75, z * 0.18), 0.04, DARK, 8))
    p.append(cyl((0, h + 0.75, 0), (0, h + 0.85, 0), 0.22, TRIM, 20, bevel=0.01))
    # An ore chute out of the side.
    p.append(box((W / 2 + 0.15, 1.0, 0.2), (0.35, 0.12, 0.45), DARK, rot=(0, -0.35, 0), bevel=0.02))
    join("miner", p)
    # The auger: a spiral flight round a tapering bit, turned and bobbed by the game.
    q = [cyl((0, 0.35, 0), (0, -0.45, 0), 0.08, DARK, 12, top=0.0)]
    for i in range(10):
        a = i * 0.9
        y = 0.3 - i * 0.07
        r = 0.3 - i * 0.022
        q.append(box((math.cos(a) * r * 0.55, y, math.sin(a) * r * 0.55), (r, 0.03, 0.09), TRIM, rot=(0.25, 0, -a), bevel=0.005))
    join("miner_drill", q)


def smelter():
    h = 1.8
    p = housing(h, h * 0.7)
    # A tapering stack with bands and a cap, and a heat-shield hood over the mouth.
    p.append(cyl((0.35, h, -0.35), (0.35, h + 1.3, -0.35), 0.28, DARK, 20, top=0.2))
    for y in (h + 0.4, h + 1.0):
        p.append(cyl((0.35, y, -0.35), (0.35, y + 0.06, -0.35), 0.26 - (y - h) * 0.06, PANEL, 20))
    p.append(cyl((0.35, h + 1.3, -0.35), (0.35, h + 1.4, -0.35), 0.24, DARK, 20, top=0.12))
    p.append(box((0, 1.28, W / 2 + 0.08), (0.8, 0.08, 0.22), DARK, rot=(-0.35, 0, 0), bevel=0.015))
    join("smelter_m", p)


def constructor():
    h = 1.8
    p = housing(h, h * 0.7)
    # A gantry over the top that the press head rides in.
    for x in (-1, 1):
        p.append(box((x * 0.55, h + 0.5, 0), (0.12, 1.0, 0.12), DARK, bevel=0.015))
    p.append(box((0, h + 1.02, 0), (1.25, 0.14, 0.18), DARK, bevel=0.02))
    p.append(box((0, h + 0.04, 0), (0.7, 0.06, 0.7), TRIM, bevel=0.01))
    join("constructor", p)
    # The press head: a block with a die below, hydraulic rod above.
    q = [box((0, 0, 0), (0.5, 0.4, 0.5), DARK, bevel=0.03), box((0, -0.24, 0), (0.42, 0.08, 0.42), PANEL, bevel=0.01),
         cyl((0, 0.2, 0), (0, 0.85, 0), 0.06, TRIM, 12)]
    join("constructor_press", q)


def assembler():
    h = 1.8
    p = housing(h, h * 0.7)
    p.append(cyl((0, h, 0), (0, h + 0.15, 0), 0.36, DARK, 24, bevel=0.015))
    join("assembler", p)
    # Two arms off a turning hub, each ending in a dropped gripper.
    q = [cyl((0, 0, 0), (0, 0.2, 0), 0.2, TRIM, 20, bevel=0.01)]
    for s in (-1, 1):
        q.append(box((s * 0.45, 0.12, 0), (0.8, 0.09, 0.12), DARK, bevel=0.02))
        q.append(cyl((s * 0.85, 0.12, 0), (s * 0.85, -0.18, 0), 0.04, PANEL, 10))
        for f in (-1, 1):
            q.append(box((s * 0.85 + f * 0.05, -0.24, 0), (0.025, 0.12, 0.07), TRIM, bevel=0.006))
    join("assembler_arms", q)


def chest():
    h = 1.0
    p = [box((0, 0.06, 0), (W, 0.12, W * 0.8), DARK, bevel=0.02),
         box((0, 0.48, 0), (W - 0.08, 0.72, W * 0.8 - 0.08), PANEL, bevel=0.04),
         box((0, 0.9, 0), (W, 0.16, W * 0.8), BAND, bevel=0.03)]
    # Ribs round the crate, latches and handles.
    for x in (-0.55, 0.0, 0.55):
        p.append(box((x, 0.5, 0), (0.08, 0.76, W * 0.8 + 0.01), DARK, bevel=0.01))
    for x in (-0.3, 0.3):
        p.append(box((x, 0.8, W * 0.4 + 0.02), (0.12, 0.14, 0.04), TRIM, bevel=0.01))
    for x in (-1, 1):
        p.append(box((x * (W / 2 + 0.01), 0.6, 0), (0.04, 0.06, 0.4), DARK, bevel=0.01))
    join("chest", p)


def battery():
    """A cabinet of four cells, each with its charge strip, cooling fins and cable conduits."""
    p = [box((0, 0.06, 0), (1.45, 0.12, 1.05), DARK, bevel=0.02),
         box((0, 0.74, 0), (1.36, 1.24, 0.96), PANEL, bevel=0.04),
         box((0, 1.39, 0), (1.42, 0.08, 1.02), DARK, bevel=0.02)]
    for i in range(4):
        y = 0.3 + i * 0.28
        p.append(box((0, y, 0.49), (1.1, 0.2, 0.03), DARK, bevel=0.01))
        p.append(box((-0.15, y, 0.51), (0.7, 0.07, 0.02), GLOW, bevel=0.0))
        p.append(box((0.42, y, 0.51), (0.12, 0.1, 0.02), TRIM, bevel=0.005))
    for x in (-1, 1):
        for i in range(6):
            p.append(box((x * 0.69, 0.3 + i * 0.17, 0), (0.04, 0.03, 0.8), DARK, bevel=0.0))
    for x in (-0.4, 0.4):
        p.append(cyl((x, 1.43, -0.2), (x, 1.6, -0.2), 0.05, DARK, 10))
        p.append(cyl((x, 1.6, -0.2), (x, 1.6, -0.55), 0.05, DARK, 10))
    join("battery", p)


def solar_panel():
    """A tilted array of cells in a frame on a post with a bracing strut and a junction box."""
    p = [box((0, 0.05, 0), (0.6, 0.1, 0.6), DARK, bevel=0.02), cyl((0, 0.1, 0), (0, 1.2, 0), 0.08, DARK, 12),
         cyl((0, 0.5, -0.25), (0, 1.1, -0.05), 0.03, DARK, 8), box((0, 0.7, 0.1), (0.2, 0.25, 0.12), PANEL, bevel=0.02)]
    tilt = (0.45, 0, 0)
    p.append(box((0, 1.25, 0), (1.9, 0.06, 1.9), PANEL, rot=tilt, bevel=0.02))
    for i in range(4):
        for j in range(4):
            x = -0.69 + i * 0.46
            d = -0.69 + j * 0.46
            p.append(box((x, 1.25 + 0.035 * math.cos(0.45) - d * math.sin(0.45), d * math.cos(0.45) + 0.035 * math.sin(0.45)),
                         (0.43, 0.01, 0.43), CELL, rot=tilt, bevel=0.0))
    join("solar_panel", p)


def wind_turbine():
    """A tapering tower with a service ring and a nacelle; the rotor is its own part, spun by the game."""
    p = [box((0, 0.1, 0), (1.1, 0.2, 1.1), DARK, bevel=0.03),
         cyl((0, 0.2, 0), (0, 6.8, 0), 0.26, PANEL, 20, top=0.13),
         cyl((0, 3.0, 0), (0, 3.08, 0), 0.24, BAND, 20)]
    p.append(cyl((0, 6.7, -0.55), (0, 6.7, 0.25), 0.2, PANEL, 20, top=0.17))
    p.append(cyl((0, 6.7, -0.75), (0, 6.7, -0.55), 0.06, DARK, 10, top=0.2))
    p.append(box((0, 6.95, -0.6), (0.04, 0.35, 0.3), BAND, bevel=0.01))
    join("wind_turbine", p)
    # The rotor about its hub (turning about z): a nose cone and three twisted, tapered blades.
    q = [cyl((0, 0, -0.1), (0, 0, 0.35), 0.2, PANEL, 20, top=0.02)]
    for i in range(3):
        a = i * math.tau / 3
        blade = box((0, 1.35, 0.05), (0.2, 2.5, 0.04), PANEL, bevel=0.015)
        for v in blade.data.vertices:
            # Taper toward the tip and twist along the span.
            t = max(0.0, v.co.z / 2.6)
            v.co.x *= 1.0 - 0.6 * t
            v.co.x, v.co.y = v.co.x * (1 - 0.3 * t), v.co.y + v.co.x * 0.4 * t
        blade.rotation_euler = (0, -a, 0)
        bpy.context.view_layer.objects.active = blade
        q.append(blade)
    rotor = join("turbine_rotor", q)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return rotor


def landing_pad():
    """An octagonal deck on a dark base, a painted ring and cross, edge lights and four clamp posts."""
    p = [cyl((0, 0, 0), (0, 0.22, 0), 0.98 * 1.08, DARK, 8, bevel=0.02),
         cyl((0, 0.22, 0), (0, 0.3, 0), 0.92 * 1.08, PANEL, 8, bevel=0.01)]
    for o in p:
        o.rotation_euler = (0, 0, math.pi / 8)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.62, minor_radius=0.03, major_segments=40, minor_segments=4,
                                     location=(0, 0, 0.3))
    ring = bpy.context.active_object
    ring.scale = (1, 1, 0.3)
    ring.data.materials.append(TRIM)
    p.append(ring)
    p += [box((0, 0.305, 0), (0.9, 0.012, 0.1), TRIM, bevel=0.0), box((0, 0.305, 0), (0.1, 0.012, 0.9), TRIM, bevel=0.0)]
    for i in range(8):
        a = i * math.tau / 8
        p.append(box((math.sin(a) * 0.9, 0.31, math.cos(a) * 0.9), (0.07, 0.04, 0.07), GLOW, bevel=0.01))
    for i in range(4):
        a = i * math.tau / 4 + math.pi / 4
        p.append(box((math.sin(a) * 0.55, 0.42, math.cos(a) * 0.55), (0.08, 0.24, 0.08), DARK, bevel=0.015))
    pad = join("landing_pad", p)
    bpy.context.view_layer.objects.active = pad
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)


def rocket():
    """A slim cargo rocket on its tail: a turned body with a red nose, stripes, a porthole, three swept
    fins and an engine bell."""
    p = [lathe([(0.0, 0.25), (0.22, 0.25), (0.3, 0.35), (0.34, 0.6), (0.33, 2.6), (0.3, 2.95), (0.0, 2.95)], PANEL),
         lathe([(0.3, 2.9), (0.27, 3.2), (0.18, 3.5), (0.07, 3.75), (0.0, 3.82)], BAND),
         lathe([(0.12, 0.3), (0.16, 0.15), (0.24, 0.0), (0.2, 0.0), (0.12, 0.12), (0.0, 0.25)], DARK)]
    for y in (1.0, 2.3):
        p.append(cyl((0, y - 0.04, 0), (0, y + 0.04, 0), 0.345, TRIM, 32))
    p.append(cyl((0, 2.0, 0.3), (0, 2.0, 0.36), 0.09, DARK, 16))
    p.append(cyl((0, 2.0, 0.355), (0, 2.0, 0.365), 0.065, GLOW, 16))
    for i in range(3):
        a = i * math.tau / 3
        fin = box((0, 0.65, 0.5), (0.05, 0.75, 0.38), DARK, bevel=0.01)
        for v in fin.data.vertices:
            # Swept: the outer edge lower than the root.
            if v.co.y < -0.45:
                v.co.z -= 0.25
        fin.rotation_euler = (0, 0, a)
        p.append(fin)
    r = join("rocket", p)
    bpy.context.view_layer.objects.active = r
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)


miner()
smelter()
constructor()
assembler()
chest()
battery()
solar_panel()
wind_turbine()
landing_pad()
rocket()

if PREVIEW:
    names = ["miner", "smelter_m", "constructor", "assembler", "chest", "battery", "solar_panel", "landing_pad", "rocket"]
    objs = [bpy.data.objects[n] for n in names]
    preview(PREVIEW, objs, 2.3, camera=(3.0, -17.0, 6.5), target=(0, 0, 1.2), lens=32)
export(OUT)
