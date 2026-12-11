## The world save: what is written to disk and read back. The file is user data, so reading treats it as
## untrusted: anything missing, mistyped or out of range is an error, never a silent default.
class_name SaveData
extends RefCounted

const VERSION := 3
## What belongs to the planet you're on (and travels into `worlds` when you leave it), as opposed to you.
const WORLD_FIELDS: Array[String] = ["mined", "stations", "caches", "defeated", "pieces", "planet", "factory_items", "battery", "room_air", "ships", "left_at", "explored", "looted", "bed", "dug", "sighted"]

var world_seed := 0
var player_position := Vector3.ZERO
var view_yaw := 0.0
## Seconds since the first dawn.
var time := 0.0
var health := 100.0
var stamina := 100.0
var oxygen := 100.0
## Cracks in the suit (Vitals.breach).
var breach := 0
## The suit's heat reserve (Vitals.heat).
var heat := Cold.MAX
## {item id: count}
var inventory := {}
## Ids of resource nodes mined out.
var mined := PackedStringArray()
## Placed stations: [{kind, x, z, yaw}]
var stations: Array[Dictionary] = []
## Packs left where you fell: [{x, z, items}]
var caches: Array[Dictionary] = []
## Boss ids beaten.
var defeated := PackedStringArray()
## The meals you're on: {food id: seconds left}.
var meals := {}
## Built pieces: {key: {kind, y}}
var pieces := {}
## Terraforming values: {heat, pressure, oxygen, biomass}
var planet := {}
## What factory pieces hold: {key: {input, output, belt: [ids]}}
var factory_items := {}
## Energy in the batteries (kJ).
var battery := 0.0
## The base rooms' air reserve (LifeSupport.ROOM_AIR when full).
var room_air := LifeSupport.ROOM_AIR
## Ships: [{transform: Transform3D, blocks: [[x, y, z, kind, dir]]}]
var ships: Array[Dictionary] = []
## The body you're on, and the worlds of the others you've been to: {body id: SaveData}.
var body := "outhold"
var worlds := {}
## The bed you wake at on this world after a fall (its piece key), or "" for the pod.
var bed := ""
## Wrecks of this world already searched.
var looted := PackedStringArray()
## v13 Z1: the shapes of this world seen from afar (Silhouettes ids). Missing in older saves: none.
var sighted := PackedStringArray()
## The Holders' logs and field notes you've found (yours, not a world's).
var logs := PackedStringArray()
## The one-time hints already given (Hints ids; yours, not a world's).
var told := PackedStringArray()
## The side goals already met and rewarded (Goals.SIDE ids; yours, not a world's). v12: old saves have none.
var sides := PackedStringArray()
## v12 T6: the achievements this character has earned (Achievements ids, in the order earned).
var achievements := PackedStringArray()
## The goal you're on (an index into Goals.LIST; its size once all are done).
var goal := 0
## Ground this world's drills have dug away (TerrainGen.dug_save: {"i:j": centimetres}).
var dug := {}
## What of this world you've seen, packed (see Explore).
var explored := Explore.encode(Explore.blank())
## Cargo in flight between worlds: [{from, to, items, arrive_at}]. Yours, not a world's.
var shipments: Array[Dictionary] = []
## Which of the ships you're aboard (index), or -1.
var aboard := -1
## How harsh this world is (a Hardship mode), chosen when it was started; saves from before it existed are
## Frontier, the rules they were played under.
var difficulty := Hardship.DEFAULT
## v12 T7: the world's tuning (see Hardship.tune): scales for air, damage, costs, milestones and
## creatures, whether a fall drops the pack, and Creative. Empty is Standard, as every older save is.
var tuning := {}
## Waking weakened from a fall (see Hardship): yours, not a world's.
var trauma := Hardship.none()
## How worn your drills and weapons are (see Gear.condition): yours, not a world's.
var condition := {}
## The stims running: {id: seconds left} (see Stims). Yours, not a world's.
var stims := {}
## The suit module fitted (see Modules), "" for none: yours, not a world's.
var module := ""
## Gear upgraded past level 1 (see Gear.level): yours, not a world's.
var levels := {}
## v14 PT11: Rested (see Rest): [seconds left, the comfort it was earned at]. Yours, not a world's. Older
## saves: not rested.
var rested := [0.0, 0]
## When you last left this body (seconds since the first dawn), so it can catch up when you return.
var left_at := 0.0
## Sky time the last goal was met, from when the world is kept alive (see Pressure); -1 before.
var kept_since := -1.0
## Whether this world's opening (the pod coming down, StoryScene) has played; a save from before it had
## one has, so it never plays over a world already under way.
var opened := true
## v14 N3: the worlds this character has landed on and seen arrive (the pod's opening on Outhold, a ship's
## arrival elsewhere): a guest's first join and each first landing play theirs (Story.first_landing). A save
## from before has seen every world it had been to.
var landed := PackedStringArray()
## Milestone tiers finished, and what has been handed in towards the next (see Milestones). The game's,
## like kept_since: it follows the save across worlds.
var milestone := 0
var milestone_paid := {}
## The Beacon's phases paid, and what has been handed in towards the next (see Beacon). The game's.
var beacon := 0
var beacon_paid := {}
## Credits the sink has paid and not yet spent (see Sink). The game's.
var credits := 0
## The journal's counters (see Journal): kills, deaths, distance, time per world, creatures met. The
## character's: it goes with you into others' worlds. Missing in older saves: an empty journal.
var stats := {}


func to_json() -> String:
	return JSON.stringify(to_dict(), "\t")


func to_dict() -> Dictionary:
	var other := {}
	for id: String in worlds:
		other[id] = (worlds[id] as SaveData).to_dict()
	return {
		"version": VERSION,
		"body": body,
		"worlds": other,
		"left_at": left_at,
		"kept_since": kept_since,
		"opened": opened,
		"landed": landed,
		"milestone": milestone,
		"milestone_paid": milestone_paid,
		"beacon": beacon,
		"beacon_paid": beacon_paid,
		"credits": credits,
		"aboard": aboard,
		"shipments": shipments,
		"explored": explored,
		"looted": looted,
		"sighted": sighted,
		"dug": dug,
		"bed": bed,
		"logs": logs,
		"told": told,
		"sides": sides,
		"achievements": achievements,
		"goal": goal,
		"difficulty": difficulty,
		"tuning": tuning,
		"trauma": trauma,
		"condition": condition,
		"levels": levels,
		"rested": rested,
		"stats": stats,
		"seed": world_seed,
		"player": [player_position.x, player_position.y, player_position.z],
		"view_yaw": view_yaw,
		"time": time,
		"vitals": [health, stamina, oxygen],
		"breach": breach,
		"heat": heat,
		"inventory": inventory,
		"mined": mined,
		"stations": stations,
		"caches": caches,
		"defeated": defeated,
		"meals": meals,
		"stims": stims,
		"module": module,
		"pieces": pieces,
		"planet": planet,
		"factory_items": factory_items,
		"battery": battery,
		"room_air": room_air,
		"ships": ships.map(func(sh: Dictionary) -> Dictionary:
			var t: Transform3D = sh.transform
			return {"transform": [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z], "blocks": sh.blocks, "h2": sh.get("h2", 0.0), "tank": sh.get("tank", Expedition.ROVER_TANK), "sid": sh.get("sid", 0), "wear": sh.get("wear", []), "hold": sh.get("hold", {}), "large": sh.get("large", false), "builder": sh.get("builder", 0), "power": sh.get("power", 0.0), "assembly": sh.get("assembly", "")}),
	}


## What's yours rather than a world's, Valheim-style: it goes with you into someone else's world and
## comes home with you.
const CHARACTER_FIELDS: Array[String] = ["inventory", "meals", "goal", "logs", "told", "sides", "trauma", "condition", "levels", "stims", "module", "stats", "achievements", "landed", "rested"]


## Take `from`'s character (see CHARACTER_FIELDS) into this save.
func carry_character(from: SaveData) -> void:
	for f in CHARACTER_FIELDS:
		var v: Variant = from.get(f)
		set(f, v.duplicate() if v is Dictionary or v is PackedStringArray or v is Array else v)


## Leave this body for `dest` at time `now`: this world goes into `worlds`, and the destination's comes
## out (or a fresh one, first time there).
func switch_to(dest: String, now: float) -> void:
	var here := SaveData.new()
	for f in WORLD_FIELDS:
		here.set(f, _copy(get(f)))
	here.body = body
	here.left_at = now
	worlds[body] = here
	var fresh := SaveData.new()
	var there: SaveData = worlds.get(dest, fresh)
	for f in WORLD_FIELDS:
		set(f, _copy(there.get(f)))
	if there == fresh:
		left_at = now
		planet = SolarSystem.first_planet(dest)
	worlds.erase(dest)
	body = dest


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


## Reads a save; on a bad file returns the error text in `error` and null in `data`.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"data": null, "error": "save is not valid JSON (line %d: %s)" % [json.get_error_line(), json.get_error_message()]}
	var root: Variant = json.data
	if typeof(root) != TYPE_DICTIONARY:
		return {"data": null, "error": "save is not a JSON object"}
	return from_dict(root as Dictionary, false)


## Reads one save object; `nested` is a stored world inside another save, which holds no worlds itself.
static func from_dict(d: Dictionary, nested: bool) -> Dictionary:
	# Version 1 (8.0.0-a) had only the world, the player's place and the time: fill in a fresh start.
	if d.get("version") == 1.0:
		d = d.duplicate()
		d.merge({"vitals": [100.0, 100.0, 100.0], "inventory": {"hand_drill": 1.0}, "mined": [], "stations": [], "caches": []})
		d.version = 2.0
	# Version 2 (8.0.0-b … f) knew one body: Outhold.
	if d.get("version") == 2.0:
		d = d.duplicate()
		d.merge({"body": "outhold", "worlds": {}, "left_at": 0.0})
		d.version = float(VERSION)
	if d.get("version") != float(VERSION):
		return {"data": null, "error": "save version %s is not %d" % [d.get("version"), VERSION]}
	var s := SaveData.new()
	var seed_value: Variant = d.get("seed")
	if typeof(seed_value) != TYPE_FLOAT or float(seed_value) != floorf(float(seed_value)):
		return {"data": null, "error": "save seed must be a whole number, got %s" % [seed_value]}
	s.world_seed = int(seed_value)
	var p: Variant = d.get("player")
	if typeof(p) != TYPE_ARRAY or (p as Array).size() != 3 or (p as Array).any(func(v: Variant) -> bool: return typeof(v) != TYPE_FLOAT or not is_finite(float(v))):
		return {"data": null, "error": "save player position must be three finite numbers, got %s" % [p]}
	var pa := p as Array
	s.player_position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	if s.player_position.length() > 100000.0:
		return {"data": null, "error": "save player position %s is off the map" % [s.player_position]}
	for key: String in ["view_yaw", "time"]:
		var v: Variant = d.get(key)
		if typeof(v) != TYPE_FLOAT or not is_finite(float(v)):
			return {"data": null, "error": "save %s must be a finite number, got %s" % [key, v]}
	s.view_yaw = float(d.view_yaw)
	s.time = float(d.time)
	if s.time < 0.0:
		return {"data": null, "error": "save time %s is negative" % [s.time]}
	var v: Variant = d.get("vitals")
	if typeof(v) != TYPE_ARRAY or (v as Array).size() != 3 or (v as Array).any(func(x: Variant) -> bool: return typeof(x) != TYPE_FLOAT or float(x) < 0.0 or float(x) > 1000.0):
		return {"data": null, "error": "save vitals must be three numbers from 0 to 1000, got %s" % [v]}
	var va := v as Array
	s.health = float(va[0])
	s.stamina = float(va[1])
	s.oxygen = float(va[2])
	var inv_result := _items(d.get("inventory"), "inventory")
	if inv_result.error != "":
		return {"data": null, "error": inv_result.error}
	s.inventory = inv_result.items
	var m: Variant = d.get("mined")
	if typeof(m) != TYPE_ARRAY or (m as Array).any(func(x: Variant) -> bool: return typeof(x) != TYPE_STRING):
		return {"data": null, "error": "save mined must be a list of node ids, got %s" % [m]}
	s.mined = PackedStringArray(m as Array)
	var sts: Variant = d.get("stations")
	if typeof(sts) != TYPE_ARRAY:
		return {"data": null, "error": "save stations must be a list, got %s" % [sts]}
	for st: Variant in (sts as Array):
		if typeof(st) != TYPE_DICTIONARY:
			return {"data": null, "error": "save station must be an object, got %s" % [st]}
		var sd := st as Dictionary
		if not Station.KINDS.values().has(sd.get("kind")):
			return {"data": null, "error": "save station of unknown kind %s" % [sd.get("kind")]}
		for key: String in ["x", "z", "yaw"]:
			if typeof(sd.get(key)) != TYPE_FLOAT or not is_finite(float(sd.get(key))):
				return {"data": null, "error": "save station %s must be a finite number, got %s" % [key, sd.get(key)]}
		s.stations.append({"kind": str(sd.kind), "x": float(sd.x), "z": float(sd.z), "yaw": float(sd.yaw)})
	var cs: Variant = d.get("caches", [])
	if typeof(cs) != TYPE_ARRAY:
		return {"data": null, "error": "save caches must be a list, got %s" % [cs]}
	for c: Variant in (cs as Array):
		if typeof(c) != TYPE_DICTIONARY or typeof((c as Dictionary).get("x")) != TYPE_FLOAT or typeof((c as Dictionary).get("z")) != TYPE_FLOAT:
			return {"data": null, "error": "save cache must have numbers x and z, got %s" % [c]}
		var held := _items((c as Dictionary).get("items"), "cache")
		if held.error != "":
			return {"data": null, "error": held.error}
		# Its id in the world and whose it is (a player key); saves from before shared packs have neither (0).
		var whole := {}
		for f: String in ["id", "owner"]:
			var n: Variant = (c as Dictionary).get(f, 0.0)
			if typeof(n) != TYPE_FLOAT or float(n) != floorf(float(n)) or float(n) < 0.0 or float(n) >= 2147483647.0:
				return {"data": null, "error": "save cache %s must be a whole number below 2^31, got %s" % [f, n]}
			whole[f] = int(n)
		s.caches.append({"x": float(c.x), "z": float(c.z), "items": held.items, "id": whole.id, "owner": whole.owner})
	var df: Variant = d.get("defeated", [])
	if typeof(df) != TYPE_ARRAY or (df as Array).any(func(x: Variant) -> bool: return not Bosses.DEFS.has(x)):
		return {"data": null, "error": "save defeated must list known bosses, got %s" % [df]}
	s.defeated = PackedStringArray(df as Array)
	# Saves from before mixed meals hold one ration's time as "fed".
	var fd: Variant = d.get("fed", 0.0)
	if typeof(fd) != TYPE_FLOAT or float(fd) < 0.0 or float(fd) > 3600.0:
		return {"data": null, "error": "save fed must be 0 to 3600 seconds, got %s" % [fd]}
	var ml: Variant = d.get("meals", {"ration": float(fd)} if float(fd) > 0.0 else {})
	if typeof(ml) != TYPE_DICTIONARY or (ml as Dictionary).size() > Food.MAX_MEALS:
		return {"data": null, "error": "save meals must be at most %d foods, got %s" % [Food.MAX_MEALS, ml]}
	for id: Variant in (ml as Dictionary):
		var left: Variant = ml[id]
		if not Food.DEFS.has(id) or typeof(left) != TYPE_FLOAT or float(left) <= 0.0 or float(left) > float(Food.DEFS[id].seconds):
			return {"data": null, "error": "save meal %s has %s seconds left" % [id, left]}
		s.meals[str(id)] = float(left)
	var ps: Variant = d.get("pieces", {})
	if typeof(ps) != TYPE_DICTIONARY:
		return {"data": null, "error": "save pieces must be an object, got %s" % [ps]}
	# A key may end in its storey's level (v11 L6), up to VoidBuild.STOREYS - 1.
	var key_shape := RegEx.create_from_string("^(cell|roof|device|stair|fac|h|v):-?\\d+:-?\\d+(:[1-%d])?$" % (VoidBuild.STOREYS - 1))
	for key: Variant in (ps as Dictionary):
		var piece: Variant = (ps as Dictionary)[key]
		if typeof(key) != TYPE_STRING or key_shape.search(str(key)) == null:
			return {"data": null, "error": "save piece key %s is not a grid place" % [key]}
		if typeof(piece) != TYPE_DICTIONARY or not VoidBuild.PIECES.has((piece as Dictionary).get("kind")) or typeof((piece as Dictionary).get("y")) != TYPE_FLOAT:
			return {"data": null, "error": "save piece at %s must have a known kind and a number y, got %s" % [key, piece]}
		var entry := {"kind": str(piece.kind), "y": float(piece.y)}
		var pd := piece as Dictionary
		if pd.has("offline"):
			if typeof(pd.offline) != TYPE_BOOL or not LifeSupport.knockable(entry.kind):
				return {"data": null, "error": "save piece at %s can't be offline (%s)" % [key, pd.offline]}
			entry["offline"] = true
		if pd.has("since"):
			if typeof(pd.since) != TYPE_FLOAT or not is_finite(float(pd.since)) or float(pd.since) < 0.0:
				return {"data": null, "error": "save piece at %s has a bad planting time %s" % [key, pd.since]}
			entry["since"] = float(pd.since)
		if pd.has("crop"):
			if not Farm.is_planter(entry.kind) or not Farm.CROPS.has(pd.crop) or not entry.has("since"):
				return {"data": null, "error": "save piece at %s grows %s, which isn't a planter's crop" % [key, pd.crop]}
			entry["crop"] = str(pd.crop)
		# Stairs, ramps and roof slopes keep the way they face.
		if not str(key).begins_with("fac:") and pd.has("dir"):
			if typeof(pd.dir) != TYPE_FLOAT or not [0.0, 1.0, 2.0, 3.0].has(pd.dir):
				return {"data": null, "error": "save piece at %s needs a dir 0–3, got %s" % [key, pd.dir]}
			entry["dir"] = int(pd.dir)
		if str(key).begins_with("fac:"):
			if typeof(pd.get("dir")) != TYPE_FLOAT or not [0.0, 1.0, 2.0, 3.0].has(pd.get("dir")):
				return {"data": null, "error": "save factory piece at %s needs a dir 0–3, got %s" % [key, pd.get("dir")]}
			entry["dir"] = int(pd.dir)
			var recipes: Array = Factory.MACHINES.get(entry.kind, {}).get("recipes", [])
			if pd.has("recipe"):
				if not recipes.has(pd.recipe):
					return {"data": null, "error": "save %s at %s can't make %s" % [entry.kind, key, pd.recipe]}
				entry["recipe"] = str(pd.recipe)
			if pd.has("dest"):
				if typeof(pd.dest) != TYPE_STRING or not (pd.dest == "" or SolarSystem.BODIES.has(pd.dest)):
					return {"data": null, "error": "save landing pad at %s sends to unknown %s" % [key, pd.dest]}
				entry["dest"] = str(pd.dest)
			if pd.has("filter"):
				if typeof(pd.filter) != TYPE_STRING or not (pd.filter == "" or Factory.cargo_items().has(pd.filter)):
					return {"data": null, "error": "save landing pad at %s loads unknown %s" % [key, pd.filter]}
				entry["filter"] = str(pd.filter)
			if pd.has("ore"):
				if not Factory.ORE_OF.values().has(pd.ore):
					return {"data": null, "error": "save miner at %s digs unknown %s" % [key, pd.ore]}
				entry["ore"] = str(pd.ore)
		s.pieces[str(key)] = entry
	var pl: Variant = d.get("planet", {})
	if typeof(pl) != TYPE_DICTIONARY:
		return {"data": null, "error": "save planet must be an object, got %s" % [pl]}
	for k: Variant in (pl as Dictionary):
		var amount: Variant = (pl as Dictionary)[k]
		if not (Terraform.WEIGHTS.has(k) or Terraform.EXTRA.has(k)) or typeof(amount) != TYPE_FLOAT or not is_finite(float(amount)) or float(amount) < 0.0:
			return {"data": null, "error": "save planet %s must be a known value, 0 or more, got %s" % [k, amount]}
		s.planet[str(k)] = float(amount)
	var fi: Variant = d.get("factory_items", {})
	if typeof(fi) != TYPE_DICTIONARY:
		return {"data": null, "error": "save factory_items must be an object, got %s" % [fi]}
	for key: Variant in (fi as Dictionary):
		var held: Variant = (fi as Dictionary)[key]
		if not s.pieces.has(key) or typeof(held) != TYPE_DICTIONARY:
			return {"data": null, "error": "save factory_items at %s has no piece or is not an object" % [key]}
		var hi := _items((held as Dictionary).get("input", {}), "factory input")
		var ho := _items((held as Dictionary).get("output", {}), "factory output")
		var belt: Variant = (held as Dictionary).get("belt", [])
		if hi.error != "" or ho.error != "":
			return {"data": null, "error": hi.error if hi.error != "" else ho.error}
		if typeof(belt) != TYPE_ARRAY or (belt as Array).size() > 2 or (belt as Array).any(func(x: Variant) -> bool: return not Items.exists(str(x))):
			return {"data": null, "error": "save belt at %s must hold up to 2 known items, got %s" % [key, belt]}
		s.factory_items[str(key)] = {"input": hi.items, "output": ho.items, "belt": Array(belt as Array).map(func(x: Variant) -> String: return str(x))}
	var bat: Variant = d.get("battery", 0.0)
	if typeof(bat) != TYPE_FLOAT or not is_finite(float(bat)) or float(bat) < 0.0:
		return {"data": null, "error": "save battery must be 0 or more, got %s" % [bat]}
	s.battery = float(bat)
	# Saves from before the rooms' air was kept load with it full.
	var ra: Variant = d.get("room_air", LifeSupport.ROOM_AIR)
	if typeof(ra) != TYPE_FLOAT or not is_finite(float(ra)) or float(ra) < 0.0 or float(ra) > LifeSupport.ROOM_AIR:
		return {"data": null, "error": "save room_air must be 0 to %d, got %s" % [int(LifeSupport.ROOM_AIR), ra]}
	s.room_air = float(ra)
	var shs: Variant = d.get("ships", [])
	if typeof(shs) != TYPE_ARRAY:
		return {"data": null, "error": "save ships must be a list, got %s" % [shs]}
	for sh: Variant in (shs as Array):
		if typeof(sh) != TYPE_DICTIONARY:
			return {"data": null, "error": "save ship must be an object, got %s" % [sh]}
		var tr: Variant = (sh as Dictionary).get("transform")
		if typeof(tr) != TYPE_ARRAY or (tr as Array).size() != 12 or (tr as Array).any(func(x: Variant) -> bool: return typeof(x) != TYPE_FLOAT or not is_finite(float(x))):
			return {"data": null, "error": "save ship transform must be 12 finite numbers, got %s" % [tr]}
		var ta := tr as Array
		var t := Transform3D(Basis(Vector3(ta[0], ta[1], ta[2]), Vector3(ta[3], ta[4], ta[5]), Vector3(ta[6], ta[7], ta[8])), Vector3(ta[9], ta[10], ta[11]))
		var bl: Variant = (sh as Dictionary).get("blocks")
		if typeof(bl) != TYPE_ARRAY or (bl as Array).is_empty():
			return {"data": null, "error": "save ship must have blocks, got %s" % [bl]}
		var blocks := []
		for b: Variant in (bl as Array):
			var ok := typeof(b) == TYPE_ARRAY and (b as Array).size() == 5 and Ship.BLOCKS.has((b as Array)[3]) and typeof((b as Array)[4]) == TYPE_FLOAT and float((b as Array)[4]) >= 0.0 and float((b as Array)[4]) <= 5.0
			if ok:
				for i in 3:
					ok = ok and typeof((b as Array)[i]) == TYPE_FLOAT and float((b as Array)[i]) == floorf(float((b as Array)[i])) and absf(float((b as Array)[i])) < 200.0
			if not ok:
				return {"data": null, "error": "save ship block must be [x, y, z, kind, dir 0–5], got %s" % [b]}
			blocks.append([int(b[0]), int(b[1]), int(b[2]), str(b[3]), int(b[4])])
		var h2: Variant = (sh as Dictionary).get("h2", 0.0)
		if typeof(h2) != TYPE_FLOAT or not is_finite(float(h2)) or float(h2) < 0.0:
			return {"data": null, "error": "save ship hydrogen must be 0 or more, got %s" % [h2]}
		# Saves from before rovers carried air load with a full tank.
		var tank: Variant = (sh as Dictionary).get("tank", Expedition.ROVER_TANK)
		var shape := Ship.new()
		shape.large = (sh as Dictionary).get("large", false) == true
		for b: Array in blocks:
			shape.add(Vector3i(b[0], b[1], b[2]), b[3], b[4])
		var most := maxf(Expedition.ROVER_TANK, shape.air_capacity())
		if typeof(tank) != TYPE_FLOAT or not is_finite(float(tank)) or float(tank) < 0.0 or float(tank) > most:
			return {"data": null, "error": "save ship air tank must be 0 to %d, got %s" % [int(most), tank]}
		var ship_id: Variant = (sh as Dictionary).get("sid", 0.0)
		if typeof(ship_id) != TYPE_FLOAT or float(ship_id) != floorf(float(ship_id)) or float(ship_id) < 0.0:
			return {"data": null, "error": "save ship number must be a whole number, got %s" % [ship_id]}
		# Damage taken by blocks still standing: [x, y, z, hit points lost].
		var wr: Variant = (sh as Dictionary).get("wear", [])
		if typeof(wr) != TYPE_ARRAY:
			return {"data": null, "error": "save ship wear must be a list, got %s" % [wr]}
		var wear := []
		for w: Variant in (wr as Array):
			var ok := typeof(w) == TYPE_ARRAY and (w as Array).size() == 4 and (w as Array).all(func(x: Variant) -> bool: return typeof(x) == TYPE_FLOAT and is_finite(float(x)))
			ok = ok and float(w[3]) >= 0.0 and (w as Array).slice(0, 3).all(func(x: Variant) -> bool: return float(x) == floorf(float(x)))
			if not ok:
				return {"data": null, "error": "save ship wear must be [x, y, z, damage 0 or more], got %s" % [w]}
			wear.append([int(w[0]), int(w[1]), int(w[2]), float(w[3])])
		# What its cargo containers carry; saves from before ship holds have none.
		var hold := _items((sh as Dictionary).get("hold", {}), "ship hold")
		if hold.error != "":
			return {"data": null, "error": hold.error}
		var large: Variant = (sh as Dictionary).get("large", false)
		if typeof(large) != TYPE_BOOL:
			return {"data": null, "error": "save ship large must be true or false, got %s" % [large]}
		# Who built it (a player key); saves from before builders were kept have nobody.
		var builder: Variant = (sh as Dictionary).get("builder", 0.0)
		if typeof(builder) != TYPE_FLOAT or float(builder) != floorf(float(builder)) or float(builder) < 0.0 or float(builder) >= 2147483647.0:
			return {"data": null, "error": "save ship builder must be a whole number below 2^31, got %s" % [builder]}
		# kJ in its batteries; saves from before ship power load them full.
		var power: Variant = (sh as Dictionary).get("power", shape.battery_capacity())
		if typeof(power) != TYPE_FLOAT or not is_finite(float(power)) or float(power) < 0.0:
			return {"data": null, "error": "save ship power must be 0 or more, got %s" % [power]}
		# What its station assemblers make (a comma-joined queue); saves from before them make nothing.
		var assembly: Variant = (sh as Dictionary).get("assembly", "")
		if typeof(assembly) != TYPE_STRING or Ship.assembly_queue(assembly).size() != (assembly as String).split(",", false).size():
			return {"data": null, "error": "save ship assembly must be an assembler recipe or empty, got %s" % [assembly]}
		s.ships.append({"transform": t, "blocks": blocks, "h2": float(h2), "tank": float(tank), "sid": int(ship_id), "wear": wear, "hold": hold.items, "large": large, "builder": int(builder), "power": minf(float(power), shape.battery_capacity()), "assembly": str(assembly)})
	var bd: Variant = d.get("body", "outhold")
	if typeof(bd) != TYPE_STRING or not SolarSystem.BODIES.has(bd):
		return {"data": null, "error": "save body must be a known body, got %s" % [bd]}
	s.body = str(bd)
	var la: Variant = d.get("left_at", 0.0)
	if typeof(la) != TYPE_FLOAT or not is_finite(float(la)) or float(la) < 0.0:
		return {"data": null, "error": "save left_at must be 0 or more, got %s" % [la]}
	s.left_at = float(la)
	var ks: Variant = d.get("kept_since", -1.0)
	if typeof(ks) != TYPE_FLOAT or not is_finite(float(ks)) or float(ks) < -1.0:
		return {"data": null, "error": "save kept_since must be -1 or a sky time, got %s" % [ks]}
	s.kept_since = float(ks)
	var op: Variant = d.get("opened", true)
	if typeof(op) != TYPE_BOOL:
		return {"data": null, "error": "save opened must be true or false, got %s" % [op]}
	s.opened = bool(op)
	var bd_key: Variant = d.get("bed", "")
	if typeof(bd_key) != TYPE_STRING or (bd_key != "" and (not s.pieces.has(bd_key) or s.pieces[bd_key].kind != "bed")):
		return {"data": null, "error": "save bed must be \"\" or a placed piece, got %s" % [bd_key]}
	s.bed = str(bd_key)
	var ab: Variant = d.get("aboard", -1.0)
	if typeof(ab) != TYPE_FLOAT or float(ab) != floorf(float(ab)) or float(ab) < -1.0 or float(ab) >= float(s.ships.size()):
		return {"data": null, "error": "save aboard must be -1 or a ship's index, got %s" % [ab]}
	s.aboard = int(ab)
	var ex: Variant = d.get("explored", s.explored)
	if typeof(ex) != TYPE_STRING or Explore.decode(ex) == null:
		return {"data": null, "error": "save explored map is damaged"}
	s.explored = str(ex)
	for field: String in ["looted", "logs", "told", "sides", "sighted"]:
		var list: Variant = d.get(field, [])
		if typeof(list) != TYPE_ARRAY or (list as Array).any(func(x: Variant) -> bool: return typeof(x) != TYPE_STRING or (x as String).length() > 40):
			return {"data": null, "error": "save %s must be a list of short ids, got %s" % [field, list]}
		s.set(field, PackedStringArray(list as Array))
	if Array(s.logs).any(func(x: String) -> bool: return not HolderLogs.LOGS.has(x) and not HolderLogs.NOTES.has(x) and not HolderLogs.RECORDS.has(x) and not Story.is_diary(x) and not StageMoments.known(x)):
		return {"data": null, "error": "save has an unknown log in %s" % [s.logs]}
	if Array(s.sides).any(func(x: String) -> bool: return not Goals.SIDE.has(x)):
		return {"data": null, "error": "save has an unknown side goal in %s" % [s.sides]}
	if Array(s.told).any(func(x: String) -> bool: return not Hints.known(x)):
		return {"data": null, "error": "save has an unknown hint in %s" % [s.told]}
	var gl: Variant = d.get("goal", 0.0)
	if typeof(gl) != TYPE_FLOAT or float(gl) != floorf(float(gl)) or float(gl) < 0.0 or float(gl) > Goals.LIST.size():
		return {"data": null, "error": "save goal must be a whole number 0–%d, got %s" % [Goals.LIST.size(), gl]}
	s.goal = int(gl)
	var br: Variant = d.get("breach", 0.0)
	if typeof(br) != TYPE_FLOAT or float(br) != floorf(float(br)) or float(br) < 0.0 or float(br) > Vitals.BREACH_MAX:
		return {"data": null, "error": "save breach must be a whole number 0–%d, got %s" % [Vitals.BREACH_MAX, br]}
	s.breach = int(br)
	var ht: Variant = d.get("heat", Cold.MAX)
	if typeof(ht) != TYPE_FLOAT or float(ht) < 0.0 or float(ht) > Cold.MAX:
		return {"data": null, "error": "save heat must be 0–%d, got %s" % [int(Cold.MAX), ht]}
	s.heat = float(ht)
	var mode: Variant = d.get("difficulty", Hardship.DEFAULT)
	if typeof(mode) != TYPE_STRING or not Hardship.MODES.has(mode):
		return {"data": null, "error": "save difficulty must be one of %s, got %s" % [Hardship.ORDER, mode]}
	s.difficulty = str(mode)
	var tuning_value: Variant = d.get("tuning", {})
	if not Hardship.valid_tuning(tuning_value):
		return {"data": null, "error": "save tuning must hold only %s within their ranges, drops and creative, got %s" % [Hardship.SCALE_ORDER, tuning_value]}
	s.tuning = (tuning_value as Dictionary).duplicate()
	var tr: Variant = d.get("trauma", Hardship.none())
	if not Hardship.valid_trauma(tr):
		return {"data": null, "error": "save trauma must be {stacks: 0–%d, left: 0–%d s}, got %s" % [Hardship.TRAUMA_MAX, int(Hardship.TRAUMA_SECONDS), tr]}
	s.trauma = {"stacks": int(tr.stacks), "left": float(tr.left)}
	var cn: Variant = d.get("condition", {})
	if not Gear.valid_condition(cn):
		return {"data": null, "error": "save condition must map drills and weapons to 0–1, got %s" % [cn]}
	s.condition = (cn as Dictionary).duplicate()
	var st: Variant = d.get("stims", {})
	if not Stims.valid(st):
		return {"data": null, "error": "save stims must map known stims to seconds left, got %s" % [st]}
	s.stims = (st as Dictionary).duplicate()
	var md: Variant = d.get("module", "")
	if not Modules.valid(md):
		return {"data": null, "error": "save module must be a known suit module or \"\", got %s" % [md]}
	s.module = md
	var rs: Variant = d.get("rested", [0.0, 0.0])
	if not Rest.valid(rs):
		return {"data": null, "error": "save rested must be [seconds left, comfort 0–%d] within what that comfort gives, got %s" % [Rest.max_comfort(), rs]}
	s.rested = [float(rs[0]), int(rs[1])]
	var lv: Variant = d.get("levels", {})
	if not Gear.valid_levels(lv):
		return {"data": null, "error": "save levels must map gear to whole levels 2–%d, got %s" % [Gear.MAX_LEVEL, lv]}
	s.levels = {}
	for id: String in lv:
		s.levels[id] = int(lv[id])
	var ac: Variant = d.get("achievements", [])
	if not Achievements.valid(ac):
		return {"data": null, "error": "save achievements must be known ids, each once, got %s" % [ac]}
	s.achievements = PackedStringArray(ac as Array)
	var js: Variant = d.get("stats", {})
	if not Journal.valid(js):
		return {"data": null, "error": "save stats must map names to numbers of at least 0, got %s" % [js]}
	s.stats = {}
	for k: String in js:
		s.stats[k] = float(js[k])
	var sp: Variant = d.get("shipments", [])
	if typeof(sp) != TYPE_ARRAY:
		return {"data": null, "error": "save shipments must be a list, got %s" % [sp]}
	for sh: Variant in (sp as Array):
		var sd := sh as Dictionary if typeof(sh) == TYPE_DICTIONARY else {}
		if not SolarSystem.BODIES.has(sd.get("from")) or not SolarSystem.BODIES.has(sd.get("to")) or typeof(sd.get("arrive_at")) != TYPE_FLOAT:
			return {"data": null, "error": "save shipment must name two bodies and an arrival time, got %s" % [sh]}
		var cargo := _items(sd.get("items"), "shipment")
		if cargo.error != "":
			return {"data": null, "error": cargo.error}
		s.shipments.append({"from": str(sd.from), "to": str(sd.to), "items": cargo.items, "arrive_at": float(sd.arrive_at)})
	var dg: Variant = d.get("dug", {})
	if not valid_dug(dg):
		return {"data": null, "error": "save dug must map \"i:j\" to centimetres 0–%d" % int(TerrainGen.DIG_MAX * 100.0)}
	s.dug = (dg as Dictionary).duplicate()
	var ws: Variant = d.get("worlds", {})
	if typeof(ws) != TYPE_DICTIONARY or (nested and not (ws as Dictionary).is_empty()):
		return {"data": null, "error": "save worlds must be an object (and empty inside a stored world), got %s" % [ws]}
	for id: Variant in (ws as Dictionary):
		if not SolarSystem.BODIES.has(id) or id == s.body or typeof((ws as Dictionary)[id]) != TYPE_DICTIONARY:
			return {"data": null, "error": "save world %s is not another known body's world" % [id]}
		var sub := from_dict((ws as Dictionary)[id], true)
		if sub.error != "":
			return {"data": null, "error": "in the stored world of %s: %s" % [id, sub.error]}
		s.worlds[str(id)] = sub.data
	if not nested:
		var mp := _milestones(d, s)
		if mp != "":
			return {"data": null, "error": mp}
	var ld: Variant = d.get("landed", null)
	if ld == null:
		s.landed = PackedStringArray(s.worlds.keys())
		if s.opened and not s.landed.has(s.body):
			s.landed.append(s.body)
	elif typeof(ld) != TYPE_ARRAY or (ld as Array).any(func(b: Variant) -> bool: return typeof(b) != TYPE_STRING):
		return {"data": null, "error": "save landed must be a list of world ids, got %s" % [ld]}
	else:
		s.landed = PackedStringArray(ld as Array)
	return {"data": s, "error": ""}


## Whether `dg` is a saved dig map (see TerrainGen.dug_save).
static func valid_dug(dg: Variant) -> bool:
	if typeof(dg) != TYPE_DICTIONARY:
		return false
	for k: Variant in (dg as Dictionary):
		var v: Variant = (dg as Dictionary)[k]
		if typeof(k) != TYPE_STRING or (k as String).split(":").size() != 2 or not Array((k as String).split(":")).all(func(n: String) -> bool: return n.is_valid_int()):
			return false
		if typeof(v) != TYPE_FLOAT or float(v) != floorf(float(v)) or float(v) < 0.0 or float(v) > TerrainGen.DIG_MAX * 100.0:
			return false
	return true


## Reads the milestone fields into `s`; a save from before them counts the tiers its built machines imply.
static func _milestones(d: Dictionary, s: SaveData) -> String:
	if not d.has("milestone"):
		var kinds := []
		for w: SaveData in [s] + s.worlds.values():
			for key: String in w.pieces:
				kinds.append(w.pieces[key].kind)
		s.milestone = Milestones.implied(kinds)
		return ""
	var m: Variant = d.milestone
	if typeof(m) != TYPE_FLOAT or float(m) != floorf(float(m)) or float(m) < 0.0 or float(m) > Milestones.TIERS.size():
		return "save milestone must be a whole number 0–%d, got %s" % [Milestones.TIERS.size(), m]
	s.milestone = int(m)
	var paid := _items(d.get("milestone_paid", {}), "milestone_paid")
	if paid.error != "":
		return paid.error
	if Milestones.takes(s.milestone, {}, paid.items) != paid.items:
		return "save milestone_paid %s is more than milestone %d takes" % [paid.items, s.milestone + 1]
	s.milestone_paid = paid.items
	var bc: Variant = d.get("beacon", 0.0)
	if typeof(bc) not in [TYPE_FLOAT, TYPE_INT] or float(bc) != floorf(float(bc)) or float(bc) < 0.0 or float(bc) > Beacon.PHASES.size():
		return "save beacon must be a whole number 0–%d, got %s" % [Beacon.PHASES.size(), bc]
	s.beacon = int(bc)
	var bp := _items(d.get("beacon_paid", {}), "beacon_paid")
	if bp.error != "":
		return bp.error
	if Milestones.takes(s.beacon, {}, bp.items, Beacon.PHASES) != bp.items:
		return "save beacon_paid %s is more than phase %d takes" % [bp.items, s.beacon + 1]
	s.beacon_paid = bp.items
	var cr: Variant = d.get("credits", 0)
	if not Sink.valid_credits(cr):
		return "save credits must be a whole number 0 or more, got %s" % [cr]
	s.credits = int(cr)
	return ""


## A {item id: count} object from a save, checked: known items, whole counts above zero.
static func _items(raw: Variant, what: String) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {"items": {}, "error": "save %s must be an object, got %s" % [what, raw]}
	var out := {}
	for id: Variant in (raw as Dictionary):
		var n: Variant = (raw as Dictionary)[id]
		if typeof(id) != TYPE_STRING or not Items.exists(str(id)):
			return {"items": {}, "error": "save %s holds an unknown item %s" % [what, id]}
		if typeof(n) != TYPE_FLOAT or float(n) != floorf(float(n)) or float(n) < 1.0:
			return {"items": {}, "error": "save %s count of %s must be a whole number above 0, got %s" % [what, id, n]}
		out[str(id)] = int(n)
	return {"items": out, "error": ""}
