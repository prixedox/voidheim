## A rare find out in the grey (v13 Z3, sim/finds.gd): a few glowing shards in the find's colour, a light
## that breathes and motes rising off it, so it is the one bright thing on the plain. Its colour is strong
## enough that the colour-is-air pass keeps it (an accent).
class_name GlintFind
extends Node3D

var kind: String
var _light := OmniLight3D.new()
var _t := 0.0


func _init(find_kind: String) -> void:
	kind = find_kind


func _ready() -> void:
	var colour: Color = Finds.KINDS[kind][3]
	var glow := StandardMaterial3D.new()
	glow.albedo_color = colour
	glow.emission_enabled = true
	glow.emission = colour
	glow.emission_energy_multiplier = 1.2
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for i in 5:
		var shard := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.45, rng.randf_range(1.0, 2.2), 0.45)
		shard.mesh = prism
		shard.material_override = glow
		shard.position = Vector3(rng.randf_range(-0.7, 0.7), prism.size.y * 0.4, rng.randf_range(-0.7, 0.7))
		shard.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		add_child(shard)
	# A faint column of light over it, so the glint reads from a hundred metres off across the grey.
	var column := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.12
	tube.bottom_radius = 0.3
	tube.height = 14.0
	tube.radial_segments = 6
	tube.cap_top = false
	tube.cap_bottom = false
	column.mesh = tube
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.albedo_color = Color(colour, 0.35)
	# After the colour-is-air pass (BreathFx, drawn first of the see-through pass).
	haze.render_priority = 20
	column.material_override = haze
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.position.y = 7.0
	add_child(column)
	_light.light_color = colour
	_light.omni_range = 9.0
	_light.position.y = 0.8
	add_child(_light)
	var motes := CPUParticles3D.new()
	motes.amount = 10
	motes.lifetime = 2.5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.5
	motes.direction = Vector3.UP
	motes.gravity = Vector3(0, 0.4, 0)
	motes.initial_velocity_min = 0.2
	motes.initial_velocity_max = 0.6
	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.07
	dot.radial_segments = 6
	dot.rings = 3
	motes.mesh = dot
	motes.material_override = glow
	add_child(motes)


func _process(delta: float) -> void:
	_t += delta
	_light.light_energy = 1.6 + 0.8 * sin(_t * 2.2)
