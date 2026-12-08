## Recorded one-shots in the real game (v14 A1): every sound with recorded takes plays them (SoundBank's
## stream for each variant is its take, not the synth's), footsteps included.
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
	return ""
