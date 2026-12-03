## The ambience is recorded, not synthesized (v13): every loop in the real game plays from its CC0
## recording, looping, the wind sounds once the world sets it, and a quickened breath keeps its pitch.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var audio: Audio = main.get("audio")
	if audio.recorded < VoidSynth.LOOPS.size():
		return "%d of %d loops play from recordings" % [audio.recorded, VoidSynth.LOOPS.size()]
	for p: AudioStreamPlayer in audio.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer):
		var rec := p.stream as AudioStreamOggVorbis
		if rec == null or not rec.loop:
			return "a loop plays %s" % p.stream
	for i in 30:
		await tree.process_frame
	if audio.loop_now("wind") <= 0.001:
		return "the wind is silent"
	# A racing breath plays faster but keeps its pitch: its bus's pitch shift takes the rise back.
	audio.loop_rate("breath", 1.8)
	var bus := AudioServer.get_bus_index(audio.loop_player("breath").bus)
	var shift := AudioServer.get_bus_effect(bus, 0) as AudioEffectPitchShift if bus > 0 and AudioServer.get_bus_effect_count(bus) > 0 else null
	if shift == null or absf(shift.pitch_scale * 1.8 - 1.0) > 0.01:
		return "a quickened breath rises in pitch (bus %s, shift %s)" % [audio.loop_player("breath").bus, shift.pitch_scale if shift else -1.0]
	return ""
