extends TestCase

const AUDIO := preload("res://game/audio.gd")

## The engine's footstep sounds the game records over (Sfx.STEPS, the surfaces Outhold reports).
const STEP_NAMES := ["step_dirt", "step_rock", "step_snow", "step_metal", "step_water"]


func test_every_recorded_name_is_a_game_sound() -> void:
	for name: String in VoidSynth.SHOT_TAKES:
		check(VoidSynth.NAMES.has(name) or STEP_NAMES.has(name), "%s isn't a sound the game plays" % name)
		check(not VoidSynth.LOOPS.has(name), "%s is a loop (tools/sounds.sh), not a one-shot" % name)


func test_every_take_is_there_and_sound() -> void:
	for name: String in VoidSynth.SHOT_TAKES:
		for t in int(VoidSynth.SHOT_TAKES[name]):
			var path := VoidSynth.take(name, t)
			check(ResourceLoader.exists(path), "no take %s (tools/shots.sh)" % path)
			var s := Audio.samples(path)
			var seconds := s.size() / float(Synth.RATE)
			check(seconds > 0.04 and seconds < 6.0, "%s lasts %.2f s" % [path, seconds])
			var peak := 0.0
			for x in s:
				peak = maxf(peak, absf(x))
			check(peak > 0.1 and peak <= 1.0, "%s peaks at %.2f" % [path, peak])


func test_the_footsteps_are_recorded() -> void:
	for name: String in STEP_NAMES:
		check(int(VoidSynth.SHOT_TAKES.get(name, 0)) >= 2, "%s has no recorded takes" % name)


## v14 H1: every creature that strikes winds up with a recording, not the synth: the boss, the rime wyrm,
## spitters and borers were the last four.
func test_every_windup_is_recorded() -> void:
	for kind: String in Creatures.DEFS:
		var name := Creatures.windup_sound(kind)
		if name != "":
			check(int(VoidSynth.SHOT_TAKES.get(name, 0)) >= 2, "%s (%s) has no recorded takes" % [name, kind])


func test_the_takes_are_credited() -> void:
	var credits := FileAccess.get_file_as_string("res://audio/LICENSES.md")
	for name: String in VoidSynth.SHOT_TAKES:
		check(credits.contains("`%s`" % name), "%s isn't credited in audio/LICENSES.md" % name)


func test_a_name_with_no_takes_has_no_path() -> void:
	check(VoidSynth.take("ui_tick", 0) == "", "ui_tick has a recording path")


## v14 PT4: a wind-up warns as loud whichever take plays: its takes' average loudness within 8 dB of each
## other (the playtest's mix round heard one crawler wind-up in four 12 dB under the rest).
func test_a_windups_takes_are_alike_in_loudness() -> void:
	for name: String in VoidSynth.SHOT_TAKES:
		if not name.begins_with("windup_"):
			continue
		var levels: Array[float] = []
		for t in int(VoidSynth.SHOT_TAKES[name]):
			var s := AUDIO.samples(VoidSynth.take(name, t))
			var sum := 0.0
			for x in s:
				sum += x * x
			levels.append(10.0 * log(sum / maxf(1.0, s.size()) + 1e-12) / log(10.0))
		check(levels.max() - levels.min() <= 8.0, "%s's takes range %.1f dB (%s)" % [name, levels.max() - levels.min(), levels])
