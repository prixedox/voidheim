## v14 Q1: the journal's bestiary shows each creature walking in place on its turntable (Creature.walk_in_place),
## its legs swinging, on a floor of its own: not standing still, and not sunk into or lifted off by the
## world's ground under the turntable.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	save.stats["met:crawler"] = 1.0
	main.call("toggle_journal")
	var journal: Node = main.get("journal")
	(journal.get("_tabs") as TabContainer).current_tab = Journal.TABS.find("Bestiary")
	journal.call("_fill_bestiary")
	await tree.process_frame
	var turntable: Node3D = journal.get("_turntable")
	var c: Creature = turntable.get_child(turntable.get_child_count() - 1) as Creature
	if c == null or c.kind != "crawler":
		return "the bestiary shows no Dust Crawler"
	var legs: Array = c.get("_legs")
	var seen := {}
	for i in 40:
		await tree.physics_frame
		seen[snappedf((legs[0] as Node3D).rotation.y, 0.01)] = true
	if seen.size() < 5:
		return "the Dust Crawler stands still on the turntable (its front leg took %d poses)" % seen.size()
	var pivot: Node3D = c.get("_body_pivot")
	if absf(pivot.position.y) > 0.3 * float(Creatures.DEFS["crawler"].size):
		return "the Dust Crawler stands %s m off its floor" % pivot.position.y
	main.call("toggle_journal")
	return ""
