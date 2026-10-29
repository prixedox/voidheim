## Co-op, host side (run with --host): place a floor so the guest can tell it got this world, then wait
## for a guest to join and to be seen walking about.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: Player = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var gen: TerrainGen = main.get("terrain_gen")
	(main.get("base") as Base).place("cell:9:9", "floor", gen.height(19, 19) + 0.1)
	for i in 1200:
		await tree.create_timer(0.05).timeout
		if not Net.others.is_empty() and (tree.current_scene.get("_puppets") as Dictionary).size() == 1:
			# Stay up a little so the guest can finish its own checks.
			await tree.create_timer(4.0).timeout
			return ""
	return "no guest showed up within 60 s (others %s)" % [Net.others]
