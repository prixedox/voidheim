## Terraforming Cinder in the real game: the sunshade is only for Cinder; on Cinder, with its shade built up,
## the noon sun no longer cooks the suit and the lava fissures go dark.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if (main.call("_locked", "sunshade") as String) == "":
		return "a sunshade can be built on Outhold"
	var sb := ShipBody.new()
	sb.position = Vector3(10, gen.height(10, 10) + SolarSystem.ESCAPE_ALTITUDE + 50.0, 10)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	main.call("travel", "cinder")
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	if there == main or there.get("save").body != "cinder":
		return "the world did not become Cinder"
	var p2: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if p2.piloting != null:
			break
	there.call("interact")
	# Arriving high up, the first E only warns of the drop (v14 PT9): E again.
	if p2.piloting != null:
		there.call("interact")
	var g2: TerrainGen = there.get("terrain_gen")
	p2.global_position = Vector3(20, g2.height(20.0, 10.0) + 0.3, 10)
	for i in 2:
		await tree.process_frame
	for i in 900:
		await tree.process_frame
		if p2.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if (there.call("_locked", "sunshade") as String) != "":
		return "a sunshade can't be built on Cinder: %s" % there.call("_locked", "sunshade")
	(there.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 30.5
	for i in 3:
		await tree.physics_frame
		await tree.process_frame
	if p2.chill <= 0.0:
		return "Cinder's noon sun doesn't cook an unshaded suit"
	var planet: Dictionary = there.get("planet")
	planet["shade"] = Terraform.SHADE_ENDS
	there.set("planet", planet)
	for i in 70:
		await tree.process_frame
	if p2.chill > 0.0:
		return "a fully shaded Cinder still cooks the suit (%.2f)" % p2.chill
	var lava: float = (there.get("terrain") as Node).get("material").get_shader_parameter("lava")
	if lava > 0.05:
		return "Cinder's lava didn't crust over (%.2f)" % lava
	return ""
