## Gamepad controls, added beside the keyboard and mouse at start: left stick moves, right stick looks,
## right trigger strikes, left trigger guards, face buttons jump, use and eat, the d-pad opens build
## modes and the map, Start pauses.
extends Node

## [action, buttons, axes as [axis, direction]]
const BINDINGS := [
	["move_left", [], [[JOY_AXIS_LEFT_X, -1.0]]],
	["move_right", [], [[JOY_AXIS_LEFT_X, 1.0]]],
	["move_forward", [], [[JOY_AXIS_LEFT_Y, -1.0]]],
	["move_back", [], [[JOY_AXIS_LEFT_Y, 1.0]]],
	["use", [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	["block", [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]]],
	["jump", [JOY_BUTTON_A], []],
	["remove", [JOY_BUTTON_B], []],
	["interact", [JOY_BUTTON_X], []],
	["eat", [JOY_BUTTON_Y], []],
	["dodge", [JOY_BUTTON_LEFT_SHOULDER], []],
	["patch", [JOY_BUTTON_RIGHT_STICK], []],
	["sprint", [JOY_BUTTON_LEFT_STICK], []],
	["rotate", [JOY_BUTTON_RIGHT_SHOULDER], []],
	# Shares the bumper with rotate, which only build modes read.
	["lock_on", [JOY_BUTTON_RIGHT_SHOULDER], []],
	["inventory", [JOY_BUTTON_BACK], []],
	["build", [JOY_BUTTON_DPAD_UP], []],
	["ship_build", [JOY_BUTTON_DPAD_DOWN], []],
	["system_map", [JOY_BUTTON_DPAD_LEFT], []],
	["production", [JOY_BUTTON_DPAD_RIGHT], []],
	["pause", [JOY_BUTTON_START], []],
]
## Right-stick look speed (radians per second at full tilt).
const LOOK_RATE := 2.6
const DEADZONE := 0.15


func _ready() -> void:
	if not InputMap.has_action("pause"):
		InputMap.add_action("pause")
		var esc := InputEventKey.new()
		esc.physical_keycode = KEY_ESCAPE
		InputMap.action_add_event("pause", esc)
	for b: Array in BINDINGS:
		for button: int in b[1]:
			var e := InputEventJoypadButton.new()
			e.button_index = button
			InputMap.action_add_event(b[0], e)
		for axis: Array in b[2]:
			var m := InputEventJoypadMotion.new()
			m.axis = axis[0]
			m.axis_value = axis[1]
			InputMap.action_add_event(b[0], m)


## The right stick, as a look delta for this frame (yaw, pitch), with a dead zone.
func look(delta: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() < DEADZONE:
		return Vector2.ZERO
	return v * LOOK_RATE * delta
