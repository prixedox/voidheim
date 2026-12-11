## Recorded one-shots in the real game (v14 A1): every sound with recorded takes plays them (SoundBank's
## stream for each variant is its take, not the synth's), footsteps included.
## And every creature that strikes winds up with a recording (v14 H1), as loud whichever take (PT4).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if VoidSynth.SHOT_TAKES.is_empty():
		return "no one-shot is recorded"
	for name: String in VoidSynth.SHOT_TAKES:
		var takes := int(VoidSynth.SHOT_TAKES[name])
		if SoundBank.variants(name) != takes:
			return "%s plays %d variants, has %d takes" % [name, SoundBank.variants(name), takes]
		for t in takes:
			var stream := SoundBank.stream(name, t)
			if stream.data.size() != Audio.samples(VoidSynth.take(name, t)).size() * 2:
				return "%s variant %d isn't its recorded take" % [name, t]
	# v14 H1: every creature that strikes winds up with a recording.
	for kind: String in Creatures.DEFS:
		var windup := Creatures.windup_sound(kind)
		if windup != "" and int(VoidSynth.SHOT_TAKES.get(windup, 0)) < 2:
			return "%s winds up with the synth's %s" % [kind, windup]
	# v14 PT4: and each wind-up as loud whichever take plays (average loudness within 8 dB).
	for name: String in VoidSynth.SHOT_TAKES:
		if not name.begins_with("windup_"):
			continue
		var levels: Array[float] = []
		for t in int(VoidSynth.SHOT_TAKES[name]):
			var data := SoundBank.stream(name, t).data
			var sum := 0.0
			for i in range(0, data.size() - 1, 2):
				var v := data.decode_s16(i) / 32768.0
				sum += v * v
			levels.append(10.0 * log(sum / maxf(1.0, data.size() / 2.0) + 1e-12) / log(10.0))
		if levels.max() - levels.min() > 8.0:
			return "%s's takes range %.1f dB in loudness" % [name, levels.max() - levels.min()]
	return ""
