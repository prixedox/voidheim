## Achievements (v12 T6): thirty marks of what a pilot has done, read from facts Main gathers (see
## `check`): the journal's counters in `stats` (Journal), goals done, worlds walked and their stages, the
## Beacon's ending, logs read, co-op time, gear levels and foods eaten. Earned ones are kept in the
## character's `achievements` (SaveData), so they travel with the pilot like the journal. Pure.
class_name Achievements
extends RefCounted

## The landable worlds, in the order their visit marks are listed.
const WORLDS: Array[String] = ["outhold", "cinder", "rime", "verdance", "shard_belt"]
## How long a world must be walked (s) without a death there for "Untouched".
const CLEAN_SECONDS := 7200.0
## Seconds played together for "Not Alone".
const COOP_SECONDS := 60.0

## id -> {title, text (how it's earned), icon (a glyph on its badge), kind (its badge's colour, see COLORS)}.
## In the order the journal lists them.
const DEFS := {
	"first_ore": {"title": "Scratch the Surface", "text": "Mine your first deposit.", "icon": "⛏", "kind": "start"},
	"first_room": {"title": "Four Walls and Air", "text": "Build an oxygen generator in a sealed room.", "icon": "⌂", "kind": "start"},
	"factory": {"title": "Hands Off", "text": "Automate a miner, a belt and a smelter.", "icon": "⚙", "kind": "start"},
	"ship": {"title": "Lift", "text": "Build a ship that flies.", "icon": "▲", "kind": "start"},
	"visit_outhold": {"title": "Home Rock", "text": "Wake up on Outhold.", "icon": "●", "kind": "world"},
	"visit_cinder": {"title": "Into the Furnace", "text": "Set foot on Cinder.", "icon": "●", "kind": "world"},
	"visit_rime": {"title": "Cold Feet", "text": "Set foot on Rime.", "icon": "●", "kind": "world"},
	"visit_verdance": {"title": "Overgrown", "text": "Set foot on Verdance.", "icon": "●", "kind": "world"},
	"visit_shard_belt": {"title": "Shard Walker", "text": "Set foot in the Shard Belt.", "icon": "●", "kind": "world"},
	"boss_queen": {"title": "Regicide", "text": "Defeat the Rift Queen.", "icon": "♛", "kind": "boss"},
	"boss_ember_titan": {"title": "Embers Out", "text": "Defeat the Ember Titan.", "icon": "♛", "kind": "boss"},
	"boss_rime_wyrm": {"title": "Thaw the Wyrm", "text": "Defeat the Rime Wyrm.", "icon": "♛", "kind": "boss"},
	"boss_hulk_core": {"title": "Core Breach", "text": "Defeat the Hulk Core.", "icon": "♛", "kind": "boss"},
	"boss_bloom_mother": {"title": "Wilted", "text": "Defeat the Bloom Mother.", "icon": "♛", "kind": "boss"},
	"stage_blue_sky": {"title": "Blue Above", "text": "Bring Outhold to Blue Sky.", "icon": "☁", "kind": "terra"},
	"stage_rain": {"title": "First Rain", "text": "Make it rain on Outhold.", "icon": "☂", "kind": "terra"},
	"stage_grass": {"title": "Green Thumb", "text": "Grow grass on Outhold.", "icon": "❦", "kind": "terra"},
	"stage_breathable": {"title": "Helmet Off", "text": "Make Outhold's air breathable.", "icon": "☀", "kind": "terra"},
	"stage_living": {"title": "It Lives", "text": "Bring Outhold to a Living World.", "icon": "✿", "kind": "terra"},
	"ending_kept": {"title": "The Signal Kept", "text": "Light the Beacon over a world that breathes.", "icon": "✦", "kind": "story"},
	"ending_living": {"title": "The Signal Answered", "text": "Light the Beacon over a Living World.", "icon": "✦", "kind": "story"},
	"all_logs": {"title": "Archivist", "text": "Read every Holder log, record and field note.", "icon": "✎", "kind": "story"},
	"kills_100": {"title": "Pest Control", "text": "Kill 100 creatures.", "icon": "✕", "kind": "fight"},
	"kills_500": {"title": "Apex", "text": "Kill 500 creatures.", "icon": "✕", "kind": "fight"},
	"walked_50": {"title": "Long Walk", "text": "Cover 50 km on foot.", "icon": "➶", "kind": "travel"},
	"flown_200": {"title": "Frequent Flyer", "text": "Fly 200 km.", "icon": "➶", "kind": "travel"},
	"untouched": {"title": "Untouched", "text": "Spend two hours on one world without dying there.", "icon": "♥", "kind": "fight"},
	"coop": {"title": "Not Alone", "text": "Play together with a friend.", "icon": "☍", "kind": "travel"},
	"master_gear": {"title": "Masterwork", "text": "Upgrade a piece of gear to its highest level.", "icon": "⚒", "kind": "start"},
	"gourmet": {"title": "Gourmet", "text": "Eat every kind of food there is.", "icon": "☕", "kind": "story"},
}

## A badge's colour per kind.
const COLORS := {
	"start": Color(0.95, 0.75, 0.35), "world": Color(0.45, 0.75, 0.95), "boss": Color(0.9, 0.4, 0.35),
	"terra": Color(0.5, 0.85, 0.5), "story": Color(0.8, 0.6, 0.95), "fight": Color(0.95, 0.5, 0.3),
	"travel": Color(0.4, 0.85, 0.8),
}

## Goal indices (Goals.LIST) whose being done earns a mark.
const GOAL_MARKS := {"first_room": "shelter", "factory": "factory", "ship": "ship"}
## Outhold stages (Terraform.STAGES ids) whose reaching earns a mark.
const STAGE_MARKS := {"stage_blue_sky": "blue_sky", "stage_rain": "rain", "stage_grass": "grass",
	"stage_breathable": "breathable", "stage_living": "living"}


static func known(id: String) -> bool:
	return DEFS.has(id)


## Every mark `facts` has earned, in DEFS order. `facts`: {stats (Journal counters), goal (goals done),
## bodies (worlds set foot on), outhold_stage (Terraform stage index on Outhold), beacon_lit, ending
## ("living" | "kept" | ""), logs_read, logs_total, max_level (highest gear level), }. Missing keys count
## as nothing done.
static func check(facts: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in DEFS:
		if earned(id, facts):
			out.append(id)
	return out


## Whether `facts` earns mark `id`.
static func earned(id: String, facts: Dictionary) -> bool:
	var stats: Dictionary = facts.get("stats", {})
	var goal := int(facts.get("goal", 0))
	if GOAL_MARKS.has(id):
		return goal > _goal_index(GOAL_MARKS[id])
	if STAGE_MARKS.has(id):
		return int(facts.get("outhold_stage", 0)) >= _stage_index(STAGE_MARKS[id])
	if id.begins_with("visit_"):
		return (facts.get("bodies", []) as Array).has(id.trim_prefix("visit_"))
	if id.begins_with("boss_"):
		return float(stats.get("killed:" + id.trim_prefix("boss_"), 0.0)) >= 1.0
	match id:
		"first_ore":
			return float(stats.get("mined", 0.0)) >= 1.0
		"ending_kept":
			return bool(facts.get("beacon_lit", false)) and facts.get("ending", "") == "kept"
		"ending_living":
			return bool(facts.get("beacon_lit", false)) and facts.get("ending", "") == "living"
		"all_logs":
			return int(facts.get("logs_total", 0)) > 0 and int(facts.get("logs_read", 0)) >= int(facts.logs_total)
		"kills_100":
			return float(stats.get("kills", 0.0)) >= 100.0
		"kills_500":
			return float(stats.get("kills", 0.0)) >= 500.0
		"walked_50":
			return float(stats.get("walked", 0.0)) >= 50000.0
		"flown_200":
			return float(stats.get("flown", 0.0)) >= 200000.0
		"untouched":
			return untouched(stats)
		"coop":
			return float(stats.get("coop", 0.0)) >= COOP_SECONDS
		"master_gear":
			return int(facts.get("max_level", 1)) >= Gear.MAX_LEVEL
		"gourmet":
			return foods_eaten(stats) >= Food.DEFS.size()
	return false


## Whether any world has been walked CLEAN_SECONDS with no death there ("deaths:<body>").
static func untouched(stats: Dictionary) -> bool:
	for w in WORLDS:
		if float(stats.get("time:" + w, 0.0)) >= CLEAN_SECONDS and float(stats.get("deaths:" + w, 0.0)) == 0.0:
			return true
	return false


## How many kinds of food have been eaten at least once ("ate:<food>").
static func foods_eaten(stats: Dictionary) -> int:
	var n := 0
	for f: String in Food.DEFS:
		if float(stats.get("ate:" + f, 0.0)) >= 1.0:
			n += 1
	return n


## Marks in `now` not in `had`, in order: the ones to announce.
static func fresh(had: PackedStringArray, now: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in now:
		if not had.has(id):
			out.append(id)
	return out


## A save's achievements list is well formed: known ids, each once.
static func valid(list: Variant) -> bool:
	if typeof(list) != TYPE_ARRAY and typeof(list) != TYPE_PACKED_STRING_ARRAY:
		return false
	var seen := {}
	for x: Variant in list:
		if typeof(x) != TYPE_STRING or not DEFS.has(x) or seen.has(x):
			return false
		seen[x] = true
	return true


static func _goal_index(id: String) -> int:
	for i in Goals.LIST.size():
		if Goals.LIST[i][0] == id:
			return i
	return Goals.LIST.size()


static func _stage_index(id: String) -> int:
	for i in Terraform.STAGES.size():
		if Terraform.STAGES[i][0] == id:
			return i
	return Terraform.STAGES.size()
