extends TestCase


func test_the_flood_runs_out_to_the_horizon() -> void:
	check(Breath.flood_radius(-1.0) == 0.0 and Breath.flood_radius(0.0) == 0.0, "a flood before it began has reach")
	var half := Breath.flood_radius(Breath.FLOOD_SECONDS * 0.5)
	check(absf(half - Breath.FLOOD_REACH * 0.5) < 1.0, "half way, half the reach: %.1f" % half)
	check(Breath.flood_radius(Breath.FLOOD_SECONDS * 0.1) < Breath.FLOOD_REACH * 0.1, "it starts at full speed")
	check(Breath.flood_radius(Breath.FLOOD_SECONDS * 2.0) == Breath.FLOOD_REACH, "it doesn't stop at the horizon")
	check(Breath.FLOOD_REACH > Breath.SPOT_RADIUS * 20.0, "the flood is no wider than the pod's air")


func test_the_world_waits_for_the_flood() -> void:
	var breathing := {"heat": 1e9, "pressure": 1e9, "oxygen": 1e9, "biomass": 1e9}
	check(Breath.world_colour(breathing) == 1.0, "a breathable world isn't in full colour")
	check(Breath.flood_world(breathing, 2.0) < 1.0, "the world went over to colour before the flood ran")
	check(Breath.flood_world(breathing, Breath.FLOOD_SECONDS) == 1.0, "the world stays grey after the flood")
	check(Breath.flood_world(breathing, -1.0) == 1.0, "a world loaded breathing waits for a flood")
	var almost := {"heat": 1199000.0}
	check(Breath.world_colour(almost) <= Breath.FLOOD_HOLD, "terraforming left the flood little to bring: %.2f" % Breath.world_colour(almost))
	check(not Breath.flooding(-1.0) and Breath.flooding(0.0) and not Breath.flooding(Breath.FLOOD_SECONDS), "flooding")


func test_the_flood_begins_at_the_breathable_stage() -> void:
	var at := 0
	for i in Terraform.STAGES.size():
		if Terraform.STAGES[i][0] == "breathable":
			at = i
	check(Breath.floods_at(at - 1, at), "no flood as the air turns breathable")
	check(Breath.floods_at(0, Terraform.STAGES.size() - 1), "no flood when a jump skips past it")
	check(not Breath.floods_at(at, at + 1) and not Breath.floods_at(0, at - 1), "a flood at another stage")


func test_the_flood_is_drawn_even_among_many_spots() -> void:
	var spots: Array[Vector3] = []
	for i in Breath.MAX_SPOTS + 6:
		spots.append(Vector3(10.0 + i, 0.0, Breath.SPOT_RADIUS))
	spots.append(Vector3(400.0, 0.0, 900.0))
	var packed := Breath.pack_sized(spots, Vector2(30.0, 0.0))
	check(packed.any(func(p: Vector4) -> bool: return p.z == 900.0), "the flood fell out of the shader's spots")
