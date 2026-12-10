## v14 L1: standing still, the game doesn't set its loops' and score's loudness every frame. Each set hands
## the audio thread new bus details, and that churn crashed the mixer on a loaded machine (signal 11).
extends RefCounted

const FRAMES := 120


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# Let the loops settle to where they stand.
	await tree.create_timer(3.0).timeout
	var before := Audio.db_writes
	for i in FRAMES:
		await tree.process_frame
	var writes := Audio.db_writes - before
	# 15 loops and the score: set every frame that would be some 1900.
	if writes > FRAMES:
		return "the loops' loudness was set %d times in %d still frames" % [writes, FRAMES]
	var audio: Audio = main.get("audio")
	var wind := audio.loop_player("wind")
	var was := wind.volume_db
	audio.loop_level("wind", 1.0 if was < -3.0 else 0.05)
	if is_equal_approx(wind.volume_db, was):
		return "a heard change of the wind's loudness wasn't set"
	return ""
