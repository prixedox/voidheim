## The airlock's door in the real game: shut with nobody near, sliding open as you walk up, shut again
## once you've gone.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(12, 0, 0))
	var key := "v:%d:%d" % [c.x, c.y]
	var door := Vector3(c.x * VoidBuild.CELL, 0, (c.y + 0.5) * VoidBuild.CELL)
	base.place(key, "airlock", gen.height(door.x, door.z))
	var away := door + Vector3(8, 0, 0)
	player.global_position = Vector3(away.x, gen.height(away.x, away.z) + 0.3, away.z)
	await tree.create_timer(1.0).timeout
	if not is_zero_approx(base.door_open(key)):
		return "the door stands %.2f open with nobody near" % base.door_open(key)
	var near := door + Vector3(1.5, 0, 0)
	player.global_position = Vector3(near.x, gen.height(near.x, near.z) + 0.3, near.z)
	# The lights blink amber for Base.CYCLE_SECONDS before the door parts (v12), then it slides.
	await tree.create_timer(Base.CYCLE_SECONDS + 0.15).timeout
	var partway := base.door_open(key)
	await tree.create_timer(1.0).timeout
	if partway <= 0.0 or partway >= 1.0 or not is_equal_approx(base.door_open(key), 1.0):
		return "walking up, the door didn't slide open (%.2f after the cycle and 0.15 s, %.2f after a second)" % [partway, base.door_open(key)]
	player.global_position = Vector3(away.x, gen.height(away.x, away.z) + 0.3, away.z)
	await tree.create_timer(1.0).timeout
	if not is_zero_approx(base.door_open(key)):
		return "the door stayed %.2f open after you left" % base.door_open(key)
	return ""
