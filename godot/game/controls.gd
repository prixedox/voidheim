## Every control in one table, keyboard, mouse and pad side by side, bound at start through the shared
## engine's InputBindings (an autoload, so the bindings are in before anything reads input). Also the
## right stick's look, which is read as an axis rather than an action.
extends Node

## action -> {name: what the controls page calls it, key: physical keys (a QWERTZ or AZERTY layout doesn't move them), mouse: buttons, pad:
## buttons, axis: [[axis, direction]]}.
const ACTIONS := {
	"move_forward": {"name": "Move forward", "key": [KEY_W], "axis": [[JOY_AXIS_LEFT_Y, -1.0]]},
	"move_back": {"name": "Move back", "key": [KEY_S], "axis": [[JOY_AXIS_LEFT_Y, 1.0]]},
	"move_left": {"name": "Move left", "key": [KEY_A], "axis": [[JOY_AXIS_LEFT_X, -1.0]]},
	"move_right": {"name": "Move right", "key": [KEY_D], "axis": [[JOY_AXIS_LEFT_X, 1.0]]},
	"jump": {"name": "Jump", "key": [KEY_SPACE], "pad": [JOY_BUTTON_A]},
	"sprint": {"name": "Sprint", "key": [KEY_SHIFT], "pad": [JOY_BUTTON_LEFT_STICK]},
	"walk": {"name": "Walk", "key": [KEY_ALT]},
	"use": {"name": "Swing, mine, place (hold: heavy blow)", "mouse": [MOUSE_BUTTON_LEFT], "axis": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"block": {"name": "Block (just in time: parry)", "mouse": [MOUSE_BUTTON_RIGHT], "axis": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"dodge": {"name": "Boost dodge", "key": [KEY_C], "pad": [JOY_BUTTON_LEFT_SHOULDER]},
	"lock_on": {"name": "Lock on", "key": [KEY_Q], "mouse": [MOUSE_BUTTON_MIDDLE], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"interact": {"name": "Use, board, talk", "key": [KEY_E], "pad": [JOY_BUTTON_X]},
	"eat": {"name": "Eat", "key": [KEY_F], "pad": [JOY_BUTTON_Y]},
	"patch": {"name": "Patch the suit", "key": [KEY_H], "pad": [JOY_BUTTON_RIGHT_STICK]},
	"lamp": {"name": "Suit lamp", "key": [KEY_T]},
	"fire": {"name": "Fire caster", "key": [KEY_V]},
	"inventory": {"name": "Pack and crafting", "key": [KEY_TAB], "pad": [JOY_BUTTON_BACK]},
	"build": {"name": "Build", "key": [KEY_B], "pad": [JOY_BUTTON_DPAD_UP]},
	"remove": {"name": "Take down", "key": [KEY_X], "pad": [JOY_BUTTON_B]},
	"blueprint": {"name": "Blueprint", "key": [KEY_K]},
	"grid": {"name": "Ship grid size", "key": [KEY_Y]},
	# Shares the bumper with lock_on, which build modes don't read.
	"rotate": {"name": "Rotate", "key": [KEY_R], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"production": {"name": "Production", "key": [KEY_P], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	"ship_build": {"name": "Build ships", "key": [KEY_G], "pad": [JOY_BUTTON_DPAD_DOWN]},
	"system_map": {"name": "System map", "key": [KEY_M], "pad": [JOY_BUTTON_DPAD_LEFT]},
	# From the pilot's seat: the flown ship's cargo panel (and, docked, the station's cargo to load).
	"cargo": {"name": "Ship's cargo (flying)", "key": [KEY_U]},
	"pause": {"name": "Pause", "key": [KEY_ESCAPE], "pad": [JOY_BUTTON_START]},
}
## Actions with no pad control: every standard button is taken. Walking is the stick's tilt; the
## blueprint tool, the suit lamp and the caster wait for a radial menu.
const KEYBOARD_ONLY := ["walk", "blueprint", "lamp", "fire", "grid", "cargo"]
## Right-stick look speed (radians per second at full tilt), and the stick's dead zone.
const LOOK_RATE := 2.6
const DEADZONE := 0.15

## How the controls page names mouse buttons, pad buttons and stick directions.
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse"}
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}
## Keyed by (axis, direction).
const AXIS_NAMES := {
	Vector2i(JOY_AXIS_LEFT_Y, -1): "Left stick up", Vector2i(JOY_AXIS_LEFT_Y, 1): "Left stick down",
	Vector2i(JOY_AXIS_LEFT_X, -1): "Left stick left", Vector2i(JOY_AXIS_LEFT_X, 1): "Left stick right",
	Vector2i(JOY_AXIS_TRIGGER_LEFT, 1): "LT", Vector2i(JOY_AXIS_TRIGGER_RIGHT, 1): "RT",
}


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


## The controls page's rows, in ACTIONS order: [name, keys and mouse buttons, pad controls], read from the
## bindings in force (InputMap), so the page shows what the game really answers to.
static func rows() -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for action: String in ACTIONS:
		var desk := PackedStringArray()
		var pad := PackedStringArray()
		for e in InputMap.action_get_events(action):
			if e is InputEventKey or e is InputEventMouseButton:
				desk.append(event_text(e))
			else:
				pad.append(event_text(e))
		out.append(PackedStringArray([ACTIONS[action].name, ", ".join(desk), ", ".join(pad)]))
	return out


## One binding as the controls page writes it: the key on this keyboard's layout, a mouse button, or a pad
## control.
static func event_text(e: InputEvent) -> String:
	if e is InputEventKey:
		var physical := (e as InputEventKey).physical_keycode
		var on_layout := DisplayServer.keyboard_get_keycode_from_physical(physical)
		return OS.get_keycode_string(on_layout if on_layout != KEY_NONE else physical)
	if e is InputEventMouseButton:
		return MOUSE_NAMES[(e as InputEventMouseButton).button_index]
	if e is InputEventJoypadButton:
		return PAD_NAMES[(e as InputEventJoypadButton).button_index]
	var m := e as InputEventJoypadMotion
	return AXIS_NAMES[Vector2i(m.axis, signi(roundi(m.axis_value)))]


## The right stick, as a look delta for this frame (yaw, pitch), with a dead zone.
func look(delta: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() < DEADZONE:
		return Vector2.ZERO
	return v * LOOK_RATE * delta
