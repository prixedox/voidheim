# Open eyes for the generated head (art_refs/models/player.glb), whose texture paints them half shut:
# over each eye a white almond, a brown iris and its pupil clipped by the lids, a catch of light, and a
# dark lash line along the upper lid, coming down over the top of the iris, with a faint lower one —
# each a thin layer laid onto the face by rays cast at it from the front, so it follows the face's curve,
# and lifted straight toward the front, so the layers stay stacked even over the face's creases. Shared by
# pilot_scan.py and pilot.py.
import math

import bmesh
import bpy
from mathutils import Vector

# Where the eyes are on the generated head stood 1.8 m tall between its boots (as both scripts stand
# it), read off a front view: the inner corners about 1.5 cm either side of the nose. x is the pilot's
# left.
EYES = (Vector((0.0325, 0.0, 1.667)), Vector((-0.0325, 0.0, 1.667)))
WIDTH, HEIGHT = 0.0275, 0.0105
IRIS, PUPIL = 0.0048, 0.0019
FRONT = Vector((0, -1, 0))


def material(name, color, rough, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    return m


def almond(outward):
    """The eye's outline as (across, up) points in metres, inner corner round the top to the outer
    corner and back along the bottom; `outward` is +1 when +across runs toward the temple."""
    pts = []
    for j in range(25):
        u = -1 + 2 * j / 24
        pts.append((u * WIDTH / 2, HEIGHT / 2 * (1 - u * u) ** 0.6 + 0.08 * HEIGHT * u * outward))
    for j in range(23, 0, -1):
        u = -1 + 2 * j / 24
        pts.append((u * WIDTH / 2, -HEIGHT / 2 * 0.85 * (1 - u * u) ** 0.75 + 0.08 * HEIGHT * u * outward))
    return pts


def inside(p, poly):
    """Whether point `p` lies inside polygon `poly` (even-odd rule)."""
    x, y = p
    hit = False
    for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
        if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
            hit = not hit
    return hit


def disc(centre, radius, outline):
    """A circle's outline about `centre`, cut back to stay inside `outline`."""
    pts = []
    for j in range(24):
        a = 2 * math.pi * j / 24
        r = 0.0
        while r < radius and inside((centre[0] + (r + 0.0002) * math.cos(a), centre[1] + (r + 0.0002) * math.sin(a)), outline):
            r += 0.0002
        pts.append((centre[0] + r * math.cos(a), centre[1] + r * math.sin(a)))
    return pts


def layer(head, eye, outline, lift, mat, name):
    """A fan over `outline` (around its centroid), laid onto `head` about `eye` and lifted `lift` off it."""
    cx = sum(p[0] for p in outline) / len(outline)
    cy = sum(p[1] for p in outline) / len(outline)
    rings = 4
    bm = bmesh.new()

    def onto(across, up):
        at = Vector((eye.x + across, -1.0, eye.z + up))
        hit, where, normal, _face = head.ray_cast(at, Vector((0, 1, 0)))
        assert hit, "%s: nothing of %s in front of %s" % (name, head.name, tuple(at))
        return bm.verts.new(where + FRONT * lift)

    middle = onto(cx, cy)
    grid = [[onto(cx + (x - cx) * k / rings, cy + (y - cy) * k / rings) for x, y in outline] for k in range(1, rings + 1)]
    n = len(outline)
    for j in range(n):
        bm.faces.new((middle, grid[0][j], grid[0][(j + 1) % n]))
    for r0, r1 in zip(grid, grid[1:]):
        for j in range(n):
            bm.faces.new((r0[j], r1[j], r1[(j + 1) % n], r0[(j + 1) % n]))
    return finish(bm, mat, name)


def strip(head, eye, edge, low, high, lift, mat, name):
    """A band along the points of `edge`, from `low(i)` to `high(i)` off each, laid onto `head` about `eye`."""
    bm = bmesh.new()
    rows = []
    for i, (x, y) in enumerate(edge):
        row = []
        for up in (y + low(i), y + high(i)):
            at = Vector((eye.x + x, -1.0, eye.z + up))
            hit, where, normal, _face = head.ray_cast(at, Vector((0, 1, 0)))
            assert hit, "%s: nothing of %s in front of %s" % (name, head.name, tuple(at))
            row.append(bm.verts.new(where + FRONT * lift))
        rows.append(row)
    for (a0, a1), (b0, b1) in zip(rows, rows[1:]):
        bm.faces.new((a0, b0, b1, a1))
    return finish(bm, mat, name)


def finish(bm, mat, name):
    # Every face turned toward the front (-y), the way it is seen, and smooth.
    for f in bm.faces:
        f.smooth = True
        f.normal_update()
        if f.normal.y > 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat)
    return o


def open_eyes(head):
    """The eye layers laid onto `head` (a mesh object in the build frame), as new objects."""
    bpy.context.view_layer.update()
    white = material("EyeWhite", (0.5, 0.45, 0.4), 0.35)
    iris = material("Iris", (0.085, 0.042, 0.018), 0.3)
    pupil = material("Pupil", (0.004, 0.004, 0.004), 0.2)
    glint = material("Glint", (1.0, 1.0, 1.0), 0.1, emit=0.6)
    lash = material("Lash", (0.022, 0.014, 0.01), 0.8)
    lid = material("Lid", (0.16, 0.075, 0.055), 0.7)
    parts = []
    for eye in EYES:
        outward = 1 if eye.x > 0 else -1
        outline = almond(outward)
        look = (0.0, 0.0006)
        parts.append(layer(head, eye, outline, 0.0008, white, "EyeWhite"))
        parts.append(layer(head, eye, disc(look, IRIS, outline), 0.0013, iris, "Iris"))
        parts.append(layer(head, eye, disc(look, PUPIL, outline), 0.0017, pupil, "Pupil"))
        parts.append(layer(head, eye, disc((look[0] - 0.0015, look[1] + 0.0016), 0.0008, outline), 0.002, glint, "Glint"))
        # The lash line runs on a little past the outer corner, thickest over the middle of the eye.
        corner = outline[24] if outward > 0 else outline[0]
        top = sorted(outline[:25] + [(outward * WIDTH / 2 * 1.12, corner[1] + 0.0006)], key=lambda p: p[0])
        parts.append(strip(head, eye, top, lambda i, n=len(top): -0.0004 - 0.0011 * math.sin(math.pi * i / (n - 1)),
                           lambda i, n=len(top): 0.0006 + 0.0005 * math.sin(math.pi * i / (n - 1)),
                           0.0021, lash, "Lash"))
        bottom = sorted(outline[25:], key=lambda p: p[0])
        parts.append(strip(head, eye, bottom, lambda i: -0.0006, lambda i: 0.0002, 0.0019, lid, "Lid"))
    return parts
