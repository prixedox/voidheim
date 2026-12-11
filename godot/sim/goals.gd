## The milestones that lead you through the game, one at a time: from your first ore to air you can
## breathe. Each is met by a look at the game's state; you're shown the one you're on. Pure.
class_name Goals
extends RefCounted

## [id, what to do, how]. In order; you work on the first one not yet met.
const LIST := [
	["ore", "Mine stone and iron ore", "Swing your drill (left mouse) at boulders and rusty deposits."],
	["fabricator", "Set down a fabricator", "Open crafting (Tab), make a Fabricator Kit, then place it."],
	["ingot", "Smelt an iron ingot", "Make and place a Smelter Kit, then smelt ore at it (Tab)."],
	["shelter", "Build an oxygen generator in a room", "B builds: floor, walls, a roof and an oxygen generator (its copper ore is in the canyons past the plains)."],
	["heater", "Start warming the moon", "Build a heater (B) and a solar panel to run it (B, factory page); the Heat value at the top right begins to rise."],
	["factory", "Automate: miner, belt and smelter", "B, then 0 to the factory page: a miner by a deposit, belts into a smelter."],
	["power", "Power the factory", "Solar panels (factory page) run machines by day; batteries carry the night."],
	["blue_sky", "Reach Blue Sky", "More heaters and pressure vents thicken the air."],
	["boss", "Defeat a guardian", "Warming the moon wakes a guardian; a beam marks its lair (M). Go there ready, and E wakes it."],
	["ship", "Build a ship that flies", "G builds ships near a fabricator: a cockpit, thrusters on every side, and a hydrogen tank to travel."],
	["travel", "Fly to another world", "Load hydrogen cells (ice at a fabricator) into the ship's tank with R, climb above the escape height, then open the system map (M)."],
	["cargo", "Send cargo by rocket", "Finish the Shipping milestone at a Milestone Terminal, then a landing pad fed by belts, with hydrogen cells, set to send (E)."],
	["grass", "Grow grass", "Vegetubes seed life once Moss is reached; it spreads into grass."],
	["breathable", "Make the air breathable", "Keep every machine running: oxygen, heat, pressure and life."],
	["records", "Find the Holders' Beacon drawings", "Their vaults hold them, two on every world: round hatches by the landmarks (E). Read every terminal."],
	["beacon", "Light the Holders' Beacon", "Build it on Outhold (B, factory page), then hand in each phase's parts at it (E)."],
]


## Side goals (v12), three to a world, done in any order alongside the main ones: read a world's story,
## beat its guardian, bring back what it is known for. id -> {world, title, how, kind, arg, n, reward}.
## Kinds: "story" (every log and field note of `world` read), "boss" (guardian `arg` beaten), "carry"
## (`n` of item `arg` in the pack). The reward goes into the pack once, when the goal is first met.
const SIDE := {
	"outhold_story": {"world": "outhold", "title": "Who Held Outhold", "how": "Read every Holder log and field note on Outhold (wrecks, probes and beacons).", "kind": "story", "arg": "", "n": 0, "reward": {"holder_relic": 2, "circuit": 10}},
	"outhold_queen": {"world": "outhold", "title": "The Canyon's Queen", "how": "Beat the Rift Queen in her lair.", "kind": "boss", "arg": "queen", "n": 0, "reward": {"steel": 20, "oxygen_canister": 4}},
	"outhold_harvest": {"world": "outhold", "title": "First Harvest", "how": "Carry 20 lichen grown or gathered on Outhold.", "kind": "carry", "arg": "lichen", "n": 20, "reward": {"melon_seed": 4, "frost_bean_seed": 4}},
	"cinder_story": {"world": "cinder", "title": "The Furnace Logs", "how": "Read every Holder log and field note on Cinder.", "kind": "story", "arg": "", "n": 0, "reward": {"fuel_rod": 4, "holder_relic": 1}},
	"cinder_titan": {"world": "cinder", "title": "Heart of the Furnace", "how": "Beat the Ember Titan.", "kind": "boss", "arg": "ember_titan", "n": 0, "reward": {"heat_sink": 10, "thermal_regulator": 1}},
	"cinder_uranium": {"world": "cinder", "title": "Rods for the Heaters", "how": "Carry 40 uranium ore from Cinder's canyons.", "kind": "carry", "arg": "uranium_ore", "n": 40, "reward": {"credits": 300}},
	"rime_story": {"world": "rime", "title": "Vey's Vents", "how": "Read every Holder log and field note on Rime.", "kind": "story", "arg": "", "n": 0, "reward": {"deuterium": 10, "holder_relic": 1}},
	"rime_wyrm": {"world": "rime", "title": "Under the Craters", "how": "Beat the Rime Wyrm.", "kind": "boss", "arg": "rime_wyrm", "n": 0, "reward": {"aluminium_ingot": 30, "cold_ward": 2}},
	"rime_crystal": {"world": "rime", "title": "Frost Crystals", "how": "Carry 30 frost crystals.", "kind": "carry", "arg": "frost_crystal", "n": 30, "reward": {"superconductor": 6}},
	"verdance_story": {"world": "verdance", "title": "The Seed Vault", "how": "Read every Holder log and field note on Verdance.", "kind": "story", "arg": "", "n": 0, "reward": {"spore_filter": 1, "holder_relic": 1}},
	"verdance_mother": {"world": "verdance", "title": "The Bloom Mother", "how": "Beat the Bloom Mother in the swamp.", "kind": "boss", "arg": "bloom_mother", "n": 0, "reward": {"nutrient_gel": 10, "carbon_fibre": 20}},
	"verdance_fibre": {"world": "verdance", "title": "Cuttings for Outhold", "how": "Carry 40 biofibre.", "kind": "carry", "arg": "biofiber", "n": 40, "reward": {"plastic": 30}},
	"belt_story": {"world": "shard_belt", "title": "The Far Relay", "how": "Read every Holder log and field note in the Belt.", "kind": "story", "arg": "", "n": 0, "reward": {"holder_cipher": 2, "holder_relic": 2}},
	"belt_hulk": {"world": "shard_belt", "title": "The Warship's Orders", "how": "Destroy the warship's core.", "kind": "boss", "arg": "hulk_core", "n": 0, "reward": {"ai_core": 1, "ballistic_plate": 10}},
	"belt_iridium": {"world": "shard_belt", "title": "Iridium for the Lens", "how": "Carry 30 iridium ore.", "kind": "carry", "arg": "iridium_ore", "n": 30, "reward": {"iridium_ingot": 10}},
}


## Whether side goal `id` is met in `state` ({inventory, defeated: [boss], logs: [id]}).
static func side_met(id: String, state: Dictionary) -> bool:
	var g: Dictionary = SIDE[id]
	match g.kind:
		"story":
			var logs: Array = Array(state.get("logs", []))
			var ids: Array[String] = HolderLogs.for_body(g.world)
			ids.append_array(HolderLogs.notes_for(g.world))
			return ids.all(func(x: String) -> bool: return logs.has(x))
		"boss":
			return Array(state.get("defeated", [])).has(g.arg)
		"carry":
			return Inventory.count(state.get("inventory", {}), g.arg) >= int(g.n)
	push_error("unknown side goal kind %s" % g.kind)
	return false


## The side goals newly met in `state`, leaving out those in `done`.
static func sides_due(state: Dictionary, done: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in SIDE:
		if not done.has(id) and side_met(id, state):
			out.append(id)
	return out


## The index of goal `id` in LIST.
static func index(id: String) -> int:
	for i in LIST.size():
		if LIST[i][0] == id:
			return i
	push_error("unknown goal %s" % id)
	return -1


## Whether Outhold breathes for a game on goal `at`: the breathable goal is behind it.
static func breathes(at: int) -> bool:
	return at > index("breathable")


## Whether goal `i` is met in `state`: {inventory, stations: [kind], built: {kind: n}, planet (Outhold's),
## defeated: [boss], ships: [[block kind]], body, shipping: bool, logs: [id], beacon: phases paid}.
static func met(i: int, state: Dictionary) -> bool:
	var inv: Dictionary = state.inventory
	var built: Dictionary = state.built
	match LIST[i][0]:
		"ore":
			return Inventory.count(inv, "stone") >= 3 and Inventory.count(inv, "iron_ore") >= 2
		"fabricator":
			return (state.stations as Array).has("fabricator")
		"ingot":
			return Inventory.count(inv, "iron_ingot") >= 1
		"shelter":
			return built.has("o2_generator")
		"heater":
			return built.has("heater")
		"factory":
			return built.has("miner") and built.has("belt") and built.has("smelter_m")
		"power":
			return built.has("solar_panel") or built.has("wind_turbine")
		"blue_sky":
			return Terraform.reached(state.planet, "blue_sky")
		"boss":
			return not (state.defeated as Array).is_empty()
		"ship":
			return (state.ships as Array).any(func(kinds: Array) -> bool: return kinds.has("cockpit") and kinds.any(func(k: String) -> bool: return k.ends_with("_thruster")))
		"travel":
			return state.body != "outhold"
		"cargo":
			return state.shipping
		"grass":
			return Terraform.reached(state.planet, "grass")
		"breathable":
			return Terraform.reached(state.planet, "breathable")
		"records":
			var logs: Array = Array(state.get("logs", []))
			return HolderLogs.RECORDS.keys().all(func(id: String) -> bool: return logs.has(id))
		"beacon":
			return Beacon.lit(int(state.get("beacon", 0)))
	push_error("unknown goal %s" % LIST[i][0])
	return false


## From goal `at`, the first one not yet met (LIST.size() when all are done). Goals met out of order
## are passed over together.
static func advance(at: int, state: Dictionary) -> int:
	while at < LIST.size() and met(at, state):
		at += 1
	return at
