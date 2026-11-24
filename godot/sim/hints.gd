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
	"fall": "Falls hurt, the harder the landing the more, and a very hard one cracks the suit.",
	"wear": "Every blow wears your tool a little, and worn it hits softer. A fabricator repairs it (Tab).",
	"base_air": "Your rooms' air comes from the oxygen generator, and it needs power: short of power, the air runs down (BASE AIR).",
	"trauma": "Careful: if you fall, you wake at the pod weakened for a while (Trauma), less health and stamina.",
}


## What hint `id` says.
static func text(id: String) -> String:
	if id.begins_with("cold_"):
		return Cold.BODY[id.trim_prefix("cold_")].danger
	return TEXTS[id]


## Whether `id` names a hint (a save's `told` may hold only these).
static func known(id: String) -> bool:
	return TEXTS.has(id) or (id.begins_with("cold_") and Cold.BODY.has(id.trim_prefix("cold_")))


## What to say for `id` given the hints already `told`: its text the first time, "" once told.
static func tell(told: PackedStringArray, id: String) -> String:
	return "" if told.has(id) else text(id)
