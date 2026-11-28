## Suit modules in the real game: one fitted from the craft panel's Fit at a time; a recycler slows the
## air, the jump jet boosts you once in the air, a module dropped from the pack comes out, and the fitted
## one goes with the save.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = {"air_recycler": 1, "jump_jet": 1}
	main.call("_on_fit", "air_recycler")
	await tree.physics_frame
	await tree.physics_frame
	if player.module != "air_recycler" or player.vitals.module_scale >= 1.0:
		return "recycler not fitted: %s, scale %s" % [player.module, player.vitals.module_scale]
	main.call("_on_fit", "jump_jet")
	if player.module != "jump_jet":
		return "fitting the jet didn't swap modules"
	player.vitals.stamina = 100.0
	player.velocity.y = 0.0
	player.jet()
	if player.velocity.y < Modules.JET_SPEED * 0.9 or player.vitals.stamina > 100.0 - Modules.JET_STAMINA + 0.1:
		return "the jet gave %s m/s for stamina left %s" % [player.velocity.y, player.vitals.stamina]
	main.call("_gather_save")
	if (main.get("save") as SaveData).module != "jump_jet":
		return "the save holds module %s" % (main.get("save") as SaveData).module
	player.inventory = {}
	await tree.physics_frame
	await tree.physics_frame
	if player.module != "":
		return "a module left the pack and stayed fitted"
	return ""
