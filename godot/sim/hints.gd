## The game's one-time hints: each explains a rule the first time it matters, and once told it stays told
## for your character (SaveData.told), in every world and after every reload. Pure.
class_name Hints
extends RefCounted

## id -> what the hint says. Each world's own cold rule is the id "cold_<body>" (see text).
const TEXTS := {
	"dodge": "It's winding up! C boosts you clear; right mouse blocks, just in time parries.",
	"heavy": "Its plates blunt light blows. Hold left mouse to wind up a heavy one.",
	"lightning": "Lightning seeks the highest ground: get down off the ridge, or under a roof.",
	"air": "Your air is running low. Get back to air (the pod, a room with an oxygen generator, an oxygen relay): with none left, the suit stops keeping you alive.",
	"air_range": "The metres beside O2 are how far you can still walk out and make it back to air. Turn round well before they run out.",
	"breach": "A cracked suit leaks air, faster with every crack. H seals a crack with a Suit Patch (made in your pack, Tab).",
	"zero_g": "Off the shards you float, sinking slowly toward the dark. Space against rock pushes off it; with a Jump Jet fitted, hold Space to fly where you look.",
	"zero_g_mining": "Afloat, a drill blow has nothing to brace on: it bites softer and kicks you back off the rock. Stand on a shard to mine at full strength.",
	"fall": "Falls hurt, the harder the landing the more, and a very hard one cracks the suit.",
	"wear": "Every blow wears your tool a little, and worn it hits softer. A fabricator repairs it (Tab).",
	"base_air": "Your rooms' air comes from the oxygen generator, and it needs power: short of power, the air runs down (BASE AIR).",
	"night": "Night is coming. The suit loses heat outside: build a heater (B), or stay near the pod.",
	"milestone": "Some machines open at milestones: build a Milestone Terminal (B, factory page) and hand it parts (E) to open the next tier.",
	"cabin_air": "This ship carries no air: your suit drains while you fly. Build an Oxygen Tank block onto it; parked by an oxygen relay or the pod, it fills.",
	"machine_power": "Terraforming machines run on power: short of it they slow, and with none they stand idle and the planet's values stop rising (Power LOW, top right). Solar panels (B, factory page) run them by day; batteries carry the night.",
	"ship_power": "This ship's machines are short of power: drills, refineries and turrets slow, and stop at none. Build a Ship Solar Panel (works by day) or a Small Reactor onto it, and a Ship Battery to keep the spare.",
	"cave_dark": "No daylight this deep in a cave. T lights your suit lamp (it costs a little air).",
	"trauma": "Careful: if you fall, you wake at the pod weakened for a while (Trauma), less health and stamina.",
	"overloaded": "Your pack is over its 300 kg limit: overloaded, your stamina drains even at rest, so you soon can't swing or sprint. Put some in a chest (Tab shows the kg you carry).",
}

## What killed you -> how not to die of it next time. Creatures share one text (see death); the cold
## has one per world's gauge.
const DEATHS := {
	"creature": "Killed by a %s. Watch for its wind-up: C boosts you clear, right mouse blocks, and just in time it parries.",
	"plated": "Killed by a %s. Dodge (C) as it winds up, and hold left mouse for a heavy blow through its plates.",
	"fall": "The fall killed you. Climb down slopes rather than drop off them; a very hard landing also cracks the suit.",
	"meteor": "A meteor struck you. When the rings glow, keep moving or get indoors; a boost dodge (C) skids you clear.",
	"lightning": "Lightning struck you. In a storm get off high ground or under a roof; a boost dodge (C) in time saves you.",
	"air": "Your air ran out. Watch the metres beside O2 and turn back early; oxygen relays and canisters take you further.",
	"breach": "Your air leaked out through the cracked suit. Patch cracks at once (H), and carry Suit Patches.",
	"HEAT": "The cold got you. At night stand by a heater or get indoors before HEAT runs out.",
	"FILTER": "The spores choked you. On Verdance the filter clogs day and night: go roof to roof, and brew a Cold Ward to slow it.",
	"geyser": "A geyser scalded you. Geysers erupt on a steady beat: watch the steam build and step off the mound before it blows.",
	"void": "You fell into the dark between the shards. In the belt, look before you jump: the light gravity carries you far, and the jump jet saves a short one.",
	"COOL": "Cinder's sun cooked you. Work at night, or get under a roof before COOL runs out.",
}


## What hint `id` says.
static func text(id: String) -> String:
	if id.begins_with("cold_"):
		return Cold.BODY[id.trim_prefix("cold_")].danger
	return TEXTS[id]


## Whether `id` names a hint (a save's `told` may hold only these).
static func known(id: String) -> bool:
	# v12 T1: the tutorial's steps are kept in the same list (Tutorial.PREFIX).
	return TEXTS.has(id) or (id.begins_with("cold_") and Cold.BODY.has(id.trim_prefix("cold_"))) or Tutorial.known(id)


## What to say for `id` given the hints already `told`: its text the first time, "" once told.
static func tell(told: PackedStringArray, id: String) -> String:
	return "" if told.has(id) else text(id)


## What the death message says for dying of `cause` (Player.hurt_by) on `body`: what did it and the answer.
static func death(cause: String, body: String) -> String:
	if Creatures.DEFS.has(cause):
		var def: Dictionary = Creatures.DEFS[cause]
		return DEATHS["plated" if def.has("armor") else "creature"] % def.name
	match cause:
		"creature":
			return DEATHS.creature % "creature"
		"cold":
			return DEATHS[Cold.BODY[body].gauge]
	return DEATHS[cause]
