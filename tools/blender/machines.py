# Builds the factory machines' housings — miner, smelter, constructor, assembler and storage chest — and
# their moving parts (the miner's auger, the constructor's press head, the assembler's arms), and the
# power pieces (battery bank, solar panel, wind turbine tower and its rotor), the landing pad and the
# cargo rocket that stands on it, after art_refs/concepts/machine_*.jpeg and the power pieces' concepts,
# into godot/art/machines.glb. Each sits on one 2 m build cell in its own frame (y up, z out of its front);
# the game moves the moving parts and paints everything by material slot: "Panel", "Dark", "Trim" and
# "Band" (the colour that tells the machines apart), "Glow" (charge lights) and "Cell" (solar cells).
# The factory machines' paint has no "Glow", so their status screens show the band's colour.
# Also the logistics pieces: the belt frames under the game's deck (straight and both corners), the
# splitter and merger housings, the shapes items ride the belts as ("Item", tinted per item) and the
# death cache's dropped pack.
# Run: blender -b -P tools/blender/machines.py -- [--preview out.png]
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
sys.dont_write_bytecode = True
from kit import box, cyl, export, finish, g, join, lathe, link, material, preview, rounded, select_only, sweep  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
OUT = ROOT + "/godot/art/machines.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)

# Colours sampled from the concepts (linear).
PANEL = material("Panel", (0.62, 0.58, 0.5), 0.55)
DARK = material("Dark", (0.075, 0.075, 0.08), 0.5, 0.3)
TRIM = material("Trim", (0.6, 0.2, 0.03), 0.5)
BAND = material("Band", (0.7, 0.48, 0.03), 0.5)
GLOW = material("Glow", (0.08, 0.8, 0.69), 0.3, emit=(0.08, 0.8, 0.69))
CELL = material("Cell", (0.035, 0.055, 0.14), 0.3, 0.3)

POST = 0.79  # the housing's corner posts, off the middle
FACE = 0.83  # the face of its wall plates
# The wall's three columns of plates, across a face between the posts.
COLUMNS = ((-0.69, -0.42), (-0.42, 0.42), (0.42, 0.69))
PLINTH, DECK, TOP = 0.22, 1.56, 1.7  # the plinth's top, the deck under the top plates, the posts' caps
LOW, HIGH = 0.34, 1.46  # the wall between the frame's bottom and top beams
BAND_Y, BAND_H = 1.07, 0.19


def chamfered(o, cut):
    """`o` with its edges cut by one flat chamfer."""
    bv = o.modifiers.new("Cut", "BEVEL")
    bv.width = cut
    bv.segments = 1
    select_only(o)
    bpy.ops.object.modifier_apply(modifier="Cut")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    return o


def plate(center, size, mat, rot=(0, 0, 0), cut=0.012):
    """A box with its edges cut by one flat chamfer: cheaper than box()'s rounded bevel, for the many
    plates of a housing."""
    return chamfered(box(center, size, mat, rot, bevel=0.0), cut)


def strut(a, b, w, d, mat, cut=0.01):
    """A plate `w` wide and `d` deep running from game point `a` to `b`; in the x-y plane `d` lies along z."""
    a, b = Vector(a), Vector(b)
    run = Vector(g(*(b - a)))
    return plate(tuple((a + b) / 2), (w, run.length, d), mat, rot=run.to_track_quat("Z", "Y").to_euler(), cut=cut)


def spun(objs, angle):
    """`objs` turned `angle` about the cell's upright axis, from the front (+z) toward the right (+x)."""
    for o in objs:
        o.rotation_euler = (0, 0, angle)
        select_only(o)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return objs


def turned(objs, quarters):
    """`objs` turned `quarters` quarter turns about the cell's upright axis: 1 takes the front to the right."""
    return spun(objs, quarters * math.pi / 2)


def prism(outline, y0, y1, mat, bevel=0.0):
    """A slab standing on the game-frame (x, z) loop `outline` from height y0 to y1."""
    bm = bmesh.new()
    lo = [bm.verts.new(g(x, y0, z)) for x, z in outline]
    hi = [bm.verts.new(g(x, y1, z)) for x, z in outline]
    bm.faces.new(lo)
    bm.faces.new(hi)
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Prism")
    bm.to_mesh(mesh)
    bm.free()
    return finish(link(bpy.data.objects.new("Prism", mesh)), mat, bevel)


def cut_square(w, d, cut):
    """The (x, z) loop of a w by d rectangle with its corners cut off `cut` deep."""
    x, z = w / 2, d / 2
    return [(x, z - cut), (x - cut, z), (cut - x, z), (-x, z - cut), (-x, cut - z), (cut - x, -z), (x - cut, -z), (x, cut - z)]


def smooth(o):
    select_only(o)
    bpy.ops.object.shade_smooth()
    return o


def panel(u0, u1, y0, y1):
    """An off-white wall plate facing +z over u0..u1 and y0..y1, a seam's gap in from its edges."""
    return plate(((u0 + u1) / 2, (y0 + y1) / 2, FACE - 0.025), (u1 - u0 - 0.02, y1 - y0 - 0.02, 0.05), PANEL)


def louvres(u0, u1, y0, y1, n, z):
    """`n` slats across an opening facing +z, tipped so their faces catch the light from above."""
    step = (y1 - y0) / n
    return [box(((u0 + u1) / 2, y0 + step * (i + 0.5), z), (u1 - u0, step * 0.8, 0.012), DARK, rot=(0.8, 0, 0), bevel=0.0)
            for i in range(n)]


def wall_band(band_y):
    return plate((0, band_y, FACE - 0.01), (1.38, BAND_H, 0.06), BAND, cut=0.01)


def framed_vent(u0, u1, y0, y1):
    """A louvred vent in a dark frame standing proud of a wall facing +z."""
    t, z, u, y = 0.07, FACE + 0.02, (u0 + u1) / 2, (y0 + y1) / 2
    return [plate((u0 + t / 2, y, z), (t, y1 - y0, 0.07), DARK), plate((u1 - t / 2, y, z), (t, y1 - y0, 0.07), DARK),
            plate((u, y1 - t / 2, z), (u1 - u0 - 2 * t, t, 0.07), DARK), plate((u, y0 + t / 2, z), (u1 - u0 - 2 * t, t, 0.07), DARK),
            box((u, y, FACE + 0.003), (u1 - u0 - 0.04, y1 - y0 - 0.04, 0.01), DARK, bevel=0.0)
            ] + louvres(u0 + t, u1 - t, y0 + t, y1 - t, 5, FACE + 0.03)


def sunk_vent(u0, u1, y0, y1, v0, v1, w0, w1):
    """The plate over u0..u1, y0..y1 with a louvred vent sunk into it over v0..v1, w0..w1."""
    return [plate(((u0 + v0) / 2, (y0 + y1) / 2, FACE - 0.025), (v0 - u0, y1 - y0 - 0.02, 0.05), PANEL),
            plate(((v1 + u1) / 2, (y0 + y1) / 2, FACE - 0.025), (u1 - v1, y1 - y0 - 0.02, 0.05), PANEL),
            plate(((v0 + v1) / 2, (w1 + y1) / 2, FACE - 0.025), (v1 - v0, y1 - w1, 0.05), PANEL),
            plate(((v0 + v1) / 2, (y0 + w0) / 2, FACE - 0.025), (v1 - v0, w0 - y0, 0.05), PANEL),
            box(((v0 + v1) / 2, (w0 + w1) / 2, FACE - 0.07), (v1 - v0, w1 - w0, 0.02), DARK, bevel=0.0)] + louvres(v0, v1, w0, w1, 3, FACE - 0.045)


def status_light(u, y):
    """A small screen in a dark bezel."""
    return [plate((u, y, FACE + 0.012), (0.15, 0.14, 0.03), DARK, cut=0.01), box((u, y, FACE + 0.03), (0.09, 0.08, 0.01), BAND, bevel=0.0)]


def front_wall(band_y):
    """A wall facing +z: plates round the band, a vent sunk in the upper middle plate, a framed vent
    below and a status light."""
    (a0, a1), (m0, m1), (c0, c1) = COLUMNS
    b0, b1 = band_y - BAND_H / 2, band_y + BAND_H / 2
    return ([panel(u0, u1, LOW, b0) for u0, u1 in COLUMNS] + [panel(a0, a1, b1, HIGH), panel(c0, c1, b1, HIGH), wall_band(band_y)]
            + sunk_vent(m0 + 0.01, m1 - 0.01, b1, HIGH, m0 + 0.08, m1 - 0.1, b1 + 0.06, HIGH - 0.06)
            + framed_vent(-0.3, 0.32, LOW + 0.04, b0 - 0.12) + status_light(0.565, b1 + 0.12))


def side_wall(band_y):
    """A wall facing +z: plates round the band, a framed vent below and a status light up by the top."""
    b0, b1 = band_y - BAND_H / 2, band_y + BAND_H / 2
    return ([panel(u0, u1, LOW, b0) for u0, u1 in COLUMNS] + [panel(u0, u1, b1, HIGH) for u0, u1 in COLUMNS] + [wall_band(band_y)]
            + framed_vent(-0.27, 0.27, LOW + 0.04, b0 - 0.12) + status_light(0.565, HIGH - 0.14))


def housing(band_y, walls):
    """The shared body: a dark plinth with cut corners, four corner posts with heavy caps and feet, a dark
    frame round the top and bottom of each wall, walls of off-white plates (seams showing the dark core
    behind) belted by the coloured band, and a dark deck ringed by plates on top. `walls` builds the
    details of the front, right, back and left walls, each as if it faced +z."""
    p = [prism(cut_square(1.98, 1.98, 0.07), 0.0, PLINTH, DARK, bevel=0.03),
         box((0, (PLINTH + DECK) / 2, 0), (1.6, DECK - PLINTH, 1.6), DARK, bevel=0.0)]
    for x in (-POST, POST):
        for z in (-POST, POST):
            p += [box((x, (PLINTH + TOP) / 2, z), (0.2, TOP - PLINTH, 0.2), DARK, bevel=0.0),
                  plate((x, TOP - 0.13, z), (0.28, 0.26, 0.28), DARK, cut=0.035), plate((x, PLINTH + 0.14, z), (0.28, 0.28, 0.28), DARK, cut=0.03)]
    # The frame's top beams stand a little above the plated deck they ring.
    for q, build in enumerate(walls):
        beams = [plate((0, HIGH + 0.1, POST), (1.3, 0.2, 0.16), DARK, cut=0.04),
                 plate((0, (PLINTH + LOW) / 2, POST), (1.3, LOW - PLINTH, 0.15), DARK)]
        p += turned(beams + build(band_y), q)
    p.append(box((0, DECK - 0.02, 0), (1.42, 0.04, 1.42), DARK, bevel=0.0))
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            if i or j:
                p.append(plate((i * 0.47, DECK + 0.02, j * 0.47), (0.45, 0.04, 0.45), PANEL, cut=0.01))
    return p


def miner():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # The concept lays its drill flat out of a braced frame; the game turns the auger about the upright,
    # so here the frame stands at the back, holding the motor out over the middle with the auger hanging
    # point down from it into a collar in the deck.
    for x in (-0.42, 0.42):
        for z in (-0.72, -0.34):
            p += [plate((x, 2.3, z), (0.15, 1.28, 0.15), DARK, cut=0.02), plate((x, DECK + 0.04, z), (0.24, 0.06, 0.24), DARK)]
        p += [strut((x, 1.8, -0.68), (x, 2.86, -0.38), 0.1, 0.09, DARK), strut((x, 1.8, -0.38), (x, 2.86, -0.68), 0.1, 0.09, DARK),
              plate((x, 2.9, -0.53), (0.15, 0.15, 0.53), DARK, cut=0.02), strut((x, 2.82, -0.34), (x * 0.72, 2.82, 0.0), 0.11, 0.11, DARK, cut=0.015)]
    for z in (-0.72, -0.34):
        p.append(plate((0, 2.9, z), (0.99, 0.15, 0.15), DARK, cut=0.02))
    p += [strut((-0.38, 1.82, -0.72), (0.38, 2.86, -0.72), 0.1, 0.09, DARK), strut((0.38, 1.82, -0.72), (-0.38, 2.86, -0.72), 0.1, 0.09, DARK),
          strut((-0.38, 2.94, -0.7), (0.38, 2.94, -0.36), 0.08, 0.08, DARK), strut((0.38, 2.94, -0.7), (-0.38, 2.94, -0.36), 0.08, 0.08, DARK),
          plate((0, 2.0, -0.34), (0.74, 0.1, 0.1), DARK),
          cyl((0, 2.6, 0), (0, 2.98, 0), 0.31, PANEL, 24, bevel=0.025), cyl((0, 2.98, 0), (0, 3.02, 0), 0.22, DARK, 20),
          cyl((0, 2.54, 0), (0, 2.62, 0), 0.33, DARK, 24, bevel=0.01),
          plate((0, 2.82, 0.31), (0.19, 0.14, 0.05), DARK, cut=0.01), box((0, 2.82, 0.335), (0.12, 0.08, 0.01), BAND, bevel=0.0),
          cyl((0, DECK, 0), (0, 1.82, 0), 0.24, DARK, 24, bevel=0.015)]
    join("miner", p)
    # The auger, turned and bobbed by the game: a fat shaft wound with a thick rounded flight, a cone bit.
    q = [cyl((0, 0.4, 0), (0, -0.26, 0), 0.17, PANEL, 18), cyl((0, -0.26, 0), (0, -0.44, 0), 0.17, PANEL, 18, top=0.0)]
    flight = [((math.cos(a) * 0.225, 0.3 - a / math.tau * 0.12, math.sin(a) * 0.225), (0.075, 0.048))
              for a in (i / 12 * math.tau for i in range(round(4.6 * 12) + 1))]
    q.append(smooth(sweep(flight, rounded(8, 2.0), PANEL)))
    join("miner_drill", q)


def furnace_wall(band_y):
    """The smelter's front: plates belted by the band, and a heavy frame standing over them round the
    furnace mouth, which the game lights (a 0.6 by 0.35 glow 1 m up), with status lights beside it."""
    b0, b1 = band_y - BAND_H / 2, band_y + BAND_H / 2
    u, y0, y1, t = 0.31, 0.815, 1.185, 0.09
    z = FACE + 0.065
    frame = [plate((s * (u + t / 2), 1.0, z), (t, y1 - y0 + 2 * t, 0.17), DARK, cut=0.03) for s in (-1, 1)]
    frame += [plate((0, y, z), (2 * u, t, 0.17), DARK, cut=0.03) for y in (y1 + t / 2, y0 - t / 2)]
    return ([panel(u0, u1, LOW, b0) for u0, u1 in COLUMNS] + [panel(u0, u1, b1, HIGH) for u0, u1 in COLUMNS] + [wall_band(band_y)] + frame
            + status_light(0.565, 0.55) + status_light(0.565, b1 + 0.12))


def smelter():
    p = housing(BAND_Y, (furnace_wall, side_wall, front_wall, side_wall))
    # A squat chimney: a broad collar, the stack, and a thick rounded lip round its mouth.
    p.append(lathe([(0.0, 2.3), (0.2, 2.3), (0.22, 2.46), (0.235, 2.495), (0.26, 2.51), (0.33, 2.51), (0.355, 2.495), (0.36, 2.47),
                    (0.36, 2.34), (0.35, 2.315), (0.32, 2.305), (0.3, 2.29), (0.29, 1.86), (0.31, 1.835), (0.4, 1.83), (0.425, 1.815),
                    (0.43, 1.79), (0.43, DECK)], DARK, steps=24))
    join("smelter_m", p)


def constructor():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    # Two A-frames of flat legs astride the press, the guide rods it rides, and the die block it stamps onto.
    for x in (-0.47, 0.47):
        p += [strut((x, 1.64, -0.56), (x, 2.5, -0.2), 0.16, 0.27, DARK, cut=0.03), strut((x, 1.64, 0.56), (x, 2.5, 0.2), 0.16, 0.27, DARK, cut=0.03),
              plate((x, 2.57, 0), (0.18, 0.18, 0.7), DARK, cut=0.035), plate((x, 2.7, 0), (0.24, 0.1, 0.44), DARK, cut=0.025),
              plate((x, DECK + 0.08, 0), (0.26, 0.08, 1.3), DARK, cut=0.015)]
    p.append(plate((0, DECK + 0.03, 0), (0.62, 0.06, 0.62), DARK, cut=0.015))
    for x in (-0.24, 0.24):
        for z in (-0.22, 0.22):
            p.append(cyl((x, DECK + 0.06, z), (x, 2.1, z), 0.03, PANEL, 10))
    join("constructor", p)
    # The press head about the point the game stamps down 0.45 m, onto the die block: a die under an
    # off-white ram and a dark cap.
    q = [plate((0, -0.17, 0), (0.6, 0.08, 0.58), DARK), plate((0, 0.035, 0), (0.74, 0.33, 0.62), PANEL, cut=0.045),
         plate((0, 0.235, 0), (0.52, 0.07, 0.48), DARK, cut=0.02)]
    join("constructor_press", q)


def assembler():
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    p += [cyl((0, DECK, 0), (0, 1.8, 0), 0.6, DARK, 32, bevel=0.02), cyl((0, 1.8, 0), (0, 1.94, 0), 0.5, DARK, 32, bevel=0.015)]
    join("assembler", p)
    # Two arms off the turning top of the turntable, each a dark shoulder yoke, an upper arm and a long
    # forearm in chunky off-white shells striped with the band, dark joints, and a dark gripper at the
    # wrist reaching out over the edge, its claws kept above the housing's frame and caps as it turns.
    q = [cyl((0, 0, 0), (0, 0.07, 0), 0.44, DARK, 28, bevel=0.015)]
    for s in (-1, 1):
        shoulder, elbow, wrist = Vector((s * 0.24, 0.12, 0)), Vector((s * 0.66, 0.46, 0)), Vector((s * 0.84, -0.01, 0))
        up = Vector((-(elbow - shoulder).y, (elbow - shoulder).x, 0)).normalized() * s
        down = (wrist - elbow).normalized()
        q += [plate((s * 0.24, 0.09, 0), (0.3, 0.06, 0.4), DARK, cut=0.02),
              plate((s * 0.24, 0.12, 0.16), (0.24, 0.2, 0.07), DARK, cut=0.025), plate((s * 0.24, 0.12, -0.16), (0.24, 0.2, 0.07), DARK, cut=0.025),
              cyl((shoulder.x, shoulder.y, -0.2), (shoulder.x, shoulder.y, 0.2), 0.11, DARK, 16, bevel=0.01),
              strut(shoulder, elbow, 0.3, 0.26, PANEL, cut=0.06),
              strut(shoulder.lerp(elbow, 0.45) + up * 0.145, elbow - (elbow - shoulder).normalized() * 0.1 + up * 0.145, 0.05, 0.18, BAND),
              cyl((elbow.x, elbow.y, -0.155), (elbow.x, elbow.y, 0.155), 0.1, DARK, 16, bevel=0.01),
              strut(elbow, wrist, 0.28, 0.24, PANEL, cut=0.06)]
        for f in (-1, 1):
            q.append(strut(elbow.lerp(wrist, 0.4) + Vector((0, 0, f * 0.115)), wrist - down * 0.1 + Vector((0, 0, f * 0.115)), 0.15, 0.02, BAND))
        q += [plate((wrist.x + s * 0.03, wrist.y - 0.04, 0), (0.28, 0.14, 0.28), DARK, cut=0.03),
              plate((wrist.x + s * 0.03, wrist.y + 0.035, 0), (0.12, 0.02, 0.1), DARK),
              box((wrist.x + s * 0.03, wrist.y + 0.047, 0), (0.08, 0.01, 0.065), BAND, bevel=0.0)]
        for f in (-1, 1):
            knuckle = wrist + Vector((s * 0.16, -0.1, f * 0.14))
            q += [strut(wrist + Vector((s * 0.08, -0.06, f * 0.07)), knuckle, 0.1, 0.09, DARK, cut=0.015),
                  strut(knuckle, wrist + Vector((s * 0.25, -0.2, f * 0.05)), 0.08, 0.075, DARK, cut=0.012)]
    join("assembler_arms", q)


def foundry():
    """The foundry: the housing under a squat crucible (a dark bowl on a collar, its rim lipped in the
    band's colour), two short stacks behind it and a furnace mouth on the front that the game lights."""
    p = housing(BAND_Y, (furnace_wall, side_wall, front_wall, side_wall))
    p.append(lathe([(0.0, DECK), (0.52, DECK), (0.56, 1.72), (0.62, 2.02), (0.66, 2.1), (0.58, 2.12), (0.5, 1.84), (0.0, 1.84)], DARK, steps=32))
    p.append(lathe([(0.6, 2.06), (0.69, 2.08), (0.7, 2.14), (0.6, 2.15)], BAND, steps=32))
    for x in (-0.6, 0.6):
        p += [cyl((x, DECK, -0.6), (x, 2.55, -0.6), 0.11, DARK, 16, bevel=0.01), cyl((x, 2.55, -0.6), (x, 2.63, -0.6), 0.15, DARK, 16, bevel=0.015),
              cyl((x, 2.0, -0.6), (x, 2.08, -0.6), 0.14, TRIM, 16)]
    join("foundry", p)


def manufacturer():
    """The manufacturer: the housing under a raised gantry of four legs and a deck, with a turning tool
    head (named for the game to spin) hanging from it over a work plate."""
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    for x in (-0.66, 0.66):
        for z in (-0.66, 0.66):
            p.append(plate((x, 2.2, z), (0.14, 1.2, 0.14), DARK, cut=0.02))
    p += [plate((0, 2.82, 0), (1.5, 0.12, 1.5), DARK, cut=0.03), plate((0, 2.9, 0), (1.2, 0.05, 1.2), PANEL, cut=0.01),
          box((0, 2.82, 0.76), (1.3, 0.1, 0.02), BAND, bevel=0.0), plate((0, DECK + 0.04, 0), (0.9, 0.08, 0.9), DARK, cut=0.015)]
    p += [box((-0.3 + i * 0.2, DECK + 0.09, 0.3), (0.12, 0.02, 0.12), BAND, bevel=0.0) for i in range(4)]
    join("manufacturer", p)
    q = [cyl((0, 0.0, 0), (0, -0.25, 0), 0.22, PANEL, 20, bevel=0.02), cyl((0, -0.25, 0), (0, -0.33, 0), 0.26, DARK, 20, bevel=0.01)]
    for k in range(3):
        a = k * math.tau / 3
        q += [strut((math.cos(a) * 0.15, -0.3, math.sin(a) * 0.15), (math.cos(a) * 0.32, -0.62, math.sin(a) * 0.32), 0.08, 0.08, DARK, cut=0.01),
              box((math.cos(a) * 0.33, -0.66, math.sin(a) * 0.33), (0.08, 0.08, 0.08), BAND, bevel=0.01)]
    join("manufacturer_head", q)


def fuel_generator():
    """The fuel generator: the housing with a lit firebox front, two fat fuel drums lying on the deck and
    an exhaust stack with a rain cap at the back."""
    p = housing(BAND_Y, (furnace_wall, side_wall, front_wall, side_wall))
    for x in (-0.36, 0.36):
        p += [cyl((x, DECK + 0.3, -0.5), (x, DECK + 0.3, 0.5), 0.27, PANEL, 24, bevel=0.02)]
        p += [cyl((x, DECK + 0.3, z - 0.03), (x, DECK + 0.3, z + 0.03), 0.29, BAND, 24) for z in (-0.3, 0.3)]
        p.append(plate((x, DECK + 0.05, 0), (0.4, 0.1, 0.9), DARK, cut=0.02))
    p += [cyl((0.55, DECK, -0.62), (0.55, 3.0, -0.62), 0.1, DARK, 16, bevel=0.01),
          cyl((0.55, 3.05, -0.62), (0.55, 3.12, -0.62), 0.18, DARK, 16, top=0.05)]
    join("fuel_generator", p)


def fission_plant():
    """The fission plant: the housing under a domed reactor vessel ringed by coolant pipes and banded at
    its waist, its lit core window on the front, and a small cooling tower on the deck's back corner (a
    part of its own, cooling_tower, so the game can steam it)."""
    p = housing(BAND_Y, (furnace_wall, side_wall, front_wall, side_wall))
    cx, cz = -0.2, 0.2
    vessel = [lathe([(0.0, DECK), (0.5, DECK), (0.52, 2.15), (0.46, 2.4), (0.33, 2.58), (0.16, 2.66), (0.0, 2.68)], PANEL, steps=32),
              lathe([(0.51, 1.95), (0.56, 1.97), (0.56, 2.05), (0.51, 2.07)], BAND, steps=32)]
    for o in vessel:
        for v in o.data.vertices:
            v.co.x += cx
            v.co.y -= cz
    p += vessel
    for k in range(4):
        a = k * math.tau / 4 + math.pi / 4
        x, z = cx + math.cos(a) * 0.58, cz + math.sin(a) * 0.58
        p += [cyl((x, DECK, z), (x, 2.2, z), 0.06, DARK, 12), cyl((x, 2.2, z), (cx + (x - cx) * 0.5, 2.48, cz + (z - cz) * 0.5), 0.06, DARK, 12)]
    join("fission_plant", p)
    t = [lathe([(0.36, 0.0), (0.3, 0.5), (0.25, 0.95), (0.27, 1.25), (0.3, 1.4)], PANEL, steps=28, thickness=0.03),
         lathe([(0.255, 0.8), (0.28, 0.8), (0.28, 0.88), (0.255, 0.88)], BAND, steps=28)]
    o = join("cooling_tower", t)
    for v in o.data.vertices:
        v.co.x += 0.5
        v.co.y += 0.5
        v.co.z += DECK
    return o


def geothermal():
    """The geothermal generator: a squat ring of heavy plates over the vent, a wellhead with valves rising
    from its middle into a domed turbine house, and steam pipes arching down into the ground."""
    p = [prism(cut_square(1.9, 1.9, 0.2), 0.0, 0.35, DARK, bevel=0.03),
         cyl((0, 0.35, 0), (0, 0.5, 0), 0.75, PANEL, 32, bevel=0.02),
         cyl((0, 0.5, 0), (0, 1.3, 0), 0.22, DARK, 20, bevel=0.01)]
    for y in (0.75, 1.05):
        p.append(cyl((0, y, 0), (0, y + 0.06, 0), 0.3, BAND, 20))
    for side in (-1, 1):
        p += [cyl((side * 0.22, 0.9, 0), (side * 0.42, 0.9, 0), 0.06, DARK, 12), cyl((side * 0.42, 0.82, 0), (side * 0.42, 0.98, 0), 0.1, TRIM, 12)]
    p.append(lathe([(0.0, 1.3), (0.55, 1.3), (0.6, 1.9), (0.5, 2.25), (0.28, 2.45), (0.0, 2.5)], PANEL, steps=32))
    p += [box((0, 1.75, 0.58), (0.36, 0.2, 0.04), GLOW, bevel=0.0)]
    for k in range(3):
        a = k * math.tau / 3
        pts = [((math.cos(a) * r, y, math.sin(a) * r), (0.06, 0.06)) for r, y in ((0.45, 1.7), (0.75, 1.65), (0.9, 1.1), (0.95, 0.35))]
        p.append(sweep(pts, rounded(8, 2.0), DARK))
    join("geothermal", p)


def big_chest():
    """The storage container: the housing with ribbed side walls, a hinged lid of heavy plates over the
    deck and a lifting eye at each corner."""
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    p += [plate((0, DECK + 0.08, 0), (1.5, 0.16, 1.5), DARK, cut=0.04), plate((0, DECK + 0.2, 0), (1.3, 0.08, 1.3), PANEL, cut=0.02)]
    p += [box((0, DECK + 0.25, z), (1.2, 0.03, 0.06), BAND, bevel=0.0) for z in (-0.4, 0.0, 0.4)]
    for x in (-0.66, 0.66):
        for z in (-0.66, 0.66):
            p.append(cyl((x, DECK + 0.2, z), (x, DECK + 0.34, z), 0.06, DARK, 12, bevel=0.01))
    join("big_chest", p)


def sink():
    """The sink: the housing under a wide funnel that swallows what the belts bring, a glowing ring at its
    throat, and two pipes down its back."""
    p = housing(BAND_Y, (front_wall, side_wall, front_wall, side_wall))
    p.append(lathe([(0.25, DECK), (0.3, DECK + 0.3), (0.78, 2.4), (0.84, 2.46), (0.78, 2.48), (0.25, DECK + 0.38)], PANEL, steps=32))
    p.append(lathe([(0.31, DECK + 0.32), (0.36, DECK + 0.34), (0.36, DECK + 0.4), (0.31, DECK + 0.42)], GLOW, steps=32))
    p.append(lathe([(0.79, 2.38), (0.86, 2.4), (0.86, 2.46), (0.8, 2.47)], BAND, steps=32))
    for x in (-0.4, 0.4):
        p.append(cyl((x, PLINTH, -0.86), (x, 2.0, -0.86), 0.07, DARK, 12, bevel=0.01))
    join("sink", p)


def ring(u0, u1, y0, y1, t, z, mat):
    """A thin rectangular line `t` wide round u0..u1, y0..y1 on a face at depth `z` facing +z."""
    u, y = (u0 + u1) / 2, (y0 + y1) / 2
    return ([box((u, v, z), (u1 - u0, t, 0.012), mat, bevel=0.0) for v in (y1 - t / 2, y0 + t / 2)]
            + [box((v, y, z), (t, y1 - y0 - 2 * t, 0.012), mat, bevel=0.0) for v in (u0 + t / 2, u1 - t / 2)])


def chest():
    """A storage crate (art_refs/concepts/storage_crate.jpeg): a body and a rounded lid of off-white panels
    held in dark bumpers at every edge, an orange line inset round each face, two latches over the seam,
    a status plate with its lights and ribs on the front, and a grab handle at each end."""
    w, d, seam, top = 1.56, 1.25, 0.95, 1.34
    p = [box((0, seam / 2, 0), (w - 0.08, seam - 0.04, d - 0.08), PANEL, bevel=0.0)]
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(plate((x * (w / 2 - 0.07), seam / 2, z * (d / 2 - 0.07)), (0.16, seam, 0.16), DARK, cut=0.06))
    for q, half, across in ((0, d / 2, w), (1, w / 2, d), (2, d / 2, w), (3, w / 2, d)):
        u = across / 2 - 0.15
        face = [plate((0, 0.06, half - 0.05), (across - 0.24, 0.12, 0.1), DARK, cut=0.03),
                plate((0, seam - 0.035, half - 0.04), (across - 0.24, 0.07, 0.08), DARK, cut=0.02)]
        face += ring(-u + 0.03, u - 0.03, 0.17, seam - 0.12, 0.024, half - 0.035, TRIM)
        if q % 2 == 0:
            # The front and back: ribs, a status plate with its lights and a name plate, and the latches.
            face += [plate((-0.1, y, half - 0.03), (0.92, 0.07, 0.06), PANEL, cut=0.02) for y in (0.26, 0.4, 0.54)]
            face += [plate((0, 0.76, half - 0.03), (0.34, 0.12, 0.04), DARK, cut=0.015),
                     plate((0, 0.66, half - 0.03), (0.26, 0.05, 0.03), DARK, cut=0.008)]
            face += [box((-0.105 + i * 0.07, 0.76, half - 0.005), (0.04, 0.07, 0.012), (BAND, BAND, TRIM, TRIM)[i], bevel=0.0) for i in range(4)]
            for x in (-0.33, 0.33):
                face += [plate((x, seam + 0.1, half + 0.02), (0.19, 0.17, 0.08), DARK, cut=0.025),
                         plate((x, seam - 0.13, half), (0.17, 0.22, 0.07), DARK, cut=0.025),
                         plate((x, seam - 0.2, half + 0.04), (0.11, 0.08, 0.04), DARK, cut=0.012),
                         cyl((x - 0.09, seam, half + 0.03), (x + 0.09, seam, half + 0.03), 0.035, DARK, 10)]
        else:
            # The ends: a grab handle on two dark mounts with an orange grip.
            face += [plate((x, 0.6, half + 0.04), (0.09, 0.18, 0.12), DARK, cut=0.02) for x in (-0.22, 0.22)]
            face += [cyl((-0.24, 0.6, half + 0.11), (0.24, 0.6, half + 0.11), 0.045, DARK, 12),
                     cyl((-0.11, 0.6, half + 0.11), (0.11, 0.6, half + 0.11), 0.058, TRIM, 12)]
        p += turned(face, q)
    # The lid: a rounded block with dark ends, two straps over it and ribs along its top.
    p += [box((0, (seam + top) / 2, 0), (w - 0.16, top - seam, d), PANEL, bevel=0.11),
          box((0, seam + 0.015, 0), (w - 0.04, 0.03, d - 0.04), TRIM, bevel=0.0)]
    for x in (-1, 1):
        p += [plate((x * (w / 2 - 0.06), (seam + top) / 2, 0), (0.12, top - seam, d), DARK, cut=0.055),
              plate((x * (w / 2 - 0.0), (seam + top) / 2, 0), (0.02, top - seam - 0.12, d - 0.24), PANEL, cut=0.006)]
        p += turned(ring(-d / 2 + 0.1, d / 2 - 0.1, seam + 0.04, top - 0.04, 0.02, w / 2 + 0.006, TRIM), 1 if x > 0 else 3)
        p.append(plate((x * 0.33, (seam + top) / 2 + 0.015, 0), (0.13, top - seam + 0.03, d + 0.02), PANEL, cut=0.03))
    for u0, u1 in ((-0.68, -0.42), (-0.24, 0.24), (0.42, 0.68)):
        p += [box(((u0 + u1) / 2, top + 0.008, z), (u1 - u0, 0.02, 0.035), PANEL, bevel=0.0) for z in (-0.27, -0.09, 0.09, 0.27)]
    join("chest", p)


def terminal():
    """The milestone terminal (Satisfactory's HUB in spirit): a dark octagonal plinth, an off-white console
    leaning back with a wide teal screen and a row of keys, a ribbed side tower belted in the band's
    colour and a mast with a dish and a light on top, for the deliveries' uplink."""
    p = [prism(octagon(0.92), 0.0, 0.16, DARK, bevel=0.03), prism(octagon(0.84), 0.16, 0.22, PANEL)]
    # The console: a pedestal, then a desk tilted back toward the operator at the front (+z).
    p += [plate((0, 0.6, 0.15), (1.1, 0.76, 0.6), PANEL, cut=0.05), plate((0, 0.58, 0.46), (1.0, 0.6, 0.04), DARK, cut=0.015)]
    desk = [plate((0, 0, 0), (1.3, 0.1, 0.72), DARK, cut=0.03), plate((0, 0.06, 0.02), (1.18, 0.03, 0.6), PANEL, cut=0.01)]
    desk += [box((-0.45 + i * 0.1, 0.085, 0.24), (0.07, 0.02, 0.07), (BAND if i % 3 else TRIM), bevel=0.004) for i in range(10)]
    p += tilted(desk, math.radians(-14), (0, 1.03, 0.2))
    screen = [plate((0, 0, 0), (1.2, 0.72, 0.08), DARK, cut=0.03), box((0, 0.02, 0.045), (1.04, 0.56, 0.01), GLOW, bevel=0.0)]
    p += tilted(screen, math.radians(18), (0, 1.5, -0.12))
    p += [strut((-0.5, 1.08, -0.12), (-0.5, 1.2, -0.16), 0.1, 0.1, DARK), strut((0.5, 1.08, -0.12), (0.5, 1.2, -0.16), 0.1, 0.1, DARK)]
    # The tower at the back: ribbed panels with the band, a mast and a dish.
    p += [plate((0, 1.0, -0.55), (0.7, 1.6, 0.44), PANEL, cut=0.05), plate((0, 1.25, -0.33), (0.72, 0.16, 0.04), BAND, cut=0.01)]
    p += [plate((0, y, -0.33), (0.6, 0.05, 0.03), DARK, cut=0.008) for y in (0.5, 0.62, 0.74, 0.86)]
    p += [cyl((0, 1.8, -0.55), (0, 2.9, -0.55), 0.05, DARK, 12), cyl((0, 2.9, -0.55), (0, 2.98, -0.55), 0.09, GLOW, 12)]
    p += tilted([lathe([(0.0, 0.0), (0.18, 0.02), (0.32, 0.08), (0.36, 0.11)], PANEL, steps=24, thickness=0.02)], math.radians(-50), (0, 2.45, -0.5))
    join("terminal", p)


def battery():
    """A battery cabinet (art_refs/concepts/battery.jpeg): a padded off-white frame of rounded segments
    round a sunken window lined in orange, three ribbed cells standing in it with their teal charge
    gauges, a plate bulging up below them with the charge lights, a dark ribbed panel and a handle in
    each side, all on a flanged dark base."""
    w, d, y0, y1, t = 1.24, 1.0, 0.12, 1.5, 0.2
    p = [plate((0, 0.06, 0), (1.42, 0.12, 1.18), DARK, cut=0.03), box((0, (y0 + y1) / 2, 0), (w - 0.12, y1 - y0 - 0.1, d - 0.36), DARK, bevel=0.0)]
    seg = (y1 - y0) / 3
    for x in (-1, 1):
        for z in (-1, 1):
            p.append(plate((x * 0.62, 0.035, z * 0.56), (0.3, 0.07, 0.18), DARK, cut=0.02))
            p += [box((x * (w - t) / 2, y0 + seg * (i + 0.5), z * (d - t) / 2), (t, seg - 0.03, t), PANEL, bevel=0.095) for i in range(3)]
    for z in (-1, 1):
        p += [box((u, y1 - 0.1, z * (d - t) / 2), ((w - 2 * t) / 2 - 0.02, 0.2, t), PANEL, bevel=0.07) for u in (-(w - 2 * t) / 4, (w - 2 * t) / 4)]
        p.append(box((0, y0 + 0.09, z * (d - t) / 2), (w - 2 * t - 0.02, 0.18, t), PANEL, bevel=0.07))
    for x in (-1, 1):
        p += [plate((x * (w - t) / 2, y1 - 0.1, 0), (t, 0.2, d - 2 * t - 0.02), PANEL, cut=0.06),
              plate((x * (w - t) / 2, y0 + 0.09, 0), (t, 0.18, d - 2 * t - 0.02), PANEL, cut=0.06)]
    p += [box((0, y1 - 0.06, 0), (w - 2 * t, 0.12, d - 2 * t), DARK, bevel=0.02),
          box((0, (y0 + y1) / 2, -(d / 2 - 0.08)), (w - 2 * t + 0.04, y1 - y0 - 0.36, 0.06), PANEL, bevel=0.02)]
    p += ring(-(w / 2 - t) - 0.01, w / 2 - t + 0.01, y0 + 0.17, y1 - 0.19, 0.03, d / 2 - 0.005, TRIM)
    p += turned(ring(-(d / 2 - t) - 0.01, d / 2 - t + 0.01, y0 + 0.17, y1 - 0.19, 0.03, w / 2 - 0.005, TRIM), 3)
    # The cells, each ribbed and banded with its gauge in a dark bezel.
    for x in (-0.275, 0.0, 0.275):
        p += [box((x, 0.85, 0.27), (0.22, 0.98, 0.26), PANEL, bevel=0.1), box((x, 0.85, 0.27), (0.18, 1.04, 0.2), DARK, bevel=0.0)]
        p += [plate((x, y, 0.27), (0.25, 0.16, 0.29), PANEL, cut=0.06) for y in (0.55, 0.85, 1.15)]
        p += [plate((x, 0.85, 0.412), (0.085, 0.78, 0.03), DARK, cut=0.012), box((x, 0.85, 0.429), (0.048, 0.72, 0.01), GLOW, bevel=0.0)]
    p += [box((0.08, 0.36, 0.42), (0.44, 0.24, 0.12), PANEL, bevel=0.05), plate((0.08, 0.4, 0.48), (0.3, 0.09, 0.02), DARK, cut=0.008),
          plate((0.08, 0.3, 0.478), (0.24, 0.045, 0.015), DARK, cut=0.005)]
    p += [box((0.08 + (i - 2) * 0.05, 0.4, 0.492), (0.035, 0.065, 0.008), GLOW if i < 3 else DARK, bevel=0.0) for i in range(5)]
    for q in (1, 3):
        # A dark ribbed panel in each side, crossed above and below, and an off-white handle across it.
        z = w / 2 - 0.04
        ribs = [strut((-0.16 * s, lo, z), (0.16 * s, hi, z), 0.07, 0.04, DARK) for s in (-1, 1) for lo, hi in ((0.36, 0.66), (1.26, 0.96))]
        handle = [plate((0, 0.8, w / 2 + 0.02), (0.3, 0.09, 0.06), PANEL, cut=0.025)]
        handle += [plate((u, 0.8, w / 2 - 0.02), (0.06, 0.12, 0.06), PANEL, cut=0.012) for u in (-0.13, 0.13)]
        p += turned([plate((0, 0.8, w / 2 - 0.08), (d - 2 * t + 0.04, 1.06, 0.06), DARK, cut=0.015)] + ribs + handle, q)
    join("battery", p)


def tilted(objs, angle, at):
    """`objs`, built lying flat about the origin, tipped back `angle` about x and moved to game point `at`."""
    for o in objs:
        o.rotation_euler = (angle, 0, 0)
        o.location = g(*at)
        select_only(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    return objs


def cell_grid(cols, rows, w, l, gap, cut, y, mat):
    """`cols` by `rows` flat cells with their corners cut off, filling w by l at height y, facing up."""
    bm = bmesh.new()
    cw, cl = w / cols, l / rows
    for i in range(cols):
        for j in range(rows):
            cx, cz = -w / 2 + cw * (i + 0.5), -l / 2 + cl * (j + 0.5)
            f = bm.faces.new([bm.verts.new(g(cx + x, y, cz + z)) for x, z in cut_square(cw - gap, cl - gap, cut)])
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
    mesh = bpy.data.meshes.new("Cells")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Cells", mesh))
    o.data.materials.append(mat)
    return o


def solar_panel():
    """A solar panel (art_refs/concepts/solar_panel.jpeg): six by four cells, their cut corners leaving
    pale diamonds, in a rounded off-white frame with bolted corners, tipped back on a dark yoke, with a
    control box under its front edge; a dark post braced by two off-white legs with pistons, on a
    bolted base plate."""
    w, l, tilt, centre = 1.7, 1.1, math.radians(30), (0, 1.45, 0)
    flat = [plate((0, -0.004, 0), (w - 0.14, 0.024, l - 0.14), DARK, cut=0.006), box((0, 0.002, 0), (w - 0.22, 0.02, l - 0.22), PANEL, bevel=0.0),
            cell_grid(6, 4, w - 0.22, l - 0.22, 0.012, 0.035, 0.0125, CELL), plate((0, -0.06, 0), (0.14, 0.08, l - 0.3), DARK, cut=0.015)]
    for z in (-1, 1):
        flat += [plate((x * (w / 4 - 0.002), 0.005, z * (l / 2 - 0.065)), (w / 2 - 0.01, 0.08, 0.13), PANEL, cut=0.03) for x in (-1, 1)]
    for x in (-1, 1):
        flat.append(plate((x * (w / 2 - 0.065), 0.005, 0), (0.13, 0.08, l - 0.26), PANEL, cut=0.03))
        flat += [cyl((x * (w / 2 - 0.05), 0.03, z * (l / 2 - 0.05)), (x * (w / 2 - 0.05), 0.045, z * (l / 2 - 0.05)), 0.022, DARK, 6)
                 for z in (-1, 1)]
    # The control box under the front edge: its display of lights and its name plate.
    flat += [plate((-0.18, -0.1, l / 2 - 0.03), (0.42, 0.2, 0.2), PANEL, cut=0.035),
             plate((-0.18, -0.055, l / 2 + 0.072), (0.22, 0.06, 0.012), DARK, cut=0.005),
             plate((-0.18, -0.14, l / 2 + 0.071), (0.28, 0.05, 0.01), DARK, cut=0.005)]
    flat += [box((-0.255 + i * 0.05, -0.055, l / 2 + 0.08), (0.03, 0.036, 0.006), (DARK, DARK, TRIM, GLOW)[i], bevel=0.0) for i in range(4)]
    p = tilted(flat, tilt, centre)
    # The yoke it tips on, the strut up to it, the post with its collar and gussets, the base.
    p += [prism(cut_square(0.5, 0.5, 0.07), 0.0, 0.08, DARK), cyl((0, 0.08, 0), (0, 0.78, 0), 0.1, DARK, 12),
          cyl((0, 0.08, 0), (0, 0.2, 0), 0.135, DARK, 12), cyl((0, 0.55, 0), (0, 0.67, 0), 0.14, DARK, 12),
          plate((0, 0.82, 0), (0.26, 0.1, 0.2), DARK, cut=0.015), cyl((-0.15, 0.92, 0), (0.15, 0.92, 0), 0.075, DARK, 14),
          plate((-0.11, 0.92, 0), (0.05, 0.22, 0.18), DARK, cut=0.012), plate((0.11, 0.92, 0), (0.05, 0.22, 0.18), DARK, cut=0.012),
          strut((0, 0.9, 0), (0, 1.36, 0.0), 0.12, 0.1, DARK)]
    p += [box((0.13 * math.cos(a), 0.18, 0.13 * math.sin(a)), (0.08, 0.2, 0.03), DARK, rot=(0, 0, -a), bevel=0.0)
          for a in (0.785, 2.356, 3.927, 5.498)]
    p += [cyl((x * 0.18, 0.085, z * 0.18), (x * 0.18, 0.1, z * 0.18), 0.025, DARK, 6) for x in (-1, 1) for z in (-1, 1)]
    for s in (-1, 1):
        # A braced leg each side: an off-white frame down to a pinned foot, a dark piston along it.
        p += [strut((s * 0.14, 0.62, 0), (s * 0.5, 0.08, 0), 0.17, 0.05, PANEL, cut=0.015),
              strut((s * 0.11, 0.26, 0), (s * 0.44, 0.08, 0), 0.09, 0.045, PANEL, cut=0.012),
              cyl((s * 0.16, 0.55, 0.045), (s * 0.33, 0.3, 0.045), 0.028, DARK, 10),
              cyl((s * 0.33, 0.3, 0.045), (s * 0.45, 0.13, 0.045), 0.016, PANEL, 8),
              plate((s * 0.5, 0.03, 0), (0.14, 0.06, 0.12), DARK, cut=0.012), cyl((s * 0.5, 0.07, -0.07), (s * 0.5, 0.07, 0.07), 0.03, DARK, 10)]
    join("solar_panel", p)


def square_frustum(y0, y1, half0, half1, mat):
    """A square tower section from half-width half0 at y0 to half1 at y1, its faces square to x and z."""
    o = cyl((0, y0, 0), (0, y1, 0), half0 * math.sqrt(2), mat, 4, top=half1 * math.sqrt(2))
    o.rotation_euler = (0, 0, math.pi / 4)
    select_only(o)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return o


def wind_turbine():
    """A wind turbine (art_refs/concepts/wind_turbine.jpeg), stretched to the game's hub height: a white
    bolted base plate, a square tower of off-white panels in dark corner frames and bands, straight
    below with a screen, name plate, hatch and side handle, tapering above, and a boxy nacelle framed in
    dark with orange lines; the rotor is its own part, spun by the game about its hub."""
    p = [plate((0, 0.07, 0), (1.76, 0.14, 1.76), PANEL, cut=0.04),
         box((0, 1.39, 0), (1.1, 2.5, 1.1), PANEL, bevel=0.0), plate((0, 0.21, 0), (1.2, 0.14, 1.2), DARK, cut=0.025),
         plate((0, 2.6, 0), (1.2, 0.12, 1.2), DARK, cut=0.025), square_frustum(2.66, 6.3, 0.5, 0.33, PANEL),
         plate((0, 4.5, 0), (0.86, 0.1, 0.86), DARK, cut=0.02)]
    for x in (-1, 1):
        for z in (-1, 1):
            p += [plate((x * 0.55, 1.39, z * 0.55), (0.16, 2.5, 0.16), DARK, cut=0.03),
                  strut((x * 0.5, 2.66, z * 0.5), (x * 0.33, 6.3, z * 0.33), 0.17, 0.17, DARK, cut=0.03),
                  cyl((x * 0.74, 0.14, z * 0.74), (x * 0.74, 0.18, z * 0.74), 0.05, DARK, 6)]
    p += [plate((0, 1.8, 0.555), (0.38, 0.18, 0.03), DARK, cut=0.012), box((0.1, 1.8, 0.573), (0.08, 0.1, 0.01), GLOW, bevel=0.0),
          plate((0, 1.6, 0.555), (0.36, 0.07, 0.02), DARK, cut=0.008), plate((0, 0.82, 0.555), (0.46, 0.58, 0.03), PANEL, cut=0.02),
          plate((0, 0.94, 0.572), (0.18, 0.04, 0.01), DARK, cut=0.004)]
    p += turned([plate((x, 0.96, 0.58), (0.09, 0.18, 0.1), DARK, cut=0.015) for x in (-0.2, 0.2)]
                + [cyl((-0.22, 0.96, 0.65), (0.22, 0.96, 0.65), 0.045, DARK, 8), cyl((-0.1, 0.96, 0.65), (0.1, 0.96, 0.65), 0.058, TRIM, 8)], 1)
    # The nacelle: an off-white box in a dark frame with an orange line in each side, a dark collar
    # round the hub and a bearing on the tower.
    p += [box((0, 6.76, -0.5), (1.0, 0.96, 1.52), PANEL, bevel=0.05), cyl((0, 6.7, 0.18), (0, 6.7, 0.3), 0.46, DARK, 16),
          cyl((0, 6.22, -0.25), (0, 6.3, -0.25), 0.42, DARK, 12)]
    for x in (-1, 1):
        for y in (-1, 1):
            p.append(plate((x * 0.5, 6.76 + y * 0.48, -0.5), (0.14, 0.14, 1.54), DARK, cut=0.035))
    for q in (1, 3):
        p += turned(ring(-1.14, 0.14, 6.4, 7.12, 0.032, 0.505, TRIM), q)
    join("wind_turbine", p)
    # The rotor about its hub (turning about z): a round white nose, and three broad white paddle blades
    # with orange tips on short shafts, each pitched a little.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=7, radius=0.42, location=g(0, 0, 0.2))
    nose = bpy.context.active_object
    nose.scale = (1, 1.1, 1)
    q = [finish(nose, PANEL, smooth=True)]
    for i in range(3):
        blade = [cyl((0, 0.3, 0.2), (0, 0.85, 0.2), 0.1, PANEL, 8), plate((0, 2.05, 0.2), (0.78, 2.4, 0.11), PANEL, cut=0.04),
                 plate((0, 3.47, 0.2), (0.78, 0.46, 0.12), TRIM, cut=0.05)]
        for v in blade[1].data.vertices:
            # Narrower toward the root.
            v.co.x *= 0.6 + 0.4 * min(1.0, max(0.0, (v.co.z - 0.85) / 1.6))
        for o in blade:
            o.rotation_euler = (0, 0, 0.2)
            select_only(o)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
            o.rotation_euler = (0, -i * math.tau / 3, 0)
            select_only(o)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        q += blade
    join("turbine_rotor", q)


def octagon(apothem):
    """The (x, z) loop of an octagon whose flat sides, `apothem` out, face the axes and the diagonals."""
    r = apothem / math.cos(math.pi / 8)
    return [(r * math.cos(math.pi / 8 + k * math.pi / 4), r * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]


def landing_pad():
    """A landing pad (art_refs/concepts/landing_pad.jpeg): an octagon of off-white side panels lined in
    orange inside a dark frame, a dark rim round the top set with rows of white, blue and green lights,
    and a grooved off-white deck painted with an orange H across a diagonal, its crossbar broken by a
    teal light in a dark octagon, black hazard stripes at both ends; PAD 01 with its light and hatch
    on the front, latches on the next side. The rocket stands on the deck, 0.3 m up."""
    a, rim, deck = 0.97, 0.12, 0.3
    side = 2 * a * math.tan(math.pi / 8)
    p = [prism(octagon(a - 0.02), 0.0, deck - 0.02, PANEL), prism(octagon(a + 0.01), 0.0, 0.06, DARK, bevel=0.012),
         prism(octagon(a - rim + 0.01), deck - 0.03, deck, PANEL),
         prism(octagon(0.22), deck, deck + 0.008, PANEL), prism(octagon(0.17), deck, deck + 0.02, DARK),
         prism(octagon(0.12), deck, deck + 0.026, GLOW)]
    for k in range(8):
        # Each side: the rim over it with its lights, an orange line round its panel, a corner post.
        face = [plate((0, deck + 0.02, a - rim / 2), (side + 0.02, 0.12, rim), DARK, cut=0.025),
                plate((side / 2, 0.15, a - 0.005), (0.08, 0.3, 0.07), DARK, rot=(0, 0, -math.pi / 8), cut=0.015)]
        face += ring(-side / 2 + 0.08, side / 2 - 0.08, 0.08, deck - 0.11, 0.018, a - 0.012, TRIM)
        lights = (PANEL, PANEL, CELL, CELL, GLOW, GLOW, PANEL, PANEL)
        face += [box((-0.315 + i * 0.09, deck + 0.1, a - rim / 2), (0.065, 0.045, 0.065), lights[i], bevel=0.0) for i in range(8)]
        if k == 0:
            face += [plate((0, 0.15, a - 0.012), (0.3, 0.2, 0.025), PANEL, cut=0.01), plate((0, 0.13, a), (0.2, 0.04, 0.01), DARK, cut=0.004),
                     plate((0, 0.195, a), (0.1, 0.035, 0.01), DARK, cut=0.004), box((0.025, 0.195, a + 0.006), (0.03, 0.02, 0.006), GLOW, bevel=0.0)]
        if k == 1:
            face += [plate((u, 0.16, a), (0.1, 0.17, 0.05), DARK, cut=0.015) for u in (-0.2, 0.2)]
            face.append(plate((0, 0.15, a - 0.005), (0.08, 0.09, 0.04), DARK, cut=0.012))
        p += spun(face, k * math.pi / 4)
    # The deck's paint, laid out along the diagonal: grooves, the H, hazard stripes at both ends.
    paint = []
    for i in range(17):
        x = -0.8 + i * 0.1
        reach = min(a - rim, (a - rim) * math.sqrt(2) - abs(x)) - 0.05
        paint.append(box((x, deck + 0.002, 0), (0.016, 0.004, 2 * reach), PANEL, bevel=0.0))
    paint += [box((x, deck + 0.006, 0), (0.28, 0.006, 1.12), TRIM, bevel=0.0) for x in (-0.47, 0.47)]
    paint += [box((x, deck + 0.006, 0), (0.12, 0.006, 0.24), TRIM, bevel=0.0) for x in (-0.28, 0.28)]
    paint += [box((-0.36 + i * 0.144, deck + 0.006, z), (0.075, 0.006, 0.24), DARK, rot=(0, 0, math.pi / 4), bevel=0.0)
              for i in range(6) for z in (-0.71, 0.71)]
    p += spun(paint, math.pi / 4)
    join("landing_pad", p)


def wedge(x0, x1, z0, z1, y0, y_in, y_out, mat, cut=0.02):
    """A block over x0..x1 and z0..z1 standing from y0, its top sloping from y_in at z0 to y_out at z1."""
    bm = bmesh.new()
    sides = [[bm.verts.new(g(x, y, z)) for z, y in ((z0, y0), (z1, y0), (z1, y_out), (z0, y_in))] for x in (x0, x1)]
    bm.faces.new(sides[0])
    bm.faces.new(sides[1])
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((sides[0][i], sides[0][j], sides[1][j], sides[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Wedge")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Wedge", mesh))
    o.data.materials.append(mat)
    return chamfered(o, cut)


# The cargo rocket's body, (radius, height) from its base ring up to the red nose.
ROCKET = [(0.0, 0.2), (0.4, 0.2), (0.47, 0.3), (0.53, 0.5), (0.56, 0.72), (0.56, 0.9), (0.54, 1.1), (0.5, 1.3), (0.44, 1.5),
          (0.37, 1.7), (0.355, 1.74), (0.0, 1.74)]


def rocket_radius(y):
    """The rocket body's radius at height y."""
    for (r0, y0), (r1, y1) in zip(ROCKET[1:], ROCKET[2:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    raise ValueError("no rocket body at height %s" % y)


def rocket():
    """A cargo capsule (art_refs/concepts/rocket.jpeg) to stand on the landing pad: an egg-shaped white
    body with a red domed nose, dark seams, a red-framed cargo door with its hinges and handle, small
    teal lights, a white base ring, and four boxy red landing legs on dark hinges with white struts,
    two forward and two out to the sides, their feet inside the pad's rim."""
    p = [lathe(ROCKET, PANEL, steps=32),
         lathe([(0.0, 1.72), (0.365, 1.72), (0.335, 1.86), (0.285, 1.99), (0.215, 2.1), (0.135, 2.18), (0.06, 2.22), (0.0, 2.235)], BAND, steps=32),
         cyl((0, 0.0, 0), (0, 0.12, 0), 0.48, PANEL, 32, bevel=0.02), cyl((0, 0.12, 0), (0, 0.21, 0), 0.43, DARK, 32)]
    p += [cyl((0, y - 0.007, 0), (0, y + 0.007, 0), rocket_radius(y) + 0.004, DARK, 32) for y in (0.64, 1.4)]
    # The door, tipped back with the body's slope: an off-white panel with its name plate in a red frame,
    # hinges on one side and a handle on the other.
    lean = (-0.12, 0, 0)
    door = [plate((0, 1.06, 0.565), (0.28, 0.4, 0.03), PANEL, rot=lean, cut=0.02),
            plate((0, 1.06, 0.583), (0.18, 0.065, 0.01), BAND, rot=lean, cut=0.004)]
    door += [plate((0, y, z), (0.34, 0.045, 0.05), BAND, rot=lean, cut=0.012) for y, z in ((1.28, 0.54), (0.84, 0.585))]
    door += [plate((s * 0.155, 1.06, 0.565), (0.045, 0.48, 0.05), BAND, rot=lean, cut=0.012) for s in (-1, 1)]
    door += [plate((-0.18, y, 0.582), (0.07, 0.045, 0.04), DARK, cut=0.01) for y in (0.96, 1.16)]
    door.append(cyl((0.185, 0.95, 0.605), (0.185, 1.18, 0.575), 0.014, DARK, 6))
    p += spun(door, math.radians(20))
    for at, y in ((20, 1.42), (-28, 0.84), (38, 0.58)):
        r = rocket_radius(y)
        p += spun([plate((0, y, r - 0.005), (0.17, 0.075, 0.03), DARK, cut=0.012), box((0, y, r + 0.008), (0.12, 0.04, 0.01), GLOW, bevel=0.0)],
                  math.radians(at))
    for at in (28, -28, 118, -118):
        # A landing leg: a red housing with a sloping top, a dark foot and hinge, and two white struts.
        p += spun([wedge(-0.11, 0.11, 0.5, 0.78, 0.03, 0.86, 0.66, BAND, cut=0.025), plate((0, 0.025, 0.65), (0.25, 0.05, 0.3), DARK, cut=0.012),
                   plate((0, 0.84, 0.52), (0.15, 0.12, 0.12), DARK, cut=0.015)]
                  + [cyl((x, 0.6, 0.47), (x, 0.26, 0.64), 0.022, PANEL, 8) for x in (-0.135, 0.135)], math.radians(at))
    join("rocket", p)



# Belts carry items on the game's own sliding-chevron deck 0.26 m up; these are the frames under it.
DECK_HALF = 0.72  # half the deck's width


def belt_legs(points):
    return [plate((x, 0.06, z), (0.08, 0.12, 0.08), DARK, cut=0.01) for x, z in points]


def belt():
    """A straight belt facing +z: a dark bed under the deck between two side channels with an orange
    strip, end drums showing at each end, and legs with rollers between them underneath."""
    p = [box((0, 0.2, 0), (2 * DECK_HALF, 0.1, 2.0), DARK, bevel=0.0)]
    for x in (-1, 1):
        p += [plate((x * 0.78, 0.195, 0), (0.12, 0.15, 2.0), PANEL), plate((x * 0.842, 0.2, 0), (0.012, 0.045, 1.9), TRIM, cut=0.004)]
    p += [cyl((-DECK_HALF, 0.19, z), (DECK_HALF, 0.19, z), 0.065, PANEL, 12) for z in (-0.93, 0.93)]
    p += [cyl((-0.68, 0.08, z), (0.68, 0.08, z), 0.04, DARK, 8) for z in (-0.45, 0.0, 0.45)]
    p += belt_legs([(x * 0.74, z) for x in (-1, 1) for z in (-0.8, 0.8)])
    join("belt", p)


def belt_corner(side, name):
    """A corner belt fed from its `side` (+1 the +x side) and leaving at +z: channels round the outside
    of the bend, a post at its inner corner, drums at both open ends."""
    p = [box((0, 0.2, 0), (1.56, 0.1, 1.56), DARK, bevel=0.0),
         plate((-side * 0.78, 0.195, 0.11), (0.12, 0.15, 1.78), PANEL), plate((side * 0.11, 0.195, -0.78), (1.78, 0.15, 0.12), PANEL),
         plate((-side * 0.842, 0.2, 0.11), (0.012, 0.045, 1.7), TRIM, cut=0.004), plate((side * 0.11, 0.2, -0.842), (1.7, 0.045, 0.012), TRIM, cut=0.004),
         plate((side * 0.8, 0.2, 0.8), (0.1, 0.16, 0.1), PANEL),
         cyl((-DECK_HALF, 0.19, 0.93), (DECK_HALF, 0.19, 0.93), 0.065, PANEL, 12),
         cyl((side * 0.93, 0.19, -DECK_HALF), (side * 0.93, 0.19, DECK_HALF), 0.065, PANEL, 12)]
    p += belt_legs([(-side * 0.74, -0.74), (-side * 0.74, 0.8), (side * 0.8, -0.74), (side * 0.8, 0.8)])
    join(name, p)


# An arrow on a lid pointing +z, as an (x, z) loop.
ARROW = [(-0.06, 0.12), (0.06, 0.12), (0.06, 0.34), (0.17, 0.34), (0, 0.58), (-0.17, 0.34), (-0.06, 0.34)]


def sorter(name, inward):
    """A splitter (arrows out to the front and both sides) or a merger (arrows in from the back and both
    sides): a chamfered housing on a dark plinth with a belt mouth on every face and a lamp."""
    p = [prism(cut_square(1.66, 1.66, 0.22), 0.0, 0.1, DARK), prism(cut_square(1.56, 1.56, 0.2), 0.1, 0.84, PANEL),
         prism(cut_square(1.44, 1.44, 0.18), 0.84, 0.92, DARK)]
    for q in range(4):
        p += turned([plate((0, 0.36, 0.785), (0.96, 0.4, 0.04), DARK, cut=0.01),
                     plate((0, 0.6, 0.79), (1.0, 0.05, 0.04), BAND, cut=0.008)], q)
    arrow = [(x, 0.7 - z) for x, z in ARROW] if inward else ARROW
    for q in ((2, 1, -1) if inward else (0, 1, -1)):
        p += turned([prism(arrow, 0.92, 0.95, BAND)], q)
    p.append(cyl((0.55, 0.92, -0.55), (0.55, 0.97, -0.55), 0.05, GLOW, 12))
    join(name, p)


ITEM = material("Item", (0.7, 0.7, 0.7), 0.5, 0.4)


def frustum(y0, y1, half0, half1, mat):
    """A box tapering from (x, z) half-sizes `half0` at y0 to `half1` at y1."""
    bm = bmesh.new()
    lo = [bm.verts.new(g(sx * half0[0], y0, sz * half0[1])) for sx, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    hi = [bm.verts.new(g(sx * half1[0], y1, sz * half1[1])) for sx, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    bm.faces.new(lo)
    bm.faces.new(hi)
    for i in range(4):
        bm.faces.new((lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Frustum")
    bm.to_mesh(mesh)
    bm.free()
    return chamfered(finish(link(bpy.data.objects.new("Frustum", mesh)), mat), 0.012)


def items():
    """What rides the belts, standing on y = 0 and tinted per item by the game: an ingot, a plate and a
    rough ore chunk."""
    join("item_ingot", [frustum(0.0, 0.12, (0.19, 0.09), (0.15, 0.055), ITEM)])
    join("item_plate", [plate((0, 0.025, 0), (0.36, 0.05, 0.36), ITEM, cut=0.01)])
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.16)
    o = bpy.context.active_object
    for i, v in enumerate(o.data.vertices):
        # A fixed lumpiness, so every chunk is the same rock and the export doesn't change run to run.
        v.co *= 0.8 + 0.35 * ((i * 7919) % 13) / 13.0
    v_min = min(v.co.z for v in o.data.vertices)
    for v in o.data.vertices:
        v.co.z -= v_min
        v.co.z *= 0.8
    finish(o, ITEM)
    bpy.ops.object.shade_flat()
    join("item_chunk", [o])


def cache_pack():
    """The death cache: an orange pack dropped on its back, dark straps and side pockets, a grey flap and
    a beacon mast with a lamp at its tip."""
    p = [box((0, 0.17, 0), (0.56, 0.3, 0.72), TRIM, bevel=0.06),
         box((0, 0.33, 0.12), (0.46, 0.05, 0.36), PANEL, bevel=0.02)]
    p += [box((x * 0.31, 0.14, 0.05), (0.08, 0.2, 0.36), DARK, bevel=0.025) for x in (-1, 1)]
    p += [box((x * 0.14, 0.32, -0.08), (0.06, 0.04, 0.6), DARK, bevel=0.01) for x in (-1, 1)]
    p += [cyl((0.2, 0.3, -0.3), (0.2, 0.95, -0.3), 0.014, DARK, 8), cyl((0.2, 0.95, -0.3), (0.2, 1.02, -0.3), 0.03, GLOW, 10)]
    join("cache_pack", p)


# Imported by tools/blender/refinery.py for its helpers: build and export only when run.
if __name__ == "__main__":
    belt()
    belt_corner(1, "belt_corner_r")
    belt_corner(-1, "belt_corner_l")
    sorter("splitter", False)
    sorter("merger", True)
    items()
    cache_pack()

    miner()
    smelter()
    constructor()
    assembler()
    chest()
    foundry()
    manufacturer()
    fuel_generator()
    fission_plant()
    big_chest()
    sink()
    geothermal()
    battery()
    solar_panel()
    wind_turbine()
    terminal()
    landing_pad()
    rocket()


    def lowest(name):
        """The lowest point of part `name` in its own frame (game y)."""
        return min(v.co.z for v in bpy.data.objects[name].data.vertices)


    # The game moves these parts from fixed points (game/base.gd); keep them clear of what they pass over.
    assert 2.76 + lowest("manufacturer_head") > DECK + 0.12, "the manufacturer's head would grind its work plate"
    assert 1.95 + lowest("assembler_arms") > TOP, "the assembler's claws would sweep through the housing's corner caps"
    assert 2.3 - 0.45 + lowest("constructor_press") >= DECK + 0.06, "the constructor's press would stamp through its die block"
    assert max(math.hypot(v.co.x, v.co.y) for v in bpy.data.objects["rocket"].data.vertices) < 0.85, "the rocket's feet would miss the pad's deck"

    if PREVIEW and "--only" in args:
        only = bpy.data.objects[args[args.index("--only") + 1]]
        for o in bpy.context.scene.objects:
            o.hide_render = o.type == "MESH" and o is not only
        preview(PREVIEW, [only], 2.3, camera=(2.6, -4.2, 2.6), target=(0, 0, 1.2), lens=35)
        for o in bpy.context.scene.objects:
            o.hide_render = False
    elif PREVIEW:
        names = ["miner", "smelter_m", "constructor", "assembler", "chest", "terminal", "battery", "solar_panel", "landing_pad", "rocket"]
        objs = [bpy.data.objects[n] for n in names]
        preview(PREVIEW, objs, 2.3, camera=(3.0, -17.0, 6.5), target=(0, 0, 1.2), lens=32)
    export(OUT)
