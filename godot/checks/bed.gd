## Beds in the real game: furniture stands in a room; E on a bed at night in an aired room sleeps you to
## morning while the factory runs on, Rested, which a save and Continue keep; after a fall you wake at the
## bed, not the pod.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var sky: SkyCycle = main.get("sky")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(12, 0, 0))
	var y := base.level_for("cell:%d:%d" % [c.x, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	for dx in 2:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "wall", y)
	base.place("v:%d:%d" % [c.x + 2, c.y], "wall", y)
	base.place("device:%d:%d" % [c.x, c.y], "bed", y)
	base.place("device:%d:%d" % [c.x + 1, c.y], "o2_generator", y)
	for k: String in ["table", "chair", "shelf", "lamp", "rug", "crystal_display", "meteor_display"]:
		var dk := "device:%d:%d" % [c.x + 4 + Base.FURNITURE.keys().find(k), c.y + 4]
		base.place(dk, k, y)
		if (base.get("_nodes")[dk] as Node).find_children("*", "MeshInstance3D", true, false).is_empty():
			return "%s has no model" % k
	var bed := "device:%d:%d" % [c.x, c.y]
	# Day: the bed is claimed but you don't sleep.
	sky.time = SkyCycle.DAY_SECONDS * 3.5
	main.call("_use_bed", bed)
	if (main.get("save") as SaveData).bed != bed or absf(sky.time - SkyCycle.DAY_SECONDS * 3.5) > 1.0:
		return "by day the bed wasn't claimed, or slept through the day"
	sky.time = SkyCycle.DAY_SECONDS * 4.0
	await tree.create_timer(0.5).timeout
	var night := sky.time
	main.call("_use_bed", bed)
	if sky.time - night < 60.0 or sky.daylight() < Rest.WAKE_LIGHT:
		return "sleeping at midnight in an aired room didn't reach morning: %s to %s, light %s" % [night, sky.time, sky.daylight()]
	# Sleeping rests you, by the room's comfort: a bed and a generator are comfort 2.
	if player.rested <= 0.0 or player.rested_comfort != 2:
		return "slept but not rested: %s at comfort %d" % [player.rested, player.rested_comfort]
	# Awake in that room for a while rests you too.
	player.rested = 0.0
	player.global_position = (base.get("_nodes")[bed] as Node3D).global_position + Vector3(VoidBuild.CELL, 0.8, 0)
	await tree.create_timer(Rest.REST_SECONDS + 3.0).timeout
	if player.rested <= 0.0:
		return "resting awake in a room with air and a bed didn't rest you (comfort %d)" % Rest.comfort(base.room_kinds(player.global_position))
	# Saved and continued (v14 PT11): still Rested, at the comfort it was earned at.
	var rested: float = player.rested
	main.call("_gather_save")
	var back: Dictionary = SaveData.parse((main.get("save") as SaveData).to_json())
	if back.data == null:
		return "the save didn't read back: %s" % back.error
	Main.carried = back.data
	tree.reload_current_scene()
	for i in 900:
		await tree.process_frame
		main = tree.current_scene
		if main is Main and main.get("player").process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player = main.get("player")
	base = main.get("base")
	if absf(player.rested - rested) > 5.0 or player.rested_comfort != 2:
		return "Rested lost across a save and Continue: %.0f s at comfort 2 saved, %.0f s at comfort %d loaded" % [rested, player.rested, player.rested_comfort]
	# A fall: you wake beside the bed.
	player.hurt_by = "fall"
	player.vitals.health = 0.0
	player.call("_die")
	await tree.create_timer(4.0).timeout
	var bed_at := (base.get("_nodes")[bed] as Node3D).global_position
	if player.global_position.distance_to(bed_at) > 3.0:
		return "woke %.1f m from the bed" % player.global_position.distance_to(bed_at)
	return ""
