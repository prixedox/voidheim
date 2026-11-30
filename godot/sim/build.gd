## Base building on a 2 m grid: floors and roofs sit on cells, walls and airlocks on the edges between
## cells, devices on a floor. A room is the floored, roofed cells joined across open edges; it is sealed
## when every edge around it is a wall or an airlock, and it holds air when sealed with an oxygen
## generator inside. Pure.
class_name VoidBuild
extends RefCounted

const CELL := 2.0
const WALL_HEIGHT := 2.6
## You build only this close to a fabricator (metres).
const FABRICATOR_RANGE := 25.0
## A floodlight lights the ground this far round its mast (m), from a lamp this high, and draws this (kW).
const FLOODLIGHT_REACH := 12.0
const FLOODLIGHT_HEIGHT := 3.3
const FLOODLIGHT_KW := 2.0

## The build menu: every piece, in the order its pages show them, nine to a page.
const MENU: Array[String] = ["floor", "wall", "window", "airlock", "roof", "metal_floor", "metal_wall", "glass_wall", "glass_roof", "doorway", "half_wall", "bed", "planter", "table", "chair", "shelf", "lamp", "rug", "crystal_display", "meteor_display", "o2_generator", "o2_relay", "floodlight", "heater", "vent", "algae_generator", "vegetube", "tree_spreader", "heater_2", "vent_2", "fusion_heater", "heater_3", "vent_3", "biodome", "insect_hive", "fish_farm", "animal_feeder", "sunshade", "belt", "fast_belt", "rapid_belt", "miner", "miner_2", "miner_3", "smelter_m", "foundry", "constructor", "assembler", "manufacturer", "refinery", "packager", "chest", "big_chest", "sink", "terminal", "beacon", "splitter", "merger", "solar_panel", "wind_turbine", "battery", "fuel_generator", "geothermal", "fission_plant", "landing_pad"]

## kind -> {name, place: "cell" | "edge" | "roof" | "device", cost, closes (edges only)}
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
	"heater_3": {"name": "Heater Mk III", "place": "device", "cost": {"titanium_ingot": 8, "heat_sink": 10, "computer": 2, "frame": 4}, "stage": "breathable"},
	"vent_3": {"name": "Vent Mk III", "place": "device", "cost": {"titanium_ingot": 8, "motor": 4, "steel": 20, "frame": 4}, "stage": "breathable"},
	"biodome": {"name": "Biodome", "place": "device", "cost": {"glass": 20, "steel": 10, "frame": 4, "lichen": 10}, "stage": "breathable"},
	"insect_hive": {"name": "Insect Hive", "place": "device", "cost": {"biofiber": 12, "resin": 8, "computer": 2, "glow_tuber": 6}, "stage": "flowers"},
	"fish_farm": {"name": "Fish Farm", "place": "device", "cost": {"steel": 16, "biofiber": 10, "motor": 2, "computer": 2}, "stage": "insects"},
	"sunshade": {"name": "Sunshade", "place": "device", "cost": {"steel": 8, "glass": 10, "frame": 2, "aluminium_ingot": 6}, "body": "cinder"},
	"animal_feeder": {"name": "Animal Feeder", "place": "device", "cost": {"steel": 20, "frame": 6, "sun_melon": 10, "frost_bean": 20}, "stage": "fish"},
	"fusion_heater": {"name": "Fusion Heater", "place": "device", "cost": {"fuel_rod": 2, "steel": 10, "aluminium_ingot": 6, "circuit": 6}, "stage": "grass"},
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
	"landing_pad": {"name": "Landing Pad", "place": "factory", "cost": {"steel": 10, "plate": 12, "circuit": 6, "aluminium_ingot": 4, "motor": 2}},
	"battery": {"name": "Battery", "place": "factory", "cost": {"plate": 4, "wire": 8, "copper_ingot": 4, "sulphur": 6}},
	"fuel_generator": {"name": "Fuel Generator", "place": "factory", "cost": {"plate": 8, "rotor": 4, "wire": 10, "steel": 4}},
	"geothermal": {"name": "Geothermal Generator", "place": "factory", "cost": {"steel": 10, "frame": 4, "heat_sink": 4, "wire": 10}},
	"fission_plant": {"name": "Fission Plant", "place": "factory", "cost": {"steel": 40, "computer": 6, "heat_sink": 10, "frame": 10, "glass": 10}},
	"solar_panel": {"name": "Solar Panel", "place": "factory", "cost": {"glass": 4, "wire": 4, "plate": 2}},
	"wind_turbine": {"name": "Wind Turbine", "place": "factory", "cost": {"plate": 6, "wire": 6, "iron_ingot": 4}, "stage": "haze"},
}

## Pieces are keyed by where they sit: "cell:x:z", "roof:x:z", "device:x:z", "h:x:z" (the edge on the
## -z side of cell x,z) and "v:x:z" (the edge on the -x side of cell x,z).


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


static func cell_centre(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)


## The key for a piece of `kind` aimed at world point p: cells by the cell under it, edges by the edge of
## that cell nearest the point.
static func key_at(kind: String, p: Vector3) -> String:
	var c := cell_of(p)
	match PIECES[kind].place:
		"cell":
			return "cell:%d:%d" % [c.x, c.y]
		"roof":
			return "roof:%d:%d" % [c.x, c.y]
		"device":
			return "device:%d:%d" % [c.x, c.y]
		"factory":
			return "fac:%d:%d" % [c.x, c.y]
	var lx := p.x / CELL - c.x
	var lz := p.z / CELL - c.y
	var near := minf(minf(lx, 1.0 - lx), minf(lz, 1.0 - lz))
	if near == lz:
		return "h:%d:%d" % [c.x, c.y]
	if near == 1.0 - lz:
		return "h:%d:%d" % [c.x, c.y + 1]
	if near == lx:
		return "v:%d:%d" % [c.x, c.y]
	return "v:%d:%d" % [c.x + 1, c.y]


## The four edge keys around a cell.
static func edges_of(c: Vector2i) -> Array[String]:
	return ["h:%d:%d" % [c.x, c.y], "h:%d:%d" % [c.x, c.y + 1], "v:%d:%d" % [c.x, c.y], "v:%d:%d" % [c.x + 1, c.y]]


## Rooms over `pieces` ({key: kind}): [{cells: Array[Vector2i], sealed: bool, air: bool}].
static func rooms(pieces: Dictionary) -> Array[Dictionary]:
	var seen := {}
	var out: Array[Dictionary] = []
	for key: String in pieces:
		if not key.begins_with("cell:"):
			continue
		var start := _cell_from(key)
		if seen.has(start):
			continue
		var cells: Array[Vector2i] = []
		var sealed := true
		var air := false
		var stack: Array[Vector2i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			cells.append(c)
			if not pieces.has("roof:%d:%d" % [c.x, c.y]):
				sealed = false
			if pieces.get("device:%d:%d" % [c.x, c.y], "") == "o2_generator":
				air = true
			var steps := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
			var edges := edges_of(c)
			for i in 4:
				if PIECES.get(pieces.get(edges[i], ""), {}).get("closes", false):
					continue
				var n: Vector2i = c + steps[i]
				if not pieces.has("cell:%d:%d" % [n.x, n.y]):
					# An open edge onto no floor: the room leaks.
					sealed = false
				elif not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append({"cells": cells, "sealed": sealed, "air": sealed and air})
	return out


## Whether a point stands in a sealed room with air.
static func breathable(pieces: Dictionary, room_list: Array[Dictionary], p: Vector3) -> bool:
	var c := cell_of(p)
	for room in room_list:
		if room.air and (room.cells as Array).has(c):
			return true
	return false


static func _cell_from(key: String) -> Vector2i:
	var parts := key.split(":")
	return Vector2i(int(parts[1]), int(parts[2]))
