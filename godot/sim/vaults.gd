## Holder vaults: small dungeons dug under some of a world's landmarks. A hatch by the landmark's foot opens
## onto a shaft down to a chain of rooms on an 8 m grid, VAULT_DEPTH under the lowest ground above them:
## dark, airless, some rooms with steam vents that burst on a beat, a locker of rare salvage at the far
## end and a terminal holding one of the Holders' vault records, and the world's walkers standing guard in
## the rooms past the entry (a guard killed stays dead). Laid out by the seed. Pure.
class_name Vaults
extends RefCounted

## At most this many vaults a world, under landmarks picked by the seed.
const PER_WORLD := 3
const ROOM := 8.0
const HEIGHT := 4.0
## The floor lies this far under the lowest ground above any of its rooms (m).
const VAULT_DEPTH := 30.0
const ROOMS_MIN := 3
const ROOMS_MAX := 5
## Each room past the entry has a guard at this chance; the locker's room always has one.
const GUARD_CHANCE := 0.6

## Standing this close (m) to the hatch, the ladder, the locker or the terminal lets you use it.
const REACH := 3.0
## A vent bursts for BURST seconds every PERIOD, scalding (SCALD a second) whoever stands within VENT_REACH.
const PERIOD := 6.0
const BURST := 1.6
const VENT_REACH := 1.5
const SCALD := 25.0
## kind -> [least, most] in a vault's locker.
const LOOT := {"computer": [1, 2], "heat_sink": [2, 4], "steel": [4, 8], "credits": [80, 200], "fusion_cell": [0, 1], "titanium_ingot": [0, 4], "holder_relic": [2, 4]}

## A chain that would hang over the void is walked again this many times before it is cut short.
const RETRIES := 6

const _STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## The vaults under the landmarks `marks` of the world `gen` makes: [{id, x, z (the hatch), floor,
## rooms: [Vector2i grid cells, entry first], vents: [Vector2 world x, z], record, guards: [{id, kind, x,
## z}]}].
static func of(gen: TerrainGen, marks: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var records := HolderLogs.records_for(gen.body)
	var picked := marks.duplicate()
	picked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
	for m: Dictionary in picked:
		if out.size() >= PER_WORLD:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([gen.world_seed, gen.body, "vault", m.x, m.z])
		if rng.randf() > 0.5:
			continue
		var out_dir := Vector2.from_angle(rng.randf() * TAU)
		var hatch := Vector2(m.x, m.z) + out_dir * (Landmarks.footprint(m.kind, float(m.size)) + 6.0)
		var count := rng.randi_range(ROOMS_MIN, ROOMS_MAX)
		var rooms := _walk(rng, count)
		# Over a belt shard a room may hang over the void: walk the chain again a few times, and failing
		# that keep it up to the first room that would (an entry and a locker's room at least).
		var cut := _first_unsound(gen, hatch, rooms)
		# Off the Belt a chain past the world's edge is skipped as it always was, so no vault there moves.
		if cut >= 0 and not SolarSystem.is_void(gen.body):
			continue
		if cut >= 0:
			for attempt in RETRIES:
				var again := _walk(rng, count)
				if _first_unsound(gen, hatch, again) < 0:
					rooms = again
					break
			cut = _first_unsound(gen, hatch, rooms)
			if cut >= 0:
				rooms = rooms.slice(0, cut)
		if rooms.size() < 2:
			continue
		var low := INF
		for c in rooms:
			for p: Vector2 in _room_spots(hatch, c):
				low = minf(low, gen.height(p.x, p.y))
		var vents: Array[Vector2] = []
		for i in range(1, rooms.size() - 1):
			if rng.randf() < 0.7:
				vents.append(hatch + Vector2(rooms[i]) * ROOM + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0)))
		var n := out.size()
		var v := {"id": "%s:vault:%d" % [gen.body, n], "x": hatch.x, "z": hatch.y, "floor": low - VAULT_DEPTH, "rooms": rooms, "vents": vents,
			"record": records[n] if n < records.size() else ""}
		v.guards = _guards(v, gen.body)
		out.append(v)
	return out


## Where a room at grid cell `c` off `hatch` is tested against the ground: its corners and middle.
static func _room_spots(hatch: Vector2, c: Vector2i) -> Array[Vector2]:
	var centre := hatch + Vector2(c) * ROOM
	var out: Array[Vector2] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		out.append(centre + corner * ROOM * 0.6)
	return out


## The first of `rooms` that would hang over the void or past the world's edge, or -1 when all are sound.
static func _first_unsound(gen: TerrainGen, hatch: Vector2, rooms: Array[Vector2i]) -> int:
	for i in rooms.size():
		for p: Vector2 in _room_spots(hatch, rooms[i]):
			if gen.void_at(p.x, p.y) or p.length() >= TerrainGen.RADIUS - 60.0:
				return i
	return -1


## Who stands guard in vault `v`: one of the body's vault kinds (Creatures.vault_guards) in some rooms past
## the entry, always in the locker's, off the room's middle. By the vault's own seed, so the layout above
## is unchanged.
static func _guards(v: Dictionary, body: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kinds := Creatures.vault_guards(body)
	if kinds.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([v.id, "guards"])
	var last := (v.rooms as Array).size() - 1
	for i in range(1, last + 1):
		if i != last and rng.randf() > GUARD_CHANCE:
			continue
		var at := room_centre(v, i) + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
		out.append({"id": "%s:guard:%d" % [v.id, i], "kind": kinds[rng.randi() % kinds.size()], "x": at.x, "z": at.z})
	return out


## A chain of `count` grid cells from (0, 0), each next to the last, none twice.
static func _walk(rng: RandomNumberGenerator, count: int) -> Array[Vector2i]:
	var rooms: Array[Vector2i] = [Vector2i.ZERO]
	while rooms.size() < count:
		var free := _STEPS.filter(func(s: Vector2i) -> bool: return not rooms.has(rooms.back() + s))
		if free.is_empty():
			break
		rooms.append(rooms.back() + free[rng.randi() % free.size()])
	return rooms


## The middle of room `i` at floor height.
static func room_centre(v: Dictionary, i: int) -> Vector3:
	var c: Vector2i = v.rooms[i]
	return Vector3(float(v.x) + c.x * ROOM, float(v.floor), float(v.z) + c.y * ROOM)


## Where the locker stands (the far room), the terminal (the room before it) and the ladder (the entry).
static func locker(v: Dictionary) -> Vector3:
	return room_centre(v, (v.rooms as Array).size() - 1) + Vector3(0, 0, -2.5)


static func terminal(v: Dictionary) -> Vector3:
	return room_centre(v, maxi(0, (v.rooms as Array).size() - 2)) + Vector3(2.5, 0, 0)


static func ladder(v: Dictionary) -> Vector3:
	return room_centre(v, 0) + Vector3(-3.4, 0, 0)


## Whether `p` is inside one of the vault's rooms.
static func inside(v: Dictionary, p: Vector3) -> bool:
	if p.y < float(v.floor) - 1.0 or p.y > float(v.floor) + HEIGHT + 1.0:
		return false
	for i in (v.rooms as Array).size():
		var c := room_centre(v, i)
		if absf(p.x - c.x) <= ROOM * 0.5 and absf(p.z - c.z) <= ROOM * 0.5:
			return true
	return false


## Whether vent `i` of vault `id` is bursting at world time `time`.
static func bursting(id: String, i: int, time: float) -> bool:
	var offset := float(absi(hash([id, i])) % 1000) / 1000.0 * PERIOD
	return fmod(time + offset, PERIOD) < BURST


## What a vault's locker holds, fixed per vault.
static func loot(id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var out := {}
	for item: String in LOOT:
		var n := rng.randi_range(int(LOOT[item][0]), int(LOOT[item][1]))
		if n > 0:
			out[item] = n
	return out
