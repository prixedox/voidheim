## The capture shots (tools/capture.gd): each poses Main's world for one named screenshot (time of day,
## view, what stands in frame). Moved out of Main, which keeps _pose_for_shot as the signal's target.
## Static, on the running Main.
class_name Shots
extends RefCounted



## How far the follow camera may lag the pilot after a pose before it is snapped onto it (m).
const CAMERA_SNAP := 0.5


## v14 V2: a pose that set the pilot far off (the boss shots, 400 m from the pod) leaves the follow camera
## where it was, and the capture is taken before the camera's next frame: it would show the old spot. The
## view jumps to the pilot as the camera does itself for a teleport (FollowCamera.SNAP_DISTANCE).
static func catch_up_view(main: Main) -> void:
	var p := main.player
	if p.piloting != null:
		return
	# v14 S3: any move a pose makes, not only a teleport's (FollowCamera.SNAP_DISTANCE, 10 m): the shot is taken
	# a couple of frames after its pose, so a camera easing after a pilot set 6 m off (sitting, lying,
	# kneeling) still looked past the furniture from where the pilot had stood.
	if p.view.global_position.distance_to(p.global_position + Vector3.UP * p.view.target_height) > CAMERA_SNAP:
		p.view.follow(p)


## v14 V3: frames a shot runs after its pose before it is taken (tools/capture.gd, at least --capture-settle):
## what moves into place (a clip into its peak, a ship's flames up, a door open, a card slid in) is still
## at its start on the pose's own frame.
const SETTLE := {"eat": 90, "drink": 90, "liftoff": 20, "airlock_open": 90, "tutorial": 60, "tutorial_room": 60, "storm": 20, "ashfall": 20,
	"snow": 20, "meteors": 20, "boss": 20,
	"opening": 270,
	# v14 S3: rain falling and its rings spreading, not their first drops.
	"rain": 60, "rain_later": 60, "puddles": 60,
	# v14 S3: the pilot settled into its rest (the rig blends into it), not still standing on the bed.
	"sitting": 60, "lying": 60, "kneeling": 60,
	# v14 T1: the effects a few frames in, before the quick ones die.
	"fx_board": 4, "fx_board_night": 4, "coop_jet": 10,
	# v14 U1: the soft ones a third of a second in.
	"fx_soft": 20, "fx_soft_night": 20}


## Poses for the capture tool's named shots.
static func pose(main: Main, shot: String) -> void:
	# Shots run in a batch on one Main: a panel a shot opened (crafting's) must not hang over the next one.
	if shot != "crafting" and main.craft.visible:
		main.craft.toggle()
	# v14 S1: nor a story scene (the opening, an arrival, the ending), which held its camera and bars over
	# every shot after it.
	for s: Node in main.get_children():
		if s is StoryScene:
			(s as StoryScene).drop()
	# v14 Q2: nor the pause menu, which hung over the opening and the ending taken after it.
	if shot != "pause" and main.pause.visible:
		main.pause.toggle()
	# v14 S1: nor the journal, the world map or the trade panel; a shot that wants one opens it again.
	if main.journal.visible:
		main.toggle_journal()
	if main.world_map.visible:
		main.world_map.close()
	if main.trade.visible:
		main.trade.visible = false
	if main.system_map.visible:
		main.system_map.close()
	if shot.begins_with("card_"):
		_card(main, shot.trim_prefix("card_"))
		return
	# v14 X1: the store's shots show the world, not the HUD.
	if OS.get_cmdline_user_args().has("--capture-clean"):
		main.hud.visible = false
	match shot:
		"opening":
			# v12: the opening, held with the pod most of the way down in flames over the plain at morning.
			StoryScene.play_opening(main, true)
		"arrival":
			# v14 N3: a first landing away from Outhold, the camera coming down over the pilot with the world
			# named; capture it on another world with --capture-body=cinder.
			StoryScene.play_arrival(main, true)
		"beacon_ending":
			# v12: the ending, the camera out round the lit Beacon at dusk, the bars and its first line.
			main._pose_for_shot("beacon")
			StoryScene.play_ending(main, true)
		"pause":
			# v12: Esc in game, the settings page open at the right.
			main.pause.show_hardship(main.save.difficulty, main.save.tuning)
			main.pause.toggle()
			main.pause.show_page("settings")
		"tutorial", "tutorial_room":
			# v12 T1: the tutorial on its smelter step, a fabricator set down 6 m ahead by day with the key
			# badge floating over it, the card at the bottom right; tutorial_room (v14 PT7) one step on, the
			# room's card, its longest.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			main._tut_posed = true
			main.tutorial_on = true
			main.save.told = PackedStringArray(["tut_crash", "tut_look", "tut_move", "tut_drill", "tut_canister", "tut_fabricator"])
			if shot == "tutorial_room":
				main.save.told.append("tut_smelter")
			main._add_station("fabricator", main.player.global_position + Vector3(0, 0, -6), 0.0)
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.15
		"journal_stages":
			# v13 X2: the journal's Logs page with the planet's changes, three stages in.
			for st: String in ["haze", "blue_sky", "thaw"]:
				main.save.logs.append(StageMoments.card_id(main.save.body, st))
			main.toggle_journal()
			main.journal._tabs.current_tab = Journal.TABS.find("Logs")
		"bestiary":
			# v14 Q1: the journal's Bestiary page, a Rift Stalker walking in place on its turntable.
			main.save.stats["met:crawler"] = 1.0
			main.save.stats["met:stalker"] = 1.0
			main.toggle_journal()
			main.journal._tabs.current_tab = Journal.TABS.find("Bestiary")
			main.journal._fill_bestiary()
			main.journal._beasts.select(1)
			main.journal._show_beast(1)
		"rare_find":
			# v13 Z3: a crystal vein glowing on the grey plain, 13 m ahead and off to the right.
			var at := main.pod.global_position + Vector3(70, 0, 30)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = PI * 0.5
			main.player.view_pitch = -0.2
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.5
			main._place_find("crystal_vein", Vector2(at.x - 13.0, at.z - 8.0))
		"morning":
			# v13 Z4: waking at first light, the morning card over the pod's air blooming back out.
			var at := main.pod.global_position + Vector3(14, 0, 6)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(at.x - main.pod.global_position.x, at.z - main.pod.global_position.z)
			main.player.view_pitch = -0.2
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 3.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.27
			main.hud.clear_tips()
			Daily.keep_dawn(main.save.stats, main.save.body, 0.00004)
			main._morning()
			# Caught part way through the bloom.
			for k: String in main._air_alive:
				main._air_alive[k] -= Breath.BLOOM_SECONDS * 0.45
		"pack_back":
			# v13 Z5: walking back to the pack you fell with, 25 m off, its colour and beam in the grey.
			var at := main.pod.global_position + Vector3(90, 0, 40)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = PI * 0.5
			main.player.view_pitch = -0.12
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.4
			main._add_cache(Vector3(at.x - 16.0, 0, at.z - 9.0), {"iron_ore": 6, "stone": 12})
		"journal_calls":
			# v13 Z2: the journal's Close calls page after a few trips cut too fine.
			Journal.record_call(main.save.stats, "outhold", 412.0, 7.4)
			Journal.record_call(main.save.stats, "outhold", 268.0, 11.2)
			Journal.record_call(main.save.stats, "cinder", 530.0, 3.9)
			main.toggle_journal()
			main.journal._tabs.current_tab = Journal.TABS.find("Close calls")
		"journal", "journal_beasts":
			# The journal (J) part way into a game: two goals done, a few creatures met and killed, numbers
			# run up; on its Stats page, or the Bestiary with the first creature on its turntable.
			main.save.goal = 4
			for kind: String in ["crawler", "stalker", "night_crawler", "grazer"]:
				Journal.meet(main.save.stats, kind)
			for i in 7:
				Journal.kill(main.save.stats, "crawler")
			Journal.kill(main.save.stats, "stalker")
			main.save.stats.merge({"played": 9000.0, "time:outhold": 9000.0, "walked": 6400.0, "mined": 85.0, "mined:iron": 40.0, "mined:copper": 22.0, "crafted": 31.0, "deaths": 2.0, "meals": 12.0}, true)
			main.toggle_journal()
			main.journal._tabs.current_tab = Journal.TABS.find("Bestiary" if shot == "journal_beasts" else "Stats")
		"beacon", "beacon_mast":
			# The Beacon 14 m ahead at dusk: lit, or with its mast standing and the core still to come.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.74
			var key := "fac:%d:%d" % [VoidBuild.cell_of(main.player.global_position + Vector3(0, 0, 14)).x, VoidBuild.cell_of(main.player.global_position + Vector3(0, 0, 14)).y]
			main.base.place(key, "beacon", main.base.level_for(key, main._cell_ground(key)), {"dir": 0})
			main.base.beacon_phase = Beacon.PHASES.size() if shot == "beacon" else 2
			main.player.view_yaw = PI
			main.player.view_pitch = 0.35
		"refinery":
			# A refinery and a packager 6 m ahead either side of the pilot by day (v11 J7).
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			for i in 2:
				var c := VoidBuild.cell_of(main.player.global_position + Vector3(-2.6 + i * 5.2, 0, 6))
				var key := "fac:%d:%d" % [c.x, c.y]
				main.base.place(key, ["refinery", "packager"][i], main.base.level_for(key, main._cell_ground(key)), {"dir": 0})
			main.player.view_yaw = PI
			main.player.view_pitch = -0.3
		"late_machines":
			# The blender, converter, accelerator and encoder in a row 6 m ahead of the pilot by day (v11 J8).
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			for i in 4:
				var c := VoidBuild.cell_of(main.player.global_position + Vector3(-6.0 + i * 4.0, 0, 7))
				var key := "fac:%d:%d" % [c.x, c.y]
				main.base.place(key, ["blender", "converter", "accelerator", "encoder"][i], main.base.level_for(key, main._cell_ground(key)), {"dir": 0})
			main.player.view_yaw = PI
			main.player.view_pitch = -0.25
		"cryo_plant":
			# Rime's Cryo Plant (2026-12-01 world notes) 6 m ahead of the pilot by day, in its frost blue.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			var c := VoidBuild.cell_of(main.player.global_position + Vector3(0, 0, 6))
			var key := "fac:%d:%d" % [c.x, c.y]
			main.base.place(key, "cryo_plant", main.base.level_for(key, main._cell_ground(key)), {"dir": 0})
			main.player.view_yaw = PI
			main.player.view_pitch = -0.3
		"pillars":
			# Base-building loose ends (2026-12-01): a 3 x 2 upper deck over bare ground, standing on pillars
			# down to the ground (Base.pillar_drop), a landing pad on its roof storey, seen from the side by day.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
			var y := -INF
			for dx in 3:
				for dz in 2:
					y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + dx, c.y + dz]))
			var up := ceilf(y * 4.0) / 4.0 + 0.05 + VoidBuild.WALL_HEIGHT
			for dx in 3:
				for dz in 2:
					main.base.place("cell:%d:%d:1" % [c.x + dx, c.y + dz], "floor", up)
			var pad := VoidBuild.at_level("fac:%d:%d" % [c.x + 1, c.y], 1)
			main.base.place(pad, "landing_pad", up, {"dir": 0})
			main._factory_add(pad, main.base.pieces[pad])
			var at := Vector3(-24 - 8, 0, 24 - 6)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			var look := Vector3((c.x + 1.5) * VoidBuild.CELL, 0, (c.y + 1) * VoidBuild.CELL) - main.player.global_position
			main.player.view_yaw = atan2(-look.x, -look.z)
			main.player.view_pitch = -0.15
		"furniture":
			# Furniture round (2026-12-01): the six new pieces in a row on a bare floor, seen from the front by day.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			var c := VoidBuild.cell_of(main.player.global_position + Vector3(0, 0, 8))
			var kinds := ["trophy_mount", "gear_rack", "map_table", "hydro_shelf", "relic_display", "aquarium"]
			var y := -INF
			for i in kinds.size():
				y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + i - 2, c.y]))
			y = ceilf(y * 4.0) / 4.0 + 0.05
			for i in kinds.size():
				main.base.place("cell:%d:%d" % [c.x + i - 2, c.y], "floor", y)
				main.base.place("device:%d:%d" % [c.x + i - 2, c.y], kinds[i], y)
			var mid := Vector3((c.x + 1.0) * VoidBuild.CELL, 0, (c.y + 0.5) * VoidBuild.CELL)
			var at := mid + Vector3(0, 0, 9)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			var look := mid - main.player.global_position
			main.player.view_yaw = atan2(-look.x, -look.z)
			main.player.view_pitch = -0.2
		"sitting", "lying", "kneeling":
			# The pilot's everyday rests on furniture set on a bare floor ahead, seen from the side by day.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			var c := VoidBuild.cell_of(main.player.global_position + Vector3(0, 0, 6))
			var key := "cell:%d:%d" % [c.x, c.y]
			var y := main.base.level_for(key, main._cell_ground(key))
			main.base.place(key, "floor", y)
			var kind := {"sitting": "chair", "lying": "bed", "kneeling": "planter"}[shot] as String
			var device := "device:%d:%d" % [c.x, c.y]
			main.base.place(device, kind, y)
			var node := main.base.get("_nodes")[device] as Node3D
			if shot == "sitting":
				main.player.settle("sit", node.to_global(Main.CHAIR_SEAT), node.global_rotation.y)
			elif shot == "lying":
				main.player.settle("lie", node.to_global(Main.BED_HIPS), node.global_rotation.y)
			else:
				main.player.global_position = node.to_global(Vector3(0, 0.1, 1.1))
				main.player.act("kneel", node.global_position)
				main.player.rig.act("kneel", 30.0)
			main.player.view_yaw = node.global_rotation.y + PI / 2
			main.player.view_pitch = -0.25
		"jet":
			# The pilot seen from behind, the jump jet fitted and burning from the pack (held lit for the shot).
			main._pose_for_shot("pilot")
			main.player.inventory = {"jump_jet": 1}
			main._on_fit("jump_jet")
			main.player.view_yaw = 0.3 + PI * 0.75
			main.player.view_pitch = 0.1
			main.player.jet_flame = 1000.0
		"eat", "drink", "gesture_build", "gesture_weld", "gesture_pickup":
			# v12 pilot actions, seen from the side by day: the engine's eat and drink clips held long, and
			# Outhold's own hand gestures (PilotMoves) held still at their peak.
			main._pose_for_shot("pilot")
			if shot == "eat" or shot == "drink":
				main.player.rig.act(shot, 30.0)
			else:
				var g := shot.trim_prefix("gesture_")
				main.player.rig.freeze_gesture(g, PilotMoves.seconds(g) * 0.5)
			main.player.view_yaw = PI / 2
			main.player.view_pitch = -0.05
		"floating":
			# The pilot adrift 2 m up, seen from the side, leaning into its drift with the jet burning ragged
			# (P3's floating pose, P5's torn plume). The pilot is held still; its rig runs on.
			main._pose_for_shot("pilot")
			main.player.inventory = {"jump_jet": 1}
			main._on_fit("jump_jet")
			main.player.global_position += Vector3(0, 2.0, 0)
			main.player.process_mode = Node.PROCESS_MODE_DISABLED
			main.player.rig.process_mode = Node.PROCESS_MODE_ALWAYS
			main.player.rig.floating = true
			main.player.rig.drift_ahead = 6.0
			main.player.jet_flame = 1000.0
			main.player.view_yaw = PI / 2
			main.player.view_pitch = 0.05
		"ground_dry", "ground_wet":
			# The same ground by day on a dead moon and in a Living World, for the wet ground's look.
			var ti: float = 0.0 if shot == "ground_dry" else 28000000.0
			main.planet = {"heat": ti * 0.25, "pressure": ti * 0.25, "oxygen": ti * 0.25, "biomass": ti * 0.25}
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 1.0
			main.player.view_pitch = -0.35
		"landing":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.35
			main.player.view_yaw = 0.6
			main.player.view_pitch = -0.25
		"vista":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			main.player.view_yaw = 1.0
			main.player.view_pitch = -0.05
		"nodes":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.38
			main.player.view_yaw = -0.8
			main.player.view_pitch = -0.45
		"stations", "crafting":
			if main.stations.is_empty():
				main.player.inventory = {"hand_drill": 1, "stone": 40, "iron_ore": 30, "copper_ore": 8, "silica": 6, "ice": 4}
				main._on_craft("fabricator_kit")
				main._on_place("fabricator_kit")
				main._on_craft("smelter_kit")
				main.player.view_yaw += 1.2
				main._on_place("smelter_kit")
				main.player.view_yaw += 2.4
				for i in 4:
					main._on_craft("iron_ingot")
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_pitch = -0.3
			if shot == "crafting" and not main.craft.visible:
				main.craft.toggle()
				main._refresh_craft()
		"outpost", "outpost_inside":
			# An abandoned outpost on the flat ground ahead by day: seen from outside its open doorway, or from
			# inside, the locker by the back wall; the pilot out of the way.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.rig.visible = false
			var at := main.player.global_position + Vector3(0, 0, -9.0)
			at.y = main.terrain_gen.height(at.x, at.z) - 0.05
			if main.get_node_or_null("ShotOutpost") == null:
				var hut := PointOfInterest.new("shot:outpost", "outpost")
				hut.name = "ShotOutpost"
				hut.position = at
				main.add_child(hut)
			var stand := at + (Vector3(-0.2, 0.15, 7.0) if shot == "outpost" else Vector3(0.6, 0.15, 0.9))
			main.player.global_position = stand
			main.player.view.global_position = stand + Vector3(0, FollowCamera.TARGET_HEIGHT, 0)
			main.player.view_yaw = 0.0 if shot == "outpost" else 0.6
			main.player.view_pitch = -0.1 if shot == "outpost" else -0.35
			if shot == "outpost_inside":
				main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 0.6)
		"cave", "cave_inside", "cave_b", "cave_c":
			# The nearest canyon cave with a den by day: its mouth in the hillside from down the slope, or from
			# the back of its main chamber by the suit lamp (the pilot's body hidden, not the lamp), looking down
			# the passage into the den, its creatures out. cave_b and cave_c: that inside view in the nearest
			# cave of the second and third layouts (RegionFeatures.CAVE_LAYOUTS), den or not.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			var layout: int = {"cave_b": 1, "cave_c": 2}.get(shot, -1)
			var caves := RegionFeatures.of(main.terrain_gen).filter(func(d: Dictionary) -> bool:
				if d.kind != "cave":
					return false
				return int(d.get("layout", 0)) == layout if layout >= 0 else not (d.den as Array).is_empty())
			if layout >= 0:
				shot = "cave_inside"
			caves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
			var f: Dictionary = caves[0]
			var from := RegionFeatures.to_world(f, Vector2(6.0, 36.0) if shot == "cave" else Vector2(-2.0, -1.0))
			var to := RegionFeatures.to_world(f, Vector2(0.0, 8.0) if shot == "cave" else RegionFeatures.halls(f)[3][0] + Vector2(0.5, 1.0))
			var stand := Vector3(from.x, main.terrain_gen.height(from.x, from.y) + 0.2, from.y)
			main.player.global_position = stand
			main.player.view.global_position = stand + Vector3(0, FollowCamera.TARGET_HEIGHT, 0)
			main.player.view_yaw = atan2(-(to.x - from.x), -(to.y - from.y))
			main.player.view_pitch = -0.12 if shot == "cave" else -0.1
			main.player.set_lamp(shot == "cave_inside")
			if shot == "cave":
				main.player.rig.visible = false
			else:
				for g: GeometryInstance3D in main.player.rig.find_children("*", "GeometryInstance3D", true, false):
					g.visible = false
				main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 0.6)
				main._rouse_vault_guards()
		"grazer_walk":
			# A Living World by day: a grazer walking 4 m ahead, side on, mid-stride (its legs
			# swung from the hips), with the pilot out of the way.
			main.planet = {"heat": 5000000.0, "pressure": 5000000.0, "oxygen": 5000000.0, "biomass": 5000000.0}
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.sky.time = SkyCycle.DAY_SECONDS * 3.4
			var spot := main.player.global_position + Vector3(0, 0, -4.0)
			spot.y = main.terrain_gen.height(spot.x, spot.z)
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.2
			main.player.rig.visible = false
			var g := {"pos": spot, "heading": PI / 2.0, "stride": PI / 2.0, "pace": 1.0, "rest": 0.0}
			main.fauna.grazers.push_front(g)
			# Held mid-stride and walking for the frame (the capture runs too slowly for a real walk's pace).
			RenderingServer.frame_pre_draw.connect(func() -> void:
				g.merge({"pos": spot, "heading": PI / 2.0, "stride": PI / 2.0, "pace": 1.0}, true)
				main.fauna._draw())
		"vault_guards":
			# Down in the first vault by your lamp, looking from the entry into the next room, where its first
			# guard stands (moved to the room's middle and held still).
			var v: Dictionary = main.vaults[0]
			var g: Dictionary = v.guards[0]
			var at := Vaults.room_centre(v, int((g.id as String).get_slice(":guard:", 1)))
			var from := Vaults.room_centre(v, 0)
			main.player.global_position = from + Vector3(0, 0.1, 0)
			# The camera eases after you; 30 m down it must start there.
			main.player.view.global_position = main.player.global_position + Vector3(0, FollowCamera.TARGET_HEIGHT, 0)
			main.player.set_lamp(true)
			var look := at - from
			main.player.view_yaw = atan2(-look.x, -look.z)
			main.player.view_pitch = -0.2
			main.player.rig.visible = false
			main._rouse_vault_guards()
			for c: Creature in main.creatures:
				if c.guard_id == g.id:
					c.global_position = at - look * 0.35
					c.rotation.y = atan2(look.x, look.z) + 0.5
					c.process_mode = Node.PROCESS_MODE_DISABLED
		"coop_tag":
			# v14 N2: another player beside you, as a co-op guest's copy draws them: their name over the
			# head and their colour on the stripes.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.12
			var other := PilotRig.new()
			main.add_child(other)
			other.global_position = main.player.global_position + Vector3(1.6, 0, -3.0)
			other.rotation.y = PI * 0.15
			var t := Lobby.tag({"name": "Vera", "color": 1}, 2)
			other.paint(t.color)
			other.name_tag(t.name, t.color)
		"coop_jet":
			# v14 K1: another player's jump jet burning on their copy, as a peer's state draws it (Net.others),
			# 4 m ahead and 1.5 m up, their back to you.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = 0.05
			Net.others[2] = {"pos": main.player.global_position + Vector3(0.8, 1.5, -4.0), "yaw": PI, "loop": 0, "air": true,
				"body": main.save.body, "mv": ["", 0, 0, 0.0, 0.0], "guard": false, "lamp": false, "shield": "", "suit": "",
				"float": false, "drift": 0.0, "jet": true}
		"creatures":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.2
			if main.creatures.is_empty():
				for spec: Array in [["crawler", Vector3(-2.2, 0, -3.5)], ["stalker", Vector3(2.4, 0, -5)], ["night_crawler", Vector3(-0.5, 0, -7.5)], ["grazer", Vector3(5.5, 0, -9)]]:
					var c := main.spawn_creature(spec[0], main.player.global_position + spec[1])
					c.rotation.y = PI
					c.process_mode = Node.PROCESS_MODE_DISABLED
		"action":
			# Mid-swing, a puff of dust at the feet, a crawler throwing its strike.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.38
			main.player.view_yaw = 0.9
			main.player.view_pitch = -0.1
			main.player.rig.swing(0)
			Effects.dust(main, main.player.global_position + Vector3(0.3, 0.1, 0.2), (SolarSystem.BODIES[main.save.body].palette as Color) * Color(0.82, 0.76, 0.68), 1.0)
			if main.creatures.is_empty():
				var c := main.spawn_creature("stalker", main.player.global_position + Vector3(-1.8, 0, -2.2))
				c.rotation.y = 0.7
				c.state = Creature.State.RECOVER
				c.set("_state_time", 0.15)
				c.set("_flinch", 0.6)
			for c: Creature in main.creatures:
				main._blow_fx(c, false, main.player.global_position)
		"stations":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			if main.stations.is_empty():
				var ahead := Vector3(-sin(main.player.view_yaw), 0, -cos(main.player.view_yaw))
				var side := ahead.cross(Vector3.UP)
				main._add_station("fabricator", main.player.global_position + ahead * 4.0 - side * 1.6, main.player.view_yaw + PI)
				main._add_station("smelter", main.player.global_position + ahead * 4.5 + side * 2.0, main.player.view_yaw + PI)
			main.player.view_pitch = -0.2
		"queen":
			# The Rift Queen in the open, turned toward you.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.62
			if main.boss == null:
				var q := main.summon("queen")
				var at := main.player.global_position + Vector3(-sin(main.player.view_yaw), 0, -cos(main.player.view_yaw)) * 9.0
				q.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z), at.z)
				q.rotation.y = main.player.view_yaw
				q.process_mode = Node.PROCESS_MODE_DISABLED
			main.player.view_pitch = -0.08
		"ship_picker":
			# v14 X3: the ship build picker for a new large ship, each block at the large grid's cost.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main._ship_large = true
			main.ship_build = true
			main._show_ship_hint()
		"ghost":
			# Placing a wall: its hologram where you aim.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.build_mode = true
			main.player.building = true
			main._build_kind = "floor"
			main.player.view_pitch = -0.45
		"pilot":
			# The pilot turned to face the camera, close.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.3
			main.player.view_pitch = -0.05
			main.player.set("_facing", main.player.view_yaw)
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 2.4)
		"grotto", "grotto_night":
			# v14 T2: the nearest Crystal Grotto, its crystals in S5's paint, from 11 m off by day or at night
			# under its own blue lamp, the pilot out of the way.
			main.sky.time = SkyCycle.DAY_SECONDS * (0.42 if shot == "grotto" else 0.95)
			var grottoes := RegionFeatures.of(main.terrain_gen).filter(func(d: Dictionary) -> bool: return d.kind == "grotto")
			grottoes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
			var g: Dictionary = grottoes[0]
			var from := Vector2(g.x, g.z) + Vector2.from_angle(float(g.yaw) + 0.5) * 11.0
			var stand := Vector3(from.x, main.terrain_gen.height(from.x, from.y) + 0.2, from.y)
			main.player.global_position = stand
			main.player.view.global_position = stand + Vector3(0, FollowCamera.TARGET_HEIGHT, 0)
			main.player.view_yaw = atan2(-(g.x - from.x), -(g.z - from.y))
			main.player.view_pitch = -0.2
			main.player.rig.visible = false
		"fx_soft", "fx_soft_night":
			# v14 U1: the soft blended effects side by side, a third of a second into their lives, by day or
			# at night, in a row 6 m ahead, left to right: dust, mist, a plume, a suit's vapour, a smoke trail.
			main.sky.time = SkyCycle.DAY_SECONDS * (0.4 if shot == "fx_soft" else 0.95)
			var stand: Vector3 = main.player.global_position + Vector3(-14.0, 0, 4.0)
			stand.y = main.terrain_gen.height(stand.x, stand.z) + 0.2
			main.player.global_position = stand
			main.player.view.global_position = stand + Vector3(0, FollowCamera.TARGET_HEIGHT, 0)
			main.player.rig.visible = false
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.05
			var at := stand + Vector3(0, 1.0, -6.0)
			var spot := func(i: int) -> Vector3:
				return at + Vector3(-4.0 + 2.0 * i, 0, 0)
			Effects.dust(main, spot.call(0), Color(0.7, 0.6, 0.45), 1.0)
			Effects.mist(main, spot.call(1), Color(0.9, 0.92, 0.95), 1.0)
			var running: Array[CPUParticles3D] = [Effects.plume(Color(0.92, 0.94, 0.96), 1.5, 12), Effects.vapour(), Effects.trail()]
			for i in running.size():
				main.add_child(running[i])
				running[i].global_position = spot.call(2 + i)
				running[i].emitting = true
		"fx_board", "fx_board_night":
			# v14 T1: every bright effect side by side by day, a few frames into its life, in a row 6 m
			# ahead, left to right: flash, shockwave, motes, glint, sparks, a
			# glowing (Cinder) wound, a burst of shards, and a ship's re-entry glow at full heat.
			main._pose_for_shot("pilot")
			if shot == "fx_board_night":
				main.sky.time = SkyCycle.DAY_SECONDS * 0.95
			# Off to the side of the pod, the pilot hidden so nothing stands in front of the row.
			var stand: Vector3 = main.player.global_position + Vector3(-14.0, 0, 4.0)
			stand.y = main.terrain_gen.height(stand.x, stand.z) + 0.2
			main.player.global_position = stand
			main.player.rig.visible = false
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.05
			var at := stand + Vector3(0, 1.3, -6.0)
			var spot := func(i: int) -> Vector3:
				return at + Vector3(-4.9 + 1.4 * i, 0, 0)
			Effects.flash(main, spot.call(0), Color(1.0, 0.6, 0.2))
			Effects.shockwave(main, spot.call(1) + Vector3(0, -1.2, 0), Color(1.0, 0.5, 0.15), 1.2)
			Effects.motes(main, spot.call(2), Color(0.45, 1.0, 0.82), 12)
			Effects.glint(main, spot.call(3), Color(1.0, 0.8, 0.3))
			Effects.sparks(main, spot.call(4), Vector3.UP)
			Effects.wound(main, spot.call(5), Vector3.UP, Color(1.0, 0.45, 0.1), true, 12)
			Effects.burst(main, spot.call(6), Color(0.8, 0.6, 0.4), 10)
			var r := Effects.reentry()
			main.add_child(r)
			r.global_position = spot.call(7)
			Effects.reentry_heat(r, 1.0)
			Effects.aim_reentry(r, Vector3.UP)
		"hand_drill", "plasma_drill", "cobalt_drill":
			# The pilot shot with that drill in hand (the best one carried is the one held).
			main._pose_for_shot("pilot")
			main.player.inventory = {shot: 1}
		"late_gear":
			# The pilot in tier-6 gear (v11 J10): the composite suit, the composite drill in hand and the
			# composite shield on the forearm.
			main._pose_for_shot("pilot")
			main.player.inventory = {"composite_drill": 1, "composite_suit": 1, "composite_shield": 1}
		"late_ship":
			# The late blocks (v11 J10) on one ship beside you: composite armour, a plasma thruster, a servo
			# gyro, a supercapacitor, a fusion reactor and reinforced cargo under a cockpit.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = atan2(6.0, 12.0) + 0.15
			main.player.view_pitch = -0.12
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(-6, 0, -12)
				var sb := ShipBody.new()
				sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 3.4, at.z)
				var kinds := ["composite_armor", "supercapacitor", "fusion_reactor", "reinforced_cargo", "servo_gyro", "composite_armor"]
				for i in kinds.size():
					sb.ship.add(Vector3i(i % 3 - 1, 0, i / 3), kinds[i])
				sb.ship.add(Vector3i(0, 1, 0), "cockpit")
				sb.ship.add(Vector3i(0, -1, 0), "plasma_thruster", 3)
				sb.ship.add(Vector3i(1, -1, 1), "plasma_thruster", 3)
				main._add_ship(sb)
				sb.freeze = true
		"crawler", "borer":
			# A crawler close up and three-quarters on, as on its concept render (art_refs/concepts/crawler.jpeg),
			# with the pilot out of the way; or a Dune Borer the same way.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.5
			main.player.rig.visible = false
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 1.0)
			if main.creatures.is_empty():
				var c := main.spawn_creature("crawler" if shot == "crawler" else "dune_borer", main.player.global_position + Vector3(0, 0, -2.2))
				c.rotation.y = -0.61
				c.process_mode = Node.PROCESS_MODE_DISABLED
		"props":
			# v12 world looks: this world's own ground scatter (WorldProps) round the pilot by day, seen from
			# a little above; capture it on each world with --capture-body=<id>.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.rig.visible = false
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 9.0)
			main.player.view_yaw = 0.6
			main.player.view_pitch = -0.18
			main.props.build_all(main.player.global_position)
		"titan", "wyrm", "hulk":
			# The Ember Titan or the Rime Wyrm close up, about as on its concept render
			# (art_refs/concepts/boss_titan.jpeg, boss_wyrm.jpeg); capture it on its world with
			# --capture-body=cinder or --capture-body=rime. v14 Y3: or the warship's Hulk Core, posed as the
			# Titan, with --capture-body=shard_belt.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			var wide := shot != "wyrm"
			main.player.view_pitch = -0.12 if wide else -0.6
			main.player.rig.visible = false
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 2.0 if wide else 7.0)
			if main.creatures.is_empty():
				var kind: String = {"titan": "ember_titan", "wyrm": "rime_wyrm", "hulk": "hulk_core"}[shot]
				var c := main.spawn_creature(kind, main.player.global_position + Vector3(0, 0, -17 if wide else -6))
				c.rotation.y = -0.3 if wide else 1.15
				c.process_mode = Node.PROCESS_MODE_DISABLED
		"ship":
			# A small lander of every kind of block, parked beside you.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = atan2(6.0, 12.0) + 0.15
			main.player.view_pitch = -0.12
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(-6, 0, -12)
				var sb := ShipBody.new()
				sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 3.4, at.z)
				for x in range(-1, 2):
					for z in range(-1, 2):
						sb.ship.add(Vector3i(x, 0, z), ["armor", "cargo", "armor", "battery", "reactor", "hydrogen_tank", "armor", "connector", "armor"][(x + 1) * 3 + z + 1])
				sb.ship.add(Vector3i(0, 1, 0), "cockpit")
				sb.ship.add(Vector3i(1, 1, 0), "gyro")
				sb.ship.add(Vector3i(-1, 1, 0), "ion_thruster", 2)
				for c: Vector3i in [Vector3i(-1, -1, -1), Vector3i(1, -1, 1)]:
					sb.ship.add(c, "landing_gear")
				for c: Vector3i in [Vector3i(1, -1, -1), Vector3i(-1, -1, 1)]:
					sb.ship.add(c, "atmo_thruster", 3)
				sb.ship.add(Vector3i(2, 0, 0), "wheel")
				main._add_ship(sb)
				sb.freeze = true
		"station", "station_terminal":
			# A station of large-only blocks (large cargo, large refinery, docking port, a station
			# assembler on top) with a small ship docked at the port's far side, by day; or the docked
			# ship's cargo panel open, loading from the station and choosing what its assembler makes.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = atan2(8.0, 24.0) - 0.3
			main.player.view_pitch = -0.1
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(-8, 0, -24)
				var st := ShipBody.new()
				st.ship.large = true
				st.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 3.0, at.z)
				for i in 3:
					st.ship.add(Vector3i(i - 1, 0, 0), ["large_cargo", "large_refinery", "docking_port"][i])
				st.ship.add(Vector3i(-1, 1, 0), "large_cargo")
				st.ship.add(Vector3i(0, 1, 0), "station_assembler")
				st.hold = {"iron_ingot": 40, "plate": 24, "wire": 30}
				st.assembly = "plate"
				main._add_ship(st)
				var sb := ShipBody.new()
				sb.position = st.position + st.basis.x * (Ship.BLOCK * Ship.LARGE * 1.5 + Ship.BLOCK * 1.5)
				sb.ship.add(Vector3i(-1, 0, 0), "connector")
				sb.ship.add(Vector3i(0, 0, 0), "cockpit")
				sb.ship.add(Vector3i(0, 0, 1), "cargo")
				sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
				sb.ship.add(Vector3i(0, -1, 0), "atmo_thruster", 3)
				main._add_ship(sb)
				sb.freeze = true
			if shot == "station_terminal":
				main._use_hold.call_deferred(main.ships[1])
		"variants":
			# Every world's crawlers and stalkers side by side, close.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.2
			if main.creatures.is_empty():
				var row := ["ember_crawler", "magma_stalker", "night_crawler", "ice_crawler", "frost_stalker"]
				for i in row.size():
					var c := main.spawn_creature(row[i], main.player.global_position + Vector3(-4.0 + i * 2.0, 0, -4.5 - (i % 2) * 1.5))
					c.rotation.y = PI + 0.6
					c.process_mode = Node.PROCESS_MODE_DISABLED
		"creatures_more", "creatures_more_back":
			# I8's kinds side by side, close: the borers, scuttler and spitters in front, the hounds,
			# howler and sentry behind; or the same row seen from behind and above, for what rides their backs.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.3 if shot == "creatures_more" else -0.6
			main.player.rig.visible = false
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 1.5)
			if main.creatures.is_empty():
				var front := ["dune_borer", "rag_scuttler", "slag_spitter", "spore_spitter"]
				var back := ["frost_borer", "cinder_hound", "rime_howler", "hulk_sentry"]
				for i in 4:
					for row in 2:
						var kind: String = (front if row == 0 else back)[i]
						var c := main.spawn_creature(kind, main.player.global_position + Vector3(-2.7 + i * 1.8, 0, -3.2 - row * 2.6))
						c.process_mode = Node.PROCESS_MODE_DISABLED
			for c: Creature in main.creatures:
				c.rotation.y = 1.1 if shot == "creatures_more" else PI + 0.5
		"new_creatures":
			# The "More creatures" round's six kinds in a row by day: the two kites, spitter, lurker,
			# hound and borer, held still and turned three-quarters to the camera.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.3
			main.player.rig.visible = false
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 1.5)
			if main.creatures.is_empty():
				var kinds := ["dust_kite", "grit_spitter", "ash_kite", "snow_lurker", "thorn_hound", "drift_borer"]
				for i in kinds.size():
					var c := main.spawn_creature(kinds[i], main.player.global_position + Vector3(-4.5 + i * 1.8, 0, -4.0 - (i % 2) * 1.6))
					c.process_mode = Node.PROCESS_MODE_DISABLED
			for c: Creature in main.creatures:
				c.rotation.y = 1.1
		"map_packs":
			# N8's map labels: your own dropped pack and another player's, on the explored map.
			for i in 30:
				var t := i / 30.0
				Explore.reveal(main.explored, lerpf(0.0, 200.0, t), lerpf(0.0, 120.0, t), Explore.SIGHT)
			main._add_cache(main.player.global_position + Vector3(60, 0, 40), {"iron_ore": 12}, 0, 0)
			main._add_cache(main.player.global_position + Vector3(140, 0, 90), {"copper_ore": 8}, 0, Net.my_key() + 1)
			main.world_map.open(main.explored, main._map_markers(), main._last_colour_spots, Breath.world_colour(main.planet))
		"closeup":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.36
			main.player.view_yaw = 0.6
			main.player.view_pitch = -0.12
			if main.creatures.is_empty():
				for spec: Array in [["crawler", Vector3(-1.2, 0, -1.6)], ["stalker", Vector3(1.6, 0, -2.8)], ["grazer", Vector3(-3.5, 0, -4.5)]]:
					var c := main.spawn_creature(spec[0], main.player.global_position + spec[1])
					c.rotation.y = 2.4
					c.process_mode = Node.PROCESS_MODE_DISABLED
					# Caught mid-stride.
					c.call("_animate", 0.3, 4.0)
		"boss":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.62
			if main.boss == null:
				var altar: Altar = main.altars["queen"]
				var at := altar.global_position + Vector3(-6, 0, 10)
				main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
				var q := main.summon("queen")
				# Between you and the altar, standing on the ground, clear of anything around it.
				var near := at.lerp(altar.global_position, 0.55)
				q.global_position = Vector3(near.x, main.terrain_gen.height(near.x, near.z), near.z)
				# Turned three-quarters on, so her length shows.
				q.rotation.y = atan2(at.x - q.global_position.x, at.z - q.global_position.z) + 0.8
				q.process_mode = Node.PROCESS_MODE_DISABLED
				main.player.view_yaw = atan2(-(altar.global_position.x - at.x), -(altar.global_position.z - at.z))
				main.player.view_pitch = -0.15
		"boss_slam":
			# v12: the Rift Queen mid-fight, her slam's warning ring glowing round you and her arena's wall
			# of light behind, seen from a little back and above.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.62
			if main.boss == null:
				var altar: Altar = main.altars["queen"]
				var at := altar.global_position + Vector3(-6, 0, 10)
				main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
				var q := main.summon("queen")
				var near := at.lerp(altar.global_position, 0.55)
				q.global_position = Vector3(near.x, main.terrain_gen.height(near.x, near.z), near.z)
				q.rotation.y = atan2(at.x - q.global_position.x, at.z - q.global_position.z)
				var brain: BossBrain = null
				for n: Node in main.get_children():
					if n is BossBrain:
						brain = n
				brain._begin("slam")
				brain._t = 1.0
				brain._mark.modulate = Color(Bosses.FIGHTS.queen.color, BossBrain.MARK_ALPHA)
				q.process_mode = Node.PROCESS_MODE_DISABLED
				var back := at + (at - altar.global_position).normalized() * 6.0
				main.player.global_position = Vector3(back.x, main.terrain_gen.height(back.x, back.z) + 0.3, back.z)
				main.player.view_yaw = atan2(-(altar.global_position.x - back.x), -(altar.global_position.z - back.z))
				main.player.view_pitch = -0.3
		"wreck":
			# The nearest wreck from a little way off, side on.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			var w := (main.wrecks.values()[0].node as Node3D).global_position
			var at := w + Vector3(9, 0, 9)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(-(w.x - at.x), -(w.z - at.z))
			main.player.view_pitch = -0.12
		"base":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.36
			if main.base.pieces.is_empty():
				var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
				var keys: Array[String] = []
				var y := -INF
				for dx in 3:
					for dz in 2:
						var k := "cell:%d:%d" % [c.x + dx, c.y + dz]
						y = maxf(y, main._cell_ground(k))
				y = ceilf(y * 4.0) / 4.0 + 0.05
				for dx in 3:
					for dz in 2:
						main.base.place("cell:%d:%d" % [c.x + dx, c.y + dz], "floor", y)
						main.base.place("roof:%d:%d" % [c.x + dx, c.y + dz], "roof", y)
					main.base.place("h:%d:%d" % [c.x + dx, c.y], "window" if dx == 1 else "wall", y)
					main.base.place("h:%d:%d" % [c.x + dx, c.y + 2], "wall", y)
				for dz in 2:
					main.base.place("v:%d:%d" % [c.x, c.y + dz], "wall", y)
					main.base.place("v:%d:%d" % [c.x + 3, c.y + dz], "airlock" if dz == 0 else "wall", y)
				main.base.place("device:%d:%d" % [c.x + 1, c.y + 1], "o2_generator", y)
				# Terraformers outside the front wall.
				for t: Array in [[0, "heater"], [1, "vegetube"], [2, "algae_generator"], [-1, "vent"]]:
					var dk := "device:%d:%d" % [c.x + t[0], c.y - 2]
					main.base.place(dk, t[1], main._cell_ground(dk))
				var at := Vector3(-24 + 4, 0, 24 - 7)
				main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
				var look := Vector3((c.x + 1.5) * VoidBuild.CELL, 0, (c.y + 1) * VoidBuild.CELL) - main.player.global_position
				main.player.view_yaw = atan2(-look.x, -look.z)
				main.player.view_pitch = -0.3
		"snow_builds":
			# v14 X4: the first base on Rime (run with --capture-body=rime) in a blizzard by day, from above,
			# snow lying on the roof and the machines' tops.
			pose(main, "base")
			var w := VoidWeather.storm_by_day(main.save.world_seed, main.planet, main.save.body)
			main.sky.time = (w + 0.5) * VoidWeather.WINDOW
			main.player.view_pitch = -0.7
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 3.2)
		"storeys", "storeys_stairs":
			# A two-storey house by day (or its stairs, seen from inside): a 4 x 2 ground floor open at the front (glass and a doorway), stairs
			# along its back climbing east into a stairwell; upstairs a railed deck along the front and a room
			# at the back under sloped roofs, its doorway onto the stairs' head, a beam over the deck.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.38
			var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
			var y := -INF
			for dx in 4:
				for dz in 2:
					y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + dx, c.y + dz]))
			y = ceilf(y * 4.0) / 4.0 + 0.05
			var up := y + VoidBuild.WALL_HEIGHT
			for dx in 4:
				for dz in 2:
					main.base.place("cell:%d:%d" % [c.x + dx, c.y + dz], "floor", y)
					if dz == 0 or dx >= 2:
						main.base.place("cell:%d:%d:1" % [c.x + dx, c.y + dz], "floor", up)
				main.base.place("h:%d:%d" % [c.x + dx, c.y + 2], "wall", y)
				main.base.place("h:%d:%d" % [c.x + dx, c.y], "doorway" if dx == 1 else "glass_wall", y)
				main.base.place("h:%d:%d:1" % [c.x + dx, c.y], "half_wall", up)
				main.base.place("h:%d:%d:1" % [c.x + dx, c.y + 2], "half_wall" if dx < 2 else "wall", up)
				main.base.place("h:%d:%d:1" % [c.x + dx, c.y + 1], "half_wall" if dx < 2 else "glass_wall", up)
			main.base.place("stair:%d:%d" % [c.x, c.y + 1], "stairs", y, {"dir": 1})
			for dz in 2:
				main.base.place("v:%d:%d" % [c.x, c.y + dz], "wall", y)
				main.base.place("v:%d:%d" % [c.x + 4, c.y + dz], "airlock" if dz == 0 else "wall", y)
				main.base.place("v:%d:%d:1" % [c.x, c.y + dz], "half_wall", up)
				main.base.place("v:%d:%d:1" % [c.x + 4, c.y + dz], "half_wall" if dz == 0 else "wall", up)
			main.base.place("v:%d:%d:1" % [c.x + 2, c.y + 1], "doorway", up)
			main.base.place("v:%d:%d:1" % [c.x + 2, c.y], "beam", up)
			for dx in range(2, 4):
				main.base.place("roof:%d:%d:1" % [c.x + dx, c.y + 1], "roof_slope", up, {"dir": 0})
			main.base.place("device:%d:%d" % [c.x + 3, c.y], "o2_generator", y)
			var at := Vector3(-24 - 6, 0, 24 - 9)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			var look := Vector3((c.x + 2) * VoidBuild.CELL, 0, (c.y + 1) * VoidBuild.CELL) - main.player.global_position
			main.player.view_yaw = atan2(-look.x, -look.z)
			main.player.view_pitch = -0.3
			if shot == "storeys_stairs":
				# Cut away the west end so the stairs show from outside.
				for k: String in ["v:%d:%d" % [c.x, c.y], "v:%d:%d" % [c.x, c.y + 1], "h:%d:%d" % [c.x, c.y], "v:%d:%d:1" % [c.x, c.y], "v:%d:%d:1" % [c.x, c.y + 1]]:
					main.base.remove(k)
				var out := Vector3(-24 - 5, 0, 24 - 3)
				main.player.global_position = Vector3(out.x, main.terrain_gen.height(out.x, out.z) + 0.3, out.z)
				var to := Vector3((c.x + 1) * VoidBuild.CELL, 0, (c.y + 1.5) * VoidBuild.CELL) - main.player.global_position
				main.player.view_yaw = atan2(-to.x, -to.z)
				main.player.view_pitch = -0.15
		"dug":
			# Ground dug away (v11 N2): a ship drill's deep hole 9 m ahead with the drill ship hovering over its
			# edge, and a hand drill's shallow scoops nearer, by day.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			var ahead := main.player.global_position + Vector3(0, 0, -9)
			for i in 14:
				main.terrain.reshape(main.terrain_gen.dig(ahead.x + sin(i) * 0.6, ahead.z + cos(i) * 0.6, 1.8, 0.3))
			for i in 3:
				main.terrain.reshape(main.terrain_gen.dig(ahead.x - 3.0 + i * 1.4, ahead.z + 5.0, 0.9, 0.12 * (i + 1)))
			if main.ships.is_empty():
				var sb := ShipBody.new()
				sb.position = Vector3(ahead.x + 2.6, main.terrain_gen.height(ahead.x + 3.5, ahead.z) + 2.0, ahead.z - 0.5)
				sb.ship.add(Vector3i.ZERO, "ship_drill", 3)
				sb.ship.add(Vector3i(0, 1, 0), "cockpit", 4)
				sb.ship.add(Vector3i(1, 1, 0), "cargo", 4)
				main._add_ship(sb)
				sb.freeze = true
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.45
		"lifts":
			# A conveyor lift (v11 J9): on a ground floor, a chest of ore feeds a belt into a lift that carries
			# it up to a belt on an upper deck over the east half, into a smelter and a chest up there.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.38
			var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
			var y := -INF
			for dx in 7:
				y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + dx, c.y]))
			y = ceilf(y * 4.0) / 4.0 + 0.05
			var up := y + VoidBuild.WALL_HEIGHT
			for dx in 7:
				main.base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
				if dx >= 3:
					main.base.place("cell:%d:%d:1" % [c.x + dx, c.y], "floor", up)
					main.base.place("h:%d:%d:1" % [c.x + dx, c.y], "half_wall", up)
			var line := [["chest", 0, 0, y], ["belt", 1, 0, y], ["lift", 2, 0, y], ["belt", 3, 1, up], ["smelter_m", 4, 1, up], ["belt", 5, 1, up], ["chest", 6, 1, up]]
			for p: Array in line:
				var key := VoidBuild.at_level("fac:%d:%d" % [c.x + int(p[1]), c.y], int(p[2]))
				var extra := {"dir": 1}
				if p[0] == "smelter_m":
					extra["recipe"] = "iron_ingot"
				main.base.place(key, p[0], float(p[3]), extra)
				main._factory_add(key, main.base.pieces[key])
			main.factory.machine_at(c).output = {"iron_ore": 50}
			main.factory.run(20.0)
			# Seen from a rise to the south-east, over the upper deck to the lift.
			var at := Vector3((c.x + 4.5) * VoidBuild.CELL, 0, (c.y + 4.5) * VoidBuild.CELL)
			main.player.global_position = Vector3(at.x, up + 1.5, at.z)
			main.player.process_mode = Node.PROCESS_MODE_DISABLED
			var look := Vector3((c.x + 4.5) * VoidBuild.CELL, 0, (c.y + 0.5) * VoidBuild.CELL) - main.player.global_position
			main.player.view_yaw = atan2(-look.x, -look.z)
			main.player.view_pitch = -0.35
		"stage_dead", "stage_haze", "stage_blue", "stage_lakes":
			var ti: float = {"stage_dead": 0.0, "stage_haze": 600.0, "stage_blue": 9000.0, "stage_lakes": 80000.0}[shot]
			main.planet = {"heat": ti * 0.4, "pressure": ti * 0.4, "oxygen": ti * 0.2, "biomass": 0.0}
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			main.player.view_yaw = 1.0
			main.player.view_pitch = -0.12
			# v14 U3: the basins by the pod stay dry until later; the Lakes from a shore, as its journal still.
			if shot == "stage_lakes":
				_stand_on_shore(main)
		"storm", "ashfall", "snow", "meteors":
			# A storm window by day: Outhold's dust; with --capture-body=cinder its ash and embers (ashfall),
			# =rime its blizzard (snow), =shard_belt its micro-meteor shower (meteors). See WeatherFx.
			# v14 V4: in full daylight on this world (VoidWeather.storm_by_day; Rime's blizzard was shot in the dark).
			var w := VoidWeather.storm_by_day(main.save.world_seed, main.planet, main.save.body)
			main.sky.time = (w + 0.5) * VoidWeather.WINDOW
			# Out in the open, clear of the pod, so the weather fills the view.
			# (On Rime a crystal stands in front of you there: the other side.)
			var open := main.player.global_position + (Vector3(-14, 0, 14) if main.save.body == "rime" else Vector3(14, 0, -14))
			main.player.global_position = Vector3(open.x, main.terrain_gen.height(open.x, open.z) + 0.3, open.z)
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.player.view_yaw = -2.2
			main.player.view_pitch = 0.05
		"rain", "rain_later", "puddles":
			# puddles: the same rain, looking down at the rings it spreads at the pilot's feet (WeatherFx).
			main.planet = {"heat": 40000.0, "pressure": 40000.0, "oxygen": 20000.0}
			var t := 0.0
			while VoidWeather.rain(main.save.world_seed, t, main.planet) < 0.9:
				t += VoidWeather.WINDOW * 0.5
			main.sky.time = floorf(t / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.45
			while VoidWeather.rain(main.save.world_seed, main.sky.time, main.planet) < 0.9:
				main.sky.time += VoidWeather.WINDOW * 0.5
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.player.view_yaw = 1.0
			main.player.view_pitch = -0.6 if shot == "puddles" else -0.05
		"factory", "factory_later":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.45
			if main.factory.machines.is_empty():
				var c := VoidBuild.cell_of(Vector3(-16, 0, 20))
				var line: Array = [["miner", {"ore": "iron_ore"}], ["belt", {}], ["belt", {}], ["belt", {}], ["smelter_m", {"recipe": "iron_ingot"}], ["belt", {}], ["belt", {}], ["constructor", {"recipe": "plate"}], ["belt", {}], ["chest", {}]]
				for i in line.size():
					var key := "fac:%d:%d" % [c.x + i, c.y]
					var extra: Dictionary = line[i][1].duplicate()
					extra["dir"] = 1
					main.base.place(key, line[i][0], main.base.level_for(key, main._cell_ground(key)), extra)
					main._factory_add(key, main.base.pieces[key])
				for i in 5:
					var pk := "fac:%d:%d" % [c.x + i * 2, c.y + 3]
					main.base.place(pk, "solar_panel", main.base.level_for(pk, main._cell_ground(pk)), {"dir": 0})
				# A fast stone line in front that turns a corner: chest, down, round, along, into a chest.
				var fast: Array = [[Vector2i(2, -5), "chest", 2], [Vector2i(2, -4), "fast_belt", 2], [Vector2i(2, -3), "fast_belt", 1], [Vector2i(3, -3), "fast_belt", 1], [Vector2i(4, -3), "fast_belt", 1], [Vector2i(5, -3), "fast_belt", 1], [Vector2i(6, -3), "chest", 1]]
				for f: Array in fast:
					var fk := "fac:%d:%d" % [c.x + f[0].x, c.y + f[0].y]
					main.base.place(fk, f[1], main.base.level_for(fk, main._cell_ground(fk)), {"dir": f[2]})
					main._factory_add(fk, main.base.pieces[fk])
				main.factory.machines[c + Vector2i(2, -5)].output = {"stone": 200}
				var wk := "fac:%d:%d" % [c.x + 11, c.y + 2]
				main.base.place(wk, "wind_turbine", main.base.level_for(wk, main._cell_ground(wk)), {"dir": 0})
				# A cargo rocket standing on its pad, and a battery bank beside it, in the foreground.
				var lk := "fac:%d:%d" % [c.x + 8, c.y - 4]
				main.base.place(lk, "landing_pad", main.base.level_for(lk, main._cell_ground(lk)), {"dir": 0})
				main._factory_add(lk, main.base.pieces[lk])
				var bk := "fac:%d:%d" % [c.x + 8, c.y - 2]
				main.base.place(bk, "battery", main.base.level_for(bk, main._cell_ground(bk)), {"dir": 0})
				var at := Vector3((c.x + 5) * VoidBuild.CELL, 0, (c.y - 6) * VoidBuild.CELL)
				main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
				main.player.view_yaw = PI + 0.25
				main.player.view_pitch = -0.4
		"recipes":
			main._pose_for_shot("factory")
			for cell: Vector2i in main.factory.machines:
				if main.factory.machines[cell].kind == "smelter_m":
					main._use_factory("fac:%d:%d" % [cell.x, cell.y])
		"ending":
			if not Goals.breathes(main.save.goal):
				main.save.goal = Goals.index("breathable")
				main.save.logs = PackedStringArray(["h01", "h02", "h03", "h09"])
				main.planet = {"heat": 400000.0, "pressure": 400000.0, "oxygen": 300000.0, "biomass": 200000.0}
				main._update_planet(0.0)
				main.sky.snap_atmosphere()
				main.sky.time = SkyCycle.DAY_SECONDS * 41.5
		"suit":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.player.inventory = Inventory.add(main.player.inventory, "cobalt_suit", 1)
			main.player.meals = {"ember_skewer": 700.0, "frost_broth": 300.0, "fish_fillet": 90.0}
			main.player.view_yaw = -1.2
			main.player.view_pitch = -0.2
		"tiers":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.8
			var kinds := ["heater", "heater_2", "fusion_heater", "vent", "vent_2"]
			for i in kinds.size():
				var k := "device:%d:%d" % [i * 2 - 4, -4]
				if not main.base.pieces.has(k):
					main.base.place(k, kinds[i], main.base.level_for(k, main._cell_ground(k)))
			var c := VoidBuild.cell_centre(Vector2i(0, 4))
			main.player.global_position = Vector3(c.x, main.terrain_gen.height(c.x, c.y) + 0.3, c.y)
			main.player.view_yaw = 0.0
			main.player.view_pitch = -0.15
		"pad":
			var pk := "fac:3:3"
			if not main.base.pieces.has(pk):
				main.base.place(pk, "landing_pad", main.base.level_for(pk, main._cell_ground(pk)), {"dir": 0, "dest": "cinder", "filter": "steel"})
				main._factory_add(pk, main.base.pieces[pk])
			main._use_factory(pk)
		"life_moss", "life_grass", "life_trees":
			var ti: float = {"life_moss": 120000.0, "life_grass": 300000.0, "life_trees": 800000.0}[shot]
			main.planet = {"heat": ti * 0.35, "pressure": ti * 0.35, "oxygen": ti * 0.2, "biomass": ti * 0.1}
			if main.life_sources().is_empty():
				for spot: Vector2 in [Vector2(-20, 30), Vector2(10, 40), Vector2(-40, 10)]:
					var k := "device:%d:%d" % [floori(spot.x / VoidBuild.CELL), floori(spot.y / VoidBuild.CELL)]
					main.base.place(k, "vegetube", main.base.level_for(k, main._cell_ground(k)), {"since": 0.0})
				var tk := "device:%d:%d" % [floori(-10.0 / VoidBuild.CELL), floori(60.0 / VoidBuild.CELL)]
				main.base.place(tk, "tree_spreader", main.base.level_for(tk, main._cell_ground(tk)), {"since": 0.0})
			main.sky.time = SkyCycle.DAY_SECONDS * 3.4
			main._life_timer = 0.0
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.player.global_position = Vector3(-8, main.terrain_gen.height(-8, 14) + 0.3, 14)
			main.player.view_yaw = PI + 0.3
			main.player.view_pitch = -0.2
		"ship", "ship_later":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(0, 0, -14)
				var sb := ShipBody.new()
				sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 6.0, at.z)
				for x in range(-1, 2):
					for z in range(-1, 2):
						sb.ship.add(Vector3i(x, 0, z), "armor")
				sb.ship.add(Vector3i(0, 1, 0), "cockpit")
				sb.ship.add(Vector3i(0, 0, -2), "armor")
				for c: Vector3i in [Vector3i(-1, -1, -1), Vector3i(1, -1, -1), Vector3i(-1, -1, 1), Vector3i(1, -1, 1)]:
					sb.ship.add(c, "ion_thruster", 3)
				sb.ship.add(Vector3i(1, 1, 0), "gyro")
				sb.ship.add(Vector3i(-1, 1, 0), "battery")
				sb.ship.add(Vector3i(0, 1, 1), "cargo")
				for c: Vector3i in [Vector3i(2, 0, 1), Vector3i(-2, 0, 1)]:
					sb.ship.add(c, "landing_gear")
				main._add_ship(sb)
				main.player.board(sb)
				main.player.view_pitch = -0.25
		"go_cinder", "go_rime":
			var sb := ShipBody.new()
			sb.position = main.player.global_position + Vector3(0, SolarSystem.ESCAPE_ALTITUDE + 60.0, 0)
			sb.ship.add(Vector3i.ZERO, "cockpit")
			sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
			sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
			sb.h2 = 4000.0
			main._add_ship(sb)
			main.player.board(sb)
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			main.travel.call_deferred("cinder" if shot == "go_cinder" else "rime")
		"home":
			# v13 W3: in the pod's air by day, looking out: the view warm, the HUD quiet, the plain grey beyond.
			var at := main.pod.global_position + Vector3(2.0, 0, 1.0)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = -PI * 0.5
			main.player.view_pitch = -0.1
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.4
		"bloom":
			# v13 W2: a relay out on the plain by day, its colour bloomed out round it in the grey.
			var at := main.pod.global_position + Vector3(40, 0, 10)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = PI * 0.5
			main.player.view_pitch = -0.25
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.45
			var c := VoidBuild.cell_of(main.player.global_position + Vector3(-12, 0, 0))
			var key := "device:%d:%d" % [c.x, c.y]
			main.base.place(key, "o2_relay", float(main._cell_ground(key)))
		"flood":
			# v13 X3: the air just turned breathable; the colour runs out from the pod, its front mid-plain.
			var ti: float = Terraform.STAGES[Terraform.STAGES.map(func(s: Array) -> String: return s[0]).find("breathable")][2]
			main.planet = {"heat": ti * 0.4, "pressure": ti * 0.4, "oxygen": ti * 0.4, "biomass": ti * 0.4}
			while not Terraform.reached(main.planet, "breathable"):
				for k: String in main.planet:
					main.planet[k] = float(main.planet[k]) * 1.1
			var at := main.pod.global_position + Vector3(6, 0, 6)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = PI * 0.75
			main.player.view_pitch = -0.18
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.42
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main._flood_at = Vector2(main.pod.global_position.x, main.pod.global_position.z)
			main._flood_age = Breath.FLOOD_SECONDS * 0.3
		"silhouettes":
			# v13 Z1: a landmark 260 m off across the grey plain, a dark shape against the haze.
			var shapes: Array[Dictionary] = main._shapes.filter(func(s: Dictionary) -> bool: return s.name in ["Mesa", "Arch", "Spire"])
			shapes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.at as Vector2).length() < (b.at as Vector2).length())
			var at: Vector2 = shapes[0].at
			var from := at + (Vector2(6, -4) - at).normalized() * 260.0
			main.player.global_position = Vector3(from.x, main.terrain_gen.height(from.x, from.y) + 0.3, from.y)
			main.player.view_yaw = atan2(at.x - from.x, at.y - from.y) + PI
			main.player.view_pitch = -0.05
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.45
		"arrived":
			# Step out onto the new world and look around.
			if main.player.piloting != null:
				var sb := main.player.piloting
				main.player.leave_ship()
				sb.global_position = main.player.global_position + Vector3(8, 4, -8)
			var at := Vector3(30, 0, 30)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = 2.4
			main.player.view_pitch = -0.12
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.4
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
		"system_map":
			# v14 PT15: the system map, each world's suit danger, boss and places listed before the flight.
			main.system_map.open(main.save.body, 4000.0)
		"trade":
			main.player.inventory = {"uranium_ore": 12, "iron_ingot": 40, "queen_gland": 1, "chitin": 9, "credits": 60}
			main.trade.open(main.player.inventory)
		"paused":
			if not main.pause.visible:
				main.pause.show_hardship(main.save.difficulty, main.save.tuning)
				main.pause.toggle()
		"map":
			# A walk out to the canyons and back, as if explored.
			for i in 60:
				var t := i / 60.0
				Explore.reveal(main.explored, lerpf(0.0, 520.0, t), lerpf(0.0, 380.0, t) + sin(t * 9.0) * 60.0, Explore.SIGHT)
			for b: String in main.altars:
				var a: Altar = main.altars[b]
				Explore.reveal(main.explored, a.global_position.x, a.global_position.z, 150.0)
			# v13 Z1: the shapes seen from afar on the way, questions where the walk didn't reach.
			for sh: Dictionary in main._shapes:
				if (sh.at as Vector2).length() < 900.0 and not main.save.sighted.has(sh.id):
					main.save.sighted.append(sh.id)
			main.world_map.open(main.explored, main._map_markers(), main._last_colour_spots, Breath.world_colour(main.planet))
		"wreck":
			var w: Wreck = main.wrecks[main.wrecks.keys()[0]].node
			var at := w.global_position + Vector3(14, 0, 10)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			var look := w.global_position - at
			main.player.view_yaw = atan2(-look.x, -look.z) + 0.25
			main.player.view_pitch = -0.2
			main.sky.time = SkyCycle.DAY_SECONDS * 0.7
		"lake":
			main.planet = {"heat": 32000.0, "pressure": 32000.0, "oxygen": 16000.0}
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
			main.sky.time = SkyCycle.DAY_SECONDS * 0.4
			_stand_on_shore(main)
		"rover":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(-25, 0, 25)
				var sb := ShipBody.new()
				sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 2.5, at.z)
				for x in range(-1, 2):
					for z in range(-1, 2):
						sb.ship.add(Vector3i(x, 0, z), "armor")
				sb.ship.add(Vector3i(0, 1, 0), "cockpit")
				sb.ship.add(Vector3i(0, 1, 1), "cargo")
				sb.ship.add(Vector3i(0, 0, 2), "connector")
				for c: Vector3i in [Vector3i(-2, 0, -1), Vector3i(2, 0, -1), Vector3i(-2, 0, 1), Vector3i(2, 0, 1)]:
					sb.ship.add(c, "wheel")
				main._add_ship(sb)
				main.player.board(sb)
				sb.piloted = true
				main.player.view_pitch = -0.3
		"ship_short":
			# A drill ship with a flat battery, flown: the red SHIP POWER SHORT readout and the hint on what to build.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.42
			main.save.told.erase("ship_power")
			var at := main.player.global_position + Vector3(-25, 0, 25)
			var sb := ShipBody.new()
			sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 2.5, at.z)
			for x in range(-1, 2):
				for z in range(-1, 2):
					sb.ship.add(Vector3i(x, 0, z), "armor")
			sb.ship.add(Vector3i(0, 1, 0), "cockpit")
			sb.ship.add(Vector3i(1, 1, 0), "battery")
			sb.ship.add(Vector3i(0, -1, 0), "ship_drill", 3)
			main._add_ship(sb)
			main.player.board(sb)
			sb.piloted = true
			main.player.view_pitch = -0.3
		"worn":
			main._pose_for_shot("rover")
			var sb: ShipBody = main.ships[0]
			for c: Vector3i in [Vector3i(1, 0, 1), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 1, 1)]:
				sb.damage(c, Ship.block_hp(sb.ship.blocks[c].kind) * (0.3 + 0.2 * c.x + 0.2 * c.y))
		"cockpit", "ship_detail":
			# v12 ships' looks. cockpit: the pilot's seat view through the canopy, the console's screens lit.
			# ship_detail: a parked lander at dusk from the front quarter: gear down with its hazard lamps, a
			# connector, nav lights red and green, one armour block worn to sparking.
			main.sky.time = SkyCycle.DAY_SECONDS * (0.42 if shot == "cockpit" else 0.74)
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(-4, 0, -10)
				var sb := ShipBody.new()
				sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + Ship.BLOCK * 1.2, at.z)
				sb.ship.add(Vector3i(0, 1, 0), "cockpit")
				for c: Vector3i in [Vector3i(-1, 0, 0), Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)]:
					sb.ship.add(c, "armor")
				sb.ship.add(Vector3i(0, 1, 1), "connector")
				sb.ship.add(Vector3i(-1, -1, 0), "landing_gear")
				sb.ship.add(Vector3i(1, -1, 0), "landing_gear")
				sb.ship.add(Vector3i(0, -1, 1), "hydrogen_thruster", 3)
				main._add_ship(sb)
				sb.freeze = true
				sb.damage(Vector3i(1, 0, 0), sb.ship.hp("armor") * 0.8)
			var ship: ShipBody = main.ships[0]
			if shot == "cockpit":
				main.player.rig.visible = false
				var cam := Camera3D.new()
				cam.fov = 78.0
				ship.add_child(cam)
				var size := ship.ship.cell_size()
				cam.position = Vector3(0, size * 1.38, size * 0.14)
				cam.rotation = Vector3(-0.32, 0, 0)
				cam.current = true
			else:
				var front := ship.global_position + Vector3(9, 0, -9)
				main.player.global_position = Vector3(front.x, main.terrain_gen.height(front.x, front.z) + 0.3, front.z)
				var look := ship.global_position - main.player.global_position
				main.player.view_yaw = atan2(-look.x, -look.z)
				main.player.view_pitch = -0.05
		"liftoff":
			# A ship climbing on its thrusters, seen from the chase camera.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.45
			if main.ships.is_empty():
				var at := main.player.global_position + Vector3(-20, 0, 20)
				var sb := ShipBody.new()
				sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 9.0, at.z)
				sb.ship.add(Vector3i(0, 0, 0), "cockpit")
				sb.ship.add(Vector3i(0, 0, 1), "hydrogen_tank")
				sb.ship.add(Vector3i(1, 0, 0), "gyro")
				sb.ship.add(Vector3i(-1, 0, 0), "battery")
				for c: Vector3i in [Vector3i(0, -1, 0), Vector3i(0, -1, 1), Vector3i(1, -1, 0), Vector3i(-1, -1, 0)]:
					sb.ship.add(c, "hydrogen_thruster", 3)
				sb.ship.add(Vector3i(0, 0, 2), "ion_thruster", 4)
				sb.h2 = 4000.0
				# v14 V3: its battery full, or the thrusters have no power to burn and show no flame.
				sb.charge = sb.ship.battery_capacity()
				main._add_ship(sb)
				main.player.board(sb)
				sb.piloted = true
			# v14 V3: the keys held down, as a pilot lifting off would: the cockpit reads them every frame, so an
			# input set once is gone the next, the flames out with it; and an unfocused (off-screen) window lets
			# go of held keys, so they're pressed again before each physics step.
			main.get_tree().physics_frame.connect(func() -> void:
				Input.action_press("jump")
				Input.action_press("move_forward"))
			# No hint box over the ship.
			for id: String in Hints.TEXTS:
				main.save.told.append(id)
			# From a little below, where the flames under its thrusters show.
			main.player.view_pitch = 0.2
		"rocks":
			# The nearest iron outcrop (art/rocks.glb), up close beside the pilot, other rocks behind it.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.38
			var best := Vector3.INF
			for body: Node3D in main.nodes.get_children():
				if body.get_meta("kind") == "iron" and body.global_position.distance_to(main.player.global_position) < best.distance_to(main.player.global_position):
					best = body.global_position
			assert(best != Vector3.INF, "rocks shot: no iron outcrop loaded near the player")
			var at := best + Vector3(3.5, 0, 2)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(-(best.x - at.x), -(best.z - at.z)) + 0.4
			main.player.view_pitch = -0.2
		"airlock":
			# The base's airlock, in its east wall, from a few metres out and a little to the side.
			main._pose_for_shot("base")
			var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
			var door := Vector3((c.x + 3) * VoidBuild.CELL, 0, (c.y + 0.5) * VoidBuild.CELL)
			var at := door + Vector3(3, 0, -2)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(-(door.x - at.x), -(door.z - at.z)) + 0.45
			main.player.view_pitch = -0.15
		"airlock_open":
			# v12: the pilot at the base's airlock, its door cycled open, the air curtain shimmering in it.
			main._pose_for_shot("base")
			var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
			var door := Vector3((c.x + 3) * VoidBuild.CELL, 0, (c.y + 0.5) * VoidBuild.CELL)
			var at := door + Vector3(1.6, 0, 0)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(-(door.x - at.x), -(door.z - at.z)) + 0.35
			main.player.view_pitch = -0.1
			main.player.view.set_profile(FollowCamera.TARGET_HEIGHT, 3.2)
		"build_rise":
			# v12: a wall halfway up, its band of light climbing it, held there for the shot.
			main._pose_for_shot("base")
			var c := VoidBuild.cell_of(Vector3(-24, 0, 24))
			var key := "h:%d:%d" % [c.x + 1, c.y - 3]
			var cell := "cell:%d:%d" % [c.x + 1, c.y - 3]
			var y := main.base.level_for(cell, main._cell_ground(cell))
			main.base.place(key, "wall", y)
			var tween := main.base.rise(key)
			if tween:
				tween.custom_step(Base.RISE_SECONDS * 0.45)
				tween.pause()
			var mid := Vector3((c.x + 1.5) * VoidBuild.CELL, 0, (c.y - 3) * VoidBuild.CELL)
			var at := mid + Vector3(1.0, 0, -4.5)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(-(mid.x - at.x), -(mid.z - at.z))
			main.player.view_pitch = -0.15
		"base_night":
			main._pose_for_shot("base")
			main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.9
		"night":
			# Facing east, where Cinder rides high before dawn.
			main.sky.time = SkyCycle.DAY_SECONDS * 0.02
			main.player.view_yaw = -1.35
			main.player.view_pitch = 0.5
		"dusk":
			main.sky.time = SkyCycle.DAY_SECONDS * 0.72
			main.player.view_yaw = -1.2
			main.player.view_pitch = -0.15


## v13 Y3: the journal's stills (StageMoments.still), no HUD and no pilot. A stage's is the plain from by
## the pod at mid-morning with the planet just into that stage; a log's is where that kind of Holder writing
## lies (a wreck, a probe, a vault). Taken by tools/cards.sh.
## Stand on a shore at the planet's water level: the first ground just above the water, looking out over it.
static func _stand_on_shore(main: Main) -> void:
	var best := StageMoments.shore(main.terrain_gen, float(Terraform.atmosphere(main.planet).water_level))
	if best != Vector3.ZERO:
		main.player.global_position = best + Vector3(0, 0.3, 0)
		main.player.view_yaw = atan2(best.x, best.z) + PI
		main.player.view_pitch = -0.25


static func _card(main: Main, card: String) -> void:
	main.hud.visible = false
	main.sky.time = floorf(main.sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.42
	match card:
		"log_wreck":
			pose(main, "wreck")
			main.hud.visible = false
		"log_vault":
			pose(main, "vault_guards")
			main.hud.visible = false
		"log_probe":
			var near: Dictionary = {}
			for p: Dictionary in main.points.points:
				if p.kind == "probe" and (near.is_empty() or Vector2(p.x, p.z).length() < Vector2(near.x, near.z).length()):
					near = p
			var at := Vector3(near.x + 7.0, 0, near.z + 6.0)
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 0.3, at.z)
			main.player.view_yaw = atan2(-(near.x - at.x), -(near.z - at.z))
			main.player.view_pitch = -0.15
		_:
			var stage := Terraform.STAGES.map(func(s: Array) -> String: return s[0]).find(card)
			var p := {"heat": 1.0, "pressure": 1.0, "oxygen": 1.0, "biomass": 1.0}
			while Terraform.stage_index(p) < stage:
				for k: String in p:
					p[k] = float(p[k]) * 1.05
			main.planet = p
			# Over the lowest ground near the pod, where the water gathers as the stages come: every stage seen
			# from the same place, so the cards show the change.
			var low := Vector2.ZERO
			var low_h := INF
			for i in range(-12, 13):
				for j in range(-12, 13):
					var q := Vector2(i, j) * 40.0
					var h := main.terrain_gen.height(q.x, q.y)
					if h < low_h:
						low_h = h
						low = q
			var at := low + (Vector2(6, -4) - low).normalized() * 45.0
			# v14 Z3: from the Lakes on the water stands over the low ground: step back onto dry land.
			var level := float(Terraform.atmosphere(main.planet).water_level)
			var away := (at - low).normalized()
			while main.terrain_gen.height(at.x, at.y) < level + 2.0 and (at - low).length() < 1500.0:
				at += away * 10.0
			main.player.global_position = Vector3(at.x, main.terrain_gen.height(at.x, at.y) + 0.3, at.y)
			main.player.view_yaw = atan2(-(low.x - at.x), -(low.y - at.y))
			main.player.view_pitch = -0.2
			# v14 Z3: where the stage shows. The lakes from a shore (the basins near the pod stay dry until
			# later); the plant stages over what was planted for them, grown, between you and the low ground.
			if card == "lakes":
				_stand_on_shore(main)
			elif StageMoments.PLANTED_CARDS.has(card):
				var near := StageMoments.TREES_NEAR if card == "trees" else 22.0
				for spot: Vector2 in StageMoments.planting(at, low, near):
					# On dry ground: drawn back toward you off the water (never into where trees would reach you).
					while main.terrain_gen.height(spot.x, spot.y) < level + 0.5 and spot.distance_to(at) > near * 0.85:
						spot = spot.move_toward(at, 4.0)
					var k := "device:%d:%d" % [floori(spot.x / VoidBuild.CELL), floori(spot.y / VoidBuild.CELL)]
					var kind := "tree_spreader" if card == "trees" else "vegetube"
					main.base.place(k, kind, main.base.level_for(k, main._cell_ground(k)), {"since": main.sky.time - float(Flora.SOURCES[kind].grow) * 2.0})
				main._life_timer = 0.0
			main._update_planet(0.0)
			main.sky.snap_atmosphere()
	main.player.rig.visible = false
