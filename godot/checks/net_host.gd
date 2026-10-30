## Co-op, host side (run with --host): place a floor so the guest can tell it got this world, then wait
## for a guest to join and be seen; the guest's building must reach this world.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	# Before anything else, so a guest joining early still gets it.
	var gen: TerrainGen = main.get("terrain_gen")
	(main.get("base") as Base).place("cell:9:9", "floor", gen.height(19, 19) + 0.1)
	main.set("planet", {"heat": 777.0})
	var seen := false
	for i in 1200:
		await tree.create_timer(0.05).timeout
		if not Net.others.is_empty() and (tree.current_scene.get("_puppets") as Dictionary).size() == 1:
			seen = true
			break
	if not seen:
		return "no guest showed up within 60 s (others %s)" % [Net.others]
	# The guest builds a floor beside itself; it must appear here.
	for i in 400:
		await tree.create_timer(0.05).timeout
		if (main.get("base") as Base).pieces.has("cell:40:40"):
			break
	if not (main.get("base") as Base).pieces.has("cell:40:40"):
		return "the guest's floor never reached the host (pieces %s)" % [(main.get("base") as Base).pieces.keys()]
	# A crawler beside the guest: it strikes them once, then the guest fights it.
	var puppets: Dictionary = main.get("_puppets")
	var guest_rig: Node3D = puppets.values()[0]
	var c: Creature = main.call("spawn_creature", "crawler", guest_rig.global_position + Vector3(2, 0, 0))
	c.target = guest_rig
	await tree.create_timer(1.0).timeout
	main.call("_on_creature_struck", c, 20.0)
	for i in 600:
		await tree.create_timer(0.05).timeout
		if not is_instance_valid(c) or c.state == Creature.State.DEAD:
			break
	if is_instance_valid(c) and c.state != Creature.State.DEAD:
		return "the guest never killed the crawler (hp %s, last hit by %s)" % [c.hp, c.last_hit_by]
	# The guest builds a ship, boards it and climbs: here, the ship it flies must rise.
	var ships: Array = main.get("ships")
	var start_y := 0.0
	for i in 600:
		await tree.create_timer(0.05).timeout
		var flown := ships.filter(func(s: ShipBody) -> bool: return is_instance_valid(s) and s.pilot_peer != 0)
		if flown.is_empty():
			continue
		var sb: ShipBody = flown[0]
		if start_y == 0.0:
			start_y = sb.global_position.y
		elif sb.global_position.y > start_y + 3.0:
			# Stay up a little so the guest can finish its own checks.
			await tree.create_timer(4.0).timeout
			return ""
	return "the guest's ship never climbed here (ships %d, start %s)" % [ships.size(), start_y]
