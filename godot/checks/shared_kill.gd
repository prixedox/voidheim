## v14 Q3: a kill counts in the journal of everyone who struck the creature (Journal.credited), not only
## whoever struck last: here, a creature you wounded and someone else finished still counts as your kill.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var gen: TerrainGen = main.get("terrain_gen")
	var at := player.global_position + Vector3(6, 0, 0)
	var c: Creature = main.call("spawn_creature", "crawler", Vector3(at.x, gen.height(at.x, at.z), at.z))
	await tree.physics_frame
	var before := int(save.stats.get("killed:crawler", 0.0))
	c.last_hit_by = main.multiplayer.get_unique_id()
	c.take_hit(5.0, player.global_position, 1.0)
	# Someone else lands the last blow.
	c.last_hit_by = 4242
	c.take_hit(1000.0, player.global_position, 1.0)
	await tree.process_frame
	if c.state != Creature.State.DEAD:
		return "the crawler didn't die"
	if int(save.stats.get("killed:crawler", 0.0)) != before + 1:
		return "a crawler you struck and someone else finished isn't in your journal"
	return ""
