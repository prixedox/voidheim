## The pacing model (v11 A2): how long a first run takes, measured from the game's own tables instead of
## guessed. Hand-play can't be automated, but the economy can: a player follows the goal ladder
## (Goals.LIST), with the milestones, gear tiers and worlds in the order ORDER gives, and every step's bill
## (what it costs: Recipes, VoidBuild.PIECES, Ship.BLOCKS, Milestones.TIERS, Beacon.PHASES) is broken down
## to raw items and timed: by hand early (a drill's damage against Nodes hit points, a walk between
## deposits), then by the factory (Factory.MACHINES rates times the fleet the player is assumed to run).
## Terraforming runs on the same clock: the machines built so far (Terraform.MACHINES) raise the TI while
## the player works, and each stage reached opens machines the player then builds (TF_FLEET).
##
## What the model can't judge it doesn't pretend to: exploring a world, its vaults and its boss fight
## are fixed budgets (WORLD_*), counted apart from the measured economy so both can be read. It is a floor,
## not a forecast: no deaths, no detours, no base-building for its own sake. Farming and cooking, gear
## upgrades, the ship drill and fuel kept burning are in (v11 pacing round: UPKEEP_*, FARM, UPGRADE_TO).
## Every number below is an assumption and says so. Pure.
class_name Pacing
extends RefCounted

## The worlds in the order a player reaches them; a deposit belongs to the first one whose tables hold it.
const BODIES: Array[String] = ["outhold", "cinder", "rime", "verdance", "shard_belt"]

## Assumed: seconds to find the next deposit of the kind you want, walk to it and back to the base's
## chests, per deposit broken. Deposits are 0-4 to a 24 m cell, most cells hold the common ones.
const SEEK_SECONDS := 20.0
## Assumed: seconds of menu work per hand craft (crafting itself is instant in the game).
const CRAFT_SECONDS := 1.0
## Assumed: seconds to place one piece or machine (pick it, aim, place, run a belt to it).
const PLACE_SECONDS := 6.0
## Assumed: seconds to find and kill an ordinary creature, for hides, chitin and meat.
const HUNT_SECONDS := 45.0
## Assumed: seconds per item that is neither dug nor hunted (crops, fish, scrap): picked up on the way.
const FORAGE_SECONDS := 30.0

## Assumed budgets for what the economy can't measure, per world: flying there, scouting it (regions,
## hazards, an outpost), each of its two vaults, and its guardian (preparing, finding the lair, the
## fight). Outhold's scouting is inside its hand-mining (SEEK_SECONDS); its guardian is the "boss" goal.
const WORLD_TRIP := 600.0
const WORLD_SCOUT := 7200.0
const WORLD_VAULT := 1200.0
const WORLD_BOSS := 2700.0

## Assumed: a world's scouting is done in this many trips, home to the base between them, where what the
## planet opened meanwhile is built (so a long trip doesn't hold back the machines of a stage reached on it).
const WORLD_LEGS := 4

## Assumed: meals eaten per hour of play once the first guardian is beaten (before it, a bite now and
## then is a forage, inside FORAGE_SECONDS). Three run at once, 15 to 30 min each (Food.DEFS), so 4 an
## hour is a player who tops up before going out, not one who keeps all three running.
const MEALS_PER_HOUR := 4.0
## The meals cooked, in turn, before and after the farm stands: field food, then galley food.
const FIELD_MEALS: Array[String] = ["ration", "lichen_roast", "fish_fillet"]
const FARM_MEALS: Array[String] = ["bean_stew", "fish_pie", "hearty_broth", "melon_tart", "trail_mix", "spiced_skewer"]
## Assumed: the farm, built once the first ship flies (seeds turn up in the regions by then): planters in a room
## with air, and a galley. Once it stands a crop costs FARM_SECONDS (a walk down the planters, replanting
## included; Farm.CROPS yields) instead of a forage.
const FARM := {"planter": 12}
const FARM_SECONDS := 6.0
## Assumed: each gear tier's drill, blade and suit are upgraded to this level (Gear.upgrade_cost) before
## the next tier's are made: Valheim's habit of maxing what you wear before moving on.
const UPGRADE_TO := 3
const UPGRADE_SLOTS: Array[String] = ["drill", "weapon", "suit"]
## Assumed: the ship drill is fitted with cargo flights; after it, ore off Outhold is ground out by the
## ship at this share of the time by hand.
const SHIP_DRILL_SHARE := 0.6
## Fuel: fission plants burn rods (Factory.GENERATORS), paid every step for the hours since the last.

## Assumed: the first shelter is a 3 by 3 room, one airlock.
const SHELTER := {"floor": 9, "wall": 11, "airlock": 1, "roof": 9}
## Assumed: the first ship that can fly between worlds.
const SHIP := {"cockpit": 1, "atmo_thruster": 6, "ion_thruster": 6, "gyro": 1, "battery": 2, "cargo": 1, "landing_gear": 4, "armor": 16}
## Assumed: power for the solar panels the first factory needs.
const FIRST_PANELS := 4
## Assumed: belts laid per factory machine.
const BELTS_PER_MACHINE := 4
## Assumed: a solar panel's share of its peak over a day and night (batteries carry the night).
const SOLAR_SHARE := 0.5

## Assumed: the factory the player runs, by milestone tiers done (index 0 is the first factory, built at
## the "factory" goal). Each tier's new machines are built (and powered) when it is done. Later miners
## replace earlier ones. These counts are the model's biggest lever: a Satisfactory player runs more
## with each tier, but one person hand-placing on a grid builds tens, not hundreds.
const FLEET := [
	{"miner": 3, "smelter_m": 2, "constructor": 1},
	{"miner": 6, "smelter_m": 3, "constructor": 2},
	{"miner": 8, "smelter_m": 4, "constructor": 3, "assembler": 2},
	{"miner": 10, "smelter_m": 4, "constructor": 4, "assembler": 3},
	{"miner": 12, "smelter_m": 5, "constructor": 4, "assembler": 4},
	{"miner": 4, "miner_2": 10, "smelter_m": 5, "constructor": 5, "assembler": 4, "foundry": 2, "manufacturer": 2},
	{"miner": 4, "miner_2": 6, "miner_3": 8, "smelter_m": 5, "constructor": 6, "assembler": 5, "foundry": 3, "manufacturer": 3},
	{"miner": 4, "miner_2": 6, "miner_3": 10, "smelter_m": 5, "constructor": 6, "assembler": 5, "foundry": 3, "manufacturer": 4, "refinery": 2},
	{"miner": 4, "miner_2": 6, "miner_3": 12, "smelter_m": 6, "constructor": 6, "assembler": 6, "foundry": 4, "manufacturer": 4, "refinery": 2, "packager": 2},
	{"miner": 4, "miner_2": 6, "miner_3": 12, "smelter_m": 6, "constructor": 6, "assembler": 6, "foundry": 4, "manufacturer": 4, "refinery": 2, "packager": 2, "blender": 2, "converter": 2},
	{"miner": 4, "miner_2": 6, "miner_3": 14, "smelter_m": 6, "constructor": 6, "assembler": 6, "foundry": 4, "manufacturer": 5, "refinery": 2, "packager": 2, "blender": 2, "converter": 2, "accelerator": 1, "encoder": 1},	{"miner": 4, "miner_2": 6, "miner_3": 14, "smelter_m": 6, "constructor": 6, "assembler": 8, "foundry": 4, "manufacturer": 6, "refinery": 2, "packager": 2, "blender": 2, "converter": 2, "accelerator": 1, "encoder": 1},
	# v11 Length: tiers 12 and 13 open no machines; the player is assumed to add a refinery and a
	# manufacturer each for the boards, plastic, control units and casings they ask.
	{"miner": 4, "miner_2": 6, "miner_3": 14, "smelter_m": 6, "constructor": 6, "assembler": 8, "foundry": 4, "manufacturer": 7, "refinery": 3, "packager": 2, "blender": 2, "converter": 2, "accelerator": 1, "encoder": 1},
	{"miner": 4, "miner_2": 6, "miner_3": 14, "smelter_m": 6, "constructor": 6, "assembler": 8, "foundry": 4, "manufacturer": 8, "refinery": 4, "packager": 2, "blender": 2, "converter": 2, "accelerator": 1, "encoder": 1},
]
## Assumed: how many of each terraforming machine the player builds once it opens (the heater at the
## "heater" goal, the rest at their stage, VoidBuild.PIECES "stage"), with power for them. Built as soon
## as their bill can be paid (deposits reachable, drill strong enough).
const TF_FLEET := {
	"heater": 6, "vent": 6, "algae_generator": 6, "heater_2": 6, "vent_2": 6, "vegetube": 8,
	"fusion_heater": 4, "tree_spreader": 6, "heater_3": 4, "vent_3": 4, "biodome": 4,
	"insect_hive": 4, "fish_farm": 4, "animal_feeder": 4,
}
## Assumed power source for new demand, by milestone tiers done: solar panels (at SOLAR_SHARE), then
## geothermal generators from Shipping (vents are assumed found), then fission plants from Deep Mining.
## Fuel and fuel rods burned over time are not counted.
const POWER := [[6, "fission_plant", 400.0], [4, "geothermal", 45.0], [0, "solar_panel", 8.0 * SOLAR_SHARE]]

## The run, in order. "goal:<id>" is a Goals.LIST goal ("beacon" is met by the last phase); "tier:<n>" a milestone tier finished at the
## terminal; "gear:<t>" the drill, blade, suit, shield and caster of gear tier t; "world:<body>" a first
## visit (WORLD_* budgets, and the vaults there); "phase:<n>" a Beacon phase. Goals met by the planet's
## stage ("blue_sky", "grass", "breathable") don't stop the player: they are met when the TI gets there.
## Assumed order: each world and tier comes when the next step first needs it.
const ORDER: Array[String] = [
	"goal:ore", "goal:fabricator", "goal:ingot", "goal:shelter", "gear:1", "goal:heater", "goal:factory",
	"goal:power", "tier:1", "tier:2", "goal:blue_sky", "goal:boss", "gear:2", "tier:3", "goal:ship", "farm:1",
	"goal:travel", "world:cinder", "world:rime", "gear:3", "tier:4", "goal:cargo", "tier:5", "tier:6",
	"goal:grass", "world:verdance", "gear:4", "world:shard_belt", "gear:5", "goal:breathable",
	"goal:records", "tier:7", "tier:8", "tier:9", "tier:10", "tier:11", "tier:12", "gear:6", "tier:13", "phase:1", "phase:2", "phase:3", "phase:4", "goal:beacon",
]

## Bands a step's time must fall in (seconds), [shortest, longest]: a step outside is an outlier. The
## first goals teach the controls, so they may be quick; nothing on the ladder should take a whole
## evening of pure grind; a stage gap should be long enough to notice.
const BANDS := {
	"goal": [20.0, 8.0 * 3600.0],
	"tier": [5.0 * 60.0, 4.0 * 3600.0],
	"gear": [30.0, 3.0 * 3600.0],
	"phase": [20.0 * 60.0, 6.0 * 3600.0],
	"stage": [60.0, 10.0 * 3600.0],
	# The whole run to the ending, assumed budgets and all: far off the target (TARGET_RUN) today, but a
	# change that halves or triples it is a mistake, not a tune.
	"run": [12.0 * 3600.0, 75.0 * 3600.0],
}
## The targets the report is read against (hours): a Valheim first run, and each world's share.
const TARGET_RUN := [80.0, 120.0]
const TARGET_WORLD := 15.0

## The player's clock (s) and where its seconds went, by body.
var t := 0.0
var by_body := {}
## Terraforming: TI now, at clock `_tf_at`, the stage index reached, machines built, those opened but
## not yet built.
var ti := 0.0
var _tf_at := 0.0
var stage := 0
var tf := {}
var _tf_pending: Array[String] = []
## The factory: tiers done (-1 before the first factory), machines and power sources built.
var tier := -1
var built := {}
var drill_tier := 1
var visited: Array[String] = ["outhold"]
var cargo := false
## [{kind, id, name, at (s, when met), took (s of work), body, after_end}]
var rows: Array[Dictionary] = []
## Bills the model couldn't pay at their step (an unvisited world, a drill too weak): should stay empty.
var blocked: Array[String] = []
## Seconds spent on meals and fuel (_upkeep).
var upkeep := 0.0
## Seconds spent on assumed budgets (WORLD_*), apart from the measured economy.
var assumed := 0.0
var _ended := false
## Hand-digging seconds on other worlds in the work not yet booked: _row moves them to their world.
var _offworld := {}
var _probing := false
## Upkeep: the clock at the last meals and fuel paid, whether the farm stands, meals cooked so far.
var _kept_at := -1.0
var farm := false
var ship_drill := false
var _meals := 0


## Runs the whole ladder and on to a Living World: the model after it, rows and all.
static func run() -> Pacing:
	var p := Pacing.new()
	for step: String in ORDER:
		p._step(step)
	p._ended = true
	# Past the ending the planet keeps climbing: wait it out, building what each stage opens.
	while p.stage < Terraform.STAGES.size() - 1:
		p._wait_for(p.stage + 1)
	return p


## When the run ends (s): the Beacon lit and the air breathable, whichever is later.
func end() -> float:
	return maxf(at("goal", "beacon"), at("goal", "breathable"))


## The time (s) a row was met at: kind and id, e.g. ("goal", "breathable"), ("stage", "trees").
func at(kind: String, id: String) -> float:
	for r: Dictionary in rows:
		if r.kind == kind and r.id == id:
			return float(r.at)
	return INF


func _step(step: String) -> void:
	var kind := step.get_slice(":", 0)
	var id := step.get_slice(":", 1)
	# The Beacon is lit the moment its last phase is paid: no building or upkeep comes between.
	if step != "goal:beacon":
		_build_pending()
		_upkeep()
	match kind:
		"goal":
			_goal(id)
		"tier":
			var n := int(id)
			var bill: Dictionary = Milestones.TIERS[n - 1].cost
			var took := _work(bill)
			tier = n
			took += _fleet(FLEET[tier])
			_row("tier", id, str(Milestones.TIERS[n - 1].name), took)
		"gear":
			_row("gear", id, "Gear tier " + id, _gear(int(id)))
		"world":
			_world(id)
		"farm":
			# The farm: planters and a galley, seeds found by now (Farm.CROPS).
			var d := _pieces(FARM) + _work({"galley_kit": 1}) + PLACE_SECONDS
			farm = true
			_row("build", "farm", "Farm and galley", d)
		"phase":
			var n := int(id)
			# The Beacon itself is placed before its first phase is paid.
			var took := _pieces({"beacon": 1}) if n == 1 else 0.0
			_row("phase", id, str(Beacon.PHASES[n - 1].name), took + _work(Beacon.PHASES[n - 1].cost))


func _goal(id: String) -> void:
	var took := 0.0
	match id:
		"ore":
			took = _work({"stone": 3, "iron_ore": 2})
		"fabricator":
			took = _work({"fabricator_kit": 1}) + PLACE_SECONDS
		"ingot":
			took = _work({"smelter_kit": 1, "iron_ingot": 1}) + PLACE_SECONDS
		"shelter":
			took = _pieces(SHELTER) + _pieces({"o2_generator": 1})
		"heater":
			# Its build row books the time; the goal row only marks it.
			_tf_pending.append("heater")
			_row("goal", id, _goal_name(id), _build_pending(), "outhold", false)
			return
		"factory":
			tier = 0
			took = _fleet(FLEET[0])
		"power":
			took = _pieces({"solar_panel": FIRST_PANELS})
		"boss":
			took = WORLD_BOSS
			assumed += WORLD_BOSS
		"ship":
			var bill := {}
			for b: String in SHIP:
				bill = _add(bill, Ship.BLOCKS[b].cost, int(SHIP[b]))
			took = _work(bill) + PLACE_SECONDS * _count(SHIP)
		"travel":
			took = WORLD_TRIP
			assumed += WORLD_TRIP
		"cargo":
			took = _pieces({"landing_pad": 1}) + _work({"hydrogen_cell": 10})
			cargo = true
			took += _work(Ship.BLOCKS["ship_drill"].cost) + PLACE_SECONDS
			ship_drill = true
		"records":
			took = WORLD_VAULT * HolderLogs.records_for("outhold").size()
			assumed += took
		"beacon":
			pass
		"blue_sky", "grass", "breathable":
			_tf_goal(id)
			return
	_row("goal", id, _goal_name(id), took)


## A goal the planet meets: done when its stage is, which may be after the steps that follow it. The
## last one ("breathable") is waited for if the ladder ends first.
func _tf_goal(id: String) -> void:
	rows.append({"kind": "goal", "id": id, "name": _goal_name(id), "at": at("stage", id) if Terraform.reached({"heat": ti}, id) else -1.0, "took": 0.0, "body": "outhold", "after_end": false})


func _world(body: String) -> void:
	visited.append(body)
	var vaults := HolderLogs.records_for(body).size()
	var took := WORLD_TRIP + WORLD_SCOUT + WORLD_VAULT * vaults + WORLD_BOSS
	assumed += took
	# In legs, home between them: what the planet opened meanwhile is built then.
	for i in WORLD_LEGS:
		_spend(took / WORLD_LEGS, body)
		if i < WORLD_LEGS - 1:
			_build_pending()
	_row("world", body, body.capitalize(), took, body, false)


## Gear tier `n`: the drill first (it opens the deposits the rest may need), then the other slots.
func _gear(n: int) -> float:
	var took := 0.0
	var rest := {}
	for id: String in Gear.DEFS:
		if int(Gear.DEFS[id].tier) != n or not Recipes.DEFS.has(id):
			continue
		if Gear.DEFS[id].slot == "drill":
			took += _work({id: 1})
			drill_tier = n
		else:
			rest[id] = 1
	# The fabricator's extensions come with the second tier: its level-2 and level-3 recipes need them.
	if n == 2:
		took += _work({"tool_rack_kit": 1, "lathe_kit": 1}) + PLACE_SECONDS * 2
	took += _work(rest)
	# The new drill, blade and suit upgraded to UPGRADE_TO before the next tier's are made.
	var up := {}
	for id: String in Gear.DEFS:
		if int(Gear.DEFS[id].tier) == n and UPGRADE_SLOTS.has(Gear.DEFS[id].slot) and Recipes.DEFS.has(id):
			for lv in range(2, UPGRADE_TO + 1):
				up = _add(up, Gear.upgrade_cost(id, lv), 1)
	return took + _work(up)


## Meals and fuel for the hours since the last step: cooked and burned at the base, booked to Outhold.
func _upkeep() -> void:
	if _kept_at < 0.0:
		if at("goal", "boss") < INF:
			_kept_at = t
		return
	var hours := (t - _kept_at) / 3600.0
	if hours <= 0.0:
		return
	_kept_at = t
	var bill := {}
	var meals := roundi(hours * MEALS_PER_HOUR)
	var menu: Array[String] = FARM_MEALS if farm else FIELD_MEALS
	for i in meals:
		bill = _add(bill, {menu[(_meals + i) % menu.size()]: 1}, 1)
	_meals += meals
	var plants := int(built.get("fission_plant", 0))
	if plants > 0:
		var g: Dictionary = Factory.GENERATORS["fission_plant"]
		bill["fuel_rod"] = int(bill.get("fuel_rod", 0)) + ceili(hours * 3600.0 / float(g.fuels["fuel_rod"]) * plants)
	if bill.is_empty():
		return
	var took := _work(bill)
	_spend(took, "outhold")
	for b: String in _offworld:
		var s := minf(float(_offworld[b]), float(by_body.get("outhold", 0.0)))
		by_body[b] = float(by_body.get(b, 0.0)) + s
		by_body["outhold"] = float(by_body["outhold"]) - s
	_offworld.clear()
	upkeep += took


## Builds the fleet `want` ({kind: n}): the machines missing from what's built, belts and power for them.
func _fleet(want: Dictionary) -> float:
	var add := {}
	for k: String in want:
		var n := int(want[k]) - int(built.get(k, 0))
		if n > 0:
			add[k] = n
	var took := _pieces(add)
	took += _pieces({"belt": _count(add) * BELTS_PER_MACHINE})
	for k: String in add:
		built[k] = int(built.get(k, 0)) + int(add[k])
	return took


## Places pieces ({kind: n}): their cost, placing them, and power for any that draw it.
func _pieces(pieces: Dictionary, count_power: bool = true) -> float:
	var bill := {}
	var kw := 0.0
	for k: String in pieces:
		bill = _add(bill, VoidBuild.PIECES[k].cost, int(pieces[k]))
		kw += (float(Factory.MACHINES[k].power) if Factory.MACHINES.has(k) else float(Factory.TERRAFORM_POWER.get(k, 0.0))) * int(pieces[k])
	var took := _work(bill) + PLACE_SECONDS * _count(pieces)
	if count_power and kw > 0.0:
		took += _power(kw)
	return took


## Builds sources for `kw` more demand, the best kind open at this tier.
func _power(kw: float) -> float:
	for p: Array in POWER:
		if tier >= int(p[0]):
			var n := ceili(kw / float(p[2]))
			built[p[1]] = int(built.get(p[1], 0)) + n
			return _pieces({p[1]: n}, false)
	return 0.0


## Builds the terraforming machines opened but not yet built, those whose bill can be paid now.
func _build_pending() -> float:
	var took := 0.0
	for k: String in _tf_pending.duplicate():
		if not _payable(_pieces_bill({k: int(TF_FLEET[k])})):
			continue
		_tf_pending.erase(k)
		var d := _pieces({k: int(TF_FLEET[k])})
		took += d
		# Working from when they stand, not while they are being built.
		_row("build", k, VoidBuild.PIECES[k].name, d)
		tf[k] = int(TF_FLEET[k])
	return took


func _pieces_bill(pieces: Dictionary) -> Dictionary:
	var bill := {}
	for k: String in pieces:
		bill = _add(bill, VoidBuild.PIECES[k].cost, int(pieces[k]))
	return bill


## Waits (idle) until stage `i` is reached, building what opens on the way.
func _wait_for(i: int) -> void:
	while stage < i:
		var rate := _tf_rate()
		if rate <= 0.0:
			blocked.append("terraforming stalled before %s" % Terraform.STAGES[stage + 1][0])
			return
		var need := float(Terraform.STAGES[stage + 1][2]) - ti
		var wait := need / rate + 0.001
		_spend(wait, "outhold")
		_build_pending()


## Does `took` seconds of work: the clock and the planet move on, stages reached are recorded.
func _row(kind: String, id: String, name: String, took: float, body: String = "outhold", spend: bool = true) -> void:
	if spend:
		_spend(took, body)
	for b: String in _offworld:
		var s := minf(float(_offworld[b]), float(by_body.get(body, 0.0)))
		by_body[b] = float(by_body.get(b, 0.0)) + s
		by_body[body] = float(by_body[body]) - s
	_offworld.clear()
	rows.append({"kind": kind, "id": id, "name": name, "at": t, "took": took, "body": body, "after_end": _ended})


## Moves the clock on `dt` seconds, the TI with it (machines built count from now), recording stages.
func _spend(dt: float, body: String) -> void:
	by_body[body] = float(by_body.get(body, 0.0)) + dt
	var until := t + dt
	var rate := _tf_rate()
	while stage < Terraform.STAGES.size() - 1 and rate > 0.0:
		var thr := float(Terraform.STAGES[stage + 1][2])
		var hit := _tf_at + (thr - ti) / rate
		if hit > until:
			break
		ti = thr
		_tf_at = hit
		stage += 1
		_reached(hit)
	ti += rate * (until - _tf_at)
	_tf_at = until
	t = until


func _reached(when: float) -> void:
	var id: String = Terraform.STAGES[stage][0]
	var prev := 0.0
	for r: Dictionary in rows:
		if r.kind == "stage":
			prev = float(r.at)
	rows.append({"kind": "stage", "id": id, "name": Terraform.STAGES[stage][1], "at": when, "took": when - prev, "body": "outhold", "after_end": _ended})
	for r: Dictionary in rows:
		if r.kind == "goal" and r.id == id and float(r.at) < 0.0:
			r.at = when
	# What this stage opens is built at the player's next step.
	for k: String in TF_FLEET:
		if VoidBuild.PIECES[k].get("stage", "") == id and not tf.has(k) and not _tf_pending.has(k):
			_tf_pending.append(k)


func _tf_rate() -> float:
	var rate := 0.0
	for k: String in tf:
		var adds: Dictionary = Terraform.MACHINES[k]
		for v: String in adds:
			rate += float(adds[v]) * float(Terraform.WEIGHTS.get(v, 0.0)) * int(tf[k])
	return rate


## The seconds a bill ({item: n}) takes now: raw items dug, hunted or foraged by hand, or mined by the
## factory's miners; crafts by hand or by the factory's machines. Hand work and the factory run side by
## side (the slower one counts); nothing is stockpiled ahead.
func _work(bill: Dictionary) -> float:
	var need := {"raw": {}, "crafts": {}}
	for id: String in bill:
		_expand(id, float(bill[id]), need)
	var hand := 0.0
	var mined := 0.0
	var mine_rate := 0.0
	var slowest_ore := 0.0
	var machine := {}
	for id: String in need.raw:
		var n: float = need.raw[id]
		var node := _node_for(id)
		var rate := _miner_rate(node)
		if rate > 0.0:
			mined += n
			slowest_ore = maxf(slowest_ore, n / rate)
			continue
		var s := _hand_seconds(id, node)
		hand += n * s
		var body := _body_of(node) if node != "" else "outhold"
		if body != "outhold":
			_offworld[body] = float(_offworld.get(body, 0.0)) + n * s
	mine_rate = _miner_rate("")
	for r: String in need.crafts:
		var n: float = need.crafts[r]
		var by := _machine_for(r)
		if by == "":
			hand += n * CRAFT_SECONDS
		else:
			machine[by] = float(machine.get(by, 0.0)) + n * float(Factory.MACHINES[by].seconds) / int(built[by])
	var factory := slowest_ore
	if mine_rate > 0.0:
		factory = maxf(factory, mined / mine_rate)
	for k: String in machine:
		factory = maxf(factory, float(machine[k]))
	return maxf(hand, factory)


## Whether every raw item of `bill` can be had now.
func _payable(bill: Dictionary) -> bool:
	var need := {"raw": {}, "crafts": {}}
	_probing = true
	for id: String in bill:
		_expand(id, float(bill[id]), need)
	_probing = false
	for id: String in need.raw:
		var node := _node_for(id)
		if node == "":
			continue
		if _miner_rate(node) <= 0.0 and (int(Nodes.KINDS[node].tier) > drill_tier or not visited.has(_body_of(node))):
			return false
	return true


## Breaks `n` of item `id` down: raw items into need.raw, recipes made into need.crafts (fractional
## batches: an estimate, not a plan).
func _expand(id: String, n: float, need: Dictionary) -> void:
	var r := _recipe_for(id)
	if r == "":
		need.raw[id] = float(need.raw.get(id, 0.0)) + n
		var node := _node_for(id)
		if node != "" and _miner_rate(node) <= 0.0:
			if int(Nodes.KINDS[node].tier) > drill_tier:
				_block("%s needs a tier-%d drill" % [id, Nodes.KINDS[node].tier])
			if not visited.has(_body_of(node)):
				_block("%s is on %s, not yet visited" % [id, _body_of(node)])
		return
	var def: Dictionary = Recipes.DEFS[r]
	var batches := n / float(def.out[id])
	need.crafts[r] = float(need.crafts.get(r, 0.0)) + batches
	for i: String in def.in:
		_expand(i, batches * float(def.in[i]), need)


func _block(what: String) -> void:
	var msg := "%s (at %.1f h)" % [what, t / 3600.0]
	if not _probing and not blocked.has(msg):
		blocked.append(msg)


## The recipe that makes `id`, or "" when it is raw: dug items are raw even when a recipe also makes
## them; scrap smelting is a salvage path, not the way iron is made.
static func _recipe_for(id: String) -> String:
	if _node_for(id) != "":
		return ""
	for r: String in Recipes.DEFS:
		if r != "scrap_iron" and (Recipes.DEFS[r].out as Dictionary).has(id):
			return r
	return ""


## The deposit kind that gives the most of `id` per break, among those on some world; "" if none.
static func _node_for(id: String) -> String:
	var best := ""
	var most := 0.0
	for k: String in Nodes.KINDS:
		var drops: Dictionary = Nodes.KINDS[k].drops
		if not drops.has(id) or _body_of(k) == "":
			continue
		var avg := (float(drops[id][0]) + float(drops[id][1])) / 2.0
		if avg > most:
			most = avg
			best = k
	return best


## The first world (BODIES order) whose tables hold deposit `kind`, or "".
static func _body_of(kind: String) -> String:
	for b: String in BODIES:
		var table: Dictionary = Nodes.BY_BODY[b]
		for region: int in table:
			for entry: Array in table[region]:
				if entry[0] == kind and int(entry[1]) > 0:
					return b
	return ""


## Items a second one of the factory's miners gives from deposit `node` ("" for all miners, any
## deposit): 0 before the factory, for a deposit no miner built can dig, or one off Outhold before cargo
## flies.
func _miner_rate(node: String) -> float:
	if tier < 0:
		return 0.0
	if node != "":
		if not Factory.ORE_OF.has(node) or (_body_of(node) != "outhold" and not cargo):
			return 0.0
	var rate := 0.0
	for k: String in Factory.MINER_TIER:
		if node != "" and not Factory.digs(k, node):
			continue
		rate += int(built.get(k, 0)) / float(Factory.MACHINES[k].seconds)
	return rate


## Seconds per item gathered by hand: dug from `node` with the best drill held, hunted, or foraged.
func _hand_seconds(id: String, node: String) -> float:
	if node != "":
		var def: Dictionary = Nodes.KINDS[node]
		var dmg := _drill_damage()
		var swings := ceilf(float(def.hp) / dmg)
		var span: Array = def.drops[id]
		var s := (SEEK_SECONDS + swings * VoidCombat.COMBO_COOLDOWN[0]) / ((float(span[0]) + float(span[1])) / 2.0)
		if ship_drill and _body_of(node) != "outhold":
			s *= SHIP_DRILL_SHARE
		return s
	if farm and Farm.CROPS.has(id):
		return FARM_SECONDS
	var most := 0.0
	var boss := false
	for c: String in Creatures.DEFS:
		var drops: Dictionary = Creatures.DEFS[c].drops
		if not drops.has(id):
			continue
		if Creatures.DEFS[c].get("boss", false):
			boss = true
			continue
		most = maxf(most, (float(drops[id][0]) + float(drops[id][1])) / 2.0)
	if most > 0.0:
		return HUNT_SECONDS / most
	# A guardian's part: its fight is the world's WORLD_BOSS budget.
	if boss:
		return 0.0
	return FORAGE_SECONDS


func _drill_damage() -> float:
	var best := 0.0
	for id: String in Gear.DEFS:
		var g: Dictionary = Gear.DEFS[id]
		if g.slot == "drill" and int(g.tier) <= drill_tier:
			best = maxf(best, float(g.damage))
	return best


## The built machine kind that runs recipe `r` fastest (count over seconds), or "" to make it by hand.
func _machine_for(r: String) -> String:
	if tier < 0:
		return ""
	var best := ""
	var most := 0.0
	for k: String in Factory.MACHINES:
		if not (Factory.MACHINES[k].recipes as Array).has(r) or int(built.get(k, 0)) <= 0:
			continue
		var rate := int(built[k]) / float(Factory.MACHINES[k].seconds)
		if rate > most:
			most = rate
			best = k
	return best


static func _add(bill: Dictionary, cost: Dictionary, times: int) -> Dictionary:
	var out := bill.duplicate()
	for id: String in cost:
		out[id] = int(out.get(id, 0)) + int(cost[id]) * times
	return out


static func _count(d: Dictionary) -> int:
	var n := 0
	for k: String in d:
		n += int(d[k])
	return n


static func _goal_name(id: String) -> String:
	return Goals.LIST[Goals.index(id)][1]
