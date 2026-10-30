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
	_mats.panel = Hull.material(Color(0.78, 0.79, 0.8), 1.0, 0.15, 0.55)
	_mats.trim = _mat(Color(0.95, 0.55, 0.15), 0.5, 0.0)
	_mats.dark = Hull.material(Color(0.22, 0.23, 0.26), 0.5, 0.5, 0.5, 0.2)
	var glass := _mat(Color(0.6, 0.85, 1.0, 0.3), 0.05, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats.glass = glass
	var glow := _mat(Color(0.3, 1.0, 0.8), 0.3, 0.0)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.8)
	glow.emission_energy_multiplier = 2.0
	_mats.glow = glow


## `extra` holds what a factory piece needs: dir, and recipe or ore.
func place(key: String, kind: String, y: float, extra: Dictionary = {}) -> void:
	pieces[key] = {"kind": kind, "y": y}
	pieces[key].merge(extra)
	var node := make_piece(key, kind, y, false, int(extra.get("dir", 0)))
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


## A piece's body, solid or as a see-through placing preview; factory pieces face `dir`.
func make_piece(key: String, kind: String, y: float, ghost: bool, dir: int = 0) -> Node3D:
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
		"fac":
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			body.rotation.y = [PI, PI / 2, 0.0, -PI / 2][dir]
			_factory_piece(body, kind, ghost)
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
		"vegetube", "tree_spreader":
			var tall := 1.4 if kind == "vegetube" else 2.4
			_box(body, Vector3(1.0, 0.2, 1.0), Vector3(0, 0.1, 0), _mats.dark, ghost, false)
			var tube := CylinderMesh.new()
			tube.top_radius = 0.42
			tube.bottom_radius = 0.42
			tube.height = tall
			var glass := _mat(Color(0.7, 0.95, 0.8, 0.3), 0.05, 0.0)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mesh(body, tube, Vector3(0, 0.2 + tall / 2, 0), glass, ghost)
			var leaf := _mat(Color(0.25, 0.6, 0.25), 0.8, 0.0)
			var plant := SphereMesh.new()
			plant.radius = 0.3 if kind == "vegetube" else 0.38
			plant.height = 0.5 if kind == "vegetube" else 1.2
			_mesh(body, plant, Vector3(0, 0.45 + plant.height / 2, 0), leaf, ghost)
			_box(body, Vector3(0.9, 0.12, 0.9), Vector3(0, 0.26 + tall, 0), _mats.panel, ghost, false)
			_shape(body, Vector3(0.9, tall + 0.3, 0.9), Vector3(0, (tall + 0.3) / 2, 0), ghost)
		"algae_generator":
			_box(body, Vector3(1.6, 0.25, 1.0), Vector3(0, 0.12, 0), _mats.dark, ghost, false)
			var tank := _mat(Color(0.3, 0.9, 0.4, 0.55), 0.1, 0.0)
			tank.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tank.emission_enabled = true
			tank.emission = Color(0.2, 0.8, 0.3)
			tank.emission_energy_multiplier = 0.7
			_box(body, Vector3(1.4, 1.4, 0.8), Vector3(0, 0.95, 0), tank, ghost, true)
			_box(body, Vector3(1.5, 0.1, 0.9), Vector3(0, 1.7, 0), _mats.panel, ghost, false)


## Factory pieces, built facing +z (their output side): a belt with sliding chevrons; machines as
## housings with a coloured band and an orange output hatch; a miner with a drill head down; panels and
## a turbine for power.
func _factory_piece(body: Node3D, kind: String, ghost: bool) -> void:
	var c := Build.CELL
	match kind:
		"belt":
			_box(body, Vector3(c * 0.9, 0.25, c), Vector3(0, 0.125, 0), _mats.dark, ghost, true)
			var top := PlaneMesh.new()
			top.size = Vector2(c * 0.7, c)
			var m := ShaderMaterial.new()
			m.shader = preload("res://game/belt.gdshader")
			_mesh(body, top, Vector3(0, 0.26, 0), m, ghost)
		"splitter", "merger":
			_box(body, Vector3(c * 0.8, 0.9, c * 0.8), Vector3(0, 0.45, 0), _mats.dark, ghost, true)
			var arrow := _mat(Color(0.95, 0.55, 0.15), 0.5, 0.0)
			for i in (3 if kind == "splitter" else 1):
				var a := BoxMesh.new()
				a.size = Vector3(0.12, 0.05, 0.6)
				var am := MeshInstance3D.new()
				am.mesh = a
				am.material_override = GHOST if ghost else arrow
				am.position = Vector3(0, 0.93, 0.25).rotated(Vector3.UP, [0.0, PI / 2, -PI / 2][i])
				am.rotation.y = [0.0, PI / 2, -PI / 2][i]
				body.add_child(am)
		"landing_pad":
			_box(body, Vector3(c * 0.95, 0.3, c * 0.95), Vector3(0, 0.15, 0), _mats.dark, ghost, true)
			_box(body, Vector3(c * 0.96, 0.04, 0.12), Vector3(0, 0.32, 0), _mats.trim, ghost, false)
			_box(body, Vector3(0.12, 0.04, c * 0.96), Vector3(0, 0.32, 0), _mats.trim, ghost, false)
			if not ghost:
				body.add_child(rocket())
		"battery":
			_box(body, Vector3(c * 0.7, 1.4, c * 0.5), Vector3(0, 0.7, 0), _mats.dark, ghost, true)
			for i in 4:
				_box(body, Vector3(c * 0.5, 0.1, 0.04), Vector3(0, 0.3 + i * 0.28, c * 0.26), _mats.glow, ghost, false)
		"solar_panel":
			_box(body, Vector3(0.2, 1.2, 0.2), Vector3(0, 0.6, 0), _mats.dark, ghost, true)
			var panel := _mat(Color(0.1, 0.14, 0.3), 0.15, 0.6)
			var b := BoxMesh.new()
			b.size = Vector3(c * 0.95, 0.06, c * 0.95)
			var mi := MeshInstance3D.new()
			mi.mesh = b
			mi.material_override = GHOST if ghost else panel
			mi.position = Vector3(0, 1.25, 0)
			mi.rotation.x = -0.45
			body.add_child(mi)
		"wind_turbine":
			var mast := CylinderMesh.new()
			mast.top_radius = 0.12
			mast.bottom_radius = 0.25
			mast.height = 7.0
			_mesh(body, mast, Vector3(0, 3.5, 0), _mats.panel, ghost)
			_shape(body, Vector3(0.5, 7.0, 0.5), Vector3(0, 3.5, 0), ghost)
			var rotor := Node3D.new()
			rotor.name = "Rotor"
			rotor.position = Vector3(0, 7.0, 0.3)
			body.add_child(rotor)
			for i in 3:
				var blade := BoxMesh.new()
				blade.size = Vector3(0.18, 2.6, 0.04)
				var bm := MeshInstance3D.new()
				bm.mesh = blade
				bm.material_override = GHOST if ghost else _mats.panel
				bm.position = Vector3(0, 1.3, 0).rotated(Vector3.FORWARD, TAU * i / 3.0)
				bm.rotation.z = TAU * i / 3.0
				rotor.add_child(bm)
		_:
			var band: Color = {"miner": Color(0.85, 0.65, 0.2), "smelter_m": Color(0.9, 0.35, 0.15), "constructor": Color(0.3, 0.6, 0.9), "assembler": Color(0.5, 0.85, 0.4), "chest": Color(0.6, 0.6, 0.62)}[kind]
			var h := 1.0 if kind == "chest" else 1.8
			_box(body, Vector3(c * 0.85, h, c * 0.85), Vector3(0, h / 2, 0), _mats.panel, ghost, true)
			_box(body, Vector3(c * 0.87, 0.18, c * 0.87), Vector3(0, h * 0.7, 0), _mat(band, 0.5, 0.0), ghost, false)
			_box(body, Vector3(0.7, 0.5, 0.05), Vector3(0, 0.45, c * 0.43), _mats.trim, ghost, false)
			if kind == "miner":
				var bit := CylinderMesh.new()
				bit.top_radius = 0.25
				bit.bottom_radius = 0.0
				bit.height = 0.8
				_mesh(body, bit, Vector3(0, -0.1, 0), _mats.dark, ghost)


## A cargo rocket: a slim white body, a red nose, three fins. Stands on its pad; flies off on launch.
func rocket() -> Node3D:
	var r := Node3D.new()
	r.name = "Rocket"
	var body := CylinderMesh.new()
	body.top_radius = 0.3
	body.bottom_radius = 0.35
	body.height = 2.6
	_mesh(r, body, Vector3(0, 1.6, 0), _mats.panel, false)
	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.3
	nose.height = 0.7
	_mesh(r, nose, Vector3(0, 3.25, 0), _mat(Color(0.8, 0.2, 0.15), 0.5, 0.0), false)
	for i in 3:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.05, 0.6, 0.45)
		var f := MeshInstance3D.new()
		f.mesh = fin
		f.material_override = _mats.dark
		f.position = Vector3(0, 0.6, 0.35).rotated(Vector3.UP, TAU * i / 3.0)
		f.rotation.y = TAU * i / 3.0
		r.add_child(f)
	return r


## The rocket on a pad lifts off and is gone; a new one stands there a moment later.
func launch_from(key: String) -> void:
	var pad := _nodes.get(key) as Node3D
	if pad == null:
		return
	var old := pad.get_node_or_null("Rocket") as Node3D
	if old == null:
		return
	old.name = "Leaving"
	var tween := create_tween()
	tween.tween_property(old, "position:y", 400.0, 6.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(old.queue_free)
	tween.tween_callback(func() -> void: pad.add_child(rocket()))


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


## How many of each kind in `table` are built: {kind: count}.
func count_of(table: Dictionary) -> Dictionary:
	var out := {}
	for key: String in pieces:
		var kind: String = pieces[key].kind
		if table.has(kind):
			out[kind] = int(out.get(kind, 0)) + 1
	return out


## Wind turbines turn.
func _process(delta: float) -> void:
	for key: String in _nodes:
		if pieces[key].kind == "wind_turbine":
			var rotor := (_nodes[key] as Node).get_node_or_null("Rotor") as Node3D
			if rotor:
				rotor.rotation.z += delta * 1.5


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
