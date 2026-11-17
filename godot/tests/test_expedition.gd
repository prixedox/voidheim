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
