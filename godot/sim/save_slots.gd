## The worlds on the title's Load page: the save in play and every one set aside when a new world began
## ("outhold.save.old-<unix time>"), newest first, each described in a line. Pure, but for `scan`.
class_name SaveSlots
extends RefCounted

const DIR := "user://"
const LIVE := "outhold.save"
const ASIDE := "outhold.save.old-"


## From file names in the save folder: [{file, when (unix seconds, 0 for the live one), live}], the live
## save first, then the set-aside ones newest first. Anything else is ignored.
static func from_names(names: PackedStringArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var aside: Array[Dictionary] = []
	for n in names:
		if n == LIVE:
			out.append({"file": n, "when": 0, "live": true})
		elif n.begins_with(ASIDE) and n.trim_prefix(ASIDE).is_valid_int():
			aside.append({"file": n, "when": int(n.trim_prefix(ASIDE)), "live": false})
	aside.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.when > b.when)
	out.append_array(aside)
	return out


## One line for a world: where you are, which day, the goal you're on (or that the story is done).
static func describe(s: SaveData) -> String:
	var where: String = SolarSystem.BODIES[s.body].name if SolarSystem.BODIES.has(s.body) else s.body
	var day := int(s.time / SkyCycle.DAY_SECONDS) + 1
	var goal: String = "the story is done" if s.goal >= Goals.LIST.size() else Goals.LIST[s.goal][1]
	return "%s · day %d · %s · %s" % [where, day, Hardship.describe(s.difficulty, s.tuning) if Hardship.MODES.has(s.difficulty) else s.difficulty, goal]


## The save folder's slots (see from_names).
static func scan() -> Array[Dictionary]:
	var names := DirAccess.get_files_at(DIR)
	return from_names(names)
