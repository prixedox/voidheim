## The steel and glass pieces in the real game: a grated-floor room walled in steel and glass under a
## skylight holds air with a generator inside; swap a wall for a railing and it leaks. Every new piece is
## drawn with its model and stands solid where it should.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(10, 0, 0))
	var y := base.level_for("cell:%d:%d" % [c.x, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	var plan := {"cell:%d:%d" % [c.x, c.y]: "metal_floor", "roof:%d:%d" % [c.x, c.y]: "glass_roof",
		"h:%d:%d" % [c.x, c.y]: "metal_wall", "h:%d:%d" % [c.x, c.y + 1]: "glass_wall",
		"v:%d:%d" % [c.x, c.y]: "metal_wall", "v:%d:%d" % [c.x + 1, c.y]: "airlock", "device:%d:%d" % [c.x, c.y]: "o2_generator"}
	for key: String in plan:
		base.place(key, plan[key], y)
	await tree.process_frame
	var inside := Vector3((c.x + 0.5) * VoidBuild.CELL, y + 1.0, (c.y + 0.5) * VoidBuild.CELL)
	if not base.breathable(inside):
		return "a steel and glass room with a generator holds no air"
	base.remove("v:%d:%d" % [c.x + 1, c.y])
	base.place("v:%d:%d" % [c.x + 1, c.y], "half_wall", y)
	await tree.process_frame
	if base.breathable(inside):
		return "a room behind a railing holds air"
	var nodes: Dictionary = base.get("_nodes")
	for key: String in ["cell:%d:%d" % [c.x, c.y], "roof:%d:%d" % [c.x, c.y], "h:%d:%d" % [c.x, c.y + 1], "v:%d:%d" % [c.x + 1, c.y]]:
		var n := nodes.get(key) as Node3D
		if n == null or n.find_children("*", "MeshInstance3D", true, false).is_empty() or n.find_children("*", "CollisionShape3D", true, false).is_empty():
			return "%s (%s) has no model or no collision" % [key, base.pieces[key].kind]
	# A doorway lets you through: a ray at chest height through its middle meets nothing.
	base.place("h:%d:%d" % [c.x + 3, c.y], "doorway", y)
	await tree.physics_frame
	await tree.physics_frame
	var mid := Vector3((c.x + 3.5) * VoidBuild.CELL, y + 1.2, c.y * VoidBuild.CELL)
	var q := PhysicsRayQueryParameters3D.create(mid + Vector3(0, 0, -1.5), mid + Vector3(0, 0, 1.5))
	if not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return "a doorway blocks the way through"
	var q2 := PhysicsRayQueryParameters3D.create(mid + Vector3(0.8, 0, -1.5), mid + Vector3(0.8, 0, 1.5))
	if player.get_world_3d().direct_space_state.intersect_ray(q2).is_empty():
		return "a doorway's post isn't solid"
	return ""
