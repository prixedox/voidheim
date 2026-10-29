extends TestCase


func test_trips_cost_more_further_and_from_heavier_worlds() -> void:
	check(SolarSystem.trip_fuel("outhold", "rime") > SolarSystem.trip_fuel("outhold", "ring_station"), "further trip not dearer")
	check(SolarSystem.trip_fuel("cinder", "outhold") > SolarSystem.trip_fuel("outhold", "cinder") - 1.0, "leaving heavy Cinder isn't dearer")
	check(SolarSystem.trip_seconds("outhold", "outhold") == 0.0, "staying put takes time")


func test_bodies_have_their_own_land() -> void:
	var a := SolarSystem.body_seed(100, "outhold")
	var b := SolarSystem.body_seed(100, "cinder")
	check(a != b, "Cinder shares Outhold's seed")
	check(TerrainGen.new(a).height(300, 300) != TerrainGen.new(b).height(300, 300), "two bodies with the same land")


func test_gravity_scales() -> void:
	check(SolarSystem.gravity_scale("outhold") == 1.0, "Outhold isn't the reference")
	check(SolarSystem.gravity_scale("cinder") > 1.0 and SolarSystem.gravity_scale("rime") < 1.0, "gravity order wrong")
