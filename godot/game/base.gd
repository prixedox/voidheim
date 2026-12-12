## The pieces you've built and how they look: floors, walls, windows, airlocks, roofs and oxygen
## generators on the build grid. Rebuilds the room list whenever a piece is added or taken away.
class_name Base
extends Node3D

## key -> {kind, y}
var pieces := {}
## key -> Node3D
var _nodes := {}
## Belt key -> the side it's fed from (see belt_turn), for the ones that turn a corner.
var _turns := {}
## Factory machines at work right now (key -> true), set by the world each frame: their parts move.
var working := {}
## The share of the factory's power demand that's met (the world sets it each frame): status lamps go
## red and lifts stop when it's gone.
var power := 1.0
var _lamp_clock := 0.0
## Power cables strung from each powered piece to the network (see _rebuild_cables), rebuilt when a
## powered piece comes or goes.
var _cables: MultiMeshInstance3D
var _cables_dirty := false
var _clock := 0.0
var rooms: Array[Dictionary] = []
var _mats := {}
## Floodlights cast shadows (Quality light_shadows); set before pieces are made, or through set_floodlights.
var light_shadows := false
const FLOOD_COLOR := Color(1.0, 0.94, 0.82)
## How bright a floodlight is with its power fully met.
const FLOOD_ENERGY := 6.0
var _floods: Array[SpotLight3D] = []
## Where people stand (the world sets it each frame): airlock doors open for them.
var people: Array[Vector3] = []
## Airlock doors open for anyone this close to the doorway (m), sliding each leaf this far, this fast (s).
const DOOR_REACH := 2.4
const DOOR_SLIDE := 0.6
## The physics layer of a shut airlock's bar: creatures collide with it (Creature's mask), pilots don't, so
## a door never traps a player but a creature can't walk through a shut one (v14 PT18).
const CREATURE_BAR := 16
const DOOR_SECONDS := 0.45
## An airlock cycles (lights blinking amber) this long before its leaves part (s).
const CYCLE_SECONDS := 0.35
const CYCLE_AMBER := Color(1.0, 0.62, 0.15)
var _doors: Array[Node3D] = []
## The highest ground under a cell key (the world sets it): an upper floor with nothing under it stands
## on a pillar down to there. Unset (tests), floors stand without one.
var ground := Callable()
## How thick a pillar under a floor is (m).
const PILLAR := 0.45
## A new piece goes up over this long (s), lit by a band of light climbing it; a removed one sinks and
## breaks apart over CRUMBLE_SECONDS.
const RISE_SECONDS := 0.55
const CRUMBLE_SECONDS := 0.5
## How far a rising piece's parts start below where they stand (m).
const RISE_DROP := 0.45
## The ceiling lamps: how bright one is at night with full power, and by day (a base still reads lit).
const LAMP_ENERGY := 1.4
const LAMP_DAY := 0.35
## Below this share of their power met, the lamps flicker.
const LAMP_FLICKER_BELOW := 0.6
var _lamps: Array[OmniLight3D] = []
var _ceiling_clock := 0.0
var _lamp_share := 1.0
var _lamp_night := 1.0
## Doorway and airlock key -> its shimmer quad, shown while a room with air lies on either side.
var _shimmers := {}
static var _glow_shader: Shader = preload("res://game/build_glow.gdshader")
static var _shimmer_material := _make_shimmer()


func _ready() -> void:
	_mats.panel = Hull.material(Color(0.78, 0.79, 0.8), 1.0, 0.15, 0.55)
	_mats.trim = _mat(Color(0.95, 0.55, 0.15), 0.5, 0.0)
	_mats.dark = Hull.material(Color(0.22, 0.23, 0.26), 0.5, 0.5, 0.5, 0.2)
	# The modelled walls carry their own plates and seams, so they take the panel and frame colours plain:
	# the hull's painted seams would run across the modelled ones.
	_mats.plain_panel = _mat(Color(0.78, 0.79, 0.8), 0.55, 0.15)
	_mats.plain_dark = _mat(Color(0.22, 0.23, 0.26), 0.5, 0.5)
	# Glass catches the sky: nearly clear face-on, a bright cold sheen at a slant (rim), sharp highlights.
	var glass := _mat(Color(0.55, 0.78, 0.92, 0.22), 0.02, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.6
	glass.rim_tint = 0.7
	glass.clearcoat_enabled = true
	glass.clearcoat = 1.0
	glass.clearcoat_roughness = 0.02
	_mats.glass = glass
	var glow := _mat(Color(0.3, 1.0, 0.8), 0.3, 0.0)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.8)
	glow.emission_energy_multiplier = 2.0
	_mats.glow = glow
	var lamp := _mat(Color(1.0, 0.85, 0.6), 0.3, 0.0)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.78, 0.5)
	lamp.emission_energy_multiplier = 3.0
	_mats.lamp = lamp


## `extra` holds what a factory piece needs: dir, and recipe or ore.
func place(key: String, kind: String, y: float, extra: Dictionary = {}) -> void:
	_touched()
	pieces[key] = {"kind": kind, "y": y}
	pieces[key].merge(extra)
	var node := make_piece(key, kind, y, false, int(extra.get("dir", 0)))
	add_child(node)
	_nodes[key] = node
	if not VoidBuild.sheltered(key, pieces):
		Snowfall.dress(node)
	_resnow_under(key)
	if is_offline(key):
		_show_fault(key, true)
	_refresh_rooms()
	_refresh_belts_around(key)
	if _powered(kind):
		_cables_dirty = true


## Whether the piece at `key` is knocked offline: it does nothing until repaired.
func is_offline(key: String) -> bool:
	return pieces.has(key) and pieces[key].get("offline", false)


func set_offline(key: String, off: bool) -> void:
	_touched()
	if off:
		pieces[key]["offline"] = true
	else:
		pieces[key].erase("offline")
	_show_fault(key, off)
	_refresh_rooms()


## An offline machine goes dark and smokes.
func _show_fault(key: String, off: bool) -> void:
	var node := _nodes[key] as Node3D
	for light: Node in node.find_children("*", "OmniLight3D", true, false):
		(light as OmniLight3D).visible = not off
	var smoke := node.get_node_or_null("Fault")
	if off and smoke == null:
		node.add_child(_fault_smoke())
	elif not off and smoke != null:
		smoke.queue_free()


func _fault_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fault"
	p.amount = 24
	p.lifetime = 2.0
	p.position.y = 1.2
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.color = Color(0.15, 0.14, 0.13, 0.6)
	var puff := SphereMesh.new()
	puff.radius = 0.25
	puff.height = 0.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	puff.material = m
	p.mesh = puff
	return p


## `animate`: the piece sinks and breaks apart (crumble) instead of vanishing; it stops being solid at once.
func remove(key: String, animate := false) -> void:
	_touched()
	if pieces.has(key) and _powered(pieces[key].kind):
		_cables_dirty = true
	pieces.erase(key)
	_turns.erase(key)
	_shimmers.erase(key)
	var node := _nodes[key] as Node3D
	if animate and node.is_inside_tree():
		crumble(node)
	else:
		node.queue_free()
	_nodes.erase(key)
	_resnow_under(key)
	_refresh_rooms()
	_refresh_belts_around(key)


func has_node_for(key: String) -> bool:
	return _nodes.has(key)


## A machine stopped: its furnace glow fades back to embers.
func cool(key: String) -> void:
	var glow := (_nodes[key] as Node).get_node_or_null("Glow") as MeshInstance3D
	if glow:
		(glow.material_override as StandardMaterial3D).emission_energy_multiplier = 0.3


## Which side a belt at `key` is fed from, in its own frame: 0 from behind (or not fed, or fed from
## both sides), -1 from its -x side, 1 from its +x side (its own frame, built facing +z). A piece feeds
## a cell when it faces it.
static func belt_turn(pieces: Dictionary, key: String) -> int:
	if not pieces.has(key) or not pieces[key].has("dir"):
		return 0
	var cell := VoidBuild._cell_from(key)
	var level := VoidBuild.level_of(key)
	var dir := int(pieces[key].dir)
	var feeds := func(side: int) -> bool:
		var n := cell + Factory.DIRS[side]
		var nk := VoidBuild.at_level("fac:%d:%d" % [n.x, n.y], level)
		return pieces.has(nk) and int(pieces[nk].get("dir", -1)) == (side + 2) % 4
	if feeds.call((dir + 2) % 4):
		return 0
	var left: bool = feeds.call((dir + 1) % 4)
	var right: bool = feeds.call((dir + 3) % 4)
	if left == right:
		return 0
	return -1 if left else 1


## A belt beside a piece that came or went may now turn a corner, or no longer: rebuild its look.
func _refresh_belts_around(key: String) -> void:
	if not key.begins_with("fac:"):
		return
	var cell := VoidBuild._cell_from(key)
	for d: Vector2i in [Vector2i.ZERO] + Factory.DIRS:
		var n := cell + d
		var nk := VoidBuild.at_level("fac:%d:%d" % [n.x, n.y], VoidBuild.level_of(key))
		if not pieces.has(nk) or not Factory.BELT_SPEEDS.has(pieces[nk].kind):
			continue
		var p: Dictionary = pieces[nk]
		var turn := belt_turn(pieces, nk)
		if int(_turns.get(nk, 0)) == turn:
			continue
		_turns[nk] = turn
		(_nodes[nk] as Node).queue_free()
		var node := make_piece(nk, p.kind, float(p.y), false, int(p.dir))
		add_child(node)
		_nodes[nk] = node


func breathable(p: Vector3) -> bool:
	return VoidBuild.breathable(_kinds(), rooms, p, storey_at(p))


## The storey a point stands on, by the floors built in its cell (the ground storey where none are).
func storey_at(p: Vector3) -> int:
	var c := VoidBuild.cell_of(p)
	for lv in VoidBuild.STOREYS:
		var key := VoidBuild.at_level("cell:%d:%d" % [c.x, c.y], lv)
		if pieces.has(key):
			return VoidBuild.storey(p.y, float(pieces[key].y) - lv * VoidBuild.WALL_HEIGHT)
	return 0


## The piece key a body belongs to, or "" (for removing what you aim at).
func key_of(body: Object) -> String:
	# A shut airlock's bar is the airlock's, for whoever aims at the door.
	if body is StaticBody3D and (body as Node).name == &"Bar" and (body as Node).get_parent() != null:
		body = (body as Node).get_parent()
	for key: String in _nodes:
		if _nodes[key] == body:
			return key
	return ""


## The level a piece at `key` sits on: the floor of its cell (or of either cell beside an edge) on its
## storey, else a storey's height over or under a floor on another storey there or next door, else
## `ground`, the highest ground under that cell, rounded up so a new floor never sinks into a slope (and
## a storey up for each level).
func level_for(key: String, ground: float) -> float:
	var parts := key.split(":")
	var x := int(parts[1])
	var z := int(parts[2])
	var level := VoidBuild.level_of(key)
	var cells: Array[Vector2i] = [Vector2i(x, z)]
	if parts[0] == "h":
		cells.append(Vector2i(x, z - 1))
	elif parts[0] == "v":
		cells.append(Vector2i(x - 1, z))
	var around: Array[Vector2i] = cells.duplicate()
	for step in VoidBuild.DIRS:
		around.append(Vector2i(x, z) + step)
	for near: Array[Vector2i] in [cells, around]:
		for lv: int in [level] + range(VoidBuild.STOREYS):
			for c in near:
				var k := VoidBuild.at_level("cell:%d:%d" % [c.x, c.y], lv)
				if pieces.has(k):
					return float(pieces[k].y) + (level - lv) * VoidBuild.WALL_HEIGHT
	return ceilf(ground * 4.0) / 4.0 + 0.05 + level * VoidBuild.WALL_HEIGHT


## A piece's body, solid or as a see-through placing preview; factory pieces face `dir`.
func make_piece(key: String, kind: String, y: float, ghost: bool, dir: int = 0) -> Node3D:
	var body := StaticBody3D.new() if not ghost else Node3D.new()
	var parts := key.split(":")
	var x := int(parts[1])
	var z := int(parts[2])
	var c := VoidBuild.CELL
	match parts[0]:
		"cell":
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			body.add_child(_wall_part("metal_floor" if kind == "metal_floor" else "floor", ghost))
			_shape(body, Vector3(c, 0.2, c), Vector3(0, -0.1, 0), ghost)
			var drop := pillar_drop(key, y)
			if drop > 0.0:
				_pillar(body, drop, ghost)
		"roof":
			body.position = Vector3((x + 0.5) * c, y + VoidBuild.WALL_HEIGHT, (z + 0.5) * c)
			if kind == "roof_slope":
				# Rises a metre toward its dir: its ceiling is flat, its top walkable.
				body.rotation.y = -dir * PI / 2
				body.add_child(_wall_part("roof_slope", ghost))
				_shape(body, Vector3(c + 0.1, 0.1, c + 0.1), Vector3(0, 0.05, 0), ghost)
				_slope(body, c + 0.1, Vector2(c / 2 + 0.05, 0.15), Vector2(-c / 2 - 0.05, ROOF_RISE + 0.15), ghost)
				return body
			body.add_child(_wall_part("glass_roof" if kind == "glass_roof" else "roof", ghost))
			_shape(body, Vector3(c + 0.1, 0.15, c + 0.1), Vector3(0, 0.07, 0), ghost)
			# A warm ceiling lamp over every other cell: a base reads as shelter at night.
			if not ghost and kind == "roof" and (x + z) % 2 == 0:
				body.add_child(_wall_part("roof_lamp", false))
				var lamp := OmniLight3D.new()
				lamp.light_color = Color(1.0, 0.78, 0.5)
				lamp.light_energy = _lamp_energy(0.0)
				lamp.omni_range = 4.5
				lamp.position = Vector3(0, -0.4, 0)
				lamp.name = "Lamp"
				body.add_child(lamp)
				_lamps.append(lamp)
		"stair":
			# Climbs a storey over two cells toward its dir, from its foot cell's back edge to the next
			# cell's far edge; stairs and ramp alike walk as a smooth slope.
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			body.rotation.y = -dir * PI / 2
			body.add_child(_wall_part(kind, ghost))
			_slope(body, 1.8, Vector2(c / 2, 0.0), Vector2(-c * 1.5, VoidBuild.WALL_HEIGHT), ghost)
		"fac":
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			body.rotation.y = [PI, PI / 2, 0.0, -PI / 2][dir]
			_factory_piece(body, kind, ghost, 0 if ghost else int(_turns.get(key, 0)))
		"device":
			body.position = Vector3((x + 0.5) * c, y, (z + 0.5) * c)
			if kind != "o2_generator":
				_machine(body, kind, ghost)
				return body
			body.add_child(_habitat_part("o2_generator", ghost))
			_shape(body, Vector3(0.8, 1.3, 0.8), Vector3(0, 0.65, 0), ghost)
		"h", "v":
			var along_x: bool = parts[0] == "h"
			body.position = Vector3(x * c + (c * 0.5 if along_x else 0.0), y, z * c + (0.0 if along_x else c * 0.5))
			body.rotation.y = 0.0 if along_x else PI / 2
			var h := VoidBuild.WALL_HEIGHT
			match kind:
				"wall", "metal_wall", "glass_wall":
					body.add_child(_wall_part(kind, ghost))
					_shape(body, Vector3(c, h, 0.2), Vector3(0, h / 2, 0), ghost)
				"beam":
					body.add_child(_wall_part("beam", ghost))
					_shape(body, Vector3(c, 0.3, 0.2), Vector3(0, h - 0.15, 0), ghost)
				"half_wall":
					body.add_child(_wall_part("half_wall", ghost))
					_shape(body, Vector3(c, 1.15, 0.2), Vector3(0, 0.575, 0), ghost)
				"doorway":
					body.add_child(_wall_part("doorway", ghost))
					for s: float in [-1.0, 1.0]:
						_shape(body, Vector3(0.35, h, 0.2), Vector3(s * (c / 2 - 0.175), h / 2, 0), ghost)
					_shape(body, Vector3(c, h - 2.2, 0.2), Vector3(0, (h + 2.2) / 2, 0), ghost)
					if not ghost:
						_shimmer(body, key, Vector2(c - 0.7, 2.2))
				"window":
					body.add_child(_wall_part("window", ghost))
					_shape(body, Vector3(c, 0.9, 0.2), Vector3(0, 0.45, 0), ghost)
					_shape(body, Vector3(c, 0.4, 0.2), Vector3(0, h - 0.2, 0), ghost)
					_shape(body, Vector3(c - 0.1, h - 1.3, 0.06), Vector3(0, 0.9 + (h - 1.3) / 2, 0), ghost)
				"airlock":
					var frame := _wall_part("airlock", ghost)
					body.add_child(frame)
					if not ghost:
						# Its own lights, so each airlock shows its own cycle (_slide_doors).
						var lights := (_mats.glow as StandardMaterial3D).duplicate() as StandardMaterial3D
						for i in frame.mesh.get_surface_count():
							if frame.get_surface_override_material(i) == _mats.glow:
								frame.set_surface_override_material(i, lights)
						body.set_meta("lights", lights)
						body.set_meta("wait", 0.0)
					for s: float in [-1.0, 1.0]:
						_shape(body, Vector3(0.35, h, 0.3), Vector3(s * (c / 2 - 0.175), h / 2, 0), ghost)
					_shape(body, Vector3(c, 0.35, 0.3), Vector3(0, h - 0.175, 0), ghost)
					# The door: two leaves that part into the wall's core as someone comes near (_process). They
					# have no collision, so a door caught shut never traps anyone; only creatures meet the bar
					# across the gap while it's shut.
					for leaf: String in ["airlock_leaf_l", "airlock_leaf_r"]:
						var part := _wall_part(leaf, ghost)
						part.name = "LeafL" if leaf.ends_with("l") else "LeafR"
						body.add_child(part)
					if not ghost:
						var bar := StaticBody3D.new()
						bar.name = "Bar"
						bar.collision_layer = CREATURE_BAR
						bar.collision_mask = 0
						body.add_child(bar)
						# Down past the floor too: over a slope a raised floor leaves the ground lower outside, and
						# a crawler walks there, under the door's sill.
						_shape(bar, Vector3(c - 0.7, h - 0.35 + 2.0, 0.3), Vector3(0, (h - 0.35 - 2.0) / 2, 0), false)
						_doors.append(body)
						_shimmer(body, key, Vector2(c - 0.7, 2.25))
	return body


## Terraforming machines, modelled in Blender: a heater's glowing coils, a vent's stack breathing a
## plume, a plant growing in a vegetube, an algae generator's green-lit glass tank.
## Furniture's solid box per kind: [size, centre], from its model in art/furniture.glb.
const FURNITURE := {
	"bed": [Vector3(1.0, 0.6, 1.95), Vector3(0, 0.3, -0.05)], "table": [Vector3(1.14, 0.8, 1.14), Vector3(0, 0.4, 0)],
	"chair": [Vector3(0.5, 0.55, 0.5), Vector3(0, 0.27, 0)], "shelf": [Vector3(1.5, 1.8, 0.5), Vector3(0, 0.9, -0.65)],
	"lamp": [Vector3(0.3, 1.7, 0.3), Vector3(0, 0.85, 0)], "rug": [Vector3(1.6, 0.03, 1.2), Vector3(0, 0.015, 0)],
	"crystal_display": [Vector3(0.66, 1.5, 0.66), Vector3(0, 0.75, 0)], "meteor_display": [Vector3(0.6, 1.3, 0.6), Vector3(0, 0.65, 0)],
	"planter": [Vector3(1.56, 0.62, 0.96), Vector3(0, 0.31, 0)],
	"trophy_mount": [Vector3(0.56, 1.5, 0.4), Vector3(0, 0.75, -0.62)], "gear_rack": [Vector3(1.36, 1.8, 0.4), Vector3(0, 0.9, -0.74)],
	"map_table": [Vector3(1.6, 0.95, 1.1), Vector3(0, 0.475, 0)], "hydro_shelf": [Vector3(1.5, 0.62, 0.9), Vector3(0, 0.31, 0)],
	"relic_display": [Vector3(0.68, 1.54, 0.68), Vector3(0, 0.77, 0)], "aquarium": [Vector3(1.6, 1.28, 0.7), Vector3(0, 0.64, 0)],
}
## The furniture that lights its room, and how: [colour, energy, range, height].
const FURNITURE_LIGHTS := {
	"planter": [Color(1.0, 0.75, 0.6), 0.8, 2.5, 1.4], "hydro_shelf": [Color(1.0, 0.75, 0.6), 0.7, 2.5, 1.6],
	"lamp": [Color(1.0, 0.8, 0.55), 1.2, 6.0, 1.4], "relic_display": [Color(0.6, 0.35, 1.0), 0.6, 3.0, 1.15],
	"aquarium": [Color(0.5, 0.8, 1.0), 0.5, 3.0, 1.1], "map_table": [Color(0.3, 1.0, 0.75), 0.3, 2.0, 1.1],
}
## Each crop's fruit colour, and where crops stand in a planter's soil.
const CROP_COLOURS := {"lichen": Color(0.55, 0.75, 0.45), "glow_tuber": Color(0.95, 0.8, 0.3), "frost_bean": Color(0.6, 0.85, 1.0), "sun_melon": Color(1.0, 0.55, 0.15)}
const SOIL_Y := 0.62
static var _furniture_meshes := {}


## A piece of furniture from art/furniture.glb (tools/blender/furniture.py), painted by material slot; the
## standing lamp also lights the room.
func _furniture(body: Node3D, kind: String, ghost: bool) -> void:
	if _furniture_meshes.is_empty():
		var scene := (preload("res://art/furniture.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_furniture_meshes[String(mi.name)] = mi.mesh
		scene.free()
	assert(_furniture_meshes.has(kind), "furniture.glb has no %s" % kind)
	var lamp := _mat(Color(1.0, 0.8, 0.55), 0.4, 0.0)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.8, 0.55)
	lamp.emission_energy_multiplier = 2.0
	var crystal := _mat(Color(0.45, 0.8, 1.0), 0.1, 0.0)
	crystal.emission_enabled = true
	crystal.emission = Color(0.2, 0.6, 0.9)
	var paint := {"Panel": _mats.plain_panel, "Dark": _mats.plain_dark, "Trim": _mats.trim, "Glow": _mats.glow, "Lamp": lamp,
		"Cloth": _mat(Color(0.16, 0.24, 0.32), 0.9, 0.0), "Crystal": crystal, "Rock": _mat(Color(0.18, 0.15, 0.13), 0.8, 0.6),
		"Soil": _mat(Color(0.12, 0.08, 0.05), 0.95, 0.0), "Water": _water_glass(), "Relic": _relic_glow()}
	var m := MeshInstance3D.new()
	m.mesh = _furniture_meshes[kind]
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, kind])
		m.set_surface_override_material(i, GHOST if ghost else paint[slot])
	body.add_child(m)
	_shape(body, FURNITURE[kind][0], FURNITURE[kind][1], ghost)
	if FURNITURE_LIGHTS.has(kind) and not ghost:
		var l: Array = FURNITURE_LIGHTS[kind]
		var light := OmniLight3D.new()
		light.light_color = l[0]
		light.light_energy = l[1]
		light.omni_range = l[2]
		light.position = Vector3(0, l[3], -0.2 if kind == "planter" else 0.0)
		body.add_child(light)


## The aquarium's water: clear blue glass you see the fish through.
func _water_glass() -> StandardMaterial3D:
	var m := _mat(Color(0.25, 0.5, 0.65, 0.45), 0.05, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A Holder relic's violet glow.
func _relic_glow() -> StandardMaterial3D:
	var m := _mat(Color(0.55, 0.3, 0.9), 0.3, 0.0)
	m.emission_enabled = true
	m.emission = Color(0.4, 0.2, 0.8)
	m.emission_energy_multiplier = 1.5
	return m


## Plant `crop` in the planter at `key` at sky time `since`; "" clears it.
func set_crop(key: String, crop: String, since: float) -> void:
	var node := _nodes[key] as Node3D
	var old := node.get_node_or_null("Crop")
	if old:
		old.queue_free()
		node.remove_child(old)
	if crop == "":
		pieces[key].erase("crop")
		pieces[key].erase("since")
		return
	pieces[key]["crop"] = crop
	pieces[key]["since"] = since
	_crop_node(node, crop)


func _crop_node(node: Node3D, crop: String) -> void:
	var m := MeshInstance3D.new()
	m.name = "Crop"
	m.mesh = _furniture_meshes["crop_" + crop]
	var leaf := _mat(Color(0.25, 0.55, 0.25), 0.8, 0.0)
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fruit := _mat(CROP_COLOURS[crop], 0.5, 0.0)
	fruit.emission_enabled = crop == "glow_tuber"
	fruit.emission = CROP_COLOURS[crop]
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, leaf if m.mesh.surface_get_material(i).resource_name == "Leaf" else fruit)
	m.position.y = SOIL_Y
	m.scale = Vector3.ONE * 0.1
	node.add_child(m)


## Grow every planted crop's look to how far it is at sky time `now`.
func show_growth(now: float) -> void:
	for key: String in pieces:
		var p: Dictionary = pieces[key]
		if not Farm.is_planter(p.kind) or not p.has("crop") or not _nodes.has(key):
			continue
		var crop := (_nodes[key] as Node3D).get_node_or_null("Crop") as Node3D
		if crop == null:
			_crop_node(_nodes[key], p.crop)
			crop = (_nodes[key] as Node3D).get_node("Crop")
		crop.scale = Vector3.ONE * lerpf(0.1, 1.0, Farm.growth(p.crop, p.since, now, p.kind))


func _machine(body: Node3D, kind: String, ghost: bool) -> void:
	if FURNITURE.has(kind):
		_furniture(body, kind, ghost)
		return
	match kind:
		"heater", "heater_2", "fusion_heater", "heater_3":
			# Higher tiers are bigger; the fusion heater burns blue-white, the Mk III violet.
			var s: float = {"heater": 1.0, "heater_2": 1.35, "fusion_heater": 1.8, "heater_3": 2.2}[kind]
			var hot: Color = {"fusion_heater": Color(0.6, 0.8, 1.0), "heater_3": Color(0.75, 0.4, 1.0)}.get(kind, Color(1.0, 0.35, 0.1))
			var model := _habitat_part("heater", ghost, hot)
			model.scale = Vector3.ONE * s
			body.add_child(model)
			_shape(body, Vector3(1.4, 0.5, 1.4) * s, Vector3(0, 0.25 * s, 0), ghost)
			if not ghost:
				var light := OmniLight3D.new()
				light.light_color = hot.lerp(Color.WHITE, 0.2)
				light.light_energy = 1.2 * s
				light.omni_range = 5.0 * s
				light.position.y = 1.0 * s
				body.add_child(light)
		"vent", "vent_2", "vent_3":
			var s: float = {"vent": 1.0, "vent_2": 1.5, "vent_3": 2.0}[kind]
			var model := _habitat_part("vent", ghost)
			model.scale = Vector3.ONE * s
			body.add_child(model)
			_shape(body, Vector3(1.36, 2.15, 1.36) * s, Vector3(0, 1.075 * s, 0), ghost)
			if not ghost:
				var plume := _plume()
				plume.position.y *= s
				body.add_child(plume)
		"vegetube", "tree_spreader":
			var tall := 1.4 if kind == "vegetube" else 2.4
			body.add_child(_habitat_part(kind, ghost))
			_shape(body, Vector3(0.9, tall + 0.3, 0.9), Vector3(0, (tall + 0.3) / 2, 0), ghost)
		"floodlight":
			body.add_child(_habitat_part("floodlight", ghost, FLOOD_COLOR))
			_shape(body, Vector3(0.5, VoidBuild.FLOODLIGHT_HEIGHT, 0.5), Vector3(0, VoidBuild.FLOODLIGHT_HEIGHT / 2, 0), ghost)
			if not ghost:
				# Straight down from the lamp head, wide enough to light FLOODLIGHT_REACH all round.
				var flood := SpotLight3D.new()
				flood.name = "Flood"
				flood.light_color = FLOOD_COLOR
				flood.position.y = VoidBuild.FLOODLIGHT_HEIGHT - 0.15
				flood.rotation.x = -PI / 2
				flood.spot_angle = rad_to_deg(atan(VoidBuild.FLOODLIGHT_REACH / flood.position.y)) + 4.0
				flood.spot_range = Vector2(VoidBuild.FLOODLIGHT_REACH, flood.position.y).length() + 2.0
				flood.spot_attenuation = 0.5
				flood.spot_angle_attenuation = 0.4
				flood.shadow_enabled = light_shadows
				body.add_child(flood)
				_floods.append(flood)
		"o2_relay":
			# A slim oxygen mast with a blue beacon, and a faint ring on the ground where it reaches.
			var mast := _habitat_part("o2_generator", ghost)
			mast.scale = Vector3(0.6, 1.4, 0.6)
			body.add_child(mast)
			_shape(body, Vector3(0.5, 1.8, 0.5), Vector3(0, 0.9, 0), ghost)
			if not ghost:
				var beacon := OmniLight3D.new()
				beacon.light_color = Color(0.4, 0.75, 1.0)
				beacon.light_energy = 1.5
				beacon.omni_range = 6.0
				beacon.position.y = 2.0
				body.add_child(beacon)
				body.add_child(_reach_ring(Expedition.RELAY_REACH, Color(0.4, 0.75, 1.0)))
		"sunshade":
			body.add_child(_habitat_part("sunshade", ghost))
			_shape(body, Vector3(1.3, 3.2, 1.3), Vector3(0, 1.6, 0), ghost)
		"biodome":
			body.add_child(_habitat_part("biodome", ghost))
			_shape(body, Vector3(1.4, 2.6, 1.4), Vector3(0, 1.3, 0), ghost)
		"insect_hive":
			body.add_child(_habitat_part("insect_hive", ghost, Color(1.0, 0.6, 0.15)))
			_shape(body, Vector3(1.2, 2.4, 1.2), Vector3(0, 1.2, 0), ghost)
		"fish_farm":
			body.add_child(_habitat_part("fish_farm", ghost))
			_shape(body, Vector3(2.0, 1.0, 2.0), Vector3(0, 0.4, 0), ghost)
		"animal_feeder":
			body.add_child(_habitat_part("animal_feeder", ghost))
			_shape(body, Vector3(1.8, 2.8, 1.6), Vector3(0, 1.4, 0), ghost)
		"algae_generator":
			body.add_child(_habitat_part("algae_generator", ghost))
			_shape(body, Vector3(1.4, 1.4, 0.8), Vector3(0, 0.95, 0), ghost)


## A faint ring on the ground `radius` metres out, laid as a decal so it follows the slope.
func _reach_ring(radius: float, color: Color) -> Decal:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.94, 0.97, 1.0])
	g.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.0), Color(color, 0.7), Color(color, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 512
	tex.height = 512
	var ring := Decal.new()
	ring.texture_albedo = tex
	ring.size = Vector3(radius * 2.0, 4.0, radius * 2.0)
	return ring


## The habitat devices' meshes from art/habitat.glb (tools/blender/habitat.py), loaded once.
static var _habitat_meshes := {}


## An instance of habitat device `mesh_name`, painted by material slot, its coils glowing `coil`.
func _habitat_part(mesh_name: String, ghost: bool, coil := Color(1.0, 0.35, 0.1)) -> MeshInstance3D:
	if _habitat_meshes.is_empty():
		var scene := (preload("res://art/habitat.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_habitat_meshes[String(mi.name)] = mi.mesh
		scene.free()
	assert(_habitat_meshes.has(mesh_name), "habitat.glb has no %s (has %s)" % [mesh_name, _habitat_meshes.keys()])
	var hot := _mat(coil, 0.4, 0.0)
	hot.emission_enabled = true
	hot.emission = coil
	hot.emission_energy_multiplier = 3.0
	var glass := _mat(Color(0.7, 0.95, 0.8, 0.3), 0.05, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tank := _mat(Color(0.3, 0.9, 0.4, 0.55), 0.1, 0.0)
	tank.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tank.emission_enabled = true
	tank.emission = Color(0.2, 0.8, 0.3)
	tank.emission_energy_multiplier = 0.7
	var leaf := _mat(Color(0.25, 0.6, 0.25), 0.8, 0.0)
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paint := {"Panel": _mats.panel, "Dark": _mats.dark, "Trim": _mats.trim, "Glow": _mats.glow, "Coil": hot,
		"Glass": glass, "Leaf": leaf, "Tank": tank}
	var m := MeshInstance3D.new()
	m.mesh = _habitat_meshes[mesh_name]
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh_name])
		m.set_surface_override_material(i, GHOST if ghost else paint[slot])
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m


## Factory pieces, built facing +z (their output side): a belt with sliding chevrons; machines as
## housings with a coloured band and an orange output hatch; a miner with a drill head down; panels and
## a turbine for power.
func _factory_piece(body: Node3D, kind: String, ghost: bool, turn: int) -> void:
	var c := VoidBuild.CELL
	match kind:
		"belt", "fast_belt", "rapid_belt":
			var m := ShaderMaterial.new()
			m.shader = preload("res://game/belt.gdshader")
			m.set_shader_parameter("speed", Factory.BELT_SPEEDS[kind])
			if kind != "belt":
				m.set_shader_parameter("stripe", Color(0.3, 0.7, 1.0) if kind == "fast_belt" else Color(0.85, 0.35, 1.0))
			if turn == 0:
				body.add_child(_machine_part("belt", _power_paint(), ghost))
				_shape(body, Vector3(c * 0.9, 0.25, c), Vector3(0, 0.125, 0), ghost)
				var top := PlaneMesh.new()
				top.size = Vector2(c * 0.7, c)
				_mesh(body, top, Vector3(0, 0.26, 0), m, ghost)
			else:
				# A corner: open at the side it's fed from and at the front, chevrons running round it.
				body.add_child(_machine_part("belt_corner_r" if turn > 0 else "belt_corner_l", _power_paint(), ghost))
				_shape(body, Vector3(c * 0.95, 0.25, c * 0.95), Vector3(turn * c * 0.025, 0.125, c * 0.025), ghost)
				var front := PlaneMesh.new()
				front.size = Vector2(c * 0.7, c * 0.5)
				_mesh(body, front, Vector3(0, 0.26, c * 0.25), m, ghost)
				var side := PlaneMesh.new()
				side.size = Vector2(c * 0.7, c * 0.5)
				var arm := MeshInstance3D.new()
				arm.mesh = side
				arm.material_override = m
				arm.position = Vector3(turn * c * 0.25, 0.26, 0)
				arm.rotation.y = -turn * PI / 2
				body.add_child(arm)
		"terminal":
			body.add_child(_machine_part("terminal", _power_paint(), ghost))
			_shape(body, Vector3(c * 0.8, 1.9, c * 0.8), Vector3(0, 0.95, 0), ghost)
		"beacon":
			# Every part, the ghost showing what it will be; a placed one shows the phases paid.
			for part: String in Beacon.parts(Beacon.PHASES.size()):
				var m := _machine_part(part, _power_paint(), ghost)
				m.name = part
				body.add_child(m)
			_shape(body, Vector3(c * 0.95, 0.3, c * 0.95), Vector3(0, 0.15, 0), ghost)
			if not ghost:
				_beacon_look(body)
		"splitter", "merger":
			body.add_child(_machine_part(kind, _power_paint(), ghost))
			_shape(body, Vector3(c * 0.8, 0.9, c * 0.8), Vector3(0, 0.45, 0), ghost)
			if not ghost:
				# Chevrons running over the lid the way items go: out to the sides from a splitter, in to a merger.
				var flow := ShaderMaterial.new()
				flow.shader = preload("res://game/belt.gdshader")
				flow.set_shader_parameter("speed", 0.35)
				flow.set_shader_parameter("stripe", Color(0.95, 0.75, 0.2) if kind == "splitter" else Color(0.3, 0.85, 0.95))
				for side: int in [-1, 1]:
					var lid := PlaneMesh.new()
					lid.size = Vector2(c * 0.22, c * 0.32)
					var arm := MeshInstance3D.new()
					arm.mesh = lid
					arm.material_override = flow
					arm.position = Vector3(side * c * 0.2, 0.92, 0)
					arm.rotation.y = side * PI / 2 * (1.0 if kind == "splitter" else -1.0)
					body.add_child(arm)
		"lift":
			# A tower up to the next storey's deck (tools/blender/lift.py), its trays climbing inside.
			body.add_child(_machine_part("lift", _power_paint(), ghost))
			_shape(body, Vector3(c * 0.8, VoidBuild.WALL_HEIGHT + 0.3, c * 0.8), Vector3(0, (VoidBuild.WALL_HEIGHT + 0.3) / 2, 0), ghost)
			if not ghost:
				# Two trays riding the tower, one going up as the other comes down, while it has power.
				for i in 2:
					var tray := MeshInstance3D.new()
					tray.name = "Tray%d" % i
					var slab := BoxMesh.new()
					slab.size = Vector3(c * 0.5, 0.06, c * 0.5)
					tray.mesh = slab
					tray.material_override = _mats.trim
					tray.position = Vector3(0, 0.3, 0)
					body.add_child(tray)
				_status_lamp(body, VoidBuild.WALL_HEIGHT + 0.35)
		"landing_pad":
			body.add_child(_machine_part("landing_pad", _power_paint(), ghost))
			_shape(body, Vector3(c * 0.95, 0.3, c * 0.95), Vector3(0, 0.15, 0), ghost)
			if not ghost:
				body.add_child(rocket())
		"battery", "solar_panel":
			body.add_child(_machine_part(kind, _power_paint(), ghost))
			if kind == "battery":
				_shape(body, Vector3(c * 0.7, 1.4, c * 0.5), Vector3(0, 0.7, 0), ghost)
			else:
				_shape(body, Vector3(0.2, 1.2, 0.2), Vector3(0, 0.6, 0), ghost)
		"geothermal":
			body.add_child(_machine_part("geothermal", _power_paint(), ghost))
			_shape(body, Vector3(c * 0.8, 2.6, c * 0.8), Vector3(0, 1.3, 0), ghost)
		"wind_turbine":
			body.add_child(_machine_part("wind_turbine", _power_paint(), ghost))
			_shape(body, Vector3(0.5, 7.0, 0.5), Vector3(0, 3.5, 0), ghost)
			var rotor := _machine_part("turbine_rotor", _power_paint(), ghost)
			rotor.name = "Rotor"
			rotor.position = Vector3(0, 6.7, 0.35)
			body.add_child(rotor)
		_:
			var band: Color = {"miner": Color(0.85, 0.65, 0.2), "smelter_m": Color(0.9, 0.35, 0.15), "constructor": Color(0.3, 0.6, 0.9), "assembler": Color(0.5, 0.85, 0.4), "chest": Color(0.6, 0.6, 0.62), "big_chest": Color(0.35, 0.4, 0.48), "sink": Color(0.95, 0.45, 0.75),
				"miner_2": Color(0.3, 0.75, 0.85), "miner_3": Color(0.75, 0.4, 0.9), "foundry": Color(0.95, 0.75, 0.2), "manufacturer": Color(0.9, 0.9, 0.95), "refinery": Color(0.55, 0.35, 0.85), "packager": Color(0.2, 0.7, 0.6),
				"blender": Color(0.35, 0.8, 0.95), "converter": Color(0.95, 0.55, 0.2), "accelerator": Color(0.85, 0.75, 0.2), "encoder": Color(0.65, 0.55, 0.95), "cryo_plant": Color(0.6, 0.9, 1.0),
				"fuel_generator": Color(0.85, 0.2, 0.2), "fission_plant": Color(0.3, 0.9, 0.35)}[kind]
			var h := 1.37 if kind == "chest" else 1.8
			# The housing modelled in Blender (tools/blender/machines.py), its band in the machine's colour.
			var paint := {"Panel": _mats.panel, "Dark": _mats.dark, "Trim": _mats.trim, "Glow": _mats.glow, "Band": _mat(band, 0.5, 0.0)}
			# Rime's cryo plant wears the blender's housing and head in frost blue (no model of its own).
			body.add_child(_machine_part("miner" if Factory.is_miner(kind) else ("blender" if kind == "cryo_plant" else kind), paint, ghost))
			if kind == "fission_plant":
				# A cooling tower beside the reactor housing, standing over the next cell's corner.
				body.add_child(_machine_part("cooling_tower", paint, ghost))
			_shape(body, Vector3(c * 0.85, h, c * 0.85), Vector3(0, h / 2, 0), ghost)
			if ghost:
				return
			if not Factory.is_store(kind):
				_status_lamp(body, h)
			# Exhaust while at work: smoke from a furnace's flue, steam off the reactor's cooling tower,
			# bubbles boiling in the refinery's, blender's and cryo plant's vats.
			match kind:
				"smelter_m", "foundry", "fuel_generator":
					_exhaust(body, Vector3(-c * 0.25, h + 0.25, -c * 0.2), Color(0.22, 0.2, 0.19, 0.55), 0.35, 1.0, 3.0)
				"fission_plant":
					_exhaust(body, Vector3(c * 0.5, 4.2, c * 0.5), Color(0.9, 0.92, 0.95, 0.45), 0.6, 0.8, 4.0)
				"refinery", "cryo_plant", "blender":
					var tint := Color(0.7, 0.5, 1.0, 0.8) if kind == "refinery" else Color(0.6, 0.95, 1.0, 0.8)
					_exhaust(body, Vector3(0, h + 0.05, 0), tint, 0.07, 0.6, 1.2)
			# Working parts, named so _process can move them while the machine runs.
			match "miner" if Factory.is_miner(kind) else kind:
				"miner":
					# An auger turning in the derrick over the housing: it spins and bobs as it bites.
					var spin := Node3D.new()
					spin.name = "Spin"
					body.add_child(spin)
					var auger := _machine_part("miner_drill", paint, false)
					auger.position.y = h + 0.4
					spin.add_child(auger)
				"blender", "converter", "accelerator", "encoder", "cryo_plant":
					# v11 J8: the moving part modelled where it sits (tools/blender/late_machines.py): the
					# blender's drive head, the converter's rings, the accelerator's particle bunch and the
					# encoder's halo, all turning about the cell's upright while the machine runs.
					var part: String = {"blender": "blender_head", "converter": "converter_rings", "accelerator": "accelerator_bunch", "encoder": "encoder_halo", "cryo_plant": "blender_head"}[kind]
					var mover := _machine_part(part, paint, false)
					mover.name = "Spin"
					body.add_child(mover)
				"smelter_m", "foundry", "fuel_generator", "fission_plant", "refinery":
					# A furnace mouth under the hood that glows and flickers while it smelts.
					# The fission plant's core shows Cherenkov green-blue, the furnaces fire orange.
					var hot := Color(0.3, 1.0, 0.75) if kind == "fission_plant" else Color(1.0, 0.45, 0.12)
					var glow := _mat(hot, 0.5, 0.0)
					glow.emission_enabled = true
					glow.emission = hot
					glow.emission_energy_multiplier = 0.3
					var mouth := MeshInstance3D.new()
					mouth.name = "Glow"
					var box := BoxMesh.new()
					box.size = Vector3(0.6, 0.35, 0.04)
					mouth.mesh = box
					mouth.material_override = glow
					mouth.position = Vector3(0, 1.0, c * 0.43)
					body.add_child(mouth)
				"constructor", "packager":
					# A press head in the gantry that stamps down onto the work (the packager's fills canisters).
					var press := _machine_part(kind + ("_press" if kind == "constructor" else "_head"), paint, false)
					press.name = "Press"
					press.position = Vector3(0, PRESS_TOP, 0)
					body.add_child(press)
				"manufacturer":
					# The tool head turning under the gantry.
					var head := _machine_part("manufacturer_head", paint, false)
					head.name = "Spin"
					head.position = Vector3(0, 2.76, 0)
					body.add_child(head)
				"assembler":
					# Two arms turning over the top, placing parts.
					var spin := _machine_part("assembler_arms", paint, false)
					spin.name = "Spin"
					spin.position = Vector3(0, 1.95, 0)
					body.add_child(spin)


## The modelled walls from art/base_pieces.glb (tools/blender/base_pieces.py), by piece kind, loaded once.
static var _wall_meshes := {}


## An instance of base piece `mesh_name` (a wall, window, airlock, floor, roof or roof lamp), painted by material slot, or all ghost.
func _wall_part(mesh_name: String, ghost: bool) -> MeshInstance3D:
	if _wall_meshes.is_empty():
		var scene := (preload("res://art/base_pieces.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_wall_meshes[String(mi.name)] = mi.mesh
		scene.free()
	assert(_wall_meshes.has(mesh_name), "base_pieces.glb has no %s (has %s)" % [mesh_name, _wall_meshes.keys()])
	var paint := {"Panel": _mats.plain_panel, "Dark": _mats.plain_dark, "Trim": _mats.trim, "Glow": _mats.glow, "Glass": _mats.glass, "Lamp": _mats.lamp}
	var m := MeshInstance3D.new()
	m.mesh = _wall_meshes[mesh_name]
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh_name])
		m.set_surface_override_material(i, GHOST if ghost else paint[slot])
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m


## Paint for the power pieces' material slots.
func _power_paint() -> Dictionary:
	return {"Panel": _mats.panel, "Dark": _mats.dark, "Trim": _mats.trim, "Band": _mats.trim, "Glow": _mats.glow,
		"Cell": _mat(Color(0.1, 0.14, 0.3), 0.15, 0.6)}


## The constructor's press head at rest, before it stamps down.
const PRESS_TOP := 2.3
## The machine meshes from art/machines.glb by name, loaded once.
static var _machine_meshes := {}

## The mesh "item_<shape>" in art/machines.glb that items of Items.belt_shape `shape` ride belts as.
static func item_mesh(shape: String) -> Mesh:
	_load_machine_meshes()
	assert(_machine_meshes.has("item_" + shape), "machines.glb has no item_%s" % shape)
	return _machine_meshes["item_" + shape]


static func _load_machine_meshes() -> void:
	if not _machine_meshes.is_empty():
		return
	# The Beacon's parts (tools/blender/beacon.py), the refinery and packager (tools/blender/refinery.py), the
	# late-game chain's machines (tools/blender/late_machines.py) and the conveyor lift (tools/blender/lift.py)
	# are machine parts too.
	for glb: PackedScene in [preload("res://art/machines.glb"), preload("res://art/beacon.glb"), preload("res://art/refinery.glb"), preload("res://art/late_machines.glb"), preload("res://art/lift.glb")]:
		var scene := glb.instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_machine_meshes[String(mi.name)] = mi.mesh
		scene.free()


## The Beacon's phases paid (set by Main): its model shows the parts paid for, and the light once lit.
var beacon_phase := 0:
	set(v):
		beacon_phase = v
		for key: String in pieces:
			if pieces[key].kind == "beacon" and _nodes.has(key):
				_beacon_look(_nodes[key])

## How tall the Beacon's lattice stands (tools/blender/beacon.py TOP) and how far its light reaches up.
const BEACON_TOP := 15.0
const BEACON_BEAM := 400.0


## Show the Beacon `body`'s parts for beacon_phase; the mast stands solid once built; lit, a beam of light
## goes up from its crown.
func _beacon_look(body: Node3D) -> void:
	var shown := Beacon.parts(beacon_phase)
	for part: String in Beacon.parts(Beacon.PHASES.size()):
		(body.get_node(part) as Node3D).visible = shown.has(part)
	var mast := body.get_node_or_null("Mast") as CollisionShape3D
	if shown.has("beacon_lattice") and mast == null:
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, BEACON_TOP, 1.0)
		mast = CollisionShape3D.new()
		mast.name = "Mast"
		mast.shape = box
		mast.position.y = BEACON_TOP / 2.0 + 0.3
		body.add_child(mast)
	var beam := body.get_node_or_null("Beam") as Node3D
	if Beacon.lit(beacon_phase) and beam == null:
		beam = Node3D.new()
		beam.name = "Beam"
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.6
		shaft.bottom_radius = 0.25
		shaft.height = BEACON_BEAM
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.albedo_color = Color(0.3, 0.95, 0.85, 0.35)
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh(beam, shaft, Vector3(0, BEACON_TOP + 2.5 + BEACON_BEAM / 2.0, 0), glow, false)
		(beam.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.position.y = BEACON_TOP + 2.6
		light.omni_range = 30.0
		light.light_energy = 4.0
		light.light_color = Color(0.4, 1.0, 0.9)
		beam.add_child(light)
		body.add_child(beam)


## An instance of machine part `mesh_name`, painted by material slot from `paint`, or all ghost.
func _machine_part(mesh_name: String, paint: Dictionary, ghost: bool) -> MeshInstance3D:
	_load_machine_meshes()
	assert(_machine_meshes.has(mesh_name), "machines.glb has no %s (has %s)" % [mesh_name, _machine_meshes.keys()])
	var m := MeshInstance3D.new()
	m.mesh = _machine_meshes[mesh_name]
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh_name])
		m.set_surface_override_material(i, GHOST if ghost else paint[slot])
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m


## A cargo rocket (modelled in tools/blender/machines.py): an egg-shaped white capsule, a red nose, four red legs.
## Stands on its pad; flies off on launch.
func rocket() -> Node3D:
	var r := Node3D.new()
	r.name = "Rocket"
	var paint := _power_paint()
	paint.Band = _mat(Color(0.8, 0.2, 0.15), 0.5, 0.0)
	var model := _machine_part("rocket", paint, false)
	model.position.y = 0.3
	r.add_child(model)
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
	# The stack's mouth: VENT_TOP in tools/blender/habitat.py.
	p.position.y = 2.1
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
	# v12 T2: asked several times a frame (power, terraforming, life support) over every piece; the
	# answer is kept until a piece changes or the next frame.
	var memo_key := "count:%d" % table.hash()
	var known: Variant = _memo_get(memo_key)
	if known != null:
		return known
	var out := {}
	for key: String in pieces:
		var kind: String = pieces[key].kind
		if table.has(kind) and not is_offline(key):
			out[kind] = int(out.get(kind, 0)) + 1
	_memo[memo_key] = out
	return out


## Whether piece `kind` takes or makes factory power, so it hangs on the cable network.
static func _powered(kind: String) -> bool:
	return Factory.SOURCES.has(kind) or Factory.GENERATORS.has(kind) or kind == "battery" \
		or (Factory.MACHINES.has(kind) and float(Factory.MACHINES[kind].power) > 0.0)


## A small lamp on a machine's top front corner, lit by how it fares (see _update_lamps).
func _status_lamp(body: Node3D, h: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.25, 0.05)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.15)
	m.emission_energy_multiplier = 3.0
	var bulb := MeshInstance3D.new()
	bulb.name = "Lamp"
	var s := SphereMesh.new()
	s.radius = 0.08
	s.height = 0.16
	s.radial_segments = 8
	s.rings = 4
	bulb.mesh = s
	bulb.material_override = m
	var c := VoidBuild.CELL
	bulb.position = Vector3(c * 0.32, h + 0.08, c * 0.32)
	body.add_child(bulb)
	body.set_meta("lamp", m)


## Particles that rise off a working machine, named "Smoke": smoke, steam or bubbles (`size` a puff's
## radius, `speed` how fast it rises, `life` how long one lasts).
func _exhaust(body: Node3D, at: Vector3, color: Color, size: float, speed: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.emitting = false
	p.amount = 18 if size > 0.2 else 10
	p.lifetime = life
	p.position = at
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.15, 0.05, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1.0, 1.0 if size > 0.2 else 0.2))
	p.scale_amount_curve = curve
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = size
	puff.height = size * 2.0
	puff.radial_segments = 8
	puff.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	puff.material = m
	p.mesh = puff
	body.add_child(p)


## Green while a machine works, yellow while it waits on input or on room for its output, red without
## power or knocked offline; its smoke, steam or bubbles follow whether it works.
func _update_lamps() -> void:
	for key: String in _nodes:
		var n := _nodes[key] as Node3D
		if not n.has_meta("lamp"):
			continue
		var kind: String = pieces[key].kind
		var at_work := working.has(key)
		var draws := Factory.MACHINES.has(kind) and float(Factory.MACHINES[kind].power) > 0.0
		var color := Color(1.0, 0.75, 0.15)
		if is_offline(key) or (draws and power <= 0.01):
			color = Color(1.0, 0.15, 0.1)
			at_work = false
		elif at_work or kind == "lift":
			color = Color(0.25, 1.0, 0.35)
		var m := n.get_meta("lamp") as StandardMaterial3D
		m.emission = color
		m.albedo_color = color * 0.3
		var smoke := n.get_node_or_null("Smoke") as CPUParticles3D
		if smoke and smoke.emitting != at_work:
			smoke.emitting = at_work


## Cables reach no further than this (m); a piece farther from the network stands on its own.
const CABLE_REACH := 40.0
const CABLE_SEGMENTS := 6


## Cables from every powered piece into the network: the power sources join their nearest neighbour,
## then each machine hangs on the nearest piece already joined (a spanning tree, so lines run machine to
## machine as a grid would), sagging between, each drawn as a few straight runs in one MultiMesh.
func _rebuild_cables() -> void:
	_cables_dirty = false
	if _cables == null:
		_cables = MultiMeshInstance3D.new()
		_cables.name = "Cables"
		_cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var tube := CylinderMesh.new()
		tube.top_radius = 0.03
		tube.bottom_radius = 0.03
		tube.height = 1.0
		tube.radial_segments = 5
		tube.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.07, 0.07, 0.08)
		m.roughness = 0.6
		tube.material = m
		mm.mesh = tube
		_cables.multimesh = mm
		add_child(_cables)
	var joined: Array[Vector3] = []
	var waiting: Array[Vector3] = []
	for key: String in pieces:
		var kind: String = pieces[key].kind
		if not _powered(kind) or not _nodes.has(key):
			continue
		var top := (_nodes[key] as Node3D).position + Vector3(0, _cable_height(kind), 0)
		if Factory.SOURCES.has(kind) or Factory.GENERATORS.has(kind) or kind == "battery":
			joined.append(top)
		else:
			waiting.append(top)
	var runs: Array = []
	for i in range(1, joined.size()):
		var best := joined[0]
		for j in i:
			if joined[j].distance_squared_to(joined[i]) < best.distance_squared_to(joined[i]):
				best = joined[j]
		if joined[i].distance_to(best) < CABLE_REACH:
			runs.append([best, joined[i]])
	while not waiting.is_empty() and not joined.is_empty():
		var pick := 0
		var from := joined[0]
		var d := INF
		for i in waiting.size():
			for p: Vector3 in joined:
				var dd := p.distance_squared_to(waiting[i])
				if dd < d:
					d = dd
					pick = i
					from = p
		var to := waiting[pick]
		waiting.remove_at(pick)
		if sqrt(d) < CABLE_REACH:
			runs.append([from, to])
			joined.append(to)
	var segs: Array[Transform3D] = []
	for r: Array in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var sag := clampf(a.distance_to(b) * 0.06, 0.05, 0.8)
		var prev := a
		for s in range(1, CABLE_SEGMENTS + 1):
			var t := float(s) / CABLE_SEGMENTS
			var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
			var along := p - prev
			if along.length() > 0.001:
				var up := along.normalized()
				var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
				segs.append(Transform3D(Basis(side, up * along.length(), up.cross(side)), (prev + p) * 0.5))
			prev = p
	var mm := _cables.multimesh
	mm.instance_count = segs.size()
	for i in segs.size():
		mm.set_instance_transform(i, segs[i])


## Where on a piece of `kind` its cable meets it, above its foot (m).
static func _cable_height(kind: String) -> float:
	match kind:
		"solar_panel":
			return 1.1
		"wind_turbine":
			return 1.2
		"battery":
			return 1.45
		"geothermal":
			return 2.6
		"lift":
			return VoidBuild.WALL_HEIGHT + 0.3
	return 1.85


## Wind turbines turn; airlock doors open and close; lamps show how machines fare; cables follow the
## network.
func _process(delta: float) -> void:
	_clock += delta
	_slide_doors(delta)
	if _cables_dirty:
		_rebuild_cables()
	_lamp_clock -= delta
	if _lamp_clock <= 0.0:
		_lamp_clock = 0.25
		_update_lamps()
	_update_ceiling_lamps()
	for key: String in working:
		if not _nodes.has(key):
			continue
		var n := _nodes[key] as Node
		var spin := n.get_node_or_null("Spin") as Node3D
		if spin:
			var miner := Factory.is_miner(pieces[key].kind)
			spin.rotation.y += delta * (9.0 * Factory.MINER_TIER.get(pieces[key].kind, 0) if miner else 1.6)
			if miner:
				spin.position.y = -0.08 * absf(sin(_clock * 6.0))
		var press := n.get_node_or_null("Press") as Node3D
		if press:
			press.position.y = PRESS_TOP - 0.45 * pow(absf(sin(_clock * 2.5)), 6.0)
		var glow := n.get_node_or_null("Glow") as MeshInstance3D
		if glow:
			(glow.material_override as StandardMaterial3D).emission_energy_multiplier = 2.2 + 0.6 * sin(_clock * 13.0) * sin(_clock * 7.0)
	if _movers_dirty or _movers.size() > 0 and not _nodes.has(_movers[0]):
		_movers_dirty = false
		_movers.clear()
		for key: String in _nodes:
			if pieces.has(key) and (pieces[key].kind == "wind_turbine" or pieces[key].kind == "lift"):
				_movers.append(key)
	for key: String in _movers:
		if not _nodes.has(key) or not pieces.has(key):
			continue
		var kind: String = pieces[key].kind
		if kind == "wind_turbine":
			var rotor := (_nodes[key] as Node).get_node_or_null("Rotor") as Node3D
			if rotor:
				rotor.rotation.z += delta * 1.5
		elif kind == "lift" and power > 0.01 and not is_offline(key):
			# The trays ride the tower in turn, one going up while the other comes down.
			var n := _nodes[key] as Node
			for i in 2:
				var tray := n.get_node_or_null("Tray%d" % i) as Node3D
				if tray:
					var phase := fmod(_clock * 0.35 + i * 0.5, 1.0)
					tray.position.y = 0.3 + VoidBuild.WALL_HEIGHT * (1.0 - absf(phase * 2.0 - 1.0))


## Each airlock door eases open while someone stands within DOOR_REACH of it, and shut once they've gone.
func _slide_doors(delta: float) -> void:
	_doors = _doors.filter(func(d: Variant) -> bool: return is_instance_valid(d))
	for door: Node3D in _doors:
		var near := people.any(func(p: Vector3) -> bool: return door.global_position.distance_to(p) <= DOOR_REACH)
		# The cycle: someone near, the lights blink amber for CYCLE_SECONDS (the chamber equalising), then
		# the leaves part; gone, they close and the lights settle back to green.
		var wait := float(door.get_meta("wait", 0.0))
		wait = minf(wait + delta, CYCLE_SECONDS) if near else 0.0
		door.set_meta("wait", wait)
		var left := door.get_node("LeafL") as Node3D
		var open := move_toward(-left.position.x / DOOR_SLIDE, 1.0 if near and wait >= CYCLE_SECONDS else 0.0, delta / DOOR_SECONDS)
		var lights := door.get_meta("lights", null) as StandardMaterial3D
		if lights:
			var cycling := (near and wait < CYCLE_SECONDS) or (open > 0.0 and open < 1.0)
			var blink := 0.35 + 0.65 * float(fmod(_clock, 0.3) < 0.15) if cycling else 1.0
			var colour := CYCLE_AMBER if cycling or open > 0.0 else Color(0.3, 1.0, 0.8)
			lights.emission = colour
			lights.albedo_color = colour
			lights.emission_energy_multiplier = 2.0 * blink
		left.position.x = -open * DOOR_SLIDE
		(door.get_node("LeafR") as Node3D).position.x = open * DOOR_SLIDE
		# The bar drops as the leaves part, so whoever is let in isn't stopped by it.
		var bar := door.get_node_or_null("Bar") as StaticBody3D
		if bar:
			bar.collision_layer = CREATURE_BAR if open < 0.3 else 0
		# The air curtain shows while the door stands open beside a room with air.
		var shimmer := door.get_node_or_null("Shimmer") as Node3D
		if shimmer:
			shimmer.visible = open > 0.05 and bool(shimmer.get_meta("aired", false))


## How far open the airlock door at `key` is (0 shut … 1 open); read by checks.
func door_open(key: String) -> float:
	return -((_nodes[key] as Node).get_node("LeafL") as Node3D).position.x / DOOR_SLIDE


## Floodlights shine as brightly as their power is met (0 … 1), shadowed when `shadows`.
func set_floodlights(share: float, shadows: bool) -> void:
	light_shadows = shadows
	_floods = _floods.filter(func(f: Variant) -> bool: return is_instance_valid(f))
	for f: SpotLight3D in _floods:
		f.light_energy = FLOOD_ENERGY * share
		f.visible = share > 0.0
		f.shadow_enabled = shadows


func _refresh_rooms() -> void:
	var dirs := {}
	for key: String in pieces:
		if key.begins_with("stair:"):
			dirs[key] = int(pieces[key].get("dir", 0))
	rooms = VoidBuild.rooms(_kinds(), dirs)
	_refresh_shimmers()


## Every doorway and airlock with a room holding air on either side shows its shimmer (an airlock's only
## while its door stands open, in _slide_doors).
func _refresh_shimmers() -> void:
	var aired := {}
	for room: Dictionary in rooms:
		if room.air:
			for spot: Vector3i in room.spots:
				aired[spot] = true
	for key: String in _shimmers:
		var quad := _shimmers[key] as Node3D
		if not is_instance_valid(quad):
			continue
		var parts := key.split(":")
		var x := int(parts[1])
		var z := int(parts[2])
		var lv := VoidBuild.level_of(key)
		var sides := [Vector3i(x, lv, z - 1), Vector3i(x, lv, z)] if parts[0] == "h" else [Vector3i(x - 1, lv, z), Vector3i(x, lv, z)]
		quad.set_meta("aired", aired.has(sides[0]) or aired.has(sides[1]))
		quad.visible = quad.get_meta("aired") and pieces.get(key, {}).get("kind", "") != "airlock"


## A doorway's shimmer quad (hidden until _refresh_shimmers finds air beside it), `size` the opening's
## width and height.
func _shimmer(body: Node3D, key: String, size: Vector2) -> void:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	quad.mesh = mesh
	quad.position = Vector3(0, size.y / 2, 0)
	quad.material_override = _shimmer_material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.name = "Shimmer"
	quad.visible = false
	quad.set_meta("aired", false)
	body.add_child(quad)
	_shimmers[key] = quad


## The material every doorway's shimmer shares (Main has BreathFx grey it by the air, v14 W5).
static func shimmer_material() -> ShaderMaterial:
	return _shimmer_material


static func _make_shimmer() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/air_shimmer.gdshader")
	return m


## A piece just built goes up: its parts rise RISE_DROP into place, a band of light climbing them, the
## glow fading behind. Only the look moves; its collision stands where it belongs from the start.
func rise(key: String) -> Tween:
	if not _nodes.has(key):
		return null
	var node := _nodes[key] as Node3D
	if not node.is_inside_tree():
		return null
	# What it wears once risen: the snow, unless it stands under cover (v14 Z4).
	var rest: Material = null if VoidBuild.sheltered(key, pieces) else Snowfall.rest()
	var parts: Array[Node3D] = []
	var homes: Array[Vector3] = []
	var glow := _glow_material(Color(0.35, 0.95, 1.0))
	for child: Node in node.get_children():
		if child is MeshInstance3D and child.name != "Shimmer":
			parts.append(child)
			homes.append((child as Node3D).position)
			(child as MeshInstance3D).material_overlay = glow
	if parts.is_empty():
		return null
	var tween := node.create_tween()
	tween.tween_method(func(t: float) -> void:
		var e := 1.0 - pow(1.0 - t, 3.0)
		for i in parts.size():
			if is_instance_valid(parts[i]):
				parts[i].position = homes[i] - Vector3(0, RISE_DROP * (1.0 - e), 0)
				parts[i].scale = Vector3.ONE * lerpf(0.94, 1.0, e)
		glow.set_shader_parameter("progress", t)
		glow.set_shader_parameter("fade", 1.0 - t * t), 0.0, 1.0, RISE_SECONDS)
	tween.tween_callback(func() -> void:
		for p: Node3D in parts:
			if is_instance_valid(p):
				(p as MeshInstance3D).material_overlay = rest)
	return tween


## v14 Z4: a roof or floor put up or taken down at `key` shelters or bares what stands on its cell under
## it: the snow comes off or goes back on (VoidBuild.sheltered).
func _resnow_under(key: String) -> void:
	if not Snowfall.on or not key.get_slice(":", 0) in ["roof", "cell"]:
		return
	var c := VoidBuild._cell_from(key)
	for k: String in _nodes:
		if VoidBuild._cell_from(k) == c and k.get_slice(":", 0) in ["cell", "device", "fac", "roof"] and k != key:
			if VoidBuild.sheltered(k, pieces):
				Snowfall.strip(_nodes[k])
			else:
				Snowfall.dress(_nodes[k])


## A removed piece, already gone from the base: it stops being solid, sinks and shrinks with a warm glow
## running down it and a puff of dust, then is freed.
func crumble(node: Node3D) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	var glow := _glow_material(Color(1.0, 0.55, 0.2))
	var parts: Array[Node3D] = []
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_overlay = glow
		parts.append(child)
	for light: Node in node.find_children("*", "Light3D", true, false):
		(light as Light3D).visible = false
	var dust := _crumble_dust()
	node.add_child(dust)
	dust.emitting = true
	var start := node.position
	var tween := node.create_tween()
	tween.tween_method(func(t: float) -> void:
		node.position = start - Vector3(0, 0.35 * t * t, 0)
		for p: Node3D in parts:
			if is_instance_valid(p):
				p.scale = Vector3.ONE * lerpf(1.0, 0.7, t)
		glow.set_shader_parameter("progress", 1.0 - t)
		glow.set_shader_parameter("fade", 1.0 - t), 0.0, 1.0, CRUMBLE_SECONDS)
	tween.tween_callback(node.queue_free)


func _glow_material(colour: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("progress", 0.0)
	m.set_shader_parameter("fade", 1.0)
	return m


func _crumble_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 28
	p.lifetime = 1.1
	p.position.y = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.9, 0.6, 0.3)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -4.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.color = Color(0.62, 0.6, 0.56, 0.7)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.09, 0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	chip.material = m
	p.mesh = chip
	return p


## The ceiling lamps follow the power and the dark: off with no power, dim by day, full at night, and
## they flicker when less than LAMP_FLICKER_BELOW of the power is met. `night` 0 (day) … 1 (night).
func set_lamps(share: float, night: float) -> void:
	_lamp_share = share
	_lamp_night = night


func _lamp_energy(flicker: float) -> float:
	if _lamp_share <= 0.0:
		return 0.0
	var e := LAMP_ENERGY * lerpf(LAMP_DAY, 1.0, _lamp_night) * clampf(_lamp_share * 1.4, 0.2, 1.0)
	return e * (1.0 - flicker)


## How much of a lamp's light a brown-out takes this instant (0 … 1): steady above LAMP_FLICKER_BELOW,
## more stutter the less power is met. Each lamp keys its own seed so the room doesn't blink as one.
func _flicker(seed: float) -> float:
	if _lamp_share >= LAMP_FLICKER_BELOW or _lamp_share <= 0.0:
		return 0.0
	var strain := 1.0 - _lamp_share / LAMP_FLICKER_BELOW
	var n := sin(_clock * 23.0 + seed * 7.1) * sin(_clock * 9.3 + seed * 3.7) * sin(_clock * 2.1 + seed)
	return clampf(n * 1.6 * strain + (0.85 * strain if fmod(_clock + seed, 3.0) < 0.12 * strain else 0.0), 0.0, 0.95)


func _update_ceiling_lamps() -> void:
	# v12 T2: steady lamps (no brown-out flicker) only need a look a few times a second.
	var flickering := _lamp_share > 0.0 and _lamp_share < LAMP_FLICKER_BELOW
	_ceiling_clock -= get_process_delta_time()
	if not flickering and _ceiling_clock > 0.0:
		return
	_ceiling_clock = 0.25
	var gone := false
	for lamp in _lamps:
		if not is_instance_valid(lamp):
			gone = true
			break
	if gone:
		_lamps = _lamps.filter(func(l: Variant) -> bool: return is_instance_valid(l))
	for i in _lamps.size():
		var lamp := _lamps[i]
		lamp.light_energy = _lamp_energy(_flicker(float(i) * 1.37))
		lamp.visible = lamp.light_energy > 0.01
	var steady := _lamp_energy(_flicker(0.5))
	(_mats.lamp as StandardMaterial3D).emission_energy_multiplier = 3.0 * steady / LAMP_ENERGY if _lamp_share > 0.0 else 0.0


## Tint a placement ghost: green where it can be built, red (striped, stuttering) where it can't, and
## mark the cell's corners it snaps to.
static func tint_ghost(ghost: Node3D, ok: bool) -> void:
	var tint := Vector3(0.35, 1.0, 0.55) if ok else Vector3(1.0, 0.28, 0.22)
	for mi: Node in ghost.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).set_instance_shader_parameter("tint", tint)
		(mi as GeometryInstance3D).set_instance_shader_parameter("blocked", 0.0 if ok else 1.0)


## Small glowing posts at the corners of the cell (or ends of the edge) a ghost snaps to.
static func snap_markers(ghost: Node3D, key: String) -> void:
	var c := VoidBuild.CELL
	var corners: Array[Vector3] = []
	match key.split(":")[0]:
		"cell", "device", "fac", "roof":
			for sx: float in [-0.5, 0.5]:
				for sz: float in [-0.5, 0.5]:
					corners.append(Vector3(sx * c, 0, sz * c))
		"h", "v":
			corners = [Vector3(-c / 2, 0, 0), Vector3(c / 2, 0, 0)]
	for at: Vector3 in corners:
		var post := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.04
		mesh.bottom_radius = 0.04
		mesh.height = 0.5
		post.mesh = mesh
		post.position = at + Vector3(0, 0.25, 0)
		post.material_override = GHOST
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.name = "Snap"
		ghost.add_child(post)


## The devices standing in the room with air that holds `p`; empty outside one.
func room_kinds(p: Vector3) -> Array:
	var c := VoidBuild.cell_of(p)
	var here := Vector3i(c.x, storey_at(p), c.y)
	for room: Dictionary in rooms:
		if room.air and (room.spots as Array).has(here):
			var out := []
			for spot: Vector3i in room.spots:
				var key := VoidBuild.at_level("device:%d:%d" % [spot.x, spot.z], spot.y)
				if pieces.has(key) and not is_offline(key):
					out.append(pieces[key].kind)
			return out
	return []


func _kinds() -> Dictionary:
	var known: Variant = _memo_get("kinds")
	if known != null:
		return known
	var out := {}
	for key: String in pieces:
		if not is_offline(key):
			out[key] = pieces[key].kind
	_memo["kinds"] = out
	return out


## v12 T2: answers worked out over every piece, kept for one frame or until a piece is placed, removed
## or knocked offline (whichever first). `pieces` written from outside mid-frame is caught next frame.
var _memo := {}
var _memo_frame := -1
## The keys of pieces that move on their own every frame (turbines, lifts), found again when one changes.
var _movers: Array[String] = []
var _movers_dirty := true


func _memo_get(key: String) -> Variant:
	var frame := Engine.get_process_frames()
	if frame != _memo_frame:
		_memo.clear()
		_memo_frame = frame
	return _memo.get(key)


func _touched() -> void:
	_memo.clear()
	_movers_dirty = true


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


## How far a roof slope rises over its cell (m).
const ROOF_RISE := 1.0


## A walkable slope `width` wide in the body's frame, its top face from (z, y) `low` to `high`, 0.2 m thick.
func _slope(parent: Node3D, width: float, low: Vector2, high: Vector2, ghost: bool) -> void:
	if ghost:
		return
	var run := high - low
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.2, run.length())
	var col := CollisionShape3D.new()
	col.shape = box
	col.rotation.x = atan2(run.y, -run.x)
	col.position = Vector3(0, (low.y + high.y) / 2, (low.x + high.x) / 2) - col.basis.y * 0.1
	parent.add_child(col)


## How far a floor at `key`, height `y`, hangs over bare ground with no floor of a lower storey under it
## (m): its pillar's length. 0 on the ground storey, over a floor, or where the ground isn't known.
func pillar_drop(key: String, y: float) -> float:
	var level := VoidBuild.level_of(key)
	if level == 0 or not ground.is_valid():
		return 0.0
	for lv in level:
		if pieces.has(VoidBuild.at_level(key, lv)):
			return 0.0
	return maxf(y - 0.2 - float(ground.call(key)), 0.0)


## A square pillar from a floor's underside down `drop` metres to the ground (and a little into it, so a
## slope never shows daylight under its foot).
func _pillar(body: Node3D, drop: float, ghost: bool) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(PILLAR, drop + 0.5, PILLAR)
	mesh.mesh = box
	mesh.position = Vector3(0, -0.2 - (drop + 0.5) / 2, 0)
	mesh.material_override = GHOST if ghost else _mats.get("plain_dark")
	mesh.name = "Pillar"
	body.add_child(mesh)
	_shape(body, Vector3(PILLAR, drop, PILLAR), Vector3(0, -0.2 - drop / 2, 0), ghost)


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


static func _ghost_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/ghost.gdshader")
	return m


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
