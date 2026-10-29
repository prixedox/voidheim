extends TestCase


func test_placement_is_stable() -> void:
	var gen := TerrainGen.new(5)
	check(Nodes.in_cell(gen, 3, -7) == Nodes.in_cell(gen, 3, -7), "same cell placed differently")


func test_every_kind_appears_on_some_world_and_items_exist() -> void:
	var kinds := {}
	for body: String in ["outhold", "cinder", "rime"]:
		var gen := TerrainGen.new(SolarSystem.body_seed(20261029, body), body)
		for cx in range(-60, 60, 3):
			for cz in range(-60, 60, 3):
				for n: Dictionary in Nodes.in_cell(gen, cx, cz):
					kinds[n.kind] = true
					check(Vector2(n.x, n.z).length() <= TerrainGen.RADIUS, "node beyond the edge")
	check(kinds.size() == Nodes.KINDS.size(), "kinds placed: %s" % [kinds.keys()])
	for kind: String in Nodes.KINDS:
		for item: String in Nodes.KINDS[kind].drops:
			check(Items.exists(item), "%s drops unknown %s" % [kind, item])


func test_drops_are_fixed_per_node_and_in_range() -> void:
	var a := Nodes.drops("iron", "1:2:0")
	check(a == Nodes.drops("iron", "1:2:0"), "drops changed between calls")
	check(int(a.iron_ore) >= 2 and int(a.iron_ore) <= 4, "iron ore out of range: %s" % [a])


func test_landing_clearing_is_empty() -> void:
	var gen := TerrainGen.new(20261029)
	for cx in range(-1, 1):
		for cz in range(-1, 1):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				check(Vector2(n.x, n.z).length() >= 16.0, "node in the landing clearing at %s,%s" % [n.x, n.z])
