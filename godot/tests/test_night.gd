extends TestCase


## Share of a day with no daylight at all on `body`, sampled every 6 s.
func _dark_share(body: String) -> float:
	var dark := 0
	var n := int(SkyCycle.DAY_SECONDS / 6.0)
	for i in n:
		if SkyCycle.daylight_at(i * 6.0, body) <= 0.0:
			dark += 1
	return float(dark) / n


func test_rime_nights_run_longer() -> void:
	var home := _dark_share("outhold")
	var rime := _dark_share("rime")
	check(rime > home + 0.12, "Rime's night is %.0f%% of its day, the dead moon's %.0f%%" % [rime * 100.0, home * 100.0])
	check(rime < 0.75, "Rime is dark %.0f%% of the day: no day left to work in" % (rime * 100.0))
	check(SkyCycle.daylight_at(SkyCycle.DAY_SECONDS * 0.5, "rime") == 1.0, "Rime's noon isn't full day")
	check(float(SolarSystem.night("rime").glow) < float(SolarSystem.night("outhold").glow), "Rime's night is no darker")
	check(SolarSystem.long_night("rime") and not SolarSystem.long_night("outhold") and not SolarSystem.long_night("cinder"), "the wrong worlds have long nights")


func test_suit_lamp_costs_a_little_air() -> void:
	var v := Vitals.new()
	var dark := v.drain(false)
	v.lamp = true
	check(is_equal_approx(v.drain(false), dark * (1.0 + Vitals.LAMP_DRAIN)), "the lamp drains %.3f, not %.0f%% more" % [v.drain(false), Vitals.LAMP_DRAIN * 100.0])
	check(v.copy().lamp, "a vitals step puts the lamp out")
	check(Vitals.LAMP_DRAIN < 0.5, "the lamp costs more than half your breathing")


func test_creatures_see_by_the_light_on_long_night_worlds() -> void:
	check(Creatures.light_sight(0.0, false, false) == 1.0 and Creatures.light_sight(0.0, true, false) == 1.0, "light changed sight on an ordinary world")
	check(Creatures.light_sight(0.0, false, true) < 1.0, "the dark doesn't shorten sight on Rime")
	check(Creatures.light_sight(0.0, true, true) > 1.0, "a lit pilot isn't seen further on Rime")
	check(Creatures.light_sight(1.0, true, true) == 1.0 and Creatures.light_sight(1.0, false, true) == 1.0, "light matters by day")


func test_floodlight_shadows_only_on_high() -> void:
	check(Scenery.of("high").light_shadows and not Scenery.of("medium").light_shadows and not Scenery.of("low").light_shadows, "floodlight shadows on the wrong levels")
	check(VoidBuild.PIECES.has("floodlight"), "no floodlight to build")


## Dusk is the stretch just before sunset, every day, and never at noon or night.
func test_dusk() -> void:
	var day := SkyCycle.DAY_SECONDS
	check(SkyCycle.is_dusk(day * 0.74) and SkyCycle.is_dusk(day * 3.74), "just before sunset isn't dusk")
	check(not SkyCycle.is_dusk(day * 0.5) and not SkyCycle.is_dusk(day * 0.76) and not SkyCycle.is_dusk(0.0), "noon, night or midnight counted as dusk")
	check(SkyCycle.daylight_at(day * (0.75 - SkyCycle.DUSK), "outhold") >= 1.0, "dusk starts after the light has begun to fail")
