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


## Globs and burrowers sound like themselves: a spitter gurgles, throws and splats; a borer grinds and digs.
func test_globs_and_burrowers_have_their_own_sounds() -> void:
	for kind: String in Creatures.DEFS:
		var def: Dictionary = Creatures.DEFS[kind]
		if def.has("spit"):
			check(Creatures.windup_sound(kind) == "windup_spitter", "%s doesn't gurgle" % kind)
			check(Creatures.event_sound(kind, "spit") == "glob_spit" and Creatures.event_sound(kind, "splat") == "glob_splat", "%s's glob is silent" % kind)
		else:
			check(Creatures.event_sound(kind, "spit") == "", "%s spits a sound with no glob" % kind)
		if def.get("burrower", false) and not def.get("boss", false):
			check(Creatures.windup_sound(kind) == "windup_borer", "%s doesn't grind" % kind)
		for event: String in ["spit", "splat", "dive"]:
			var sound := Creatures.event_sound(kind, event)
			check(sound == "" or VoidSynth.NAMES.has(sound), "%s %s: unknown %s" % [kind, event, sound])
	check(Creatures.event_sound("crawler", "dive") == "dig", "a crawler dives without a sound")


## v14 L1: a loudness within a twentieth of a decibel of the player's own isn't set again (every set hands
## the audio thread new bus details), but any change an ear could hear is.
func test_a_loudness_already_set_is_not_set_again() -> void:
	check(not Audio.needs_db(-12.0, -12.0), "the same loudness is set again")
	check(not Audio.needs_db(-12.0, -12.0 + Audio.DB_STEP * 0.5), "a change no ear hears is set")
	check(Audio.needs_db(-12.0, -12.0 + Audio.DB_STEP), "a step of DB_STEP isn't set")
	check(Audio.needs_db(-80.0, -6.0) and Audio.needs_db(-6.0, -80.0), "a loop going quiet or loud isn't set")
	check(Audio.DB_STEP <= 0.1, "the step %.2f dB is heard" % Audio.DB_STEP)
