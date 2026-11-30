extends TestCase

## v11 J9: factory pieces on upper storeys, and conveyor lifts between them.


## A chest full of stone on storey `from`, a belt into a lift standing on storey 0, and a belt out of
## the lift into a chest on storey `to`, all along +x.
func _lift_line(from: int, to: int) -> Factory:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 1, "", "", from)
	f.storey(from).machines[Vector2i(0, 0)].output = {"stone": 20}
	f.add_belt(Vector2i(1, 0), 1, Factory.BELT_SPEED, from)
	f.add_machine(Vector2i(2, 0), "lift", 1)
	f.add_belt(Vector2i(3, 0), 1, Factory.BELT_SPEED, to)
	f.add_machine(Vector2i(4, 0), "chest", 1, "", "", to)
	return f


func test_a_lift_carries_items_up_a_storey() -> void:
	var f := _lift_line(0, 1)
	f.run(40.0)
	var got := Inventory.count(f.machine_at(Vector2i(4, 0), 1).input, "stone")
	check(got == 20, "the upper chest got %d of 20 stone" % got)
	check(Inventory.count(f.census(), "stone") == 20, "stone appeared or vanished: %s" % [f.census()])
	check(f.machines.has(Vector2i(4, 0)) == false, "the upper chest landed on the ground storey")


func test_a_lift_carries_items_down_a_storey() -> void:
	var f := _lift_line(1, 0)
	f.run(40.0)
	var got := Inventory.count(f.machines[Vector2i(4, 0)].input, "stone")
	check(got == 20, "the ground chest got %d of 20 stone" % got)


## With no belt out of the lift the items wait in it, and then on the belt behind it: none are lost.
func test_a_lift_with_no_way_out_holds_its_items() -> void:
	var f := _lift_line(0, 1)
	f.remove(Vector2i(3, 0), 1)
	f.run(40.0)
	check(Inventory.count(f.census(), "stone") == 20, "stone lost: %s" % [f.census()])
	var lift := f.machine_at(Vector2i(2, 0))
	check(Inventory.count(lift.input, "stone") == Factory.LIFT_CAP, "a blocked lift holds %s" % [lift.input])
	var held := f.remove(Vector2i(2, 0))
	check(Inventory.count(held, "stone") == Factory.LIFT_CAP, "removing the lift lost what it held: %s" % [held])
	check(f.storey(1)._lift_tops.is_empty(), "the removed lift still reaches the storey above")


## A machine on an upper storey works like one on the ground: it draws power, makes things and counts them.
func test_an_upper_storey_line_runs() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 1, "", "", 2)
	f.storey(2).machines[Vector2i(0, 0)].output = {"iron_ore": 10}
	f.add_belt(Vector2i(1, 0), 1, Factory.BELT_SPEED, 2)
	f.add_machine(Vector2i(2, 0), "smelter_m", 1, "iron_ingot", "", 2)
	f.add_belt(Vector2i(3, 0), 1, Factory.BELT_SPEED, 2)
	f.add_machine(Vector2i(4, 0), "chest", 1, "", "", 2)
	check(is_equal_approx(f.demand(), Factory.MACHINES.smelter_m.power), "upper machines draw no power: %s" % f.demand())
	f.run(60.0)
	check(Inventory.count(f.machine_at(Vector2i(4, 0), 2).input, "iron_ingot") == 5, "upper chest: %s" % [f.machine_at(Vector2i(4, 0), 2).input])
	check(Inventory.count(f.produced, "iron_ingot") == 5, "what the upper storey made was not counted: %s" % [f.produced])
	check(f.belts.is_empty() and f.machines.is_empty(), "upper pieces leaked onto the ground storey")
	f.run(0.0)
	check(f.machine_at(Vector2i(4, 0), 3).is_empty(), "an empty storey has machines")


## Building: factory keys carry the level; upper factory pieces need a floor and the ground-only kinds
## stay down; a lift needs the cell over it clear and a storey above it.
func test_factory_pieces_on_storeys() -> void:
	check(VoidBuild.key_at("belt", Vector3(3.0, 3.0, 5.0), 1) == "fac:1:2:1", "factory key has no level")
	check(VoidBuild.key_at("belt", Vector3(3.0, 0.0, 5.0)) == "fac:1:2", "a ground factory key changed")
	var pieces := {"cell:1:2:1": {"kind": "floor"}}
	check(VoidBuild.blocked(pieces, "fac:1:2:1", "smelter_m") == "", "a smelter refused on an upper floor")
	check(VoidBuild.blocked(pieces, "fac:1:2:1", "miner") != "", "a miner allowed on an upper storey")
	check(VoidBuild.blocked(pieces, "fac:5:5:1", "belt") != "", "a belt allowed in the air")
	check(VoidBuild.blocked({}, "fac:5:5", "belt") == "", "a ground belt refused")
	check(VoidBuild.blocked({}, "fac:1:2:%d" % (VoidBuild.STOREYS - 1), "lift") != "", "a lift allowed past the top storey")
	pieces["fac:1:2"] = {"kind": "lift", "dir": 1}
	check(VoidBuild.blocked(pieces, "fac:1:2:1", "belt") != "", "a belt allowed in a lift's top")
	check(VoidBuild.blocked({"fac:1:2:1": {"kind": "belt", "dir": 0}}, "fac:1:2", "lift") != "", "a lift allowed under a belt")
	check(Milestones.tier_of("lift") > 0, "the lift is not opened by a tier")


## Saves keep storeys: upper pieces, stairs with the way they face, and an upper factory's contents.
func test_saves_keep_storeys() -> void:
	var s := SaveData.new()
	s.pieces = {"cell:1:2:1": {"kind": "floor", "y": 2.65}, "stair:1:0": {"kind": "stairs", "y": 0.05, "dir": 2},
		"fac:1:2:1": {"kind": "chest", "y": 2.65, "dir": 1}, "fac:0:2": {"kind": "lift", "y": 0.05, "dir": 1}}
	s.factory_items = {"fac:1:2:1": {"input": {"stone": 3}, "output": {}, "belt": []}}
	var r: Dictionary = SaveData.parse(s.to_json())
	check(r.data != null, "a save with storeys refused: %s" % r.get("error"))
	if r.data == null:
		return
	var back := r.data as SaveData
	check(back.pieces.size() == 4 and int(back.pieces["stair:1:0"].get("dir", -1)) == 2, "storeys lost: %s" % [back.pieces])
	check(back.factory_items["fac:1:2:1"].input.get("stone") == 3, "the upper chest's contents were lost")
	s.pieces = {"cell:1:2:%d" % VoidBuild.STOREYS: {"kind": "floor", "y": 0.0}}
	check(SaveData.parse(s.to_json()).data == null, "a storey past the top loaded")
