## What you carried when you fell, left where you fell: your pack with a beacon light rising from it.
## Walk up to it to take everything back. Part of the shared world: every copy has every pack, by its id
## (`pid`), and dropping, taking and stealing from one are ops (WorldOps "pack_drop", "pack_take",
## "pack_steal").
class_name Cache
extends Node3D

const PICKUP_RADIUS := 2.0
## The most a guest's dropped pack may weigh: what a pilot can drag along overloaded (four times the
## carry limit). A guest's pack is its own word, so the host bounds it by what a body could have carried.
const MAX_GUEST_WEIGHT := VoidPlayer.CARRY_LIMIT * 4.0

var items: Dictionary
## Its id in the world, the same on every copy (Main._next_pid).
var pid := 0
## Whose it is, by player key (Net.key_of); 0 if unknown (saves from before packs had owners).
var owner_key := 0
## When this copy last asked to take it (msec), so a guest asks once while the host answers.
var asked := -100000


func _init(held: Dictionary, id: int = 0, whose: int = 0) -> void:
	items = held
	pid = id
	owner_key = whose


func _ready() -> void:
	# Thieves (Creatures "thief") smell packs by this group.
	add_to_group("caches")
	# The dropped pack modelled in tools/blender/machines.py, painted by material slot.
	var scene := (preload("res://art/machines.glb") as PackedScene).instantiate()
	var pack := scene.find_child("cache_pack", true, false) as MeshInstance3D
	assert(pack != null, "machines.glb has no cache_pack")
	var paint := {"Trim": Hull.material(Color(0.95, 0.55, 0.15), 0.25, 0.2, 0.5, 0.4), "Panel": Hull.material(Color(0.7, 0.7, 0.68), 0.5, 0.1, 0.5, 0.4),
		"Dark": Hull.material(Color(0.08, 0.08, 0.09), 0.5, 0.3, 0.5, 0.4), "Glow": glow_material()}
	var crate := MeshInstance3D.new()
	crate.mesh = pack.mesh
	for i in crate.mesh.get_surface_count():
		crate.set_surface_override_material(i, paint[crate.mesh.surface_get_material(i).resource_name])
	scene.free()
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
	# After the colour-is-air pass (BreathFx, drawn first of the see-through pass) (v13 Z5).
	glow.render_priority = 20
	beam.material_override = glow
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 15.0
	add_child(beam)


static func glow_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.6, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.2)
	m.emission_energy_multiplier = 3.0
	return m
