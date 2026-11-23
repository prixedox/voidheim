extends TestCase


func test_every_sound_renders_and_loops_are_sounds() -> void:
	for name: String in VoidSynth.NAMES:
		check(not VoidSynth.make(name).is_empty(), "%s rendered nothing" % name)
	for name: String in VoidSynth.LOOPS:
		check(VoidSynth.NAMES.has(name), "loop %s isn't a sound" % name)


## Fairness by ear: what is winding up can be told from its sound, and every striker has one.
func test_each_striker_winds_up_with_its_own_kind_of_sound() -> void:
	for kind: String in Creatures.DEFS:
		var sound := Creatures.windup_sound(kind)
		if Creatures.DEFS[kind].get("passive", false):
			check(sound == "", "%s never strikes but has %s" % [kind, sound])
		else:
			check(VoidSynth.NAMES.has(sound), "%s winds up with unknown %s" % [kind, sound])
	var heard := {}
	for kind: String in ["crawler", "stalker", "queen", "rime_wyrm"]:
		heard[Creatures.windup_sound(kind)] = true
	check(heard.size() == 4, "crawler, stalker, boss and wyrm share wind-up sounds: %s" % [heard.keys()])
