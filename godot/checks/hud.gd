## The suit display in the real game: outside with air for 20 s the alarm is low, at 5 s critical and the
## screen closes in; back in breathable air it clears; a blow from a creature marks the side it came from.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var hud: Hud = main.get("hud")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position += Vector3(60, 0, 60)
	player.global_position.y = (main.get("terrain_gen") as TerrainGen).height(player.global_position.x, player.global_position.z) + 0.3
	await tree.create_timer(0.3).timeout
	if player.breathable:
		return "60 m from the pod the air is breathable; the check needs thin air"
	player.vitals.oxygen = 20.0 * Vitals.O2_DRAIN
	await _frames(tree)
	if hud.air_stage != Vitals.Air.LOW:
		return "20 s of air shows alarm %s" % hud.air_stage
	player.vitals.oxygen = 5.0 * Vitals.O2_DRAIN
	await _frames(tree)
	if hud.air_stage != Vitals.Air.CRITICAL or hud.danger < 0.4:
		return "5 s of air shows alarm %s, screen closed %.2f" % [hud.air_stage, hud.danger]
	player.vitals.oxygen = player.vitals.max_oxygen
	await _frames(tree)
	if hud.air_stage != Vitals.Air.FINE or hud.danger > 0.0:
		return "full air still shows alarm %s, screen closed %.2f" % [hud.air_stage, hud.danger]
	var c: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(3, 0, 0))
	main.call("_take_blow", c.cid, 5.0)
	var marks: Array = (hud.get("_hits") as Control).get("marks")
	if marks.size() != 1:
		return "a blow left %d hit marks" % marks.size()
	return ""


## process_frame fires before the nodes' _process, so the display shows a change two frames on.
func _frames(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame
