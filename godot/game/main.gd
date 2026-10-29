## The game scene: the moon's ground, sky and the player, put together in code.
extends Node3D

const NEW_WORLD_SEED := 20261029
const SAVE_PATH := "user://outhold.save"
const AUTOSAVE_SECONDS := 60.0

var save := _load_save()
var terrain_gen := TerrainGen.new(save.world_seed)
var _since_save := 0.0
var terrain: TerrainField
var sky := SkyCycle.new()
var player := Player.new()
var pod := Pod.new()
var hud := Hud.new()
var nodes: NodeField
var craft := CraftPanel.new()
var stations: Array[Station] = []
## How far a tool reaches from the body (metres).
const REACH := 3.2
## Kits are set down this far in front of you (metres).
const PLACE_DISTANCE := 3.0


func _ready() -> void:
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://game/terrain/terrain.gdshader")
	ground.set_shader_parameter("grain", _noise_texture(1, 0.02, false))
	ground.set_shader_parameter("grit", _noise_texture(2, 0.09, true))
	terrain = TerrainField.new(terrain_gen, ground)
	add_child(terrain)
	add_child(sky)
	add_child(player)
	add_child(hud)
	add_child(craft)
	craft.craft_requested.connect(_on_craft)
	craft.place_requested.connect(_on_place)
	for st: Dictionary in save.stations:
		_add_station(st.kind, Vector3(st.x, 0, st.z), st.yaw)
	var mined := {}
	for id in save.mined:
		mined[id] = true
	nodes = NodeField.new(terrain_gen, mined)
	add_child(nodes)
	nodes.broken.connect(_on_node_broken)
	player.swung.connect(_on_swung)
	add_child(pod)
	pod.position = Vector3(6, terrain_gen.height(6, -4), -4)
	# The player waits, still, until the ground under the landing site has collision.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var at := save.player_position
	player.global_position = Vector3(at.x, terrain_gen.height(at.x, at.z) + 0.1, at.z)
	player.view_yaw = save.view_yaw
	sky.time = save.time
	player.vitals.health = save.health
	player.vitals.stamina = save.stamina
	player.vitals.oxygen = save.oxygen
	player.inventory = save.inventory
	Capture.shot_requested.connect(_pose_for_shot)


func _process(delta: float) -> void:
	terrain.update_focus(delta, player.global_position)
	player.breathable = pod.breathable_at(player.global_position)
	nodes.update_focus(player.global_position)
	hud.show_vitals(player.vitals)
	if player.process_mode == Node.PROCESS_MODE_DISABLED and terrain.has_collision_at(player.global_position.x, player.global_position.z):
		player.process_mode = Node.PROCESS_MODE_INHERIT
	_since_save += delta
	if _since_save >= AUTOSAVE_SECONDS:
		write_save()


func _exit_tree() -> void:
	write_save()


func write_save() -> void:
	_since_save = 0.0
	# Screenshot runs pose the world; they never touch the player's save.
	if Capture.active():
		return
	# Local position: on quit the player may already be out of the tree, and Main sits at the origin.
	save.player_position = player.position
	save.view_yaw = player.view_yaw
	save.time = sky.time
	save.health = player.vitals.health
	save.stamina = player.vitals.stamina
	save.oxygen = player.vitals.oxygen
	save.inventory = player.inventory
	save.mined = PackedStringArray(nodes.mined.keys())
	save.stations = []
	for st in stations:
		save.stations.append({"kind": st.kind, "x": st.position.x, "z": st.position.z, "yaw": st.rotation.y})
	# Write beside the save and swap, so a crash mid-write never leaves half a file.
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Could not write the save to %s: %s" % [tmp, error_string(FileAccess.get_open_error())])
		return
	f.store_string(save.to_json())
	f.close()
	var err := DirAccess.rename_absolute(tmp, SAVE_PATH)
	if err != OK:
		push_error("Could not move the new save into place at %s: %s" % [SAVE_PATH, error_string(err)])


## The saved world, or a new one. A save that can't be read is set aside (never overwritten) and a new
## world starts, with the reason in the log.
func _load_save() -> SaveData:
	if FileAccess.file_exists(SAVE_PATH) and not Capture.active():
		var result := SaveData.parse(FileAccess.get_file_as_string(SAVE_PATH))
		if result.data != null:
			return result.data
		var aside := "%s.bad-%d" % [SAVE_PATH, Time.get_unix_time_from_system()]
		DirAccess.rename_absolute(SAVE_PATH, aside)
		push_error("The save could not be read (%s); it was moved to %s and a new world started." % [result.error, aside])
	var fresh := SaveData.new()
	fresh.world_seed = NEW_WORLD_SEED
	fresh.time = SkyCycle.DAY_SECONDS * 0.3
	fresh.inventory = {"hand_drill": 1}
	return fresh


## Our own ground textures, generated from noise at load: seamless, mipmapped.
func _noise_texture(seed_offset: int, frequency: float, colored: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = save.world_seed + seed_offset
	noise.frequency = frequency
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	if colored:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.5, 0.48))
		ramp.set_color(1, Color(0.95, 0.9, 0.85))
		tex.color_ramp = ramp
	return tex


## A tool blow: whatever node lies along the aim, within reach of the body, takes it.
func _on_swung(from: Vector3, direction: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 12.0, NodeField.LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var at: Vector3 = hit.position
	if at.distance_to(player.global_position + Vector3(0, 1.0, 0)) > REACH:
		return
	var body := hit.collider as StaticBody3D
	var kind: String = body.get_meta("kind")
	var drill := Gear.best(player.inventory, "drill")
	if drill == "":
		hud.message("You need a drill to mine.")
		return
	if int(Nodes.KINDS[kind].tier) > int(Gear.DEFS[drill].tier):
		hud.message("%s is too hard for the %s." % [Nodes.KINDS[kind].name, Items.display_name(drill)])
		Effects.burst(self, at, Color(0.6, 0.6, 0.6), 4)
		return
	Effects.burst(self, at, NodeLook.COLORS[kind], 10)
	nodes.hit(body, float(Gear.DEFS[drill].damage))


func _on_node_broken(kind: String, id: String, at: Vector3) -> void:
	var got := Nodes.drops(kind, id)
	var parts: PackedStringArray = []
	for item: String in got:
		player.inventory = Inventory.add(player.inventory, item, int(got[item]))
		parts.append("+%d %s" % [got[item], Items.display_name(item)])
	hud.message(", ".join(parts))
	Effects.burst(self, at + Vector3(0, 0.6, 0), NodeLook.COLORS[kind], 30)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		craft.toggle()
		_refresh_craft()


func stations_near(at: Vector3) -> Array:
	var kinds := []
	for st in stations:
		if st.global_position.distance_to(at) <= Recipes.STATION_REACH:
			kinds.append(st.kind)
	return kinds


func _refresh_craft() -> void:
	if craft.visible:
		craft.refresh(player.inventory, stations_near(player.global_position), [Gear.best(player.inventory, "drill"), Gear.best(player.inventory, "weapon")])


func _on_craft(recipe: String) -> void:
	var after: Variant = Recipes.make(recipe, player.inventory, stations_near(player.global_position))
	if after == null:
		return
	player.inventory = after
	var out: Dictionary = Recipes.DEFS[recipe].out
	hud.message("Made %s" % Items.display_name(out.keys()[0]))
	_refresh_craft()


## Set a station kit down in front of you, facing you.
func _on_place(kit: String) -> void:
	var paid: Variant = Inventory.pay(player.inventory, {kit: 1})
	if paid == null:
		return
	player.inventory = paid
	var ahead := Vector3(-sin(player.view_yaw), 0, -cos(player.view_yaw))
	_add_station(Station.KINDS[kit], player.global_position + ahead * PLACE_DISTANCE, player.view_yaw)
	hud.message("Placed the %s" % Station.KINDS[kit])
	_refresh_craft()


func _add_station(kind: String, at: Vector3, yaw: float) -> void:
	var st := Station.new(kind)
	st.position = Vector3(at.x, terrain_gen.height(at.x, at.z), at.z)
	st.rotation.y = yaw
	add_child(st)
	stations.append(st)


## Poses for the capture tool's named shots.
func _pose_for_shot(shot: String) -> void:
	match shot:
		"landing":
			sky.time = SkyCycle.DAY_SECONDS * 0.35
			player.view_yaw = 0.6
			player.view_pitch = -0.25
		"vista":
			sky.time = SkyCycle.DAY_SECONDS * 0.42
			player.view_yaw = 2.4
			player.view_pitch = -0.05
		"nodes":
			sky.time = SkyCycle.DAY_SECONDS * 0.38
			player.view_yaw = -0.8
			player.view_pitch = -0.45
		"stations", "crafting":
			if stations.is_empty():
				player.inventory = {"hand_drill": 1, "stone": 40, "iron_ore": 30, "copper_ore": 8, "silica": 6, "ice": 4}
				_on_craft("fabricator_kit")
				_on_place("fabricator_kit")
				_on_craft("smelter_kit")
				player.view_yaw += 1.2
				_on_place("smelter_kit")
				player.view_yaw += 2.4
				for i in 4:
					_on_craft("iron_ingot")
			sky.time = SkyCycle.DAY_SECONDS * 0.4
			player.view_pitch = -0.3
			if shot == "crafting" and not craft.visible:
				craft.toggle()
				_refresh_craft()
		"dusk":
			sky.time = SkyCycle.DAY_SECONDS * 0.72
			player.view_yaw = -1.2
			player.view_pitch = -0.15
