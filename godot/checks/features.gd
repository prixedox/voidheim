## Region features in the real game: every feature is built; standing on a geyser as it erupts throws you
## up and scalds you; its field is warm at night; the field's sulphur nodes are there to mine; and walking
## in names the place.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var field: FeatureField = main.get("feature_field")
	if field == null or field.get_child_count() == 0:
		return "no feature field built"
	var geysers := RegionFeatures.of(gen).filter(func(d: Dictionary) -> bool: return d.kind == "geysers")
	if geysers.is_empty():
		return "no geyser field on this world"
	var f: Dictionary = geysers[0]
	var vent: Dictionary = field.geysers.filter(func(g: Dictionary) -> bool: return g.id == f.id and int(g.i) == 0)[0]
	var top: Vector3 = vent.at
	# Wait for the clock to come round to just before an eruption, standing on the vent.
	var sky: Node = main.get("sky")
	var t := float(sky.get("time"))
	while RegionFeatures.erupting(f.id, 0, t):
		t += 0.5
	while not RegionFeatures.erupting(f.id, 0, t + 1.0):
		t += 0.1
	sky.set("time", t)
	player.global_position = top + Vector3(0.3, 0.5, 0)
	for i in 2:
		await tree.process_frame
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var health := player.vitals.health
	var low := player.global_position.y
	var high := low
	for i in 240:
		await tree.physics_frame
		high = maxf(high, player.global_position.y)
	if high < low + 3.0:
		return "the geyser didn't throw you up (rose %.1f m)" % (high - low)
	if player.vitals.health >= health:
		return "the geyser didn't scald you"
	if not (vent.plume as CPUParticles3D).emitting and RegionFeatures.erupting(f.id, 0, float(sky.get("time"))):
		return "the geyser erupts with no plume"
	var nodes: NodeField = main.get("nodes")
	var ids := {}
	for cell: Vector2i in nodes.get("_cells"):
		for body: Node in nodes.get("_cells")[cell]:
			ids[body.get_meta("node_id")] = true
	if not (f.nodes as Array).any(func(n: Dictionary) -> bool: return ids.has(n.id)):
		return "the geyser field's sulphur nodes aren't in the world"
	if not RegionFeatures.warms(gen, Vector2(top.x, top.z)):
		return "the geyser field isn't warm"
	if not (main.get("_features_seen") as Dictionary).has(f.id):
		return "walking in didn't name the geyser field"
	return ""
