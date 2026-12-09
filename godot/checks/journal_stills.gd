## Journal and story cards in the real game (v13 Y3): a stage reached and a Holder log found show on the
## journal's Logs page with their stills, rendered from the game itself; v14 Y3: and so does a diary page.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	save.logs.append(StageMoments.card_id(save.body, "haze"))
	save.logs.append(String(HolderLogs.LOGS.keys()[0]))
	save.logs.append("d02")
	main.call("toggle_journal")
	var journal: Node = main.get("journal")
	(journal.get("_tabs") as TabContainer).current_tab = Journal.TABS.find("Logs")
	await tree.process_frame
	var logs: RichTextLabel = journal.get("_logs")
	var text := logs.text
	if not text.contains("haze.jpg") or not text.contains("log_wreck.jpg"):
		return "the Logs page shows no stills"
	if not text.contains("diary_shelter.jpg"):
		return "the diary page shows no still"
	for path: String in [StageMoments.still(StageMoments.card_id(save.body, "haze")), StageMoments.still(String(HolderLogs.LOGS.keys()[0])), StageMoments.still("d02")]:
		var tex := load(path) as Texture2D
		if tex == null or tex.get_width() != StageMoments.STILL_SIZE.x:
			return "%s isn't a %d px still" % [path, StageMoments.STILL_SIZE.x]
	return ""
