## Suit breaches in the real game: a hard blow can crack the suit and air then drains faster outside, with
## vapour trailing; a Suit Patch takes a moment and seals it; a very hard landing always cracks it; a crack
## is saved.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	# A teleport onto ground whose collision isn't built yet pauses the pilot (and its air) until it is.
	await tree.process_frame
	await tree.process_frame
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(0.3).timeout
	player.inventory = {"hand_drill": 1, "suit_patch": 1}
	# Hard blows until one cracks it (each 70-damage blow does 0.8 of the time).
	for i in 20:
		player.vitals.health = 100.0
		player.receive_hit(70.0, player.global_position + Vector3(0, 1, -2))
		if player.vitals.breach > 0:
			break
	if player.vitals.breach == 0:
		return "twenty 70-damage blows never cracked the suit"
	player.vitals.health = 100.0
	player.vitals.oxygen = 90.0
	await tree.create_timer(1.0).timeout
	var lost := 90.0 - player.vitals.oxygen
	if lost < Vitals.O2_DRAIN * (1 + player.vitals.breach) * 0.8:
		return "a cracked suit lost only %.2f air in a second" % lost
	var vapour: CPUParticles3D = main.get("_vapour")
	if vapour == null or not vapour.emitting:
		return "no vapour from the cracked suit"
	main.call("_gather_save")
	if (main.get("save") as SaveData).breach != player.vitals.breach:
		return "the crack wasn't saved"
	if not player.start_patch():
		return "couldn't start patching with a patch in the pack"
	await tree.create_timer(VoidPlayer.PATCH_SECONDS + 0.3).timeout
	if player.vitals.breach != 0 or player.inventory.has("suit_patch"):
		return "patching left breach %d, pack %s" % [player.vitals.breach, player.inventory]
	if player.start_patch():
		return "patched a whole suit"
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 12.0, 0)
	player.velocity = Vector3.ZERO
	await tree.create_timer(1.8).timeout
	if player.vitals.breach == 0:
		return "a 12 m drop didn't crack the suit"
	return ""
