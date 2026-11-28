extends TestCase


## A closed 2 × 1 room: floors, roofs, six walls, an airlock instead of one of them.
func _room() -> Dictionary:
	var p := {}
	for x in 2:
		p["cell:%d:0" % x] = "floor"
		p["roof:%d:0" % x] = "roof"
	for key: String in ["h:0:0", "h:1:0", "h:0:1", "h:1:1", "v:0:0"]:
		p[key] = "wall"
	p["v:2:0"] = "airlock"
	return p


func test_closed_room_is_sealed_and_needs_a_generator() -> void:
	var p := _room()
	var r := VoidBuild.rooms(p)
	check(r.size() == 1 and r[0].sealed and not r[0].air, "rooms: %s" % [r])
	p["device:1:0"] = "o2_generator"
	r = VoidBuild.rooms(p)
	check(r[0].air, "generator gave no air")
	check(VoidBuild.breathable(p, r, Vector3(1, 0, 1)), "inside not breathable")
	check(not VoidBuild.breathable(p, r, Vector3(5, 0, 1)), "outside breathable")


func test_a_gap_or_missing_roof_leaks() -> void:
	var p := _room()
	p["device:1:0"] = "o2_generator"
	p.erase("h:1:1")
	check(not VoidBuild.rooms(p)[0].air, "room with a missing wall holds air")
	p = _room()
	p["device:1:0"] = "o2_generator"
	p.erase("roof:0:0")
	check(not VoidBuild.rooms(p)[0].air, "room with a missing roof holds air")


func test_edge_keys_from_aim() -> void:
	check(VoidBuild.key_at("wall", Vector3(1.0, 0, 0.1)) == "h:0:0", "near -z edge")
	check(VoidBuild.key_at("wall", Vector3(1.0, 0, 1.9)) == "h:0:1", "near +z edge")
	check(VoidBuild.key_at("wall", Vector3(0.1, 0, 1.0)) == "v:0:0", "near -x edge")
	check(VoidBuild.key_at("wall", Vector3(1.9, 0, 1.0)) == "v:1:0", "near +x edge")
	check(VoidBuild.key_at("floor", Vector3(-0.5, 0, 3.1)) == "cell:-1:1", "cell of a negative point")


func test_piece_costs_are_items() -> void:
	for kind: String in VoidBuild.PIECES:
		for item: String in VoidBuild.PIECES[kind].cost:
			check(Items.exists(item), "%s costs unknown %s" % [kind, item])


## Steel and glass walls, a grated floor and a skylight seal like their stone kin; a railing leaks, and a
## doorway joins two rooms into one.
func test_material_pieces_and_open_edges() -> void:
	var p := {"cell:0:0": "metal_floor", "cell:1:0": "floor", "roof:0:0": "glass_roof", "roof:1:0": "roof", "device:1:0": "o2_generator"}
	for key: String in ["h:0:0", "h:0:1", "v:0:0"]:
		p[key] = "metal_wall"
	for key: String in ["h:1:0", "h:1:1", "v:2:0"]:
		p[key] = "glass_wall"
	check(VoidBuild.rooms(p).size() == 1 and VoidBuild.rooms(p)[0].air, "a steel and glass room holds no air: %s" % [VoidBuild.rooms(p)])
	p["v:2:0"] = "half_wall"
	check(not VoidBuild.rooms(p)[0].air, "a railing sealed the room")
	p["v:2:0"] = "glass_wall"
	p["v:1:0"] = "wall"
	check(VoidBuild.rooms(p).size() == 2, "a wall between the cells didn't split them")
	p["v:1:0"] = "doorway"
	check(VoidBuild.rooms(p).size() == 1 and VoidBuild.rooms(p)[0].air, "a doorway didn't join the rooms")


## Every piece can be picked from the build menu's pages, once.
func test_build_menu_lists_every_piece() -> void:
	var order := VoidBuild.MENU
	for kind: String in VoidBuild.PIECES:
		check(order.count(kind) == 1, "the build menu lists %s %d times" % [kind, order.count(kind)])
