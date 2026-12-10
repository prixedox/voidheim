## v14 N2: the pilot wakes on its ground as soon as the tiles under it are built, not after every coarser
## level of the land has filled in first (that kept it asleep 2.5 s alone and 6-8 s on a busy machine).
## Counted in tiles, not seconds, so a loaded machine can't make it pass or fail.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var terrain: TerrainField = main.get("terrain")
	var built := 0
	for i in 3000:
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
		built = (terrain.get("_tiles") as Dictionary).size()
		await tree.process_frame
	if player.process_mode == Node.PROCESS_MODE_DISABLED:
		return "the pilot never woke"
	# The root and the tiles under the pilot's feet, a batch or two of builds (IN_FLIGHT at a time).
	if built > 1 + 3 * TerrainField.IN_FLIGHT:
		return "%d tiles were built before the pilot woke on its ground" % built
	return ""
