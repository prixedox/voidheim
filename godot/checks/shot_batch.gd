## v14 Q2: shots in one capture batch run on one Main, so a panel one shot opens must not hang over the
## next: the pause menu (the `pause` shot) is shut before the opening is posed.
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
	return ""
