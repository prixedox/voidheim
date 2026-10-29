## What you carried when you fell, left where you fell: a crate with a beacon light rising from it.
## Walk up to it to take everything back.
class_name Cache
extends Node3D

const PICKUP_RADIUS := 2.0

var items: Dictionary


func _init(held: Dictionary) -> void:
	items = held


func _ready() -> void:
	var crate := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.5, 0.6)
	crate.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.55, 0.15)
	crate.material_override = mat
	crate.position.y = 0.25
	add_child(crate)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.12
	cyl.height = 30.0
	beam.mesh = cyl
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.6, 0.2, 0.35)
	beam.material_override = glow
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 15.0
	add_child(beam)
