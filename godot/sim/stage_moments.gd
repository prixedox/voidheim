## v13 X2, stage moments: each terraforming stage gets a moment, not a toast. ORRA says one line as it
## arrives, and a stage card is written into the journal's logs (save.logs, as "stage:<body>:<stage>"),
## so the planet's changes are remembered in order. Pure.
class_name StageMoments
extends RefCounted

## Stage id -> ORRA's line as it arrives. Every stage past the first has one.
const LINES := {
	"haze": "Pressure reading above zero. There is air here now. Not much, but it's ours.",
	"blue_sky": "Look up. The sky's turned blue. You did that.",
	"thaw": "The ice is moving. I can hear it cracking from here.",
	"rain": "Rain on the hull. First rain this moon has had in a very long time.",
	"lakes": "The basins are holding water. Lakes, pilot. Actual lakes.",
	"moss": "Green on the rocks by the lake. Small, but alive.",
	"grass": "Grass is taking. It's spreading faster than I modelled.",
	"trees": "Trees. I'm going to need a new word for this place.",
	"breathable": "Air outside is breathable. You can take the helmet off. Go on.",
	"flowers": "Flowers on the plain. I didn't plan colours like these.",
	"insects": "Something's humming over the meadow. Insects. We have insects.",
	"fish": "Movement in the lake. Fish. Don't fall in.",
	"animals": "Herds on the plain. They don't know who made their world. That's fine.",
	"living": "Outhold is alive. It doesn't need us any more. That was the point.",
}


## v14 PT12: the tip as stage `stage` arrives: ORRA's line, and what the stage opens under it. The stage's
## message comes in the same second as its diary page or a guardian waking, which replace it; tips queue.
static func tip(stage: String) -> String:
	var line := "ORRA: %s" % LINES.get(stage, "")
	for s: Array in Terraform.STAGES:
		if s[0] == stage and String(s[3]) != "":
			return "%s\n%s: %s." % [line, s[1], s[3]]
	return line


## v13 Y3: the journal's stills, rendered from the game itself (tools/cards.sh): one per stage and one per
## kind of Holder writing, at STILL_SIZE.
const STILLS := "res://art/cards/%s.jpg"
const STILL_SIZE := Vector2i(480, 270)


## v14 Y3: the still of each diary page that isn't a stage's or a Holder log's, by what opens the page (its
## Story.DIARY trigger). "diary_*" are rendered by tools/diary_stills.sh; the rest are the cards' own.
const DIARY_STILLS := {"start": "diary_start", "goal:shelter": "diary_shelter", "boss:queen": "diary_queen",
	"goal:ship": "diary_ship", "visit:cinder": "diary_cinder", "boss:ember_titan": "diary_titan",
	"visit:rime": "diary_rime", "visit:verdance": "diary_verdance", "visit:shard_belt": "diary_belt",
	"boss:hulk_core": "diary_hulk", "goal:breathable": "breathable", "goal:records": "log_vault",
	"beacon": "diary_beacon"}


## v14 Z3: the plant stages' stills are posed over what was planted for them (Shots._card), grown: a
## vegetube for moss and grass, a tree spreader for trees.
const PLANTED_CARDS := ["moss", "grass", "trees"]


## Where those stills plant, seen from `at` looking at `low`: three spots spread across the view, the
## nearest `near` m out, so the growth fills the middle of the frame. Trees stand TREES_NEAR out: a tree
## spreader grows trees out to about 58 m (Flora: life 0.65 under vegetation's 0.9 tree threshold), and
## nearer, one grew round the camera.
const TREES_NEAR := 72.0


static func planting(at: Vector2, low: Vector2, near := 22.0) -> Array[Vector2]:
	var ahead := (low - at).normalized()
	var side := Vector2(-ahead.y, ahead.x)
	var spread := near * 0.7
	return [at + ahead * near, at + ahead * (near + 12.0) + side * spread, at + ahead * (near + 12.0) - side * spread]


## The still for a stage card's id, a Holder log's id or a diary page's ("" if it has none). A diary page
## opened by a stage or a Holder log shows that one's still (v14 Y3).
## The nearest shore to the pod on water at `level` (m): the first ground just above the water, higher inland
## and dropping into the water outward, found ring by ring out to 1.4 km; ZERO if there's none (v14 Z3, U3).
static func shore(gen: TerrainGen, level: float) -> Vector3:
	for r in range(40, 1400, 20):
		for i in 24:
			var a := TAU * i / 24.0
			var x := cos(a) * r
			var z := sin(a) * r
			var h := gen.height(x, z)
			if h > level + 0.5 and h < level + 2.0 and gen.height(x * 0.9, z * 0.9) > h and gen.height(x * 1.06, z * 1.06) < level - 1.0:
				return Vector3(x, h, z)
	return Vector3.ZERO


static func still(id: String) -> String:
	var name := ""
	if Story.is_diary(id):
		var trigger := String(Story.DIARY[id][0])
		if trigger.begins_with("stage:"):
			name = trigger.trim_prefix("stage:")
		elif trigger.begins_with("log:"):
			return still(trigger.trim_prefix("log:"))
		else:
			name = DIARY_STILLS.get(trigger, "")
	elif is_card(id):
		name = id.split(":")[-1]
	elif HolderLogs.LOGS.has(id):
		name = "log_wreck"
	elif HolderLogs.NOTES.has(id):
		name = "log_probe"
	elif HolderLogs.RECORDS.has(id):
		name = "log_vault"
	return STILLS % name if name != "" else ""


## The journal card's id for `stage` reached on `body`.
static func card_id(body: String, stage: String) -> String:
	return "stage:%s:%s" % [body, stage]


static func is_card(id: String) -> bool:
	return id.begins_with("stage:")


## A card a save may hold: a known body and a stage with a line.
static func known(id: String) -> bool:
	var parts := id.split(":")
	return parts.size() == 3 and parts[0] == "stage" and SolarSystem.BODIES.has(parts[1]) and LINES.has(parts[2])


## The cards due on `body` with its `planet` values that `logs` doesn't hold yet, oldest stage first.
static func due(body: String, planet: Dictionary, logs: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	var reached := Terraform.stage_index(planet)
	for i in range(1, reached + 1):
		var id := card_id(body, String(Terraform.STAGES[i][0]))
		if not logs.has(id):
			out.append(id)
	return out


## The card's [title, text] for the journal: the stage's name and what it brings, and ORRA's line.
static func card(id: String) -> Array[String]:
	var parts := id.split(":")
	var stage := parts[2] if parts.size() > 2 else ""
	for st: Array in Terraform.STAGES:
		if st[0] == stage:
			var body: String = SolarSystem.BODIES[parts[1]].name if SolarSystem.BODIES.has(parts[1]) else parts[1]
			return ["%s: %s" % [body, st[1]], "%s.\nORRA: \"%s\"" % [st[3], LINES.get(stage, "")]]
	return ["", ""]
