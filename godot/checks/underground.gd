## A player who ends up under the ground in the real game (a bad teleport, a slip through a seam) is
## put back on top rather than falling forever.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(20, 0, 0)
	player.global_position = Vector3(at.x, gen.height(at.x, at.z) - 12.0, at.z)
	await tree.create_timer(2.0).timeout
	var p := player.global_position
	var ground := gen.height(p.x, p.z)
	if p.y < ground - 0.5:
		return "player still %.1f m under the ground" % (ground - p.y)
	return ""
