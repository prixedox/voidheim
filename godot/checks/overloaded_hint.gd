## Over the carry limit the pilot is told why (v14 PT17): past VoidPlayer.CARRY_LIMIT stamina drains even
## standing still, so swings and sprints stop, and nothing used to say so. A pack just under the limit says
## nothing; one over it shows the overload hint once, and the stamina it drains is gone at rest.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var hud: Hud = main.get("hud")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if save.told.has("overloaded"):
		return "a new world already counts the overload hint as told"
	var stone := Items.weight("stone")
	# Just under the limit: nothing said, and stamina comes back at rest.
	player.inventory = {"stone": int(floor(VoidPlayer.CARRY_LIMIT / stone)) - 1}
	player.vitals.stamina = 50.0
	await tree.create_timer(0.5).timeout
	if save.told.has("overloaded") or hud.tip_showing() == Hints.TEXTS.overloaded:
		return "a pack of %.0f kg, under the %.0f kg limit, was told it's overloaded" % [Inventory.total_weight(player.inventory), VoidPlayer.CARRY_LIMIT]
	if player.vitals.stamina <= 50.0:
		return "stamina didn't come back at rest under the limit"
	# Over it: stamina drains at rest, and the hint says why.
	hud.clear_tips()
	player.inventory = {"stone": int(ceil(VoidPlayer.CARRY_LIMIT / stone)) + 20}
	player.vitals.stamina = 50.0
	await tree.create_timer(0.5).timeout
	if player.vitals.stamina >= 50.0:
		return "an overloaded pilot's stamina didn't drain at rest (%.0f)" % player.vitals.stamina
	if hud.tip_showing() != Hints.TEXTS.overloaded:
		return "an overloaded pack (%.0f kg) showed hint \"%s\", not the overload hint" % [Inventory.total_weight(player.inventory), hud.tip_showing()]
	if not save.told.has("overloaded"):
		return "the overload hint wasn't kept as told"
	return ""
