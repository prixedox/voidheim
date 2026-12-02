## Near misses become stories in the real game (v13 Z2): out on the plain with the suit nearly empty, then
## back into the pod's air: the HUD says how close it was and the journal keeps it on its Close calls page.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var save: SaveData = main.get("save")
	var pod: Node3D = main.get("pod")
	var terrain_gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var calls := int(main.get("close_calls"))
	var out := pod.global_position + Vector3(70, 0, 20)
	player.global_position = Vector3(out.x, terrain_gen.height(out.x, out.z) + 0.5, out.z)
	await tree.create_timer(0.5).timeout
	player.vitals.oxygen = player.vitals.max_oxygen * 0.05
	await tree.create_timer(0.5).timeout
	if player.breathable:
		return "70 m out on the plain is breathable"
	var home := pod.global_position + Vector3(1.5, 0, 0)
	player.global_position = Vector3(home.x, terrain_gen.height(home.x, home.z) + 0.5, home.z)
	await tree.create_timer(0.5).timeout
	if int(main.get("close_calls")) != calls + 1:
		return "coming home on 5 %% air was no close call (breathable %s)" % player.breathable
	if Journal.calls(save.stats).is_empty() or Journal.calls(save.stats)[0].far < 60.0:
		return "the journal kept no close call: %s" % [Journal.calls(save.stats)]
	if not JournalPanel.calls_text(save.stats).contains("Made it back with"):
		return "the Close calls page doesn't tell it"
	return ""
