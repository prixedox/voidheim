## Shields in the real game: a raised guard with an iron shield on the arm takes less of a blow and less
## stamina than a bare guard, and the shield shows on the pilot's left arm.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.physics_frame
	var from := player.global_position + Vector3(0, 0, -2)
	var taken := []
	for pack: Dictionary in [{}, {"iron_shield": 1}]:
		player.inventory = pack
		await tree.physics_frame
		player.vitals.health = 100.0
		player.vitals.stamina = 100.0
		# Guard raised a while ago: past the parry window, so it blocks.
		player.set("_guard_up", 1.0)
		var outcome: int = player.receive_hit(40.0, from)
		if outcome != VoidCombat.Outcome.BLOCKED:
			return "a raised guard with %s didn't block (outcome %d)" % [pack, outcome]
		taken.append([100.0 - player.vitals.health, 100.0 - player.vitals.stamina])
	player.set("_guard_up", -1.0)
	if taken[1][0] >= taken[0][0] or taken[1][1] >= taken[0][1]:
		return "the shield didn't help: bare %s, shield %s" % [taken[0], taken[1]]
	if player.rig.shield_shown() != "iron_shield":
		return "the shield isn't on the arm (%s)" % player.rig.shield_shown()
	return ""
