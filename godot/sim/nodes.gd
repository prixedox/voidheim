## Resource nodes: what each kind is, what it drops and which tool tier it needs, and where they lie.
## Placement is deterministic from the seed on a grid of cells, so nothing but what was mined needs saving.
## Pure.
class_name Nodes
extends RefCounted

## Cells are this wide (metres); each holds a few nodes chosen by its region.
const CELL := 24.0
## Nodes per cell, at most.
const PER_CELL := 4

## kind -> {name, hp, tier (tool needed), drops {item: [min, max]}, size (metres)}
const KINDS := {
	"rock": {"name": "Basalt Boulder", "hp": 60.0, "tier": 1, "drops": {"stone": [3, 5]}, "size": 1.4},
	"iron": {"name": "Iron Deposit", "hp": 120.0, "tier": 1, "drops": {"iron_ore": [2, 4], "stone": [1, 2]}, "size": 1.6},
	"ice": {"name": "Ice Block", "hp": 40.0, "tier": 1, "drops": {"ice": [2, 4]}, "size": 1.3},
	"copper": {"name": "Copper Seam", "hp": 140.0, "tier": 1, "drops": {"copper_ore": [2, 4], "stone": [1, 2]}, "size": 1.6},
	"sulphur": {"name": "Sulphur Crust", "hp": 50.0, "tier": 1, "drops": {"sulphur": [2, 4]}, "size": 1.1},
	"silica": {"name": "Silica Dune", "hp": 30.0, "tier": 1, "drops": {"silica": [3, 5]}, "size": 1.2},
	"meteor": {"name": "Meteorite", "hp": 220.0, "tier": 2, "drops": {"meteor_iron": [2, 3], "iron_ore": [1, 2]}, "size": 1.8},
	"cobalt": {"name": "Cobalt Vein", "hp": 260.0, "tier": 2, "drops": {"cobalt_ore": [2, 3]}, "size": 1.7},
	"crystal": {"name": "Frost Crystal", "hp": 80.0, "tier": 2, "drops": {"frost_crystal": [1, 3]}, "size": 1.2},
	"uranium": {"name": "Uranium Seam", "hp": 320.0, "tier": 3, "drops": {"uranium_ore": [1, 3]}, "size": 1.6},
	"aluminium": {"name": "Bauxite Outcrop", "hp": 160.0, "tier": 2, "drops": {"aluminium_ore": [2, 4], "stone": [1, 2]}, "size": 1.5},
	"titanium": {"name": "Titanium Vein", "hp": 380.0, "tier": 3, "drops": {"titanium_ore": [2, 3]}, "size": 1.7},
	"resin": {"name": "Resin Weep", "hp": 70.0, "tier": 2, "drops": {"resin": [1, 3]}, "size": 1.1},
	"fungus": {"name": "Fibre Shelf", "hp": 45.0, "tier": 1, "drops": {"biofiber": [2, 4]}, "size": 1.2},
	"deuterium": {"name": "Heavy Ice", "hp": 90.0, "tier": 2, "drops": {"deuterium": [1, 3], "ice": [1, 2]}, "size": 1.3},
	"nickel": {"name": "Nickel Shard", "hp": 200.0, "tier": 2, "drops": {"nickel_ore": [2, 4], "iron_ore": [0, 2]}, "size": 1.6},
	"iridium": {"name": "Iridium Lode", "hp": 520.0, "tier": 4, "drops": {"iridium_ore": [1, 3]}, "size": 1.8},
	"helium": {"name": "Helium-3 Frost", "hp": 70.0, "tier": 2, "drops": {"helium3": [1, 2], "ice": [1, 2]}, "size": 1.3},
}

## Body -> region -> [[kind, weight], …]; the weights pick a kind for each slot, "" leaves it empty.
const BY_BODY := {"outhold": BY_REGION, "cinder": CINDER, "rime": RIME, "verdance": VERDANCE, "shard_belt": SHARD_BELT}
const SHARD_BELT := {
	TerrainGen.Region.BASALT: [["rock", 3], ["iron", 2], ["nickel", 2], ["", 5]],
	TerrainGen.Region.CRATERS: [["nickel", 3], ["iridium", 1], ["rock", 2], ["", 5]],
	TerrainGen.Region.ICE: [["helium", 4], ["ice", 2], ["", 4]],
	TerrainGen.Region.DUNES: [["nickel", 2], ["rock", 3], ["helium", 1], ["", 5]],
	TerrainGen.Region.CANYONS: [["iridium", 2], ["nickel", 2], ["rock", 2], ["", 5]],
}
## Verdance: fibre shelves everywhere in the growth, resin in the forests, titanium in the canyons.
const VERDANCE := {
	TerrainGen.Region.BASALT: [["fungus", 4], ["rock", 2], ["iron", 1], ["", 5]],
	TerrainGen.Region.CRATERS: [["fungus", 3], ["resin", 3], ["", 5]],
	TerrainGen.Region.ICE: [["rock", 3], ["titanium", 1], ["copper", 1], ["", 5]],
	TerrainGen.Region.DUNES: [["fungus", 3], ["silica", 2], ["resin", 1], ["", 5]],
	TerrainGen.Region.CANYONS: [["titanium", 3], ["rock", 2], ["iron", 1], ["", 5]],
}
const CINDER := {
	TerrainGen.Region.BASALT: [["rock", 4], ["sulphur", 3], ["copper", 1], ["", 5]],
	TerrainGen.Region.CRATERS: [["rock", 2], ["sulphur", 2], ["meteor", 1], ["", 5]],
	TerrainGen.Region.ICE: [["rock", 3], ["copper", 2], ["", 6]],
	TerrainGen.Region.DUNES: [["sulphur", 5], ["silica", 2], ["", 5]],
	TerrainGen.Region.CANYONS: [["uranium", 2], ["copper", 3], ["rock", 2], ["", 5]],
}
const RIME := {
	TerrainGen.Region.BASALT: [["ice", 5], ["aluminium", 2], ["", 5]],
	TerrainGen.Region.CRATERS: [["ice", 3], ["aluminium", 3], ["", 5]],
	TerrainGen.Region.ICE: [["ice", 4], ["deuterium", 3], ["crystal", 1], ["", 4]],
	TerrainGen.Region.DUNES: [["ice", 3], ["silica", 2], ["", 5]],
	TerrainGen.Region.CANYONS: [["aluminium", 3], ["deuterium", 1], ["rock", 2], ["", 5]],
}
const BY_REGION := {
	TerrainGen.Region.BASALT: [["rock", 4], ["iron", 2], ["ice", 1], ["", 5]],
	TerrainGen.Region.CRATERS: [["rock", 3], ["iron", 2], ["meteor", 1], ["", 5]],
	TerrainGen.Region.ICE: [["ice", 5], ["crystal", 1], ["rock", 1], ["", 4]],
	TerrainGen.Region.DUNES: [["silica", 4], ["sulphur", 3], ["", 5]],
	TerrainGen.Region.CANYONS: [["copper", 3], ["rock", 2], ["cobalt", 1], ["", 5]],
}


## The nodes in one cell: [{id, kind, x, z, yaw}]. Ids are stable for a seed, so mined ones stay mined.
static func in_cell(gen: TerrainGen, cx: int, cz: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, cx, cz])
	for i in PER_CELL:
		var x := (cx + rng.randf()) * CELL
		var z := (cz + rng.randf()) * CELL
		var yaw := rng.randf() * TAU
		var roll := rng.randf()
		if Vector2(x, z).length() > TerrainGen.RADIUS:
			continue
		# Keep the crash site's clearing open.
		if Vector2(x, z).length() < 16.0 or gen.void_at(x, z):
			continue
		# Nor inside a cave's rock, nor among its own nodes.
		if RegionFeatures.under_cave(gen, x, z):
			continue
		var kind := _pick(BY_BODY[gen.body][gen.region(x, z)], roll)
		if kind != "":
			out.append({"id": "%d:%d:%d" % [cx, cz, i], "kind": kind, "x": x, "z": z, "yaw": yaw})
	# Each region's signature place brings its own rich nodes.
	out.append_array(RegionFeatures.nodes_in_cell(gen, cx, cz))
	return out


static func _pick(table: Array, roll: float) -> String:
	var total := 0.0
	for entry: Array in table:
		total += float(entry[1])
	var at := roll * total
	for entry: Array in table:
		at -= float(entry[1])
		if at < 0.0:
			return entry[0]
	return ""


## What a broken node gives, rolled from its id so the same node always gives the same.
static func drops(kind: String, id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var out := {}
	var table: Dictionary = KINDS[kind].drops
	for item: String in table:
		var span: Array = table[item]
		out[item] = rng.randi_range(int(span[0]), int(span[1]))
	return out
