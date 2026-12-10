## v14 Y4: Creative flight on a pad: A climbs, and B alone (the "sink" action) brings you down again,
## pressed as a real pad button.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	# v14 T3: up to 3600 frames, not 900 (the ground streams in on threads, slower on a loaded machine), and
	# it says so if the pilot never woke rather than pressing A at a sleeping pilot.
	for i in 3600:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if player.process_mode == Node.PROCESS_MODE_DISABLED:
		return "the pilot never woke (the ground never came in)"
	player.creative = true
	_pad(JOY_BUTTON_A, true)
	await _hold(tree, 1.2)
	_pad(JOY_BUTTON_A, false)
	await _hold(tree, 0.4)
	var high := player.global_position.y
	if player.is_on_floor():
		return "A didn't lift the pilot off in Creative (y %.2f, vy %.2f, A held %s)" % [player.global_position.y, player.velocity.y, Input.is_action_pressed("jump")]
	_pad(JOY_BUTTON_B, true)
	await _hold(tree, 0.8)
	_pad(JOY_BUTTON_B, false)
	var low := player.global_position.y
	player.creative = false
	if low > high - 2.0:
		return "B on a pad didn't sink in Creative flight (%.1f m to %.1f m)" % [high, low]
	return ""


## Waits `seconds` of the game's own time, in physics steps, not a clock's (v14 T3: this check failed twice in
## full runs on a loaded machine, "A didn't lift the pilot off", and never alone).
func _hold(tree: SceneTree, seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await tree.physics_frame


func _pad(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	e.device = 0
	Input.parse_input_event(e)
