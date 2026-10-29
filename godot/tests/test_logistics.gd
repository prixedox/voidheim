extends TestCase


func _pad(items: Dictionary) -> Dictionary:
	return {"kind": "landing_pad", "input": items, "output": {}}


func test_no_fuel_no_launch() -> void:
	var pad := _pad({"iron_ingot": 100})
	check(Logistics.try_launch(pad, "outhold", "rime", 0.0, 999.0) == null, "launched without hydrogen")


func test_full_load_launches_and_takes_fuel() -> void:
	var cells := Logistics.cells_for("outhold", "rime")
	var pad := _pad({"iron_ingot": 200, "hydrogen_cell": cells + 1})
	var s: Variant = Logistics.try_launch(pad, "outhold", "rime", 100.0, 0.0)
	check(s != null, "full pad didn't launch")
	if s == null:
		return
	check(int(s.items.iron_ingot) == Logistics.CAPACITY, "carried %s" % [s.items])
	check(Inventory.count(pad.input, "iron_ingot") == 200 - Logistics.CAPACITY and Inventory.count(pad.input, "hydrogen_cell") == 1, "pad after launch %s" % [pad.input])
	check(float(s.arrive_at) == 100.0 + SolarSystem.trip_seconds("outhold", "rime"), "arrival time")


func test_small_loads_wait() -> void:
	var pad := _pad({"ice": 5, "hydrogen_cell": 10})
	check(Logistics.try_launch(pad, "outhold", "cinder", 0.0, 10.0) == null, "a small load launched at once")
	check(Logistics.try_launch(pad, "outhold", "cinder", 0.0, Logistics.WAIT) != null, "a small load never launched")


func test_delivery_goes_out_of_the_pad() -> void:
	var pad := _pad({})
	Logistics.deliver({"items": {"uranium_ore": 30}}, pad)
	check(Inventory.count(pad.output, "uranium_ore") == 30, "delivery: %s" % [pad.output])


func test_pad_passes_arrivals_onto_a_belt() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "landing_pad", 1)
	f.machines[Vector2i(0, 0)].output = {"uranium_ore": 3}
	f.add_belt(Vector2i(1, 0), 1)
	f.add_machine(Vector2i(2, 0), "chest", 1)
	f.run(10.0)
	check(Inventory.count(f.machines[Vector2i(2, 0)].input, "uranium_ore") == 3, "arrivals didn't leave the pad")
