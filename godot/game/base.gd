## The pieces you've built and how they look: floors, walls, windows, airlocks, roofs and oxygen
## generators on the build grid. Rebuilds the room list whenever a piece is added or taken away.
class_name Base
extends Node3D

## key -> {kind, y}
var pieces := {}
## key -> Node3D
var _nodes := {}
var rooms: Array[Dictionary] = []
var _mats := {}


func _ready() -> void:
	_mats.panel = _mat(Color(0.78, 0.79, 0.8), 0.55, 0.15)
	_mats.trim = _mat(Color(0.95, 0.55, 0.15), 0.5, 0.0)
	_mats.dark = _mat(Color(0.2, 0.21, 0.24), 0.5, 0.5)
	var glass := _mat(Color(0.6, 0.85, 1.0, 0.3), 0.05, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats.glass = glass
	var glow := _mat(Color(0.3, 1.0, 0.8), 0.3, 0.0)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.8)
	glow.emission_energy_multiplier = 2.0
	_mats.glow = glow


func place(key: String, kind: String, y: float) -> void:
	pieces[key] = {"kind": kind, "y": y}
	var node := make_piece(key, kind, y, false)
	add_child(node)
	_nodes[key] = node
	_refresh_rooms()


func remove(key: String) -> void:
	pieces.erase(key)
	(_nodes[key] as Node).queue_free()
	_nodes.erase(key)
	_refresh_rooms()


func breathable(p: Vector3) -> bool:
	return Build.breathable(_kinds(), rooms, p)


## The piece key a body belongs to, or "" (for removing what you aim at).
func key_of(body: Object) -> String:
	for key: String in _nodes:
		if _nodes[key] == body:
			return key
	return ""


## The level a piece at `key` sits on: the floor of its cell (or of either cell beside an edge), else
## `ground`, the highest ground under that cell, rounded up so a new floor never sinks into a slope.
func level_for(key: String, ground: float) -> float:
	var parts := key.split(":")
	var x := int(parts[1])
	var z := int(parts[2])
	var cells: Array[String] = ["cell:%d:%d" % [x, z]]
	if parts[0] == "h":
		cells.append("cell:%d:%d" % [x, z - 1])
	elif parts[0] == "v":
		cells.append("cell:%d:%d" % [x - 1, z])
	for c in cells:
		if pieces.has(c):
			return float(pieces[c].y)
	return ceilf(ground * 4.0) / 4.0 + 0.05


## A piece's body, solid or as a see-through placing preview.
func make_piece(key: String, kind: String, y: float, ghost: bool) -> Node3D:
	var body := StaticBody3D.new() if not ghost else Node3D.new()
	var parts := key.split(":")
	var x := int(parts[1])
	var z := int(parts[2])
	var c := Build.CELL
	match parts[0]:
		"cell":
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			_box(body, Vector3(c, 0.2, c), Vector3(0, -0.1, 0), _mats.panel, ghost, true)
		"roof":
			body.position = Vector3((x + 0.5) * c, y + Build.WALL_HEIGHT, (z + 0.5) * c)
			_box(body, Vector3(c + 0.1, 0.15, c + 0.1), Vector3(0, 0.07, 0), _mats.panel, ghost, true)
			_box(body, Vector3(c + 0.12, 0.05, 0.12), Vector3(0, 0.17, 0), _mats.trim, ghost, false)
		"device":
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			if kind != "o2_generator":
				_machine(body, kind, ghost)
				return body
			var tank := CylinderMesh.new()
			tank.top_radius = 0.35
			tank.bottom_radius = 0.4
			tank.height = 1.3
			_mesh(body, tank, Vector3(0, 0.65, 0), _mats.dark, ghost)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.38
			ring.outer_radius = 0.46
			_mesh(body, ring, Vector3(0, 1.0, 0), _mats.glow, ghost)
			_shape(body, Vector3(0.8, 1.3, 0.8), Vector3(0, 0.65, 0), ghost)
		"h", "v":
			var along_x: bool = parts[0] == "h"
			body.position = Vector3(x * c + (c * 0.5 if along_x else 0.0), y, z * c + (0.0 if along_x else c * 0.5))
			body.rotation.y = 0.0 if along_x else PI / 2
			var h := Build.WALL_HEIGHT
			match kind:
				"wall":
					_box(body, Vector3(c, h, 0.2), Vector3(0, h / 2, 0), _mats.panel, ghost, true)
					_box(body, Vector3(c, 0.08, 0.22), Vector3(0, 0.9, 0), _mats.trim, ghost, false)
				"window":
					_box(body, Vector3(c, 0.9, 0.2), Vector3(0, 0.45, 0), _mats.panel, ghost, true)
					_box(body, Vector3(c, 0.4, 0.2), Vector3(0, h - 0.2, 0), _mats.panel, ghost, true)
					_box(body, Vector3(c - 0.1, h - 1.3, 0.06), Vector3(0, 0.9 + (h - 1.3) / 2, 0), _mats.glass, ghost, true)
				"airlock":
					for s: float in [-1.0, 1.0]:
						_box(body, Vector3(0.35, h, 0.3), Vector3(s * (c / 2 - 0.175), h / 2, 0), _mats.dark, ghost, true)
					_box(body, Vector3(c, 0.35, 0.3), Vector3(0, h - 0.175, 0), _mats.dark, ghost, true)
					# The door itself lets you through: no collision, a lit membrane.
					var door := _mat(Color(0.3, 1.0, 0.8, 0.25), 0.2, 0.0)
					door.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					door.emission_enabled = true
					door.emission = Color(0.3, 1.0, 0.8)
					door.emission_energy_multiplier = 0.6
					_box(body, Vector3(c - 0.7, h - 0.35, 0.05), Vector3(0, (h - 0.35) / 2, 0), door, ghost, false)
	return body


## Terraforming machines: a heater's glowing coils, a vent's tall stack breathing a plume, an algae
## generator's green-lit glass tank.
func _machine(body: Node3D, kind: String, ghost: bool) -> void:
	match kind:
		"heater":
			_box(body, Vector3(1.4, 0.5, 1.4), Vector3(0, 0.25, 0), _mats.dark, ghost, true)
			var coil := _mat(Color(1.0, 0.35, 0.1), 0.4, 0.0)
			coil.emission_enabled = true
			coil.emission = Color(1.0, 0.35, 0.1)
			coil.emission_energy_multiplier = 3.0
			for i in 3:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.38 - i * 0.1
				ring.outer_radius = 0.44 - i * 0.1
				_mesh(body, ring, Vector3(0, 0.55 + i * 0.12, 0), coil, ghost)
			if not ghost:
				var light := OmniLight3D.new()
				light.light_color = Color(1.0, 0.45, 0.2)
				light.light_energy = 1.2
				light.omni_range = 5.0
				light.position.y = 1.0
				body.add_child(light)
		"vent":
			var stack := CylinderMesh.new()
			stack.top_radius = 0.3
			stack.bottom_radius = 0.5
			stack.height = 4.0
			_mesh(body, stack, Vector3(0, 2.0, 0), _mats.panel, ghost)
			_box(body, Vector3(1.2, 0.3, 1.2), Vector3(0, 0.15, 0), _mats.dark, ghost, false)
			_box(body, Vector3(0.66, 0.1, 0.66), Vector3(0, 3.0, 0), _mats.trim, ghost, false)
			_shape(body, Vector3(1.0, 4.0, 1.0), Vector3(0, 2.0, 0), ghost)
			if not ghost:
				body.add_child(_plume())
		"algae_generator":
			_box(body, Vector3(1.6, 0.25, 1.0), Vector3(0, 0.12, 0), _mats.dark, ghost, false)
			var tank := _mat(Color(0.3, 0.9, 0.4, 0.55), 0.1, 0.0)
			tank.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tank.emission_enabled = true
			tank.emission = Color(0.2, 0.8, 0.3)
			tank.emission_energy_multiplier = 0.7
			_box(body, Vector3(1.4, 1.4, 0.8), Vector3(0, 0.95, 0), tank, ghost, true)
			_box(body, Vector3(1.5, 0.1, 0.9), Vector3(0, 1.7, 0), _mats.panel, ghost, false)


## A slow pale plume rising from a vent.
func _plume() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 5.0
	p.position.y = 4.0
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0.3, 0.2, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var puff := SphereMesh.new()
	puff.radius = 0.4
	puff.height = 0.8
	puff.radial_segments = 8
	puff.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.9, 0.88, 0.85, 0.25)
	puff.material = m
	p.mesh = puff
	return p


## How many of each terraforming machine are built: {kind: count}.
func machines() -> Dictionary:
	var out := {}
	for key: String in pieces:
		var kind: String = pieces[key].kind
		if Terraform.MACHINES.has(kind):
			out[kind] = int(out.get(kind, 0)) + 1
	return out


func _refresh_rooms() -> void:
	rooms = Build.rooms(_kinds())


func _kinds() -> Dictionary:
	var out := {}
	for key: String in pieces:
		out[key] = pieces[key].kind
	return out


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material, ghost: bool, solid: bool) -> void:
	var b := BoxMesh.new()
	b.size = size
	_mesh(parent, b, at, material, ghost)
	if solid:
		_shape(parent, size, at, ghost)


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, ghost: bool) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.material_override = GHOST if ghost else material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(m)


func _shape(parent: Node3D, size: Vector3, at: Vector3, ghost: bool) -> void:
	if ghost:
		return
	var box := BoxShape3D.new()
	box.size = size
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = at
	parent.add_child(col)


static var GHOST := _ghost_material()


static func _ghost_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.4, 0.9, 1.0, 0.35)
	return m


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
