extends TestCase

const NAMES := ["swing", "hit_rock", "break_rock", "hit_flesh", "hurt", "hiss", "step", "click", "launch", "thruster", "wind", "rain", "chime", "clunk", "splash", "eat", "alarm", "boost", "charge", "impact", "thunder"]


func test_every_sound_renders_audible_and_in_range() -> void:
	for name: String in NAMES:
		var s := VoidSynth.make(name)
		check(s.size() > 100, "%s is empty" % name)
		var peak := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
		check(peak > 0.05 and peak <= 1.0, "%s peak %s" % [name, peak])


func test_same_sound_every_time() -> void:
	check(VoidSynth.make("hit_rock") == VoidSynth.make("hit_rock"), "hit_rock differs between renders")


func test_one_shots_fade_out() -> void:
	for name: String in NAMES:
		if VoidSynth.LOOPS.has(name):
			continue
		var s := VoidSynth.make(name)
		check(absf(s[s.size() - 1]) < 0.05, "%s ends with a click" % name)
