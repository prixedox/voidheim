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


## Storeys: a key's level is its suffix, and a key with none is the ground storey (every key in an old save).
func test_storey_keys() -> void:
	check(VoidBuild.level_of("cell:1:2") == 0 and VoidBuild.level_of("h:-1:2:2") == 2, "levels read wrong")
	check(VoidBuild.at_level("cell:1:2", 1) == "cell:1:2:1" and VoidBuild.at_level("cell:1:2:1", 0) == "cell:1:2", "at_level wrong")
	check(VoidBuild.key_at("wall", Vector3(1.0, 0, 0.1), 1) == "h:0:0:1", "a wall's key on storey 1")
	check(VoidBuild.key_at("belt", Vector3(1.0, 0, 1.0), 2) == "fac:0:0:2", "a factory piece on storey 2 lost its level")
	check(VoidBuild.storey(10.0, 10.0) == 0 and VoidBuild.storey(12.6, 10.0) == 1 and VoidBuild.storey(11.3, 10.0) == 0, "storey of a height wrong")
	check(VoidBuild.storey(30.0, 0.0) == VoidBuild.STOREYS - 1, "storeys go past the top")


## A 3 × 1 ground floor walled round; on storey 1 a floor over its east cell, and stairs from its west
## cell climbing east into a stairwell over the first two cells, walled round and roofed.
func _two_storeys() -> Dictionary:
	var p := {"stair:0:0": "stairs", "device:2:0": "o2_generator", "cell:2:0:1": "floor"}
	for x in 3:
		p["cell:%d:0" % x] = "floor"
		p["roof:%d:0:1" % x] = "roof"
		for lv in 2:
			p[VoidBuild.at_level("h:%d:0" % x, lv)] = "wall"
			p[VoidBuild.at_level("h:%d:1" % x, lv)] = "wall"
	for lv in 2:
		p[VoidBuild.at_level("v:0:0", lv)] = "wall"
		p[VoidBuild.at_level("v:3:0", lv)] = "wall"
	return p


func test_a_floor_above_roofs_the_room_below() -> void:
	var p := _room()
	p["device:1:0"] = "o2_generator"
	p.erase("roof:0:0")
	p["cell:0:0:1"] = "floor"
	var r := VoidBuild.rooms(p)
	var ground: Array = r.filter(func(room: Dictionary) -> bool: return (room.spots as Array).has(Vector3i(1, 0, 0)))
	check(ground.size() == 1 and ground[0].air, "a floor above didn't roof the room: %s" % [r])
	check(VoidBuild.breathable(p, r, Vector3(1, 0, 1), 0), "the room under the floor isn't breathable")
	check(not VoidBuild.breathable(p, r, Vector3(1, 3, 1), 1), "the open floor above is breathable")


func test_stairs_join_two_storeys_into_one_room() -> void:
	var p := _two_storeys()
	var dirs := {"stair:0:0": 1}
	var r := VoidBuild.rooms(p, dirs)
	check(r.size() == 1 and r[0].sealed and r[0].air, "two storeys up the stairs aren't one aired room: %s" % [r])
	check(VoidBuild.breathable(p, r, Vector3(5, 3, 1), 1), "the upper floor isn't breathable")
	check(VoidBuild.breathable(p, r, Vector3(1, 3, 1), 1), "the stairwell isn't breathable")
	p.erase("v:3:0:1")
	check(not VoidBuild.rooms(p, dirs)[0].air, "a gap upstairs didn't leak the whole room")
	p = _two_storeys()
	p.erase("stair:0:0")
	r = VoidBuild.rooms(p, {})
	check(r.size() == 2, "without the stairs the storeys are still one room: %s" % [r])
	check(not VoidBuild.breathable(p, r, Vector3(5, 3, 1), 1), "the upper floor kept its air with the stairs gone")


func test_what_blocks_a_piece_on_a_storey() -> void:
	var p := {"cell:0:0": {"kind": "floor"}, "cell:1:0": {"kind": "floor"}, "roof:0:0": {"kind": "roof"}}
	check(VoidBuild.blocked(p, "cell:0:0:1", "floor") != "", "a floor went over a roof")
	check(VoidBuild.blocked(p, "cell:1:0:1", "floor") == "", "a floor over open walls was refused")
	check(VoidBuild.blocked(p, "cell:0:0:%d" % VoidBuild.STOREYS, "floor") != "", "built over the top storey")
	check(VoidBuild.blocked(p, "stair:0:0", "stairs", 1) != "", "stairs went under a roof")
	p.erase("roof:0:0")
	check(VoidBuild.blocked(p, "stair:0:0", "stairs", 0) != "", "stairs went onto one floor cell")
	check(VoidBuild.blocked(p, "stair:0:0", "ramp", 1) == "", "a ramp on two floor cells was refused")
	p["stair:0:0"] = {"kind": "ramp", "dir": 1}
	check(VoidBuild.blocked(p, "cell:1:0:1", "floor") != "", "a floor went over the stairwell")
	check(VoidBuild.blocked(p, "roof:1:0", "roof") != "", "a roof went over the stairs")
	check(VoidBuild.blocked(p, "device:1:0", "bed") != "", "a bed went on the stairs")
	check(VoidBuild.blocked(p, "stair:1:0", "stairs", 3) != "", "stairs went over stairs")
	p["cell:2:0:1"] = {"kind": "floor"}
	check(VoidBuild.blocked(p, "roof:2:0", "roof") != "", "a roof went under a floor")


func test_a_roof_shelters_from_snow() -> void:
	# v14 Z4: snow lies on what stands in the open, not under a roof or a floor above.
	var pieces := {"cell:2:3": {}, "device:2:3": {}, "roof:2:3": {}, "cell:5:5": {}, "wall:h:2:3": {}}
	check(VoidBuild.sheltered("cell:2:3", pieces), "a floor under a roof takes snow")
	check(VoidBuild.sheltered("device:2:3", pieces), "a machine under a roof takes snow")
	check(not VoidBuild.sheltered("roof:2:3", pieces), "a roof in the open takes no snow")
	check(not VoidBuild.sheltered("cell:5:5", pieces), "a floor in the open takes no snow")
	check(not VoidBuild.sheltered("wall:h:2:3", pieces), "a wall counts as under a roof")
	pieces["cell:2:3:1"] = {}
	check(VoidBuild.sheltered("roof:2:3", pieces), "a roof under the next storey's floor takes snow")
	check(not VoidBuild.sheltered("cell:2:3:1", pieces), "the upper storey's open floor takes no snow")


## v14 J1: aimed at nothing, the build rules say so instead of reading a cell out of "".
func test_no_place_aimed_at_is_blocked_not_an_error() -> void:
	for key: String in ["", "cell", "fac:3"]:
		check(VoidBuild.blocked({}, key, "floor") != "", "the key '%s' isn't blocked" % key)
	check(VoidBuild.blocked({}, "cell:0:0", "floor") == "", "a floor on open ground is blocked")
