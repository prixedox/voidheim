## Feet on slopes in the real game: crawlers, stalkers and the queen standing on steep ground keep every
## foot on it, neither floating over it nor sunk into it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot := steepest(gen, Vector2(60, 0), 40.0)
	player.global_position = Vector3(spot.x + 6.0, gen.height(spot.x + 6.0, spot.y) + 0.3, spot.y)
	await tree.create_timer(0.5).timeout
	var problems := []
	for kind: String in ["crawler", "stalker", "queen"]:
		var c: Creature = main.call("spawn_creature", kind, Vector3(spot.x, 0, spot.y))
		# A puppet only animates, so it stands still where it was put; on the hunt, so it stands square
		# rather than idling (sniffing dips the body, grooming lifts the front feet).
		c.puppet = true
		c.call("_enter", Creature.State.CHASE)
		c.global_position.y = gen.height(spot.x, spot.y)
		await tree.create_timer(1.0).timeout
		var legs: Array[Node3D] = c.get("_legs")
		var rest: Array[Vector3] = c.get("_foot_rest")
		var worst := 0.0
		for i in legs.size():
			var foot := legs[i].global_transform * (rest[i] - legs[i].position)
			worst = maxf(worst, absf(foot.y - gen.height(foot.x, foot.z)))
		if worst > 0.08 * float(c.def.size):
			problems.append("%s: a foot %.2f m off the ground" % [kind, worst])
		c.queue_free()
	return "; ".join(problems)


## The steepest ground within `radius` of `around` (x, z) on a 2 m grid, where a body would lean hard.
static func steepest(gen: TerrainGen, around: Vector2, radius: float) -> Vector2:
	var best := around
	var most := -1.0
	for x in range(-radius, radius + 1.0, 2.0):
		for z in range(-radius, radius + 1.0, 2.0):
			var p := around + Vector2(x, z)
			var slope := Vector2(gen.height(p.x + 1.0, p.y) - gen.height(p.x - 1.0, p.y), gen.height(p.x, p.y + 1.0) - gen.height(p.x, p.y - 1.0)).length() / 2.0
			if slope > most and slope < 0.6:
				most = slope
				best = p
	return best
