# Paints the concept render back onto the generated pilot's head. TRELLIS.2 rebuilds
# art_refs/concepts/player.jpeg well, suit and all, but its texture is a soft copy of the image: the face
# blurs and the eyes come out shut. So: find the camera the image was taken from, by fitting the model's
# silhouette to the figure in it; project the image onto the head and hair wherever that camera saw them
# squarely, warped so its eyes, nose, mouth, chin and ear land on the model's; and fill the side of the
# face the camera barely saw from its mirror image. The suit keeps the generated texture (painted over, its
# screens and trim would sit a little off the model's). Shared by pilot_scan.py and pilot.py.
import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = __file__.rsplit("/tools/", 1)[0]
CONCEPT = ROOT + "/art_refs/concepts/player.jpeg"
# The concept's flat background.
BACKGROUND = 189 / 255
# Face landmarks: on the model (metres, as the pilot stands) and in the image (pixels from its top left)
# — eyes, nose tip, mouth corners, chin, the left ear.
MARKS = [((-0.0317, -0.0874, 1.6626), (478, 107)), ((0.0316, -0.0867, 1.6624), (515, 106)),
         ((0.0037, -0.1161, 1.62), (493, 129)), ((-0.0246, -0.0905, 1.5956), (481, 148)),
         ((0.0299, -0.0823, 1.593), (514, 148)), ((0.0067, -0.094, 1.5513), (498, 172)),
         ((0.0817, 0.0265, 1.6556), (560, 120))]
# Above this the model is head (metres, as the pilot stands).
HEAD = 1.57


def on_head(co):
    """How surely `co` is head or hair rather than the collar round it: 1 above it, fading in at its top."""
    r = math.hypot(co.x, co.y)
    return smoothstep(1.555, 1.585, co.z) * (1.0 if r < 0.13 or co.z > 1.62 and r < 0.16 else 0.0)


def smoothstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def figure(px):
    """The figure in the image: everything but the background joined to its border."""
    h, w = px.shape[:2]
    solid = np.abs(px[:, :, :3] - BACKGROUND).max(axis=2) > 0.07
    bg = np.zeros((h, w), bool)
    bg[0, :] = bg[-1, :] = bg[:, 0] = bg[:, -1] = True
    bg &= ~solid
    while True:
        grown = (bg | np.roll(bg, 1, 0) | np.roll(bg, -1, 0) | np.roll(bg, 1, 1) | np.roll(bg, -1, 1)) & ~solid
        if (grown == bg).all():
            return ~bg
        bg = grown


def look(az, el, dist, tx, tz):
    """A camera `dist` from (tx, 0, tz), `az` degrees round toward +x from the front and `el` up."""
    t = np.array([tx, 0.0, tz])
    a, e = math.radians(az), math.radians(el)
    c = t + dist * np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)])
    fwd = (t - c) / np.linalg.norm(t - c)
    right = np.cross(fwd, [0, 0, 1.0])
    right /= np.linalg.norm(right)
    return c, fwd, right, np.cross(right, fwd)


def fit_camera(points, mask):
    """The camera (location, forward, field of view in degrees) whose view of `points` best covers
    `mask` (the figure, a square boolean image, top row first): a coarse search, then refined."""
    g = mask.shape[0]

    def overlap(p):
        c, fwd, right, up = look(*p[:5])
        f = (g / 2) / math.tan(math.radians(p[5]) / 2)
        d = points - c
        z = d @ fwd
        u = (g / 2 + f * (d @ right) / z).astype(int)
        v = (g / 2 - f * (d @ up) / z).astype(int)
        ok = (u >= 0) & (u < g) & (v >= 0) & (v < g) & (z > 0)
        s = np.zeros((g, g), bool)
        s[v[ok], u[ok]] = True
        s |= np.roll(s, 1, 0) | np.roll(s, -1, 0) | np.roll(s, 1, 1) | np.roll(s, -1, 1)
        return (s & mask).sum() / max(1, (s | mask).sum())

    best = max(((az, el, 1.05 / math.tan(math.radians(fov) / 2), 0.0, tz, fov)
                for az in range(-70, 71, 10) for el in range(-10, 41, 10) for fov in (12, 20, 30, 40) for tz in (0.85, 0.95)),
               key=overlap)
    best, score = list(best), overlap(best)
    steps = [4.0, 4.0, 0.3, 0.05, 0.05, 4.0]
    while max(steps[:2]) > 0.05:
        moved = False
        for i in range(6):
            for sign in (1, -1):
                q = list(best)
                q[i] += sign * steps[i]
                if q[5] > 5 and q[2] > 0.5 and overlap(q) > score:
                    best, score, moved = q, overlap(q), True
        if not moved:
            steps = [s * 0.6 for s in steps]
    assert score > 0.85, "the model's silhouette covers only %.2f of the concept's figure: is it the same pilot?" % score
    c, fwd, _right, _up = look(*best[:5])
    return Vector(c), Vector(fwd), best[5]


def face_warp(pixel):
    """Where in the image a point the model shows at pixel p should sample: a thin-plate spline taking
    the model's landmarks (seen through `pixel`) to the image's, over the face and fading out by the
    collar."""
    src = np.array([pixel(Vector(m)) for m, _t in MARKS], float)
    dst = np.array([t for _m, t in MARKS], float)

    def kernel(r2):
        return np.where(r2 > 0, r2 * np.log(np.maximum(r2, 1e-12)), 0.0)

    n = len(src)
    a = np.zeros((n + 3, n + 3))
    a[:n, :n] = kernel(((src[:, None] - src[None]) ** 2).sum(-1)) + np.eye(n)
    a[:n, n:] = np.hstack([np.ones((n, 1)), src])
    a[n:, :n] = a[:n, n:].T
    sol = np.linalg.solve(a, np.vstack([dst, np.zeros((3, 2))]))
    centre = src.mean(axis=0)

    def warp(p):
        r = np.linalg.norm(p - centre)
        if r > 95:
            return p
        q = sol[n] + p @ sol[n + 1:] + kernel(((p[None] - src) ** 2).sum(-1)) @ sol[:n]
        return p + min(1.0, (95 - r) / 35) * (q - p)

    return warp


def paint_concept(body):
    """Paints the concept render onto `body` (the generated pilot as it stands, one mesh) and makes
    its colour texture the painted one."""
    me = body.data
    img = bpy.data.images.load(CONCEPT)
    w, h = img.size
    px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[::-1]
    fig = figure(px)
    g = 256
    # Face centres as well as vertices, so a thinned model still shows a solid silhouette.
    points = np.array([v.co for v in me.vertices] + [p.center for p in me.polygons])
    c, fwd, fov = fit_camera(points, fig.reshape(g, h // g, g, w // g).mean(axis=(1, 3)) > 0.5)
    print("concept camera at %s looking %s, %.1f degrees wide" % (tuple(round(a, 3) for a in c), tuple(round(a, 3) for a in fwd), fov))
    # Sample only well inside the figure, so no background creeps in along its edge.
    inside = fig.copy()
    for _ in range(4):
        inside &= np.roll(inside, 1, 0) & np.roll(inside, -1, 0) & np.roll(inside, 1, 1) & np.roll(inside, -1, 1)
    right = fwd.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(fwd)
    f = (w / 2) / math.tan(math.radians(fov) / 2)

    def pixel(co):
        d = co - c
        z = d.dot(fwd)
        return np.array([w / 2 + f * d.dot(right) / z, h / 2 - f * d.dot(up) / z])

    def inside_at(p):
        x, y = int(p[0]), int(p[1])
        return 0 <= x < w and 0 <= y < h and bool(inside[y, x])

    def warm(p):
        """How surely the image there is skin or hair (warm), not the grey collar, plates or background."""
        x, y = min(w - 1, max(0, int(p[0]))), min(h - 1, max(0, int(p[1])))
        return smoothstep(0.035, 0.05, px[y, x, 0] - px[y, x, 2])

    # Which of the model's points are skin or hair, by its own texture.
    base = next(n for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.outputs["Color"].links
                and n.outputs["Color"].links[0].to_socket.name == "Base Color")
    tw, th = base.image.size
    own = np.array(base.image.pixels[:], np.float32).reshape(th, tw, 4)
    texel = {}
    for loop in me.loops:
        u, v_ = me.uv_layers[0].data[loop.index].uv
        texel.setdefault(loop.vertex_index, own[min(th - 1, max(0, int(v_ * th))), min(tw - 1, max(0, int(u * tw)))])

    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
    warp = face_warp(pixel)
    direct, mirror, direct_px, mirror_px = [], [], [], []
    for v in me.vertices:
        p = pixel(v.co)
        to_cam = c - v.co
        hit = tree.ray_cast(c, -to_cam.normalized(), to_cam.length + 0.01)[0]
        seen = hit is not None and (hit - v.co).length < 0.004 and inside_at(p)
        weight = smoothstep(0.12, 0.45, v.normal.dot(to_cam.normalized())) * on_head(v.co) if seen else 0.0
        p = warp(p)
        # (A loose vertex in no face has no texel: not skin.)
        tone = texel.get(v.index, (0.0, 0.0, 0.0))
        skin = tone[0] - tone[2] > 0.05
        q, mweight = p, 0.0
        if skin:
            # Skin and hair take only skin or hair from the image, never the collar beside them.
            weight *= warm(p)
            if v.co.z > HEAD:
                # The far side of the face from its mirror image, which the camera saw better.
                mco = Vector((-v.co.x, v.co.y, v.co.z))
                q = pixel(mco)
                if inside_at(q):
                    q = warp(q)
                    facing = Vector((-v.normal.x, v.normal.y, v.normal.z)).dot((c - mco).normalized())
                    mweight = smoothstep(-0.05, 0.25, facing) * min(1.0, (v.co.z - HEAD) / 0.03) * warm(q)
        direct.append(weight)
        mirror.append(mweight)
        direct_px.append(p)
        mirror_px.append(q)
    # Softened over the surface, so the paint fades in rather than starting at an edge.
    links = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        links[a].append(b)
        links[b].append(a)
    for _ in range(3):
        direct = [(s + sum(direct[j] for j in l)) / (1 + len(l)) for s, l in zip(direct, links)]
        mirror = [(s + sum(mirror[j] for j in l)) / (1 + len(l)) for s, l in zip(mirror, links)]

    for name, where, weights in (("Concept", direct_px, direct), ("Mirror", mirror_px, mirror)):
        layer = me.uv_layers.new(name=name)
        for loop in me.loops:
            p = where[loop.vertex_index]
            layer.data[loop.index].uv = (p[0] / w, 1 - p[1] / h)
        # Weights by another name: a mesh's UV maps are attributes too, and names must not clash.
        attr = me.color_attributes.new(name + "Weight", "FLOAT_COLOR", "POINT")
        for i, s in enumerate(weights):
            attr.data[i].color = (s, s, s, 1.0)
    me.uv_layers.active = me.uv_layers[0]
    me.uv_layers[0].active_render = True

    # Bake the generated texture, the mirrored paint over it and the direct paint over that.
    nt = me.materials[0].node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    shading = out.inputs["Surface"].links[0].from_socket
    made = []
    colour = base.outputs["Color"]
    for name in ("Mirror", "Concept"):
        uv = nt.nodes.new("ShaderNodeUVMap")
        uv.uv_map = name
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.extension = "EXTEND"
        nt.links.new(uv.outputs["UV"], tex.inputs["Vector"])
        weight = nt.nodes.new("ShaderNodeVertexColor")
        weight.layer_name = name + "Weight"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(weight.outputs["Color"], mix.inputs[0])
        nt.links.new(colour, mix.inputs[6])
        nt.links.new(tex.outputs["Color"], mix.inputs[7])
        colour = mix.outputs[2]
        made += [uv, tex, weight, mix]
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(colour, emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    painted = bpy.data.images.new("Painted", *base.image.size)
    target = nt.nodes.new("ShaderNodeTexImage")
    target.image = painted
    nt.nodes.active = target
    made += [emit, target]
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    for o in scene.objects:
        o.select_set(o == body)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.bake(type="EMIT", margin=6, use_clear=True)
    painted.pack()
    nt.links.new(shading, out.inputs["Surface"])
    base.image = painted
    for n in made:
        nt.nodes.remove(n)
    for name in ("Concept", "Mirror"):
        me.uv_layers.remove(me.uv_layers[name])
        me.color_attributes.remove(me.color_attributes[name + "Weight"])
    print("painted the concept render onto %d of %d vertices" % (sum(1 for s in direct if s > 0.5), len(direct)))
