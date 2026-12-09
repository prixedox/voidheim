## The story's own voice: the pilot's diary, the opening and the two endings (v12). The Holders' logs,
## field notes and vault records tell what happened before you (HolderLogs); this tells who you are and
## what you choose. The arc:
##   You are a contract salvager for Meridian Concern, sent alone to Outhold on the Holders' beacon loop
##   to "reclaim abandoned Council property" before Meridian's colony ships come. You make the moon
##   breathe because that's the job. Mid-game (the Cinder logs, or the first guardian) the job turns: the
##   recall that emptied the moons was Meridian's, sent to clear the way for its warship in the Belt, and
##   the forty Holders who left are asleep at the Belt's far relay, waiting for the Beacon's call. The
##   Beacon, lit over a breathing Outhold, calls them home instead of Meridian.
## Diary entries go into the save's `logs` with the Holders' (ids "d01"…). Pure.
class_name Story
extends RefCounted

## Lines shown over the opening (the pod coming down), one at a time.
const OPENING := [
	"Meridian Concern, salvage contract 4471. One pilot, one pod, one moon.",
	"Outhold. Abandoned by the Holding Council eleven years ago. A beacon still repeats on the long band.",
	"Your orders: reclaim the Council's machines, make the air fit for Meridian's colony ships, and report.",
	"The pod's heat shield is failing. The ground is coming up fast.",
	"Whatever happens down there, you are on your own.",
]

## The pilot's diary. id -> [trigger, title, text]. Triggers:
##   "start"            the first goal is met (your first ore)
##   "goal:<id>"        that goal (Goals.LIST) is behind you
##   "visit:<body>"     you've stood on that world
##   "stage:<id>"       Outhold has reached that terraforming stage (Terraform.STAGES)
##   "boss:<id>"        that guardian is beaten (Bosses)
##   "log:<id>"         you've read that Holder log, note or record
##   "beacon"           the Beacon is lit
const DIARY := {
	"d01": ["start", "Day One", "The pod is a write-off and the air gauge says forty minutes. There's a heater out there, the Holders' by the look of it, cold for years. Meridian's briefing called this salvage. It looks more like somebody's home with the door left open."],
	"d02": ["goal:shelter", "Four Walls", "Built a room around an oxygen generator and slept in it with my helmet off. Meridian's manual says a salvager should never get attached to a site. The manual has never slept on Outhold."],
	"d03": ["stage:haze", "Haze", "The sky went from black to a dirty brown today. My heaters, and the Holders' old ones I got running beside them. Two crews' worth of machines, eleven years apart, working the same sky."],
	"d04": ["boss:queen", "The Queen", "The thing in the canyons is dead. The Holders' logs said it woke when the haze came. I keep thinking: it was here first. We all were somewhere first, once."],
	"d05": ["stage:blue_sky", "Blue", "Blue sky over Outhold. I sent Meridian the report: \"site progressing, atmosphere stage three.\" I didn't tell them I sat on the pod's roof for an hour and just looked."],
	"d06": ["goal:ship", "Wings", "The ship flies. The Holders' drawings, my welds. Meridian wants me to survey Cinder for rods and Rime for ice. They didn't say what for. They never say what for."],
	"d07": ["visit:cinder", "Furnace Moon", "Cinder burns. The Holders' reactor still ticks in its canyon, waiting for someone to carry rods home. I loaded the hold and found myself saying \"home\" about Outhold."],
	# The turn: the Cinder logs (h19, the recall through Meridian's relay) or the Titan, whichever first.
	"d08": ["log:h19", "The Recall", "Read the Holders' log about the recall. Signed by the Council, sent through Meridian's relay. My contract is signed by the Council too. Sent through Meridian's relay. I checked twice."],
	"d09": ["log:h21", "Empty", "Meridian paid the Holders to leave the moons empty so their warship could strip the Belt. Now Meridian pays me to fill them again, for colony ships. Ships that need a breathing world and a quiet Belt. I am the second half of the same plan."],
	"d10": ["boss:ember_titan", "The Titan", "The Titan fell. Its heart glows on my bench beside the Holders' one. Two crews, two hearts. I wonder if Vey felt like this: a long way from anyone, doing the right job for the wrong people."],
	"d11": ["visit:rime", "Rime", "Rime's vents are still open. Somebody kept them open for years after everyone left. I know who now. Vey. The ice remembers her boot prints."],
	"d12": ["log:h24", "Forty Sleepers", "The pickup never went home. Forty Holders asleep at the Belt's far relay, waiting for a signal that only the Beacon can send. Meridian's warship holds the relay. Meridian's colony ships are coming for the moons. And I'm the one standing between them."],
	"d13": ["visit:verdance", "Seed Vault", "Verdance. The seed vault breathed out and the whole moon grew. Ilse's ledger says every cutting here was meant for the three moons. Meant for Outhold. Meant for a world that would be kept, not sold."],
	"d14": ["stage:grass", "Grass", "Grass on Outhold. I stopped sending Meridian reports a week ago. They haven't asked. I think they're counting on the air doing my talking for me."],
	"d15": ["visit:shard_belt", "The Belt", "The Belt is a moon that came apart and never fell back together. The warship's drones patrol it like it's still at war. Somewhere past the last shard, the far relay turns, and forty people sleep in it."],
	"d16": ["boss:hulk_core", "Hulk", "The warship's core is dead. Its orders died with it: hold the relay, answer no call from the moons. The relay is open now. Whatever I send from Outhold will reach the sleepers first."],
	"d17": ["goal:breathable", "Air", "Took my helmet off on Outhold today. Meridian's ships can land any time now; the contract is done. Except the Beacon isn't lit, and the Beacon decides who answers. I'm not done."],
	"d18": ["goal:records", "Drawings", "Every vault read. The frame, the lens, the cells, the seed ledger. The Holders left me everything but the will to finish it. That part I brought myself, apparently."],
	"d19": ["stage:living", "Alive", "Herds on the plains, fish in the lakes, birds over the Holders' old heaters. Outhold isn't salvage. It never was. When the Beacon calls, the sleepers will wake to a world worth coming home to."],
	"d20": ["beacon", "Lit", "The Beacon is lit. Whoever answers, the moon is kept, and it breathes. I signed Meridian's contract as a salvager. I'll sign the Holders' as a holder."],
}

## The two endings, picked by how far Outhold lived when the Beacon was lit (see ending_variant).
const ENDINGS := {
	# The Beacon lit over a Living World: the sleepers wake and come home, and Meridian finds the moons kept.
	"living": [
		"The Beacon's light goes up through Outhold's living air.",
		"At the Belt's far relay, forty sleepers wake to a signal they waited eleven years for.",
		"Their ship turns home. Not to the Council's world, not to Meridian's. To Outhold.",
		"Meridian's colony fleet arrives a season later and finds the moons already kept: herds on the plains, the seed vault's forests on the hills, and fifty-one names on the Holders' charter.",
		"Fifty-one, counting Vey, whose name Ilse wrote in first.",
		"Counting you.",
		"OUTHOLD IS KEPT.",
	],
	# The Beacon lit over a world that breathes but doesn't yet live: the sleepers wake, and the work goes on.
	"kept": [
		"The Beacon's light goes up through Outhold's thin new air.",
		"At the Belt's far relay, forty sleepers wake and read what you sent: the moon breathes, the warship is dead, come home.",
		"They come. The plains are still bare and the lakes still empty, but the heaters run, and there is air.",
		"Ilse walks out of the ship with the seed ledger under her arm and looks at the bare ground for a long time.",
		"\"Good,\" she says. \"Plenty left to plant.\"",
		"Meridian's colony fleet arrives to find the moons held, and turns back.",
		"OUTHOLD IS HELD. THE WORK GOES ON.",
	],
}


## Which ending the Beacon brings: "living" once Outhold is a Living World (`planet` its terraforming
## values), else "kept".
static func ending_variant(planet: Dictionary) -> String:
	return "living" if Terraform.reached(planet, "living") else "kept"


## The lines of ending `variant` ("living" or "kept"), for the ending sequence to show in turn.
static func ending_lines(variant: String) -> PackedStringArray:
	return PackedStringArray(ENDINGS.get(variant, ENDINGS.kept))


## The opening's lines, in turn.
## v14 N3: whether arriving on `body` plays its opening for a character that has `landed` on these: the
## first time on each world, a guest's first join included. Not while a guest is `waiting` for the host's
## world (v14 X5): it would play on the stand-in world, be cut short and count as seen.
static func first_landing(landed: PackedStringArray, body: String, waiting := false) -> bool:
	return not waiting and not landed.has(body)


## v14 Y1: how hot the opening's pod burns `f` (0 … 1) of the way down: white hot in the thin air high up,
## cooling from a third of the way as the air thickens and slows it, a dull glow by the ground. Its smoke
## trail lasts as long as there is any heat.
static func reentry_heat(f: float) -> float:
	return lerpf(1.0, 0.15, smoothstep(0.3, 1.0, clampf(f, 0.0, 1.0)))


## Lines over a first landing away from Outhold (StoryScene arrival): the world's name and its survey note.
static func arrival_lines(body: String) -> PackedStringArray:
	var b: Dictionary = SolarSystem.BODIES.get(body, {})
	if b.is_empty():
		return PackedStringArray()
	return PackedStringArray(["%s. First landing." % b.name, str(b.get("blurb", ""))])


static func opening_lines() -> PackedStringArray:
	return PackedStringArray(OPENING)


## Whether diary entry `id`'s trigger holds in `state`: {goal (index into Goals.LIST), visited: [body],
## planet (Outhold's terraforming values), defeated: [boss], logs: [id], beacon (phases paid)}.
static func triggered(id: String, state: Dictionary) -> bool:
	var trigger: String = DIARY[id][0]
	var kind := trigger.get_slice(":", 0)
	var arg := trigger.get_slice(":", 1)
	match kind:
		"start":
			return int(state.get("goal", 0)) > 0
		"goal":
			return int(state.get("goal", 0)) > Goals.index(arg)
		"visit":
			return Array(state.get("visited", [])).has(arg)
		"stage":
			return Terraform.reached(state.get("planet", {}), arg)
		"boss":
			return Array(state.get("defeated", [])).has(arg)
		"log":
			return Array(state.get("logs", [])).has(arg)
		"beacon":
			return Beacon.lit(int(state.get("beacon", 0)))
	push_error("unknown diary trigger %s" % trigger)
	return false


## The diary entries newly due in `state` (see triggered), in order, leaving out those in `have`.
static func due(state: Dictionary, have: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in DIARY:
		if not have.has(id) and triggered(id, state):
			out.append(id)
	return out


## Whether `id` is a diary entry.
static func is_diary(id: String) -> bool:
	return DIARY.has(id)


## How many of `logs` are the Holders' (logs, notes and records), leaving the diary and the stage cards out.
static func holder_count(logs: PackedStringArray) -> int:
	return Array(logs).filter(func(id: String) -> bool: return not DIARY.has(id) and not id.begins_with("stage:")).size()
