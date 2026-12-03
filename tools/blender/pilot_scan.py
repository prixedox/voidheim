# Builds the pilot from a generated 3D model (art_refs/models/player.glb: TRELLIS.2 run on
# art_refs/concepts/player.jpeg). Stands it 1.8 m tall facing -y with its feet on the origin, paints the
# concept render back onto its texture (pilot_paint.py), thins it to
# a game budget, splits its light panels into the "Shell" material the game recolours per suit, fits a
# rig to its joints, weights it, moves it onto the shared engine's skeleton (pilot_engine.py) and exports
# godot/art/pilot_body.glb. The engine's BodyMesh animates it in the game.
# Run: blender -b -P tools/blender/pilot_scan.py -- [--preview out_dir]
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
from pilot_anim import SIDES, make_rig, preview, select_only  # noqa: E402
from pilot_engine import to_engine  # noqa: E402
from pilot_paint import paint_concept  # noqa: E402

ROOT = __file__.rsplit("/tools/", 1)[0]
SOURCE = ROOT + "/art_refs/models/player.glb"
OUT = ROOT + "/godot/art/pilot_body.glb"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = args[args.index("--preview") + 1] if "--preview" in args else None

HEIGHT = 1.8
TRIANGLES = 40000
# Low-poly style (docs/art-direction.md): painted at TRIANGLES, then thinned to a few thousand faces,
# each one flat colour.
LOW_TRIANGLES = 14000
COLOURS = 10

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SOURCE)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
assert len(meshes) == 1, "%s: expected one mesh, found %d" % (SOURCE, len(meshes))
body = meshes[0]
world = body.matrix_world.copy()
body.parent = None
body.matrix_world = world
select_only(body)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in [o for o in bpy.context.scene.objects if o != body]:
    bpy.data.objects.remove(o)
body.name = body.data.name = "Pilot"

# Standing on the origin, centred between the boots (the backpack would pull the bounding box back).
bm = bmesh.new()
bm.from_mesh(body.data)
lo = Vector((min(v.co.x for v in bm.verts), min(v.co.y for v in bm.verts), min(v.co.z for v in bm.verts)))
hi = Vector((max(v.co.x for v in bm.verts), max(v.co.y for v in bm.verts), max(v.co.z for v in bm.verts)))
scale = HEIGHT / (hi.z - lo.z)
boots = [v.co for v in bm.verts if (v.co.z - lo.z) * scale < 0.3]
foot = Vector(((lo.x + hi.x) / 2, (min(c.y for c in boots) + max(c.y for c in boots)) / 2, lo.z))
for v in bm.verts:
    v.co = (v.co - foot) * scale
# Generated meshes can be split at texture seams; welded, they are one surface heat weighting can solve.
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
bm.to_mesh(body.data)
bm.free()

# A game budget of triangles.
dec = body.modifiers.new("Thin", "DECIMATE")
dec.ratio = min(1.0, TRIANGLES / sum(len(p.vertices) - 2 for p in body.data.polygons))
select_only(body)
bpy.ops.object.modifier_apply(modifier="Thin")
bpy.ops.object.shade_smooth()

# Its texture is a soft copy of the concept render (the eyes come out shut): the render itself is painted
# back on wherever it saw the surface — onto the thinned model, so the paint fits the faces the game draws.
paint_concept(body)

# The light, unsaturated parts of the texture are the suit's panels: they get their own "Shell" copy of
# the material, which the game tints by the suit worn.
suit = body.data.materials[0]
suit.name = "Suit"
tex = next(n for n in suit.node_tree.nodes if n.type == "TEX_IMAGE" and n.outputs["Color"].links
           and n.outputs["Color"].links[0].to_socket.name == "Base Color")
img = tex.image
w, h = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
shell = suit.copy()
shell.name = "Shell"
body.data.materials.append(shell)
uv = body.data.uv_layers.active.data
for f in body.data.polygons:
    u = sum(uv[i].uv.x for i in f.loop_indices) / f.loop_total
    v = sum(uv[i].uv.y for i in f.loop_indices) / f.loop_total
    r, g, b, _a = px[min(h - 1, int(v * h)) % h, min(w - 1, int(u * w)) % w]
    bright, sat = max(r, g, b), max(r, g, b) - min(r, g, b)
    f.material_index = 1 if bright > 0.5 and sat < 0.12 else 0


def flat_colours(o, pixels, uv_layer, k):
    """Each face of `o` painted one colour into a face-corner colour attribute: the texture under its
    centre, snapped to `k` colours (k-means), so the suit reads as flat facets of a small palette."""
    hh, ww = pixels.shape[:2]
    cols = []
    for f in o.data.polygons:
        u = sum(uv_layer[i].uv.x for i in f.loop_indices) / f.loop_total
        v = sum(uv_layer[i].uv.y for i in f.loop_indices) / f.loop_total
        cols.append(pixels[min(hh - 1, int(v * hh)) % hh, min(ww - 1, int(u * ww)) % ww, :3])
    cols = np.array(cols, dtype=np.float32)
    rng = np.random.default_rng(7)
    centres = cols[rng.choice(len(cols), k, replace=False)]
    for _ in range(20):
        nearest = np.argmin(((cols[:, None, :] - centres[None, :, :]) ** 2).sum(-1), axis=1)
        for c in range(k):
            if (nearest == c).any():
                centres[c] = cols[nearest == c].mean(0)
    attr = o.data.color_attributes.new("Facets", "BYTE_COLOR", "CORNER")
    for f, c in zip(o.data.polygons, nearest):
        r, g_, b = centres[c]
        for i in f.loop_indices:
            attr.data[i].color = (r, g_, b, 1.0)
        f.use_smooth = False
    o.data.color_attributes.active_color = attr
    # Both materials take their colour from the facets instead of the texture (the game still tints Shell).
    for m in [m for m in o.data.materials if m.name not in ("Visor", "Stripe")]:
        nodes, links = m.node_tree.nodes, m.node_tree.links
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        for n in [n for n in nodes if n.type == "TEX_IMAGE"]:
            nodes.remove(n)
        ca = nodes.new("ShaderNodeVertexColor")
        ca.layer_name = "Facets"
        links.new(ca.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.85
        bsdf.inputs["Metallic"].default_value = 0.0



# v13 Y4: the pilot carries the game's strongest accents so it reads first in every frame: a mint visor
# band across the front of the helmet (lit, the colour of air) and orange rings round the upper arms and
# thighs. They are parts of their own, fitted just outside the body and bound whole to one bone each, so
# they keep clean edges through the low-poly thinning and move with the limb. Saturated enough that the
# breath pass's grey leaves them be; the game sets their colours from PilotLook (godot/sim/pilot_look.gd),
# and the suit never tints them.
VISOR = (0.15, 1.0, 0.68)
STRIPE = (1.0, 0.36, 0.06)
# The visor band's height on the helmet (m) and how far round the front it reaches either side (rad).
VISOR_Z = (1.63, 1.7)
VISOR_SPAN = 1.1
# Where along shoulder to elbow and hip to knee the rings sit, and how tall they are (m).
ARM_AT, LEG_AT, RING = 0.5, 0.55, 0.06


def _accent_material(name, colour, glow):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = colour + (1,)
    bsdf.inputs["Roughness"].default_value = 0.35 if glow else 0.7
    if glow:
        bsdf.inputs["Emission Color"].default_value = colour + (1,)
        bsdf.inputs["Emission Strength"].default_value = glow
    return m


def _band(name, points, bone, material, solid=True):
    """A flat-shaded strip through `points` (pairs of bottom, top corners), closed round if `solid`,
    bound whole to `bone`."""
    me = bpy.data.meshes.new(name)
    verts = [c for pair in points for c in pair]
    n = len(points)
    faces = [(2 * i, 2 * ((i + 1) % n), 2 * ((i + 1) % n) + 1, 2 * i + 1) for i in range(n if solid else n - 1)]
    me.from_pydata(verts, [], faces)
    me.materials.append(material)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    g = o.vertex_groups.new(name=bone)
    g.add(range(len(verts)), 1.0, "REPLACE")
    for f in me.polygons:
        f.use_smooth = False
    return o


def _reach(verts, centre, along, sides, limit):
    """For each of `sides` directions round the axis `along` through `centre`, the body's furthest surface
    there (m), from the vertices near that cross-section and within `limit` of the axis (so a thigh's ring
    doesn't take in the other leg or the belt)."""
    a = along.normalized()
    x = a.cross(Vector((0, 0, 1)) if abs(a.z) < 0.9 else Vector((1, 0, 0))).normalized()
    y = a.cross(x)
    out = [0.03] * sides
    for v in verts:
        d = v - centre
        if abs(d.dot(a)) > RING:
            continue
        px_, py_ = d.dot(x), d.dot(y)
        r = (px_ * px_ + py_ * py_) ** 0.5
        if r > limit:
            continue
        k = int(((np.arctan2(py_, px_) / (2 * np.pi)) % 1.0) * sides) % sides
        out[k] = max(out[k], r)
    return x, y, out


def pilot_accents(o):
    visor = _accent_material("Visor", VISOR, 1.5)
    stripe = _accent_material("Stripe", STRIPE, 0.0)
    verts = [v.co.copy() for v in o.data.vertices]
    parts = []
    # The visor: round the front of the head, a little out from its surface in each direction.
    head = [v for v in verts if VISOR_Z[0] - 0.03 < v.z < VISOR_Z[1] + 0.03 and abs(v.x) < 0.2 and abs(v.y) < 0.2]
    pts = []
    steps = 8
    for i in range(steps + 1):
        ang = -VISOR_SPAN + 2 * VISOR_SPAN * i / steps
        d = Vector((np.sin(ang), -np.cos(ang), 0))
        r = max([v.x * d.x + v.y * d.y for v in head
                 if (Vector((v.x, v.y, 0)).normalized() - d).length < 0.5] + [0.08]) + 0.012
        pts.append((Vector((d.x * r, d.y * r, VISOR_Z[0])), Vector((d.x * r, d.y * r, VISOR_Z[1]))))
    parts.append(_band("Visor", pts, "Head", visor, solid=False))
    for _x, s_ in SIDES:
        for bone, a, b, at, limit in (("UpperArm." + s_, J["shoulder." + s_], J["elbow." + s_], ARM_AT, 0.1),
                                      ("UpperLeg." + s_, J["thigh." + s_], J["knee." + s_], LEG_AT, 0.12)):
            a, b = Vector(a), Vector(b)
            centre = a.lerp(b, at)
            sides = 8
            ax, ay, reach = _reach(verts, centre, b - a, sides, limit)
            half = (b - a).normalized() * RING / 2
            pts = []
            for k in range(sides):
                ang = (k + 0.5) / sides * 2 * np.pi
                r = reach[k] + 0.012
                p = centre + (ax * np.cos(ang) + ay * np.sin(ang)) * r
                pts.append((p - half, p + half))
            parts.append(_band("Stripe." + s_, pts, bone, stripe))
    select_only(o)
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()
    print("pilot accents: %d parts" % len(parts))


# Joints read off orthographic renders of the standing model: arms held out about 35 degrees and a
# little forward, legs apart.
J = {"hips": (0, 0.0, 0.93), "spine": (0, 0.0, 1.1), "chest": (0, 0.0, 1.3), "neck": (0, 0.03, 1.53),
     "head": (0, 0.0, 1.62), "head_top": (0, 0.0, 1.8)}
for x, s in SIDES:
    J.update({"shoulder." + s: (0.24 * x, 0.02, 1.4), "elbow." + s: (0.4 * x, -0.02, 1.17),
              "wrist." + s: (0.53 * x, -0.1, 0.98), "hand." + s: (0.58 * x, -0.12, 0.85),
              "thigh." + s: (0.1 * x, 0.0, 0.88), "knee." + s: (0.15 * x, -0.02, 0.52),
              "ankle." + s: (0.16 * x, 0.05, 0.1), "toe." + s: (0.16 * x, -0.15, 0.03)})
rig = make_rig(J)


# Weights from the bones' heat, solved on a watertight voxel copy of the body (heat weighting fails on
# the generated surface itself), then copied onto the body from the nearest point of that copy.
proxy = body.copy()
proxy.data = body.data.copy()
bpy.context.scene.collection.objects.link(proxy)
remesh = proxy.modifiers.new("Voxel", "REMESH")
remesh.mode = "VOXEL"
remesh.voxel_size = 0.015
select_only(proxy)
bpy.ops.object.modifier_apply(modifier="Voxel")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
unweighted = sum(1 for v in proxy.data.vertices if not any(e.weight > 0 for e in v.groups))
assert unweighted == 0, "%d of %d voxel-copy vertices got no bone weights" % (unweighted, len(proxy.data.vertices))
select_only(body)
copy = body.modifiers.new("Weights", "DATA_TRANSFER")
copy.object = proxy
copy.use_vert_data = True
copy.data_types_verts = {"VGROUP_WEIGHTS"}
copy.vert_mapping = "POLYINTERP_NEAREST"
copy.layers_vgroup_select_src = "ALL"
copy.layers_vgroup_select_dst = "NAME"
bpy.ops.object.datalayout_transfer(modifier=copy.name)
bpy.ops.object.modifier_apply(modifier=copy.name)
bpy.data.objects.remove(proxy)
unweighted = sum(1 for v in body.data.vertices if not any(e.weight > 0 for e in v.groups))
assert unweighted == 0, "%d of %d body vertices got no bone weights" % (unweighted, len(body.data.vertices))
# Thinned to the low-poly budget now that it is weighted (the weights solve on the full model), then
# painted in flat facets.
dec = body.modifiers.new("Low", "DECIMATE")
dec.ratio = min(1.0, LOW_TRIANGLES / sum(len(p.vertices) - 2 for p in body.data.polygons))
select_only(body)
bpy.ops.object.modifier_apply(modifier="Low")
flat_colours(body, px, body.data.uv_layers.active.data, COLOURS)
pilot_accents(body)
arm = body.modifiers.new("Rig", "ARMATURE")
arm.object = rig
body.parent = rig

if PREVIEW:
    floor = bpy.data.materials.new("Floor")
    floor.diffuse_color = (0.35, 0.33, 0.32, 1)
    preview(PREVIEW, floor)
to_engine(rig, body, OUT)
