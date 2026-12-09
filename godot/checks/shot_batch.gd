## v14 Q2: shots in one capture batch run on one Main, so a panel one shot opens must not hang over the
## next: the pause menu (the `pause` shot) is shut before the opening is posed, and (v14 S1) a held story
## scene is ended.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	Shots.pose(main, "pause")
	await tree.process_frame
	var pause: CanvasLayer = main.get("pause")
	if not pause.visible:
		return "the pause shot shows no pause menu"
	Shots.pose(main, "tutorial")
	await tree.process_frame
	if pause.visible:
		return "the pause menu hangs over the next shot in a batch"
	tree.paused = false
	# v14 S1: nor does a story scene the shot before held.
	Shots.pose(main, "arrival")
	await tree.process_frame
	Shots.pose(main, "tutorial")
	await tree.process_frame
	await tree.process_frame
	if main.get_children().any(func(n: Node) -> bool: return n is StoryScene and not n.is_queued_for_deletion()):
		return "a story scene hangs over the next shot in a batch"
	if not (main.get("player") as VoidPlayer).camera.current:
		return "the next shot in a batch isn't seen through the player's camera"
	Shots.pose(main, "bestiary")
	await tree.process_frame
	Shots.pose(main, "tutorial")
	await tree.process_frame
	if main.get("journal").visible:
		return "the journal hangs over the next shot in a batch"
	return ""
