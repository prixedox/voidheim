## v14 X5: a guest's first landing. Before the host's world arrives a guest stands on a stand-in world:
## no opening plays there and nothing counts as landed; once the world is in (Net.joined, after the
## reload) the guest's own first landing plays, as the host's did.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 120:
		await tree.process_frame
	for s in m.find_children("*", "StoryScene", false, false):
		(s as StoryScene).set("_skip", true)
	await tree.create_timer(1.5).timeout
	var role := Net.role
	var joined := Net.joined
	Net.role = Net.Role.GUEST
	Net.joined = false
	m.save.landed = PackedStringArray()
	var early: StoryScene = m.call("_open_world")
	var marked := m.save.landed.has(m.save.body)
	Net.joined = true
	var scene: StoryScene = m.call("_open_world")
	Net.role = role
	Net.joined = joined
	if early != null:
		return "a guest's opening played before the host's world arrived"
	if marked:
		return "a guest counted %s as landed before the host's world arrived" % m.save.body
	if scene == null:
		return "a guest landing for the first time got no opening"
	scene.set("_skip", true)
	await tree.create_timer(2.0).timeout
	return ""
