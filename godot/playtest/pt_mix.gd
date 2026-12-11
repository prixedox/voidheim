## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_mix
## then: python3 tools/playtest_loudness.py /tmp/outhold-playtest/mix.wav /tmp/outhold-playtest/mix.txt
## Playtest round: the one-shot mix. Ambience and music off, every one-shot played four times at 3 m in front of the
## pilot in turn (UI sounds as UI), the master bus recorded to /tmp/outhold-playtest/mix.wav with each sound's start
## in /tmp/outhold-playtest/mix.txt, for measuring which stand out too loud or too quiet.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var audio: Node = main.get("audio")
	var music: Node = main.get("music")
	if music != null:
		music.process_mode = Node.PROCESS_MODE_DISABLED
		for c in music.get_children():
			if c is AudioStreamPlayer:
				(c as AudioStreamPlayer).stop()
	audio.process_mode = Node.PROCESS_MODE_DISABLED
	for name: String in VoidSynth.LOOPS:
		var p: AudioStreamPlayer = audio.call("loop_player", name) if audio.has_method("loop_player") else (audio.get("_loops") as Dictionary)[name]
		p.stop()
	audio.process_mode = Node.PROCESS_MODE_INHERIT
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.create_timer(1.0).timeout
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	rec.set_recording_active(true)
	var t0 := Time.get_ticks_msec()
	var lines := PackedStringArray()
	var front := player.global_position - player.camera.global_basis.z * 3.0
	for name: String in VoidSynth.NAMES:
		if name in VoidSynth.LOOPS:
			continue
		for k in 4:
			lines.append("%d %s" % [Time.get_ticks_msec() - t0, name])
			if name.begins_with("ui_"):
				audio.call("ui", name)
			else:
				audio.call("play", name, front)
			await tree.create_timer(1.8).timeout
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav("/tmp/outhold-playtest/mix.wav")
	var f := FileAccess.open("/tmp/outhold-playtest/mix.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	return ""
