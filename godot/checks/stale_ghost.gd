## The build ghost goes with build mode (v14 J1): a piece placed (or turned, or another picked) clears the
## ghost's key, and leaving build mode straight after left the old ghost standing in the world, tinted every
## frame for the key "" (a script error in VoidBuild.blocked each time).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.view_yaw = 0.0
	player.view_pitch = -1.0
	main.set("build_mode", true)
	main.set("_build_kind", "floor")
	for f in 10:
		await tree.process_frame
	if main.get("_ghost") == null:
		return "no ghost aimed at the ground in build mode"
	# What a placing or a rotate does to the ghost's key (Main.place_aimed, _unhandled_input), then build
	# mode left in the same frame.
	main.set("_ghost_key", "")
	main.set("build_mode", false)
	for f in 10:
		await tree.process_frame
	if main.get("_ghost") != null:
		return "out of build mode, the ghost still stands"
	main.set("build_mode", false)
	return ""
