## Base building on a 2 m grid: floors and roofs sit on cells, walls and airlocks on the edges between
## cells, devices on a floor. A room is the floored, roofed cells joined across open edges; it is sealed
## when every edge around it is a wall or an airlock, and it holds air when sealed with an oxygen
## generator inside. Pure.
##
## Storeys: a key may end in a level (":1", ":2"...); a key without one is the ground storey, level 0, as
## every key was before storeys. A floor on the storey above covers a room like a roof, and stairs or a
## ramp join the cells they climb from to the stairwell over them on the next storey.
class_name VoidBuild
extends RefCounted

const CELL := 2.0
const WALL_HEIGHT := 2.6
## How many storeys a base can have (levels 0 to STOREYS - 1).
const STOREYS := 4
## The way a stair or a ramp climbs (and a roof slope rises), by its dir: north, east, south, west.
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## You build only this close to a fabricator (metres).
const FABRICATOR_RANGE := 25.0
## A floodlight lights the ground this far round its mast (m), from a lamp this high, and draws this (kW).
const FLOODLIGHT_REACH := 12.0
const FLOODLIGHT_HEIGHT := 3.3
const FLOODLIGHT_KW := 2.0

## The build menu: every piece, in the order its pages show them, nine to a page.
const MENU: Array[String] = ["floor", "wall", "window", "airlock", "roof", "metal_floor", "metal_wall", "glass_wall", "glass_roof", "doorway", "half_wall", "beam", "stairs", "ramp", "roof_slope", "bed", "planter", "table", "chair", "shelf", "lamp", "rug", "crystal_display", "meteor_display", "trophy_mount", "gear_rack", "map_table", "hydro_shelf", "relic_display", "aquarium", "o2_generator", "o2_relay", "floodlight", "heater", "vent", "algae_generator", "vegetube", "tree_spreader", "heater_2", "vent_2", "fusion_heater", "heater_3", "vent_3", "biodome", "insect_hive", "fish_farm", "animal_feeder", "sunshade", "belt", "fast_belt", "rapid_belt", "miner", "miner_2", "miner_3", "smelter_m", "foundry", "constructor", "assembler", "manufacturer", "refinery", "packager", "blender", "converter", "accelerator", "encoder", "cryo_plant", "chest", "big_chest", "sink", "terminal", "beacon", "splitter", "merger", "lift", "solar_panel", "wind_turbine", "battery", "fuel_generator", "geothermal", "fission_plant", "landing_pad"]

## kind -> {name, place: "cell" | "edge" | "roof" | "device" | "stair" | "factory", cost, closes (edges only)}
const PIECES := {
	"floor": {"name": "Floor", "place": "cell", "cost": {"stone": 4}},
	"wall": {"name": "Wall", "place": "edge", "cost": {"stone": 4}, "closes": true},
	"window": {"name": "Window", "place": "edge", "cost": {"stone": 2, "glass": 2}, "closes": true},
	"airlock": {"name": "Airlock", "place": "edge", "cost": {"iron_ingot": 2, "stone": 2}, "closes": true},
	"roof": {"name": "Roof", "place": "roof", "cost": {"stone": 3}},
	# The same places in steel and glass: a grated floor, a corrugated wall, a wall of glass, a skylight;
	# and the open pieces, which join rooms or fence a ledge but don't seal.
	"metal_floor": {"name": "Grated Floor", "place": "cell", "cost": {"plate": 3}},
	"metal_wall": {"name": "Steel Wall", "place": "edge", "cost": {"plate": 3, "iron_ingot": 1}, "closes": true},
	"glass_wall": {"name": "Glass Wall", "place": "edge", "cost": {"glass": 4, "plate": 1}, "closes": true},
	"glass_roof": {"name": "Skylight", "place": "roof", "cost": {"glass": 3, "plate": 1}},
	"doorway": {"name": "Doorway", "place": "edge", "cost": {"stone": 3}},
	"half_wall": {"name": "Railing", "place": "edge", "cost": {"stone": 2}},
	# Storeys: a beam along the top of an edge, stairs and a ramp that climb two cells to the storey
	# above (facing a dir), and a sloped roof that covers a cell like a roof.
	"beam": {"name": "Beam", "place": "edge", "cost": {"plate": 1, "iron_ingot": 1}},
	"stairs": {"name": "Stairs", "place": "stair", "cost": {"stone": 6}},
	"ramp": {"name": "Ramp", "place": "stair", "cost": {"plate": 4, "iron_ingot": 1}},
	"roof_slope": {"name": "Roof Slope", "place": "roof", "cost": {"stone": 4}, "turns": true},
	# Furniture, on a floor like a device: the bed is where you wake, the rest make a room a home (comfort).
	"bed": {"name": "Bed", "place": "device", "cost": {"plate": 4, "hide": 4, "iron_ingot": 2}},
	"table": {"name": "Table", "place": "device", "cost": {"plate": 4, "rod": 4}},
	"chair": {"name": "Chair", "place": "device", "cost": {"plate": 2, "rod": 2, "hide": 1}},
	"shelf": {"name": "Shelf", "place": "device", "cost": {"plate": 6, "rod": 4}},
	"lamp": {"name": "Standing Lamp", "place": "device", "cost": {"iron_ingot": 2, "glass": 1, "wire": 2}},
	"planter": {"name": "Planter", "place": "device", "cost": {"plate": 3, "glass": 2, "ice": 4, "silica": 4}},
	"rug": {"name": "Rug", "place": "device", "cost": {"hide": 3}},
	"crystal_display": {"name": "Crystal Display", "place": "device", "cost": {"frost_crystal": 4, "glass": 2, "plate": 2}},
	"meteor_display": {"name": "Meteorite Plinth", "place": "device", "cost": {"meteor_iron": 3, "stone": 6}},
	# v11 furniture round: each is a kind of comfort of its own (Rest.KINDS), and some do a little more.
	# A mounted specimen; a rack your gear hangs on (E shows its wear); a table with the explored map on it
	# (E opens it); a lit hydroponic rack that grows a crop like a planter, a little faster; a lit case for
	# a Holder relic; a tank of lake fish.
	"trophy_mount": {"name": "Trophy Mount", "place": "device", "cost": {"trophy_crawler": 1, "plate": 2, "rod": 2}},
	"gear_rack": {"name": "Gear Rack", "place": "device", "cost": {"steel": 4, "rod": 6, "screw": 8}},
	"map_table": {"name": "Map Table", "place": "device", "cost": {"plate": 6, "glass": 4, "circuit": 2, "wire": 4}},
	"hydro_shelf": {"name": "Hydroponic Shelf", "place": "device", "cost": {"steel": 4, "glass": 4, "circuit": 2, "silica": 6, "ice": 6}},
	"relic_display": {"name": "Relic Case", "place": "device", "cost": {"holder_relic": 1, "glass": 4, "steel": 2}},
	"aquarium": {"name": "Aquarium", "place": "device", "cost": {"glass": 10, "plate": 4, "fish": 3, "ice": 8}},
	"o2_generator": {"name": "Oxygen Generator", "place": "device", "cost": {"iron_ingot": 3, "copper_ingot": 1, "ice": 4}},
	# Refills suits nearby (Expedition.RELAY_REACH): a chain of them pushes how far you can go.
	"o2_relay": {"name": "Oxygen Relay", "place": "device", "cost": {"iron_ingot": 3, "copper_ingot": 2, "glass": 1, "ice": 2}},
	# Lights a wide circle of ground at night (FLOODLIGHT_REACH), drawing FLOODLIGHT_KW.
	"floodlight": {"name": "Floodlight", "place": "device", "cost": {"iron_ingot": 3, "copper_ingot": 2, "glass": 2}},
	# Terraforming machines: placed on bare ground or a floor; some open only at a stage.
	"heater": {"name": "Heater", "place": "device", "cost": {"iron_ingot": 4, "copper_ingot": 2, "stone": 6}},
	"vent": {"name": "Pressure Vent", "place": "device", "cost": {"iron_ingot": 5, "plate": 2, "sulphur": 4}, "stage": "haze"},
	"algae_generator": {"name": "Algae Generator", "place": "device", "cost": {"glass": 4, "plate": 2, "ice": 6, "circuit": 1}, "stage": "blue_sky"},
	"vegetube": {"name": "Vegetube", "place": "device", "cost": {"glass": 3, "ice": 4, "silica": 4}, "stage": "moss"},
	"heater_2": {"name": "Heater Mk II", "place": "device", "cost": {"steel": 4, "copper_ingot": 6, "circuit": 2}, "stage": "thaw"},
	"vent_2": {"name": "Pressure Vent Mk II", "place": "device", "cost": {"steel": 4, "plate": 6, "sulphur": 10, "circuit": 2}, "stage": "lakes"},
	"heater_3": {"name": "Heater Mk III", "place": "device", "cost": {"aluminium_ingot": 10, "heat_sink": 10, "computer": 2, "frame": 4}, "stage": "breathable"},
	"vent_3": {"name": "Vent Mk III", "place": "device", "cost": {"aluminium_ingot": 10, "motor": 4, "steel": 20, "frame": 4}, "stage": "breathable"},
	"biodome": {"name": "Biodome", "place": "device", "cost": {"glass": 20, "steel": 10, "frame": 4, "lichen": 10}, "stage": "breathable"},
	"insect_hive": {"name": "Insect Hive", "place": "device", "cost": {"lichen": 12, "glass": 8, "computer": 2, "glow_tuber": 6}, "stage": "flowers"},
	"fish_farm": {"name": "Fish Farm", "place": "device", "cost": {"steel": 16, "lichen": 10, "motor": 2, "computer": 2, "nutrient_gel": 10}, "stage": "insects"},
	"sunshade": {"name": "Sunshade", "place": "device", "cost": {"steel": 8, "glass": 10, "frame": 2, "aluminium_ingot": 6}, "body": "cinder"},
	"animal_feeder": {"name": "Animal Feeder", "place": "device", "cost": {"steel": 20, "frame": 6, "sun_melon": 10, "frost_bean": 20, "nutrient_gel": 20}, "stage": "fish"},
	"fusion_heater": {"name": "Fusion Heater", "place": "device", "cost": {"hydrogen_cell": 4, "steel": 12, "copper_ingot": 6, "circuit": 6}, "stage": "trees"},
	"tree_spreader": {"name": "Tree Spreader", "place": "device", "cost": {"glass": 6, "plate": 4, "circuit": 2, "ice": 10}, "stage": "trees"},
	# Factory: placed on a cell, facing a direction (R turns it).
	"belt": {"name": "Conveyor Belt", "place": "factory", "cost": {"plate": 1, "iron_ingot": 1}},
	"fast_belt": {"name": "Fast Belt", "place": "factory", "cost": {"steel": 1, "plate": 1, "wire": 1}},
	"miner": {"name": "Miner", "place": "factory", "cost": {"iron_ingot": 6, "plate": 4, "circuit": 1}},
	"miner_2": {"name": "Miner Mk II", "place": "factory", "cost": {"frame": 4, "motor": 2, "steel": 6}},
	"miner_3": {"name": "Miner Mk III", "place": "factory", "cost": {"frame": 8, "motor": 4, "computer": 2, "heat_sink": 4}},
	"foundry": {"name": "Foundry", "place": "factory", "cost": {"frame": 4, "steel": 8, "stone": 20, "heat_sink": 2}},
	"manufacturer": {"name": "Manufacturer", "place": "factory", "cost": {"frame": 8, "motor": 4, "computer": 2, "plate": 20}},
	"refinery": {"name": "Refinery", "place": "factory", "cost": {"frame": 6, "steel": 20, "titanium_alloy": 4, "glass": 10, "motor": 2}},
	"packager": {"name": "Packager", "place": "factory", "cost": {"frame": 6, "plastic": 10, "board": 6, "motor": 2}},
	"blender": {"name": "Blender", "place": "factory", "cost": {"frame": 8, "alclad": 12, "plastic": 20, "motor": 4, "glass": 10}},
	"converter": {"name": "Converter", "place": "factory", "cost": {"frame": 8, "cobalt_steel": 12, "heat_sink": 6, "motor": 4, "acid": 10}},
	"accelerator": {"name": "Particle Accelerator", "place": "factory", "cost": {"heavy_frame": 6, "stator": 8, "superconductor": 12, "computer": 6, "turbo_motor": 2}},
	"encoder": {"name": "Quantum Encoder", "place": "factory", "cost": {"heavy_frame": 4, "supercomputer": 4, "holder_cipher": 6, "radio_module": 2}},
	"cryo_plant": {"name": "Cryo Plant", "place": "factory", "cost": {"frame": 6, "aluminium_ingot": 12, "heat_sink": 6, "motor": 2, "frost_crystal": 4}, "body": "rime"},
	"smelter_m": {"name": "Smelter", "place": "factory", "cost": {"stone": 10, "iron_ingot": 4, "wire": 4}},
	"constructor": {"name": "Constructor", "place": "factory", "cost": {"plate": 6, "wire": 6}},
	"assembler": {"name": "Assembler", "place": "factory", "cost": {"plate": 8, "circuit": 4, "wire": 8}},
	"chest": {"name": "Storage Chest", "place": "factory", "cost": {"plate": 4, "stone": 4}},
	"big_chest": {"name": "Storage Container", "place": "factory", "cost": {"steel": 6, "plate": 8, "screw": 20}},
	"sink": {"name": "Sink", "place": "factory", "cost": {"steel": 10, "motor": 2, "circuit": 6, "plate": 10}},
	"rapid_belt": {"name": "Rapid Belt", "place": "factory", "cost": {"steel": 2, "rotor": 1, "plate": 1}},
	"terminal": {"name": "Milestone Terminal", "place": "factory", "cost": {"plate": 6, "wire": 8, "glass": 2}},
	# One a game, on Outhold, once its drawings are found (Beacon.OPENED_BY); its phases are paid at it.
	"beacon": {"name": "Holders' Beacon", "place": "factory", "cost": {"steel": 20, "frame": 6, "computer": 2}, "body": "outhold", "goal": "records"},
	"splitter": {"name": "Splitter", "place": "factory", "cost": {"plate": 3, "wire": 2}},
	"merger": {"name": "Merger", "place": "factory", "cost": {"plate": 3, "wire": 2}},
	# Carries items between a storey's belts and the next storey's (Factory "lift").
	"lift": {"name": "Conveyor Lift", "place": "factory", "cost": {"plate": 6, "rotor": 2, "wire": 4}},
	"landing_pad": {"name": "Landing Pad", "place": "factory", "cost": {"steel": 10, "plate": 12, "circuit": 6, "aluminium_ingot": 4, "motor": 2}},
	"battery": {"name": "Battery", "place": "factory", "cost": {"plate": 4, "wire": 8, "copper_ingot": 4, "sulphur": 6}},
	"fuel_generator": {"name": "Fuel Generator", "place": "factory", "cost": {"plate": 8, "rotor": 4, "wire": 10, "steel": 4}},
	"geothermal": {"name": "Geothermal Generator", "place": "factory", "cost": {"steel": 10, "frame": 4, "heat_sink": 4, "wire": 10}},
	"fission_plant": {"name": "Fission Plant", "place": "factory", "cost": {"steel": 40, "computer": 6, "heat_sink": 10, "frame": 10, "glass": 10}},
	"solar_panel": {"name": "Solar Panel", "place": "factory", "cost": {"glass": 4, "wire": 4, "plate": 2}},
	"wind_turbine": {"name": "Wind Turbine", "place": "factory", "cost": {"plate": 6, "wire": 6, "iron_ingot": 4}, "stage": "haze"},
}

## Pieces are keyed by where they sit: "cell:x:z", "roof:x:z", "device:x:z", "stair:x:z" (stairs or a
## ramp whose foot is cell x,z), "h:x:z" (the edge on the -z side of cell x,z) and "v:x:z" (the edge on
## the -x side of cell x,z) and "fac:x:z" (a factory piece); each with ":level" after it above the
## ground storey.


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


static func cell_centre(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)


## The key for a piece of `kind` aimed at world point p on storey `level`: cells by the cell under it,
## edges by the edge of that cell nearest the point.
static func key_at(kind: String, p: Vector3, level := 0) -> String:
	var c := cell_of(p)
	match PIECES[kind].place:
		"cell":
			return at_level("cell:%d:%d" % [c.x, c.y], level)
		"roof":
			return at_level("roof:%d:%d" % [c.x, c.y], level)
		"device":
			return at_level("device:%d:%d" % [c.x, c.y], level)
		"stair":
			return at_level("stair:%d:%d" % [c.x, c.y], level)
		"factory":
			return at_level("fac:%d:%d" % [c.x, c.y], level)
	var lx := p.x / CELL - c.x
	var lz := p.z / CELL - c.y
	var near := minf(minf(lx, 1.0 - lx), minf(lz, 1.0 - lz))
	var key: String
	if near == lz:
		key = "h:%d:%d" % [c.x, c.y]
	elif near == 1.0 - lz:
		key = "h:%d:%d" % [c.x, c.y + 1]
	elif near == lx:
		key = "v:%d:%d" % [c.x, c.y]
	else:
		key = "v:%d:%d" % [c.x + 1, c.y]
	return at_level(key, level)


## v14 Z4: whether the piece at `key` stands under cover, so no snow lies on it: a floor, machine or
## factory on a cell with a roof over it on its storey, or anything there (a roof too) with a floor over it
## on the storey above. Walls, and what stands in the open, take the snow.
static func sheltered(key: String, pieces: Dictionary) -> bool:
	var kind := key.get_slice(":", 0)
	if not kind in ["cell", "device", "fac", "roof"]:
		return false
	var c := _cell_from(key)
	var level := level_of(key)
	var bare := "%d:%d" % [c.x, c.y]
	if kind != "roof" and pieces.has(at_level("roof:" + bare, level)):
		return true
	return level + 1 < STOREYS and pieces.has(at_level("cell:" + bare, level + 1))


## The storey a key is on: its level suffix, or 0 for none (every key before storeys).
static func level_of(key: String) -> int:
	var parts := key.split(":")
	return int(parts[3]) if parts.size() > 3 else 0


## `key` moved to storey `level` (the ground storey's keys carry no level, as they always have).
static func at_level(key: String, level: int) -> String:
	var parts := key.split(":")
	var bare := "%s:%s:%s" % [parts[0], parts[1], parts[2]]
	return bare if level == 0 else "%s:%d" % [bare, level]


## The storey a point at height y stands on, over a ground floor at height floor_y: from half a metre
## under a storey's floor up to half a metre under the next.
static func storey(y: float, floor_y: float) -> int:
	return clampi(floori((y - floor_y + 0.5) / WALL_HEIGHT), 0, STOREYS - 1)


## The two cells stairs or a ramp at `key` stand on: its foot and the next cell the way it climbs.
static func stair_cells(key: String, dir: int) -> Array[Vector2i]:
	var c := _cell_from(key)
	return [c, c + DIRS[posmod(dir, 4)]]


## The spaces stairs and ramps climb into ({Vector3i(x, level, z): true}): on the storey above each, over
## both its cells. They join the storey below as one room and need no floor.
static func stairwells(pieces: Dictionary, dirs: Dictionary) -> Dictionary:
	var out := {}
	for key: String in pieces:
		if key.begins_with("stair:"):
			var up := level_of(key) + 1
			for c in stair_cells(key, int(dirs.get(key, 0))):
				out[Vector3i(c.x, up, c.y)] = true
	return out


## The four edge keys around a cell.
static func edges_of(c: Vector2i) -> Array[String]:
	return ["h:%d:%d" % [c.x, c.y], "h:%d:%d" % [c.x, c.y + 1], "v:%d:%d" % [c.x, c.y], "v:%d:%d" % [c.x + 1, c.y]]


## Rooms over `pieces` ({key: kind}; `dirs` {key: dir} for the stairs and ramps): [{cells: Array[Vector2i],
## spots: Array[Vector3i] (x, level, z), sealed: bool, air: bool}]. A storey's cell is covered by a roof
## on it or a floor on the storey above; stairs lead up into their stairwell, which is part of the room.
static func rooms(pieces: Dictionary, dirs: Dictionary = {}) -> Array[Dictionary]:
	var wells := stairwells(pieces, dirs)
	var seen := {}
	var out: Array[Dictionary] = []
	var steps := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for key: String in pieces:
		if not key.begins_with("cell:"):
			continue
		var c0 := _cell_from(key)
		var start := Vector3i(c0.x, level_of(key), c0.y)
		if seen.has(start):
			continue
		var cells: Array[Vector2i] = []
		var spots: Array[Vector3i] = []
		var sealed := true
		var air := false
		var stack: Array[Vector3i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var s: Vector3i = stack.pop_back()
			var c := Vector2i(s.x, s.z)
			spots.append(s)
			if not cells.has(c):
				cells.append(c)
			var near: Array[Vector3i] = []
			var up := Vector3i(s.x, s.y + 1, s.z)
			if wells.has(up):
				near.append(up)
			elif not pieces.has(at_level("roof:%d:%d" % [c.x, c.y], s.y)) and not pieces.has(at_level("cell:%d:%d" % [c.x, c.y], s.y + 1)):
				sealed = false
			if wells.has(s):
				near.append(Vector3i(s.x, s.y - 1, s.z))
			if pieces.get(at_level("device:%d:%d" % [c.x, c.y], s.y), "") == "o2_generator":
				air = true
			var edges := edges_of(c)
			for i in 4:
				if PIECES.get(pieces.get(at_level(edges[i], s.y), ""), {}).get("closes", false):
					continue
				var n := Vector3i(s.x + steps[i].x, s.y, s.z + steps[i].y)
				if pieces.has(at_level("cell:%d:%d" % [n.x, n.z], n.y)) or wells.has(n):
					near.append(n)
				else:
					# An open edge onto no floor: the room leaks.
					sealed = false
			for n in near:
				if not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append({"cells": cells, "spots": spots, "sealed": sealed, "air": sealed and air})
	return out


## Whether a point on storey `level` stands in a sealed room with air.
static func breathable(pieces: Dictionary, room_list: Array[Dictionary], p: Vector3, level := 0) -> bool:
	var c := cell_of(p)
	var s := Vector3i(c.x, level, c.y)
	for room in room_list:
		if room.air and (room.spots as Array).has(s):
			return true
	return false


## Why piece `kind` (turned `dir`) can't go at `key` among `pieces` ({key: {kind, dir...}}), or "" if it
## can: storeys only so high; stairs on two floors with room over them; no floor over a roof or into a
## stairwell, no roof under a floor; factory pieces above the ground on a floor, clear of lifts (a lift
## reaches through the storey above), and some on the ground only.
static func blocked(pieces: Dictionary, key: String, kind: String, dir := 0) -> String:
	# v14 J1: no place aimed at ("" or a key without its cell) is no place to build, not an error.
	if key.get_slice_count(":") < 3:
		return "Aim at a place to build."
	var level := level_of(key)
	if level >= STOREYS:
		return "Build no higher than %d storeys." % STOREYS
	var c := _cell_from(key)
	var dirs := {}
	for k: String in pieces:
		if k.begins_with("stair:"):
			dirs[k] = int(pieces[k].get("dir", 0))
	var wells := stairwells(pieces, dirs)
	var place: String = PIECES[kind].place
	if place == "stair":
		if level + 1 >= STOREYS:
			return "Stairs can't climb past the top storey."
		for sc in stair_cells(key, dir):
			if not pieces.has(at_level("cell:%d:%d" % [sc.x, sc.y], level)):
				return "Stairs stand on a floor two cells long."
			for over: String in [at_level("roof:%d:%d" % [sc.x, sc.y], level), at_level("cell:%d:%d" % [sc.x, sc.y], level + 1), at_level("device:%d:%d" % [sc.x, sc.y], level)]:
				if pieces.has(over):
					return "Something is in the way of the stairs (%s)." % PIECES[pieces[over].kind].name
			if wells.has(Vector3i(sc.x, level + 1, sc.y)) or wells.has(Vector3i(sc.x, level, sc.y)):
				return "Stairs are there already."
	elif place == "cell" and level > 0:
		if pieces.has(at_level("roof:%d:%d" % [c.x, c.y], level - 1)):
			return "A roof is in the way: take it down, and the floor will roof the room below."
		if wells.has(Vector3i(c.x, level, c.y)):
			return "That is the stairwell."
	elif place == "roof":
		if pieces.has(at_level("cell:%d:%d" % [c.x, c.y], level + 1)):
			return "The floor above already roofs this."
		if wells.has(Vector3i(c.x, level + 1, c.y)):
			return "That is over the stairs."
	elif place == "device" and wells.has(Vector3i(c.x, level + 1, c.y)):
		return "The stairs stand there."
	elif place == "factory":
		if level > 0 and Factory.GROUND_ONLY.has(kind):
			return "A %s stands on the ground storey only." % PIECES[kind].name
		if level > 0 and not pieces.has(at_level("cell:%d:%d" % [c.x, c.y], level)):
			return "Up here a factory piece needs a floor under it."
		if level > 0 and (pieces.get(at_level("fac:%d:%d" % [c.x, c.y], level - 1), {}) as Dictionary).get("kind", "") == "lift":
			return "A lift rises through there."
		if kind == "lift":
			if level + 1 >= STOREYS:
				return "A lift can't reach past the top storey."
			if pieces.has(at_level("fac:%d:%d" % [c.x, c.y], level + 1)):
				return "Something is in the way of the lift (%s)." % PIECES[pieces[at_level("fac:%d:%d" % [c.x, c.y], level + 1)].kind].name
	return ""


static func _cell_from(key: String) -> Vector2i:
	var parts := key.split(":")
	return Vector2i(int(parts[1]), int(parts[2]))
