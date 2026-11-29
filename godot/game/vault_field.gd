## The Holder vaults (see Vaults), put together from art/vault.glb (tools/blender/vault.py): a hatch on
## the surface, and below it each room's deck, ceiling and walls, a doorway wherever the chain runs on,
## the ladder in the entry room, steam vents, the terminal and the locker. Lit dim amber; the rest is your
## lamp's job.
class_name VaultField
extends Node3D

static var _meshes := {}
static var _shapes := {}

## [{id, i, at: Vector3, plume: CPUParticles3D}] for every vent.
var vents: Array[Dictionary] = []
## Vault id -> its locker's lid light, put out once searched.
var _lockers := {}


func _init(vaults: Array[Dictionary], gen: TerrainGen, looted: PackedStringArray) -> void:
	if _meshes.is_empty():
		var scene := (load("res://art/vault.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
			_shapes[String(mi.name)] = mi.mesh.create_trimesh_shape()
		scene.free()
	for v: Dictionary in vaults:
		_piece("vault_hatch", Vector3(v.x, gen.height(v.x, v.z), v.z), 0.0)
		var rooms: Array = v.rooms
		for i in rooms.size():
			var c := Vaults.room_centre(v, i)
			_piece("vault_floor", c, 0.0)
			_piece("vault_ceiling", c + Vector3(0, Vaults.HEIGHT, 0), 0.0)
			# Each side: a doorway onto the next room in the chain, else a wall, facing inward. A side shared
			# with an earlier room was already built from that room.
			for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next: Vector2i = rooms[i] + side
				if rooms.find(next) != -1 and rooms.find(next) < i:
					continue
				var linked: bool = i + 1 < rooms.size() and rooms[i + 1] == next
				var at := c + Vector3(side.x, 0, side.y) * Vaults.ROOM * 0.5
				_piece("vault_door" if linked else "vault_wall", at, atan2(-float(side.x), -float(side.y)))
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.6, 0.25)
			lamp.light_energy = 0.6
			lamp.omni_range = 6.0
			lamp.shadow_enabled = false
			lamp.position = c + Vector3(0, Vaults.HEIGHT - 0.4, 0)
			add_child(lamp)
		_piece("vault_ladder", Vaults.ladder(v), PI * 0.5)
		_piece("vault_terminal", Vaults.terminal(v), -PI * 0.5)
		var locker := _piece("vault_locker", Vaults.locker(v), 0.0)
		_lockers[v.id] = locker
		if looted.has(v.id):
			searched(v.id)
		for i in (v.vents as Array).size():
			var p: Vector2 = v.vents[i]
			var at := Vector3(p.x, float(v.floor), p.y)
			_piece("vault_vent", at, 0.0)
			var plume := Effects.plume(Color(0.92, 0.94, 0.96), 3.5, 40)
			plume.position = at
			plume.emitting = false
			add_child(plume)
			vents.append({"id": v.id, "i": i, "at": at, "plume": plume})


## A searched locker goes dark.
func searched(id: String) -> void:
	var locker: StaticBody3D = _lockers.get(id)
	if locker != null:
		var mesh := locker.get_child(0) as MeshInstance3D
		for s in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(s).resource_name == "Glow":
				mesh.set_surface_override_material(s, _dark())


static var _dark_mat: Material


static func _dark() -> Material:
	if _dark_mat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.08, 0.06)
		_dark_mat = m
	return _dark_mat


func _piece(model: String, at: Vector3, yaw: float) -> StaticBody3D:
	assert(_meshes.has(model), "vault.glb has no %s (has %s)" % [model, _meshes.keys()])
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
	var mesh := MeshInstance3D.new()
	mesh.mesh = _meshes[model]
	mesh.visibility_range_end = 120.0 if model != "vault_hatch" else 600.0
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	col.shape = _shapes[model]
	body.add_child(col)
	add_child(body)
	return body
