## Your colour on the map in the real game (v13 X1): M opens the map grey with the air spots in colour round
## them, and it writes how much of the world is in colour; a relay that comes alive adds to it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var sky: SkyCycle = main.get("sky")
	var base: Base = main.get("base")
	var map: WorldMap = main.get("world_map")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	sky.time = SkyCycle.DAY_SECONDS * 0.5
	await tree.create_timer(0.5).timeout
	await _press_map(tree)
	var m := map.get("_colour") as ShaderMaterial
	var count := int(m.get_shader_parameter("spot_count"))
	if not map.visible or count < 1:
		return "the map opened with %d air spots in colour" % count
	if not map.share_text.ends_with("IN COLOUR"):
		return "the map doesn't say how much is in colour: '%s'" % map.share_text
	var before := map.share_text
	await _press_map(tree)
	var c := VoidBuild.cell_of(player.global_position + Vector3(30, 0, 0))
	var key := "device:%d:%d" % [c.x, c.y]
	base.place(key, "o2_relay", float(main.call("_cell_ground", key)))
	await tree.create_timer(Breath.BLOOM_SECONDS + 0.5).timeout
	await _press_map(tree)
	if int(m.get_shader_parameter("spot_count")) != count + 1:
		return "a powered relay isn't on the map (%d spots, was %d)" % [int(m.get_shader_parameter("spot_count")), count]
	if map.share_text == before:
		return "the share in colour didn't grow with the relay: %s" % map.share_text
	map.close()
	return ""


## M, as the player presses it: opens or closes the map.
func _press_map(tree: SceneTree) -> void:
	var e := InputEventAction.new()
	e.action = &"system_map"
	e.pressed = true
	Input.parse_input_event(e)
	await tree.process_frame
	await tree.process_frame
