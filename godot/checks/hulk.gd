## The belt's creatures in the real game: the Hulk Core stands up in the warship's gunmetal and blue, a
## boss with its strike marker; cut down it drops its core; a Shard Mite and a Hulk Drone come up too.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for kind: String in ["shard_crawler", "hulk_stalker"]:
		var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(12, 0, 0))
		if c == null or c.max_hp != float(Creatures.DEFS[kind].hp):
			return "%s didn't come up whole" % kind
		c.queue_free()
	var core: Creature = main.call("spawn_creature", "hulk_core", player.global_position + Vector3(0, 0, -14))
	await tree.process_frame
	if core.get("_strike_marker") == null:
		return "the Hulk Core has no strike marker, so it isn't a boss"
	player.inventory = {}
	core.take_hit(100000.0, player.global_position, 1.0)
	await tree.create_timer(1.0).timeout
	if Inventory.count(player.inventory, "hulk_core") != 1:
		return "the Hulk Core dropped %s" % [player.inventory]
	return ""
