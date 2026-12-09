## v14 Y4: Creative flight on a pad: A climbs, and B alone (the "sink" action) brings you down again,
## pressed as a real pad button.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.creative = true
	_pad(JOY_BUTTON_A, true)
	await tree.create_timer(1.2).timeout
	_pad(JOY_BUTTON_A, false)
	await tree.create_timer(0.4).timeout
	var high := player.global_position.y
	if player.is_on_floor():
		return "A didn't lift the pilot off in Creative"
	_pad(JOY_BUTTON_B, true)
	await tree.create_timer(0.8).timeout
	_pad(JOY_BUTTON_B, false)
	var low := player.global_position.y
	player.creative = false
	if low > high - 2.0:
		return "B on a pad didn't sink in Creative flight (%.1f m to %.1f m)" % [high, low]
	return ""


func _pad(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	e.device = 0
	Input.parse_input_event(e)
