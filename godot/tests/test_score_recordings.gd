extends TestCase


func test_every_cue_is_recorded() -> void:
	for cue: String in Score.CUES:
		check(Score.recording(cue) != "", "%s has no recording (tools/music.sh)" % cue)


func test_a_recording_is_a_long_loop() -> void:
	for cue: String in Score.CUES:
		var path := Score.recording(cue)
		if path == "":
			continue
		var ogg := load(path) as AudioStreamOggVorbis
		check(ogg != null, "%s isn't Ogg Vorbis" % path)
		check(ogg.get_length() > 60.0 and ogg.get_length() < 180.0, "%s lasts %.0f s" % [path, ogg.get_length()])


func test_the_recordings_are_credited() -> void:
	var credits := FileAccess.get_file_as_string("res://audio/LICENSES.md")
	for cue: String in Score.CUES:
		check(credits.contains("| `%s` |" % cue), "%s isn't credited in audio/LICENSES.md" % cue)


func test_an_unknown_cue_has_no_recording() -> void:
	check(Score.recording("nothing") == "", "a cue that doesn't exist has a recording")
