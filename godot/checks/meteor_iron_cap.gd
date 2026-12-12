## The iron meteors leave lying is capped (v14 PT17): a long session's showers used to leave every lump on
## the ground for good, wherever you were, one more child of Main each. Strikes landing well clear of the
## pilot, past Meteors.MAX_CHUNKS of them, keep only the newest MAX_CHUNKS lumps; the oldest are freed.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var chunks: Array = main.get("_meteor_chunks")
	chunks.clear()
	var extra := 12
	var first: Array = []
	# A ring 40 m out, well past the blast and the pickup reach.
	for k in Meteors.MAX_CHUNKS + extra:
		var a := TAU * k / float(Meteors.MAX_CHUNKS + extra)
		var x := player.global_position.x + cos(a) * 40.0
		var z := player.global_position.z + sin(a) * 40.0
		main.call("_on_meteor_landed", Vector3(x, gen.height(x, z), z))
		if k < extra:
			first.append(chunks[-1])
	await tree.process_frame
	await tree.process_frame
	if chunks.size() != Meteors.MAX_CHUNKS:
		return "%d strikes left %d lumps lying (cap %d)" % [Meteors.MAX_CHUNKS + extra, chunks.size(), Meteors.MAX_CHUNKS]
	if first.any(func(n: Variant) -> bool: return is_instance_valid(n)):
		return "the oldest lumps past the cap weren't freed"
	if chunks.any(func(n: Variant) -> bool: return not is_instance_valid(n) or n.get_parent() != main):
		return "a lump kept in the list isn't lying in the world"
	if Inventory.count(player.inventory, "meteor_iron") != 0:
		return "lumps 40 m away were picked up"
	return ""
