extends TestCase

const DEAD := {"heat": 0.0, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0}


## Values that just reach stage `id`, split like the game's own shots.
func _at(id: String) -> Dictionary:
	for st: Array in Terraform.STAGES:
		if st[0] == id:
			var ti: float = st[2] * 1.01
			return {"heat": ti * 0.4, "pressure": ti * 0.4, "oxygen": ti * 0.2, "biomass": ti * 0.2}
	return {}


func test_every_stage_trades_a_danger() -> void:
	check(Array(Hazards.dangers(DEAD)) == ["meteors", "dust_storms", "cold"], "dead moon: %s" % [Hazards.dangers(DEAD)])
	var rain := Hazards.dangers(_at("rain"))
	check(rain.has("lightning") and not rain.has("cold"), "first rain: %s" % [rain])
	check(Hazards.dangers(_at("lakes")).has("floods"), "lakes: %s" % [Hazards.dangers(_at("lakes"))])
	check(Hazards.dangers(_at("moss")).has("tough_fauna"), "moss: %s" % [Hazards.dangers(_at("moss"))])
	var before := Hazards.dangers(DEAD).size()
	for st: Array in Terraform.STAGES:
		check(Hazards.dangers(_at(st[0])).size() >= before - 1, "stage %s left the planet safe: %s" % [st[0], Hazards.dangers(_at(st[0]))])


func test_bolts_are_announced_and_seek_high_ground() -> void:
	var b := Hazards.bolts(5, 30)
	check(b.size() >= 15 and b.size() <= 50, "%d bolts in a window" % b.size())
	for bolt: Dictionary in b:
		check(float(bolt.at) - Hazards.BOLT_LEAD >= 30 * VoidWeather.WINDOW, "a bolt announced before its window")
		var d := (bolt.offset as Vector2).length()
		check(d >= Hazards.BOLT_NEAR and d <= Hazards.BOLT_FAR and d > Hazards.BOLT_RADIUS, "a bolt %.1f m off" % d)
	check(Hazards.seeks(Hazards.HIGH_GROUND) and not Hazards.seeks(1.0), "who bolts seek")
	check(Hazards.fauna_scale(DEAD) == 1.0 and Hazards.fauna_scale(_at("moss")) > 1.0 and Hazards.fauna_scale(_at("trees")) > Hazards.fauna_scale(_at("moss")), "fauna order")
