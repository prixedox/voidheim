## The first hour's tutorial (v12 T1): a short chain of steps from the crash to a room with air, each shown as
## a card with the key to press and, where there is one, a marker over the thing to press it at. Steps are
## met by a look at the game's state, in order, and once met stay met for your character: they are kept in
## SaveData.told as "tut_<id>" (Hints.known accepts them), so saves need no new field. The whole flow can be
## switched off in the settings (VoidSettings "tutorial") or skipped from its card. A card names where to
## find what the home plains don't give (v14 PT7: copper, 144 m out at the nearest). Pure.
class_name Tutorial
extends RefCounted

## The prefix a step's id carries in SaveData.told.
const PREFIX := "tut_"
## How long the crash card stays before the flow moves on by itself (seconds), and how far you must look
## round (radians of yaw) and walk (metres) for those steps.
const CRASH_SECONDS := 7.0
const LOOK_TURN := 2.0
const WALK_METRES := 12.0
## How near (m) the marker looks for the thing a step points at.
const REACH := 60.0

## In order: {id, title, text (a "%s" takes the key's name, from `action`), action (Controls.ACTIONS, "" for
## none), target: what the marker points at ("node", "fabricator", "smelter", "pod", "" for nothing)}.
const STEPS := [
	{"id": "crash", "title": "Down on Outhold", "text": "Your pod came down hard on a dead moon. Its air keeps you alive near it; out there, your suit's tank is all you have.", "action": "", "target": "pod"},
	{"id": "look", "title": "Look around", "text": "Move the mouse to look around. The compass at the top marks the pod and what you find.", "action": "", "target": ""},
	{"id": "move", "title": "Walk", "text": "Walk with W A S D; hold %s to sprint. Stay inside your air: the metres beside O2 say how far.", "action": "sprint", "target": ""},
	{"id": "drill", "title": "Your first ore", "text": "Swing your drill at a boulder or a rusty deposit (%s) for stone and iron ore.", "action": "use", "target": "node"},
	{"id": "canister", "title": "Air to carry", "text": "Open your pack (%s) and make an Oxygen Canister from water ice: it refills your tank anywhere.", "action": "inventory", "target": ""},
	{"id": "fabricator", "title": "A fabricator", "text": "In your pack (%s) make a Fabricator Kit, then place it: it makes the kits for everything else.", "action": "inventory", "target": ""},
	{"id": "smelter", "title": "A smelter", "text": "At the fabricator (%s) make a Smelter Kit and place it beside: it turns ore into ingots.", "action": "interact", "target": "fabricator"},
	{"id": "room", "title": "A room with air", "text": "Press %s to build: a floor, walls, a roof and an oxygen generator inside make a room you can breathe in. The generator wants copper ore: it lies in the canyons past the plains, so take a canister.", "action": "build", "target": "smelter"},
]


## The id step `id` is kept under in SaveData.told.
static func told_id(id: String) -> String:
	return PREFIX + id


## Whether `told_entry` (from SaveData.told) names a tutorial step.
static func known(told_entry: String) -> bool:
	if not told_entry.begins_with(PREFIX):
		return false
	var id := told_entry.trim_prefix(PREFIX)
	return id == "skip" or index(id) >= 0


## The index of step `id` in STEPS, or -1.
static func index(id: String) -> int:
	for i in STEPS.size():
		if STEPS[i].id == id:
			return i
	return -1


## The step you're on given `told`: the first not yet met, or -1 when every step is done or skipped.
static func current(told: PackedStringArray) -> int:
	if told.has(told_id("skip")):
		return -1
	for i in STEPS.size():
		if not told.has(told_id(STEPS[i].id)):
			return i
	return -1


## Whether step `i` is met in `state`: {seconds (since the flow began), turned (radians looked round),
## walked (metres), inventory, stations: [kind], built: {kind: n}, goal (Goals index)}. Later goals met
## already (an old save) count as having done the steps they need.
static func met(i: int, state: Dictionary) -> bool:
	var inv: Dictionary = state.get("inventory", {})
	var stations: Array = state.get("stations", [])
	var built: Dictionary = state.get("built", {})
	var goal := int(state.get("goal", 0))
	match STEPS[i].id:
		"crash":
			return float(state.get("seconds", 0.0)) >= CRASH_SECONDS
		"look":
			return float(state.get("turned", 0.0)) >= LOOK_TURN
		"move":
			return float(state.get("walked", 0.0)) >= WALK_METRES
		"drill":
			return goal > Goals.index("ore") or Inventory.count(inv, "stone") + Inventory.count(inv, "iron_ore") >= 1
		"canister":
			return Inventory.count(inv, "oxygen_canister") >= 1 or goal > Goals.index("shelter")
		"fabricator":
			return stations.has("fabricator") or goal > Goals.index("fabricator")
		"smelter":
			return stations.has("smelter") or goal > Goals.index("ingot")
		"room":
			return built.has("o2_generator") or goal > Goals.index("shelter")
	return false


## `told` with every step met in `state` added, in order, stopping at the first not met (so the cards come
## one at a time). Returns the new told; the same when nothing changed.
static func advance(told: PackedStringArray, state: Dictionary) -> PackedStringArray:
	var out := told.duplicate()
	var i := current(out)
	while i >= 0 and met(i, state):
		out.append(told_id(STEPS[i].id))
		i = current(out)
	return out


## `told` with the whole flow marked skipped.
static func skip(told: PackedStringArray) -> PackedStringArray:
	var out := told.duplicate()
	if not out.has(told_id("skip")):
		out.append(told_id("skip"))
	return out


## Step `i`'s card text with `key` (the bound key's name) put in; `key` unused for steps with no action.
static func card(i: int, key: String) -> String:
	var text: String = STEPS[i].text
	return text % key if text.contains("%s") else text


## "3 / 8": where step `i` stands in the flow.
static func progress(i: int) -> String:
	return "%d / %d" % [i + 1, STEPS.size()]
