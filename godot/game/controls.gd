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
	# On a pad, a tap of Back (held, Back opens the quick wheel instead; see _pad_back).
	"inventory": {"name": "Pack and crafting", "key": [KEY_TAB]},
	"build": {"name": "Build", "key": [KEY_B], "pad": [JOY_BUTTON_DPAD_UP]},
	"remove": {"name": "Take down", "key": [KEY_X], "pad": [JOY_BUTTON_B]},
	# v14 Y4: Creative flight's way down (Space with Shift still sinks too). Shares B with "remove", which
	# only build modes read, and you don't fly while building.
	"sink": {"name": "Sink (Creative flight)", "key": [KEY_CTRL], "pad": [JOY_BUTTON_B]},
	"blueprint": {"name": "Blueprint", "key": [KEY_K]},
	"grid": {"name": "Ship grid size", "key": [KEY_Y]},
	# Shares the bumper with lock_on, which build modes don't read.
	"rotate": {"name": "Rotate", "key": [KEY_R], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"production": {"name": "Production", "key": [KEY_P], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	# In build modes the d-pad's sides step through the pieces (the keyboard's digits pick directly); they
	# share the buttons with production and the map, which build modes don't read.
	"pick_next": {"name": "Next piece (building)", "key": [KEY_BRACKETRIGHT], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	"pick_prev": {"name": "Previous piece (building)", "key": [KEY_BRACKETLEFT], "pad": [JOY_BUTTON_DPAD_LEFT]},
	"ship_build": {"name": "Build ships", "key": [KEY_G], "pad": [JOY_BUTTON_DPAD_DOWN]},
	"system_map": {"name": "System map", "key": [KEY_M], "pad": [JOY_BUTTON_DPAD_LEFT]},
	# From the pilot's seat: the flown ship's cargo panel (and, docked, the station's cargo to load).
	"cargo": {"name": "Ship's cargo (flying)", "key": [KEY_U]},
	# v12 T5: the co-op player list (names, pings, the host's kick).
	"players": {"name": "Players (co-op)", "key": [KEY_O]},
	"pause": {"name": "Pause", "key": [KEY_ESCAPE], "pad": [JOY_BUTTON_START]},
}
## Actions with no pad button of their own: every standard button is taken. Walking is the stick's tilt;
## the pack is a tap of Back, and the rest sit on the quick wheel (Back held, see WHEEL).
const KEYBOARD_ONLY := ["walk", "blueprint", "lamp", "fire", "grid", "cargo", "inventory", "players"]
## The quick wheel's slots, clockwise from the top: [label, action, or a key (the log is L, not an action)].
const WHEEL := [
	["Suit lamp", "lamp"], ["Fire caster", "fire"], ["Ship's cargo", "cargo"], ["Log", KEY_L],
	["Blueprint", "blueprint"], ["Ship grid size", "grid"], ["Players", "players"],
]
## How long Back must be held to open the wheel rather than the pack.
const WHEEL_HOLD := 0.3
## Right-stick look speed (radians per second at full tilt), the stick's dead zone, and its response curve
## (the tilt past the dead zone raised to this: fine aim near the centre, full speed at the rim).
const LOOK_RATE := 2.6
const DEADZONE := 0.15
const LOOK_CURVE := 1.7

## Whether the last input came from a pad: prompts and hints name its buttons, and panels give it focus.
signal device_changed(pad: bool)
var pad_active := false

var _back_held := -1.0
var _wheel: QuickWheel = null
var _focus_wait := 0.0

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
	# Keys the player rebound (KeybindPanel), over the game's own.
	# (Capture loads after this autoload, so its test is read off the command line here.)
	var posed := Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--capture=") or a.begins_with("--check=") or a.begins_with("--bench="))
	if FileAccess.file_exists(KeybindPanel.PATH) and not posed:
		var r := VoidSettings.parse_binds(FileAccess.get_file_as_string(KeybindPanel.PATH), ACTIONS.keys())
		for e: String in r.errors:
			push_warning("keys: " + e)
		for action: String in r.binds:
			rebind(action, r.binds[action])


## A key or mouse button as the keys file writes it ("key:<physical keycode>", "mouse:<button>"); "" for
## anything else.
static func bind_text(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		return "key:%d" % (k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	if e is InputEventMouseButton:
		return "mouse:%d" % (e as InputEventMouseButton).button_index
	return ""


## Replace `action`'s keyboard and mouse bindings with `binds` (bind_text form); its pad bindings stay.
static func rebind(action: String, binds: Array) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			InputMap.action_erase_event(action, e)
	for b: String in binds:
		var code := int(b.get_slice(":", 1))
		InputMap.action_add_event(action, InputBindings.key(code as Key) if b.begins_with("key:") else InputBindings.mouse(code as MouseButton))


## Every action's keyboard and mouse bindings in force, in bind_text form.
static func desk_binds() -> Dictionary:
	var out := {}
	for action: String in ACTIONS:
		var list := []
		for e in InputMap.action_get_events(action):
			var t := bind_text(e)
			if t != "":
				list.append(t)
		if not list.is_empty():
			out[action] = list
	return out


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
		if pad.is_empty():
			pad.append(pad_route(action))
		out.append(PackedStringArray([ACTIONS[action].name, ", ".join(desk), ", ".join(pad)]))
	return out


## One binding as the controls page writes it: the key on this keyboard's layout, a mouse button, or a pad
## control.
static func event_text(e: InputEvent) -> String:
	if e is InputEventKey:
		var physical := (e as InputEventKey).physical_keycode
		var on_layout := layout_key(physical, DisplayServer.get_name())
		return OS.get_keycode_string(on_layout if on_layout != KEY_NONE else physical)
	if e is InputEventMouseButton:
		return MOUSE_NAMES[(e as InputEventMouseButton).button_index]
	if e is InputEventJoypadButton:
		return PAD_NAMES[(e as InputEventJoypadButton).button_index]
	var m := e as InputEventJoypadMotion
	return AXIS_NAMES[Vector2i(m.axis, signi(roundi(m.axis_value)))]


## v14 B1: the key a physical key makes on this keyboard's layout, or KEY_NONE where the display (`display`,
## DisplayServer.get_name()) has no keyboard to ask: a headless run printed "Not supported by this display
## server" for every key on the controls page, 31 errors in every check's log.
static func layout_key(physical: Key, display: String) -> Key:
	if display == "headless":
		return KEY_NONE
	return DisplayServer.keyboard_get_keycode_from_physical(physical)


## How a pad reaches a keyboard-only action: "Back" for the pack, "Back (hold): wheel" for the wheel's,
## "" for none.
static func pad_route(action: String) -> String:
	if action == "inventory":
		return "Back"
	for slot: Array in WHEEL:
		if slot[1] is String and slot[1] == action:
			return "Back (hold): wheel"
	return ""


## The right stick, as a look delta for this frame (yaw, pitch): a radial dead zone, then the response curve.
func look(delta: float) -> Vector2:
	if _wheel != null and _wheel.visible:
		return Vector2.ZERO
	return stick_curve(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))) * LOOK_RATE * delta


## A stick's tilt past the dead zone, rescaled to 0..1 and curved; the direction kept.
static func stick_curve(v: Vector2) -> Vector2:
	var tilt := v.length()
	if tilt < DEADZONE:
		return Vector2.ZERO
	var past := clampf((tilt - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)
	return v / tilt * pow(past, LOOK_CURVE)


## What to press for `action` on the device in use: the key (or mouse button) or the pad control.
func prompt(action: String) -> String:
	return prompt_for(action, pad_active)


static func prompt_for(action: String, pad: bool) -> String:
	# Before the bindings are registered (a script run, the unit tests), the defaults in ACTIONS answer.
	var list: Array = InputMap.action_get_events(action) if InputMap.has_action(action) else events().get(action, [])
	if list.is_empty() and not ACTIONS.has(action):
		return ""
	for e: InputEvent in list:
		var is_pad := e is InputEventJoypadButton or e is InputEventJoypadMotion
		if is_pad == pad:
			return event_text(e)
	return pad_route(action) if pad else ""


## `text` with its keyboard prompts ("(E)", "(Tab)", "H seals", "left mouse") named for the pad when one is
## in use; unchanged on the keyboard. Hints are written for the keyboard, so this is how they reach a pad.
func glyphs(text: String) -> String:
	return pad_glyphs(text) if pad_active else text


static func pad_glyphs(text: String) -> String:
	var by_key := {"L": "Back (hold): Log"}
	for action: String in ACTIONS:
		var pad := prompt_for(action, true)
		if pad == "":
			continue
		for k: Key in (ACTIONS[action] as Dictionary).get("key", []):
			if not by_key.has(OS.get_keycode_string(k)):
				by_key[OS.get_keycode_string(k)] = pad
	var use := prompt_for("use", true)
	var out := text.replace("left mouse", use).replace("right mouse", prompt_for("block", true))
	out = out.replace("Left click", use).replace("left click", use).replace("0 next page", "D-pad left/right other pieces")
	# "(Tab)", "(E)", or a lone capital key letter before a space or a stop ("H seals"); A and I are words.
	var re := RegEx.create_from_string("\\(([A-Z][a-z]*)\\)|\\b([B-HJ-Z])\\b(?=[ ,.;:)])")
	var parts := PackedStringArray()
	var at := 0
	for m in re.search_all(out):
		var name := m.get_string(1) if m.get_string(1) != "" else m.get_string(2)
		if not by_key.has(name):
			continue
		parts.append(out.substr(at, m.get_start() - at))
		parts.append(("(%s)" if m.get_string(1) != "" else "%s") % by_key[name])
		at = m.get_end()
	parts.append(out.substr(at))
	return "".join(parts)


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5)
	var desk := event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 4.0)
	if pad != desk and pad != pad_active:
		pad_active = pad
		device_changed.emit(pad)
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_BACK:
		_pad_back((event as InputEventJoypadButton).pressed)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# B shuts the panel on top, as Escape or its own key would.
		if PadFocus.close_top(get_tree()):
			get_viewport().set_input_as_handled()


## Back: a tap opens the pack; held past WHEEL_HOLD, the quick wheel, whose slot under the stick fires on
## release.
func _pad_back(pressed: bool) -> void:
	if pressed:
		_back_held = 0.0
		return
	if _wheel != null and _wheel.visible:
		var slot := _wheel.close()
		if slot >= 0:
			fire(WHEEL[slot][1])
	elif _back_held >= 0.0:
		fire("inventory")
	_back_held = -1.0


## Press and release `what` (an action, or a key) as if it came from the keyboard.
func fire(what: Variant) -> void:
	var down: InputEvent
	if what is String:
		var a := InputEventAction.new()
		a.action = what
		a.pressed = true
		down = a
	else:
		var k := InputEventKey.new()
		k.keycode = what
		k.physical_keycode = what
		k.pressed = true
		down = k
	var up := down.duplicate() as InputEvent
	if up is InputEventAction:
		(up as InputEventAction).pressed = false
	else:
		(up as InputEventKey).pressed = false
	Input.parse_input_event(down)
	Input.parse_input_event(up)


func _process(delta: float) -> void:
	if _back_held >= 0.0 and (_wheel == null or not _wheel.visible):
		_back_held += delta
		if _back_held >= WHEEL_HOLD and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if _wheel == null:
				_wheel = QuickWheel.new()
				get_tree().root.add_child(_wheel)
			var labels := PackedStringArray()
			for slot: Array in WHEEL:
				labels.append(slot[0])
			_wheel.open(labels)
	if _wheel != null and _wheel.visible:
		var aim := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		aim += Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		_wheel.aim(aim)
	# A pad in a panel needs a button to start from; back in play, no button may keep focus (A would press it).
	_focus_wait -= delta
	if _focus_wait > 0.0:
		return
	_focus_wait = 0.2
	var owner := get_viewport().gui_get_focus_owner()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if owner != null:
			owner.release_focus()
	elif pad_active and owner == null:
		PadFocus.focus_top(get_tree())
