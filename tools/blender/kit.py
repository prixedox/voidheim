# Shared helpers for the build scripts: materials, the game-frame conversion, beveled boxes and
# cylinders, joining, a preview render and the glb export; and the swept-section modelling the crawler
# was built with (sections, sweeps, soft and carved finishes, horns, rays onto a surface, and wear baked
# into vertex colours).
#
# Low-poly style (docs/art-direction.md): primitives are coarse, nothing is subdivided more than once,
# and export() shades every mesh flat, so each face reads as one facet of colour.
import math

import bmesh
import bpy
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree


def material(name, color, rough, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = 3.0
    return m


def g(x, y, z):
    """A point in the game's frame (y up, z toward the player) in Blender's."""
    return (x, -z, y)


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def finish(o, mat, bevel=0.0, smooth=False):
    # Low poly: no bevels; faces stay sharp.
    bevel = 0.0
    if bevel:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bv.limit_method = "ANGLE"
        select_only(o)
        bpy.ops.object.modifier_apply(modifier="Bevel")
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    o.data.materials.append(mat)
    return o


def box(center, size, mat, rot=(0, 0, 0), bevel=0.0):
    """A box with game-frame centre and size; `rot` is Blender euler."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=g(*center), rotation=rot)
    o = bpy.context.active_object
    o.scale = (size[0], size[2], size[1])
    return finish(o, mat, bevel)


def cyl(a, b, radius, mat, verts=8, top=None, bevel=0.0):
    """A cylinder, or a cone frustum with `top` radius, from game point `a` to `b`."""
    verts = coarse(verts)
    a, b = Vector(g(*a)), Vector(g(*b))
    if top is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=(b - a).length, location=(a + b) / 2)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=top, depth=(b - a).length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return finish(o, mat, bevel)


def join(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = o.data.name = name
    return o


def preview(path, objs, spacing, camera=(2.0, -5.5, 3.0), target=(0, 0, 1.0), lens=35):
    """Renders `objs` side by side `spacing` apart to `path`, then puts them back at the origin."""
    scene = bpy.context.scene
    for i, o in enumerate(objs):
        o.location = ((i - (len(objs) - 1) / 2) * spacing, 0, 0)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.42, 0.33, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.location = camera
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in objs:
        o.location = (0, 0, 0)


def export(path):
    flatten_all()
    for o in bpy.context.scene.objects:
        o.select_set(o.type == "MESH")
    # The active colours are wear() baked for the game's shader; by default the exporter writes them second,
    # behind a blank set, and Godot reads only the first.
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_animations=False,
                              export_vertex_color="ACTIVE")
    print("wrote", path)


def coarse(n, most=10, least=5):
    """A round primitive's segment count cut to the low-poly budget."""
    return max(least, min(most, int(n)))


def flatten_all():
    """Every mesh shaded flat, with no custom split normals, so the faces read as facets."""
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        me = o.data
        if hasattr(me, "has_custom_normals") and me.has_custom_normals:
            select_only(o)
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
        for p in me.polygons:
            p.use_smooth = False
        # Blender 4.1+: smooth-by-angle is a modifier; drop it so the flat faces export as they are.
        for m in list(o.modifiers):
            if m.type == "NODES" and "Smooth" in m.name:
                o.modifiers.remove(m)


def lathe(profile, mat, steps=12, thickness=0.0):
    """A shell turned about the game's y axis from `profile` [(radius, y)], faces turned outward and,
    with `thickness`, given walls so open ends don't show through."""
    mesh = bpy.data.meshes.new("Lathe")
    mesh.from_pydata([(r, 0, y) for r, y in profile], [(i, i + 1) for i in range(len(profile) - 1)], [])
    o = link(bpy.data.objects.new("Lathe", mesh))
    screw = o.modifiers.new("Lathe", "SCREW")
    screw.steps = screw.render_steps = coarse(steps, 12, 6)
    screw.use_merge_vertices = True
    screw.use_smooth_shade = True
    select_only(o)
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    if thickness:
        solid = o.modifiers.new("Walls", "SOLIDIFY")
        solid.thickness = thickness
        bpy.ops.object.modifier_apply(modifier="Walls")
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


def rounded(n, e=2.5):
    """A loop of `n` points round a superellipse of radius 1: e=2 is a circle, higher is squarer."""
    def f(c):
        return math.copysign(abs(c) ** (2 / e), c)
    return [(f(math.cos(2 * math.pi * i / n)), f(math.sin(2 * math.pi * i / n))) for i in range(n)]


def arch(n, below, thick, e=2.2):
    """A plate's cross-section: a band `thick` deep (a fraction of the radius) over the top of a
    superellipse of radius 1, its ends `below` radians under the horizontal."""
    def f(c):
        return math.copysign(abs(c) ** (2 / e), c)
    outer = [(f(math.cos(t)), f(math.sin(t))) for t in (-below + (math.pi + 2 * below) * i / (n - 1) for i in range(n))]
    return outer + [(u * (1 - thick), v * (1 - thick)) for u, v in reversed(outer)]


# A limb's cross-section: flat faces round a ridge down its outer side (+v).
RIDGED = [(1.0, 0.0), (0.75, 0.72), (0.0, 1.12), (-0.75, 0.72), (-1.0, 0.0), (-0.75, -0.72), (0.0, -0.95), (0.75, -0.72)]


def sweep(points, section, mat, up=(0, 1, 0)):
    """A closed cage through game-frame `points` [(xyz, (su, sv))]: at each, the loop `section` [(u, v)]
    (an even number of points) scaled by (su, sv), v toward `up` and u across. Each end is closed by
    quads joining the loop's mirrored points. Finish it with soft() or carved()."""
    at = [Vector(p) for p, _s in points]
    up = Vector(up).normalized()
    bm = bmesh.new()
    rings = []
    for i, (_p, (su, sv)) in enumerate(points):
        t = (at[min(i + 1, len(at) - 1)] - at[max(i - 1, 0)]).normalized()
        v = up - up.dot(t) * t
        assert v.length > 0.01, "sweep runs along its up %s at %s: give another up" % (tuple(up), tuple(at[i]))
        v.normalize()
        u = v.cross(t)
        rings.append([bm.verts.new(g(*(at[i] + u * a * su + v * b * sv))) for a, b in section])
    n = len(section)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    for r in (rings[0], rings[-1]):
        for k in range(n // 2 - 1):
            bm.faces.new((r[k], r[k + 1], r[n - 2 - k], r[n - 1 - k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Sweep")
    bm.to_mesh(mesh)
    bm.free()
    o = link(bpy.data.objects.new("Sweep", mesh))
    o.data.materials.append(mat)
    return o


def soft(o, levels=2):
    """Rounded all over, coarsely: one subdivision at most, so it stays faceted."""
    levels = min(levels, 1)
    select_only(o)
    o.modifiers.new("Smooth", "SUBSURF").levels = levels
    bpy.ops.object.modifier_apply(modifier="Smooth")
    bpy.ops.object.shade_smooth()
    return o


def carved(o, bevel=0.012):
    """Flat facets meeting at hard edges (low poly: no bevel)."""
    select_only(o)
    return o


def surface(o, origin, toward):
    """Where a ray from game point `origin` along `toward` first meets `o`: game point and normal."""
    bpy.context.view_layer.update()
    hit, at, normal, _face = o.ray_cast(Vector(g(*origin)), Vector(g(*toward)).normalized())
    assert hit, "no surface of %s from %s toward %s" % (o.name, origin, toward)
    return Vector((at.x, at.z, -at.y)), Vector((normal.x, normal.z, -normal.y))


def torus(center, axis, radius, thick, mat):
    """A torus round game-frame `axis` at `center`."""
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=thick, major_segments=10, minor_segments=4,
                                     location=g(*center), rotation=Vector(g(*axis)).to_track_quat("Z", "Y").to_euler())
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


def horn(base, bend, tip, r, mat, end=0.45):
    """A thick curved horn from `base` through `bend` to a blunt `tip`, `end` times as thick as its base."""
    a, b, c = Vector(base), Vector(bend), Vector(tip)
    pts = [((1 - s) ** 2 * a + 2 * (1 - s) * s * b + s * s * c, r * (1.0 - (1.0 - end) * s)) for s in (0.0, 0.25, 0.5, 0.75, 1.0)]
    cap = c + (c - b).normalized() * r * end * 0.6
    # Square to the plane it bends in, so no part of it runs along its up.
    up = (b - a).cross(c - b)
    up = up if up.length > 1e-4 else (c - a).orthogonal()
    return soft(sweep([(p, (k, k)) for p, k in pts] + [(cap, (r * end * 0.3, r * end * 0.3))], rounded(10, 2.0), mat, up=up), 1)


# Directions spread evenly over a sphere, for the occlusion rays.
RAYS = [Vector((math.sqrt(1 - z * z) * math.cos(2.39996 * i), math.sqrt(1 - z * z) * math.sin(2.39996 * i), z))
        for i, z in ((i, 1 - (2 * i + 1) / 64) for i in range(64))]


def smoothstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def wear(o, reach=0.12):
    """Paints grime and scuffs into `o`'s vertex colours, which the game's surface shader reads: red is
    the light reaching a point (low in crevices and under overhangs within `reach`), green is 1 less how
    scuffed it is (convex edges, in patches)."""
    me = o.data
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
    light = []
    for v in me.vertices:
        seen = total = 0.0
        for d in RAYS:
            c = d.dot(v.normal)
            if c > 0.1:
                total += c
                seen += c if tree.ray_cast(v.co + v.normal * 0.003, d, reach)[0] is None else 0.0
        light.append(seen / total)
    # How far a point's neighbours fall below its tangent plane: 0 where flat, more over an edge.
    bend = [0.0] * len(me.vertices)
    links = [0] * len(me.vertices)
    for e in me.edges:
        a, b = e.vertices
        d = (me.vertices[b].co - me.vertices[a].co).normalized()
        bend[a] -= me.vertices[a].normal.dot(d)
        bend[b] += me.vertices[b].normal.dot(d)
        links[a] += 1
        links[b] += 1
    bend = [k / max(1, n) for k, n in zip(bend, links)]
    for _ in range(2):
        light, bend = soften(light, me.edges), soften(bend, me.edges)
    colors = me.color_attributes.new("Wear", "FLOAT_COLOR", "POINT")
    for i, v in enumerate(me.vertices):
        scuff = smoothstep(0.05, 0.16, bend[i]) * smoothstep(-0.15, 0.35, noise.noise(v.co * 5.0))
        colors.data[i].color = (0.3 + 0.7 * light[i] ** 1.4, 1.0 - scuff, 1.0, 1.0)
    me.color_attributes.active_color = colors
    return o


def soften(values, edges):
    """Each value averaged with its neighbours'."""
    total = list(values)
    count = [1] * len(values)
    for e in edges:
        a, b = e.vertices
        total[a] += values[b]
        total[b] += values[a]
        count[a] += 1
        count[b] += 1
    return [t / n for t, n in zip(total, count)]
