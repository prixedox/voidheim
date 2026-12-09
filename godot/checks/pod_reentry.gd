## v14 Y1: the opening's pod comes down in a re-entry of its own, not a ship's jet flame: a hot glow on its
## leading side and a smoke trail, cooler (smaller, dimmer) low down than high up, still smoking.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 60:
		await tree.process_frame
	for s in m.find_children("*", "StoryScene", false, false):
		(s as StoryScene).queue_free()
	await tree.process_frame
	var scene := StoryScene.play_opening(m, true)
	await tree.process_frame
	var falling: Pod = null
	for c: Node in m.get_children():
		if c is Pod and c != m.pod:
			falling = c
	if falling == null:
		return "no pod falls in the opening"
	var burning := falling.get_node_or_null("Reentry") as Node3D
	if burning == null:
		return "the falling pod has no re-entry"
	for p: Node in falling.find_children("*", "CPUParticles3D", true, false):
		if p.name != "Smoke":
			return "the falling pod still burns a jet flame (%s)" % p.name
	if not (burning.get_node("Smoke") as CPUParticles3D).emitting:
		return "the falling pod leaves no smoke"
	var sheath := burning.get_node("Sheath") as MeshInstance3D
	Effects.reentry_heat(burning, Story.reentry_heat(0.9))
	var low := (sheath.material_override as StandardMaterial3D).albedo_color.a
	var low_size := sheath.scale.x
	Effects.reentry_heat(burning, Story.reentry_heat(0.1))
	var high := (sheath.material_override as StandardMaterial3D).albedo_color.a
	if not (high > low and sheath.scale.x > low_size):
		return "the pod burns no hotter high up (%.2f) than low down (%.2f)" % [high, low]
	if low <= 0.1:
		return "the pod's glow is out most of the way down"
	scene.queue_free()
	falling.queue_free()
	m.pod.visible = true
	return ""
