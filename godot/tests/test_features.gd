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


## v14 PT15: before the flight the system map says each world's suit danger, what slows it and what refills
## it; it had said nothing of Cinder's sun or the Belt's cold.
func test_system_map_says_each_worlds_suit_danger() -> void:
	for body: String in Cold.BODY:
		var said := SolarSystem.highlights(body)
		check(said.contains("Suit: ") and said.contains(Cold.BODY[body].gauge) and said.contains("Cold Ward"), "%s's map line leaves out its danger: %s" % [body, said])
	check(SolarSystem.highlights("cinder").contains("by day") and SolarSystem.highlights("cinder").contains("Heater Coil") and not SolarSystem.highlights("cinder").contains("heater refills"), "Cinder's danger: %s" % SolarSystem.highlights("cinder"))
	check(SolarSystem.highlights("verdance").contains("Spore Filter"), "Verdance's danger: %s" % SolarSystem.highlights("verdance"))
	check(SolarSystem.highlights("shard_belt").contains("HEAT day and night") and SolarSystem.highlights("shard_belt").contains("or a heater"), "the Belt's danger: %s" % SolarSystem.highlights("shard_belt"))


## A canyon cave you walk into: its mouth faces downhill, the ground under its halls is levelled to its
## floor (the ground at its mouth) and runs back to the land no steeper than CAVE_SLOPE; its nodes lie in its
## halls (the region's ore, crystal in the grotto) and none of the plain ones in its rock; a den, when it has
## one, stands in the den; deep in, it is dark, by its mouth and outside it isn't. The same for every copy.
## No plants in a cave: the patch round a cave finds it, its chamber is in it, open land far off isn't.
func test_plants_keep_out_of_caves() -> void:
	var gen := _gen("outhold")
	var cave: Dictionary = RegionFeatures.of(gen).filter(func(d: Dictionary) -> bool: return d.kind == "cave")[0]
	var at := Vector2(cave.x, cave.z)
	var near := RegionFeatures.caves_near(gen, at - Vector2(8, 8), at + Vector2(8, 8))
	check(near.any(func(f: Dictionary) -> bool: return f.id == cave.id), "the patch round %s didn't find it" % cave.id)
	var chamber := RegionFeatures.to_world(cave, RegionFeatures.CAVE_HALLS[1][0])
	check(RegionFeatures.in_cave(near, chamber.x, chamber.y), "plants may grow in %s's chamber" % cave.id)
	var far := RegionFeatures.to_world(cave, Vector2(0, 60))
	check(not RegionFeatures.in_cave(near, far.x, far.y), "no plants 60 m out of %s's mouth" % cave.id)


func test_caves_are_carved_into_the_land() -> void:
	var gen := _gen("outhold")
	var caves := RegionFeatures.of(gen).filter(func(d: Dictionary) -> bool: return d.kind == "cave")
	check(caves.size() >= 3, "only %d caves" % caves.size())
	check(_gen("outhold").height(caves[0].x, caves[0].z) == gen.height(caves[0].x, caves[0].z), "a cave carves two copies differently")
	var dens := 0
	for f: Dictionary in caves:
		var floor_y := float(f.floor)
		for h: Array in RegionFeatures.halls(f):
			for t: float in [0.0, 0.5, 1.0]:
				var p := RegionFeatures.to_world(f, (h[0] as Vector2).lerp(h[1], t))
				check(absf(gen.height(p.x, p.y) - floor_y) < 0.01, "the ground in a hall of %s isn't its floor" % f.id)
		var mouth := RegionFeatures.to_world(f, RegionFeatures.CAVE_MOUTH + Vector2(0, 8))
		var back := RegionFeatures.to_world(f, Vector2(0, -30))
		check(absf(gen.height(mouth.x, mouth.y) - floor_y) <= 8.0 * RegionFeatures.CAVE_SLOPE + 0.01, "the land drops sheer in front of %s" % f.id)
		check(absf(gen.height(back.x, back.y) - floor_y) <= 20.0 * RegionFeatures.CAVE_SLOPE, "the land rises sheer behind %s" % f.id)
		for n: Dictionary in f.nodes:
			check(RegionFeatures.hall_gap(RegionFeatures.to_local(f, Vector2(n.x, n.z)), int(f.layout)) < -1.0, "node %s isn't well inside a hall" % n.id)
		check((f.nodes as Array).filter(func(n: Dictionary) -> bool: return n.kind == "crystal").size() == (RegionFeatures.CAVE_LAYOUTS[f.layout].crystal as Array).size(), "%s has no crystal" % f.id)
		var c := Vector2(f.x, f.z)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for n: Dictionary in Nodes.in_cell(gen, floori(c.x / Nodes.CELL) + dx, floori(c.y / Nodes.CELL) + dz):
					if not (n.id as String).begins_with(f.id + ":"):
						check(RegionFeatures.hall_gap(RegionFeatures.to_local(f, Vector2(n.x, n.z)), int(f.layout)) >= RegionFeatures.CAVE_WALL, "plain node %s inside %s" % [n.id, f.id])
		for g: Dictionary in f.den:
			dens += 1
			check(RegionFeatures.to_local(f, Vector2(g.x, g.z)).distance_to(RegionFeatures.halls(f)[3][0]) < 3.0, "a den creature stands outside the den")
			check(Creatures.vault_guards("outhold").has(g.kind), "%s isn't a fighter that walks" % g.kind)
		var deep := RegionFeatures.to_world(f, RegionFeatures.halls(f)[3][0])
		var lip := RegionFeatures.to_world(f, Vector2(0, 16.0))
		check(RegionFeatures.cave_dark(gen, Vector3(deep.x, floor_y + 1.0, deep.y)) == 1.0, "the den of %s isn't dark" % f.id)
		check(RegionFeatures.cave_dark(gen, Vector3(lip.x, floor_y + 1.0, lip.y)) == 0.0, "the mouth of %s is dark" % f.id)
		check(RegionFeatures.cave_dark(gen, Vector3(deep.x, floor_y + 20.0, deep.y)) == 0.0, "on top of %s is dark" % f.id)
	check(dens > 0, "no cave has a den")


## Caves differ: their layout is fixed by the id (both copies of a world agree), more than one layout turns
## up, and every layout's halls join up from the mouth.
func test_caves_vary_and_cap_their_halls() -> void:
	var seen := {}
	for g: String in ["outhold", "cinder", "rime"]:
		for f: Dictionary in RegionFeatures.of(_gen(g)).filter(func(d: Dictionary) -> bool: return d.kind == "cave"):
			seen[int(f.layout)] = true
			check(int(f.layout) == RegionFeatures.cave_layout(f.id), "%s's layout isn't its id's" % f.id)
	check(seen.size() >= 2, "every cave has the same layout")
	for n in RegionFeatures.CAVE_LAYOUTS.size():
		var halls: Array = RegionFeatures.CAVE_LAYOUTS[n].halls
		check(halls.size() == 6, "layout %d hasn't six halls" % n)
		# Each hall touches one before it, so you can walk from the mouth to every one.
		for i in range(1, halls.size()):
			var joined := false
			for j in i:
				var a: Array = halls[i]
				var b: Array = halls[j]
				for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
					var p := (a[0] as Vector2).lerp(a[1], t)
					var q := (b[0] as Vector2).lerp(b[1], clampf((p - b[0]).dot(b[1] - b[0]) / maxf(0.0001, (b[1] - b[0]).length_squared()), 0.0, 1.0))
					if p.distance_to(q) < float(a[2]) + float(b[2]):
						joined = true
			check(joined, "hall %d of layout %d joins nothing" % [i, n])


func test_a_wall_spot_another_hall_carved_is_open() -> void:
	# v14 V1: cave_b's main chamber wall at -0.9 rad is the den passage's open air (its vein floated there).
	var spot := Vector2(0.5, 0.0) + Vector2(cos(-0.9), sin(-0.9)) * 7.15
	check(RegionFeatures.hall_gap(spot, 1) < -0.3, "cave_b's passage doesn't open the chamber wall at %s" % spot)
	check(RegionFeatures.hall_gap(Vector2(0.5 - 7.15, 0.0), 1) > 0.0, "the chamber's west wall is open")


func test_veins_and_crystals_wear_lit_paint() -> void:
	# v14 S5: the models' own glowing Vein and Crystal showed as flat cut-outs in a cave's dark.
	var vein := FeatureField.paint("Vein")
	check(vein is ShaderMaterial, "a vein isn't painted with the shared surface shader")
	var crystal := FeatureField.paint("Crystal") as BaseMaterial3D
	check(crystal != null and crystal.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED, "a crystal isn't lit")
	check(crystal != null and crystal.emission_energy_multiplier <= 0.2, "a crystal glows so bright it reads flat")
	check(FeatureField.paint("Crystal") == crystal, "each crystal gets a material of its own")
	check(FeatureField.paint("Bone") == null, "a bone lost the model's own paint")
