## How each resource node looks: a lumpy low-poly rock (one mesh per kind, shared by all its nodes) in
## the kind's colour, with crystals or ice where they belong. Built from our own noise, no imported art.
class_name NodeLook
extends RefCounted

const COLORS := {
	"rock": Color(0.36, 0.35, 0.37),
	"iron": Color(0.45, 0.32, 0.26),
	"ice": Color(0.72, 0.86, 0.95),
	"copper": Color(0.42, 0.5, 0.42),
	"sulphur": Color(0.85, 0.78, 0.3),
	"silica": Color(0.82, 0.76, 0.62),
	"meteor": Color(0.16, 0.15, 0.17),
	"cobalt": Color(0.25, 0.32, 0.6),
	"crystal": Color(0.75, 0.9, 1.0),
	"uranium": Color(0.45, 0.9, 0.35),
	"aluminium": Color(0.75, 0.55, 0.45),
	"deuterium": Color(0.55, 0.75, 0.95),
}


## A unit-sized lumpy rock: a sphere pushed in and out by noise, flattened at the base, flat-shaded.
static func mesh(kind: String) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.6
	sphere.height = 1.0 if kind != "silica" else 0.6
	sphere.radial_segments = 14
	sphere.rings = 8
	var noise := FastNoiseLite.new()
	noise.seed = hash(kind)
	noise.frequency = 1.6
	# A second, sharper layer breaks the outline into ledges and chips.
	var chips := FastNoiseLite.new()
	chips.seed = hash(kind) + 3
	chips.frequency = 4.5
	chips.noise_type = FastNoiseLite.TYPE_CELLULAR
	var crystals := kind in ["crystal", "ice", "cobalt", "uranium", "deuterium"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for idx in indices:
		var v := verts[idx]
		var push := 1.0 + noise.get_noise_3dv(v * 1.0) * (0.3 if not crystals else 0.12) + chips.get_noise_3dv(v) * (0.12 if not crystals else 0.05)
		v *= push
		v.y = maxf(v.y, -0.05) + 0.35
		st.add_vertex(v)
	st.generate_normals()
	var out := st.commit()
	# Ore shows in its crystals; the rock around it stays rock.
	var host := "rock" if kind in ["iron", "copper"] else kind
	out.surface_set_material(0, material(host))
	# Crystals and ice grow prisms out of the top.
	if crystals or kind == "iron" or kind == "copper":
		var prism := SurfaceTool.new()
		prism.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(kind) + 1
		for i in (5 if crystals else 3):
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = rng.randf_range(0.08, 0.16) * (1.6 if crystals else 1.0)
			c.height = rng.randf_range(0.4, 0.9) * (1.5 if crystals else 0.7)
			c.radial_segments = 5
			c.rings = 1
			var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), Vector3(rng.randf_range(-0.3, 0.3), 0.7 + c.height * 0.3, rng.randf_range(-0.3, 0.3)))
			prism.append_from(c, 0, t)
		prism.generate_normals()
		prism.commit(out)
		out.surface_set_material(1, material(kind))
	return out


static func material(kind: String) -> Material:
	# Stone is cracked and lumpy; crystals and ice keep their smooth, lit look.
	if not kind in ["ice", "crystal", "cobalt", "uranium", "deuterium"]:
		return Surface.material(Surface.Pattern.ROCK, COLORS[kind], 0.85, 0.5 if kind == "meteor" else 0.0, 1.2)
	# Crystal: glassy and a little see-through, light catching its edges, a faint glow from inside.
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(COLORS[kind], 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.roughness = 0.12
	m.metallic = 0.2
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.rim_enabled = true
	m.rim = 0.5
	m.rim_tint = 0.8
	if kind in ["crystal", "cobalt", "uranium"]:
		m.emission_enabled = true
		m.emission = COLORS[kind]
		m.emission_energy_multiplier = 0.15
	return m
