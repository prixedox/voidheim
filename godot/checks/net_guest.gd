## Co-op, guest side (run with --join=127.0.0.1): the host's world arrives (with the floor the host
## placed) and the host is drawn as a pilot.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 1200:
		await tree.create_timer(0.05).timeout
		if Net.joined:
			break
	if not Net.joined:
		return "never received the host's world"
	# The world reloads as the host's; wait for it.
	for i in 200:
		await tree.process_frame
	var world := tree.current_scene
	var base: Base = world.get("base")
	if not base.pieces.has("cell:9:9"):
		return "the host's floor isn't in the world I got (pieces %s)" % [base.pieces.keys()]
	for i in 200:
		await tree.create_timer(0.05).timeout
		if (world.get("_puppets") as Dictionary).size() == 1:
			return ""
	return "the host isn't drawn (others %s)" % [Net.others]
