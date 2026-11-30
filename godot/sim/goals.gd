## The milestones that lead you through the game, one at a time: from your first ore to air you can
## breathe. Each is met by a look at the game's state; you're shown the one you're on. Pure.
class_name Goals
extends RefCounted

## [id, what to do, how]. In order; you work on the first one not yet met.
const LIST := [
	["ore", "Mine stone and iron ore", "Swing your drill (left mouse) at boulders and rusty deposits."],
	["fabricator", "Set down a fabricator", "Open crafting (Tab), make a Fabricator Kit, then place it."],
	["ingot", "Smelt an iron ingot", "Make and place a Smelter Kit, then smelt ore at it (Tab)."],
	["shelter", "Build an oxygen generator in a room", "B builds: floor, walls, a roof and an oxygen generator."],
	["heater", "Start warming the moon", "Build a heater (B); the Heat value at the top right begins to rise."],
	["factory", "Automate: miner, belt and smelter", "B, then 0 to the factory page: a miner by a deposit, belts into a smelter."],
	["power", "Power the factory", "Solar panels (factory page) run machines by day; batteries carry the night."],
	["blue_sky", "Reach Blue Sky", "More heaters and pressure vents thicken the air."],
	["boss", "Defeat a guardian", "Warming the moon wakes a guardian; a beam marks its lair (M). Go there ready, and E wakes it."],
	["ship", "Build a ship that flies", "G builds ships near a fabricator: a cockpit and thrusters on every side."],
	["travel", "Fly to another world", "Climb above the escape height, then open the system map (M)."],
	["cargo", "Send cargo by rocket", "Finish the Shipping milestone at a Milestone Terminal, then a landing pad fed by belts, with hydrogen cells, set to send (E)."],
	["grass", "Grow grass", "Vegetubes seed life once Moss is reached; it spreads into grass."],
	["breathable", "Make the air breathable", "Keep every machine running: oxygen, heat, pressure and life."],
	["records", "Find the Holders' Beacon drawings", "Their vaults hold them, two on every world: round hatches by the landmarks (E). Read every terminal."],
	["beacon", "Light the Holders' Beacon", "Build it on Outhold (B, factory page), then hand in each phase's parts at it (E)."],
]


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
