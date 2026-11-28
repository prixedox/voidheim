## Life after the air in the real game: at Breathable Air the biodome can be built and the insect hive
## can't; a biodome raises biomass; a fish farm is refused on dry land.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.set("planet", {"heat": 400000.0, "pressure": 400000.0, "oxygen": 300000.0, "biomass": 150000.0})
	if main.call("_locked", "biodome") != "":
		return "biodome locked at Breathable Air: %s" % main.call("_locked", "biodome")
	if main.call("_locked", "insect_hive") == "":
		return "insect hive open before Flowers"
	var c := VoidBuild.cell_of(player.global_position + Vector3(5, 0, 0))
	var key := VoidBuild.key_at("biodome", player.global_position + Vector3(5, 0, 0))
	base.place(key, "biodome", base.level_for(key, main.call("_cell_ground", key)), {})
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 0.5
	for i in 6:
		var pk := "fac:%d:%d" % [c.x + i, c.y + 4]
		base.place(pk, "solar_panel", base.level_for(pk, main.call("_cell_ground", pk)), {"dir": 0})
	var before: float = (main.get("planet") as Dictionary).biomass
	await tree.create_timer(2.0).timeout
	if float((main.get("planet") as Dictionary).biomass) - before < 50.0:
		return "a biodome added %s biomass in 2 s" % (float((main.get("planet") as Dictionary).biomass) - before)
	var dry := VoidBuild.key_at("fish_farm", player.global_position + Vector3(-5, 0, 0))
	if main.call("_over_water", dry):
		return "dry land by the landing counts as a lake"
	return ""
