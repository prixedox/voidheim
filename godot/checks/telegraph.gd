## Telegraphs in the real game: a boss winding up flares its eyes and paints its strike area on the ground;
## stepping out of that area before the strike lands means the strike misses.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	var queen: Creature = main.call("spawn_creature", "queen", player.global_position + Vector3(0, 0, -3.0))
	var marker: MeshInstance3D = queen.get("_strike_marker")
	if marker == null or marker.visible:
		return "the queen has no strike marker, or shows it before winding up"
	for i in 200:
		await tree.physics_frame
		if queen.state == Creature.State.WINDUP:
			break
	if queen.state != Creature.State.WINDUP:
		return "the queen never wound up (state %d)" % queen.state
	await tree.create_timer(float(queen.def.windup) * 0.5).timeout
	var eye: StandardMaterial3D = queen.get("_eye")
	if not marker.visible or eye.emission_energy_multiplier < 5.0:
		return "half-way through the wind-up: marker shown %s, eye glow %.1f" % [marker.visible, eye.emission_energy_multiplier]
	# Step well out of the painted area, behind it, and stay there through the strike.
	var behind := queen.global_position - queen.global_basis.z * 8.0
	player.global_position = Vector3(behind.x, gen.height(behind.x, behind.z) + 0.3, behind.z)
	var health := player.vitals.health
	for i in 120:
		await tree.physics_frame
		if queen.state != Creature.State.WINDUP:
			break
	if player.vitals.health < health:
		return "the strike hit outside its painted area (health %.0f → %.0f)" % [health, player.vitals.health]
	if marker.visible:
		return "the marker stayed up after the strike"
	return ""
