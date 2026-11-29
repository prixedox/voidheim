## How each resource node looks: a modelled rock (one mesh per kind, shared by all its nodes) — a boulder,
## an outcrop veined with ore, a crystal cluster or a sand mound — in the kind's colours.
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
	"titanium": Color(0.5, 0.52, 0.55),
	"resin": Color(0.95, 0.55, 0.12),
	"fungus": Color(0.55, 0.35, 0.6),
	"nickel": Color(0.4, 0.4, 0.38),
	"iridium": Color(0.22, 0.24, 0.28),
	"helium": Color(0.8, 0.92, 0.88),
}


## Which of art/rocks.glb's shapes (tools/blender/rocks.py) each kind is.
const SHAPES := {
	"rock": "boulder", "meteor": "boulder", "silica": "mound",
	"iron": "outcrop", "copper": "outcrop", "aluminium": "outcrop", "sulphur": "outcrop",
	"ice": "cluster", "deuterium": "cluster", "crystal": "cluster", "cobalt": "cluster", "uranium": "cluster",
	"titanium": "outcrop", "resin": "cluster", "fungus": "mound",
	"nickel": "outcrop", "iridium": "cluster", "helium": "cluster",
}
## The ore showing in an outcrop's veins and nuggets, brighter than the kind's own colour so it reads.
const VEINS := {
	"iron": Color(0.7, 0.32, 0.12),
	"copper": Color(0.25, 0.62, 0.48),
	"aluminium": Color(0.8, 0.46, 0.32),
	"sulphur": Color(0.92, 0.8, 0.22),
	"titanium": Color(0.82, 0.85, 0.9),
	"nickel": Color(0.75, 0.72, 0.6),
}

static var _shapes := {}


## A kind's rock: its shape from art/rocks.glb, unit-sized about its foot, painted by material slot — the
## stone in the kind's colour (plain rock round ore and most crystals; ice through and through), veins in
## the ore's, crystals glassy.
static func mesh(kind: String) -> Mesh:
	if _shapes.is_empty():
		var scene := (load("res://art/rocks.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_shapes[String(mi.name)] = mi.mesh
		scene.free()
	assert(SHAPES.has(kind), "no rock shape for node kind %s" % kind)
	var shape: Mesh = _shapes[SHAPES[kind]]
	var host := kind if kind in ["meteor", "silica", "ice", "deuterium", "fungus"] else "rock"
	var paint := {"Rock": material(host), "Crystal": material(kind)}
	if VEINS.has(kind):
		paint["Vein"] = Surface.material(Surface.Pattern.ROCK, VEINS[kind], 0.55, 0.0 if kind == "sulphur" else 0.35, 1.2)
	# A copy per kind, so each paints its own slots.
	var out := shape.duplicate() as Mesh
	for i in out.get_surface_count():
		var slot := shape.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, kind])
		out.surface_set_material(i, paint[slot])
	return out


static func material(kind: String) -> Material:
	# Stone is cracked and lumpy; crystals and ice keep their smooth, lit look.
	if not kind in ["ice", "crystal", "cobalt", "uranium", "deuterium", "resin"]:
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
	if kind in ["crystal", "cobalt", "uranium", "resin"]:
		m.emission_enabled = true
		m.emission = COLORS[kind]
		m.emission_energy_multiplier = 0.15
	return m
