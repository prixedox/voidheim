extends TestCase


func test_every_kind_bleeds_a_colour() -> void:
	for kind: String in Creatures.DEFS:
		check(Creatures.DEFS[kind].get("blood") is Color, "%s has no blood colour" % kind)


func test_only_cinder_kinds_bleed_molten() -> void:
	for kind: String in Creatures.DEFS:
		var molten: bool = Creatures.DEFS[kind].get("glow", false)
		check(molten == (Creatures.DEFS[kind].get("body", "") == "cinder"), "%s glow is %s" % [kind, molten])


func test_splats_fade_over_their_life() -> void:
	check(Splats.strength(0.0) == 1.0, "a fresh splat shows at %s" % Splats.strength(0.0))
	check_near(Splats.strength(Splats.FADE * 0.5), 0.5, 0.001, "half way")
	check(Splats.strength(Splats.FADE + 1.0) == 0.0, "an old splat still shows")


func test_bodies_lie_longer_than_the_sink() -> void:
	check(Creatures.CORPSE_SECONDS >= 20.0, "bodies vanish after %s s" % Creatures.CORPSE_SECONDS)
