## v14 W2: the goal, a warning and a one-time tip shown together, in a boss fight, stand clear of the middle
## of the view (the pilot and what it aims at), of the boss's bar and of each other: the warning and the tip
## stood on the pilot, and the boss's bar ran under the goal.
extends RefCounted

## The middle of the screen, as fractions of it, that nothing written may cover.
const VIEW := Rect2(0.35, 0.4, 0.3, 0.5)


func run(main: Node) -> String:
	var tree := main.get_tree()
	var hud: Hud = main.get("hud")
	hud.message("Dust storm now! You'll see 30 m, the suit burns air twice as fast outside, and creatures lose you in it.")
	hud.tip("Night is coming. The suit loses heat outside: build a heater (B), or stay near the pod.")
	hud.show_goal("GOAL  Light the Beacon\nBring the last of the drawings to the Holders' Beacon on the far side of the moon and stand at its foot when it wakes.")
	for i in 30:
		await tree.process_frame
	# Main hides the bar each frame no boss is up: shown here, read before Main's step this frame.
	hud.show_boss("Rift Queen · I", 50.0, 100.0)
	var screen: Vector2 = hud.get_viewport().get_visible_rect().size
	var view := Rect2(VIEW.position * screen, VIEW.size * screen)
	var rects: Array[Rect2] = []
	for part: String in ["_goal", "_message", "_tip", "_boss_box"]:
		var box: Control = hud.get(part)
		if not box.is_visible_in_tree() or box.modulate.a < 0.5:
			return "the %s isn't showing" % part
		var rect := box.get_global_rect()
		if not Rect2(Vector2.ZERO, screen).encloses(rect):
			return "the %s runs off the screen: %s" % [part, rect]
		if rect.intersects(view):
			return "the %s covers the middle of the view: %s over %s" % [part, rect, view]
		for i in rects.size():
			if rect.intersects(rects[i]):
				return "the %s overlaps the %s: %s and %s" % [part, ["goal", "warning", "tip"][i], rect, rects[i]]
		rects.append(rect)
	return ""
