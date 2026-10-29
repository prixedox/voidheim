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
	me.global_position = Vector3(81, me.global_position.y, 81)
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
	return ""
