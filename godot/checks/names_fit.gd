## v14 Z2: names and pages that fit. A gear row in the pack writes its whole name ("1 × Hand Drill", not
## "1 × Han…"), and the settings, taller than a 720 p screen, scroll inside their page instead of running
## off its foot.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 30:
		await tree.process_frame
	var craft: CraftPanel = main.get("craft")
	craft.refresh({"hand_drill": 1, "stone": 8}, {"hand_drill": 1, "stone": 8}, [], ["hand_drill"], {})
	await tree.process_frame
	var names := craft.find_children("GearName", "Label", true, false)
	if names.is_empty():
		return "the pack shows no gear name of its own"
	var label := names[0] as Label
	if label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return "the pack cuts gear names short (%s)" % label.text
	if not label.text.contains("Hand Drill"):
		return "the gear row reads %s" % label.text
	var pause: PauseMenu = main.get("pause")
	pause.toggle()
	pause.show_page("settings")
	for i in 3:
		await tree.process_frame
	var scrolls := pause.find_children("SettingsScroll", "ScrollContainer", true, false)
	if scrolls.is_empty():
		return "the settings don't scroll"
	var scroll := scrolls[0] as ScrollContainer
	var bottom := scroll.get_global_rect().end.y
	var screen := pause.get_viewport().get_visible_rect().size.y
	pause.toggle()
	if bottom > screen + 1.0:
		return "the settings run %.0f px off the foot of the screen" % (bottom - screen)
	return ""
