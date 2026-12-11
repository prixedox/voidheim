## Verdance in the real game: a trip there lands on a world born alive (its terraforming already at
## Trees, fungus forests standing), whose spores clog the suit's filter day and night; its deposits lie
## about; a Vine Lurker waits hidden until you come close, and a Spore Bloater bursts as it dies, hurting
## you beside it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var sb := ShipBody.new()
	sb.position = Vector3(10, gen.height(10, 10) + SolarSystem.ESCAPE_ALTITUDE + 50.0, 10)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	main.call("travel", "verdance")
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	if there == main or there.get("save").body != "verdance":
		return "the world did not become Verdance"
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
	var spot := Vector3(80, g2.height(80.0, 40.0) + 0.3, 40)
	p2.global_position = spot
	for i in 900:
		await tree.process_frame
		if p2.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var planet: Dictionary = there.get("planet")
	if not Terraform.reached(planet, "trees") or Terraform.reached(planet, "breathable"):
		return "Verdance arrived at stage %s, not trees" % Terraform.stage_id(planet)
	if float(there.get("_native")) <= 0.0:
		return "Verdance has no native growth"
	(there.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 30.5
	for i in 3:
		await tree.physics_frame
	var gauge: String = ((there.get("hud") as Hud).get("_tags").heat as Label).text
	if gauge != "FILTER" or p2.chill <= 0.0:
		return "Verdance's noon: gauge %s, chill %s" % [gauge, p2.chill]
	var kinds := {}
	for cx in range(-12, 12):
		for cz in range(-12, 12):
			for n: Dictionary in Nodes.in_cell(g2, cx, cz):
				kinds[n.kind] = true
	for k: String in ["fungus", "resin", "titanium"]:
		if not kinds.has(k):
			return "no %s deposits near the landing: %s" % [k, kinds.keys()]
	# The lurker: hidden at 20 m, up at 5 m.
	var lurker: Creature = there.call("spawn_creature", "vine_stalker", spot + Vector3(20, 0, 0))
	await tree.physics_frame
	await tree.physics_frame
	if lurker.state != Creature.State.BURROW or lurker.collision_layer != 0:
		return "a Vine Lurker 20 m off isn't hidden: state %s" % lurker.state
	lurker.global_position = spot + Vector3(5, 0, 0)
	await tree.create_timer(0.5).timeout
	if lurker.state == Creature.State.BURROW:
		return "a Vine Lurker 5 m off stayed hidden"
	lurker.queue_free()
	# The bloater bursts.
	var bloater: Creature = there.call("spawn_creature", "bloat_crawler", spot + Vector3(2, 0, 0))
	await tree.physics_frame
	p2.vitals.health = p2.vitals.max_health
	var before := p2.vitals.health
	bloater.take_hit(9999.0, spot, 1.0)
	await tree.create_timer(0.3).timeout
	if p2.vitals.health >= before:
		return "a Spore Bloater died 2 m off and its burst didn't hurt (%s)" % p2.vitals.health
	return ""
