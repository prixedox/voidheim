## A boss's lair: a ring of leaning stones around a dark obelisk. Once the boss wakes a beam of light stands
## over it until the boss is beaten, so you can find it from across the moon.
class_name Altar
extends StaticBody3D

const REACH := 4.0

var boss: String
var _beam: MeshInstance3D
var _rune: StandardMaterial3D
## The rite (v12, Main.begin_rite): the runes blaze, the beam thickens and a light pulses at the stones.
var _rite := false
var _rite_t := 0.0
var _rite_light := OmniLight3D.new()


func _init(for_boss: String) -> void:
	boss = for_boss


func _ready() -> void:
	var stone := Surface.material(Surface.Pattern.ROCK, Color(0.24, 0.21, 0.23), 0.9, 0.0, 0.8)
	var rune := StandardMaterial3D.new()
	rune.albedo_color = Color(0.9, 0.3, 0.2)
	rune.emission_enabled = true
	rune.emission = Color(1.0, 0.3, 0.15)
	rune.emission_energy_multiplier = 2.0
	_rune = rune
	_rite_light.light_color = Color(1.0, 0.4, 0.2)
	_rite_light.omni_range = 18.0
	_rite_light.light_energy = 0.0
	_rite_light.position.y = 3.0
	add_child(_rite_light)
	# The obelisk and standing stones modelled in Blender (tools/blender/altar.py).
	var meshes := {}
	var scene := (preload("res://art/altar.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		meshes[String(mi.name)] = mi.mesh
	scene.free()
	assert(meshes.has("altar") and meshes.has("altar_stone"), "altar.glb lacks its parts: %s" % [meshes.keys()])
	var paint := {"Stone": stone, "Rune": rune}
	_dressed(meshes.altar, paint, Vector3.ZERO, Vector3.ZERO)
	for i in 7:
		var a := TAU * i / 7.0
		var slab := _dressed(meshes.altar_stone, paint, Vector3(cos(a) * 4.5, -0.1, sin(a) * 4.5), Vector3(0.15 * sin(i * 1.7), -a, 0.12))
		slab.scale.y = 1.0 + 0.12 * sin(i * 3.1)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.8, 3.2, 0.8)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 1.6
	add_child(col)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.4
	beam.bottom_radius = 0.6
	beam.height = 220.0
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.35, 0.2, 0.25)
	_beam = _mesh(beam, glow, Vector3(0, 110.0, 0), Vector3.ZERO)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false


## The boss has woken: the beam goes up.
func wake() -> void:
	_beam.visible = true


func is_awake() -> bool:
	return _beam.visible


## The boss is beaten: the beam goes out; the stones stay.
func quiet() -> void:
	_beam.visible = false


## The rite begins (`on`) or ends at this lair.
func rite(on: bool) -> void:
	_rite = on
	_rite_t = 0.0
	if not on:
		_rune.emission_energy_multiplier = 2.0
		_rite_light.light_energy = 0.0
		_beam.scale = Vector3.ONE


func _process(delta: float) -> void:
	if not _rite:
		return
	_rite_t += delta
	var k := clampf(_rite_t / Bosses.RITE, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_rite_t * (6.0 + 14.0 * k))
	_rune.emission_energy_multiplier = 2.0 + 10.0 * k * pulse
	_rite_light.light_energy = 6.0 * k * pulse
	_beam.scale = Vector3(1.0 + 4.0 * k, 1.0, 1.0 + 4.0 * k)


## An instance of `mesh` with each material slot painted from `paint`.
func _dressed(mesh: Mesh, paint: Dictionary, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	for i in mesh.get_surface_count():
		var slot := mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of the altar" % slot)
		m.set_surface_override_material(i, paint[slot])
	m.position = at
	m.rotation = rot
	add_child(m)
	return m


func _mesh(mesh: Mesh, material: Material, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation = rot
	add_child(m)
	return m
