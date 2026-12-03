extends TestCase


func test_every_loop_has_a_recording() -> void:
	for name: String in VoidSynth.LOOPS:
		var path := VoidSynth.recording(name)
		check(ResourceLoader.exists(path), "no recording for %s (tools/sounds.sh)" % name)


func test_one_shots_stay_made() -> void:
	check(VoidSynth.recording("hit_rock") == "", "a one-shot has a recording path")


func test_recordings_are_long_enough_to_not_drone() -> void:
	for name: String in VoidSynth.LOOPS:
		var rec := load(VoidSynth.recording(name)) as AudioStreamOggVorbis
		if rec != null:
			check(rec.get_length() >= 6.0, "%s loops every %.1f s" % [name, rec.get_length()])


func test_the_recordings_are_credited() -> void:
	var credits := FileAccess.get_file_as_string("res://audio/LICENSES.md")
	for name: String in VoidSynth.LOOPS:
		check(credits.contains("`%s`" % name), "%s isn't credited in audio/LICENSES.md" % name)
