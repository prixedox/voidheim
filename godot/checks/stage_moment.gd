## Stage moments in the real game (v13 X2): the planet reaching its next stage plays a moment (ORRA's line
## and what the stage opens as a tip, a chord) and writes the stage's card into the journal's logs.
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
	var moments := int(main.get("stage_moments"))
	# Just past the haze's threshold: the next planet update crosses into it.
	var haze_ti: float = Terraform.STAGES[1][2]
	main.set("planet", {"heat": haze_ti * 0.5, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	await tree.process_frame
	main.set("planet", {"heat": haze_ti * 4.0, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	await tree.process_frame
	await tree.process_frame
	if int(main.get("stage_moments")) < moments + 1:
		return "reaching the haze played no moment (stage %d)" % Terraform.stage_index(main.get("planet"))
	if not hud.tip_showing().contains(String(StageMoments.LINES.haze)):
		return "ORRA said nothing at the haze: '%s'" % hud.tip_showing()
	# v14 PT12: and what the haze opens, in the tip: the message saying it is replaced within the second.
	if not hud.tip_showing().contains(String(Terraform.STAGES[1][3])):
		return "the haze's tip doesn't say what it opens: '%s'" % hud.tip_showing()
	await tree.create_timer(1.5).timeout
	if not save.logs.has(StageMoments.card_id(save.body, "haze")):
		return "no haze card in the journal's logs: %s" % [save.logs]
	return ""
