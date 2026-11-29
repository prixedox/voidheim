extends TestCase
## Each region's signature place: placed by the seed where its region lies, clear of the landing site and
## the wrecks, with rich nodes the node cells hand out, warm vents and geysers on a shared beat.


func _gen(body: String) -> TerrainGen:
	return TerrainGen.new(7, body)


func test_features_sit_in_their_regions_off_the_landing_site() -> void:
	var gen := _gen("outhold")
	var fs := RegionFeatures.of(gen)
	check(fs.size() > 10, "only %d features on a world" % fs.size())
	check(RegionFeatures.of(gen) == fs, "features not the same twice for a seed")
	var kinds := {}
	for f: Dictionary in fs:
		kinds[f.kind] = true
		check(RegionFeatures.BY_REGION[gen.region(f.x, f.z)] == f.kind, "%s at %s isn't in its region" % [f.kind, Vector2(f.x, f.z)])
		check(Vector2(f.x, f.z).length() >= RegionFeatures.CLEAR, "a feature crowds the landing site")
		check((f.nodes as Array).size() == int(RegionFeatures.KINDS[f.kind].nodes), "%s has the wrong number of nodes" % f.kind)
		check((f.vents as Array).size() == int(RegionFeatures.KINDS[f.kind].vents), "%s has the wrong number of vents" % f.kind)
		for w: Dictionary in Wrecks.of(gen):
			check(Vector2(w.x, w.z).distance_to(Vector2(f.x, f.z)) >= RegionFeatures.KEEP, "a feature sits on a wreck")
	check(kinds.size() == 5, "not every region's feature turned up: %s" % [kinds.keys()])


func test_feature_nodes_come_out_of_the_node_cells() -> void:
	var gen := _gen("outhold")
	var f: Dictionary = RegionFeatures.of(gen).filter(func(d: Dictionary) -> bool: return d.kind == "cave")[0]
	check(RegionFeatures.rich_node("cave", "outhold", gen.region(f.x, f.z)) not in ["rock", ""], "a cave's nodes are plain rock")
	for n: Dictionary in f.nodes:
		var cell := Nodes.in_cell(gen, floori(float(n.x) / Nodes.CELL), floori(float(n.z) / Nodes.CELL))
		check(cell.any(func(d: Dictionary) -> bool: return d.id == n.id and d.kind == n.kind), "feature node %s missing from its cell" % n.id)
		check(str(n.id).length() <= 32, "feature node id too long to send: %s" % n.id)
	check(RegionFeatures.rich_node("grotto", "rime", TerrainGen.Region.ICE) == "crystal" and RegionFeatures.rich_node("geysers", "outhold", TerrainGen.Region.DUNES) == "sulphur", "rich nodes wrong")


func test_vents_warm_and_geysers_keep_a_beat() -> void:
	var gen := _gen("outhold")
	var f: Dictionary = RegionFeatures.of(gen).filter(func(d: Dictionary) -> bool: return d.kind == "geysers")[0]
	var v: Vector2 = f.vents[0]
	check(RegionFeatures.warms(gen, v + Vector2(2, 0)), "standing by a geyser isn't warm")
	check(not RegionFeatures.warms(gen, Vector2(0, 0)), "the landing site counts as warm")
	var on := 0
	for t in 1400:
		if RegionFeatures.erupting(f.id, 0, t * 0.1):
			on += 1
	check(absf(on / 1400.0 - RegionFeatures.BURST / RegionFeatures.PERIOD) < 0.02, "a geyser erupts %.2f of the time" % (on / 1400.0))
	check(RegionFeatures.at_spot(gen, Vector2(f.x, f.z)).id == f.id and RegionFeatures.at_spot(gen, Vector2(0, 0)).is_empty(), "at_spot wrong")


func test_system_map_lists_bosses_and_places() -> void:
	check("Rift Queen" in SolarSystem.highlights("outhold") and "Geyser Field" in SolarSystem.highlights("outhold"), "Outhold's highlights miss its boss or places: %s" % SolarSystem.highlights("outhold"))
	check("Hulk Core" in SolarSystem.highlights("shard_belt") and not ("Geyser" in SolarSystem.highlights("shard_belt")), "the belt's highlights wrong: %s" % SolarSystem.highlights("shard_belt"))
	check(SolarSystem.highlights("ring_station") == "", "the station has highlights")
