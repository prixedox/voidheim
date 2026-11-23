## Life in the real game: on a mossy planet a grown vegetube greens the ground around it and, from the
## Grass stage, plants grow there; far from any source nothing grows until the late stages.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.set("planet", {"heat": 150000.0, "pressure": 150000.0})
	var at := player.global_position + Vector3(6, 0, 0)
	var key := "device:%d:%d" % [floori(at.x / VoidBuild.CELL), floori(at.z / VoidBuild.CELL)]
	base.place(key, "vegetube", base.level_for(key, main.call("_cell_ground", key)), {"since": (main.get("sky") as SkyCycle).time - 5000.0})
	await tree.create_timer(3.0).timeout
	var sources: Array = main.call("life_sources")
	if sources.size() != 1:
		return "life sources: %s" % [sources]
	var life := Flora.life_at(at.x, at.z + 5.0, sources, main.get("planet"))
	if life < 0.9:
		return "life beside a grown vegetube is %s; sources %s, planet %s" % [life, sources, main.get("planet")]
	var veg: Vegetation = main.get("vegetation")
	var plants := 0
	for holder: Node in veg.get_children():
		for mm: Node in holder.get_children():
			plants += (mm as MultiMeshInstance3D).multimesh.instance_count
	if plants == 0:
		return "no plants grew around a grown vegetube at the Grass stage (%d patches)" % veg.get_child_count()
	return ""
