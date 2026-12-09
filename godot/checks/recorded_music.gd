## The score plays recordings (v14 A2): every cue the music asks for (the worlds, home, title, combat, boss,
## ending) comes as its recorded loop at once, not a render started off the main thread.
extends RefCounted


func run(_main: Node) -> String:
	for cue: String in Score.CUES:
		var s: AudioStream = OutholdMusic._stream(cue)
		if not s is AudioStreamOggVorbis:
			return "%s plays %s, not its recording" % [cue, "nothing yet (rendering)" if s == null else s.get_class()]
		if not (s as AudioStreamOggVorbis).loop:
			return "%s's recording doesn't loop" % cue
	return ""
