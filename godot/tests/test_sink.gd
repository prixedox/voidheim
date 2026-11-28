extends TestCase


## The sink pays more for made things than raw ones, and takes all it's fed; chests fill up; the rapid
## belt is the fastest.
func test_sink_and_stores() -> void:
	check(Sink.value("iron_ore") == 1 and Sink.value("stone") == 1, "raw items aren't worth 1")
	check(Sink.value("iron_ingot") > Sink.value("iron_ore"), "an ingot is worth no more than ore")
	check(Sink.value("computer") > Sink.value("circuit") and Sink.value("motor") > Sink.value("rotor"), "deeper parts aren't worth more")
	for id: String in Sink.SHOP:
		check(Items.exists(id), "the shop sells unknown %s" % id)
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "sink", 1)
	var s: Dictionary = f.machines[Vector2i(0, 0)]
	check(f._accepts(s, "stone") and f._accepts(s, "computer"), "the sink refuses something")
	s.input = {"plate": 3, "stone": 2}
	f.run(0.2)
	check(s.input.is_empty() and f.credits == Sink.value("plate") * 3 + 2, "sink paid %d for %s" % [f.credits, s.input])
	f.add_machine(Vector2i(2, 0), "chest", 1)
	var c: Dictionary = f.machines[Vector2i(2, 0)]
	c.input = {"stone": Factory.STORE_CAP.chest}
	check(not f._accepts(c, "stone"), "a full chest took more")
	f.add_machine(Vector2i(4, 0), "big_chest", 1)
	check(f._accepts(f.machines[Vector2i(4, 0)], "stone") and Factory.STORE_CAP.big_chest > Factory.STORE_CAP.chest, "container no bigger")
	check(Factory.BELT_SPEEDS.rapid_belt > Factory.BELT_SPEEDS.fast_belt, "rapid belt not fastest")
	check(Sink.valid_credits(0) and Sink.valid_credits(12.0) and not Sink.valid_credits(-1) and not Sink.valid_credits(1.5) and not Sink.valid_credits("3"), "credit check wrong")
