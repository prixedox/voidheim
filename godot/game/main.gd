## The game scene: the moon's ground, sky and the player, put together in code.
class_name Main
extends Node3D

## The seed a new world gets (the title screen rolls one; checks keep the fixed default).
static var new_world_seed := NEW_WORLD_SEED
## The Hardship mode picked on the menu for a new world.
static var new_world_difficulty := Hardship.DEFAULT
## v12 T7: the tuning picked on the New World page (see Hardship.tune); empty is Standard.
static var new_world_tuning := {}

const NEW_WORLD_SEED := 20261029
const SAVE_PATH := "user://outhold.save"
## The save this run reads and writes: SAVE_PATH, unless a long check plays in a save of its own
## (`-- --save-file=user://arc.save`), so it starts fresh and leaves the shared one alone.
static var save_path := _save_path_arg()
const AUTOSAVE_SECONDS := 60.0
## The save handed from one scene to the next across a trip (so travel works without a file, in checks).
static var carried: SaveData = null
var _travelling := false
## Other players, drawn as pilots: peer id -> PilotRig.
var _puppets := {}
## Per other player: the count of the last move shown on their copy, and where their copy last printed a
## boot and on which foot.
var _puppet_moves := {}
var _puppet_prints := {}
## v14 K1: peer id -> the flame (Effects.flame) on their copy's pack, burning while their jump jet does.
var _puppet_jets := {}

var save := _load_save()
var terrain_gen := TerrainGen.new(SolarSystem.body_seed(save.world_seed, save.body), save.body)
var system_map := SystemMap.new()
var trade := TradePanel.new()
var choices := ChoicePanel.new()
## The machine the choice panel is open on.
var _choice_key := ""
## A fetch from chests in flight (see _fetch_for): its id, how many chests still owe, what to do after.
var _fetch_id := 0
var _fetch_owed := 0
var _after_fetch := Callable()
var _retrying := false
var _beep_left := 0.0
var _cold_beep_left := 0.0
var _compass_left := 0.0
var _hiss_left := 0.0
var _vapour: CPUParticles3D
## The jump jet's flame on the pilot's pack (see _update_jet).
var _jet: Node3D
var _compass_markers := []
var _since_save := 0.0
var terrain: TerrainField
var sky := SkyCycle.new()
var player := VoidPlayer.new()
var pod := Pod.new()
var hud := Hud.new()
## v12 T1: the first hour's tutorial card and marker (Tutorial), on a layer of its own over the world.
var tutorial_layer := CanvasLayer.new()
var tutorial_card := TutorialCard.new()
## Whether the tutorial shows (the "tutorial" setting), and what its steps measure: seconds since it began,
## radians looked round, metres walked, and the last frame's heading and spot to measure them from.
var tutorial_on := true
## v12 T3: false when the player asked for reduced flashes: no hit pauses, dimmer lightning.
var flashes_on := true
var _tut_seconds := 0.0
var _tut_turned := 0.0
var _tut_walked := 0.0
var _tut_yaw := NAN
var _tut_at := Vector3.INF
## Set by the `tutorial` capture shot, so the card shows in a screenshot run.
var _tut_posed := false
var nodes: NodeField
var craft := CraftPanel.new()
var stations: Array[Station] = []
## How far a tool reaches from the body (metres).
const REACH := 3.2
## Kits are set down this far in front of you (metres).
const PLACE_DISTANCE := 3.0
## Creatures appear this far out (metres), and go when further than DESPAWN.
const SPAWN_NEAR := 45.0
const SPAWN_FAR := 75.0
const DESPAWN := 120.0
const SPAWN_EVERY := 3.0
const MAX_CREATURES_DAY := 5
const MAX_CREATURES_NIGHT := 9
## A melee blow reaches this far and this wide (metres, cosine of the half-angle).
const MELEE_RANGE := 2.7
const MELEE_ARC := 0.45
## Bare drills are poor weapons.
const DRILL_AS_WEAPON := 0.5
var creatures: Array[Creature] = []
## A guest's copies of the host's creatures, by number.
var remote_creatures := {}
var _next_cid := 1
var _next_sid := 1
## The next dropped pack's id (Cache.pid); the host's count is the one that matters.
var _next_pid := 1
## Who is grinding right now (peer id), so a split's news goes out with the right owner.
var _grinder := 0
var _target_timer := 0.0
var caches: Array[Cache] = []
var _spawn_timer := 0.0
var _rng := RandomNumberGenerator.new()
## Bosses beaten, by id.
var defeated := {}
## How far under the ground the player may be before they're put back on top (metres).
const UNDERGROUND := 3.0
var base := Base.new()
var build_mode := false
## Pieces in the order keys 1… pick them.
const BUILD_ORDER := VoidBuild.MENU
## Energy stored in batteries (kJ).
var battery_charge := 0.0
## Items made per minute, counted over the last minute in slices.
var _rate_slices: Array[Dictionary] = []
var _rate_clock := 0.0
const RATE_SLICE := 10.0
var production := ProductionPanel.new()
var factory := Factory.new()
## The share of power demand met this frame (0 … 1).
var power_share := 1.0
## Life support's share of its power (see LifeSupport.split), and the rooms' air it keeps up (saved).
var life_share := 1.0
var room_air := LifeSupport.ROOM_AIR
var _build_dir := 0
## Belt items drawn in one batch per shape (Items.belt_shape), by shape.
var _items_views := {}
## The planet's terraforming values.
var planet := {}
var water: MeshInstance3D
var clouds := Clouds.new()
var vegetation: Vegetation
var fauna: Fauna
## How close a swimmer must be to a fish to catch it (metres).
const CATCH_REACH := 2.5
var quality := "medium"
var ships: Array[ShipBody] = []
var ship_build := false
const SHIP_ORDER := Ship.MENU
var _ship_kind := "armor"
var _ship_dir := 3
## New ships start on the large grid (stations, carriers) rather than the small one.
var _ship_large := false
## Ships far from you hold still, since the ground there has no collision (metres).
const SHIP_FREEZE_DISTANCE := 90.0
## How near a ship short of power its machines need you for the ship power hint (metres).
const SHIP_POWER_HINT_REACH := 15.0
## Hydrogen in one cell.
const HYDROGEN_PER_CELL := 500.0
## A guest riding a rover: air breathed from its tank not yet told to the host, and seconds until it is.
var _air_drawn := 0.0
var _air_draw_timer := 1.0
## v12 T2: distance fades for lights and ranges for particles (PerfTuning), and the F3 overlay.
var perf := PerfTuning.new()
var perf_overlay := PerfOverlay.new()
## The terrain's material, kept so the quality setting can change its detail.
var _ground: ShaderMaterial
var pause := PauseMenu.new()
var world_map := WorldMap.new()
var log_panel := LogPanel.new()
var journal := JournalPanel.new()
## v12 T6: the toast for each achievement earned (Achievements), one at a time.
var achievement_toast := AchievementToast.new()
## v12 T5: the co-op player list (O) and, on a guest, the host's boss warnings and bolts.
var player_list := PlayerList.new()
var _boss_view := BossFx.new(self)
## The corner's "Saved" mark, shown a moment after each save (autosave or by hand).
var save_badge := SaveBadge.new()
var wrecks := {}
## The world's points of interest, standing as you near them; and those whose guards came out this visit.
var points: PointField
## Boulder fields and rock faces, built round the player.
var rocks: RockField
## Each world's own ground scatter and the Belt's drifting debris (v12).
var props: WorldProps
var _guarded := {}
var explored := Explore.blank()
var audio := Audio.new()
## The score (v12): the world's cue, a home cue indoors, the combat layer near a fight, the boss's.
var music := OutholdMusic.new()
var _step_timer := 0.0
var tracks := Tracks.new()
var splats := Splats.new()
## Which foot steps next (+1 right, -1 left), so prints alternate.
var _foot := 1.0
## Where the last boot print went down; one goes down every STRIDE metres walked.
var _print_from := Vector3.INF
const STRIDE := 0.75
## Where each rover last laid tyre track, by ship.
var _tyre_from := {}
var rain := VoidRain.new()
var dust_storm := DustStorm.new()
var breeze := Breeze.new()
## The height of the world's low ground, where the height fog pools (see _basin_level).
var _basin := 0.0
## The weather window whose dust storm has been warned of, so the warning comes once.
var _storm_warned := -1
## The weather window whose storm has had its chance to wear a machine (see _storm_wear).
var _storm_worn := -1
## Sky time meteors were last looked at (-1 before the first look), the shower last announced, and the
## meteoric iron lying where they struck, picked up by walking over it.
var _meteor_clock := -1.0
var _shower_told := -1
var _meteor_chunks: Array[MeshInstance3D] = []
## Sky time lightning was last looked at (-1 before the first look).
var _bolt_clock := -1.0
## Where oxygen relays stand, and every place air can be had (relays, base generators, the pod), x and z,
## refreshed with the compass; and whether the game has said to turn back on this walk out (it says so
## again on the next).
var _relays: Array[Vector2] = []
var _air_spots: Array[Vector2] = []
var _turn_back_warned := false
## Heater kinds, and where they stand (refreshed with the compass).
const HEATERS := ["heater", "heater_2", "fusion_heater", "heater_3"]
var _heaters: Array[Vector2] = []
## Set at the first dusk when you have no heater or room: until you're warm (or it's day again) the goal
## panel tells you to get warm.
var _night_nudge := false
## Where floodlights stand (refreshed with the compass).
var _floodlights: Array[Vector2] = []
var motes := Motes.new()
## Cinder's heat shimmer over the view (only on a lava world, above Low).
## v13: colour is air (Breath): the view drained to grey away from air.
var breath_fx := BreathFx.new()
## v13 W3: how at home the pilot is, 0 out in the grey … 1 in the pod's air or a base's rooms.
var home := 0.0
## v13 W4: whether the pilot stood inside an air spot's colour last frame, to chime on stepping out.
var _was_in_air := false
## v13 X2: how many stage moments have played this session, for the checks.
var stage_moments := 0
var _stage_seen := -1
## v13 X3: seconds since the world turned breathable and its colour began to flood out from `_flood_at`
## (the pod, x and z); negative when no flood is running. `floods` counts them for the checks.
var _flood_age := -1.0
var _flood_at := Vector2.ZERO
var floods := 0
## v13 Z1: the shapes that stand out in the grey (wrecks, landmarks, region features, lairs) as
## {id, at (x, z), name, marked}: `marked` ones have their own map marker once their ground is walked, so
## they get a "?" only until then. Sighted ones are in save.sighted.
var _shapes: Array[Dictionary] = []
## v13 X1: the colour's air spots as last drawn, for the world map.
var _last_colour_spots: Array[Vector3] = []
## v12: each world's storm, puddle rings and far lightning around the camera (see WeatherFx).
var weather_fx := WeatherFx.new()
## You place and remove pieces this far along your aim at most (metres).
const BUILD_REACH := 10.0
var _build_kind := "floor"
var _ghost: Node3D = null
var _ghost_key := ""
## Blueprints (see Blueprint): the copy in hand, or {}; the first corner marked, or null; its quarter turns;
## and its ghost, shown where it would go.
var _blueprint := {}
var _bp_corner: Variant = null
var _bp_turns := 0
var _bp_ghost: Node3D = null
var _bp_ghost_at := ""
var altars := {}
var boss: Creature = null
## The boss whose rite is under way at its lair ("" for none), and how long it has left (see begin_rite).
var rite_boss := ""
var _rite_left := 0.0
var _rite_pulse := 0.0
var _summon_timer := 0.0
## The Queen calls crawlers to her side this often while she fights (seconds).
const QUEEN_SUMMON_EVERY := 14.0
## Each boss calls its world's small fry to its side.
const MINIONS := {"queen": "crawler", "ember_titan": "ember_crawler", "rime_wyrm": "ice_crawler", "bloom_mother": "bloat_crawler", "hulk_core": "shard_crawler"}


func _ready() -> void:
	SuitTheme.install()
	# v12 T2: first in, so every light and emitter the world makes after this is tuned as it arrives.
	perf.quality = quality
	add_child(perf)
	_ground = TerrainField.ground_material(save.world_seed, save.body)
	terrain_gen.load_dug(save.dug)
	terrain = TerrainField.new(terrain_gen, _ground)
	add_child(terrain)
	add_child(sky)
	sky.set_body(save.body)
	add_child(player)
	add_child(hud)
	add_child(tutorial_layer)
	tutorial_layer.layer = hud.layer
	tutorial_layer.add_child(tutorial_card)
	add_child(craft)
	add_child(production)
	add_child(system_map)
	add_child(trade)
	add_child(choices)
	choices.picked.connect(_on_choice_picked)
	trade.sell_requested.connect(func(id: String, n: int) -> void: _trade(Trade.sell(player.inventory, id, n)))
	trade.buy_requested.connect(func(id: String, n: int) -> void: _trade(Trade.buy(player.inventory, id, n)))
	trade.closed.connect(func() -> void:
		trade.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	system_map.travel_requested.connect(travel)
	player.gravity_scale = SolarSystem.gravity_scale(save.body)
	player.void_world = SolarSystem.is_void(save.body)
	battery_charge = save.battery
	room_air = save.room_air
	add_child(base)
	planet = save.planet.duplicate()
	water = _water_plane()
	add_child(water)
	add_child(clouds)
	_native = SolarSystem.native_life(save.body)
	vegetation = Vegetation.new(terrain_gen, save.body)
	vegetation.native = _native
	vegetation.stone_color = Color(0.42, 0.4, 0.4) * (SolarSystem.BODIES[save.body].palette as Color)
	add_child(vegetation)
	fauna = Fauna.new(terrain_gen)
	add_child(fauna)
	_load_quality()
	add_child(pause)
	add_child(world_map)
	add_child(log_panel)
	add_child(journal)
	add_child(achievement_toast)
	for w: Dictionary in Wrecks.of(terrain_gen):
		var wr := Wreck.new(w.id)
		wr.position = Vector3(w.x, terrain_gen.height(w.x, w.z) - 0.6, w.z)
		wr.rotation.y = w.yaw
		add_child(wr)
		SilhouetteFx.apply(wr)
		wrecks[w.id] = {"node": wr, "log": w.log}
		_shapes.append({"id": Silhouettes.id("wreck", w.x, w.z), "at": Vector2(w.x, w.z), "name": "Holder wreck"})
		if save.looted.has(w.id):
			wr.searched()
	# Landmarks keep off the landing site, the wrecks and the lairs.
	var clear: Array[Vector2] = [Vector2(6, -4)]
	for id: String in wrecks:
		var wp := (wrecks[id].node as Node3D).position
		clear.append(Vector2(wp.x, wp.z))
	for b: String in Bosses.DEFS:
		var lair: Variant = Bosses.lair(terrain_gen, b) if Bosses.DEFS[b].body == save.body else null
		if lair != null:
			clear.append(lair as Vector2)
	# Each region's signature place; landmarks and points keep off them too.
	feature_field = FeatureField.new(terrain_gen, SolarSystem.BODIES[save.body].palette)
	add_child(feature_field)
	SilhouetteFx.apply(feature_field)
	for f: Dictionary in RegionFeatures.of(terrain_gen):
		clear.append(Vector2(f.x, f.z))
		_shapes.append({"id": Silhouettes.id(f.kind, f.x, f.z), "at": Vector2(f.x, f.z), "name": RegionFeatures.KINDS[f.kind].name, "marked": true})
	var marks := Landmarks.of(terrain_gen, clear)
	var landmark_field := LandmarkField.new(terrain_gen, marks, SolarSystem.BODIES[save.body].palette)
	add_child(landmark_field)
	SilhouetteFx.apply(landmark_field)
	for m: Dictionary in marks:
		_shapes.append({"id": Silhouettes.id(m.kind, m.x, m.z), "at": Vector2(m.x, m.z), "name": String(m.kind).capitalize()})
	vaults = Vaults.of(terrain_gen, marks)
	vault_field = VaultField.new(vaults, terrain_gen, save.looted)
	add_child(vault_field)
	# Points of interest keep off all of those, and out from under the landmarks.
	var room: Array[Vector3] = []
	for c in clear:
		room.append(Vector3(c.x, c.y, 30.0))
	for m in marks:
		room.append(Vector3(m.x, m.z, Landmarks.footprint(m.kind, float(m.size)) + 8.0))
	for v in vaults:
		room.append(Vector3(v.x, v.z, 12.0))
	points = PointField.new(terrain_gen, Points.of(terrain_gen, room), save.looted)
	add_child(points)
	# Boulder fields keep off all of those and the points too.
	var rock_room := room.duplicate()
	for p in points.points:
		rock_room.append(Vector3(p.x, p.z, 10.0))
	rocks = RockField.new(terrain_gen, rock_room, SolarSystem.BODIES[save.body].palette)
	add_child(rocks)
	props = WorldProps.new(terrain_gen, rock_room, save.body)
	add_child(props)
	explored = Explore.decode(save.explored)
	world_map.build(terrain_gen, SolarSystem.BODIES[save.body].palette, float(Terraform.atmosphere(planet).water_level))
	_basin = _basin_level()
	add_child(audio)
	audio.captioned.connect(hud.caption)
	add_child(music)
	OutholdMusic.warm()
	audio.setup_footing(footing)
	pause.resume.connect(pause.toggle)
	pause.to_title.connect(to_title)
	pause.save_now.connect(save_now)
	pause.quit_game.connect(func() -> void:
		write_save()
		_travelling = true
		get_tree().quit())
	pause.settings.changed.connect(_apply_settings)
	for item: MenuItem in pause.items:
		item.ticked.connect(audio.ui.bind("ui_tick"))
		item.pressed.connect(audio.ui.bind("ui_select"))
	for sd: Dictionary in save.ships:
		var sb := ShipBody.new()
		sb.transform = sd.transform
		sb.ship.large = sd.get("large", false)
		for b: Array in sd.blocks:
			sb.ship.add(Vector3i(b[0], b[1], b[2]), b[3], b[4])
		sb.h2 = sd.h2
		sb.tank = sd.tank
		sb.sid = int(sd.get("sid", 0))
		sb.builder = int(sd.get("builder", 0))
		sb.hold = sd.get("hold", {})
		sb.charge = float(sd.get("power", 0.0))
		sb.assembly = str(sd.get("assembly", ""))
		for w: Array in sd.get("wear", []):
			if sb.ship.blocks.has(Vector3i(w[0], w[1], w[2])):
				sb.wear[Vector3i(w[0], w[1], w[2])] = float(w[3])
		sb.remote = Net.is_guest()
		_add_ship(sb)
	# Arriving from another body: you're in the ship you came in, high over the landing site.
	if save.aboard >= 0 and save.aboard < ships.size():
		player.board.call_deferred(ships[save.aboard])
		hud.message("Arrived at %s." % SolarSystem.BODIES[save.body].name)
	perf_overlay.counts = func() -> Dictionary: return {"creatures": creatures.size(), "quality": quality}
	hud.add_child(perf_overlay)
	add_child(rain)
	add_child(dust_storm)
	add_child(breeze)
	add_child(tracks)
	add_child(splats)
	add_child(motes)
	motes.configure(SolarSystem.BODIES[save.body].get("ground", ""))
	player.camera.add_child(breath_fx)
	# The water and the doorways' shimmer paint over the grey from the screen before it: they grey themselves.
	breath_fx.share_air(water.material_override as ShaderMaterial)
	breath_fx.share_air(Base.shimmer_material())
	breath_fx.configure_haze(SolarSystem.BODIES[save.body].get("ground", ""), Scenery.of(quality).ground_detail)
	add_child(weather_fx)
	weather_fx.configure(SolarSystem.BODIES[save.body].get("ground", ""), SolarSystem.is_void(save.body))
	# Before the pieces and ships go up, so they wear the snow on a frost world (v14 X4).
	Snowfall.on = weather_fx.kind == "blizzard"
	weather_fx.flashed.connect(_on_far_flash)
	base.ground = _cell_ground
	base.beacon_phase = save.beacon
	for key: String in save.pieces:
		var piece: Dictionary = save.pieces[key]
		base.place(key, piece.kind, piece.y, piece)
		if key.begins_with("fac:"):
			_factory_add(key, piece)
	_restore_factory_contents(save.factory_items)
	_catch_up()
	# The host arrived somewhere new: the guests come along.
	if Net.role == Net.Role.HOST and not multiplayer.get_peers().is_empty():
		Net.send_world_to_all.call_deferred()
	for shape: String in Items.BELT_SHAPES:
		var view := MultiMeshInstance3D.new()
		view.multimesh = _item_multimesh(shape)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
		_items_views[shape] = view
	craft.craft_requested.connect(_on_craft)
	craft.place_requested.connect(_on_place)
	craft.repair_requested.connect(_on_repair)
	craft.upgrade_requested.connect(_on_upgrade)
	craft.drink_requested.connect(_on_drink)
	craft.fit_requested.connect(_on_fit)
	for st: Dictionary in save.stations:
		_add_station(st.kind, Vector3(st.x, 0, st.z), st.yaw)
	var mined := {}
	for id in save.mined:
		mined[id] = true
	nodes = NodeField.new(terrain_gen, mined)
	add_child(nodes)
	nodes.broken.connect(_on_node_broken)
	player.swung.connect(_on_swung)
	player.swing_started.connect(func() -> void: audio.play("swing", player.global_position + Vector3(0, 1.2, 0), -6.0))
	player.died.connect(_on_player_died)
	player.dodged.connect(_on_dodged)
	player.jetted.connect(func() -> void:
		var pack := player.global_position + Vector3(0, 1.1, 0) - player.rig.global_basis.z * 0.35
		Effects.flash(self, pack, Color(1.0, 0.6, 0.25))
		audio.play("boost", pack, -4.0))
	player.charged.connect(func() -> void:
		audio.play("charge", player.global_position + Vector3(0, 1.2, 0), -4.0)
		Effects.flash(self, player.rig.tool_socket.global_position, Color(1.0, 0.8, 0.4)))
	player.breached.connect(func(level: int) -> void:
		audio.play("hiss", player.global_position + Vector3(0, 1.4, 0), 0.0)
		audio.play("alarm_breach", player.global_position + Vector3(0, 1.6, 0), -4.0)
		hud.message("Suit breached! Air leaking ×%d — patch it (H)." % (level + 1))
		_hint("breach"))
	player.patched.connect(func() -> void:
		audio.play("clunk", player.global_position + Vector3(0, 1.4, 0), -6.0)
		hud.message("Suit sealed."))
	player.landed_hard.connect(func(damage: float) -> void:
		audio.play("hurt", player.global_position + Vector3(0, 1.0, 0), -2.0)
		Effects.dust(self, player.global_position + Vector3(0, 0.1, 0), (SolarSystem.BODIES[save.body].palette as Color) * Color(0.82, 0.76, 0.68), 1.6)
		hud.message("Hard landing (-%d)." % roundi(damage))
		_hint("fall"))
	for id in save.defeated:
		defeated[id] = true
	for b: String in Bosses.DEFS:
		if Bosses.DEFS[b].body != save.body:
			continue
		var at: Variant = Bosses.lair(terrain_gen, b)
		if at == null:
			continue
		var altar := Altar.new(b)
		var p := at as Vector2
		altar.position = Vector3(p.x, terrain_gen.height(p.x, p.y), p.y)
		add_child(altar)
		SilhouetteFx.apply(altar)
		# The beam is light, not a shape: it stays bright from across the moon.
		(altar.get("_beam") as MeshInstance3D).material_overlay = null
		altars[b] = altar
		_shapes.append({"id": Silhouettes.id("lair", p.x, p.y), "at": p, "name": "Lair", "marked": true})
		# Already awake on loading: the beam stands, but its waking isn't announced again.
		if not defeated.has(b) and Bosses.awake(b, _home_planet()):
			altar.wake()
	for c: Dictionary in save.caches:
		_next_pid = maxi(_next_pid, int(c.get("id", 0)) + 1)
	for c: Dictionary in save.caches:
		# Id 0: a pack from before packs had ids, or what a thief was carrying at the save. A guest leaves
		# those to the host, who gives them ids on its load (a thief's haul is still in its claws there).
		if int(c.get("id", 0)) == 0 and Net.is_guest():
			continue
		_add_cache(Vector3(c.x, 0, c.z), c.items, int(c.get("id", 0)), int(c.get("owner", 0)))
	add_child(pod)
	pod.position = Vector3(6, terrain_gen.height(6, -4), -4)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var at := save.player_position
	player.global_position = Vector3(at.x, terrain_gen.height(at.x, at.z) + 0.1, at.z)
	player.view_yaw = save.view_yaw
	sky.time = save.time
	player.vitals.health = save.health
	player.vitals.stamina = save.stamina
	player.vitals.oxygen = save.oxygen
	player.vitals.breach = save.breach
	player.vitals.heat = save.heat
	player.inventory = save.inventory
	player.meals = save.meals.duplicate()
	player.stims = save.stims.duplicate()
	player.module = save.module
	player.trauma = save.trauma.duplicate()
	player.condition = save.condition.duplicate()
	player.levels = save.levels.duplicate()
	player.rested = float(save.rested[0])
	player.rested_comfort = int(save.rested[1])
	player.damage_scale = Hardship.damage(save.difficulty, save.tuning)
	player.creative = tune().creative
	Capture.shot_requested.connect(_pose_for_shot)
	if not Net.world_received.is_connected(_on_world_received):
		Net.world_received.connect(_on_world_received)
	# v12 T5: who comes and goes, by name (Net.roster); a guest sent away hears why.
	if not Net.player_joined.is_connected(_on_player_joined):
		Net.player_joined.connect(_on_player_joined)
		Net.player_left.connect(_on_player_left)
		Net.kicked.connect(_on_kicked)
	add_child(player_list)
	add_child(_boss_view)
	add_child(save_badge)
	if not Capture.active():
		_open_world.call_deferred()


## A character's first time on a world plays its opening (StoryScene, v14 N3): on Outhold the pod comes
## down, a guest's first join included; elsewhere the camera comes down out of the sky. Returns the scene
## (null when this world was seen before). A guest waits for the host's world (v14 X5): the scene would
## play on the stand-in world it starts on, be cut short when the host's arrives, and count as seen.
func _open_world() -> StoryScene:
	if not Story.first_landing(save.landed, save.body, Net.role == Net.Role.GUEST and not Net.joined):
		return null
	save.landed.append(save.body)
	save.opened = true
	return StoryScene.play_opening(self) if save.body == "outhold" else StoryScene.play_arrival(self)


## Save now and say so (the corner's "Saved" mark).
func save_now() -> void:
	write_save()


## Save and leave for the title screen.
func to_title() -> void:
	write_save()
	Net.leave()
	_travelling = true
	get_tree().change_scene_to_file("res://game/menu.tscn")


func _process(delta: float) -> void:
	terrain.update_focus(delta, player.global_position)
	if ship_build and _ship_grid_large() != _hint_large:
		_show_ship_hint()
	rocks.update_focus(player.global_position)
	if props != null:
		props.update_focus(player.global_position)
	var people: Array[Vector3] = [player.global_position]
	for id: int in _puppets:
		if (_puppets[id] as Node3D).visible:
			people.append((_puppets[id] as Node3D).global_position)
	base.people = people
	player.breathable = pod.breathable_at(player.global_position) or (base.breathable(player.global_position) and room_air > 0.0) or (Terraform.reached(planet, "breathable") and _in_vault().is_empty())
	var air_share := 1.0 if player.breathable else player.vitals.oxygen / maxf(player.vitals.max_oxygen, 0.001)
	var colour_spots := _colour_spots()
	_last_colour_spots = colour_spots
	# v13 X3: the finale's flood runs out from the pod as one more, ever wider, spot.
	var drawn := colour_spots.duplicate()
	# v13 Z5: your dropped packs keep a little colour round them.
	var mine: Array[Vector2] = []
	for c: Cache in caches:
		if _is_mine(c):
			mine.append(Vector2(c.global_position.x, c.global_position.z))
	drawn.append_array(Breath.pack_spots(mine))
	if Breath.flooding(_flood_age):
		_flood_age += delta
		drawn.append(Vector3(_flood_at.x, _flood_at.y, Breath.flood_radius(_flood_age)))
	breath_fx.show_air(drawn, player.global_position, air_share, Breath.flood_world(planet, _flood_age))
	var in_air := Breath.inside_air(Vector2(player.global_position.x, player.global_position.z), colour_spots)
	if _was_in_air and not in_air and not player.dead and player.piloting == null:
		audio.play("edge", player.global_position + Vector3(0, 1.6, 0), -6.0)
		hud.pulse_spare()
	_was_in_air = in_air
	var at_home := not player.dead and (pod.breathable_at(player.global_position) or (base.breathable(player.global_position) and room_air > 0.0))
	home = Breath.home_step(home, at_home, delta)
	breath_fx.show_home(home)
	hud.quieten(home)
	_update_ghost()
	_update_net(delta)
	_update_sound(delta)
	_lay_tyre_tracks()
	Explore.reveal(explored, player.global_position.x, player.global_position.z, Explore.SIGHT)
	_update_power(delta)
	_update_logistics(delta)
	_update_ships()
	_update_planet(delta)
	_update_storm()
	_update_cold()
	_update_journal(delta)
	Net.tick_roster(delta)
	if SolarSystem.is_void(save.body) and not player.dead:
		player.over_void = terrain_gen.void_at(player.global_position.x, player.global_position.z)
		if player.floating:
			_hint("zero_g")
		if player.is_on_floor() and not terrain_gen.void_at(player.global_position.x, player.global_position.z):
			_last_footing = player.global_position
		elif player.global_position.y < TerrainGen.VOID_DEPTH:
			player.hurt_by = "void"
			player._die()
	_update_meteors()
	_update_lightning()
	_draw_items()
	_mark_working()
	nodes.update_focus(player.global_position)
	_update_creatures(delta)
	_update_boss(delta)
	_collect_caches()
	_update_goal(delta)
	_update_tutorial(delta)
	if not player.dead and player.vitals.health < player.vitals.max_health * 0.3 and Hardship.MODES[save.difficulty].trauma:
		_hint("trauma")
	# Over the carry limit stamina drains even at rest, so tools and blows soon stop: said once (v14 PT17).
	if not player.dead and not save.told.has("overloaded") and Inventory.total_weight(player.inventory) > VoidPlayer.CARRY_LIMIT:
		_hint("overloaded")
	hud.show_vitals(player.vitals, player.vitals.air_seconds(player.breathable or player.refill, player.sprinting), Cold.seconds_left(player.vitals.heat, player.chill, player.warm, player.ease), _update_expedition())
	# The markers walk every base piece, so they're gathered twice a second; the heading every frame.
	_compass_left -= delta
	if _compass_left <= 0.0:
		_compass_left = 0.5
		points.refresh(player.global_position)
		_rouse_guards()
		_rouse_vault_guards()
		# The sighted shapes (v13 Z1) stay on the map: out there they are their own marker.
		_compass_markers = _map_markers().filter(func(m: Dictionary) -> bool: return m.label != "You" and not m.has("shape"))
		_heaters = _heater_spots()
		_wake_lairs()
		_relays = _spots_of(["o2_relay"])
		_floodlights = _spots_of(["floodlight"])
		_air_spots = _spots_of(["o2_relay", "o2_generator"])
		_air_spots.append(Vector2(pod.global_position.x, pod.global_position.z))
	hud.show_compass(player.view_yaw, player.global_position, _compass_markers)
	var locked := player.lock_target if is_instance_valid(player.lock_target) else null
	if locked == null:
		hud.show_lock(false, Vector2.ZERO)
	else:
		var mark_at := locked.global_position + Vector3(0, float(locked.def.size) * 0.7, 0)
		var seen := not player.camera.is_position_behind(mark_at)
		hud.show_lock(seen, player.camera.unproject_position(mark_at) if seen else Vector2.ZERO)
	_update_air_alarm(delta)
	_update_cold_alarm(delta)
	_update_breath()
	_update_leak(delta)
	_update_jet()
	_update_comfort(delta)
	_update_crops(delta)
	hud.show_meals(player.meals, player.trauma, player.rested, player.rested_comfort, player.stims)
	hud.show_module(player.module, player.jet_flame > 0.0)
	# The player waits, still, wherever the ground under them has no collision yet (start, respawn,
	# teleports), rather than falling through it. A pilot rides the ship and can't fall: their keys fly it on
	# over ground not built yet (v14 V3: a ship lifting off from there only hovered, its pilot held).
	var ground_ready := player.piloting != null or terrain.has_collision_at(player.global_position.x, player.global_position.z)
	player.process_mode = Node.PROCESS_MODE_INHERIT if ground_ready else Node.PROCESS_MODE_DISABLED
	# Anyone who slipped under the ground (a glitch through a seam, a bad teleport) is put back on top
	# rather than left to fall, or to float on the water table buried far below.
	var ground := terrain_gen.height(player.global_position.x, player.global_position.z)
	if player.piloting == null and player.global_position.y < ground - UNDERGROUND and _in_vault().is_empty():
		player.global_position.y = ground + 0.3
		player.velocity = Vector3.ZERO
	_since_save += delta
	if _since_save >= AUTOSAVE_SECONDS:
		write_save()


func _exit_tree() -> void:
	write_save()


## v12 T1: the tutorial's step, measured each frame (look and walk add up as you go), moved on once a step
## is met, and its card and marker shown. Off by the setting, for a guest (the host's world is no first
## hour), in a capture unless posed, or once every step is done or skipped.
func _update_tutorial(delta: float) -> void:
	var i := Tutorial.current(save.told)
	if not tutorial_on or Net.is_guest() or player.dead or i < 0 or (Capture.active() and not _tut_posed):
		tutorial_card.show_step(-1, "", false, Vector2.ZERO)
		return
	_tut_seconds += delta
	if not is_nan(_tut_yaw):
		_tut_turned += absf(wrapf(player.view_yaw - _tut_yaw, -PI, PI))
	_tut_yaw = player.view_yaw
	if _tut_at != Vector3.INF and player.piloting == null:
		_tut_walked += minf(Vector2(player.global_position.x - _tut_at.x, player.global_position.z - _tut_at.z).length(), 2.0)
	_tut_at = player.global_position
	# v12 T2: the step's test counts every base piece; four times a second is plenty.
	_tut_check -= delta
	if _tut_check > 0.0:
		_tut_mark(i)
		return
	_tut_check = 0.25
	var state := {
		"seconds": _tut_seconds, "turned": _tut_turned, "walked": _tut_walked, "inventory": player.inventory,
		"stations": stations.map(func(st: Station) -> String: return st.kind),
		"built": base.count_of(VoidBuild.PIECES), "goal": save.goal,
	}
	var told := Tutorial.advance(save.told, state)
	if told != save.told:
		save.told = told
		audio.play("chime", player.global_position + Vector3(0, 1.6, 0), -10.0)
		i = Tutorial.current(save.told)
		if i < 0:
			hud.message("Tutorial done. Goals (top left) lead on from here.")
			tutorial_card.show_step(-1, "", false, Vector2.ZERO)
			return
	_tut_mark(i)


var _tut_check := 0.0


## The tutorial card for step `i`, its marker over the step's target when that's in view.
func _tut_mark(i: int) -> void:
	var step: Dictionary = Tutorial.STEPS[i]
	var key := _bound_key(step.action) if step.action != "" else ""
	var target := _tutorial_target(step.target)
	var marked := target != Vector3.INF and not player.camera.is_position_behind(target)
	tutorial_card.show_step(i, key, marked, player.camera.unproject_position(target) if marked else Vector2.ZERO)


## The first key or mouse button bound to `action`, as the controls page names it.
func _bound_key(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return Controls.event_text(e)
	return ""


## Where the tutorial's marker points for `what` (Tutorial.STEPS target), lifted to stand over it;
## Vector3.INF for nothing, or nothing near enough.
func _tutorial_target(what: String) -> Vector3:
	var at := player.global_position
	match what:
		"node":
			var n := nodes.nearest(at, Tutorial.REACH)
			return n + Vector3(0, 1.6, 0) if n != Vector3.INF else Vector3.INF
		"pod":
			return pod.global_position + Vector3(0, 3.0, 0) if pod.global_position.distance_to(at) < Tutorial.REACH * 2.0 else Vector3.INF
		"fabricator", "smelter":
			for st in stations:
				if st.kind == what and st.global_position.distance_to(at) < Tutorial.REACH:
					return st.global_position + Vector3(0, 2.2, 0)
	return Vector3.INF


var _goal_timer := 0.0


## Once a second: has the goal you're on been met? Then on to the next, and say so.
func _update_goal(delta: float) -> void:
	_goal_timer -= delta
	if _goal_timer > 0.0:
		return
	_goal_timer = 1.0
	var next := Goals.advance(save.goal, _goal_state())
	if next != save.goal:
		hud.message("Goal done: %s" % Goals.LIST[next - 1][1])
		audio.play("chime", player.global_position + Vector3(0, 1.6, 0), -4.0)
		var was := save.goal
		save.goal = next
		# Outhold breathing is the story's turn: the epilogue opens then, whatever goals come after.
		if was <= Goals.index("breathable") and Goals.breathes(next):
			save.kept_since = sky.time
			log_panel.show_ending(save.logs, _ending())
			music.hold("ending", 150.0)
		# Lighting the Beacon is the end of the story: its own epilogue over the first.
		# Played out first (StoryScene: the beam, the Holders' answer, the credits), the epilogue after.
		elif was <= Goals.index("beacon") and next > Goals.index("beacon"):
			music.hold("ending", 240.0)
			if Capture.active():
				log_panel.show_ending(save.logs, _ending())
			else:
				StoryScene.play_ending(self).done.connect(func() -> void: log_panel.show_ending(save.logs, _ending()))
	# A world finished before the counter existed starts counting now.
	if Goals.breathes(save.goal) and save.kept_since < 0.0:
		save.kept_since = sky.time
	_update_story()
	_update_sighted()
	if _night_nudge:
		hud.show_goal("NIGHT  Get warm before the suit's HEAT runs out\nStand by a heater (B), or get inside the pod.")
	elif save.goal >= Goals.LIST.size():
		hud.show_goal("")
	else:
		hud.show_goal("GOAL  %s\n%s" % [Goals.LIST[save.goal][1], Goals.LIST[save.goal][2]])


## v12 story: the pilot's diary entries now due go into the log, and side goals newly met pay their reward.
func _update_story() -> void:
	var gs := _goal_state()
	var beaten: Array = defeated.keys()
	var visited: Array = [save.body]
	for body: String in save.worlds:
		visited.append(body)
		beaten.append_array(Array((save.worlds[body] as SaveData).defeated))
	var state := {"goal": save.goal, "visited": visited, "planet": gs.planet, "defeated": beaten, "logs": Array(save.logs), "beacon": save.beacon, "inventory": player.inventory}
	for id: String in Story.due(state, save.logs):
		save.logs.append(id)
		hud.message("Diary: \"%s\" (L to read)." % Story.DIARY[id][1])
	# v13 X2: a card in the logs for each stage the world has reached.
	for id: String in StageMoments.due(save.body, planet, save.logs):
		save.logs.append(id)
	for id: String in Goals.sides_due(state, save.sides):
		save.sides.append(id)
		var reward: Dictionary = Goals.SIDE[id].reward
		for item: String in reward:
			player.inventory = Inventory.add(player.inventory, item, int(reward[item]))
		hud.message("Side goal done: %s. Reward: %s." % [Goals.SIDE[id].title, _items_text(reward)])
		audio.play("chime", player.global_position + Vector3(0, 1.6, 0), -6.0)


## Which ending the Beacon brought ("living" or "kept"), for the ending sequence (Story.ending_lines).
func ending_variant() -> String:
	return Story.ending_variant(_goal_state().planet)


## The epilogue and what it took, once Outhold breathes; "" before.
func _ending() -> String:
	if not Goals.breathes(save.goal):
		return ""
	var bosses := defeated.size()
	for w: SaveData in save.worlds.values():
		bosses += w.defeated.size()
	var days := int(sky.time / SkyCycle.DAY_SECONDS) + 1
	var kept := Pressure.days(save.kept_since, sky.time)
	var keep := "" if kept <= 1 else "Kept alive %d days since. The planet pushes back harder; keep the machines running.\n" % kept
	var lit := "[color=#7fd8c0][b]THE BEACON IS LIT[/b][/color]\n%s\n\n%s\n\n" % [HolderLogs.BEACON_EPILOGUE, "\n".join(Story.ending_lines(ending_variant()))] if Beacon.lit(save.beacon) else ""
	return lit + "[color=#7fd8c0][b]OUTHOLD BREATHES[/b][/color]\n%s\n\nDay %d · %d of %d worlds walked · %d guardians beaten · %d of %d logs found\n%s" % [
		HolderLogs.EPILOGUE, days, save.worlds.size() + 1,
		SolarSystem.BODIES.values().filter(func(b: Dictionary) -> bool: return b.landable).size(),
		bosses, Story.holder_count(save.logs), HolderLogs.LOGS.size() + HolderLogs.NOTES.size() + HolderLogs.RECORDS.size(), keep]


## What the goals look at (see Goals.met).
func _goal_state() -> Dictionary:
	return {
		"inventory": player.inventory,
		"stations": stations.map(func(st: Station) -> String: return st.kind),
		"built": base.count_of(VoidBuild.PIECES),
		# Terraforming goals are about Outhold, wherever you are now.
		"planet": planet if save.body == "outhold" else (save.worlds.outhold as SaveData).planet if save.worlds.has("outhold") else {},
		"defeated": defeated.keys(),
		"ships": ships.filter(func(sb: ShipBody) -> bool: return is_instance_valid(sb)).map(func(sb: ShipBody) -> Array: return sb.ship.blocks.values().map(func(b: Dictionary) -> String: return b.kind)),
		"body": save.body,
		"shipping": not save.shipments.is_empty(),
		"logs": save.logs,
		"beacon": save.beacon,
	}


func write_save() -> void:
	_since_save = 0.0
	# Screenshot runs pose the world; they never touch the player's save. Mid-trip, the save already
	# holds the destination's world and must not be overwritten with this one's.
	if Capture.active() or _travelling:
		return
	# A guest plays in the host's world, which isn't theirs to save; only their character goes home.
	if Net.is_guest():
		_write_character()
		return
	_gather_save()
	_write_file(save)
	if is_instance_valid(save_badge) and save_badge.is_inside_tree():
		save_badge.flash()


## Everything in the world now, into `save`.
func _gather_save() -> void:
	# Local position: on quit the player may already be out of the tree, and Main sits at the origin.
	save.player_position = player.standing_spot()
	save.view_yaw = player.view_yaw
	save.time = sky.time
	save.health = player.vitals.health
	save.stamina = player.vitals.stamina
	save.oxygen = player.vitals.oxygen
	save.breach = player.vitals.breach
	save.heat = player.vitals.heat
	save.inventory = player.inventory
	save.mined = PackedStringArray(nodes.mined.keys())
	save.defeated = PackedStringArray(defeated.keys())
	save.pieces = base.pieces.duplicate(true)
	if not _bed_ok():
		save.bed = ""
	save.planet = planet.duplicate()
	save.explored = Explore.encode(explored)
	save.dug = terrain_gen.dug_save()
	save.factory_items = _factory_contents()
	save.battery = battery_charge
	save.room_air = room_air
	save.ships = []
	save.aboard = ships.find(player.piloting) if player.piloting != null else -1
	for sb in ships:
		var blocks := []
		for c: Vector3i in sb.ship.blocks:
			blocks.append([c.x, c.y, c.z, sb.ship.blocks[c].kind, sb.ship.blocks[c].dir])
		var wear := []
		for c: Vector3i in sb.wear:
			wear.append([c.x, c.y, c.z, sb.wear[c]])
		save.ships.append({"transform": sb.transform, "blocks": blocks, "h2": sb.h2, "tank": sb.tank, "sid": sb.sid, "wear": wear, "hold": sb.hold, "large": sb.ship.large, "builder": sb.builder, "power": sb.charge, "assembly": sb.assembly})
	save.meals = player.meals.duplicate()
	save.stims = player.stims.duplicate()
	save.module = player.module
	save.trauma = player.trauma.duplicate()
	save.condition = player.condition.duplicate()
	save.levels = player.levels.duplicate()
	save.rested = [player.rested, player.rested_comfort]
	save.caches = []
	for c in caches:
		save.caches.append({"x": c.position.x, "z": c.position.z, "items": c.items, "id": c.pid, "owner": c.owner_key})
	# What thieves are carrying off is saved as dropped where they are (a pack still to get its id).
	for c: Creature in creatures:
		if is_instance_valid(c) and not c.carried.is_empty():
			save.caches.append({"x": c.position.x, "z": c.position.z, "items": c.carried, "id": 0, "owner": c.carried_owner})
	save.stations = []
	for st in stations:
		save.stations.append({"kind": st.kind, "x": st.position.x, "z": st.position.z, "yaw": st.rotation.y})


## A guest: put what they carry, eat and have done into their own save, leaving their world as it was.
func _write_character() -> void:
	var own := _fresh_save()
	if FileAccess.file_exists(save_path):
		var result := SaveData.parse(FileAccess.get_file_as_string(save_path))
		if result.data == null:
			push_error("Your own save at %s can't be read (%s), so this session's items weren't saved into it." % [save_path, result.error])
			return
		own = result.data
	save.inventory = player.inventory
	save.meals = player.meals
	save.stims = player.stims
	save.module = player.module
	save.trauma = player.trauma
	save.condition = player.condition
	save.levels = player.levels
	save.rested = [player.rested, player.rested_comfort]
	own.carry_character(save)
	_write_file(own)


func _write_file(data: SaveData) -> void:
	if Capture.active():
		return
	# Write beside the save and swap, so a crash mid-write never leaves half a file.
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Could not write the save to %s: %s" % [tmp, error_string(FileAccess.get_open_error())])
		return
	f.store_string(data.to_json())
	f.close()
	var err := DirAccess.rename_absolute(tmp, save_path)
	if err != OK:
		push_error("Could not move the new save into place at %s: %s" % [save_path, error_string(err)])


## The saved world, or a new one. A save that can't be read is set aside (never overwritten) and a new
## world starts, with the reason in the log.
func _load_save() -> SaveData:
	if carried != null:
		var s := carried
		carried = null
		return s
	if FileAccess.file_exists(save_path) and not Capture.active():
		var result := SaveData.parse(FileAccess.get_file_as_string(save_path))
		if result.data != null:
			return result.data
		var aside := "%s.bad-%d" % [save_path, Time.get_unix_time_from_system()]
		DirAccess.rename_absolute(save_path, aside)
		push_error("The save could not be read (%s); it was moved to %s and a new world started." % [result.error, aside])
	var fresh := _fresh_save()
	# Screenshot runs can start on another body: --capture-body=<id>.
	for arg: String in OS.get_cmdline_user_args():
		if Capture.active() and arg.begins_with("--capture-body="):
			var body := arg.trim_prefix("--capture-body=")
			assert(SolarSystem.BODIES.has(body) and SolarSystem.BODIES[body].landable, "no landable body %s" % body)
			fresh.body = body
			fresh.planet = SolarSystem.first_planet(body)
	return fresh


## v12 T7: this world's tuning with every key filled in (see Hardship.tune).
func tune() -> Dictionary:
	return Hardship.tune(save.difficulty, save.tuning)


## The most creatures out at once around you: day or night, scaled by the world's creature density.
func _creature_cap() -> int:
	return roundi((MAX_CREATURES_NIGHT if _night() else MAX_CREATURES_DAY) * float(tune().density))


## A recipe's or piece's cost in this world: scaled by the tuning's `costs` (Creative: free).
func cost_of(cost: Dictionary) -> Dictionary:
	return Hardship.scale_cost(cost, float(tune().costs))


## The milestone ladder (or the Beacon's phases) in this world: costs scaled by the tuning's `milestones`.
func ladder(tiers: Array = Milestones.TIERS) -> Array:
	return Hardship.ladder(tiers, float(tune().milestones))


## A new world: the seed picked on the menu, morning, and a hand drill.
func _fresh_save() -> SaveData:
	var fresh := SaveData.new()
	fresh.world_seed = new_world_seed
	fresh.difficulty = new_world_difficulty
	fresh.tuning = new_world_tuning.duplicate()
	fresh.time = SkyCycle.DAY_SECONDS * 0.3
	fresh.inventory = {"hand_drill": 1}
	fresh.opened = false
	return fresh


## What a blow on creature `c` struck from `from` looks like: a light one on plates glances off in sparks;
## anything else opens it in a spray of its blood, more for a heavy one, splashing the ground beyond it.
func _blow_fx(c: Creature, heavy: bool, from: Vector3) -> void:
	var along := c.global_position - from
	along.y = 0.0
	along = along.normalized() if along.length() > 0.01 else -player.global_basis.z
	var size := float(c.def.size)
	var at := c.global_position + Vector3(0, 0.6 * size, 0) - along * 0.35 * size
	var blood: Color = c.def.blood
	var glow: bool = c.def.get("glow", false)
	if c.def.has("armor") and not heavy:
		Effects.sparks(self, at, along)
		Effects.wound(self, at, along, blood, glow, 4)
		return
	Effects.wound(self, at, along, blood, glow, 40 if heavy else 22)
	for i in (3 if heavy else 1):
		var spot := c.global_position + along.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * _rng.randf_range(0.6, 1.8) * size
		splats.splat(Vector3(spot.x, terrain_gen.height(spot.x, spot.z), spot.z), blood, _rng.randf_range(0.35, 0.7) * size, _rng.randf() * TAU)


var _cast_ready := 0.0


## Fire the best caster carried along the aim, spending a bolt and some stamina.
func fire_caster() -> void:
	var caster := Gear.best(player.inventory, "ranged")
	if caster == "":
		return
	var bolt := Ranged.best_bolt(player.inventory)
	if bolt == "":
		hud.message("No bolts. A fabricator makes them from iron rods.")
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _cast_ready:
		return
	var left: Variant = player.vitals.spend_stamina(Ranged.STAMINA)
	if left == null:
		return
	player.vitals = left
	_cast_ready = now + Ranged.COOLDOWN
	player.inventory = Inventory.pay(player.inventory, {bolt: 1})
	# The camera sits behind the shoulder, so the bolt flies from the muzzle to whatever the crosshair is on.
	var eye := player.camera.global_position
	var look := -player.camera.global_basis.z
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + look * Ranged.REACH)
	ray.exclude = [player.get_rid()]
	var on := get_world_3d().direct_space_state.intersect_ray(ray)
	var aim: Vector3 = on.position if not on.is_empty() else eye + look * Ranged.REACH
	var b := Bolt.new()
	b.from = player.global_position + Vector3(0, 1.4, 0) + player.camera.global_basis.x * 0.3 + look * 0.6
	b.dir = (aim - b.from).normalized()
	b.damage = Gear.damage(player.levels, caster) * float(Ranged.BOLTS[bolt])
	b.exclude = [player.get_rid()]
	b.landed.connect(_bolt_landed)
	player.show_caster(caster)
	add_child(b)
	audio.play("click", b.from, 2.0)


## A bolt struck something: a creature takes it as a blow from where it was fired, anything else sparks.
func _bolt_landed(b: Bolt, collider: Object, at: Vector3) -> void:
	Effects.sparks(self, at, b.dir)
	if collider is Creature:
		var c := collider as Creature
		if c.state == Creature.State.DEAD:
			return
		if c.puppet:
			do_op({"op": "hit", "cid": c.cid, "damage": b.damage, "stagger": 1.0, "ranged": true})
			c.rock(b.from, Creatures.recoil_power(b.damage, c.max_hp, 1.0))
		else:
			if Net.role == Net.Role.HOST:
				c.last_hit_by = b.by if b.by != 0 else multiplayer.get_unique_id()
			c.take_hit(b.damage, b.from, 1.0)
		audio.play("hit_plate" if c.def.has("armor") else "hit_flesh", at)
		_blow_fx(c, false, b.from)


## A blow: creatures in the arc in front of you take it first; otherwise whatever node lies along the
## aim, within reach of the body. A heavy one hits harder and staggers more (see Combat.HEAVY_DAMAGE).
func _on_swung(from: Vector3, direction: Vector3, heavy: bool, step: int = 0) -> void:
	var weapon := Gear.best(player.inventory, "weapon")
	var drill_id := Gear.best(player.inventory, "drill")
	var damage := Gear.damage(player.levels, weapon) if weapon != "" else Gear.damage(player.levels, drill_id) * DRILL_AS_WEAPON if drill_id != "" else 5.0
	var striking := weapon if weapon != "" else drill_id
	if striking != "":
		damage *= Gear.hit_scale(player.condition, striking)
	var power := VoidCombat.HEAVY_DAMAGE if heavy else VoidCombat.COMBO_DAMAGE[step]
	var stagger := VoidCombat.HEAVY_STAGGER if heavy else 1.0
	damage *= power
	var facing := Vector3(direction.x, 0, direction.z).normalized()
	var landed := false
	var plated := false
	# A drill on a ship grinds the block it hits back into what it was made of.
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * 12.0)
	ray.exclude = [player.get_rid()]
	var on := get_world_3d().direct_space_state.intersect_ray(ray)
	if not on.is_empty() and on.collider is ShipBody and (on.position as Vector3).distance_to(player.global_position + Vector3(0, 1.0, 0)) < REACH + 1.0:
		var sb := on.collider as ShipBody
		var cell := sb.cell_at(on.position, on.normal, sb.ship.cell_size() * 0.5)
		if sb.ship.blocks.has(cell):
			var kind: String = sb.ship.blocks[cell].kind
			Effects.burst(self, on.position, Color(1.0, 0.75, 0.3), 10)
			do_op({"op": "ship_hit", "sid": sb.sid, "cell": [cell.x, cell.y, cell.z], "damage": 40.0, "kind": kind})
			return
	for c: Creature in remote_creatures.values():
		var to_c := c.global_position - player.global_position
		to_c.y = 0.0
		if c.state != Creature.State.DEAD and not c.aloft() and to_c.length() < MELEE_RANGE + float(c.def.size) * 0.5 and facing.dot(to_c.normalized()) > MELEE_ARC:
			do_op({"op": "hit", "cid": c.cid, "damage": damage, "stagger": stagger})
			plated = plated or c.def.has("armor")
			c.rock(player.global_position, Creatures.recoil_power(damage, c.max_hp, stagger))
			_blow_fx(c, heavy, player.global_position)
			landed = true
	for c in creatures:
		if c.state == Creature.State.DEAD or c.aloft():
			continue
		var to := c.global_position - player.global_position
		to.y = 0.0
		if to.length() < MELEE_RANGE + float(c.def.size) * 0.5 and facing.dot(to.normalized()) > MELEE_ARC:
			if Net.role == Net.Role.HOST:
				c.last_hit_by = multiplayer.get_unique_id()
			c.take_hit(damage, player.global_position, stagger)
			plated = plated or c.def.has("armor")
			player.shake(0.25)
			audio.play("hit_plate" if c.def.has("armor") and not heavy else "hit_flesh", c.global_position + Vector3(0, 0.6, 0))
			_blow_fx(c, heavy, player.global_position)
			landed = true
	if landed:
		if striking != "":
			_wear(striking)
		if plated and not heavy:
			_hint("heavy")
		player.punch(facing, 1.0 if heavy else 0.35)
		if heavy:
			player.shake(0.12)
		hit_stop(VoidCombat.HEAVY_HIT_STOP if heavy else VoidCombat.HIT_STOP)
		return
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 12.0, NodeField.LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		# A drill on bare ground digs a little of it away.
		if not on.is_empty() and on.collider is Node and terrain.is_ancestor_of(on.collider as Node) and Gear.best(player.inventory, "drill") != "" and (on.position as Vector3).distance_to(player.global_position + Vector3(0, 1.0, 0)) <= REACH:
			Effects.dust(self, on.position, Color(0.55, 0.5, 0.45), 0.7)
			audio.play("hit_rock", on.position, -6.0)
			do_op({"op": "dig", "tool": "hand", "x": (on.position as Vector3).x, "z": (on.position as Vector3).z})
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
	Effects.dust(self, at, (NodeLook.COLORS[kind] as Color).lightened(0.3), 0.7)
	audio.play("hit_rock", at)
	# Afloat in zero-g there's nothing to brace on: the blow lands softer and kicks you back off the node.
	nodes.hit(body, Gear.damage(player.levels, drill) * Gear.hit_scale(player.condition, drill) * power * ZeroG.mine_share(player.floating))
	if player.floating:
		player.velocity = ZeroG.recoil(player.velocity, player.global_position + Vector3(0, 1.0, 0), at)
		_hint("zero_g_mining")
	_wear(drill)


## One landed blow's wear on `id`; says so the moment it turns worn, since from then it hits softer.
func _wear(id: String) -> void:
	var was := Gear.is_worn(player.condition, id)
	player.condition = Gear.worn(player.condition, id, player.levels)
	# Told halfway, well before it turns worn.
	if Gear.condition(player.condition, id) < 0.5:
		_hint("wear")
	if not was and Gear.is_worn(player.condition, id):
		hud.message("Your %s is worn and hits softer. Repair it at a fabricator (Tab)." % Items.display_name(id))


## The journal's running counters (Journal): time played here, ground covered on foot or flown, and any
## creature that comes within JOURNAL_MEET of the pilot entered in the bestiary.
const JOURNAL_MEET := 25.0
var _journal_at := Vector3.INF
var _journal_scan := 0.0


func _update_journal(delta: float) -> void:
	if player.dead or Capture.active():
		return
	Journal.bump(save.stats, "played", delta)
	Journal.bump(save.stats, "time:" + save.body, delta)
	var here := player.global_position
	if _journal_at != Vector3.INF:
		var step := Vector2(here.x - _journal_at.x, here.z - _journal_at.z).length()
		# A jump between frames is a teleport (travel, respawn), not ground covered.
		if step < 60.0 * maxf(delta, 0.016):
			Journal.bump(save.stats, "flown" if player.piloting != null else "walked", step)
	_journal_at = here
	if multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty():
		Journal.bump(save.stats, "coop", delta)
	_achievement_clock -= delta
	if _achievement_clock <= 0.0:
		_achievement_clock = ACHIEVEMENT_EVERY
		_check_achievements()
	_journal_scan -= delta
	if _journal_scan > 0.0:
		return
	_journal_scan = 0.5
	for c: Creature in creatures:
		if is_instance_valid(c) and c.global_position.distance_to(here) < JOURNAL_MEET:
			Journal.meet(save.stats, c.kind)


## v12 T6: how often (s) the achievements are looked over.
const ACHIEVEMENT_EVERY := 2.0
var _achievement_clock := ACHIEVEMENT_EVERY


## Any achievement newly earned is kept in the character and toasted (Achievements).
func _check_achievements() -> void:
	var now := Achievements.check(_achievement_facts())
	var fresh := Achievements.fresh(save.achievements, now)
	for id in fresh:
		save.achievements.append(id)
		achievement_toast.push(id)
	if not fresh.is_empty():
		audio.ui("ui_milestone")


## What Achievements.check reads: the journal's counters, goals done, worlds walked, Outhold's stage, the
## Beacon and its ending, logs read, the best gear level.
func _achievement_facts() -> Dictionary:
	var bodies: Array = [save.body]
	bodies.append_array(save.worlds.keys())
	var outhold: Dictionary = planet if save.body == "outhold" else (save.worlds["outhold"] as SaveData).planet if save.worlds.has("outhold") else {}
	var total := HolderLogs.LOGS.size() + HolderLogs.NOTES.size() + HolderLogs.RECORDS.size()
	var read := 0
	for id: String in save.logs:
		if HolderLogs.LOGS.has(id) or HolderLogs.NOTES.has(id) or HolderLogs.RECORDS.has(id):
			read += 1
	var best := 1
	for id: String in save.levels:
		best = maxi(best, int(save.levels[id]))
	var lit := Beacon.lit(save.beacon)
	return {
		"stats": save.stats, "goal": save.goal, "bodies": bodies,
		"outhold_stage": Terraform.stage_index(outhold) if not outhold.is_empty() else 0,
		"beacon_lit": lit, "ending": ending_variant() if lit else "",
		"logs_read": read, "logs_total": total, "max_level": best,
	}
func _on_player_joined(n: String) -> void:
	hud.message("%s joined." % n)
	audio.ui("ui_select")


func _on_player_left(n: String) -> void:
	hud.message("%s left." % n)


func _on_kicked(why: String) -> void:
	hud.message("%s Playing on alone." % why)


## Guest: a boss special or phase turn the host's BossBrain sent (Net.send_boss_fx), drawn here.
func boss_fx(ev: Dictionary) -> void:
	_boss_view.play(ev)


func toggle_journal() -> void:
	journal.toggle(_journal_view())


## What the journal shows: the goal now and those done, logs found, the stats, every world's planet.
func _journal_view() -> Dictionary:
	var planets := {save.body: planet}
	for b: String in save.worlds:
		planets[b] = (save.worlds[b] as SaveData).planet
	return {
		"goal": save.goal, "logs": save.logs, "stats": save.stats, "milestone": save.milestone,
		"body": save.body, "planets": planets, "terrain": terrain_gen,
		"achievements": save.achievements,
	}


func _on_node_broken(kind: String, id: String, at: Vector3) -> void:
	do_op({"op": "mined", "id": id})
	Journal.bump(save.stats, "mined")
	Journal.bump(save.stats, "mined:" + kind)
	var got := Nodes.drops(kind, id)
	if _drilling != null:
		do_op({"op": "hold_stow", "sid": _drilling.sid, "items": got})
	else:
		var parts: PackedStringArray = []
		for item: String in got:
			player.inventory = Inventory.add(player.inventory, item, int(got[item]))
			parts.append("+%d %s" % [got[item], Items.display_name(item)])
		hud.message(", ".join(parts))
	Effects.burst(self, at + Vector3(0, 0.6, 0), NodeLook.COLORS[kind], 30)
	Effects.dust(self, at + Vector3(0, 0.3, 0), (NodeLook.COLORS[kind] as Color).lightened(0.3), 2.2)
	Effects.shockwave(self, at, (NodeLook.COLORS[kind] as Color).lightened(0.3), 1.8)
	if _drilling == null:
		Effects.glint(self, at + Vector3(0, 0.9, 0), NodeLook.COLORS[kind])
	audio.play("break_rock", at, 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		pause.show_hardship(save.difficulty, save.tuning)
		pause.toggle()
	elif event.is_action_pressed("inventory"):
		craft.toggle()
		_refresh_craft()
	elif event.is_action_pressed("build"):
		build_mode = not build_mode
		player.building = build_mode
		_show_build_hint()
	elif build_mode and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode >= KEY_0 and (event as InputEventKey).keycode <= KEY_9:
		# Digits pick within a page of nine; 0 turns the page (building, terraforming, factory, power).
		var key := (event as InputEventKey).keycode
		var page := BUILD_ORDER.find(_build_kind) / 9
		if key == KEY_0:
			page = (page + 1) % ceili(BUILD_ORDER.size() / 9.0)
			_build_kind = BUILD_ORDER[page * 9]
		elif page * 9 + key - KEY_1 < BUILD_ORDER.size():
			_build_kind = BUILD_ORDER[page * 9 + key - KEY_1]
		_ghost_key = ""
		_show_build_hint()
	elif (build_mode or ship_build) and (event.is_action_pressed("pick_next") or event.is_action_pressed("pick_prev")):
		# The pad's way through the pieces (and the keyboard's brackets): one step along the order, wrapping.
		var step := 1 if event.is_action_pressed("pick_next") else -1
		if build_mode:
			_build_kind = BUILD_ORDER[posmod(BUILD_ORDER.find(_build_kind) + step, BUILD_ORDER.size())]
			_ghost_key = ""
			_show_build_hint()
		else:
			_ship_kind = SHIP_ORDER[posmod(SHIP_ORDER.find(_ship_kind) + step, SHIP_ORDER.size())]
			_show_ship_hint()
	elif build_mode and event.is_action_pressed("blueprint"):
		blueprint_key()
	elif build_mode and not _blueprint.is_empty() and event.is_action_pressed("use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var at: Variant = _aimed_cell()
		if at != null:
			place_blueprint(at as Vector2i)
	elif build_mode and not _blueprint.is_empty() and event.is_action_pressed("rotate"):
		_bp_turns = (_bp_turns + 1) % 4
		_bp_ghost_at = ""
	elif build_mode and event.is_action_pressed("use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		place_aimed()
	elif build_mode and event.is_action_pressed("remove"):
		remove_aimed()
	elif build_mode and event.is_action_pressed("rotate"):
		_build_dir = (_build_dir + 1) % 4
		_ghost_key = ""
		_show_build_hint()
	elif event.is_action_pressed("ship_build"):
		ship_build = not ship_build
		build_mode = false
		player.building = ship_build
		_show_ship_hint()
	elif ship_build and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode >= KEY_0 and (event as InputEventKey).keycode <= KEY_9:
		var key := (event as InputEventKey).keycode
		var page := SHIP_ORDER.find(_ship_kind) / 9
		if key == KEY_0:
			page = (page + 1) % ceili(SHIP_ORDER.size() / 9.0)
			_ship_kind = SHIP_ORDER[page * 9]
		elif page * 9 + key - KEY_1 < SHIP_ORDER.size():
			_ship_kind = SHIP_ORDER[page * 9 + key - KEY_1]
		_show_ship_hint()
	elif player.piloting != null and event.is_action_pressed("rotate"):
		if _dock_of(player.piloting) >= 0 or _dock_partner(player.piloting) != null:
			do_op({"op": "dock", "sid": player.piloting.sid})
		else:
			_refuel(player.piloting)
	elif ship_build and event.is_action_pressed("grid"):
		_ship_large = not _ship_large
		_show_ship_hint()
	elif ship_build and event.is_action_pressed("rotate"):
		_ship_dir = (_ship_dir + 1) % 6
		_show_ship_hint()
	elif ship_build and event.is_action_pressed("use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		place_ship_block()
	elif event.is_action_pressed("lock_on") and not build_mode and not ship_build and player.piloting == null:
		toggle_lock()
	elif ship_build and event.is_action_pressed("remove"):
		remove_ship_block()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_F2:
		quality = Scenery.next(quality)
		_apply_quality()
		_save_quality()
		hud.message("Graphics: %s" % quality.capitalize())
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == TutorialCard.SKIP_KEY and Tutorial.current(save.told) >= 0:
		save.told = Tutorial.skip(save.told)
		hud.message("Tutorial skipped. Goals (top left) still lead the way.")
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_F3:
		perf_overlay.toggle()
	elif event.is_action_pressed("system_map") and world_map.visible:
		world_map.close()
	elif event.is_action_pressed("system_map") and (player.piloting == null or _altitude(player.piloting) < SolarSystem.ESCAPE_ALTITUDE) and not system_map.visible:
		world_map.open(explored, _map_markers(), _last_colour_spots, Breath.world_colour(planet))
	elif event.is_action_pressed("system_map"):
		if Net.is_guest():
			hud.message("Only the host can take the group to another world.")
		elif system_map.visible:
			system_map.close()
		elif player.piloting == null:
			hud.message("You need a ship to travel.")
		elif _altitude(player.piloting) < SolarSystem.ESCAPE_ALTITUDE:
			hud.message("Climb above %d m to leave %s (now %d m)." % [int(SolarSystem.ESCAPE_ALTITUDE), SolarSystem.BODIES[save.body].name, int(_altitude(player.piloting))])
		else:
			system_map.open(save.body, player.piloting.h2)
	elif event.is_action_pressed("fire") and not player.dead and player.piloting == null:
		fire_caster()
	elif event.is_action_pressed("lamp") and not player.dead:
		player.set_lamp(not player.lamp_on())
		audio.ui("ui_tick")
		hud.message("Suit lamp on: it uses a little more air (T puts it out)." if player.lamp_on() else "Suit lamp off.")
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_L:
		log_panel.toggle(save.logs, _ending(), save.sides)
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_J:
		toggle_journal()
	elif event.is_action_pressed("players"):
		player_list.toggle()
	elif event.is_action_pressed("production"):
		production.visible = not production.visible
		production.show_rates(per_minute(), _supplied, _demanded, battery_charge, _battery_capacity, _makers, _users)
	elif event.is_action_pressed("cargo") and player.piloting != null:
		# The flown ship's cargo, from the pilot's seat: docked at a station, its cargo loads aboard here.
		var flown := player.piloting
		if flown.ship.hold_capacity() > 0 or flown.ship.assemblers() > 0 or _station_of(flown) != null:
			_use_hold(flown)
		else:
			hud.message("This ship has no cargo container.")
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("patch"):
		if player.vitals.breach == 0:
			hud.message("Your suit is whole.")
		elif not player.start_patch():
			hud.message("No Suit Patch. Make one anywhere (Tab): 1 plate, 2 silica.")
		else:
			hud.message("Patching the suit…")
	elif event.is_action_pressed("eat"):
		var ate := player.eat()
		if ate != "":
			Journal.bump(save.stats, "meals")
			Journal.bump(save.stats, "ate:" + ate)
			hud.message("You eat the %s." % Items.display_name(ate))
			audio.play("eat", player.global_position + Vector3(0, 1.5, 0), -3.0)
		else:
			hud.message(Food.refusal(player.inventory, player.meals))


func _stage_name(id: String) -> String:
	for st: Array in Terraform.STAGES:
		if st[0] == id:
			return st[1]
	return id


## A dust storm: warned of once, 30 s ahead; while it blows the suit uses air faster outside and
## creatures lose sight of you. Creatures' sight also follows the light on long-night worlds.
func _update_storm() -> void:
	var blow := VoidWeather.storm(save.world_seed, sky.time, planet)
	player.vitals.air_scale = lerpf(1.0, VoidWeather.STORM_AIR, blow) * float(tune().air)
	var light := Creatures.light_sight(sky.daylight(), _lit(), SolarSystem.long_night(save.body))
	for c: Creature in creatures:
		c.sight_scale = lerpf(1.0, VoidWeather.STORM_CREATURE_SIGHT, blow) * light
	var lead := VoidWeather.storm_in(save.world_seed, sky.time, planet)
	var coming := floori(sky.time / VoidWeather.WINDOW) + (0 if lead == 0.0 else 1)
	if lead != INF and coming != _storm_warned:
		_storm_warned = coming
		audio.play("alarm", player.global_position, -2.0)
		hud.message("%s %s! You'll see %d m, the suit burns air twice as fast outside, and creatures lose you in it." % [VoidWeather.storm_name(weather_fx.kind), "now" if lead == 0.0 else "in %d s" % ceili(lead), int(VoidWeather.STORM_SIGHT)])
	var window := floori(sky.time / VoidWeather.WINDOW)
	if blow > 0.0 and window != _storm_worn and not Net.is_guest():
		_storm_worn = window
		_storm_wear(window)


## How hard the kept world pushes back now (see Pressure).
func _pressure() -> float:
	return Pressure.of(Pressure.days(save.kept_since, sky.time))


## A storm on a kept world may knock one power machine offline (see Pressure.storm_wears), the one the
## seed picks among those running.
func _storm_wear(window: int) -> void:
	if not Pressure.storm_wears(save.world_seed, window, _pressure()):
		return
	var running := base.pieces.keys().filter(func(k: String) -> bool: return Factory.SOURCES.has(base.pieces[k].kind) and not base.is_offline(k))
	if running.is_empty():
		return
	running.sort()
	var key: String = running[hash([save.world_seed, window, "worn"]) % running.size()]
	do_op({"op": "wear", "key": key})
	hud.message("The storm clogged a %s: it's offline. E beside it repairs it (%s)." % [VoidBuild.PIECES[base.pieces[key].kind].name, _items_text(cost_of(LifeSupport.REPAIR_COST))])


## The home moon's terraforming (Outhold's), which wakes the bosses wherever they lie.
func _home_planet() -> Dictionary:
	if save.body == "outhold":
		return planet
	var home: Variant = save.worlds.get("outhold")
	return (home as SaveData).planet if home != null else {}


## A boss wakes as the home moon warms to its stage: the ground shudders, the beam goes up over its lair.
func _wake_lairs() -> void:
	for b: String in altars:
		var lair: Altar = altars[b]
		if not lair.is_awake() and not defeated.has(b) and Bosses.awake(b, _home_planet()):
			lair.wake()
			player.shake(0.6)
			audio.play("impact", player.global_position, -6.0)
			hud.message("The ground shudders: the %s has woken. A beam marks its lair (M); go when you're ready, and E there wakes it." % Bosses.DEFS[b].name)


## The height of this world's low ground: the lowest quarter of a sample around the landing site. Height
## fog pools below it.
func _basin_level() -> float:
	var heights: Array[float] = []
	for i in 400:
		var p := Vector2.from_angle(i * 2.39996) * sqrt(i / 400.0) * 900.0
		heights.append(terrain_gen.height(p.x, p.y))
	heights.sort()
	return heights[100]


## Where the heaters stand (x, z), gathered with the compass markers since it walks every piece.
func _heater_spots() -> Array[Vector2]:
	return _spots_of(HEATERS)


## Where base pieces of `kinds` stand (x, z).
func _spots_of(kinds: Array) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for key: String in base.pieces:
		if (base.pieces[key].kind as String) in kinds:
			spots.append(VoidBuild.cell_centre(VoidBuild._cell_from(key)))
	return spots


## Expeditions: relays refill the suit, a spare canister goes in when the air nearly runs out, and the
## metres to spare on the way back to air are worked out for the HUD. Returns those metres (INF when air
## isn't running down).
func _update_expedition() -> float:
	var here := Vector2(player.global_position.x, player.global_position.z)
	var rovers := _update_rover_tanks()
	player.refill = _relay_near(here)
	var riding: ShipBody = player.piloting if player.piloting in rovers else null
	if riding == null and player.piloting != null and not player.breathable:
		_hint("cabin_air")
	if riding != null:
		var given := Expedition.tank_gives(riding.tank, player.vitals.max_oxygen - player.vitals.oxygen, get_process_delta_time())
		riding.tank -= given
		player.vitals.oxygen += given
		# A guest's breathing goes to the host's tank, a second's worth at a time.
		if Net.is_guest():
			_air_drawn += given
			_air_draw_timer -= get_process_delta_time()
			if _air_draw_timer <= 0.0 and _air_drawn > 0.0:
				do_op({"op": "air_draw", "sid": riding.sid, "air": _air_drawn})
				_air_drawn = 0.0
				_air_draw_timer = 1.0
	hud.show_rover_tank(riding.tank / riding.ship.air_capacity() if riding != null else -1.0)
	var flown := player.piloting
	hud.show_ship_power(Ship.power_text(flown.charge, flown.ship.battery_capacity(), flown.power_share, flown.ship.machines_working(true, Ship.refinable(flown.hold) != "", Ship.next_assembly(flown.hold, flown.assembly) != "")) if flown != null else "")
	_hint_ship_power()
	var outside := not (player.breathable or player.refill)
	var canisters := Inventory.count(player.inventory, "oxygen_canister")
	if outside and Expedition.switch_canister(player.vitals.air_seconds(false, player.sprinting), canisters):
		player.inventory = Inventory.pay(player.inventory, {"oxygen_canister": 1})
		player.vitals.oxygen = minf(player.vitals.max_oxygen, player.vitals.oxygen + Expedition.CANISTER_AIR)
		audio.play("hiss", player.global_position, -4.0)
		hud.message("Switched in a spare oxygen canister (%d left)." % (canisters - 1))
		canisters -= 1
	if not outside:
		_turn_back_warned = false
		return INF
	var home := INF
	for s: Vector2 in _air_spots:
		home = minf(home, s.distance_to(here))
	for sb: ShipBody in rovers:
		if sb.tank > 0.0:
			home = minf(home, Vector2(sb.global_position.x, sb.global_position.z).distance_to(here))
	var spare := Expedition.spare(Expedition.air_with_spares(player.vitals.oxygen, canisters, player.vitals.drain(false)), FootMotor.RUN_SPEED, home)
	if spare != INF:
		_hint("air_range")
	if spare < Expedition.TURN_BACK and not _turn_back_warned:
		_turn_back_warned = true
		hud.message("Turn back! Your air barely reaches the nearest air (pod, base or relay). Oxygen relays and canisters let you go further.")
	return spare


## Whether you stand in light at night: your suit lamp, or within a powered floodlight's reach.
func _lit() -> bool:
	var here := Vector2(player.global_position.x, player.global_position.z)
	return player.lamp_on() or (power_share > 0.0 and _floodlights.any(func(f: Vector2) -> bool: return f.distance_to(here) <= VoidBuild.FLOODLIGHT_REACH))


## When each living air spot came alive (key "x:z" -> seconds of _clock), for the colour bloom (v13 W2);
## the ones alive in the first seconds after loading start full.
var _air_alive := {}
var _air_alive_ready := false
var _clock := 0.0


## The air spots the colour lives round (Breath), as x, z and reach: the pod always; generators and relays
## while life support has power. One that comes alive blooms out with a chord.
func _colour_spots() -> Array[Vector3]:
	_clock += get_process_delta_time()
	var spots: Array[Vector2] = [Vector2(pod.global_position.x, pod.global_position.z)]
	if life_share >= 1.0:
		spots.append_array(_spots_of(["o2_relay", "o2_generator"]))
	var alive := {}
	var out: Array[Vector3] = []
	for s: Vector2 in spots:
		var key := "%d:%d" % [roundi(s.x), roundi(s.y)]
		var since: float = _air_alive.get(key, -INF if not _air_alive_ready else _clock)
		if not _air_alive.has(key) and _air_alive_ready:
			audio.play("bloom", Vector3(s.x, terrain_gen.height(s.x, s.y) + 1.0, s.y), -4.0)
		alive[key] = since
		out.append(Vector3(s.x, s.y, Breath.bloom_radius(_clock - since)))
	_air_alive = alive
	# Power settles over the first moments after loading; what is alive by then starts full.
	_air_alive_ready = _clock > 2.0
	return out


## Whether a powered oxygen relay reaches `at` (x, z).
func _relay_near(at: Vector2) -> bool:
	return life_share >= 1.0 and _relays.any(func(r: Vector2) -> bool: return r.distance_to(at) <= Expedition.RELAY_REACH)


## Ships with air (rovers, and ships with oxygen tanks) top their tanks up parked by a relay or the pod.
## Returns those ships.
## Every copy tops them up alike; the world's authority's tanks go to guests with the ship sync.
func _update_rover_tanks() -> Array[ShipBody]:
	var rovers: Array[ShipBody] = []
	var pod_at := Vector2(pod.global_position.x, pod.global_position.z)
	for sb: ShipBody in ships:
		if not is_instance_valid(sb) or sb.ship.air_capacity() <= 0.0:
			continue
		rovers.append(sb)
		var cap := sb.ship.air_capacity()
		sb.tank = minf(sb.tank, cap)
		var at := Vector2(sb.global_position.x, sb.global_position.z)
		if _relay_near(at) or at.distance_to(pod_at) <= Expedition.RELAY_REACH:
			sb.tank = Expedition.tank_topped(sb.tank, get_process_delta_time(), cap)
	return rovers


## The cold of the night: the world tells the suit how hard it bites and whether anything warms you.
func _update_cold() -> void:
	var daylight := sky.daylight()
	player.chill = Cold.chill(daylight, float(planet.get("heat", 0.0)), save.body, Gear.insulation(player.inventory), Terraform.crust(planet)) * Stims.effect(player.stims, "chill") \
		* Modules.chill(player.module, Cold.BODY[save.body].gauge)
	player.ease = Cold.easing(daylight, save.body)
	var here := Vector2(player.global_position.x, player.global_position.z)
	player.warm = _sheltered() or (Cold.heaters_help(save.body) and _heaters.any(func(h: Vector2) -> bool: return h.distance_to(here) <= Cold.HEATER_REACH)) \
		or RegionFeatures.warms(terrain_gen, here)
	hud.set_gauge_name(Cold.BODY[save.body].gauge)
	if not player.warm and player.vitals.heat < Cold.MAX * 0.8:
		_hint("cold_" + save.body)
	_update_first_night()


## The first night: at dusk on a world whose nights chill, a warning (not in Ironman, which explains
## nothing); with no heater or room to go to, the goal panel nudges you to warmth until you reach it.
func _update_first_night() -> void:
	if _night_nudge and (player.warm or (sky.daylight() >= 1.0 and not SkyCycle.is_dusk(sky.time))):
		_night_nudge = false
		_goal_timer = 0.0
	if save.difficulty == "ironman" or float(Cold.BODY[save.body].night) <= 0.0 or not SkyCycle.is_dusk(sky.time):
		return
	if save.told.has("night"):
		return
	_hint("night")
	_night_nudge = not player.warm and _heaters.is_empty() and base.count_of({"o2_generator": 0}).is_empty()
	_goal_timer = 0.0


## The nearest machine knocked offline within reach of `at` (see LifeSupport), or "".
func _offline_near(at: Vector3) -> String:
	var best := ""
	var best_d := 3.5
	for key: String in base.pieces:
		if base.is_offline(key):
			var c := VoidBuild.cell_centre(VoidBuild._cell_from(key))
			var d := Vector2(at.x - c.x, at.z - c.y).length()
			if d < best_d:
				best_d = d
				best = key
	return best


## Repair an offline machine by hand, paying LifeSupport.REPAIR_COST from the pack or chests in reach.
func _repair(key: String) -> void:
	var cost := cost_of(LifeSupport.REPAIR_COST)
	if not Inventory.can_afford(player.inventory, cost):
		if not _fetch_for(cost, _repair.bind(key)):
			hud.message("Repairing the %s takes %s." % [VoidBuild.PIECES[base.pieces[key].kind].name, _items_text(cost)])
		return
	player.inventory = Inventory.pay(player.inventory, cost)
	do_op({"op": "repair", "key": key})
	audio.play("clunk", player.global_position)
	hud.message("The %s is back online." % VoidBuild.PIECES[base.pieces[key].kind].name)


## Whether you're out of a meteor's reach: indoors (the pod or a sealed room) or aboard a ship.
func _sheltered() -> bool:
	var here := player.global_position
	return player.piloting != null or pod.breathable_at(here) or base.breathable(here)


## Meteor showers: each impact of a shower window (see Meteors) is announced LEAD seconds ahead with a
## ring where it will land, around you. Sheltered, you are spared. Iron is left behind.
func _update_meteors() -> void:
	var t := sky.time
	# Skipped time (a load, a jump of the clock) doesn't rain down every impact it passed.
	var since := _meteor_clock if _meteor_clock >= 0.0 and t >= _meteor_clock and t - _meteor_clock < 2.0 else t
	_meteor_clock = t
	var here := player.global_position
	for chunk: MeshInstance3D in _meteor_chunks.duplicate():
		if chunk.global_position.distance_to(here) < 1.8:
			_meteor_chunks.erase(chunk)
			chunk.queue_free()
			player.inventory = Inventory.add(player.inventory, "meteor_iron", 1)
			hud.message("+1 %s" % Items.display_name("meteor_iron"))
			Effects.glint(self, chunk.global_position + Vector3(0, 0.4, 0), Color(1.0, 0.75, 0.45))
	var sheltered := _sheltered()
	# Looked up only when an impact comes due: walking every base piece each frame costs.
	var machines: Array = []
	var looked := false
	var window := floori((t + Meteors.LEAD) / VoidWeather.WINDOW)
	for w: int in [window - 1, window]:
		if not Meteors.shower(save.world_seed, w, Meteors.at_night(w, save.body, float(planet.get("heat", 0.0))), _pressure()):
			continue
		for h: Dictionary in Meteors.impacts(save.world_seed, w):
			var warn := float(h.at) - Meteors.LEAD
			if warn <= since or warn > t:
				continue
			var target := Vector2(here.x + (h.offset as Vector2).x, here.z + (h.offset as Vector2).y)
			if not looked:
				machines = _knockable_running()
				looked = true
			if not machines.is_empty() and not h.aimed and Meteors.at_base(save.world_seed, h.at, machines.size(), _pressure()):
				# On a machine, a little off its centre: within reach to knock it out.
				var key: String = machines[hash([save.world_seed, h.at, "machine"]) % machines.size()]
				target = VoidBuild.cell_centre(VoidBuild._cell_from(key)) + Vector2.from_angle(float(h.at)) * 1.5
			elif sheltered:
				continue
			if w != _shower_told:
				_shower_told = w
				audio.play("alarm", here, -2.0)
				hud.message("Meteor shower! Each glowing ring is where a rock lands in %d s: keep moving, or get indoors." % int(Meteors.LEAD))
			var x := target.x
			var z := target.y
			var strike := MeteorStrike.new()
			add_child(strike)
			strike.global_position = Vector3(x, terrain_gen.height(x, z), z)
			strike.setup(Meteors.LEAD - (t - warn), Meteors.RADIUS)
			audio.play("meteor_fall", strike.global_position + Vector3(0, 6.0, 0), 4.0)
			strike.landed.connect(_on_meteor_landed)


## The base's machines a meteor can knock out that are running now, in a fixed order.
func _knockable_running() -> Array:
	var keys := base.pieces.keys().filter(func(k: String) -> bool: return LifeSupport.knockable(base.pieces[k].kind) and not base.is_offline(k))
	keys.sort()
	return keys


## Lightning in heavy rain: bolts fall around you, each announced by a crackling ring; on high ground
## every one seeks you. Sheltered, you are spared.
func _update_lightning() -> void:
	var t := sky.time
	var since := _bolt_clock if _bolt_clock >= 0.0 and t >= _bolt_clock and t - _bolt_clock < 2.0 else t
	_bolt_clock = t
	if _sheltered() or not Terraform.reached(planet, "rain"):
		return
	var here := player.global_position
	var window := floori((t + Hazards.BOLT_LEAD) / VoidWeather.WINDOW)
	for w: int in [window - 1, window]:
		for b: Dictionary in Hazards.bolts(save.world_seed, w):
			var warn := float(b.at) - Hazards.BOLT_LEAD
			if warn <= since or warn > t or VoidWeather.rain(save.world_seed, warn, planet) < Hazards.BOLT_RAIN:
				continue
			var off: Vector2 = Vector2.ZERO if Hazards.seeks(_above_surroundings(here)) else b.offset
			if off == Vector2.ZERO:
				_hint("lightning")
			var x := here.x + off.x
			var z := here.z + off.y
			var bolt := LightningStrike.new()
			add_child(bolt)
			bolt.global_position = Vector3(x, terrain_gen.height(x, z), z)
			bolt.setup(Hazards.BOLT_LEAD - (t - warn), Hazards.BOLT_RADIUS)
			bolt.landed.connect(_on_bolt_landed)


## How far the ground under `at` stands above the land around it (a ring 15 m out).
func _above_surroundings(at: Vector3) -> float:
	var around := 0.0
	for i in 8:
		var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * i / 8.0) * 15.0
		around += terrain_gen.height(p.x, p.y)
	return terrain_gen.height(at.x, at.z) - around / 8.0


## Far lightning (WeatherFx): thunder rolls in from somewhere off in the rain after `delay` seconds.
func _on_far_flash(delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	var away := Vector2.from_angle(randf() * TAU) * 60.0
	audio.play("thunder", player.global_position + Vector3(away.x, 20.0, away.y), -8.0 - 2.0 * delay)


func _on_bolt_landed(at: Vector3) -> void:
	audio.play("thunder", at)
	Effects.burst(self, at + Vector3(0, 0.3, 0), Color(0.8, 0.9, 1.0), 16)
	var flat := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
	player.shake(clampf(0.8 - flat / 40.0, 0.0, 0.8))
	if flat < Hazards.BOLT_RADIUS and not _sheltered():
		player.take_shock(Hazards.BOLT_DAMAGE)


## A meteor strikes: it hurts and cracks the suit of anyone in its blast, creatures too, and leaves a
## lump of meteoric iron.
func _on_meteor_landed(at: Vector3) -> void:
	Effects.flash(self, at + Vector3(0, 0.5, 0), Color(1.0, 0.6, 0.3))
	Effects.burst(self, at + Vector3(0, 0.3, 0), Color(1.0, 0.55, 0.25), 24)
	Effects.dust(self, at, (SolarSystem.BODIES[save.body].palette as Color) * Color(0.82, 0.76, 0.68), 2.5)
	# The blast's ring over the ground, rock thrown far, and a scorch where it struck.
	Effects.shockwave(self, at, Color(1.0, 0.6, 0.3), Meteors.RADIUS)
	Effects.burst(self, at + Vector3(0, 0.5, 0), _ground_dust().darkened(0.3), 30)
	splats.splat(at, Color(0.08, 0.06, 0.05), Meteors.RADIUS * 0.45, _rng.randf() * TAU)
	audio.play("impact", at)
	var flat := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
	player.shake(clampf(1.2 - flat / 25.0, 0.0, 1.0))
	if not _sheltered():
		player.take_impact(Meteors.damage_at(flat))
	if not Net.is_guest():
		for c: Creature in creatures:
			var d := Vector2(at.x - c.global_position.x, at.z - c.global_position.z).length()
			if d < Meteors.RADIUS:
				c.take_hit(Meteors.damage_at(d), at, 1.0)
	for key: String in base.pieces.keys():
		if LifeSupport.knockable(base.pieces[key].kind) and not base.is_offline(key):
			var mc := VoidBuild.cell_centre(VoidBuild._cell_from(key))
			if Vector2(at.x - mc.x, at.z - mc.y).length() <= LifeSupport.KNOCK_REACH:
				do_op({"op": "knock", "key": key})
				hud.message("A meteor knocked out the %s. E beside it repairs it (%s)." % [VoidBuild.PIECES[base.pieces[key].kind].name, _items_text(cost_of(LifeSupport.REPAIR_COST))])
	var chunk := MeshInstance3D.new()
	var rock := SphereMesh.new()
	rock.radius = 0.32
	rock.height = 0.5
	chunk.mesh = rock
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.22, 0.18, 0.16)
	hot.metallic = 0.7
	hot.roughness = 0.4
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.45, 0.15)
	hot.emission_energy_multiplier = 0.8
	chunk.material_override = hot
	add_child(chunk)
	chunk.global_position = at + Vector3(0, 0.15, 0)
	_meteor_chunks.append(chunk)
	# Past the cap the oldest lump goes, so showers don't pile iron up for the whole session.
	for gone: MeshInstance3D in _meteor_chunks.slice(0, Meteors.chunks_over(_meteor_chunks.size())):
		_meteor_chunks.erase(gone)
		gone.queue_free()


## Machines raise the planet's values; a new stage is announced; sky, haze and water follow.
func _update_planet(delta: float) -> void:
	var machines := base.count_of(Terraform.MACHINES)
	if not Net.is_guest():
		planet = Terraform.step(planet, machines, delta, power_share)
	# Against the stage last seen (v13 X2), so a guest's planet sent from the host has its moment too, and
	# a world just loaded doesn't announce what it already was.
	var after := Terraform.stage_index(planet)
	var before := _stage_seen if _stage_seen >= 0 else after
	_stage_seen = after
	if after > before:
		var st: Array = Terraform.STAGES[after]
		hud.message("%s — %s" % [st[1], st[3]])
		# v13 X2: ORRA marks the moment, and a chord as the sky turns.
		hud.tip(StageMoments.tip(st[0]))
		audio.play("bloom", player.global_position + Vector3(0, 2.0, 0), -2.0)
		stage_moments += 1
		if Breath.floods_at(before, after):
			_flood_age = 0.0
			_flood_at = Vector2(pod.global_position.x, pod.global_position.z)
			floods += 1
			# v14 Y2: its own sound, swelling as it spreads.
			audio.play("flood", player.global_position + Vector3(0, 2.0, 0), 0.0)
		_show_build_hint()
	var rates := Terraform.step({}, machines, 1.0, power_share)
	hud.world_name = SolarSystem.BODIES[save.body].name
	hud.show_planet(planet, rates, _supplied, _demanded, battery_charge, _battery_capacity, Pressure.days(save.kept_since, sky.time))
	var air := Terraform.atmosphere(planet)
	# Rain darkens the sky, thickens the haze and fills in the clouds.
	var wet := VoidWeather.rain(save.world_seed, sky.time, planet)
	air.sky_top = (air.sky_top as Color).darkened(0.45 * wet)
	air.sky_horizon = (air.sky_horizon as Color).darkened(0.3 * wet)
	air.fog_density = float(air.fog_density) * (1.0 + 2.5 * wet)
	air.overcast = wet
	# Dust browns the sky and closes the view in to Weather.STORM_SIGHT: exponential fog hides ~86% at
	# 2/density, so the pilot a few metres off stays clear while the land past 30 m is gone.
	var dust := VoidWeather.dust(save.world_seed, sky.time, planet)
	# Plain dust here (ash on Cinder, snow on Rime: VoidWeather.storm_tint); the world's cast below tints
	# it like the rest of the sky.
	var grit := VoidWeather.storm_tint(weather_fx.kind)
	air.sky_top = (air.sky_top as Color).lerp(grit.darkened(0.25), 0.85 * dust)
	air.sky_horizon = (air.sky_horizon as Color).lerp(grit, 0.9 * dust)
	air.fog_density = lerpf(float(air.fog_density), 2.0 / VoidWeather.STORM_SIGHT, dust)
	air.overcast = maxf(wet, dust)
	# Each body's own cast on its sky: Cinder burns orange, Rime is pale and cold.
	var cast: Color = SolarSystem.BODIES[save.body].palette
	air.sky_horizon = ((air.sky_horizon as Color) * cast).clamp()
	air.sky_top = ((air.sky_top as Color) * cast).clamp()
	if SolarSystem.is_void(save.body):
		# Out in the belt there is no air: a black sky, a dark horizon, no haze, and no water in the gaps.
		air.sky_top = Color(0.0, 0.0, 0.01)
		air.sky_horizon = Color(0.05, 0.05, 0.08)
		air.fog_density = 0.0008
		air.water_level = TerrainGen.VOID_FLOOR - 100.0
	sky.set_atmosphere(air)
	clouds.follow(player.global_position, minf(0.95, float(air.cloud_cover) + 0.3 * wet), sky.daylight(), air.sky_horizon)
	rain.follow(player.camera.global_position, wet)
	var blow := VoidWeather.storm(save.world_seed, sky.time, planet)
	# The grit streaks are dust's alone; ash, snow and meteors are WeatherFx's.
	dust_storm.follow(player.camera.global_position, blow if weather_fx.kind == "dust" else 0.0, (grit * cast).clamp())
	dust_storm.speed_scale = 0.8 + 0.7 * VoidWeather.gust(sky.time)
	var cam := player.camera.global_position
	weather_fx.follow(cam, terrain_gen.height(cam.x, cam.z), blow, wet, sky.time, _sheltered(), get_process_delta_time())
	# Ribbons blow over bare ground; grass and moss hold the dust down.
	var bare := 1.0 - Flora.life_at(player.global_position.x, player.global_position.z, _sources_cache, planet, _native)
	breeze.follow(player.global_position, terrain_gen.height(player.global_position.x, player.global_position.z), bare * (1.0 - float(wet)), (grit * cast).clamp())
	sky.set_basin_level(maxf(_basin, float(air.water_level) + 3.0))
	motes.follow(player.camera.global_position)
	water.position = Vector3(player.global_position.x, float(air.water_level), player.global_position.z)
	player.water_level = float(air.water_level)
	# A blizzard lays snow over the ground while it blows (VoidWeather.snow_cover).
	terrain.material.set_shader_parameter("ice", maxf(float(air.ice), VoidWeather.snow_cover(weather_fx.kind, blow)))
	# And on the tops of what you build: a thin layer always, thicker as it blows.
	Snowfall.cover(VoidWeather.settled_snow(weather_fx.kind, blow))
	# The ground darkens and shines as the world gets wetter, and for a while in the rain.
	terrain.material.set_shader_parameter("wet", maxf(Terraform.wetness(planet), 0.7 * wet))
	# Cinder's fissures dim as its sunshades crust the lava over; a thawing world's nights shorten.
	if SolarSystem.BODIES[save.body].get("ground", "") == "lava":
		terrain.material.set_shader_parameter("lava", 1.0 - Terraform.crust(planet))
	sky.heat = float(planet.get("heat", 0.0))
	_update_life()


func _load_quality() -> void:
	var s := SettingsPanel.load_settings()
	SettingsPanel.apply_display(s)
	_apply_settings(s)


func _apply_settings(s: Dictionary) -> void:
	quality = s.quality
	Audio.apply_volumes(s)
	player.sensitivity = float(s.sensitivity)
	player.invert_y = bool(s.invert_y)
	player.fov_offset = float(s.fov) - FollowCamera.FOV_DEG
	tutorial_on = bool(s.get("tutorial", true))
	# v12 T3: accessibility.
	hud.captions_on = bool(s.get("captions", false))
	hud.set_palette(String(s.get("palette", "normal")))
	SettingsPanel.apply_ui_scale(s)
	player.toggle_sprint = bool(s.get("toggle_sprint", false))
	player.toggle_block = bool(s.get("toggle_block", false))
	player.shake_on = bool(s.get("camera_shake", true))
	player.head_bob = bool(s.get("head_bob", true))
	flashes_on = bool(s.get("flashes", true))
	weather_fx.flash_scale = 1.0 if flashes_on else 0.3
	_apply_quality()


## F2 cycles quality straight away, saved like the settings panel saves it.
func _save_quality() -> void:
	var s := SettingsPanel.load_settings()
	s.quality = quality
	if Capture.active():
		return
	var f := FileAccess.open(SettingsPanel.PATH, FileAccess.WRITE)
	if f == null:
		push_error("Could not save settings to %s: %s" % [SettingsPanel.PATH, error_string(FileAccess.get_open_error())])
		return
	f.store_string(VoidSettings.format(s))


func _apply_quality() -> void:
	var level := Scenery.quality(quality)
	GraphicsQuality.apply(level, get_viewport(), sky.environment, sky.sun)
	# Low poly: flat facets and baked vertex shade carry the form; screen-space AO and bounce light cost
	# a weak GPU most and add nothing the style needs.
	sky.environment.ssao_enabled = false
	sky.environment.ssil_enabled = false
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	var look := GraphicsQuality.level(level)
	sky.set_look(look.glow, look.volumetric_fog, look.soft_shadows)
	var q := Scenery.of(quality)
	_ground.set_shader_parameter("detail", 1.0 if q.ground_detail else 0.0)
	breath_fx.configure_haze(SolarSystem.BODIES[save.body].get("ground", ""), q.ground_detail)
	vegetation.grass_share = q.grass
	vegetation.grass_radius = q.grass_radius
	vegetation.tree_radius = q.tree_radius
	if props != null:
		props.draw = WorldProps.DRAW_LOW if quality == "low" else WorldProps.DRAW
	Effects.amount_scale = {"low": 0.5, "high": 1.25}.get(quality, 1.0)
	weather_fx.set_quality(quality)
	perf.set_quality(quality)


func _altitude(sb: ShipBody) -> float:
	return sb.global_position.y - terrain_gen.height(sb.global_position.x, sb.global_position.z)


## Make the trip in the ship you fly: it burns the fuel, the cruise passes in game time, this body's world
## is put away, and you arrive above the destination's landing site in the same ship.
func travel(dest: String) -> void:
	var sb := player.piloting
	if dest == "ring_station":
		dock_at_station()
		return
	var cost := SolarSystem.trip_fuel(save.body, dest)
	if sb == null or sb.h2 < cost:
		return
	system_map.close()
	_gather_save()
	var ship_data: Dictionary = save.ships[save.aboard]
	save.ships.remove_at(save.aboard)
	ship_data.h2 = sb.h2 - cost
	save.time += SolarSystem.trip_seconds(save.body, dest)
	save.switch_to(dest, sky.time)
	var dest_gen := TerrainGen.new(SolarSystem.body_seed(save.world_seed, dest), dest)
	var arrive := Vector3(30, dest_gen.height(30, 30) + 150.0, 30)
	ship_data.transform = Transform3D(Basis(), arrive)
	save.ships.append(ship_data)
	save.aboard = save.ships.size() - 1
	save.player_position = arrive
	_write_file(save)
	_travelling = true
	carried = save
	get_tree().reload_current_scene()


## A round trip to the Ring Station: the fuel and the time go, the market opens, and you're back in the
## sky where you left.
func dock_at_station() -> void:
	var sb := player.piloting
	var cost := SolarSystem.trip_fuel(save.body, "ring_station") * 2.0
	if sb == null or sb.h2 < cost:
		return
	system_map.close()
	sb.h2 -= cost
	sky.time += SolarSystem.trip_seconds(save.body, "ring_station") * 2.0
	trade.open(player.inventory)


func _trade(after: Variant) -> void:
	if after == null:
		hud.message("Can't make that trade.")
		return
	player.inventory = after
	trade.refresh(player.inventory)


## ---------- shared world changes ----------
## Every change to the world goes through here. Offline it just happens; on the host it happens and goes
## out to every guest; a guest asks the host, which checks it, makes it happen and sends it to everyone.


func do_op(op: Dictionary) -> void:
	match Net.role:
		Net.Role.GUEST:
			Net.request_op(op)
		Net.Role.HOST:
			host_op(op, multiplayer.get_unique_id())
		_:
			apply_op(prepare_op(op, 1))


## Host: check a change asked for by `peer`, fill in what only the host knows, apply and share it.
func host_op(op: Dictionary, peer: int) -> void:
	var why := validate_op(op, peer)
	if why != "":
		push_warning("Refused a change from peer %d: %s (%s)" % [peer, why, op])
		return
	op = prepare_op(op, peer)
	if op.op == "pack_drop" and (op.items as Dictionary).is_empty() and not op.get("replace", false):
		push_warning("Refused a pack from peer %d: it carried none of it" % peer)
		return
	apply_op(op)
	Net.broadcast_op(op)


## Is this change one a player may make? "" if so, else why not. Guests' changes are untrusted input.
func validate_op(op: Dictionary, peer: int) -> String:
	return WorldOps.validate(self, op, peer)


func _key_distance(key: String, at: Vector3) -> float:
	var c := VoidBuild.cell_centre(VoidBuild._cell_from(key))
	return Vector2(c.x - at.x, c.y - at.z).length()


## Fill in what only the world's authority knows: what a removed piece or emptied chest held, and who
## gets it.
func prepare_op(op: Dictionary, peer: int) -> Dictionary:
	op = op.duplicate(true)
	op["by"] = peer
	if op.op == "remove" and str(op.key).begins_with("fac:"):
		var cell := VoidBuild._cell_from(op.key)
		var f := factory.storey(VoidBuild.level_of(op.key))
		var held := {}
		if f.machines.has(cell):
			held = Inventory.merge(f.machines[cell].input, f.machines[cell].output)
		elif f.belts.has(cell):
			for item: Dictionary in f.belts[cell].items:
				held = Inventory.add(held, item.id, 1)
		op["items"] = held
	elif op.op == "ship_place" and int(op.sid) == 0:
		op["sid"] = _next_sid
		_next_sid += 1
		# Its builder by key, not peer id, so it outlives the session.
		op["builder"] = Net.key_of(peer)
	elif op.op == "take":
		var m := _machine_at(op.key)
		op["items"] = (m.get(Factory.take_slot(str(m.get("kind", ""))), {}) as Dictionary).duplicate()
	elif op.op == "pack_drop":
		op["pid"] = _next_pid
		_next_pid += 1
		# A player's own pack is theirs; a thief's haul keeps the owner the world's authority names.
		if peer != multiplayer.get_unique_id() or not op.has("owner"):
			op["owner"] = Net.key_of(peer)
		# A guest's pack is its own, but no more than it last said it carried.
		if peer != multiplayer.get_unique_id() and Storage.valid_items(op.get("items")):
			op["items"] = Net.guest_drop(peer, op.items)
	elif op.op == "pack_take":
		op["items"] = (_pack(int(op.pid)).items as Dictionary).duplicate()
	elif op.op == "hold_take":
		op["items"] = (_ship(int(op.sid)).hold as Dictionary).duplicate()
	elif op.op == "dock":
		# Docking at a station's port: what of the hold its cargo takes, decided here so every copy moves the same.
		var sb := _ship(int(op.sid))
		var port := _dock_partner(sb) if sb != null and _dock_of(sb) < 0 else null
		if port != null and sb.ship.docks_at(port.ship):
			op["port"] = port.sid
			op["moved"] = _dock_supply(sb, port).moved
	elif op.op == "station_load":
		# Loading from a station's cargo: what fits in the ship's hold, decided here so every copy moves the same.
		var sb := _ship(int(op.sid))
		var port := _ship(int(op.port))
		op["moved"] = Ship.station_load(sb.hold, port.hold, sb.ship.hold_capacity(), str(op.item))
	elif op.op == "station_unload":
		# Unloading into a station's cargo: what it has room for, decided here so every copy moves the same.
		var sb := _ship(int(op.sid))
		var port := _ship(int(op.port))
		op["moved"] = Ship.station_unload(sb.hold, port.hold, port.ship.hold_capacity(), str(op.item))
	elif op.op == "plant":
		op["since"] = sky.time
	elif op.op == "draw":
		op["items"] = Storage.clamp_to(op.items, _machine_at(op.key).get("input", {}))
	return op


## The factory machine at piece `key` on its storey, or {} (the same dict, to change it).
func _machine_at(key: String) -> Dictionary:
	return factory.machine_at(VoidBuild._cell_from(key), VoidBuild.level_of(key))


## Make a change happen in this copy of the world (every player's copy gets the same ones).
func apply_op(op: Dictionary) -> void:
	WorldOps.apply(self, op)


## Host, once a second: the planet, the batteries and what the factory holds, so guests see the same.
func world_tick_state() -> Dictionary:
	return {"planet": planet, "battery": battery_charge, "factory": _factory_contents(), "time": sky.time, "credits": save.credits,
		"progress": {"milestone": save.milestone, "milestone_paid": save.milestone_paid, "beacon": save.beacon, "beacon_paid": save.beacon_paid}}


## Guest: take the host's latest planet and factory state.
func apply_world_tick(state: Dictionary) -> void:
	planet = state.planet
	battery_charge = state.battery
	save.credits = int(state.get("credits", save.credits))
	# The game-wide progress is the host's: a guest who joined late, or missed a hand-in, catches up.
	var progress: Variant = state.get("progress")
	if Net.valid_progress(progress):
		save.milestone = progress.milestone
		save.milestone_paid = (progress.milestone_paid as Dictionary).duplicate()
		save.beacon = progress.beacon
		save.beacon_paid = (progress.beacon_paid as Dictionary).duplicate()
		if base.beacon_phase != save.beacon:
			base.beacon_phase = save.beacon
	sky.time = state.time
	for f: Factory in factory.storeys().values():
		for cell: Vector2i in f.machines:
			f.machines[cell].input = {}
			f.machines[cell].output = {}
		for cell: Vector2i in f.belts:
			f.belts[cell].items = []
	_restore_factory_contents(state.factory)


## What the world map marks: you, other players here, the pod, bases, stations, pads, caches, and the
## lairs you've found or whose boss has woken.
## v13 Z1: the shapes near the middle of the view and in sight range are sighted, for the map.
func _update_sighted() -> void:
	if player.dead:
		return
	var eye := player.camera.global_position
	var look := -player.camera.global_basis.z
	for sh: Dictionary in _shapes:
		if not save.sighted.has(sh.id) and Silhouettes.sighted(eye, look, Vector3(sh.at.x, 0.0, sh.at.y)):
			save.sighted.append(sh.id)


func _map_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	# v13 Z1: what you've seen from afar is a question until you go there.
	for sh: Dictionary in _shapes:
		var visited := Explore.seen(explored, sh.at.x, sh.at.y)
		if save.sighted.has(sh.id) and not (visited and sh.get("marked", false)):
			out.append({"at": sh.at, "color": Color(0.62, 0.64, 0.68), "label": Silhouettes.label(sh.name, visited), "size": 3.0, "shape": true})
	out.append({"at": flat.call(pod.global_position), "color": Color(0.3, 1.0, 0.8), "label": "Pod"})
	# Ships with an antenna aboard call out where they are.
	for sb: ShipBody in ships:
		if is_instance_valid(sb) and sb.ship.has("antenna"):
			out.append({"at": flat.call(sb.global_position), "color": Color(0.55, 0.8, 1.0), "label": "Ship"})
	for st in stations:
		out.append({"at": flat.call(st.global_position), "color": Color(0.95, 0.75, 0.35), "label": st.kind.capitalize(), "size": 4.0})
	for key: String in base.pieces:
		var kind: String = base.pieces[key].kind
		if kind == "landing_pad":
			out.append({"at": VoidBuild.cell_centre(VoidBuild._cell_from(key)), "color": Color(0.9, 0.9, 0.95), "label": "Pad"})
		elif kind == "o2_generator":
			out.append({"at": VoidBuild.cell_centre(VoidBuild._cell_from(key)), "color": Color(0.5, 0.8, 1.0), "label": "Base"})
		elif kind == "o2_relay":
			out.append({"at": VoidBuild.cell_centre(VoidBuild._cell_from(key)), "color": Color(0.4, 0.75, 1.0), "label": "Relay", "size": 4.0})
	for c in caches:
		out.append({"at": flat.call(c.global_position), "color": Color(1.0, 0.6, 0.2), "label": "Your pack" if _is_mine(c) else "A pack"})
	for p in points.points:
		if not save.looted.has(p.id) and Explore.seen(explored, p.x, p.z):
			out.append({"at": Vector2(p.x, p.z), "color": Color(1.0, 0.78, 0.4), "label": Points.label(p.kind), "size": 4.0})
	for v in vaults:
		if Explore.seen(explored, v.x, v.z):
			out.append({"at": Vector2(v.x, v.z), "color": Color(1.0, 0.6, 0.25), "label": "Holder vault" + (" (searched)" if save.looted.has(v.id) else ""), "size": 4.0})
	# Each region's signature place, once you've seen its ground.
	for f: Dictionary in RegionFeatures.of(terrain_gen):
		if Explore.seen(explored, f.x, f.z):
			out.append({"at": Vector2(f.x, f.z), "color": Color(0.7, 0.95, 0.6), "label": RegionFeatures.KINDS[f.kind].name, "size": 4.0})
	for b: String in altars:
		var a: Altar = altars[b]
		if a.is_awake() or Explore.seen(explored, a.global_position.x, a.global_position.z):
			out.append({"at": flat.call(a.global_position), "color": Color(0.9, 0.3, 0.2), "label": Bosses.DEFS[b].name + (" (beaten)" if defeated.has(b) else "")})
	for id: int in _puppets:
		if (_puppets[id] as Node3D).visible:
			out.append({"at": flat.call((_puppets[id] as Node3D).global_position), "color": Color(0.6, 0.9, 1.0), "label": "Player %d" % id})
	out.append({"at": flat.call(player.global_position), "color": Color(1, 1, 1), "label": "You", "size": 6.0})
	return out


## A boot print beside `p` for a walker heading `heading`, on the `foot` side (1 or -1), on open, lifeless,
## dry ground only (not on floors, decks, grass or under water).
func _press_boot(p: Vector3, heading: float, foot: float) -> void:
	var ground := terrain_gen.height(p.x, p.z)
	if absf(p.y - ground) > 0.3 or Flora.life_at(p.x, p.z, _sources_cache, planet, _native) >= 0.4 or p.y <= player.water_level:
		return
	var side := Basis(Vector3.UP, heading).x * 0.12 * foot
	tracks.boot(Vector3(p.x + side.x, ground, p.z + side.z), heading)


## Tyre track behind every rover wheel on the ground, a print each half metre the rover rolls.
func _lay_tyre_tracks() -> void:
	for sb: ShipBody in ships:
		var down := sb.wheels_down(terrain_gen)
		if down.is_empty():
			_tyre_from.erase(sb)
			continue
		var at := sb.global_position
		if _tyre_from.has(sb) and (at - (_tyre_from[sb] as Vector3)).length() < 0.5:
			continue
		var moved := at - (_tyre_from[sb] as Vector3) if _tyre_from.has(sb) else -sb.global_basis.z
		_tyre_from[sb] = at
		var heading := atan2(moved.x, moved.z)
		for c: Vector3 in down:
			if Flora.life_at(c.x, c.z, _sources_cache, planet, _native) < 0.4 and c.y > player.water_level and absf(c.y - terrain_gen.height(c.x, c.z)) < 0.3:
				tracks.tyre(c, heading)


## What a foot at `at` stands on, for its footstep: water when wading, metal on base floors and ships,
## rock on landmarks and boulders, snow on Rime and the ice fields, dirt anywhere else.
func footing(at: Vector3) -> StringName:
	if at.y < player.water_level:
		return &"water"
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.4, 0), at - Vector3(0, 0.6, 0))
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var under: Object = hit.collider
		if under is ShipBody or base.key_of(under) != "":
			return &"metal"
		if under is Node and ((under as Node).get_parent() is LandmarkField or rocks.is_ancestor_of(under as Node)):
			return &"rock"
	if save.body == "rime" or terrain_gen.region(at.x, at.z) == TerrainGen.Region.ICE:
		return &"snow"
	return &"dirt"


## How near water the player is (Terraform.shore), refreshed twice a second for the frogs.
var _shore := 0.0
var _shore_timer := 0.0


## Footsteps while walking or running; wind as loud as the air is thick; rain; a ship's thrusters.
func _update_sound(delta: float) -> void:
	var moving := player.piloting == null and player.is_on_floor() and Vector2(player.velocity.x, player.velocity.z).length() > 1.0
	_step_timer -= delta
	var here := player.global_position
	if moving and here.distance_to(_print_from) >= STRIDE:
		_print_from = here
		_press_boot(here, atan2(player.velocity.x, player.velocity.z), _foot)
		_foot = -_foot
	if moving and _step_timer <= 0.0:
		_step_timer = 0.3 if player.rig.loop == PilotRig.Loop.RUN else 0.45
		audio.footstep(player.global_position)
		# Bare ground kicks up a puff at each step; grass and wet ground don't.
		var p := player.global_position
		if Flora.life_at(p.x, p.z, _sources_cache, planet, _native) < 0.4 and p.y > player.water_level:
			Effects.dust(self, p + Vector3(0, 0.1, 0), (SolarSystem.BODIES[save.body].palette as Color) * Color(0.82, 0.76, 0.68), 1.0 if player.rig.loop == PilotRig.Loop.RUN else 0.6)
	var air := clampf(float(planet.get("pressure", 0.0)) / 30000.0, 0.0, 1.0)
	var wet := VoidWeather.rain(save.world_seed, sky.time, planet)
	audio.loop_level("wind", Breath.home_wind(minf(1.0, 0.05 + 0.6 * air + 0.3 * wet + 0.8 * VoidWeather.dust(save.world_seed, sky.time, planet)), home))
	audio.loop_level("rain", wet)
	audio.loop_level("storm", VoidWeather.dust(save.world_seed, sky.time, planet))
	# Each world's own bed (lava, ice, jungle, the void's hum) and birdsong by day on a living world.
	var beds := Score.ambience(save.body, sky.daylight(), Terraform.progress(planet) if save.body == "outhold" else 0.0)
	for bed: String in beds:
		audio.loop_level(bed, float(beds[bed]) * (1.0 - 0.6 * wet))
	_update_music(here)
	# A living world's nights: insects, then frog-like callers by the lakes; hushed by rain.
	_shore_timer -= delta
	if _shore_timer <= 0.0:
		_shore_timer = 0.5
		_shore = Terraform.shore(terrain_gen.height, here.x, here.z, player.water_level)
	var chorus := Terraform.night_chorus(planet, 1.0 - sky.daylight(), _shore)
	for bed: String in chorus:
		audio.loop_level(bed, float(chorus[bed]) * (1.0 - wet))
	var firing := 0.0
	if player.piloting != null:
		firing = 0.15 + 0.85 * clampf(player.piloting.move_input.length(), 0.0, 1.0)
	# The jump jet roars with the ship's thruster loop while it burns.
	if player.jet_flame > 0.0:
		firing = maxf(firing, 0.7)
	# v14 K1: and another pilot's, fading out to 25 m.
	for id: int in _puppet_jets:
		if (_puppet_jets[id] as Node3D).visible:
			firing = maxf(firing, 0.7 * clampf(1.0 - (_puppet_jets[id] as Node3D).global_position.distance_to(here) / 25.0, 0.0, 1.0))
	audio.loop_level("thruster", firing)


## The score's moment: a boss awake and fighting near, indoors at home, the nearest creature fighting
## (yours or the host's copies), the world and whether Outhold breathes (see Score.choose).
func _update_music(here: Vector3) -> void:
	var near := INF
	var all: Array = creatures.duplicate()
	all.append_array(remote_creatures.values())
	for c: Variant in all:
		if is_instance_valid(c) and c is Creature and (c as Creature).state in [Creature.State.CHASE, Creature.State.WINDUP, Creature.State.RECOVER]:
			near = minf(near, (c as Creature).global_position.distance_to(here))
	var fighting_boss := is_instance_valid(boss) and boss.state != Creature.State.WANDER and boss.state != Creature.State.DEAD \
		and boss.global_position.distance_to(here) < 90.0
	music.want(Score.choose({
		"body": save.body,
		"alive": Goals.breathes(save.goal),
		"boss": fighting_boss,
		"home": pod.breathable_at(here) or base.breathable(here),
		"threat": Score.threat(near),
	}))


## The world as it is now, as JSON, for a guest who has just joined (host only).
func snapshot() -> String:
	_gather_save()
	return save.to_json()


## A guest: the host's world arrived. Load it, keeping your own pack and health, standing near the host.
func _on_world_received(world: SaveData) -> void:
	save.inventory = player.inventory
	save.meals = player.meals
	save.stims = player.stims
	save.module = player.module
	save.trauma = player.trauma
	save.condition = player.condition
	save.levels = player.levels
	save.rested = [player.rested, player.rested_comfort]
	world.carry_character(save)
	world.health = player.vitals.health
	world.stamina = player.vitals.stamina
	world.oxygen = player.vitals.oxygen
	world.breach = player.vitals.breach
	world.heat = player.vitals.heat
	world.player_position = world.player_position + Vector3(3, 0, 3)
	world.aboard = -1
	carried = world
	_travelling = true
	get_tree().reload_current_scene()


## Send where we are; draw everyone else where they say they are (on this body only).
func _update_net(delta: float) -> void:
	if Net.role == Net.Role.HOST and not Net.others.is_empty():
		Net.send_world_tick(delta, world_tick_state())
	var mv := player.move
	Net.send_state(delta, {"pos": player.global_position, "yaw": player.rig.rotation.y, "loop": int(player.rig.loop), "air": player.rig.airborne, "body": save.body,
		"mv": [mv.name, mv.n, mv.step, (mv.dir as Vector3).x, (mv.dir as Vector3).z], "guard": player.blocking(), "lamp": player.lamp_on(), "shield": player.rig.shield_shown(), "suit": player.rig.suit_shown(),
		"float": player.floating, "drift": player.rig.drift_ahead, "jet": player.jet_flame > 0.0 and not player.dead})
	Net.send_pack(player.inventory)
	for id: int in _puppets.keys():
		if not Net.others.has(id):
			# Creatures after the one who left turn to you at once, not at the next retarget, by when it is freed.
			for c: Variant in creatures:
				if is_instance_valid(c) and (c as Creature).target == _puppets[id]:
					(c as Creature).target = player
			(_puppets[id] as Node).queue_free()
			_puppets.erase(id)
			_puppet_moves.erase(id)
			_puppet_prints.erase(id)
			if _puppet_jets.has(id):
				(_puppet_jets[id] as Node).queue_free()
				_puppet_jets.erase(id)
	for id: int in Net.others:
		var st: Dictionary = Net.others[id]
		if st.body != save.body:
			if _puppets.has(id):
				(_puppets[id] as Node3D).visible = false
			if _puppet_jets.has(id):
				Effects.burn(_puppet_jets[id], false)
			continue
		if not _puppets.has(id):
			var rig := PilotRig.new()
			add_child(rig)
			_puppets[id] = rig
		var r: PilotRig = _puppets[id]
		r.visible = true
		var was := r.global_position
		r.global_position = r.global_position.lerp(st.pos, minf(1.0, delta * 12.0)) if r.global_position.distance_to(st.pos) < 10.0 else st.pos
		# The state carries no speed: the puppet's own glide gives its gait.
		r.speed = Vector2(r.global_position.x - was.x, r.global_position.z - was.z).length() / maxf(delta, 0.001)
		r.rotation.y = lerp_angle(r.rotation.y, st.yaw, minf(1.0, delta * 12.0))
		r.loop = st.loop as PilotRig.Loop
		r.airborne = st.air
		r.blocking = st.guard
		r.lamp.visible = st.lamp
		# v14 K1: their jump jet burns on their copy's pack as yours does on yours.
		if bool(st.get("jet", false)) and not _puppet_jets.has(id):
			_puppet_jets[id] = Effects.flame()
			add_child(_puppet_jets[id])
		if _puppet_jets.has(id):
			Effects.burn(_puppet_jets[id], bool(st.get("jet", false)))
			if bool(st.get("jet", false)):
				_place_jet(_puppet_jets[id], r, Vector3.DOWN)
		r.strap(st.shield)
		r.wear(st.suit)
		# Afloat, their copy hangs loose and leans into its drift as they see themselves (IdleMotion.float_pose).
		r.floating = bool(st.get("float", false))
		# v14 N2: their name over their head and their colour on their stripes, as the host's roster has them.
		var t := Lobby.tag(Net.roster.get(id, {}), id)
		if r.tag == null or r.tag.text != t.name or r.stripe() != PilotLook.stripe_of(t.color):
			r.paint(t.color)
			r.name_tag(t.name, t.color)
		r.drift_ahead = float(st.get("drift", 0.0))
		_play_move(id, r, st.mv)
		# Their boots print the ground for you as yours do.
		var walked: Dictionary = _puppet_prints.get(id, {"from": r.global_position, "foot": 1.0})
		if not st.air and r.speed > 1.0 and r.global_position.distance_to(walked.from) >= STRIDE:
			var step := r.global_position - (walked.from as Vector3)
			_press_boot(r.global_position, atan2(step.x, step.z), walked.foot)
			walked = {"from": r.global_position, "foot": -float(walked.foot)}
		_puppet_prints[id] = walked


## Play on player `id`'s copy `r` the move their state names (`mv`: [name, count, step, dir x, dir z],
## already checked by Net.valid_move) if it is new since the last one shown.
func _play_move(id: int, r: PilotRig, mv: Array) -> void:
	if int(mv[1]) == int(_puppet_moves.get(id, 0)):
		return
	_puppet_moves[id] = int(mv[1])
	match String(mv[0]):
		"swing":
			r.swing(int(mv[2]))
		"hold":
			r.charge()
		"heavy":
			# A copy that missed the wind-up still chops.
			r.charge()
			r.heavy_swing()
		"cancel":
			r.release_charge()
		"dodge":
			r.dash(Vector3(float(mv[3]), 0.0, float(mv[4])), VoidCombat.DODGE_SECONDS)
		"patch":
			r.patch(VoidPlayer.PATCH_SECONDS)
		"sit", "lie":
			r.settle(String(mv[0]))
		"stand":
			r.settle("")
		"hit":
			# Struck: the copy jolts away from the blow's side.
			r.flinch(r.global_position + Vector3(float(mv[3]) * 2.0, 1.2, float(mv[4]) * 2.0))
		"fall":
			r.collapse()
		"rise":
			r.rise()
		var act when VoidPlayer.ACT_SECONDS.has(act):
			r.act(act, VoidPlayer.ACT_SECONDS[act])


## `seconds` of the clock go by at once (a night slept, a day played out by the arc check): the
## terraforming machines and the factory run on for them as rates, assuming power.
func pass_time(seconds: float) -> void:
	sky.time += seconds
	planet = Terraform.step(planet, base.count_of(Terraform.MACHINES), seconds, 1.0)
	factory.catch_up(seconds)


## Back on a body after time away: its machines ran on while you were gone (as rates, assuming power).
func _catch_up() -> void:
	var away := save.time - save.left_at
	if save.left_at <= 0.0 or away <= 0.0:
		return
	planet = Terraform.step(planet, base.count_of(Terraform.MACHINES), away, 1.0)
	# The factory runs on for the time away: really for ten minutes, then at the rate it settled at.
	factory.catch_up(away)
	save.left_at = 0.0


## Seconds each pad has had something aboard without launching.
var _pad_wait := {}


## Pads launch what belts brought them; shipments land when their trip is over, on the pad of the world
## they were sent to — this one, or another stored in the save.
func _update_logistics(delta: float) -> void:
	for pad: Dictionary in factory.pads():
		var cell: Vector2i = pad.cell
		var m: Dictionary = pad.machine
		var key := VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], int(pad.level))
		if not base.pieces.has(key):
			continue
		var dest: String = base.pieces[key].get("dest", "")
		if dest == "" or (m.input as Dictionary).is_empty():
			_pad_wait.erase(key)
			continue
		_pad_wait[key] = float(_pad_wait.get(key, 0.0)) + delta
		var shipment: Variant = Logistics.try_launch(m, save.body, dest, sky.time, _pad_wait[key])
		if shipment != null:
			save.shipments.append(shipment)
			_pad_wait.erase(key)
			base.launch_from(key)
			audio.play("launch", Vector3(VoidBuild.cell_centre(cell).x, base.pieces[key].y, VoidBuild.cell_centre(cell).y), 4.0)
			hud.message("Cargo rocket away to %s." % SolarSystem.BODIES[dest].name)
	for sh: Dictionary in save.shipments.duplicate():
		if float(sh.arrive_at) > sky.time:
			continue
		if _land(sh):
			save.shipments.erase(sh)


## Put a shipment on a pad of its destination; false if that world has no pad yet (it waits in orbit).
func _land(sh: Dictionary) -> bool:
	if sh.to == save.body:
		# The first pad, by storey then cell: its cargo goes out onto the belts of the storey it stands on.
		for pad: Dictionary in factory.pads():
			Logistics.deliver(sh, pad.machine)
			hud.message("Cargo landed from %s%s." % [SolarSystem.BODIES[sh.from].name, "" if int(pad.level) == 0 else " on the roof pad"])
			return true
		return false
	var world: SaveData = save.worlds.get(sh.to)
	if world == null:
		return false
	for key: String in world.pieces:
		if world.pieces[key].kind == "landing_pad":
			var held: Dictionary = world.factory_items.get(key, {"input": {}, "output": {}, "belt": []})
			held.output = Inventory.merge(held.output, sh.items)
			world.factory_items[key] = held
			return true
	return false


## Load hydrogen cells from your pack into the ship's tanks, as many as fit.
func _refuel(sb: ShipBody) -> void:
	var room := sb.ship.h2_capacity() - sb.h2
	var cells := mini(Inventory.count(player.inventory, "hydrogen_cell"), floori(room / HYDROGEN_PER_CELL))
	if sb.ship.h2_capacity() <= 0.0:
		hud.message("This ship has no hydrogen tank.")
	elif cells <= 0:
		hud.message("Tanks full, or no hydrogen cells (make them from ice at a fabricator).")
	else:
		do_op({"op": "refuel", "sid": sb.sid, "cells": cells})


## v14 X3: the grid the build picker's costs are for: the ship you aim at, or a new one's (Y).
var _hint_large := false


## Whether a block placed now goes on a large grid: the aimed ship's, or the grid chosen for new ships.
func _ship_grid_large() -> bool:
	var hit: Variant = _aim_point()
	if hit != null and (hit as Dictionary).collider is ShipBody:
		return ((hit as Dictionary).collider as ShipBody).ship.large
	return _ship_large


func _show_ship_hint() -> void:
	if not ship_build:
		hud.hint("")
		return
	var grid := Ship.new()
	grid.large = _ship_grid_large()
	_hint_large = grid.large
	var rows: PackedStringArray = []
	var page := SHIP_ORDER.find(_ship_kind) / 9
	for i in range(page * 9, mini(page * 9 + 9, SHIP_ORDER.size())):
		var k := SHIP_ORDER[i]
		var d: Dictionary = Ship.BLOCKS[k]
		var cost: PackedStringArray = []
		var takes := cost_of(grid.block_cost(k))
		for item: String in takes:
			cost.append("%d %s" % [takes[item], Items.display_name(item)])
		var why := _ship_locked(k)
		rows.append("%s%d  %s  (%s)%s" % ["> " if k == _ship_kind else "", i % 9 + 1, d.name, ", ".join(cost), "" if why == "" else "  [%s]" % why])
	rows.append("%s-grid costs" % ("Large" if grid.large else "Small"))
	rows.append("SHIP BUILD · left click place · X remove · R nozzle (%s) · Y new ships %s grid · 0 next page · G leave" % [["+x", "-x", "up", "down", "+z", "-z"][_ship_dir], "large" if _ship_large else "small"])
	hud.hint("\n".join(rows))


## Why ship block `kind` can't be built yet ("" when it can): a milestone tier.
func _ship_locked(kind: String) -> String:
	var tier := Milestones.ship_tier_of(kind)
	if tier > save.milestone:
		return "opens at milestone %d, %s (Milestone Terminal)" % [tier, Milestones.TIERS[tier - 1].name]
	return ""


## Place the chosen block: onto the face of a ship you aim at, or on the ground to start a new ship.
func place_ship_block() -> bool:
	var hit: Variant = _aim_point()
	if hit == null:
		return false
	if not stations_within(player.global_position, VoidBuild.FABRICATOR_RANGE).has("fabricator"):
		hud.message("Build ships within %d m of a fabricator." % int(VoidBuild.FABRICATOR_RANGE))
		return false
	var h := hit as Dictionary
	var target: ShipBody = h.collider as ShipBody if h.collider is ShipBody else null
	var grid := Ship.new()
	grid.large = target.ship.large if target != null else _ship_large
	var why := _ship_locked(_ship_kind)
	if why != "":
		hud.message("The %s %s." % [Ship.BLOCKS[_ship_kind].name, why])
		return false
	if not grid.fits(_ship_kind):
		hud.message("A %s is %s-grid only." % [Ship.BLOCKS[_ship_kind].name, "small" if grid.large else "large"])
		return false
	var cost := cost_of(grid.block_cost(_ship_kind))
	var paid: Variant = Inventory.pay(player.inventory, cost)
	if paid == null:
		if not _fetch_for(cost, place_ship_block):
			hud.message("Not enough for a %s%s (pack and chests)." % ["large " if grid.large else "", Ship.BLOCKS[_ship_kind].name])
		return false
	if target != null:
		var cell := target.cell_at(h.position, h.normal, -target.ship.cell_size() * 0.5)
		if target.ship.blocks.has(cell):
			return false
		player.inventory = paid
		do_op({"op": "ship_place", "sid": target.sid, "cell": [cell.x, cell.y, cell.z], "kind": _ship_kind, "dir": _ship_dir})
	else:
		player.inventory = paid
		var at := (h.position as Vector3) + Vector3(0, grid.cell_size() * 0.5 + 0.05, 0)
		do_op({"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": _ship_kind, "dir": _ship_dir, "at": at, "yaw": player.view_yaw, "large": _ship_large})
	return true


## Take the block you aim at off its ship and get its cost back; an emptied ship is gone.
func remove_ship_block() -> bool:
	var hit: Variant = _aim_point()
	if hit == null or not ((hit as Dictionary).collider is ShipBody):
		return false
	var h := hit as Dictionary
	var sb := h.collider as ShipBody
	var cell := sb.cell_at(h.position, h.normal, sb.ship.cell_size() * 0.5)
	if not sb.ship.blocks.has(cell):
		return false
	player.inventory = Inventory.merge(player.inventory, cost_of(sb.ship.block_cost(sb.ship.blocks[cell].kind)))
	do_op({"op": "ship_unplace", "sid": sb.sid, "cell": [cell.x, cell.y, cell.z]})
	return true


func _add_ship(sb: ShipBody) -> void:
	if sb.sid == 0:
		sb.sid = _next_sid
	_next_sid = maxi(_next_sid, sb.sid + 1)
	sb.gravity = float(SolarSystem.BODIES[save.body].gravity)
	sb.void_world = SolarSystem.is_void(save.body)
	add_child(sb)
	ships.append(sb)
	sb.block_destroyed.connect(_on_block_destroyed)


func _ship(sid: int) -> ShipBody:
	for sb in ships:
		if is_instance_valid(sb) and sb.sid == sid:
			return sb
	return null


## Docked pairs of ships, held by a joint: [{a, b, joint}].
var _docks: Array[Dictionary] = []


## The dock a ship is in, or -1.
func _dock_of(sb: ShipBody) -> int:
	for i in _docks.size():
		if _docks[i].a == sb or _docks[i].b == sb:
			return i
	return -1


## A ship whose connector meets one of `sb`'s, or null.
func _dock_partner(sb: ShipBody) -> ShipBody:
	for other in ships:
		if other != sb and is_instance_valid(other) and sb.connects_to(other):
			return other
	return null


## What docking `sb` at station `port` moves (Ship.dock_supply), from their holds and tanks as they are.
func _dock_supply(sb: ShipBody, port: ShipBody) -> Dictionary:
	return Ship.dock_supply({"hold": sb.hold, "h2": sb.h2, "air": minf(sb.tank, sb.ship.air_capacity()), "h2_cap": sb.ship.h2_capacity(), "air_cap": sb.ship.air_capacity()},
		{"hold": port.hold, "h2": port.h2, "air": minf(port.tank, port.ship.air_capacity()), "cargo": port.ship.hold_capacity()})


## Docks come apart when a ship or its connector is gone.
func _check_docks() -> void:
	for d: Dictionary in _docks.duplicate():
		var a: ShipBody = d.a
		var b: ShipBody = d.b
		if not is_instance_valid(a) or not is_instance_valid(b) or a.connector_points().is_empty() or b.connector_points().is_empty():
			(d.joint as Node).queue_free()
			_docks.erase(d)


func _drop_ship(sb: ShipBody) -> void:
	if player.piloting == sb:
		player.leave_ship()
	ships.erase(sb)
	sb.queue_free()


## Host: tell every guest what a ship is now made of (after something broke or split).
func _announce_ship(sb: ShipBody) -> void:
	if Net.role != Net.Role.HOST:
		return
	if sb.ship.blocks.is_empty():
		Net.broadcast_op({"op": "ship_gone", "sid": sb.sid})
	else:
		Net.broadcast_op({"op": "ship_set", "sid": sb.sid, "transform": sb.transform, "blocks": sb.block_list(), "large": sb.ship.large})


## Guest: where the host says each ship is, and how worn its blocks are.
func apply_ships(list: Array) -> void:
	for row: Array in list:
		var sb := _ship(int(row[0]))
		if sb == null or not sb.remote:
			continue
		var t: Transform3D = row[1]
		sb.global_transform = t if sb.global_position.distance_to(t.origin) > 20.0 else sb.global_transform.interpolate_with(t, 0.5)
		# Wear lives on the host's copy; ours shows it, so its blocks scorch and the welder finds them.
		var wear := sb.ship.unpack_wear(row[2] if row.size() > 2 else null)
		if wear != sb.wear:
			var cells := sb.wear.keys() + wear.keys()
			sb.wear = wear
			for c: Vector3i in cells:
				sb.call("_show_wear", c)
		# Power is the host's too: its batteries' charge and how much of the draw is met.
		if row.size() > 4 and row[3] is float and row[4] is float and is_finite(row[3]) and is_finite(row[4]):
			sb.charge = maxf(0.0, row[3])
			sb.power_share = clampf(row[4], 0.0, 1.0)
		# So are its tanks: hydrogen burns where it flies, and air fills and empties there too. A rover we
		# ride keeps our own air reading (we breathe it here and tell the host, `air_draw`).
		if row.size() > 6 and row[5] is float and row[6] is float and is_finite(row[5]) and is_finite(row[6]):
			sb.h2 = maxf(0.0, row[5])
			if player.piloting != sb or sb.ship.air_capacity() <= 0.0:
				sb.tank = clampf(row[6], 0.0, maxf(Expedition.ROVER_TANK, sb.ship.air_capacity()))


## Host: a guest's stick and keys for the ship they fly.
func on_ship_input(peer: int, sid: int, move: Vector3, turn: Vector2) -> void:
	var sb := _ship(sid)
	if sb == null or sb.pilot_peer != peer or not move.is_finite() or not turn.is_finite():
		return
	sb.move_input = move.limit_length(1.8)
	sb.turn_input = turn.limit_length(1.0)


## A block broke: whatever no longer joins the rest flies off as a wreck of its own (the part with the
## cockpit, or else the biggest, stays this ship).
func _on_block_destroyed(sb: ShipBody, _cell: Vector3i, kind: String) -> void:
	Effects.burst(self, sb.global_position, Color(0.8, 0.8, 0.85), 20)
	Effects.flash(self, sb.global_position, Color(1.0, 0.7, 0.4))
	Effects.sparks(self, sb.global_position, Vector3.UP)
	Effects.shockwave(self, sb.global_position, Color(1.0, 0.7, 0.4), 4.0)
	# Broken by a crash or a creature, not ground down: it leaves scrap in the hold, to smelt back to iron.
	if _grinder == 0 and sb.ship.hold_capacity() > 0:
		var scrap := {"op": "hold_stow", "sid": sb.sid, "items": {"scrap_metal": Ship.scrap(kind)}, "by": 0}
		apply_op(scrap)
		Net.broadcast_op(scrap)
	if sb.ship.blocks.is_empty():
		_announce_ship(sb)
		_drop_ship(sb)
		return
	var parts := sb.ship.pieces()
	if parts.size() < 2:
		_announce_ship(sb)
		return
	var keep := 0
	for i in parts.size():
		var has_cockpit := (parts[i] as Dictionary).values().any(func(b: Dictionary) -> bool: return b.kind == "cockpit")
		if has_cockpit or parts[i].size() > parts[keep].size() and not (parts[keep] as Dictionary).values().any(func(b: Dictionary) -> bool: return b.kind == "cockpit"):
			keep = i
	for i in parts.size():
		if i == keep:
			continue
		var wreck := ShipBody.new()
		wreck.transform = sb.transform
		wreck.ship.large = sb.ship.large
		wreck.builder = sb.builder
		for c: Vector3i in parts[i]:
			wreck.ship.add(c, parts[i][c].kind, parts[i][c].dir)
			sb.ship.blocks.erase(c)
		_add_ship(wreck)
		wreck.linear_velocity = sb.linear_velocity
		wreck.angular_velocity = sb.angular_velocity
		_announce_ship(wreck)
	sb.call("_rebuild")
	_announce_ship(sb)


## Ships hold still where the ground has no collision; the air they fly in follows the planet.
func _update_ships() -> void:
	if Net.role == Net.Role.HOST and not Net.others.is_empty():
		Net.send_ships(get_process_delta_time(), ships.filter(func(s: ShipBody) -> bool: return is_instance_valid(s)).map(func(s: ShipBody) -> Array: return [s.sid, s.global_transform, Ship.pack_wear(s.wear), s.charge, s.power_share, s.h2, s.tank]))
	elif Net.is_guest() and player.piloting != null:
		Net.send_ship_input(get_process_delta_time(), player.piloting.sid, player.piloting.move_input, player.piloting.turn_input)
	var air := clampf(float(planet.get("pressure", 0.0)) / 60000.0, 0.0, 1.0)
	_check_docks()
	_run_power(get_process_delta_time())
	_run_drills(get_process_delta_time())
	_update_features(get_process_delta_time())
	_run_refineries(get_process_delta_time())
	_run_assemblers(get_process_delta_time())
	_run_tank_feed(get_process_delta_time())
	_run_turrets(get_process_delta_time())
	for sb in ships:
		sb.air = air
		var far := sb.global_position.distance_to(player.global_position) > SHIP_FREEZE_DISTANCE
		var no_ground := not terrain.has_collision_at(sb.global_position.x, sb.global_position.z)
		if sb.void_world:
			sb.set_over_void(terrain_gen.void_at(sb.global_position.x, sb.global_position.z))
		# A guest's copy is the host's to move; it stays frozen and follows.
		if sb.remote:
			continue
		# Landing gear locks a ship left standing on something, so it doesn't slide or roll away.
		var locked := sb.freeze or sb.linear_velocity.length() < Ship.GEAR_LOCK_SPEED
		var parked := not sb.piloted and locked and sb.gear_on_ground()
		# Only on a change: setting it again every frame resets the body and it never moves.
		var hold := sb.ship.is_station() or (not sb.piloted and (far or no_ground or parked))
		if sb.freeze != hold:
			sb.freeze = hold


var feature_field: FeatureField
var vaults: Array[Dictionary] = []
var vault_field: VaultField
## Features already named to you this session, by id.
var _features_seen := {}


## Geysers erupt on the shared clock, throwing whoever stands on one skyward and scalding them; walking
## into a region's signature place names it once.
func _update_features(delta: float) -> void:
	var here := player.global_position
	for g: Dictionary in feature_field.geysers:
		var top: Vector3 = g.at
		if Vector2(top.x - here.x, top.z - here.z).length() > 250.0:
			(g.plume as CPUParticles3D).emitting = false
			continue
		var blowing := RegionFeatures.erupting(g.id, int(g.i), sky.time)
		(g.plume as CPUParticles3D).emitting = blowing
		if blowing and player.piloting == null and not player.dead and Vector2(top.x - here.x, top.z - here.z).length() < RegionFeatures.VENT_REACH and here.y < top.y + 3.0:
			player.velocity.y = maxf(player.velocity.y, RegionFeatures.LAUNCH)
			player.vitals.health = maxf(0.0, player.vitals.health - RegionFeatures.SCALD * delta)
			player.hurt_by = "geyser"
	for g: Dictionary in vault_field.vents:
		var at: Vector3 = g.at
		if at.distance_to(here) > 60.0:
			(g.plume as CPUParticles3D).emitting = false
			continue
		var blowing := Vaults.bursting(g.id, int(g.i), sky.time)
		(g.plume as CPUParticles3D).emitting = blowing
		if blowing and not player.dead and Vector2(at.x - here.x, at.z - here.z).length() < Vaults.VENT_REACH and absf(here.y - at.y) < 2.5:
			player.vitals.health = maxf(0.0, player.vitals.health - Vaults.SCALD * delta)
			player.hurt_by = "geyser"
	# Deep in a cave daylight goes; the suit lamp is your light.
	sky.shade = RegionFeatures.cave_dark(terrain_gen, here) if player.piloting == null else 0.0
	if sky.shade > 0.8 and not player.lamp_on():
		_hint("cave_dark")
	var f := RegionFeatures.at_spot(terrain_gen, Vector2(here.x, here.z))
	if not f.is_empty() and not _features_seen.has(f.id):
		_features_seen[f.id] = true
		hud.message(RegionFeatures.KINDS[f.kind].name)


## The ship being drilled with while a node breaks, so its ore goes to that ship's hold.
var _drilling: ShipBody = null
var _drill_tick := 0.0
var _ground_grit := 0.0
## Where a ship drill last ground bare ground.
var _grind_at := Vector3.ZERO


## The ship you fly grinds what its drills touch: nodes wear down and break into its hold; bare ground and
## asteroid rock give stone.
func _run_drills(delta: float) -> void:
	var sb := player.piloting
	if sb == null or not sb.ship.has("ship_drill") or sb.power_share <= 0.0:
		return
	_drill_tick += delta
	if _drill_tick < 0.25:
		return
	# Short of power, the drills turn and grind that much slower.
	var step := _drill_tick * sb.power_share
	_drill_tick = 0.0
	var space := get_world_3d().direct_space_state
	var grinding := 0
	for cell in sb.ship.cells_of("ship_drill"):
		var axis := sb.global_basis.orthonormalized() * Vector3(Ship.AXES[int(sb.ship.blocks[cell].dir)])
		var face := sb.global_transform * (Vector3(cell) * sb.ship.cell_size()) + axis * sb.ship.cell_size() * 0.5
		# From just inside the housing, so a bit resting on rock still finds it.
		var q := PhysicsRayQueryParameters3D.create(face - axis * 0.4, face + axis * Ship.DRILL_REACH)
		q.exclude = [sb.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var on: Object = hit.collider
		if on is StaticBody3D and (on as Node).has_meta("node_id"):
			_drilling = sb
			nodes.hit(on as StaticBody3D, Ship.DRILL_DAMAGE * step)
			_drilling = null
		elif on is Node and terrain.is_ancestor_of(on as Node):
			grinding += 1
			_grind_at = hit.position
		else:
			continue
		Effects.dust(self, hit.position, Color(0.55, 0.5, 0.45), 1.2)
		audio.play("hit_rock", hit.position, -8.0)
	_ground_grit += grinding * step
	if _ground_grit >= Ship.GROUND_SECONDS:
		var n := floori(_ground_grit / Ship.GROUND_SECONDS)
		_ground_grit -= n * Ship.GROUND_SECONDS
		do_op({"op": "hold_stow", "sid": sb.sid, "items": {"stone": n}})
		# What it ground is gone from the ground.
		do_op({"op": "dig", "tool": "ship", "x": _grind_at.x, "z": _grind_at.z, "n": mini(n, 8)})


## Turrets on ships track the nearest hostile creature they can see and shoot bolts from the hold at it.
## The world's authority runs them for ships near any player, so a guest's ship far from it still
## defends itself.
func _run_turrets(delta: float) -> void:
	if Net.is_guest():
		return
	var space := get_world_3d().direct_space_state
	for sb in ships:
		if sb.heads.is_empty() or sb.power_share <= 0.0 or sb.global_position.distance_to(_nearest_player(sb.global_position).global_position) > SHIP_FREEZE_DISTANCE:
			continue
		for cell: Vector3i in sb.heads:
			var head: Node3D = sb.heads[cell]
			var target := _turret_target(space, sb, head.global_position)
			if target == null:
				continue
			var aim := target.global_position + Vector3(0, float(target.def.size) * 0.5, 0)
			if not head.global_position.is_equal_approx(aim):
				head.look_at(aim, sb.global_basis.y)
			sb.turret_ready[cell] = float(sb.turret_ready.get(cell, 0.0)) - delta * sb.power_share
			var bolt := Ranged.best_bolt(sb.hold)
			if sb.turret_ready[cell] > 0.0 or bolt == "":
				continue
			sb.turret_ready[cell] = Ship.TURRET_COOLDOWN
			do_op({"op": "hold_spend", "sid": sb.sid, "items": {bolt: 1}})
			var b := Bolt.new()
			b.from = head.global_position - head.global_basis.z * 1.6
			b.dir = (aim - b.from).normalized()
			b.damage = Ship.TURRET_DAMAGE * float(Ranged.BOLTS[bolt])
			# Its kills are the pilot's (a guest flying gets the loot), else its builder's, else the authority's.
			b.by = ShipBody.turret_credit(sb.pilot_peer, Net.peer_of(sb.builder), Array(multiplayer.get_peers()) + [multiplayer.get_unique_id()])
			b.exclude = [sb.get_rid(), player.get_rid()]
			b.landed.connect(_bolt_landed)
			add_child(b)
			audio.play("click", b.from, 4.0)


## The nearest live hostile creature a turret at `from` sees within reach, or null.
func _turret_target(space: PhysicsDirectSpaceState3D, sb: ShipBody, from: Vector3) -> Creature:
	var best: Creature = null
	for c in creatures:
		if c.state == Creature.State.DEAD or c.def.get("passive", false):
			continue
		var d := c.global_position.distance_to(from)
		if d > Ship.TURRET_REACH or (best != null and d >= best.global_position.distance_to(from)):
			continue
		var aim := c.global_position + Vector3(0, float(c.def.size) * 0.5, 0)
		# The ground's collision is loaded only around the host: hills are checked from the height field too.
		if not terrain_gen.clear_line(from, aim):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, aim)
		q.exclude = [sb.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider == c:
			best = c
	return best


## Each ship's power budget for this frame (`Ship.power_step`): reactors and solar panels charge its
## batteries, its blocks draw from them, and short of power its drills, refineries and turrets slow or
## stop. The world's authority runs it; guests hear the charge and share with the ship sync.
func _run_power(delta: float) -> void:
	if Net.is_guest():
		return
	var daylight := sky.daylight()
	var storm := VoidWeather.storm(save.world_seed, sky.time, planet)
	for sb in ships:
		# A ship high enough flies over the storm's dust into clear sun (VoidWeather.STORM_TOP).
		var sun := VoidWeather.sunlight(daylight, VoidWeather.storm_at_altitude(storm, _altitude(sb)))
		var p := sb.ship.power_step(sb.charge, sun, sb.pilot_peer != 0, Ship.refinable(sb.hold) != "", delta, Ship.next_assembly(sb.hold, sb.assembly) != "")
		sb.charge = p.charge
		sb.power_share = p.share


## Refineries smelt ore in the hold, a batch each every few seconds; the world's authority runs them.
func _run_refineries(delta: float) -> void:
	if Net.is_guest():
		return
	for sb in ships:
		var n := sb.ship.refine_batches()
		if n == 0 or Ship.refinable(sb.hold) == "":
			sb.refine_timer = 0.0
			continue
		sb.refine_timer += delta * sb.power_share
		if sb.refine_timer >= Ship.REFINE_SECONDS:
			sb.refine_timer -= Ship.REFINE_SECONDS
			do_op({"op": "refine", "sid": sb.sid, "batches": n})


## Seconds until stations next feed their tanks from their cargo.
var _tank_feed_timer := 0.0
const TANK_FEED_SECONDS := 1.0


## Stations (ships with no cockpit) fill their own tanks from their cargo, a hydrogen cell and an oxygen
## canister a second each while there's room (`Ship.tank_feed`), so a station takes hydrogen and air with
## no cockpit aboard; ships docked there then fill from it. The world's authority runs it.
func _run_tank_feed(delta: float) -> void:
	if Net.is_guest():
		return
	_tank_feed_timer -= delta
	if _tank_feed_timer > 0.0:
		return
	_tank_feed_timer = TANK_FEED_SECONDS
	for sb in ships:
		if sb.ship.has_cockpit() or sb.hold.is_empty():
			continue
		var feed := Ship.tank_feed(sb.hold, sb.h2, sb.ship.h2_capacity(), minf(sb.tank, sb.ship.air_capacity()), sb.ship.air_capacity(), HYDROGEN_PER_CELL, Expedition.CANISTER_AIR)
		if int(feed.cells) + int(feed.canisters) > 0:
			do_op({"op": "tank_feed", "sid": sb.sid, "cells": int(feed.cells), "canisters": int(feed.canisters)})


## Station assemblers make their chosen recipe from the hold, one each every few seconds; the world's
## authority runs them.
func _run_assemblers(delta: float) -> void:
	if Net.is_guest():
		return
	for sb in ships:
		var n := sb.ship.assemblers()
		var recipe := Ship.next_assembly(sb.hold, sb.assembly)
		if n == 0 or recipe == "":
			sb.assemble_timer = 0.0
			continue
		sb.assemble_timer += delta * sb.power_share
		if sb.assemble_timer >= Ship.ASSEMBLE_SECONDS:
			sb.assemble_timer -= Ship.ASSEMBLE_SECONDS
			do_op({"op": "assemble", "sid": sb.sid, "recipe": recipe, "batches": n})


## Life sources (vegetubes, tree spreaders) with their age: [{kind, x, z, age}].
func life_sources() -> Array:
	var out := []
	for key: String in base.pieces:
		var p: Dictionary = base.pieces[key]
		if Flora.SOURCES.has(p.kind):
			var c := VoidBuild.cell_centre(VoidBuild._cell_from(key))
			out.append({"kind": p.kind, "x": c.x, "z": c.y, "age": sky.time - float(p.get("since", sky.time))})
	return out


var _life_timer := 0.0
var _sources_cache: Array = []


## Every second: tell the ground shader where life is, and let plants grow or wither around you.
func _update_life() -> void:
	# Plants get a couple of patches built every frame; where life is, is worked out once a second.
	vegetation.build_some()
	fauna.night = 1.0 - sky.daylight()
	fauna.step(get_process_delta_time(), player.global_position, player.water_level, _sources_cache, planet, _native)
	_life_timer -= get_process_delta_time()
	if _life_timer > 0.0:
		return
	_life_timer = 1.0
	var sources := life_sources()
	_sources_cache = sources
	var packed: Array[Vector4] = []
	for s: Dictionary in sources:
		var r := Flora.reach(s.kind, float(s.age), planet)
		if r > 0.0 and packed.size() < 32:
			packed.append(Vector4(s.x, s.z, r, 0))
	while packed.size() < 32:
		packed.append(Vector4.ZERO)
	var m := terrain.material
	m.set_shader_parameter("life_sources", packed)
	m.set_shader_parameter("life_count", sources.size())
	m.set_shader_parameter("life_everywhere", maxf(Flora.everywhere(planet), _native * 0.8))
	m.set_shader_parameter("moss_open", 1.0 if Flora.layer_open("moss", planet) else 0.0)
	m.set_shader_parameter("grass_open", 1.0 if Flora.layer_open("grass", planet) else 0.0)
	vegetation.update_focus(player.global_position, sources, planet)
	if props != null:
		props.set_life(Flora.layer_open("flowers", planet), sky.daylight())


## A wide sheet of water that follows you at the planet's water level; below the lowest basins while the
## moon is dead, it rises into them as terraforming wets the air.
func _water_plane() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/water.gdshader")
	var w := MeshInstance3D.new()
	w.mesh = plane
	w.material_override = m
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return w


func _show_build_hint() -> void:
	if not build_mode:
		hud.hint("")
		return
	if Milestones.tier_of(_build_kind) > save.milestone:
		_hint("milestone")
	var rows: PackedStringArray = []
	var page := BUILD_ORDER.find(_build_kind) / 9
	for i in range(page * 9, mini(page * 9 + 9, BUILD_ORDER.size())):
		var k := BUILD_ORDER[i]
		var d: Dictionary = VoidBuild.PIECES[k]
		var cost: PackedStringArray = []
		var takes := cost_of(d.cost)
		for item: String in takes:
			cost.append("%d %s" % [takes[item], Items.display_name(item)])
		var why := _locked(k)
		var lock := "" if why == "" else "  [%s]" % why
		rows.append("%s%d  %s  (%s)%s" % ["> " if k == _build_kind else "", i % 9 + 1, d.name, ", ".join(cost), lock])
	if not _chests_near(player.global_position).is_empty():
		rows.append("Storage chests within %d m pay what your pack lacks." % int(Storage.REACH))
	if not _blueprint.is_empty():
		rows = ["Blueprint: %d pieces (%s)" % [_blueprint.size(), _items_text(cost_of(Blueprint.cost(_blueprint)))], "Left click place it all · R turn · K drop the copy · B leave"]
	elif _bp_corner != null:
		rows.append("K at the opposite corner copies everything between.")
	else:
		rows.append("Left click place · X remove · R turn (%s) · K copy an area · 0 next page · B leave" % ["north", "east", "south", "west"][_build_dir])
	hud.hint("\n".join(rows))


## The hardest blow any player could land: the strongest gear at its top level, in the hardest combo
## step, swung heavy, with room to spare.
func _strongest_blow() -> float:
	var top := 0.0
	for id: String in Gear.DEFS:
		if Gear.DEFS[id].has("damage"):
			top = maxf(top, float(Gear.DEFS[id].damage))
	var combo := 1.0
	for m: float in VoidCombat.COMBO_DAMAGE:
		combo = maxf(combo, m)
	return top * (1.0 + Gear.LEVEL_GAIN * (Gear.MAX_LEVEL - 1)) * combo * VoidCombat.HEAVY_DAMAGE * 1.1


## Why piece `kind` can't be built yet ("" when it can): the world it's made for, the planet's stage, or
## a milestone tier.
func _locked(kind: String) -> String:
	var only: String = VoidBuild.PIECES[kind].get("body", "")
	if only != "" and only != save.body:
		return "only works on %s" % SolarSystem.BODIES[only].name
	var stage: String = VoidBuild.PIECES[kind].get("stage", "")
	if stage != "" and not Terraform.reached(planet, stage):
		return "opens at the %s stage" % _stage_name(stage)
	var goal: String = VoidBuild.PIECES[kind].get("goal", "")
	if goal != "" and save.goal <= Goals.index(goal):
		return "opens once you %s" % (Goals.LIST[Goals.index(goal)][1] as String).to_lower()
	if kind == "beacon" and base.count_of({"beacon": 0}).has("beacon"):
		return "stands already; there is one Beacon"
	var tier := Milestones.tier_of(kind)
	if tier > save.milestone:
		return "opens at milestone %d, %s (Milestone Terminal)" % [tier, Milestones.TIERS[tier - 1].name]
	return ""


## Where the aim meets the world, within reach, or null.
func _aim_point() -> Variant:
	var from := player.camera.global_position
	var dir := -player.camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * (BUILD_REACH + VoidPlayer.CAMERA_DISTANCE))
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.position as Vector3).distance_to(player.global_position) > BUILD_REACH:
		return null
	return hit


func _aimed_key() -> String:
	var hit: Variant = _aim_point()
	if hit == null:
		return ""
	# Step a hair back along the aim so a hit on a wall's face picks the cell in front of it.
	var p: Vector3 = (hit as Dictionary).position - (-player.camera.global_basis.z) * 0.05
	return VoidBuild.key_at(_build_kind, p, _aim_storey(p))


## The storey you aim at: by the height of the aim over the cell's ground floor. A roof goes on the
## storey whose walls you aim at, up to their tops.
func _aim_storey(p: Vector3) -> int:
	var c := VoidBuild.cell_of(p)
	var ground := "cell:%d:%d" % [c.x, c.y]
	var up := 0.7 if VoidBuild.PIECES[_build_kind].place == "roof" else 0.0
	return VoidBuild.storey(p.y - up, base.level_for(ground, _cell_ground(ground)))


func _update_ghost() -> void:
	_update_blueprint_ghost()
	var key := _aimed_key() if build_mode and _blueprint.is_empty() else ""
	# v14 J1: aimed at nothing, a ghost left from before (a rotate, a new piece or a placing clears the key
	# but not the ghost) goes too, rather than hang there tinted for the key "".
	if key == _ghost_key and (key != "" or _ghost == null):
		if _ghost != null:
			Base.tint_ghost(_ghost, _ghost_ok(key))
		return
	_ghost_key = key
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if key == "" or base.pieces.has(key):
		return
	_ghost = base.make_piece(key, _build_kind, base.level_for(key, _cell_ground(key)), true, _build_dir)
	Base.snap_markers(_ghost, key)
	add_child(_ghost)
	Base.tint_ghost(_ghost, _ghost_ok(key))


## Whether the aimed piece could be built at `key` right now, as place_aimed would judge it (without
## fetching from chests): the ghost shows green or red by it.
func _ghost_ok(key: String) -> bool:
	if not stations_within(player.global_position, VoidBuild.FABRICATOR_RANGE).has("fabricator"):
		return false
	if _locked(_build_kind) != "" or VoidBuild.blocked(base.pieces, key, _build_kind, _build_dir) != "":
		return false
	if _build_kind == "fish_farm" and not _over_water(key):
		return false
	return Inventory.pay(player.inventory, cost_of(VoidBuild.PIECES[_build_kind].cost)) != null


## Place the chosen piece where you aim: needs a fabricator near, the cost in hand, and the spot free.
func place_aimed() -> bool:
	var key := _aimed_key()
	if key == "":
		return false
	if base.pieces.has(key):
		hud.message("Something is already built there.")
		return false
	if not stations_within(player.global_position, VoidBuild.FABRICATOR_RANGE).has("fabricator"):
		hud.message("Build within %d m of a fabricator." % int(VoidBuild.FABRICATOR_RANGE))
		return false
	if _locked(_build_kind) != "":
		hud.message("%s: %s." % [VoidBuild.PIECES[_build_kind].name, _locked(_build_kind)])
		return false
	var why := VoidBuild.blocked(base.pieces, key, _build_kind, _build_dir)
	if why != "":
		hud.message(why)
		return false
	if _build_kind == "fish_farm" and not _over_water(key):
		hud.message("A fish farm floats on a lake: build it over water at least %.1f m deep." % FISH_DEPTH)
		return false
	var cost := cost_of(VoidBuild.PIECES[_build_kind].cost)
	if Inventory.pay(player.inventory, cost) == null:
		if not _fetch_for(cost, place_aimed):
			hud.message("Not enough for a %s (pack and chests)." % VoidBuild.PIECES[_build_kind].name)
		return false
	var extra := {}
	if Flora.SOURCES.has(_build_kind):
		extra = {"since": sky.time}
	if VoidBuild.PIECES[_build_kind].place == "stair" or VoidBuild.PIECES[_build_kind].get("turns", false):
		extra = {"dir": _build_dir}
	if VoidBuild.PIECES[_build_kind].place == "factory":
		extra = {"dir": _build_dir}
		if Factory.is_miner(_build_kind):
			var ore := _ore_near(VoidBuild.cell_centre(VoidBuild._cell_from(key)), _build_kind)
			if ore == "":
				hud.message("A %s must stand within %d m of a deposit it can dig." % [VoidBuild.PIECES[_build_kind].name, int(Factory.MINER_REACH)])
				return false
			extra["ore"] = ore
		elif _build_kind == "geothermal" and not _vent_near(VoidBuild.cell_centre(VoidBuild._cell_from(key))):
			hud.message("A geothermal generator must stand within %d m of a sulphur crust, over the heat that feeds it." % int(Factory.MINER_REACH))
			return false
		elif not (Factory.MACHINES.get(_build_kind, {}).get("recipes", []) as Array).is_empty():
			extra["recipe"] = Factory.MACHINES[_build_kind].recipes[0]
	var y := player.water_level if _build_kind == "fish_farm" else base.level_for(key, _cell_ground(key))
	# The pack pays when the change comes back (WorldOps.apply), so a guest whose piece the host refuses (the
	# other player built there a moment before, v14 PT16) keeps what it would have cost.
	do_op({"op": "place", "key": key, "kind": _build_kind, "y": y, "extra": extra, "paid": cost})
	player.act("build", _ghost.global_position if _ghost != null else Vector3.INF)
	_ghost_key = ""
	return true


## A fish farm needs water this deep under it (m).
const FISH_DEPTH := 1.0


## Whether the lake is at least FISH_DEPTH deep over all of piece `key`'s cell.
func _over_water(key: String) -> bool:
	return _cell_ground(key) <= player.water_level - FISH_DEPTH


## The highest ground under a piece's cell (its corners and centre).
## The cell where you aim, or null.
func _aimed_cell() -> Variant:
	var hit: Variant = _aim_point()
	if hit == null:
		return null
	return VoidBuild.cell_of((hit as Dictionary).position - (-player.camera.global_basis.z) * 0.05)


## K in build mode: mark a corner, copy everything between it and the next one, or drop the copy in hand.
func blueprint_key() -> void:
	if not _blueprint.is_empty():
		_blueprint = {}
		hud.message("Dropped the blueprint.")
	elif _bp_corner == null:
		_bp_corner = _aimed_cell()
		if _bp_corner == null:
			hud.message("Aim at the ground to mark a corner.")
	else:
		var other: Variant = _aimed_cell()
		if other != null:
			copy_blueprint(_bp_corner as Vector2i, other as Vector2i)
		_bp_corner = null
	_bp_ghost_at = ""
	_show_build_hint()


## Copy what is built in the cells from `a` to `b` into the blueprint in hand.
func copy_blueprint(a: Vector2i, b: Vector2i) -> bool:
	var bp := Blueprint.copy(base.pieces, a, b)
	if bp.is_empty():
		hud.message("Nothing is built there to copy.")
		return false
	if bp.size() > Blueprint.MAX_PIECES:
		hud.message("Too much to copy at once (%d pieces, %d at most)." % [bp.size(), Blueprint.MAX_PIECES])
		return false
	_blueprint = bp
	_bp_turns = 0
	hud.message("Copied %d pieces. Aim and click to place them all; R turns the copy." % bp.size())
	return true


## Lay the blueprint in hand down with its corner at `origin`, all at once: needs a fabricator near, every
## spot free, and the whole cost in hand or in chests near. Miners come only where a deposit is in reach.
func place_blueprint(origin: Vector2i) -> bool:
	if not stations_within(player.global_position, VoidBuild.FABRICATOR_RANGE).has("fabricator"):
		hud.message("Build within %d m of a fabricator." % int(VoidBuild.FABRICATOR_RANGE))
		return false
	var bp := Blueprint.placed(Blueprint.rotated(_blueprint, _bp_turns), origin)
	var level := base.level_for("cell:%d:%d" % [origin.x, origin.y], _cell_ground("cell:%d:%d" % [origin.x, origin.y]))
	var pieces := {}
	var left_out := 0
	for key: String in bp:
		if base.pieces.has(key):
			hud.message("Something already built is in the way.")
			return false
		var piece: Dictionary = (bp[key] as Dictionary).duplicate()
		if _locked(piece.kind) != "":
			hud.message("%s: %s." % [VoidBuild.PIECES[piece.kind].name, _locked(piece.kind)])
			return false
		if Factory.is_miner(piece.kind):
			var ore := _ore_near(VoidBuild.cell_centre(VoidBuild._cell_from(key)), piece.kind)
			if ore == "":
				left_out += 1
				continue
			piece.ore = ore
		if piece.kind == "fish_farm" or piece.kind == "geothermal" and not _vent_near(VoidBuild.cell_centre(VoidBuild._cell_from(key))):
			left_out += 1
			continue
		if Flora.SOURCES.has(piece.kind):
			piece.since = sky.time
		piece.y = level + float(piece.y)
		pieces[key] = piece
	var cost := cost_of(Blueprint.cost(pieces))
	var paid: Variant = Inventory.pay(player.inventory, cost)
	if paid == null:
		if not _fetch_for(cost, place_blueprint.bind(origin)):
			hud.message("Not enough for the blueprint: %s (pack and chests)." % _items_text(cost))
		return false
	player.inventory = paid
	do_op({"op": "paste", "pieces": pieces})
	hud.message("Placed %d pieces%s." % [pieces.size(), " (%d miners left out: no deposit in reach)" % left_out if left_out > 0 else ""])
	_bp_ghost_at = ""
	return true


## The blueprint in hand shown as ghosts where it would go.
func _update_blueprint_ghost() -> void:
	var at: Variant = _aimed_cell() if build_mode and not _blueprint.is_empty() else null
	var tag := "" if at == null else "%s:%d" % [at, _bp_turns]
	if tag == _bp_ghost_at:
		return
	_bp_ghost_at = tag
	if _bp_ghost != null:
		_bp_ghost.queue_free()
		_bp_ghost = null
	if at == null:
		return
	_bp_ghost = Node3D.new()
	add_child(_bp_ghost)
	var origin := at as Vector2i
	var level := base.level_for("cell:%d:%d" % [origin.x, origin.y], _cell_ground("cell:%d:%d" % [origin.x, origin.y]))
	var bp := Blueprint.placed(Blueprint.rotated(_blueprint, _bp_turns), origin)
	for key: String in bp:
		_bp_ghost.add_child(base.make_piece(key, bp[key].kind, level + float(bp[key].y), true, int(bp[key].get("dir", 0))))


func _cell_ground(key: String) -> float:
	var x := int(key.split(":")[1])
	var z := int(key.split(":")[2])
	var top := -INF
	for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.5)]:
		top = maxf(top, terrain_gen.height((x + p.x) * VoidBuild.CELL, (z + p.y) * VoidBuild.CELL))
	return top


## Take down the piece you aim at, and get its cost back.
func remove_aimed() -> bool:
	var hit: Variant = _aim_point()
	if hit == null:
		return false
	var key := base.key_of((hit as Dictionary).collider)
	if key == "":
		return false
	player.inventory = Inventory.merge(player.inventory, cost_of(VoidBuild.PIECES[base.pieces[key].kind].cost))
	# What a factory piece held comes back to whoever took it down (filled in by the host).
	do_op({"op": "remove", "key": key})
	return true


## What a miner here would dig: the ore of the nearest deposit within reach (mined out or not — the
## seam runs deeper than the boulder), or "".
func _ore_near(at: Vector2, miner := "miner") -> String:
	var best := ""
	var best_d := Factory.MINER_REACH
	var cx := floori(at.x / Nodes.CELL)
	var cz := floori(at.y / Nodes.CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for n: Dictionary in Nodes.in_cell(terrain_gen, cx + dx, cz + dz):
				var d := at.distance_to(Vector2(n.x, n.z))
				if d < best_d and Factory.digs(miner, n.kind):
					best_d = d
					best = Factory.ORE_OF[n.kind]
	return best


## Whether a sulphur crust (the heat under it feeds a geothermal generator) lies within reach of `at`.
func _vent_near(at: Vector2) -> bool:
	var cx := floori(at.x / Nodes.CELL)
	var cz := floori(at.y / Nodes.CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for n: Dictionary in Nodes.in_cell(terrain_gen, cx + dx, cz + dz):
				if n.kind == "sulphur" and at.distance_to(Vector2(n.x, n.z)) < Factory.MINER_REACH:
					return true
	return false


func _factory_add(key: String, piece: Dictionary) -> void:
	var cell := VoidBuild._cell_from(key)
	var level := VoidBuild.level_of(key)
	var kind: String = piece.kind
	if Factory.BELT_SPEEDS.has(kind):
		factory.add_belt(cell, int(piece.dir), float(Factory.BELT_SPEEDS[kind]), level)
	elif Factory.MACHINES.has(kind):
		factory.add_machine(cell, kind, int(piece.dir), str(piece.get("recipe", "")), str(piece.get("ore", "")), level)
		if kind == "landing_pad":
			factory.machine_at(cell, level).filter = str(piece.get("filter", ""))


var _supplied := 0.0
var _demanded := 0.0
## What makes and what draws the power now: {kind: kW}, for the production panel.
var _makers := {}
var _users := {}


## Share of full sun solar panels get now, base and ship alike: dust over the panels, a storm cuts it.
func _sun() -> float:
	return VoidWeather.sunlight(sky.daylight(), VoidWeather.storm(save.world_seed, sky.time, planet))


## Power: sources make it, the factory and terraforming machines draw it; everything runs at the share
## that's met.
func _update_power(delta: float) -> void:
	var wind := clampf(float(planet.get("pressure", 0.0)) / 20000.0, 0.0, 1.0)
	var sun := _sun()
	var sources := base.count_of(Factory.SOURCES)
	_makers = factory.generated()
	for kind: String in sources:
		_makers[kind] = Factory.source_kw(kind, sun, wind) * int(sources[kind])
	_supplied = 0.0
	for kind: String in _makers:
		_supplied += float(_makers[kind])
	_users = factory.demand_by_kind()
	var tf := base.count_of(Terraform.MACHINES)
	for kind: String in tf:
		_users[kind] = float(Factory.TERRAFORM_POWER[kind]) * int(tf[kind])
	if not _floodlights.is_empty():
		_users["floodlight"] = VoidBuild.FLOODLIGHT_KW * _floodlights.size()
	var other := 0.0
	for kind: String in _users:
		other += float(_users[kind])
	var life := LifeSupport.demand(base.count_of(LifeSupport.POWER))
	var life_grid := LifeSupport.from_grid(life)
	if life_grid > 0.0:
		_users["life support"] = life_grid
	_demanded = other + life_grid
	var capacity := Factory.BATTERY_KJ * int(base.count_of({"battery": 0}).get("battery", 0))
	var b := Factory.batteries(minf(battery_charge, capacity), capacity, _supplied, _demanded, delta)
	battery_charge = b.charge
	var shares := LifeSupport.split(life, life_grid, other, float(b.share) * _demanded)
	power_share = shares.other
	# v14 PT12: the first terraforming machine short of power says so; the goal before solar panels asks
	# for a heater, which sits idle without one.
	if Terraform.short_of_power(tf, power_share):
		_hint("machine_power")
	base.set_floodlights(power_share, Scenery.of(quality).light_shadows)
	base.power = power_share
	# The ceiling lamps run off the habitat until a grid is built, then off its power like any user.
	base.set_lamps(power_share if _supplied > 0.0 or capacity > 0.0 else 1.0, 1.0 - sky.daylight())
	_battery_capacity = capacity
	_update_life_support(float(shares.life), delta)
	# A guest's factory and planet are the host's, sent every second; only the host runs them.
	if Net.is_guest():
		return
	factory.run(delta, power_share)
	save.credits += factory.credits
	factory.credits = 0
	_count_production(delta)


var _battery_capacity := 0.0
## Whether the rooms' air was running down last frame, so the alarm sounds as it starts.
var _rooms_failing := false


## The rooms' air follows life support's power; as it starts to fail the alarm sounds and the HUD counts
## down; as it comes back, it says so.
func _update_life_support(share: float, delta: float) -> void:
	life_share = share
	var has_rooms := not base.count_of({"o2_generator": 0}).is_empty()
	room_air = LifeSupport.step(room_air, share, delta) if has_rooms else LifeSupport.ROOM_AIR
	var failing := has_rooms and share < 1.0
	if has_rooms:
		_hint("base_air")
	hud.show_room_air(LifeSupport.seconds_left(room_air, share) if failing else INF)
	if failing and not _rooms_failing:
		audio.play("alarm", player.global_position, -2.0)
		hud.message("Life support is short of power: the rooms' air runs out in %d:%02d. Solar, wind or batteries (factory page), or fewer machines." % [int(LifeSupport.seconds_left(room_air, share)) / 60, int(LifeSupport.seconds_left(room_air, share)) % 60])
	elif not failing and _rooms_failing:
		hud.message("Life support has power again; the rooms' air is coming back.")
	_rooms_failing = failing


## Slices of ten seconds' output; the last six make the per-minute rates the production panel shows.
func _count_production(delta: float) -> void:
	_rate_clock += delta
	if _rate_clock < RATE_SLICE:
		return
	_rate_clock = 0.0
	_rate_slices.append(factory.produced)
	factory.produced = {}
	if _rate_slices.size() > 6:
		_rate_slices.pop_front()
	if production.visible:
		production.show_rates(per_minute(), _supplied, _demanded, battery_charge, _battery_capacity, _makers, _users)


## {item: per minute} over the counted slices.
func per_minute() -> Dictionary:
	var total := {}
	for slice in _rate_slices:
		total = Inventory.merge(total, slice)
	var minutes := maxf(1.0, _rate_slices.size()) * RATE_SLICE / 60.0
	var out := {}
	for id: String in total:
		out[id] = float(total[id]) / minutes
	return out


## E on a factory machine: a crafter opens its recipe picker; a chest hands you what it holds.
func _use_factory(key: String) -> bool:
	var m := _machine_at(key)
	if m.is_empty():
		return false
	if m.kind == "terminal":
		_use_terminal(key)
		return true
	if m.kind == "beacon":
		_use_beacon(key)
		return true
	if Factory.is_store(m.kind):
		var held: Dictionary = m.input
		var stack := Storage.matching(player.inventory, held)
		var unload := Storage.unload(player.inventory)
		var options := []
		if not held.is_empty():
			options.append(["Take everything: %s" % _items_text(held), "chest:take", false])
		if not stack.is_empty():
			options.append(["Store what it already holds: %s" % _items_text(stack), "chest:stack", false])
		if not unload.is_empty() and unload != stack:
			options.append(["Unload your pack (keeps gear and meals): %s" % _items_text(unload), "chest:unload", false])
		if options.is_empty():
			hud.message("The chest is empty, and you carry nothing to store.")
			return true
		_choice_key = key
		choices.open("%s (%d / %d)" % [VoidBuild.PIECES[m.kind].name, Factory._held(held), Factory.STORE_CAP[m.kind]], [["", options]])
		return true
	if m.kind == "landing_pad":
		var dest: String = base.pieces[key].get("dest", "")
		var sends := [["Nowhere (receive only)", "dest:", dest == ""]]
		for id: String in SolarSystem.BODIES:
			if id != save.body and SolarSystem.BODIES[id].landable:
				sends.append(["%s  (%d hydrogen cells a trip)" % [SolarSystem.BODIES[id].name, Logistics.cells_for(save.body, id)], "dest:" + id, dest == id])
		var only: String = base.pieces[key].get("filter", "")
		var loads := [["Anything", "filter:", only == ""]]
		for id: String in Factory.cargo_items():
			loads.append([Items.display_name(id), "filter:" + id, only == id])
		_choice_key = key
		choices.open("Landing pad", [["Send to", sends], ["Load only (hydrogen cells always)", loads]])
		return true
	if Factory.GENERATORS.has(m.kind):
		_use_generator(key, m)
		return true
	var options: Array = Factory.MACHINES[m.kind].recipes
	if options.is_empty():
		hud.message("Miner digging %s." % Items.display_name(m.ore))
		return true
	var makes := []
	for r: String in options:
		var def: Dictionary = Recipes.DEFS[r]
		var ins := PackedStringArray()
		for id: String in def.in:
			ins.append("%d %s" % [def.in[id], Items.display_name(id)])
		var out_id: String = def.out.keys()[0]
		makes.append(["%d %s  ←  %s" % [def.out[out_id], Items.display_name(out_id), ", ".join(ins)], "recipe:" + r, r == m.recipe])
	_choice_key = key
	# What it made and nothing carried off waits in it (it stops when full): take it by hand.
	var take := [] if (m.output as Dictionary).is_empty() else [["Made", [["Take what it made: %s" % _items_text(m.output), "chest:take", false]]]]
	choices.open(VoidBuild.PIECES[m.kind].name, take + [["Makes", makes]])
	return true


## A generator: load it with the fuel it burns from the pack (up to what it holds), or say how it's doing.
func _use_generator(key: String, m: Dictionary) -> void:
	var load := {}
	for fuel: String in Factory.GENERATORS[m.kind].fuels:
		var n := mini(Inventory.count(player.inventory, fuel), Factory.FUEL_CAP - Inventory.count(m.input, fuel))
		if n > 0:
			load[fuel] = n
	var name: String = VoidBuild.PIECES[m.kind].name
	if not load.is_empty():
		do_op({"op": "store", "key": key, "items": load})
		return
	var fuels := PackedStringArray()
	for fuel: String in Factory.GENERATORS[m.kind].fuels:
		fuels.append(Items.display_name(fuel))
	var held := _items_text(m.input) if not m.input.is_empty() else "no fuel"
	var state := "burning, %d kW" % int(Factory.GENERATORS[m.kind].kw) if float(m.get("burn", 0.0)) > 0.0 else "cold"
	hud.message("%s: %s, holding %s. Burns %s, fed by belt or by hand." % [name, state, held, " or ".join(fuels)])


## The choice panel picked for the machine it was opened on: a recipe, a pad's destination or its load.
## The milestone terminal: say what the next tier needs and opens, and offer to hand in what the pack and
## the chests in reach hold towards it.
func _use_terminal(key: String) -> void:
	var shop := []
	for id: String in Sink.SHOP:
		shop.append(["%s for %d credits" % [Items.display_name(id), Sink.SHOP[id]], "buy:" + id, false])
	var spend := ["Spend credits (%d, paid by the sink)" % save.credits, shop]
	if save.milestone >= Milestones.TIERS.size():
		_choice_key = key
		choices.open("Every milestone is done", [spend])
		return
	var tier: Dictionary = Milestones.TIERS[save.milestone]
	var need := Milestones.remaining(save.milestone, save.milestone_paid, ladder())
	var opens := Milestones.opens(tier)
	var offer := Milestones.takes(save.milestone, save.milestone_paid, Storage.pooled(player.inventory, _chests_near(player.global_position)), ladder())
	var title := "Milestone %d: %s" % [save.milestone + 1, tier.name]
	var hand_in := [] if offer.is_empty() else [["Hand in from pack and chests: %s" % _items_text(offer), "terminal:hand_in", false]]
	_choice_key = key
	choices.open(title, [["Still needed: %s. Opens %s.%s" % [_items_text(need), ", ".join(opens), " You carry none of it." if offer.is_empty() else ""], hand_in], spend])


## Hand in what the next tier takes, fetching from chests first if the pack lacks it.
func _hand_in() -> void:
	var offer := Milestones.takes(save.milestone, save.milestone_paid, Storage.pooled(player.inventory, _chests_near(player.global_position)), ladder())
	if offer.is_empty():
		return
	var paid: Variant = Inventory.pay(player.inventory, offer)
	if paid == null:
		_fetch_for(offer, _hand_in)
		return
	player.inventory = paid
	do_op({"op": "deliver", "key": _choice_key, "items": offer, "tier": save.milestone})


## E on the Beacon: what the phase being built still needs, and handing in what the pack and the chests
## in reach hold towards it.
func _use_beacon(key: String) -> void:
	_choice_key = key
	if Beacon.lit(save.beacon):
		choices.open("The Holders' Beacon is lit", [["It calls on, past the belt and the ring. Every phase is built.", []]])
		return
	var phase: Dictionary = Beacon.PHASES[save.beacon]
	var need := Milestones.remaining(save.beacon, save.beacon_paid, ladder(Beacon.PHASES))
	var offer := Milestones.takes(save.beacon, save.beacon_paid, Storage.pooled(player.inventory, _chests_near(player.global_position)), ladder(Beacon.PHASES))
	var hand_in := [] if offer.is_empty() else [["Hand in from pack and chests: %s" % _items_text(offer), "beacon:hand_in", false]]
	choices.open("Beacon phase %d of %d: %s" % [save.beacon + 1, Beacon.PHASES.size(), phase.name],
		[["Still needed: %s.%s" % [_items_text(need), " You carry none of it." if offer.is_empty() else ""], hand_in]])


## Hand in what the Beacon's phase takes, fetching from chests first if the pack lacks it.
func _hand_in_beacon() -> void:
	var offer := Milestones.takes(save.beacon, save.beacon_paid, Storage.pooled(player.inventory, _chests_near(player.global_position)), ladder(Beacon.PHASES))
	if offer.is_empty():
		return
	var paid: Variant = Inventory.pay(player.inventory, offer)
	if paid == null:
		_fetch_for(offer, _hand_in_beacon)
		return
	player.inventory = paid
	player.act("work")
	do_op({"op": "beacon_deliver", "key": _choice_key, "items": offer, "phase": save.beacon})


## The vault the player is inside, or {}.
func _in_vault() -> Dictionary:
	for v: Dictionary in vaults:
		if Vaults.inside(v, player.global_position):
			return v
	return {}


## E at a vault: the hatch takes you down, the ladder back up, the locker gives its salvage and the
## terminal its record. Returns whether there was a vault thing in reach.
func _use_vault() -> bool:
	var here := player.global_position
	for v: Dictionary in vaults:
		var hatch := Vector3(v.x, terrain_gen.height(v.x, v.z), v.z)
		if here.distance_to(hatch) < Vaults.REACH + 1.0:
			player.global_position = Vaults.room_centre(v, 0) + Vector3(-1.5, 0.3, 0)
			player.velocity = Vector3.ZERO
			hud.message("You climb down into the Holders' vault. No air down here, and no light but yours (T).")
			audio.play("clunk", here)
			return true
		if not Vaults.inside(v, here):
			continue
		if here.distance_to(Vaults.ladder(v)) < Vaults.REACH:
			player.global_position = hatch + Vector3(2.5, 0.5, 0)
			player.velocity = Vector3.ZERO
			audio.play("clunk", player.global_position)
			return true
		if here.distance_to(Vaults.locker(v)) < Vaults.REACH:
			if save.looted.has(v.id):
				hud.message("The locker is empty.")
			else:
				do_op({"op": "loot_vault", "id": v.id})
				player.act("pickup")
			return true
		if here.distance_to(Vaults.terminal(v)) < Vaults.REACH:
			var rec: String = v.record
			if rec == "":
				hud.message("The terminal's screen is dead.")
			elif save.logs.has(rec):
				hud.message("\"%s\" is already in your log (L)." % HolderLogs.RECORDS[rec][1])
			else:
				save.logs.append(rec)
				hud.message("A vault record: \"%s\" (L to read)." % HolderLogs.RECORDS[rec][1])
				audio.play("chime", here, -8.0)
			return true
	return false


## Mend a worn ship block with the welder, a plate per Ship.WELD_PER_PLATE hit points.
func _weld(sb: ShipBody, cell: Vector3i, at: Vector3, normal: Vector3) -> void:
	var plates := mini(Ship.weld_cost(float(sb.wear[cell])), Inventory.count(player.inventory, "plate"))
	if plates == 0:
		hud.message("Welding takes plates; you have none.")
		return
	Effects.sparks(self, at, normal)
	audio.play("hit_plate", at, -4.0)
	player.act("weld", at)
	do_op({"op": "ship_weld", "sid": sb.sid, "cell": [cell.x, cell.y, cell.z], "plates": plates})


## A cargo container, or a station's terminal: what the ship's hold carries, to take into the pack or fill
## from it; hydrogen cells to load into its tanks (no cockpit needed); what its station assemblers make;
## and, docked at a station, its cargo to load aboard.
func _use_hold(sb: ShipBody) -> void:
	_choice_key = "ship:%d" % sb.sid
	var held := _items_text(sb.hold) if not sb.hold.is_empty() else "nothing"
	var acts := [["Take everything", "hold:take", false], ["Unload the pack into it (not gear or food)", "hold:unload", false]]
	if sb.ship.h2_capacity() > 0.0:
		acts.append(["Load hydrogen cells from the pack (tanks %d / %d)" % [int(sb.h2), int(sb.ship.h2_capacity())], "hold:h2", false])
	var sections := [["Holds %s." % held, acts]]
	var station := _station_of(sb)
	if station != null:
		var loads := [["Everything that fits", "hold:load=", false]]
		for id: String in station.hold:
			loads.append([_items_text({id: station.hold[id]}), "hold:load=" + id, false])
		sections.append(["Load from the station's cargo (%d / %d)" % [Ship.held(station.hold), station.ship.hold_capacity()], loads])
		var unloads := [["Everything (not turret bolts)", "hold:unload_to=", false]]
		for id: String in sb.hold:
			unloads.append([_items_text({id: sb.hold[id]}), "hold:unload_to=" + id, false])
		sections.append(["Unload into the station's cargo", unloads])
	if sb.ship.assemblers() > 0:
		var queue := Ship.assembly_queue(sb.assembly)
		var makes := [["Nothing (clear the queue)", "hold:make=", queue.is_empty()]]
		for r: String in Ship.assembles():
			var at := queue.find(r)
			makes.append(["%s%s from %s" % ["%d. " % (at + 1) if at >= 0 else "", _items_text(Recipes.DEFS[r].out), _items_text(Recipes.DEFS[r].in)], "hold:make=" + r, at >= 0])
		sections.append(["Station assembler: queue up to %d, made from the cargo in order" % Ship.ASSEMBLY_QUEUE, makes])
	var what := "Station" if sb.ship.is_station() else "Cargo hold"
	choices.open("%s (%d / %d)" % [what, Ship.held(sb.hold), sb.ship.hold_capacity()], sections)


## The station `sb`'s connector meets the docking port of, or null.
func _station_of(sb: ShipBody) -> ShipBody:
	var other := _dock_partner(sb)
	return other if other != null and sb.ship.docks_at(other.ship) else null


func _on_hold_picked(sb: ShipBody, id: String) -> void:
	if sb == null:
		hud.message("That ship is gone.")
	elif id == "h2":
		_refuel(sb)
	elif id.begins_with("load="):
		var station := _station_of(sb)
		if station == null:
			hud.message("This ship isn't docked at a station.")
		else:
			do_op({"op": "station_load", "sid": sb.sid, "port": station.sid, "item": id.trim_prefix("load=")})
	elif id.begins_with("unload_to="):
		var station := _station_of(sb)
		if station == null:
			hud.message("This ship isn't docked at a station.")
		else:
			do_op({"op": "station_unload", "sid": sb.sid, "port": station.sid, "item": id.trim_prefix("unload_to=")})
	elif id.begins_with("make="):
		do_op({"op": "assembly", "sid": sb.sid, "recipe": id.trim_prefix("make=")})
	elif id == "take":
		do_op({"op": "hold_take", "sid": sb.sid})
	else:
		var items := Storage.unload(player.inventory)
		if items.is_empty():
			hud.message("Nothing in the pack to unload.")
		else:
			do_op({"op": "hold_stow", "sid": sb.sid, "items": items, "from_pack": true})


func _on_choice_picked(value: String) -> void:
	if _choice_key.begins_with("ship:"):
		_on_hold_picked(_ship(int(_choice_key.get_slice(":", 1))), value.get_slice(":", 1))
		return
	if not base.pieces.has(_choice_key):
		hud.message("That machine is gone.")
		return
	var what := value.get_slice(":", 0)
	var id := value.get_slice(":", 1)
	match what:
		"recipe":
			do_op({"op": "recipe", "key": _choice_key, "recipe": id})
			hud.message("%s now makes %s." % [VoidBuild.PIECES[base.pieces[_choice_key].kind].name, Items.display_name(Recipes.DEFS[id].out.keys()[0])])
		"dest":
			do_op({"op": "dest", "key": _choice_key, "dest": id})
			hud.message("Landing pad: receiving only." if id == "" else "Landing pad sends to %s." % SolarSystem.BODIES[id].name)
		"chest":
			var held: Dictionary = _machine_at(_choice_key).input
			var items: Dictionary = {"stack": Storage.matching(player.inventory, held), "unload": Storage.unload(player.inventory)}.get(id, {})
			if id == "take":
				do_op({"op": "take", "key": _choice_key})
			elif not items.is_empty():
				do_op({"op": "store", "key": _choice_key, "items": items})
		"filter":
			do_op({"op": "filter", "key": _choice_key, "filter": id})
			hud.message("Landing pad loads anything." if id == "" else "Landing pad loads only %s." % Items.display_name(id))
		"terminal":
			_hand_in()
		"beacon":
			_hand_in_beacon()
		"buy":
			if save.credits < int(Sink.SHOP[id]):
				hud.message("%s costs %d credits; you have %d. Sink surplus to earn more." % [Items.display_name(id), Sink.SHOP[id], save.credits])
			else:
				do_op({"op": "buy", "key": _choice_key, "item": id})
		"plant":
			var paid: Variant = Inventory.pay(player.inventory, {id: 1})
			if paid != null:
				player.inventory = paid
				player.act("kneel", (base.get("_nodes")[_choice_key] as Node3D).global_position)
				do_op({"op": "plant", "key": _choice_key, "crop": Farm.crop_of(id)})
		_:
			push_error("unknown choice %s" % value)


## Items on belts, drawn as ingots, plates or ore chunks tinted per item (the meshes from
## art/machines.glb): round a corner belt's bend, and rising or falling across the edge to a belt at
## another height.
func _item_multimesh(shape: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := Base.item_mesh(shape).duplicate() as Mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.5
	m.metallic = 0.3
	mesh.surface_set_material(0, m)
	mm.mesh = mesh
	return mm


var _last_progress := {}


## Which machines worked this frame (their progress moved), for Base to animate; an idle smelter's
## glow dies down.
func _mark_working() -> void:
	var now := {}
	for level: int in factory.storeys():
		var f := factory.storey(level)
		for cell: Vector2i in f.machines:
			var key := VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], level)
			var p := float(f.machines[cell].progress)
			var burning := float(f.machines[cell].get("burn", 0.0)) > 0.0
			if burning or _last_progress.has(key) and p != float(_last_progress[key]):
				now[key] = true
			_last_progress[key] = p
	for key: String in base.working:
		if not now.has(key) and base.has_node_for(key):
			base.cool(key)
	base.working = now


## Belt items further than this (m, flat) from the camera aren't drawn.
const BELT_ITEMS_SEEN := 120.0


func _draw_items() -> void:
	var placed := {}
	for shape: String in Items.BELT_SHAPES:
		placed[shape] = []
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else player.global_position
	var view := Vector2(eye.x, eye.z)
	for spot: Vector3i in _all_belts():
		var cell := Vector2i(spot.x, spot.z)
		var c := VoidBuild.cell_centre(cell)
		# v12 T2: items on belts out of sight aren't drawn (a big factory moves thousands a frame).
		if c.distance_squared_to(view) > BELT_ITEMS_SEEN * BELT_ITEMS_SEEN:
			continue
		var belt: Dictionary = factory.storey(spot.y).belts[cell]
		var key := VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], spot.y)
		var y: float = base.pieces[key].y if base.pieces.has(key) else 0.0
		var dir := int(belt.dir)
		var fwd := Vector2(Factory.DIRS[dir])
		var right := Vector2(fwd.y, -fwd.x)
		var turn := Base.belt_turn(base.pieces, key)
		# Where items come in from: behind, or the side a corner is fed from (in the belt's own frame).
		var entry := Vector2(turn * 0.5, 0.0) if turn != 0 else Vector2(0.0, -0.5)
		var from_side := (dir + 2) % 4 if turn == 0 else (dir + 1) % 4 if turn < 0 else (dir + 3) % 4
		var y_in := (y + _belt_level(cell + Factory.DIRS[from_side], spot.y, y)) * 0.5
		var y_out := (y + _belt_level(cell + Factory.DIRS[dir], spot.y, y)) * 0.5
		for item: Dictionary in belt.items:
			var t := float(item.pos)
			# A bend is a quadratic curve through the centre; straight belts are its special case.
			var local := entry * (1.0 - t) * (1.0 - t) + Vector2(0.0, 0.5) * t * t
			var at := c + (right * local.x + fwd * local.y) * VoidBuild.CELL
			var h := lerpf(y_in, y, t * 2.0) if t < 0.5 else lerpf(y, y_out, t * 2.0 - 1.0)
			# Turned to the way the belt runs at that point, standing on the deck.
			var along := right * -turn * (1.0 - t) + fwd * t
			var heading := atan2(along.x, along.y)
			placed[Items.belt_shape(item.id)].append([Transform3D(Basis(Vector3.UP, heading), Vector3(at.x, h + 0.27, at.y)), _item_color(item.id)])
	for shape: String in placed:
		var mm: MultiMesh = _items_views[shape].multimesh
		var list: Array = placed[shape]
		if mm.instance_count < list.size():
			mm.instance_count = list.size() + 64
		mm.visible_instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])


## Every belt on every storey, as Vector3i(x, level, z).
func _all_belts() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for level: int in factory.storeys():
		for cell: Vector2i in factory.storey(level).belts:
			out.append(Vector3i(cell.x, level, cell.y))
	return out


## The level of the belt at `cell` on storey `storey`, or `fallback` where there's none (items keep
## their height).
func _belt_level(cell: Vector2i, storey: int, fallback: float) -> float:
	var key := VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], storey)
	if base.pieces.has(key) and Factory.BELT_SPEEDS.has(base.pieces[key].kind):
		return float(base.pieces[key].y)
	return fallback


static func _item_color(id: String) -> Color:
	var known := {"iron_ore": Color(0.5, 0.33, 0.25), "copper_ore": Color(0.35, 0.55, 0.4), "iron_ingot": Color(0.7, 0.7, 0.75), "copper_ingot": Color(0.85, 0.5, 0.25), "stone": Color(0.4, 0.4, 0.42), "ice": Color(0.75, 0.9, 1.0), "glass": Color(0.6, 0.85, 0.95), "plate": Color(0.8, 0.8, 0.82), "wire": Color(0.95, 0.6, 0.2), "circuit": Color(0.2, 0.7, 0.3), "sulphur": Color(0.9, 0.85, 0.3), "silica": Color(0.85, 0.8, 0.65)}
	return known.get(id, Color.from_hsv(float(hash(id) % 1000) / 1000.0, 0.5, 0.8))


## Everything held in the factory, by piece key, for the save: {key: {input, output, belt: [ids]}}.
func _factory_contents() -> Dictionary:
	var out := {}
	for level: int in factory.storeys():
		var f := factory.storey(level)
		for cell: Vector2i in f.machines:
			var m: Dictionary = f.machines[cell]
			if not (m.input as Dictionary).is_empty() or not (m.output as Dictionary).is_empty():
				out[VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], level)] = {"input": m.input, "output": m.output, "belt": []}
		for cell: Vector2i in f.belts:
			var ids: Array = f.belts[cell].items.map(func(it: Dictionary) -> String: return it.id)
			if not ids.is_empty():
				out[VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], level)] = {"input": {}, "output": {}, "belt": ids}
	return out


func _restore_factory_contents(held: Dictionary) -> void:
	for key: String in held:
		var cell := VoidBuild._cell_from(key)
		var f := factory.storey(VoidBuild.level_of(key))
		var h: Dictionary = held[key]
		if f.machines.has(cell):
			f.machines[cell].input = h.input
			f.machines[cell].output = h.output
		elif f.belts.has(cell):
			var ids: Array = h.belt
			for i in ids.size():
				(f.belts[cell].items as Array).append({"id": ids[i], "pos": float(i) * Factory.BELT_GAP})


## Seconds a pilot warned of the drop below has to press E again and step out anyway, and when they were
## last warned.
const EXIT_CONFIRM := 3.0
var _exit_warned := -INF


## What a pilot stepping out of `sb` now is warned of: the drop from where leave_ship sets them down to
## what lies below it ("" when safe, in zero-g, or for a Creative pilot, who flies).
func _exit_warning(sb: ShipBody) -> String:
	if sb.floats() or player.creative:
		return ""
	var at := sb.global_position + sb.global_basis.x * sb.ship.exit_x() + Vector3(0, 1.0, 0)
	var ground := terrain_gen.height(at.x, at.z)
	var q := PhysicsRayQueryParameters3D.create(at, Vector3(at.x, ground - 1.0, at.z))
	q.exclude = [sb.get_rid(), player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		ground = (hit.position as Vector3).y
	return VoidCombat.drop_warning(at.y - ground, FootMotor.GRAVITY * player.gravity_scale, player.vitals.health, player.damage_scale)


## E: leave the ship you fly; or whatever is within reach that can be used — a wreck, a ship's cockpit,
## a factory machine you aim at, a boss's lair.
func interact() -> void:
	if player.seated != "":
		player.get_up()
		return
	if player.piloting != null:
		# v14 PT9: over a drop that hurts, the first E only warns; E again within EXIT_CONFIRM jumps.
		var warn := _exit_warning(player.piloting)
		var now := Time.get_ticks_msec() / 1000.0
		if warn != "" and now - _exit_warned > EXIT_CONFIRM:
			_exit_warned = now
			hud.message(warn)
			return
		_exit_warned = -INF
		do_op({"op": "unboard", "sid": player.piloting.sid})
		return
	if player.global_position.y < player.water_level and fauna.catch_near(player.global_position + Vector3(0, 0.8, 0), CATCH_REACH):
		player.inventory = Inventory.add(player.inventory, "fish", 1)
		hud.message("Caught a lake fish.")
		Effects.glint(self, player.global_position + Vector3(0, 1.0, 0), Color(0.6, 0.85, 1.0))
		audio.play("splash", player.global_position + Vector3(0, 1.0, 0))
		return
	if _use_vault():
		return
	if _take_find():
		return
	var pt := points.searchable(player.global_position, 1.5)
	var outside := points.near(player.global_position, Points.REACH + 1.5)
	if pt.is_empty() and not outside.is_empty() and outside.kind == "outpost":
		hud.message("The outpost's door stands open; its locker is inside.")
		return
	if not pt.is_empty():
		if save.looted.has(pt.id):
			hud.message("The %s has been searched." % Points.label(pt.kind).to_lower())
		else:
			do_op({"op": "loot_point", "id": pt.id, "kind": pt.kind})
			player.act("pickup")
		return
	for id: String in wrecks:
		var w: Wreck = wrecks[id].node
		if w.global_position.distance_to(player.global_position) < Wrecks.REACH + 4.0:
			if save.looted.has(id):
				hud.message("The wreck has been stripped.")
			else:
				do_op({"op": "loot_wreck", "id": id})
				player.act("pickup")
			return
	var hit: Variant = _aim_point()
	if hit != null and (hit as Dictionary).collider is ShipBody:
		var sb := (hit as Dictionary).collider as ShipBody
		var cell := sb.cell_at(hit.position, hit.normal, sb.ship.cell_size() * 0.5)
		if sb.wear.has(cell) and Inventory.count(player.inventory, "welder") > 0:
			_weld(sb, cell, hit.position, hit.normal)
		elif sb.ship.blocks.has(cell) and (Ship.BLOCKS[sb.ship.blocks[cell].kind].has("cargo") or Ship.BLOCKS[sb.ship.blocks[cell].kind].has("assemble")) or not sb.ship.has_cockpit():
			# Its cargo, or a station's terminal: a station has no cockpit, so any block of it opens one.
			_use_hold(sb)
		elif sb.pilot_peer != 0:
			hud.message("Someone else is flying this ship.")
		else:
			do_op({"op": "board", "sid": sb.sid})
		return
	var broken := _offline_near(player.global_position)
	if broken != "":
		_repair(broken)
		return
	if hit != null:
		var key := base.key_of((hit as Dictionary).collider)
		if key.begins_with("fac:") and _use_factory(key):
			return
		if key.begins_with("device:") and base.pieces[key].kind == "bed":
			_use_bed(key)
			return
		if key.begins_with("device:") and Farm.is_planter(base.pieces[key].kind):
			_use_planter(key)
			return
		if key.begins_with("device:") and _use_furniture(key):
			return
		if key.begins_with("device:") and base.pieces[key].kind == "chair":
			_use_chair(key)
			return
	for b: String in altars:
		var altar: Altar = altars[b]
		if altar.global_position.distance_to(player.global_position) > Altar.REACH + 1.0:
			continue
		var d: Dictionary = Bosses.DEFS[b]
		if defeated.has(b):
			hud.message("The %s is gone. The lair is cold." % d.name)
		elif boss != null or rite_boss != "":
			hud.message("Something already answers.")
		elif not Bosses.awake(b, _home_planet()):
			hud.message("Something sleeps below. Warming the moon to %s will wake it." % _stage_name(d.wakes))
		else:
			do_op({"op": "summon", "boss": b})
		return


## The rite at a woken lair (op "summon", on every copy): the obelisk flares, the ground shakes, and after
## Bosses.RITE seconds the boss breaks out of the ground (on the host, or alone; guests see it come).
func begin_rite(b: String) -> void:
	rite_boss = b
	_rite_left = Bosses.RITE
	_rite_pulse = 0.0
	var altar: Altar = altars[b]
	altar.rite(true)
	hud.message(Bosses.FIGHTS[b].rite)
	audio.play("rumble", altar.global_position, 4.0)


## The boss rises beside its lair, its fight's second brain (BossBrain) beside it.
func summon(b: String) -> Creature:
	var altar: Altar = altars[b]
	boss = spawn_creature(b, altar.global_position + Vector3(8, 0, 0))
	_summon_timer = QUEEN_SUMMON_EVERY
	hud.message("The %s rises!" % Bosses.DEFS[b].name)
	add_child(BossBrain.new(self, boss, altar.global_position))
	return boss


func _update_boss(delta: float) -> void:
	if rite_boss != "":
		_rite_left -= delta
		_rite_pulse -= delta
		var altar: Altar = altars[rite_boss]
		if _rite_pulse <= 0.0:
			# The ground heaves in beats that come quicker as the rite ends.
			_rite_pulse = 0.35 + 0.5 * _rite_left / Bosses.RITE
			var d := altar.global_position.distance_to(player.global_position)
			player.shake(clampf(0.5 * (1.0 - d / 60.0), 0.0, 0.5))
			Effects.dust(self, altar.global_position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)), _ground_dust(), 1.5)
		if _rite_left <= 0.0:
			var b := rite_boss
			rite_boss = ""
			altar.rite(false)
			var at := altar.global_position + Vector3(8, 0, 0)
			Effects.burst(self, at + Vector3(0, 1.0, 0), Bosses.FIGHTS[b].color, 80)
			Effects.dust(self, at, _ground_dust(), 4.0)
			audio.play("boss_roar", at, 5.0)
			player.shake(0.8)
			if not Net.is_guest() and not defeated.has(b) and boss == null:
				summon(b)
	if boss == null:
		hud.show_boss("", 0, 1)
		return
	if not is_instance_valid(boss) or boss.state == Creature.State.DEAD:
		boss = null
		return
	if not _in_arena(boss):
		hud.show_boss("", 0, 1)
		return
	var phases := Bosses.phase_count(boss.kind) if Bosses.FIGHTS.has(boss.kind) else 1
	var ph := Bosses.phase(boss.kind, boss.hp / maxf(boss.max_hp, 1.0)) if Bosses.FIGHTS.has(boss.kind) else 0
	hud.show_boss(boss.def.name if phases < 2 else "%s  ·  %s" % [boss.def.name, ["I", "II", "III", "IV"][mini(ph, 3)]], boss.hp, boss.max_hp)


## Whether this pilot stands in boss `c`'s arena (round its lair, or round itself where it has none): its bar
## shows only there. v14 PT14: fallen and woken at the pod, the pilot still had her bar up across the moon.
func _in_arena(c: Creature) -> bool:
	var lair: Vector3 = (altars[c.kind] as Node3D).global_position if altars.has(c.kind) else c.global_position
	return not Bosses.outside(Vector2(lair.x, lair.z), Vector2(player.global_position.x, player.global_position.z))


func stations_near(at: Vector3) -> Array:
	return stations_within(at, Recipes.STATION_REACH)


func stations_within(at: Vector3, reach: float) -> Array:
	var kinds := []
	for st in stations:
		if st.global_position.distance_to(at) <= reach:
			kinds.append(st.kind)
	return kinds


func _refresh_craft() -> void:
	if craft.visible:
		craft.milestone = save.milestone
		craft.cost_scale = float(tune().costs)
		craft.refresh(player.inventory, Storage.pooled(player.inventory, _chests_near(player.global_position)), stations_near(player.global_position), [Gear.best(player.inventory, "drill"), Gear.best(player.inventory, "weapon"), Gear.best(player.inventory, "suit"), Gear.best(player.inventory, "shield"), Gear.best(player.inventory, "ranged"), player.module], player.condition, player.levels)


## Make a worn tool whole at a fabricator for part of what it cost, drawing on chests in reach if need be.
## Raise a piece of gear a level at a fabricator, drawing on chests in reach if need be.
func _on_upgrade(id: String) -> void:
	if not stations_near(player.global_position).has(Gear.UPGRADE_STATION):
		hud.message("Upgrades need a %s in reach." % Gear.UPGRADE_STATION)
		return
	var to := Gear.level(player.levels, id) + 1
	if to > Gear.MAX_LEVEL:
		return
	var cost := cost_of(Gear.upgrade_cost(id, to))
	if not Inventory.can_afford(player.inventory, cost):
		if not _fetch_for(cost, _on_upgrade.bind(id)):
			hud.message("Upgrading the %s to level %d takes %s." % [Items.display_name(id), to, _items_text(cost)])
		return
	player.inventory = Inventory.pay(player.inventory, cost)
	player.levels = Gear.upgraded(player.levels, id)
	player.act("work")
	hud.message("The %s is now level %d." % [Items.display_name(id), to])
	audio.play("chime", player.global_position)
	_refresh_craft()


## Fit suit module `id` in the module slot (the one there comes out, staying in the pack); fitting the
## one already there takes it out.
func _on_fit(id: String) -> void:
	player.module = "" if player.module == id else id
	hud.message("%s %s." % [Items.display_name(id), "fitted" if player.module == id else "taken out"])
	audio.play("click", player.global_position + Vector3(0, 1.5, 0))
	_refresh_craft()


func _on_drink(id: String) -> void:
	var paid: Variant = Inventory.pay(player.inventory, {id: 1})
	if paid == null:
		return
	player.inventory = paid
	player.stims = Stims.drink(player.stims, id)
	player.act("drink")
	hud.message("%s: %d minutes." % [Items.display_name(id), ceili(float(Stims.DEFS[id].seconds) / 60.0)])
	audio.play("eat", player.global_position + Vector3(0, 1.5, 0), -3.0)
	_refresh_craft()


func _on_repair(id: String) -> void:
	if not stations_near(player.global_position).has(Gear.REPAIR_STATION):
		hud.message("Repairs need a %s in reach." % Gear.REPAIR_STATION)
		return
	var cost := cost_of(Gear.repair_cost(id))
	if not Inventory.can_afford(player.inventory, cost):
		if not _fetch_for(cost, _on_repair.bind(id)):
			hud.message("Repairing the %s takes %s." % [Items.display_name(id), _items_text(cost)])
		return
	player.inventory = Inventory.pay(player.inventory, cost)
	player.condition = Gear.repaired(player.condition, id)
	hud.message("The %s is as good as new." % Items.display_name(id))
	_refresh_craft()


func _on_craft(recipe: String) -> void:
	var gate := Milestones.recipe_tier_of(recipe)
	if gate > save.milestone:
		hud.message("Opens at milestone %d, %s (Milestone Terminal)." % [gate, Milestones.TIERS[gate - 1].name])
		audio.ui("ui_error")
		return
	var cost_scale := float(tune().costs)
	var after: Variant = Recipes.make(recipe, player.inventory, stations_near(player.global_position), cost_scale)
	if after == null:
		if Recipes.can_make(recipe, Storage.pooled(player.inventory, _chests_near(player.global_position)), stations_near(player.global_position), cost_scale):
			_fetch_for(cost_of(Recipes.DEFS[recipe].in), _on_craft.bind(recipe))
		else:
			audio.ui("ui_error")
		return
	player.inventory = after
	player.act("work")
	audio.ui("ui_craft")
	Journal.bump(save.stats, "crafted")
	var out: Dictionary = Recipes.DEFS[recipe].out
	hud.message("Made %s" % Items.display_name(out.keys()[0]))
	_refresh_craft()


## Chests within Storage.REACH of a point on every storey, nearest first: [[key, {item: n}], …].
func _chests_near(at: Vector3) -> Array:
	return Storage.near(factory, Vector2(at.x, at.z))


## When the pack can't pay `cost`, fetch the rest from chests in reach and call `then` once it is all in
## the pack. The world's authority owns what chests hold, so the items come back as changes: at once
## offline or hosting, after a round trip as a guest. False when pack and chests together fall short.
func _fetch_for(cost: Dictionary, then: Callable) -> bool:
	if _retrying:
		return false
	var plan: Variant = Storage.draw(cost, player.inventory, _chests_near(player.global_position))
	if plan == null or (plan as Dictionary).is_empty():
		return false
	_fetch_id += 1
	_fetch_owed = (plan as Dictionary).size()
	_after_fetch = then
	for key: String in plan:
		do_op({"op": "draw", "key": key, "items": plan[key], "fetch": _fetch_id})
	return true


## One chest has paid into the pack; once all have, do what the items were fetched for (just once: if a
## chest gave less than asked, the retry says what's short instead of fetching again).
func _fetched(id: int) -> void:
	if id != _fetch_id:
		return
	_fetch_owed -= 1
	if _fetch_owed > 0:
		return
	var then := _after_fetch
	_after_fetch = Callable()
	_retrying = true
	then.call()
	_retrying = false


## "12 Iron Ore, 4 Plate and 3 more" for messages and menus.
func _items_text(items: Dictionary) -> String:
	var parts := PackedStringArray()
	for id: String in items:
		if parts.size() == 4:
			return "%s and %d more" % [", ".join(parts), items.size() - 4]
		parts.append("%d %s" % [items[id], Items.display_name(id)])
	return ", ".join(parts)


## Set a station kit down in front of you, facing you.
func _on_place(kit: String) -> void:
	var paid: Variant = Inventory.pay(player.inventory, {kit: 1})
	if paid == null:
		return
	player.inventory = paid
	var ahead := Vector3(-sin(player.view_yaw), 0, -cos(player.view_yaw))
	var at := player.global_position + ahead * PLACE_DISTANCE
	do_op({"op": "station", "kind": Station.KINDS[kit], "x": at.x, "z": at.z, "yaw": player.view_yaw})
	hud.message("Placed the %s" % Station.KINDS[kit])
	_refresh_craft()


func _add_station(kind: String, at: Vector3, yaw: float) -> void:
	var st := Station.new(kind)
	st.position = Vector3(at.x, terrain_gen.height(at.x, at.z), at.z)
	st.rotation.y = yaw
	add_child(st)
	stations.append(st)


func _night() -> bool:
	var f := sky.day_fraction()
	return f < 0.23 or f > 0.77


func _update_creatures(delta: float) -> void:
	# A guest's creatures are the host's.
	if Net.is_guest():
		return
	_target_timer -= delta
	var retarget := _target_timer <= 0.0
	if retarget:
		_target_timer = 0.5
	for c: Creature in creatures.duplicate():
		if c != boss and _nearest_player(c.global_position).global_position.distance_to(c.global_position) > DESPAWN:
			# A thief gone from sight drops what it carried there: moved, never lost.
			_drop_carried(c)
			creatures.erase(c)
			c.queue_free()
		elif retarget:
			c.target = _nearest_player(c.global_position)
	# v12 T2: the list is only built when there's someone to send it to.
	if Net.role == Net.Role.HOST and not Net.others.is_empty():
		Net.send_creatures(delta, creatures.filter(func(c: Creature) -> bool: return is_instance_valid(c)).map(func(c: Creature) -> Array: return [c.cid, c.kind, c.global_position, c.rotation.y, int(c.state), c.hp]))
	_spawn_timer -= delta
	if _spawn_timer > 0.0 or player.dead or pod.breathable_at(player.global_position):
		return
	_spawn_timer = SPAWN_EVERY
	var living := creatures.filter(func(c: Creature) -> bool: return c.state != Creature.State.DEAD).size()
	# Bodies lie a while after a kill; they mustn't hold back the next spawn.
	if living >= _creature_cap():
		return
	var angle := _rng.randf() * TAU
	var r := _rng.randf_range(SPAWN_NEAR, SPAWN_FAR)
	var at := player.global_position + Vector3(cos(angle), 0, sin(angle)) * r
	if Vector2(at.x, at.z).length() > TerrainGen.RADIUS or terrain_gen.void_at(at.x, at.z):
		return
	var kinds := Creatures.for_region(terrain_gen.region(at.x, at.z), _night(), save.body)
	# Where the ground is alive and trees have come, grazers come with them.
	if Flora.layer_open("trees", planet) and Flora.life_at(at.x, at.z, _sources_cache, planet, _native) > 0.5 and _rng.randf() < 0.6:
		kinds = ["grazer"]
	var kind: String = kinds[_rng.randi() % kinds.size()]
	var room := _creature_cap() - living
	spawn_band(kind, at, mini(room, Creatures.band_size(kind, _night(), _rng.randf())))


## `count` of `kind` together around `at`: a pack or a herd that acts as one, or a lone creature.
func spawn_band(kind: String, at: Vector3, count: int) -> Array[Creature]:
	var out: Array[Creature] = []
	var band := CreatureBand.new() if count > 1 else null
	for i in count:
		var c := spawn_creature(kind, at + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)))
		c.band = band
		if band != null:
			band.members.append(c)
		out.append(c)
	return out


func spawn_creature(kind: String, at: Vector3) -> Creature:
	var c := Creature.new(kind, terrain_gen, player)
	# Life brings tougher fauna (bosses keep their own measure).
	if not c.def.get("boss", false):
		c.hp *= Hazards.fauna_scale(planet)
		c.max_hp = c.hp
	c.cid = _next_cid
	_next_cid += 1
	c.position = Vector3(at.x, terrain_gen.height(at.x, at.z), at.z)
	c.dust_color = _ground_dust()
	add_child(c)
	c.struck.connect(_on_creature_struck)
	c.telegraphed.connect(_on_telegraphed)
	c.surfacing.connect(_on_surfacing)
	c.sounded.connect(_on_creature_sounded)
	c.stole.connect(_on_creature_stole)
	c.died.connect(_on_creature_died.bind(c))
	# A corpse frees itself once it has fallen; it leaves the list with it.
	c.tree_exiting.connect(func() -> void: creatures.erase(c))
	creatures.append(c)
	return c


## Coming near a guarded point you haven't searched brings its guards out, once a visit: a cave's from its
## mouth, the rest from round about. The host's (or a lone player's) world decides; guests see them come.
func _rouse_guards() -> void:
	if Net.is_guest() or player.dead:
		return
	for id: String in points.built:
		if _guarded.has(id) or save.looted.has(id):
			continue
		var node: PointOfInterest = points.built[id]
		var p := points.near(node.global_position, 0.5)
		if not p.guarded or node.global_position.distance_to(player.global_position) > 45.0:
			continue
		_guarded[id] = true
		var kinds := Creatures.for_region(terrain_gen.region(p.x, p.z), _night(), save.body)
		if kinds.is_empty():
			continue
		var kind: String = kinds[_rng.randi() % kinds.size()]
		var out := node.global_basis.z * 4.0 if p.kind == "cave_mouth" else Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8))
		spawn_band(kind, node.global_position + out, Creatures.band_size(kind, _night(), _rng.randf()))


## Vault guards (Vaults guards) stand in their rooms while a player is down in the vault, and a cave's den
## (RegionFeatures den) while one is near its mouth or inside: each one not yet killed (save.looted) and not
## already standing. The host's (or a lone player's) world decides.
var _vault_guards := {}
## A cave's den wakes with a player this near its middle (m): at its mouth, or inside.
const DEN_WAKE := 26.0


func _rouse_vault_guards() -> void:
	if Net.is_guest():
		return
	var down: Array[Node3D] = [player]
	for id: int in _puppets:
		if (_puppets[id] as Node3D).visible:
			down.append(_puppets[id])
	for v: Dictionary in vaults:
		if not down.any(func(n: Node3D) -> bool: return Vaults.inside(v, n.global_position)):
			continue
		for g: Dictionary in v.guards:
			if save.looted.has(g.id) or is_instance_valid(_vault_guards.get(g.id)):
				continue
			var c := spawn_creature(g.kind, Vector3(g.x, 0, g.z))
			c.floor_y = float(v.floor)
			c.guard_id = g.id
			c.position.y = c.floor_y
			_vault_guards[g.id] = c
	for f: Dictionary in RegionFeatures.of(terrain_gen):
		if f.kind != "cave" or not down.any(func(n: Node3D) -> bool: return Vector2(n.global_position.x, n.global_position.z).distance_to(Vector2(f.x, f.z)) < DEN_WAKE):
			continue
		for g: Dictionary in f.den:
			if save.looted.has(g.id) or is_instance_valid(_vault_guards.get(g.id)):
				continue
			var c := spawn_creature(g.kind, Vector3(g.x, 0, g.z))
			c.guard_id = g.id
			_vault_guards[g.id] = c


## Where a creature at `at` stands if it's down in a vault (its floor), else NAN.
func _vault_floor(at: Vector3) -> float:
	for v: Dictionary in vaults:
		if Vaults.inside(v, at):
			return float(v.floor)
	return NAN


## The player (you, or another's pilot on this body) nearest a point.
func _nearest_player(at: Vector3) -> Node3D:
	var best: Node3D = player
	for id: int in _puppets:
		var r: Node3D = _puppets[id]
		if r.visible and r.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = r
	return best


func _on_creature_struck(c: Creature, damage: float) -> void:
	if c.target != player:
		# The blow is on another player: it's theirs to block or take.
		for id: int in _puppets:
			if _puppets[id] == c.target:
				Net.send_struck(id, c.cid, damage)
		return
	if player.dead:
		return
	_take_blow(c.cid, damage)


## A guest: a host creature's blow reached you.
func on_struck(cid: int, damage: float) -> void:
	if not player.dead:
		_take_blow(cid, damage)


func _take_blow(cid: int, damage: float) -> void:
	var c: Creature = _creature(cid)
	# In a sealed room, a blow from outside splashes on the wall or roof (v14 PT18).
	if Creatures.walled_off(base.breathable(player.global_position), c != null and base.breathable(c.global_position)):
		return
	# A creature gone before its blow lands still struck from in front of you.
	var outcome := player.receive_hit(damage, c.global_position if c != null else player.rig.front(), c.kind if c != null else "creature")
	if c != null and (outcome == VoidCombat.Outcome.HIT or outcome == VoidCombat.Outcome.GUARD_BREAK):
		var to := c.global_position - player.global_position
		hud.hit_from(wrapf(atan2(to.x, -to.z) + player.view_yaw, -PI, PI))
	audio.play("hurt" if outcome == VoidCombat.Outcome.HIT or outcome == VoidCombat.Outcome.GUARD_BREAK else "hit_rock", player.global_position + Vector3(0, 1.4, 0), -2.0)
	if outcome == VoidCombat.Outcome.PARRIED:
		hit_stop(VoidCombat.PARRY_STOP)
		do_op({"op": "stun", "cid": cid})
		hud.message("Parried!")
		if c != null:
			# The strike rings off the drill between you: sparks thrown back at it.
			var toward := (c.global_position - player.global_position) * Vector3(1, 0, 1)
			Effects.sparks(self, player.global_position + Vector3(0, 1.2, 0) + toward.normalized() * 0.6, -toward)
	elif outcome == VoidCombat.Outcome.BLOCKED and c != null:
		var toward := (c.global_position - player.global_position) * Vector3(1, 0, 1)
		Effects.sparks(self, player.global_position + Vector3(0, 1.2, 0) + toward.normalized() * 0.5, -toward)
	elif outcome == VoidCombat.Outcome.GUARD_BREAK:
		hud.message("Guard broken!")


## A creature by number: the host's own, or a guest's copy.
func _creature(cid: int) -> Creature:
	for c in creatures:
		if is_instance_valid(c) and c.cid == cid:
			return c
	return remote_creatures.get(cid)


## A guest: the host's creatures, as they are now; copies come and go with them.
func apply_creatures(list: Array) -> void:
	var seen := {}
	for row: Array in list:
		var cid: int = row[0]
		var kind: String = row[1]
		if not Creatures.DEFS.has(kind):
			continue
		seen[cid] = true
		var c: Creature = remote_creatures.get(cid)
		if c == null:
			c = Creature.new(kind, terrain_gen, player)
			c.cid = cid
			c.puppet = true
			c.dust_color = _ground_dust()
			c.telegraphed.connect(_on_telegraphed)
			c.surfacing.connect(_on_surfacing)
			c.sounded.connect(_on_creature_sounded)
			c.position = row[2]
			c.floor_y = _vault_floor(row[2])
			add_child(c)
			remote_creatures[cid] = c
		c.follow_host(row[2], float(row[3]), int(row[4]), float(row[5]), get_process_delta_time())
	for cid: int in remote_creatures.keys():
		if not seen.has(cid):
			(remote_creatures[cid] as Node).queue_free()
			remote_creatures.erase(cid)
	# A boss among them shows its bar here too.
	var shown := false
	for c: Creature in remote_creatures.values():
		if c.def.get("boss", false) and c.state != Creature.State.DEAD and _in_arena(c):
			# Its phase from its health, as the host's bar shows it (v12 T5).
			var label: String = c.def.name
			if Bosses.FIGHTS.has(c.kind) and Bosses.phase_count(c.kind) > 1:
				label = "%s  ·  %s" % [c.def.name, ["I", "II", "III", "IV"][mini(Bosses.phase(c.kind, c.hp / maxf(float(c.def.hp), 1.0)), 3)]]
			hud.show_boss(label, c.hp, c.def.hp)
			shown = true
	if not shown:
		hud.show_boss("", 0, 1)


## The colour of the dust this body's ground throws up.
func _ground_dust() -> Color:
	return (SolarSystem.BODIES[save.body].palette as Color) * Color(0.82, 0.76, 0.68)


func _on_creature_died(kind: String, at: Vector3, c: Creature) -> void:
	# It goes down in a puff of the ground's dust, a last gout of its blood, and a pool spreading under it;
	# your own kill thumps and slows the world a beat, so you see it fall.
	var def: Dictionary = Creatures.DEFS[kind]
	var me := multiplayer.get_unique_id()
	if c.last_hit_by == 0 or c.last_hit_by == me:
		audio.play("kill", at + Vector3(0, 0.5, 0))
		_slow_beat()
	# v14 Q3: the kill counts in the journal of everyone who struck it; only this copy dies, so the others
	# are told.
	var credited := Journal.credited(c.struck_by.keys(), c.last_hit_by, me)
	if credited.has(me):
		Journal.kill(save.stats, kind, Bosses.DEFS.has(kind))
	credited.erase(me)
	if Net.role == Net.Role.HOST and not credited.is_empty():
		Net.broadcast_op({"op": "kill_credit", "kind": kind, "peers": credited})
	Effects.dust(self, at + Vector3(0, 0.2, 0), _ground_dust(), 1.6 * float(def.size))
	Effects.wound(self, at + Vector3(0, 0.5 * float(def.size), 0), Vector3.UP, def.blood, def.get("glow", false), 20)
	splats.splat(Vector3(at.x, c.ground_at(at.x, at.z), at.z), def.blood, 1.8 * float(def.size), _rng.randf() * TAU)
	# Its last breath leaves it in motes of its blood's colour; a big body lands with a ring of dust.
	Effects.motes(self, at + Vector3(0, 0.6 * float(def.size), 0), def.blood, roundi(10 * float(def.size)))
	if float(def.size) >= 1.6:
		Effects.shockwave(self, Vector3(at.x, c.ground_at(at.x, at.z), at.z), _ground_dust().lightened(0.2), 2.5 * float(def.size))
		player.shake(clampf(0.5 - player.global_position.distance_to(at) / 40.0, 0.0, 0.5))
	if def.has("burst"):
		_burst(at, def)
	_drop_carried(c)
	if c.guard_id != "":
		# A vault guard or a cave's den creature killed stays dead.
		var slain := {"op": "slay_guard", "id": c.guard_id}
		apply_op(slain)
		Net.broadcast_op(slain)
	if Bosses.DEFS.has(kind):
		var beaten := {"op": "defeated", "boss": kind, "by": multiplayer.get_unique_id()}
		apply_op(beaten)
		Net.broadcast_op(beaten)
	# The kill's loot goes to whoever struck last: here, or a guest.
	if Net.role == Net.Role.HOST and c.last_hit_by != 0 and c.last_hit_by != multiplayer.get_unique_id():
		Net.broadcast_op({"op": "loot", "kind": kind, "by": c.last_hit_by})
		return
	_loot(kind)


## A thief reached a dropped pack (anyone's): it takes the biggest stack and runs.
func _on_creature_stole(c: Creature, cache: Node3D) -> void:
	var pack := cache as Cache
	if pack == null or not caches.has(pack):
		return
	var took := Creatures.steal(pack.items)
	if took.is_empty():
		return
	do_op({"op": "pack_steal", "pid": pack.pid, "items": took, "thief": c.kind})
	c.carried = took
	c.carried_owner = pack.owner_key


## What a thief carried falls where it is, as a dropped pack with its beacon, still its owner's.
func _drop_carried(c: Creature) -> void:
	if not c.carried.is_empty():
		do_op({"op": "pack_drop", "x": c.global_position.x, "z": c.global_position.z, "items": c.carried, "owner": c.carried_owner})
		c.carried = {}


## A bursting kind dies in a cloud of its spores: everyone near is hurt, less the further off, and
## a boost dodge in time skids clear.
func _burst(at: Vector3, def: Dictionary) -> void:
	var b: Dictionary = def.burst
	Effects.wound(self, at + Vector3(0, 0.8, 0), Vector3.UP, def.blood, true, 60)
	Effects.dust(self, at + Vector3(0, 0.5, 0), def.blood, float(b.radius))
	audio.play("hiss", at + Vector3(0, 0.5, 0), 3.0)
	var d := player.global_position.distance_to(at)
	if d < float(b.radius) and not player.dead:
		player.receive_hit(float(b.damage) * (1.0 - 0.5 * d / float(b.radius)), at, def.name)


func _loot(kind: String) -> void:
	var got := Creatures.roll_drops(kind, _rng)
	var parts: PackedStringArray = ["%s slain" % Creatures.DEFS[kind].name]
	for item: String in got:
		player.inventory = Inventory.add(player.inventory, item, int(got[item]))
		parts.append("+%d %s" % [got[item], Items.display_name(item)])
	hud.message(", ".join(parts))


## You fell. The pilot collapses. How much it costs depends on the world's Hardship:
## - Frontier and Ironman: everything but your gear stays where you fell, in a cache with a beacon, and
##   you wake at the pod weakened (Trauma).
## - Ironman: if your last pack still lies out there, the planet keeps it.
## - Pioneer: you keep everything and wake whole.
func _on_player_died() -> void:
	if player.piloting != null:
		do_op({"op": "unboard", "sid": player.piloting.sid})
	var mode: Dictionary = Hardship.MODES[save.difficulty]
	Journal.bump(save.stats, "deaths")
	Journal.bump(save.stats, "deaths:" + save.body)
	player.rig.collapse()
	player._moved("fall", 0, Vector3.ZERO)
	var told := "You fell."
	if tune().drops:
		# Ironman: the drop takes your earlier pack with it (only yours, in co-op).
		var replace: bool = mode.takes_old_pack and caches.any(_is_mine)
		if replace:
			told += " The planet took the pack you left before."
		var dropped := {}
		var kept := {}
		for id: String in player.inventory:
			if Gear.is_gear(id):
				kept[id] = player.inventory[id]
			else:
				dropped[id] = player.inventory[id]
		# Lost to the void, the pack stays where you last stood, not in the dark below.
		var at := _last_footing if player.hurt_by == "void" else player.global_position
		if not dropped.is_empty() or replace:
			do_op({"op": "pack_drop", "x": at.x, "z": at.z, "items": dropped, "replace": replace})
		if not dropped.is_empty():
			told += " Your pack waits where you dropped."
		player.inventory = kept
	player.trauma = Hardship.after_death(player.trauma, save.difficulty)
	hud.message(told)
	if player.hurt_by == "":
		push_error("the pilot died with nothing recorded as hurting it; set hurt_by where the damage is dealt")
	else:
		hud.tip(Hints.death(player.hurt_by, save.body))
	player.hurt_by = ""
	await get_tree().create_timer(2.5).timeout
	var bay := _medical_bay()
	if _bed_ok():
		var at := (base.get("_nodes")[save.bed] as Node3D).global_position
		player.global_position = at + Vector3(0, 0.7, 0)
	elif bay != null:
		# A medical bay aboard a ship brings you round beside it.
		var beside := bay.global_position + bay.global_basis.x * (bay.ship.exit_x() + 0.5)
		player.global_position = Vector3(beside.x, maxf(beside.y, terrain_gen.height(beside.x, beside.z) + 0.2), beside.z)
	else:
		var home := pod.global_position + Vector3(4, 0, 4)
		player.global_position = Vector3(home.x, terrain_gen.height(home.x, home.z) + 0.2, home.z)
	player.velocity = Vector3.ZERO
	player.vitals = Vitals.new()
	player.set_lamp(false)
	player.dead = false
	player.rig.rise()
	player._moved("rise", 0, Vector3.ZERO)
	if int(player.trauma.stacks) > 0:
		hud.message("You wake weakened (Trauma ×%d) — %d minutes to shake it off." % [player.trauma.stacks, ceili(float(player.trauma.left) / 60.0)])


var _resting := 0.0
## This world's own growth (SolarSystem.native_life).
var _native := 0.0
var _crop_clock := 0.0


## Crops grow on sky time; their look catches up once a second.
func _update_crops(delta: float) -> void:
	_crop_clock -= delta
	if _crop_clock <= 0.0:
		_crop_clock = 1.0
		base.show_growth(sky.time)


## Awake in a comfortable room with air for a while, you become Rested (see Rest).
func _update_comfort(delta: float) -> void:
	var level := Rest.comfort(base.room_kinds(player.global_position)) if base.breathable(player.global_position) and room_air > 0.0 else 0
	if level < Rest.REST_COMFORT:
		_resting = 0.0
		return
	_resting += delta
	if _resting >= Rest.REST_SECONDS and player.rested < Rest.rested_for(level) - Rest.REST_SECONDS:
		if player.rested <= 0.0:
			hud.message("Rested (comfort %d)." % level)
		_rest(level)


func _rest(level: int) -> void:
	player.rested = Rest.rested_for(level)
	player.rested_comfort = level


## E on a planter: harvest it when ripe, say how long when growing, or offer the seeds you carry.
func _use_planter(key: String) -> void:
	var p: Dictionary = base.pieces[key]
	if p.has("crop"):
		if Farm.ripe(p.crop, p.since, sky.time, p.kind):
			player.act("kneel", (base.get("_nodes")[key] as Node3D).global_position)
			do_op({"op": "harvest", "key": key})
		else:
			var left := Farm.grow_time(p.crop, p.kind) * (1.0 - Farm.growth(p.crop, p.since, sky.time, p.kind))
			hud.message("%s growing: ripe in %d minutes." % [Items.display_name(p.crop), ceili(left / 60.0)])
		return
	if not base.breathable((base.get("_nodes")[key] as Node3D).global_position + Vector3(0, 1, 0)):
		hud.message("Plants need air: set the %s in a room with an oxygen generator." % VoidBuild.PIECES[p.kind].name.to_lower())
		return
	var seeds := []
	for id: String in player.inventory:
		if Farm.crop_of(id) != "":
			seeds.append(["%s (%d)" % [Items.display_name(id), player.inventory[id]], "plant:" + id, false])
	if seeds.is_empty():
		hud.message("You carry no seeds. Supply caches and probes hold some.")
		return
	_choice_key = key
	choices.open(VoidBuild.PIECES[p.kind].name, [["Plant", seeds]])


## Where a sitter's body goes (in a chair's own frame) so the hips sit on the cushion, raised by its height
## over the engine's 0.45 m seat, and where a sleeper's goes so the hips lie mid-mattress with the head
## on the pillow (the bed's -z).
const CHAIR_SEAT := Vector3(0, 0.08, 0.02)
const BED_HIPS := Vector3(0, 0.06, 0.1)


## E on a chair: sit down on it, facing the way it faces, until you move.
func _use_chair(key: String) -> void:
	var chair := base.get("_nodes")[key] as Node3D
	player.settle("sit", chair.to_global(CHAIR_SEAT), chair.global_rotation.y)


## E on the v11 furniture round's pieces: the map table opens the explored map; the gear rack shows how
## worn the gear you carry is; the cases and the tank say what they hold. False for anything else.
func _use_furniture(key: String) -> bool:
	match String(base.pieces[key].kind):
		"map_table":
			world_map.open(explored, _map_markers(), _last_colour_spots, Breath.world_colour(planet))
		"gear_rack":
			var lines := PackedStringArray()
			for slot: String in ["drill", "weapon", "ranged", "shield", "suit"]:
				var id := Gear.best(player.inventory, slot)
				if id != "":
					lines.append("%s %d%%" % [Items.display_name(id), roundi(100.0 * Gear.condition(player.condition, id)) if Gear.wears(id) else 100])
			hud.message("On the rack: " + (", ".join(lines) if not lines.is_empty() else "nothing you carry."))
		"trophy_mount":
			hud.message("A crawler, mounted. It still looks hungry.")
		"relic_display":
			hud.message("A Holder relic under glass. Its markings shift when you look away.")
		"aquarium":
			hud.message("Lake fish circle the tank.")
		_:
			return false
	return true


## Whether the bed you claimed on this world still stands.
## The nearest ship on this world with a medical bay aboard, or null.
func _medical_bay() -> ShipBody:
	var best: ShipBody = null
	for sb: ShipBody in ships:
		if is_instance_valid(sb) and sb.ship.has("medical_bay") and (best == null or sb.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
			best = sb
	return best


func _bed_ok() -> bool:
	return save.bed != "" and base.pieces.has(save.bed) and base.pieces[save.bed].kind == "bed"


## E on a bed: wake here after a fall, and at night in a room with air, sleep until morning.
func _use_bed(key: String) -> void:
	save.bed = key
	var at := (base.get("_nodes")[key] as Node3D).global_position + Vector3(0, 1.0, 0)
	# shortcut: in co-op nobody sleeps, since every player would have to agree; add a vote if it's wanted.
	if Net.role != Net.Role.OFFLINE:
		hud.message("You'll wake at this bed. Sleeping through the night is for solo worlds.")
	elif not Rest.can_sleep(sky.time, save.body, sky.heat):
		hud.message("You'll wake at this bed. You can sleep here once it's dark.")
	elif not base.breathable(at) or room_air <= 0.0:
		hud.message("You'll wake at this bed, but you can't sleep in a room without air.")
	else:
		_sleep()


## Sleep until morning: the base and the planet run on through the hours slept, as after time away.
func _sleep() -> void:
	var hours := Rest.wake_at(sky.time, save.body, sky.heat) - sky.time
	pass_time(hours)
	player.vitals.heat = Cold.MAX
	player.vitals.stamina = player.vitals.max_stamina
	_rest(Rest.comfort(base.room_kinds((base.get("_nodes")[save.bed] as Node3D).global_position + Vector3(0, 1, 0))))
	hud.message("You sleep until morning, rested (comfort %d). Move to get up." % player.rested_comfort)
	var bed := base.get("_nodes")[save.bed] as Node3D
	player.settle("lie", bed.to_global(BED_HIPS), bed.global_rotation.y)
	audio.play("chime", player.global_position)
	_morning()


## v13 Z4: the morning shows the colour gained since the last one: a card, and every air spot blooms again.
func _morning() -> void:
	var share := Breath.colour_share(_last_colour_spots, Breath.world_colour(planet), TerrainGen.RADIUS)
	hud.tip(Daily.morning_text(SolarSystem.BODIES[save.body].name, Daily.day(sky.time), share, Daily.last_dawn(save.stats, save.body)))
	Daily.keep_dawn(save.stats, save.body, share)
	for k: String in _air_alive:
		_air_alive[k] = _clock
	audio.play("bloom", player.global_position + Vector3(0, 2.0, 0), -3.0)
	mornings += 1


## Where you last stood on a shard, for a pack lost to the void.
var _last_footing := Vector3.ZERO


## Put a dropped pack in this copy of the world: with id `pid` (one of the host's), or the next id.
func _add_cache(at: Vector3, items: Dictionary, pid: int = 0, owner_key: int = 0) -> void:
	if pid == 0:
		pid = _next_pid
	_next_pid = maxi(_next_pid, pid + 1)
	var c := Cache.new(items, pid, owner_key)
	c.position = Vector3(at.x, terrain_gen.height(at.x, at.z), at.z)
	add_child(c)
	caches.append(c)


## The dropped pack with id `pid`, or null.
func _pack(pid: int) -> Cache:
	for c in caches:
		if c.pid == pid:
			return c
	return null


## Take a dropped pack out of this copy of the world.
func _remove_cache(c: Cache) -> void:
	caches.erase(c)
	c.queue_free()


## Whether a dropped pack is this player's (or nobody's in particular).
## v13 Z5: your own pack taken back: a small victory, with the chord and a glint, and counted.
func _recovered(items: Dictionary) -> void:
	var n := 0
	for id: String in items:
		n += int(items[id])
	hud.message("Recovered your pack: all %d things back." % n if n > 0 else "Recovered your pack.")
	audio.play("bloom", player.global_position + Vector3(0, 1.5, 0), -2.0)
	Effects.glint(self, player.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.6, 0.2))
	Journal.bump(save.stats, "recovered")
	recoveries += 1


func _is_mine(c: Cache) -> bool:
	return c.owner_key == 0 or c.owner_key == Net.my_key()


## Walking up to a dropped pack (anyone's) takes it, through the world's authority.
func _collect_caches() -> void:
	if player.dead:
		return
	for c: Cache in caches.duplicate():
		if c.global_position.distance_to(player.global_position) < Cache.PICKUP_RADIUS and Time.get_ticks_msec() - c.asked > 2000:
			c.asked = Time.get_ticks_msec()
			do_op({"op": "pack_take", "pid": c.pid})
			player.act("pickup")


## A creature winds up a strike: it hisses, and the first one aimed at you in a session says how to get
## out of the way.
func _on_telegraphed(c: Creature) -> void:
	audio.play(Creatures.windup_sound(c.kind), c.global_position + Vector3(0, 0.6, 0), -2.0)
	if c.global_position.distance_to(player.global_position) < 12.0:
		_hint("dodge")


## The first time a ship you fly or stand by has machines at work short of power, say what to build.
func _hint_ship_power() -> void:
	if save.told.has("ship_power"):
		return
	for sb in ships:
		if is_instance_valid(sb) and sb.power_share < 1.0 and (sb == player.piloting or sb.global_position.distance_to(player.global_position) < SHIP_POWER_HINT_REACH) and sb.ship.machines_working(sb.pilot_peer != 0 or sb == player.piloting, Ship.refinable(sb.hold) != "", Ship.next_assembly(sb.hold, sb.assembly) != ""):
			_hint("ship_power")
			return


## Explain rule `id` (see Hints) the first time it matters for your character; once told, never again,
## in any world or after a reload.
func _hint(id: String) -> void:
	var text := Hints.tell(save.told, id)
	if text == "":
		return
	save.told.append(id)
	hud.tip(text)


func _on_surfacing(c: Creature) -> void:
	audio.play("rumble", c.global_position, 2.0)


## A creature's own sound (a glob thrown or landing, a dive): heard where it happens.
func _on_creature_sounded(sound: String, at: Vector3) -> void:
	audio.play(sound, at, -3.0)


## Lock onto the creature nearest where you look, or let go of the one you're locked on.
func toggle_lock() -> void:
	if player.lock_target != null:
		player.lock_target = null
		return
	var alive: Array[Creature] = []
	for c: Creature in creatures + remote_creatures.values():
		if is_instance_valid(c) and c.state != Creature.State.DEAD:
			alive.append(c)
	var pick := VoidCombat.lock_pick(player.global_position, -player.camera.global_basis.z, alive.map(func(c: Creature) -> Vector3: return c.global_position))
	if pick < 0:
		hud.message("Nothing to lock onto in front of you.")
		return
	player.lock_target = alive[pick]


## Freeze the world for `seconds` of real time so a blow lands with weight. Overlapping stops don't stack.
func hit_stop(seconds: float) -> void:
	if Engine.time_scale < 1.0 or not flashes_on:
		return
	Engine.time_scale = 0.05
	await _real_seconds(seconds)
	Engine.time_scale = 1.0


## A kill's beat: the world slowed to KILL_SLOW for KILL_SLOW_S real seconds (a hit stop wins if one runs).
func _slow_beat() -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = VoidCombat.KILL_SLOW
	await _real_seconds(VoidCombat.KILL_SLOW_S)
	Engine.time_scale = 1.0


## Waits `seconds` of wall-clock time. A SceneTreeTimer counts whole frame deltas, so after a slow frame
## it can end most of a frame early, too coarse for a stop a tenth of a second long.
func _real_seconds(seconds: float) -> void:
	var end := Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


## The boost fires from the pack: a flame and a whoosh behind, dust kicked up at the feet.
func _on_dodged() -> void:
	var back := player.global_position + Vector3(0, 1.3, 0) - player.rig.global_basis.z * 0.35
	Effects.flash(self, back, Color(1.0, 0.6, 0.25))
	Effects.burst(self, back, Color(1.0, 0.7, 0.35), 10)
	Effects.dust(self, player.global_position + Vector3(0, 0.1, 0), (SolarSystem.BODIES[save.body].palette as Color) * Color(0.82, 0.76, 0.68), 1.2)
	audio.play("boost", back, -4.0)


## The jump jet burns from the pack while it fires: down for the one-shot boost, back against the way you
## look while zero-g thrust is held.
func _update_jet() -> void:
	if _jet == null:
		_jet = Effects.flame()
		add_child(_jet)
	var on := player.jet_flame > 0.0 and not player.dead
	Effects.burn(_jet, on)
	if on:
		_place_jet(_jet, player.rig, player.camera.global_basis.z if player.floating else Vector3.DOWN)


## A jump jet's flame on `rig`'s pack, burning along `dir`.
func _place_jet(flame: Node3D, rig: Node3D, dir: Vector3) -> void:
	flame.global_position = rig.global_position + Vector3(0, 1.1, 0) - rig.global_basis.z * 0.35
	Effects.aim_flame(flame, dir, Time.get_ticks_msec() / 1000.0)


## A cracked suit hisses and trails vapour from the pack while there's no air outside to hold it in.
func _update_leak(delta: float) -> void:
	var leaking := player.vitals.breach > 0 and not player.breathable and not player.dead
	if _vapour == null:
		_vapour = Effects.vapour()
		player.rig.add_child(_vapour)
		_vapour.position = Vector3(0, 1.35, -0.3)
	_vapour.emitting = leaking
	# More cracks, a harder jet.
	_vapour.initial_velocity_max = 1.6 + 1.0 * player.vitals.breach
	_hiss_left -= delta
	if leaking and _hiss_left <= 0.0:
		_hiss_left = 1.6 / player.vitals.breach
		audio.play("hiss", player.global_position + Vector3(0, 1.4, 0), -12.0)


## The suit beeps as the air runs low, quicker the less is left.
func _update_air_alarm(delta: float) -> void:
	var every := Vitals.beep_every(player.vitals.air_seconds(player.breathable or player.refill, player.sprinting))
	if every == INF or player.dead:
		_beep_left = 0.0
		return
	_hint("air")
	_beep_left -= delta
	if _beep_left <= 0.0:
		_beep_left = every
		audio.play("alarm_air", player.global_position + Vector3(0, 1.6, 0), -8.0)


## The suit chimes low as the cold gets in, quicker the less warmth is left.
func _update_cold_alarm(delta: float) -> void:
	var every := Vitals.beep_every(Cold.seconds_left(player.vitals.heat, player.chill, player.warm, player.ease))
	if every == INF or player.dead:
		_cold_beep_left = 0.0
		return
	_cold_beep_left -= delta
	if _cold_beep_left <= 0.0:
		_cold_beep_left = every * 1.5
		audio.play("alarm_cold", player.global_position + Vector3(0, 1.6, 0), -8.0)


## Seconds the pilot has been out of air on this trip (v13 W1).
var _outside_for := 0.0
## v13 Z2: this trip's lowest share of the suit's air, the seconds left then, and the farthest it went from
## the pod; a fall on the way voids it. `close_calls` counts the calls made this session, for the checks.
var _trip_low := 1.0
var _trip_air := INF
var _trip_far := 0.0
var _trip_void := false
var close_calls := 0
## v13 Z3: this trip's rare find, if one was rolled (gone back in air), and how many were taken this session.
var _find: GlintFind = null
var finds := 0
## v13 Z4: mornings woken to this session, for the checks.
var mornings := 0
## v13 Z5: your own packs taken back this session, for the checks.
var recoveries := 0


## The suit's breathing: slow and quiet at rest, faster and louder running, sprinting or spent, and as the
## air runs down (Breath.fear), a heartbeat under it; back in air after a trip out, a long exhale (v13 W1).
func _update_breath() -> void:
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.5
	var spent := 1.0 - player.vitals.stamina / player.vitals.max_stamina
	var effort := 0.0 if player.dead else clampf((1.0 if player.sprinting else 0.35 if moving else 0.0) + spent * 0.8, 0.0, 1.0)
	var outside := not (player.breathable or player.refill)
	var fright := 0.0 if player.dead or not outside else Breath.fear(player.vitals.air_seconds(false, player.sprinting))
	var quiet := player.dead or player.piloting != null
	audio.loop_rate("breath", Breath.breath_rate(effort, fright))
	audio.loop_level("breath", 0.0 if quiet else Breath.breath_level(effort, fright))
	audio.loop_rate("heartbeat", Breath.heart_rate(fright))
	audio.loop_level("heartbeat", 0.0 if quiet else Breath.heart_level(fright))
	if outside:
		if _outside_for == 0.0 and not player.dead:
			_roll_find()
		_outside_for += get_process_delta_time()
		var share := player.vitals.oxygen / maxf(player.vitals.max_oxygen, 0.001)
		if share < _trip_low:
			_trip_low = share
			_trip_air = player.vitals.air_seconds(false, false)
		_trip_far = maxf(_trip_far, Vector2(player.global_position.x - pod.global_position.x, player.global_position.z - pod.global_position.z).length())
		_trip_void = _trip_void or player.dead
		return
	if Breath.relief(_outside_for) and not player.dead:
		audio.play("exhale", player.global_position + Vector3(0, 1.5, 0), -2.0)
		audio.play("hiss", player.global_position + Vector3(0, 1.4, 0), -10.0)
	# v13 Z2: back in air with almost none left: a story, told now and kept in the journal.
	if _outside_for > 0.0 and not player.dead and not _trip_void and Journal.close_call(_trip_low):
		Journal.record_call(save.stats, save.body, _trip_far, _trip_air)
		hud.message("%s." % Journal.call_line(_trip_air))
		close_calls += 1
	_outside_for = 0.0
	_trip_low = 1.0
	_trip_air = INF
	_trip_far = 0.0
	_trip_void = false
	if _find != null:
		_find.queue_free()
		_find = null


## v13 Z3: stepping out of the air, a find might be rolled; it glows somewhere ahead of where you set off.
## Trips and dry trips are counted in the character's stats, so the chance grows across sessions too.
func _roll_find() -> void:
	var trip := int(save.stats.get("trips", 0.0))
	var dry := int(save.stats.get("dry_trips", 0.0))
	Journal.bump(save.stats, "trips")
	var found := Finds.roll(save.world_seed, trip, dry)
	if found.is_empty():
		Journal.bump(save.stats, "dry_trips")
		return
	save.stats["dry_trips"] = 0.0
	var heading := -player.camera.global_basis.z
	var at := Finds.place(Vector2(player.global_position.x, player.global_position.z), Vector2(heading.x, heading.z), found)
	_place_find(found.kind, at)


func _place_find(kind: String, at: Vector2) -> void:
	if _find != null:
		_find.queue_free()
	_find = GlintFind.new(kind)
	_find.position = Vector3(at.x, terrain_gen.height(at.x, at.y), at.y)
	add_child(_find)


## E by this trip's find: it is yours, a rare thing in the pack and a line in the journal's numbers.
func _take_find() -> bool:
	if _find == null or _find.global_position.distance_to(player.global_position) > Finds.REACH + 1.0:
		return false
	var got := Finds.loot(_find.kind, hash([save.world_seed, int(save.stats.get("trips", 0.0))]))
	var said: PackedStringArray = []
	for item: String in got:
		player.inventory = Inventory.add(player.inventory, item, int(got[item]))
		said.append("%d %s" % [got[item], Items.display_name(item)])
	hud.message("A rare find: %s. %s." % [Finds.KINDS[_find.kind][1], ", ".join(said)])
	Effects.glint(self, _find.global_position + Vector3(0, 0.8, 0), Finds.KINDS[_find.kind][3])
	audio.play("bloom", _find.global_position + Vector3(0, 1.0, 0), -2.0)
	player.act("pickup")
	Journal.bump(save.stats, "finds")
	finds += 1
	_find.queue_free()
	_find = null
	return true


## Poses for the capture tool's named shots.
func _pose_for_shot(shot: String) -> void:
	# A posed planet isn't reached by play: no stage moment for it (v13 X2).
	_stage_seen = Terraform.STAGES.size()
	Shots.pose(self, shot)
	Shots.catch_up_view(self)
	_stage_seen = -1


static func _save_path_arg() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save-file="):
			return arg.trim_prefix("--save-file=")
	return SAVE_PATH
