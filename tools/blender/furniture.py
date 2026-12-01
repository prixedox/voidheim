# Builds the base's furniture into godot/art/furniture.glb, in the habitat's style (off-white panels,
# charcoal frames, an orange trim line, teal lights): a bunk bed with a padded mattress and a reading light,
# a table, a chair, a shelf unit stacked with crates, a standing lamp, a rug, and two curio displays, a lit
# case holding a frost crystal and a plinth holding a lump of meteoric iron.
# Each stands on its 2 m cell in its own frame (y up, z toward its front), from the floor at y = 0. The game
# paints by material slot: "Panel", "Dark", "Trim", "Glow", "Cloth" (mattress, seat and rug), "Lamp" (the
# warm lamp face), "Crystal", "Rock", "Soil", and for the v11 furniture round "Water" (the aquarium's tank)
# and "Relic" (a Holder relic's violet glow). The round adds a trophy mount, a gear rack, a map table, a
# hydroponic shelf, a relic case and an aquarium.
# Run: blender -b -P tools/blender/furniture.py -- [--preview out.png] [--only name]
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, join, lathe, material, preview, torus  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[args.index("--out") + 1] if "--out" in args else ROOT + "/godot/art/furniture.glb"
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

PANEL = material("Panel", (0.62, 0.6, 0.56), 0.55)
DARK = material("Dark", (0.05, 0.05, 0.06), 0.5, 0.4)
TRIM = material("Trim", (0.85, 0.27, 0.03), 0.5)
GLOW = material("Glow", (0.07, 0.9, 0.6), 0.3, emit=(0.07, 0.9, 0.6))
CLOTH = material("Cloth", (0.16, 0.24, 0.32), 0.9)
LAMP = material("Lamp", (1.0, 0.8, 0.55), 0.4, emit=(1.0, 0.8, 0.55))
CRYSTAL = material("Crystal", (0.45, 0.8, 1.0), 0.1, emit=(0.1, 0.35, 0.5))
ROCK = material("Rock", (0.18, 0.15, 0.13), 0.8, 0.6)
SOIL = material("Soil", (0.12, 0.08, 0.05), 0.95)
LEAF = material("Leaf", (0.25, 0.55, 0.25), 0.8)
FRUIT = material("Fruit", (0.9, 0.7, 0.2), 0.5)
WATER = material("Water", (0.2, 0.45, 0.6), 0.05)
RELIC = material("Relic", (0.55, 0.3, 0.9), 0.3, emit=(0.4, 0.2, 0.8))


def bed():
    """A bunk along the cell, its head at the back: a dark frame on short legs, a plated base with the trim
    line, a thick mattress and pillow, a headboard with a reading light and a teal status strip."""
    p = [box((0, 0.3, -0.05), (0.95, 0.16, 1.85), DARK, bevel=0.03)]
    for x in (-0.42, 0.42):
        for z in (-0.88, 0.78):
            p.append(box((x, 0.12, z), (0.1, 0.24, 0.1), DARK, bevel=0.015))
    p += [box((0, 0.3, 0.88), (0.97, 0.18, 0.04), PANEL, bevel=0.01), box((0, 0.27, 0.905), (0.8, 0.03, 0.01), TRIM, bevel=0.0),
          box((0, 0.47, -0.02), (0.86, 0.18, 1.72), CLOTH, bevel=0.07), box((0, 0.6, -0.72), (0.6, 0.1, 0.3), PANEL, bevel=0.05),
          box((0, 0.75, -0.97), (1.0, 0.95, 0.08), PANEL, bevel=0.02), box((0, 1.22, -0.97), (1.04, 0.06, 0.12), DARK, bevel=0.02),
          box((0, 0.95, -0.925), (0.6, 0.04, 0.01), GLOW, bevel=0.0),
          box((0.36, 1.1, -0.88), (0.16, 0.08, 0.14), DARK, bevel=0.02), box((0.36, 1.06, -0.84), (0.12, 0.01, 0.08), LAMP, bevel=0.0)]
    return join("bed", p)


def table():
    """A square table: a plated top in a dark edge, four dark legs and a cross brace."""
    p = [box((0, 0.76, 0), (1.1, 0.05, 1.1), PANEL, bevel=0.01), box((0, 0.73, 0), (1.14, 0.04, 1.14), DARK, bevel=0.012)]
    for x in (-0.48, 0.48):
        for z in (-0.48, 0.48):
            p.append(box((x, 0.36, z), (0.07, 0.72, 0.07), DARK, bevel=0.01))
    p += [box((0, 0.2, 0), (0.98, 0.04, 0.05), DARK, bevel=0.005), box((0, 0.2, 0), (0.05, 0.04, 0.98), DARK, bevel=0.005),
          box((0, 0.787, 0.3), (0.5, 0.005, 0.02), TRIM, bevel=0.0)]
    return join("table", p)


def chair():
    """A chair facing +z: a padded seat on a dark frame, a plated back with the trim line."""
    p = [box((0, 0.45, 0), (0.5, 0.06, 0.5), DARK, bevel=0.01), box((0, 0.5, 0.02), (0.46, 0.06, 0.44), CLOTH, bevel=0.025)]
    for x in (-0.21, 0.21):
        for z in (-0.21, 0.21):
            p.append(box((x, 0.22, z), (0.05, 0.44, 0.05), DARK, bevel=0.008))
        p.append(box((x, 0.75, -0.23), (0.05, 0.6, 0.05), DARK, bevel=0.008))
    p += [box((0, 0.82, -0.23), (0.44, 0.36, 0.04), PANEL, bevel=0.012), box((0, 0.94, -0.205), (0.36, 0.025, 0.006), TRIM, bevel=0.0)]
    return join("chair", p)


def shelf():
    """A shelf unit against the back of the cell: dark uprights, three plated shelves, crates and a canister."""
    p = []
    for x in (-0.7, 0.7):
        for z in (-0.85, -0.45):
            p.append(box((x, 0.9, z), (0.06, 1.8, 0.06), DARK, bevel=0.008))
    for y in (0.15, 0.75, 1.35):
        p += [box((0, y, -0.65), (1.46, 0.04, 0.46), PANEL, bevel=0.006), box((0, y - 0.03, -0.43), (1.4, 0.02, 0.01), TRIM, bevel=0.0)]
    p += [box((-0.4, 0.33, -0.65), (0.4, 0.32, 0.34), PANEL, bevel=0.03), box((-0.4, 0.33, -0.475), (0.3, 0.04, 0.01), TRIM, bevel=0.0),
          box((0.25, 0.28, -0.65), (0.3, 0.22, 0.3), DARK, bevel=0.03), box((0.25, 0.3, -0.495), (0.1, 0.04, 0.01), GLOW, bevel=0.0),
          cyl((-0.35, 0.77, -0.65), (-0.35, 1.07, -0.65), 0.1, PANEL, 16, bevel=0.01), cyl((-0.35, 1.07, -0.65), (-0.35, 1.1, -0.65), 0.06, DARK, 12),
          box((0.3, 0.92, -0.65), (0.5, 0.3, 0.32), PANEL, bevel=0.03), box((0.0, 1.47, -0.65), (0.9, 0.2, 0.3), DARK, bevel=0.03)]
    return join("shelf", p)


def lamp():
    """A standing lamp: a weighted dark foot, a slim pole and a shade glowing warm underneath."""
    p = [cyl((0, 0, 0), (0, 0.06, 0), 0.22, DARK, 24, bevel=0.01), cyl((0, 0.06, 0), (0, 1.55, 0), 0.025, DARK, 12),
         lathe([(0.06, 1.75), (0.2, 1.64), (0.26, 1.52), (0.24, 1.5), (0.18, 1.6), (0.05, 1.7)], PANEL, steps=24),
         cyl((0, 1.5, 0), (0, 1.51, 0), 0.22, LAMP, 24), cyl((0, 1.3, 0), (0, 1.33, 0), 0.04, TRIM, 12)]
    return join("lamp", p)


def rug():
    """A rug over most of the cell: cloth with a trim border and a teal-free plain middle stripe."""
    p = [box((0, 0.012, 0), (1.6, 0.02, 1.2), CLOTH, bevel=0.008), box((0, 0.024, 0), (1.5, 0.006, 0.06), TRIM, bevel=0.0)]
    for z in (-0.56, 0.56):
        p.append(box((0, 0.022, z), (1.56, 0.006, 0.04), TRIM, bevel=0.0))
    return join("rug", p)


def crystal_display():
    """A glass-fronted case on a plinth, lit from below, holding a cluster of frost crystal."""
    p = [box((0, 0.4, 0), (0.6, 0.8, 0.6), PANEL, bevel=0.03), box((0, 0.82, 0), (0.66, 0.05, 0.66), DARK, bevel=0.012),
         box((0, 0.85, 0), (0.5, 0.01, 0.5), GLOW, bevel=0.0), box((0, 0.3, 0.305), (0.4, 0.03, 0.01), TRIM, bevel=0.0)]
    for x in (-0.3, 0.3):
        for z in (-0.3, 0.3):
            p.append(box((x, 1.15, z), (0.04, 0.6, 0.04), DARK, bevel=0.006))
    p.append(box((0, 1.47, 0), (0.66, 0.05, 0.66), DARK, bevel=0.012))
    for i, (x, z, h, lean) in enumerate(((0.0, 0.0, 0.38, 0.0), (0.09, 0.05, 0.26, 0.35), (-0.08, -0.06, 0.24, -0.4), (0.03, -0.1, 0.2, 0.25))):
        p.append(cyl((x, 0.86, z), (x + math.sin(lean) * h, 0.86 + math.cos(lean) * h, z), 0.05, CRYSTAL, 6, top=0.005))
    return join("crystal_display", p)


def meteor_display():
    """A dark plinth with a name plate, holding a pitted lump of meteoric iron."""
    p = [cyl((0, 0, 0), (0, 0.9, 0), 0.28, DARK, 8, bevel=0.02), cyl((0, 0.9, 0), (0, 0.95, 0), 0.32, PANEL, 8, bevel=0.01),
         box((0, 0.6, 0.27), (0.24, 0.08, 0.02), TRIM, bevel=0.004)]
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.22, location=(0, 0, 1.12))
    rock = bpy.context.active_object
    for v in rock.data.vertices:
        v.co *= 0.85 + 0.3 * abs(math.sin(v.co.x * 23.0 + v.co.y * 17.0 + v.co.z * 11.0))
    rock.data.materials.append(ROCK)
    p.append(rock)
    return join("meteor_display", p)


def planter():
    """A growing trough: a plated tub on a dark frame, dark soil in it, two posts holding a grow lamp bar
    across the top that glows warm. Crops stand in the soil, 0.62 m up."""
    p = [box((0, 0.35, 0), (1.5, 0.5, 0.9), PANEL, bevel=0.03), box((0, 0.1, 0), (1.56, 0.2, 0.96), DARK, bevel=0.02),
         box((0, 0.6, 0), (1.4, 0.04, 0.8), SOIL, bevel=0.0), box((0, 0.58, 0.455), (1.2, 0.03, 0.01), TRIM, bevel=0.0)]
    for x in (-0.72, 0.72):
        p.append(box((x, 1.1, -0.42), (0.06, 1.0, 0.06), DARK, bevel=0.008))
    p += [box((0, 1.62, -0.2), (1.5, 0.06, 0.5), DARK, bevel=0.01), box((0, 1.585, -0.2), (1.4, 0.01, 0.4), LAMP, bevel=0.0),
          box((0, 1.62, -0.42), (1.5, 0.08, 0.06), DARK, bevel=0.01)]
    return join("planter", p)


def crop(name, stems, leaf_size, fruit):
    """A crop's full-grown plants across the trough: `stems` (x, z, height) with a leaf pair each, and
    fruit [(x, y, z, size)] painted per crop by the game; grown from y = 0, scaled up by the game."""
    p = []
    for x, z, h in stems:
        p.append(cyl((x, 0, z), (x, h, z), 0.015, LEAF, 6))
        for side in (-1, 1):
            p.append(box((x + side * leaf_size * 0.5, h * 0.7, z), (leaf_size, 0.01, leaf_size * 0.5), LEAF, rot=(0, side * 0.4, 0), bevel=0.0))
    for x, y, z, r in fruit:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=r, location=(x, -z, y))
        o = bpy.context.active_object
        o.data.materials.append(FRUIT)
        p.append(o)
    return join(name, p)


def crops():
    grid = [(x * 0.3, z * 0.3, 0.0) for x in (-2, -1, 0, 1, 2) for z in (-1, 0, 1)]
    out = [crop("crop_lichen", [(x, z, 0.08) for x, z, _ in grid], 0.12, [(x, 0.05, z, 0.07) for x, z, _ in grid]),
           crop("crop_glow_tuber", [(x, z, 0.3) for x, z, _ in grid[::2]], 0.16, [(x, 0.03, z + 0.06, 0.06) for x, z, _ in grid[::2]]),
           crop("crop_frost_bean", [(x, z, 0.55) for x, z, _ in grid], 0.1, [(x + 0.04, y, z, 0.025) for x, z, _ in grid for y in (0.25, 0.4)]),
           crop("crop_sun_melon", [(x, z, 0.2) for x, z, _ in grid[1::3]], 0.25, [(x, 0.12, z + 0.1, 0.13) for x, z, _ in grid[1::3]])]
    return out


def trophy_mount():
    """A specimen stand at the back of the cell: a dark post on a foot, a plated board with the trim line,
    and a crawler's carapace mounted on it, legs splayed."""
    p = [box((0, 0.04, -0.6), (0.5, 0.08, 0.36), DARK, bevel=0.015), box((0, 0.6, -0.68), (0.08, 1.1, 0.08), DARK, bevel=0.01),
         box((0, 1.25, -0.66), (0.56, 0.5, 0.05), PANEL, bevel=0.02), box((0, 1.04, -0.63), (0.4, 0.025, 0.01), TRIM, bevel=0.0)]
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.16, location=(0, 0.55, 1.28))
    shell = bpy.context.active_object
    shell.scale = (1.3, 0.7, 0.8)
    shell.data.materials.append(ROCK)
    p.append(shell)
    for side in (-1, 1):
        for k in range(3):
            y = 1.18 + k * 0.08
            p.append(cyl((side * 0.12, y, -0.6), (side * 0.26, y - 0.08, -0.6), 0.012, DARK, 6))
    p.append(box((0, 1.3, -0.44), (0.08, 0.04, 0.02), GLOW, bevel=0.0))
    return join("trophy_mount", p)


def gear_rack():
    """A rack against the back of the cell: two dark uprights, a top bar with hooks, a plated base shelf, and
    hung on it a drill, a blade and a shield's outline."""
    p = [box((0, 0.08, -0.72), (1.36, 0.16, 0.36), PANEL, bevel=0.02), box((0, 0.17, -0.55), (1.2, 0.02, 0.01), TRIM, bevel=0.0)]
    for x in (-0.64, 0.64):
        p.append(box((x, 0.95, -0.78), (0.07, 1.8, 0.07), DARK, bevel=0.01))
    p.append(box((0, 1.75, -0.78), (1.36, 0.07, 0.07), DARK, bevel=0.01))
    for x in (-0.4, 0.0, 0.4):
        p.append(cyl((x, 1.72, -0.78), (x, 1.62, -0.7), 0.012, TRIM, 6))
    p += [box((-0.4, 1.25, -0.7), (0.12, 0.6, 0.08), DARK, bevel=0.02), cyl((-0.4, 0.95, -0.7), (-0.4, 0.8, -0.7), 0.04, PANEL, 10, top=0.005),
          box((0.0, 1.15, -0.7), (0.05, 0.9, 0.02), PANEL, bevel=0.005), box((0.0, 1.58, -0.7), (0.16, 0.04, 0.04), DARK, bevel=0.01),
          box((0.4, 1.25, -0.72), (0.36, 0.5, 0.04), PANEL, bevel=0.03), box((0.4, 1.25, -0.695), (0.06, 0.4, 0.01), TRIM, bevel=0.0)]
    return join("gear_rack", p)


def map_table():
    """A chart table: a slanted plated top on a dark frame, a glowing teal map face in it, a trim rim."""
    p = [box((0, 0.42, 0), (1.3, 0.84, 0.8), DARK, bevel=0.03), box((0, 0.88, 0), (1.6, 0.08, 1.1), PANEL, bevel=0.02, rot=(-0.12, 0, 0)),
         box((0, 0.93, 0), (1.4, 0.01, 0.9), GLOW, bevel=0.0, rot=(-0.12, 0, 0)), box((0, 0.6, 0.41), (1.0, 0.03, 0.01), TRIM, bevel=0.0)]
    for x, z in ((-0.3, 0.1), (0.25, -0.15), (0.05, 0.25)):
        p.append(cyl((x, 0.95, z), (x, 1.0, z), 0.03, TRIM, 8))
    return join("map_table", p)


def hydro_shelf():
    """A hydroponic rack: a narrow tray on a dark frame (its soil at the planter's 0.62 m, so crops stand the
    same), tubes along its front, a lit hood over it."""
    p = [box((0, 0.5, 0), (1.5, 0.24, 0.9), PANEL, bevel=0.02), box((0, 0.2, 0), (1.4, 0.4, 0.8), DARK, bevel=0.02),
         box((0, 0.6, 0), (1.4, 0.04, 0.8), SOIL, bevel=0.0)]
    for y in (0.42, 0.5):
        p.append(cyl((-0.74, y, 0.46), (0.74, y, 0.46), 0.02, GLOW, 8))
    for x in (-0.72, 0.72):
        for z in (-0.42, 0.42):
            p.append(box((x, 1.2, z), (0.05, 1.2, 0.05), DARK, bevel=0.008))
    p += [box((0, 1.82, 0), (1.52, 0.06, 0.92), DARK, bevel=0.01), box((0, 1.785, 0), (1.4, 0.01, 0.8), LAMP, bevel=0.0)]
    return join("hydro_shelf", p)


def relic_display():
    """A tall case on a dark plinth, lit violet from below, a Holder relic (a ringed, carved stone) floating
    in its middle."""
    p = [cyl((0, 0, 0), (0, 0.8, 0), 0.3, DARK, 6, bevel=0.02), cyl((0, 0.8, 0), (0, 0.84, 0), 0.34, PANEL, 6, bevel=0.01),
         cyl((0, 0.84, 0), (0, 0.85, 0), 0.26, RELIC, 6), box((0, 0.5, 0.28), (0.22, 0.06, 0.02), TRIM, bevel=0.003)]
    for a in range(6):
        ang = a * math.pi / 3
        p.append(cyl((math.cos(ang) * 0.3, 0.84, math.sin(ang) * 0.3), (math.cos(ang) * 0.3, 1.5, math.sin(ang) * 0.3), 0.015, DARK, 6))
    p.append(cyl((0, 1.5, 0), (0, 1.54, 0), 0.34, DARK, 6, bevel=0.01))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.12, location=(0, 0, 1.15))
    stone = bpy.context.active_object
    stone.scale = (1.0, 1.0, 1.4)
    stone.data.materials.append(RELIC)
    p += [stone, torus((0, 1.15, 0), (0, 1, 0), 0.18, 0.012, TRIM)]
    return join("relic_display", p)


def aquarium():
    """A long tank on a dark cabinet: plated trim, water to near the top, a lid with a light, gravel and a
    few lake fish held mid-swim."""
    p = [box((0, 0.3, 0), (1.6, 0.6, 0.7), DARK, bevel=0.03), box((0, 0.45, 0.355), (1.2, 0.03, 0.01), TRIM, bevel=0.0),
         box((0, 0.92, 0), (1.5, 0.6, 0.6), WATER, bevel=0.01), box((0, 0.64, 0), (1.48, 0.04, 0.58), ROCK, bevel=0.0),
         box((0, 1.25, 0), (1.6, 0.06, 0.7), PANEL, bevel=0.015), box((0, 1.215, 0), (1.3, 0.01, 0.4), LAMP, bevel=0.0)]
    for x, y, z, r in ((-0.4, 0.95, 0.05, 0.0), (0.2, 1.05, -0.1, 0.5), (0.45, 0.85, 0.12, -0.4)):
        p.append(box((x, y, z), (0.16, 0.06, 0.03), TRIM, rot=(0, r, 0), bevel=0.01))
    return join("aquarium", p)


build = [planter()] + crops() + [bed(), table(), chair(), shelf(), lamp(), rug(), crystal_display(), meteor_display(),
         trophy_mount(), gear_rack(), map_table(), hydro_shelf(), relic_display(), aquarium()]
if PREVIEW:
    if "--only" in args:
        only = bpy.data.objects[args[args.index("--only") + 1]]
        for o in build:
            o.hide_render = o is not only
        preview(PREVIEW, [only], 2.0, camera=(2.2, -3.4, 2.0), target=(0, 0, 0.6), lens=35)
    else:
        preview(PREVIEW, build, 2.0, camera=(0.0, -9.0, 4.5), target=(0, 0, 0.6), lens=28)
export(OUT)
