extends TestCase


func test_spare_metres_count_the_way_home() -> void:
	var drain := Vitals.O2_DRAIN
	var air := Expedition.air_with_spares(100.0, 0, drain)
	check(is_equal_approx(air, 100.0 / drain), "air %.1f" % air)
	check(is_equal_approx(Expedition.air_with_spares(100.0, 2, drain), (100.0 + 2.0 * Expedition.CANISTER_AIR) / drain), "canisters don't count")
	check(Expedition.air_with_spares(100.0, 2, 0.0) == INF, "breathable air runs out")
	var spare := Expedition.spare(air, 5.0, 200.0)
	check(is_equal_approx(spare, air * 5.0 - 200.0), "spare %.0f" % spare)
	check(Expedition.spare(10.0, 5.0, 200.0) < 0.0, "10 s of air brings you 200 m home")
	check(Expedition.spare(INF, 5.0, 9999.0) == INF, "breathable air has a limit")


func test_a_spare_canister_goes_in_only_when_needed() -> void:
	check(Expedition.switch_canister(Vitals.AIR_CRITICAL - 1.0, 1), "no switch with the suit nearly empty")
	check(not Expedition.switch_canister(Vitals.AIR_CRITICAL - 1.0, 0), "switched in a canister you don't have")
	check(not Expedition.switch_canister(60.0, 3), "switched with a minute of air left")
	check(not Expedition.switch_canister(INF, 3), "switched while breathing freely")
	check(Expedition.CANISTER_AIR / Vitals.O2_DRAIN > Vitals.AIR_LOW, "a canister buys less than the low-air warning")


func test_rover_tank_feeds_the_suit_and_tops_up() -> void:
	var dt := 0.1
	var given := Expedition.tank_gives(Expedition.ROVER_TANK, 50.0, dt)
	check(is_equal_approx(given, Vitals.O2_REFILL * dt), "an empty-ish suit filled at %.2f, not breathable air's rate" % given)
	check(Expedition.tank_gives(Expedition.ROVER_TANK, 0.0, dt) == 0.0, "the tank spent air on a full suit")
	check(Expedition.tank_gives(Expedition.ROVER_TANK, 0.3, dt) == 0.3, "the tank overfilled the suit")
	check(Expedition.tank_gives(0.5, 50.0, dt) == 0.5, "the tank gave more air than it holds")
	check(Expedition.tank_gives(0.0, 50.0, dt) == 0.0, "an empty tank gave air")
	var tank := 0.0
	for i in 30:
		tank = Expedition.tank_topped(tank, 1.0)
	check(tank == Expedition.ROVER_TANK, "half a minute by a relay left the tank at %.1f" % tank)
	check(Expedition.ROVER_TANK > 2.0 * Expedition.CANISTER_AIR, "a full tank holds less than two canisters")


func test_rover_is_wheels_without_thrusters() -> void:
	var s := Ship.new()
	s.add(Vector3i(0, 0, 0), "cockpit")
	check(not s.is_rover(), "a cockpit alone counts as a rover")
	s.add(Vector3i(1, 0, 0), "wheel")
	check(s.is_rover(), "a cockpit on a wheel isn't a rover")
	s.add(Vector3i(0, -1, 0), "atmo_thruster", 3)
	check(not s.is_rover(), "a ship that flies counts as a rover")
