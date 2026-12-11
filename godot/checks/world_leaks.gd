## A world change leaves nothing behind (v14 I1): flown to Verdance and back twice, the second round trip adds
## no node outside the tree (an orphan, never freed) to what the first left; nor objects by the hundred.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	await _awake(tree)
	await _round_trip(tree)
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	await _round_trip(tree)
	var more := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - orphans
	var grown := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects
	print("world_leaks: a round trip added %d orphan nodes and %d objects" % [more, grown])
	if more > 0:
		return "a round trip to Verdance left %d more nodes outside the tree" % more
	if grown > 1000:
		return "a round trip to Verdance left %d more objects" % grown
	return ""


func _round_trip(tree: SceneTree) -> void:
	await _fly(tree, "verdance")
	await _fly(tree, "outhold")


## Board a fresh ship above the pilot, travel to `body`, step out and wait until awake there.
func _fly(tree: SceneTree, body: String) -> void:
	var main := tree.current_scene
	var player: VoidPlayer = main.get("player")
	var sb := ShipBody.new()
	sb.position = player.global_position + Vector3(0, SolarSystem.ESCAPE_ALTITUDE + 50.0, 0)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	main.call("travel", body)
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	var p: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if p.piloting != null:
			break
	there.call("interact")
	# Arriving high up, the first E only warns of the drop (v14 PT9): E again.
	if p.piloting != null:
		there.call("interact")
	await _awake(tree)


func _awake(tree: SceneTree) -> void:
	for i in 1200:
		await tree.process_frame
		var p: VoidPlayer = tree.current_scene.get("player")
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for i in 120:
		await tree.process_frame
