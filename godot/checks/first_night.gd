## The first night in the real game: at dusk on a new world the suit warns that night is coming, and with
## no heater or room the goal panel says to get warm until you are; the next dusk says nothing.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var hud: Hud = main.get("hud")
	var sky: SkyCycle = main.get("sky")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if save.difficulty == "ironman":
		return "the check world is Ironman, which warns of nothing"
	var gen: TerrainGen = main.get("terrain_gen")
	player.global_position = Vector3(40, gen.height(40.0, 0.0) + 0.3, 0)
	# Out on the ground the metres-to-spare hint comes first; let it, then clear the panel for dusk's.
	for i in 30:
		await tree.process_frame
	hud.clear_tips()
	sky.time = SkyCycle.DAY_SECONDS * (0.75 - SkyCycle.DUSK * 0.5)
	for i in 10:
		await tree.process_frame
	if hud.tip_showing() != Hints.TEXTS.night:
		return "dusk showed hint \"%s\", not the night warning" % hud.tip_showing()
	await tree.create_timer(1.2).timeout
	var goal: Label = hud.get("_goal")
	if not goal.text.begins_with("NIGHT"):
		return "with no heater or room the goal panel says \"%s\", not to get warm" % goal.text
	player.global_position = (main.get("pod") as Node3D).global_position + Vector3(0, 1.0, 0)
	await tree.create_timer(1.5).timeout
	if goal.text.begins_with("NIGHT"):
		return "warm in the pod, the goal panel still says to get warm"
	hud.clear_tips()
	sky.time += SkyCycle.DAY_SECONDS
	await tree.create_timer(0.5).timeout
	if hud.tip_showing() == Hints.TEXTS.night:
		return "the second dusk warned again"
	return ""
