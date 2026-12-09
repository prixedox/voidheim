## A ship answers its pilot's keys wherever it is (v14 V3). Main held a player still over ground whose
## collision wasn't built yet, so they wouldn't fall through, and a pilot too: a ship boarded out there only
## hovered, its keys ignored and its flames never lit for a lift.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 60:
		await tree.process_frame
	var at := m.player.global_position + Vector3(400, 0, 400)
	if m.terrain.has_collision_at(at.x, at.z):
		return "the ground 565 m off already has collision; this check needs it not built"
	var sb := ShipBody.new()
	sb.position = Vector3(at.x, m.terrain_gen.height(at.x, at.z) + 9.0, at.z)
	sb.ship.add(Vector3i(0, 0, 0), "cockpit")
	sb.ship.add(Vector3i(0, 0, 1), "hydrogen_tank")
	sb.ship.add(Vector3i(-1, 0, 0), "battery")
	for c: Vector3i in [Vector3i(0, -1, 0), Vector3i(0, -1, 1)]:
		sb.ship.add(c, "hydrogen_thruster", 3)
	sb.h2 = 4000.0
	m._add_ship(sb)
	sb.charge = sb.ship.battery_capacity()
	m.player.board(sb)
	sb.piloted = true
	var start := sb.global_position.y
	Input.action_press("jump")
	for i in 40:
		await tree.physics_frame
	Input.action_release("jump")
	var lit := (sb.get("_flames") as Array).filter(func(f: Node3D) -> bool: return f.visible).size()
	var rose := sb.global_position.y - start
	m.player.leave_ship()
	if rose < 2.0:
		return "holding jump, the ship rose %.1f m (its pilot's keys %s)" % [rose, sb.move_input]
	if lit == 0:
		return "the ship climbed with no flame lit"
	return ""
