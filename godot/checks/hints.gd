## One-time hints in the real game: the first crack in the suit explains breaches in the hint panel, a
## second crack doesn't say it again, and the hint stays told through a save and load.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var hud: Hud = main.get("hud")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if save.told.has("breach"):
		return "a new world already counts breaches as told: %s" % [save.told]
	player.call("_crack")
	await tree.process_frame
	if hud.tip_showing() != Hints.TEXTS.breach:
		return "the first crack showed hint \"%s\", not the breach hint" % hud.tip_showing()
	if not save.told.has("breach"):
		return "the breach hint wasn't kept as told"
	hud.clear_tips()
	await tree.create_timer(Hud.TIP_SECONDS + 0.2).timeout
	player.call("_crack")
	await tree.process_frame
	if hud.tip_showing() == Hints.TEXTS.breach:
		return "the second crack explained breaches again"
	var loaded: SaveData = SaveData.parse(save.to_json()).data
	if loaded == null or not loaded.told.has("breach"):
		return "the told hints didn't survive a save and load"
	return ""
