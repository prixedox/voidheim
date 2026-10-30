## Co-op, guest side (run with --join=127.0.0.1): the host's world arrives (with the floor the host
## placed); the host is drawn as a pilot; the host's planet values arrive; a floor I build goes through
## the host and back.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 1200:
		await tree.create_timer(0.05).timeout
		if Net.joined:
			break
	if not Net.joined:
		return "never received the host's world"
	# The world reloads as the host's; wait for it.
	for i in 200:
		await tree.process_frame
	var world := tree.current_scene
	var base: Base = world.get("base")
	if not base.pieces.has("cell:9:9"):
		return "the host's floor isn't in the world I got (pieces %s)" % [base.pieces.keys()]
	var drawn := false
	for i in 200:
		await tree.create_timer(0.05).timeout
		if (world.get("_puppets") as Dictionary).size() == 1:
			drawn = true
			break
	if not drawn:
		return "the host isn't drawn (others %s)" % [Net.others]
	# The host's planet arrives every second.
	for i in 100:
		await tree.create_timer(0.05).timeout
		if float((world.get("planet") as Dictionary).get("heat", 0.0)) == 777.0:
			break
	if float((world.get("planet") as Dictionary).get("heat", 0.0)) != 777.0:
		return "the host's planet values didn't arrive: %s" % [world.get("planet")]
	# Build a floor beside us: the host checks it and sends it back to everyone, us included.
	var me: Player = world.get("player")
	me.global_position = Vector3(81, (world.get("terrain_gen") as TerrainGen).height(81, 81) + 0.3, 81)
	await tree.create_timer(0.5).timeout
	world.call("do_op", {"op": "place", "key": "cell:40:40", "kind": "floor", "y": 1.0, "extra": {}})
	var back := false
	for i in 100:
		await tree.create_timer(0.05).timeout
		if (world.get("base") as Base).pieces.has("cell:40:40"):
			back = true
			break
	if not back:
		return "my floor never came back from the host"
	# Building half a kilometre away is refused by the host.
	world.call("do_op", {"op": "place", "key": "cell:300:300", "kind": "floor", "y": 1.0, "extra": {}})
	await tree.create_timer(1.5).timeout
	if (world.get("base") as Base).pieces.has("cell:300:300"):
		return "the host let me build out of reach"
	# The host's crawler appears beside us, strikes, and we kill it for its loot.
	var health := me.vitals.health
	var c: Creature = null
	for i in 200:
		await tree.create_timer(0.05).timeout
		var remote: Dictionary = world.get("remote_creatures")
		# Wild creatures can roam in too; the host's crawler is the one beside us.
		for r: Creature in remote.values():
			if r.global_position.distance_to(me.global_position) < 6.0:
				c = r
		if c != null:
			break
	if c == null:
		return "the host's crawler never showed up here"
	for i in 100:
		await tree.create_timer(0.05).timeout
		if me.vitals.health < health:
			break
	if me.vitals.health >= health:
		return "the crawler's blow never reached me"
	var hides := Inventory.count(me.inventory, "hide")
	for i in 20:
		if not is_instance_valid(c) or c.state == Creature.State.DEAD:
			break
		world.call("do_op", {"op": "hit", "cid": c.cid, "damage": 30.0})
		await tree.create_timer(0.3).timeout
	var looted := false
	for i in 60:
		await tree.create_timer(0.05).timeout
		if Inventory.count(me.inventory, "hide") > hides:
			looted = true
			break
	if not looted:
		return "killed the crawler but no loot came to me: %s" % [me.inventory]
	# Build a little ship beside us through the host, board it and climb.
	var gen: TerrainGen = world.get("terrain_gen")
	var at := Vector3(me.global_position.x + 6, gen.height(me.global_position.x + 6, me.global_position.z) + 4.0, me.global_position.z)
	world.call("do_op", {"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": "cockpit", "dir": 0, "at": at, "yaw": 0.0})
	var sb: ShipBody = null
	for i in 100:
		await tree.create_timer(0.05).timeout
		var ships: Array = world.get("ships")
		if not ships.is_empty():
			sb = ships[0]
			break
	if sb == null:
		return "my new ship never came back from the host"
	world.call("do_op", {"op": "ship_place", "sid": sb.sid, "cell": [0, -1, 0], "kind": "ion_thruster", "dir": 3})
	await tree.create_timer(1.0).timeout
	if sb.ship.blocks.size() != 2:
		return "the thruster didn't join my ship: %s" % [sb.ship.blocks]
	world.call("do_op", {"op": "board", "sid": sb.sid})
	await tree.create_timer(1.0).timeout
	if me.piloting != sb:
		return "boarding through the host didn't put me in the cockpit"
	var y0 := sb.global_position.y
	Input.action_press("jump")
	await tree.create_timer(3.0).timeout
	Input.action_release("jump")
	if sb.global_position.y < y0 + 3.0:
		return "flying through the host, my ship rose only %.2f m" % (sb.global_position.y - y0)
	return ""
