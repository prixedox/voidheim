## Every control in one table, keyboard, mouse and pad side by side, bound at start through the shared
## engine's InputBindings (an autoload, so the bindings are in before anything reads input). Also the
## right stick's look, which is read as an axis rather than an action.
extends Node

## action -> {key: physical keys (a QWERTZ or AZERTY layout doesn't move them), mouse: buttons, pad:
## buttons, axis: [[axis, direction]]}.
const ACTIONS := {
	"move_forward": {"key": [KEY_W], "axis": [[JOY_AXIS_LEFT_Y, -1.0]]},
	"move_back": {"key": [KEY_S], "axis": [[JOY_AXIS_LEFT_Y, 1.0]]},
	"move_left": {"key": [KEY_A], "axis": [[JOY_AXIS_LEFT_X, -1.0]]},
	"move_right": {"key": [KEY_D], "axis": [[JOY_AXIS_LEFT_X, 1.0]]},
	"jump": {"key": [KEY_SPACE], "pad": [JOY_BUTTON_A]},
	"sprint": {"key": [KEY_SHIFT], "pad": [JOY_BUTTON_LEFT_STICK]},
	"walk": {"key": [KEY_ALT]},
	"use": {"mouse": [MOUSE_BUTTON_LEFT], "axis": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"block": {"mouse": [MOUSE_BUTTON_RIGHT], "axis": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"dodge": {"key": [KEY_C], "pad": [JOY_BUTTON_LEFT_SHOULDER]},
	"lock_on": {"key": [KEY_Q], "mouse": [MOUSE_BUTTON_MIDDLE], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"interact": {"key": [KEY_E], "pad": [JOY_BUTTON_X]},
	"eat": {"key": [KEY_F], "pad": [JOY_BUTTON_Y]},
	"patch": {"key": [KEY_H], "pad": [JOY_BUTTON_RIGHT_STICK]},
	"lamp": {"key": [KEY_T]},
	"inventory": {"key": [KEY_TAB], "pad": [JOY_BUTTON_BACK]},
	"build": {"key": [KEY_B], "pad": [JOY_BUTTON_DPAD_UP]},
	"remove": {"key": [KEY_X], "pad": [JOY_BUTTON_B]},
	"blueprint": {"key": [KEY_K]},
	# Shares the bumper with lock_on, which build modes don't read.
	"rotate": {"key": [KEY_R], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"production": {"key": [KEY_P], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	"ship_build": {"key": [KEY_G], "pad": [JOY_BUTTON_DPAD_DOWN]},
	"system_map": {"key": [KEY_M], "pad": [JOY_BUTTON_DPAD_LEFT]},
	"pause": {"key": [KEY_ESCAPE], "pad": [JOY_BUTTON_START]},
}
## Actions with no pad control: every standard button is taken. Walking is the stick's tilt; the
## blueprint tool and the suit lamp wait for a radial menu.
const KEYBOARD_ONLY := ["walk", "blueprint", "lamp"]
## Right-stick look speed (radians per second at full tilt), and the stick's dead zone.
const LOOK_RATE := 2.6
const DEADZONE := 0.15


func _ready() -> void:
	InputBindings.register(events())


## ACTIONS as InputEvents, ready for InputBindings.register.
static func events() -> Dictionary:
	var out := {}
	for action: String in ACTIONS:
		var a: Dictionary = ACTIONS[action]
		var list: Array[InputEvent] = []
		for k: Key in a.get("key", []):
			list.append(InputBindings.key(k))
		for m: MouseButton in a.get("mouse", []):
			list.append(InputBindings.mouse(m))
		for p: JoyButton in a.get("pad", []):
			var e := InputEventJoypadButton.new()
			e.button_index = p
			list.append(e)
		for axis: Array in a.get("axis", []):
			var m := InputEventJoypadMotion.new()
			m.axis = axis[0]
			m.axis_value = axis[1]
			list.append(m)
		out[action] = list
	return out


## The right stick, as a look delta for this frame (yaw, pitch), with a dead zone.
func look(delta: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() < DEADZONE:
		return Vector2.ZERO
	return v * LOOK_RATE * delta
