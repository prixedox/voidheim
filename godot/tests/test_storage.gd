extends TestCase


func test_the_pack_pays_first_then_the_nearest_chest() -> void:
	var near := Vector2i(1, 0)
	var far := Vector2i(9, 0)
	var chests := [[near, {"plate": 2, "stone": 1}], [far, {"plate": 5}]]
	check((Storage.draw({"stone": 3}, {"stone": 3}, chests) as Dictionary).is_empty(), "drew from chests with the pack full")
	var got: Variant = Storage.draw({"plate": 4, "stone": 4}, {"stone": 3}, chests)
	check(got == {near: {"plate": 2, "stone": 1}, far: {"plate": 2}}, "drew %s" % [got])


func test_falling_short_draws_nothing() -> void:
	check(Storage.draw({"plate": 8}, {"plate": 1}, [[Vector2i.ZERO, {"plate": 6}]]) == null, "drew for a cost nobody can pay")


func test_pooled_counts_pack_and_chests() -> void:
	var all := Storage.pooled({"plate": 1}, [[Vector2i.ZERO, {"plate": 2}], [Vector2i.ONE, {"wire": 3}]])
	check(all == {"plate": 3, "wire": 3}, "pooled %s" % [all])


func test_quick_stack_moves_kinds_the_chest_holds_but_never_gear() -> void:
	var pack := {"iron_ore": 7, "stone": 3, "hand_drill": 1}
	var got := Storage.matching(pack, {"iron_ore": 1, "hand_drill": 1})
	check(got == {"iron_ore": 7}, "quick-stacked %s" % [got])


func test_unloading_keeps_gear_and_meals() -> void:
	var got := Storage.unload({"iron_ore": 7, "ration": 2, "hide_suit": 1, "plate": 0})
	check(got == {"iron_ore": 7}, "unloaded %s" % [got])


func test_a_chest_gives_no_more_than_it_holds() -> void:
	var got := Storage.clamp_to({"plate": 5, "wire": 2, "glass": 1}, {"plate": 3, "wire": 9})
	check(got == {"plate": 3, "wire": 2}, "clamped %s" % [got])


func test_guest_item_lists_are_checked() -> void:
	check(Storage.valid_items({"plate": 3, "wire": 2.0}), "refused a good list")
	for bad: Variant in [[], {"plate": 0}, {"plate": -2}, {"plate": 1.5}, {"unobtainium": 1}, {3: 1}, {"plate": "3"}]:
		check(not Storage.valid_items(bad), "accepted %s" % [bad])


func test_chests_on_every_storey_lend_nearest_first() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 0)
	f.storey(1).add_machine(Vector2i(2, 0), "chest", 0)
	f.storey(2).add_machine(Vector2i(40, 0), "chest", 0)
	f.storey(1).machines[Vector2i(2, 0)].input = {"plate": 3}
	var got := Storage.near(f, VoidBuild.cell_centre(Vector2i(2, 0)))
	check(got.map(func(c: Array) -> String: return c[0]) == ["fac:2:0:1", "fac:0:0"], "chests near %s" % [got])
	check(Storage.draw({"plate": 2}, {}, got) == {"fac:2:0:1": {"plate": 2}}, "didn't draw from the upper storey's chest")
