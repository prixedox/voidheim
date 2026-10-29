## A boss's summoning altar: a ring of leaning stones around a dark obelisk, with a beam of light standing
## over it until the boss is beaten, so you can find it from across the moon.
class_name Altar
extends StaticBody3D

const REACH := 4.0

var boss: String
var _beam: MeshInstance3D


func _init(for_boss: String) -> void:
	boss = for_boss


func _ready() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.22, 0.2, 0.22)
	stone.roughness = 0.9
	var rune := StandardMaterial3D.new()
	rune.albedo_color = Color(0.9, 0.3, 0.2)
	rune.emission_enabled = true
	rune.emission = Color(1.0, 0.3, 0.15)
	rune.emission_energy_multiplier = 2.0
	var obelisk := BoxMesh.new()
	obelisk.size = Vector3(0.8, 3.2, 0.8)
	_mesh(obelisk, stone, Vector3(0, 1.6, 0), Vector3.ZERO)
	var band := BoxMesh.new()
	band.size = Vector3(0.84, 0.15, 0.84)
	_mesh(band, rune, Vector3(0, 2.2, 0), Vector3.ZERO)
	for i in 7:
		var a := TAU * i / 7.0
		var slab := BoxMesh.new()
		slab.size = Vector3(0.7, 2.4 + 0.3 * sin(i * 3.1), 0.35)
		_mesh(slab, stone, Vector3(cos(a) * 4.5, 1.1, sin(a) * 4.5), Vector3(0.15 * sin(i * 1.7), -a, 0.12))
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


## The boss is beaten: the beam goes out; the stones stay.
func quiet() -> void:
	_beam.visible = false


func _mesh(mesh: Mesh, material: Material, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation = rot
	add_child(m)
	return m
