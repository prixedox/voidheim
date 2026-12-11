## Nothing made for a screen that never shows outlives it (v14 J2): the title menu and its Audio, freed
## without ever being in the tree as they are when the menu hands straight on to a world, leave no objects
## (before, its Sfx's 27 voices and its own fields were left, and the game quit with them leaked).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 30:
		await tree.process_frame
	for path: String in ["res://game/menu.gd", "res://game/audio.gd"]:
		var before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var n: Node = (load(path) as GDScript).new()
		n.free()
		var left := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - before
		if left > 0:
			return "%s, freed without being shown, left %d objects" % [path.get_file(), left]
	return ""
