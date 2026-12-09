## Openings (v14 N3): a character's first time on a world plays its opening (Main._open_world, Story.first_landing)
## and never again; the cutscene's camera shakes only with the camera shake setting on.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 120:
		await tree.process_frame
	for s in m.find_children("*", "StoryScene", false, false):
		(s as StoryScene).set("_skip", true)
	await tree.create_timer(1.5).timeout
	m.save.landed = PackedStringArray()
	var scene: StoryScene = m.call("_open_world")
	if scene == null:
		return "a world never landed on played no opening"
	if not m.save.landed.has(m.save.body):
		return "the opening didn't mark %s as landed" % m.save.body
	if m.player.is_physics_processing():
		return "the pilot moves during the opening"
	if m.call("_open_world") != null:
		return "the opening played a second time"
	# The shake setting: off, the cutscene's camera stays still; on, it jolts.
	m.player.shake_on = false
	scene.shake(1.0)
	if scene.shaking > 0.0:
		return "the opening shook with camera shake off"
	m.player.shake_on = true
	scene.shake(1.0)
	if scene.shaking <= 0.0:
		return "the opening didn't shake with camera shake on"
	scene.set("_skip", true)
	await tree.create_timer(2.0).timeout
	if is_instance_valid(scene) or not m.player.is_physics_processing():
		return "skipping didn't end the opening"
	# A world away: its arrival, its lines naming it.
	var lines := Story.arrival_lines("cinder")
	if lines.size() < 2 or not lines[0].begins_with("Cinder"):
		return "Cinder's arrival lines are %s" % lines
	return ""
