## Crafting: what each recipe takes and makes, and where it can be made. "suit" recipes need no station;
## the others need you within reach of a placed station of that kind. Pure.
class_name Recipes
extends RefCounted

## You must stand this close to a station to use it (metres).
const STATION_REACH := 5.0

## Valheim's workbench extensions: each kind placed in reach of you at a fabricator raises its level by one,
## and recipes marked "level" need that much.
const EXTENSIONS: Array[String] = ["tool_rack", "lathe"]

## recipe id -> {station, in: {item: n}, out: {item: n}, level (fabricator level needed, 1 if absent)}
const DEFS := {
	"fabricator_kit": {"station": "suit", "in": {"stone": 8, "iron_ore": 3}, "out": {"fabricator_kit": 1}},
	"oxygen_canister": {"station": "suit", "in": {"ice": 2}, "out": {"oxygen_canister": 1}},
	# Sealant over a plate: made anywhere, because a cracked suit can't wait for the base.
	"suit_patch": {"station": "suit", "in": {"plate": 1, "silica": 2}, "out": {"suit_patch": 2}},
	"smelter_kit": {"station": "fabricator", "in": {"stone": 20, "iron_ore": 6}, "out": {"smelter_kit": 1}},
	"galley_kit": {"station": "fabricator", "in": {"plate": 6, "iron_ingot": 4, "copper_ingot": 2, "glass": 2}, "out": {"galley_kit": 1}},
	# Cooking: crops, meat and fish into meals at a galley.
	"lichen_bread": {"station": "galley", "in": {"lichen": 4}, "out": {"lichen_bread": 1}},
	"tuber_mash": {"station": "galley", "in": {"glow_tuber": 3, "ice": 1}, "out": {"tuber_mash": 1}},
	"bean_stew": {"station": "galley", "in": {"frost_bean": 6, "crawler_meat": 2, "ice": 1}, "out": {"bean_stew": 1}},
	"melon_slices": {"station": "galley", "in": {"sun_melon": 1}, "out": {"melon_slices": 1}},
	"lichen_roast": {"station": "galley", "in": {"crawler_meat": 4, "lichen": 2}, "out": {"lichen_roast": 1}},
	"fish_pie": {"station": "galley", "in": {"fish": 2, "lichen": 3, "glow_tuber": 1}, "out": {"fish_pie": 1}},
	"spiced_skewer": {"station": "galley", "in": {"crawler_meat": 3, "sulphur": 1, "glow_tuber": 2}, "out": {"spiced_skewer": 1}},
	"frost_salad": {"station": "galley", "in": {"frost_bean": 4, "lichen": 2, "frost_crystal": 1}, "out": {"frost_salad": 1}},
	"hearty_broth": {"station": "galley", "in": {"frost_broth": 1, "glow_tuber": 2, "frost_bean": 3}, "out": {"hearty_broth": 1}},
	"melon_tart": {"station": "galley", "in": {"sun_melon": 1, "lichen": 3, "ice": 1}, "out": {"melon_tart": 1}},
	"chitin_crisps": {"station": "galley", "in": {"chitin": 3, "lichen": 2}, "out": {"chitin_crisps": 1}},
	"trail_mix": {"station": "galley", "in": {"frost_bean": 3, "glow_tuber": 1}, "out": {"trail_mix": 1}},
	# Stims: drinks against the planet's dangers.
	"cold_ward": {"station": "galley", "in": {"frost_crystal": 1, "glow_tuber": 2, "ice": 2}, "out": {"cold_ward": 1}},
	"deep_breath": {"station": "galley", "in": {"frost_bean": 4, "ice": 3, "lichen": 2}, "out": {"deep_breath": 1}},
	"steady": {"station": "galley", "in": {"sun_melon": 1, "sulphur": 1}, "out": {"steady": 1}},
	"mend": {"station": "galley", "in": {"lichen": 4, "chitin": 1, "glow_tuber": 1}, "out": {"mend": 1}},
	"tool_rack_kit": {"station": "fabricator", "in": {"plate": 6, "iron_ingot": 4, "wire": 4}, "out": {"tool_rack_kit": 1}},
	"lathe_kit": {"station": "fabricator", "level": 2, "in": {"steel": 4, "rotor": 2, "plate": 6, "circuit": 2}, "out": {"lathe_kit": 1}},
	"iron_ingot": {"station": "smelter", "in": {"iron_ore": 2}, "out": {"iron_ingot": 1}},
	"copper_ingot": {"station": "smelter", "in": {"copper_ore": 2}, "out": {"copper_ingot": 1}},
	"glass": {"station": "smelter", "in": {"silica": 3}, "out": {"glass": 1}},
	"aluminium_ingot": {"station": "smelter", "in": {"aluminium_ore": 2}, "out": {"aluminium_ingot": 1}},
	"fuel_rod": {"station": "fabricator", "level": 2, "in": {"uranium_ore": 3, "steel": 1}, "out": {"fuel_rod": 1}},
	"steel": {"station": "smelter", "in": {"iron_ingot": 2, "meteor_iron": 1}, "out": {"steel": 1}},
	"ration": {"station": "fabricator", "in": {"crawler_meat": 2, "ice": 1}, "out": {"ration": 1}},
	"fish_fillet": {"station": "fabricator", "in": {"fish": 1}, "out": {"fish_fillet": 1}},
	"ember_skewer": {"station": "fabricator", "in": {"crawler_meat": 3, "sulphur": 2}, "out": {"ember_skewer": 1}},
	"frost_broth": {"station": "fabricator", "in": {"frost_crystal": 2, "crawler_meat": 2, "ice": 2}, "out": {"frost_broth": 1}},
	"hydrogen_cell": {"station": "fabricator", "in": {"ice": 4, "wire": 1}, "out": {"hydrogen_cell": 1}},
	"plate": {"station": "fabricator", "in": {"iron_ingot": 1}, "out": {"plate": 2}},
	"welder": {"station": "fabricator", "in": {"iron_ingot": 4, "copper_ingot": 2, "circuit": 1}, "out": {"welder": 1}},
	"scrap_iron": {"station": "smelter", "in": {"scrap_metal": 2}, "out": {"iron_ingot": 1}},
	"wire": {"station": "fabricator", "in": {"copper_ingot": 1}, "out": {"wire": 3}},
	"circuit": {"station": "fabricator", "in": {"wire": 2, "glass": 1}, "out": {"circuit": 1}},
	"biofuel": {"station": "fabricator", "in": {"biofiber": 2}, "out": {"biofuel": 1}},
	"rod": {"station": "fabricator", "in": {"iron_ingot": 1}, "out": {"rod": 2}},
	"screw": {"station": "fabricator", "in": {"rod": 1}, "out": {"screw": 4}},
	"rotor": {"station": "fabricator", "in": {"rod": 4, "screw": 12}, "out": {"rotor": 1}},
	"frame": {"station": "fabricator", "in": {"plate": 3, "rod": 6}, "out": {"frame": 1}},
	"heat_sink": {"station": "fabricator", "level": 3, "in": {"aluminium_ingot": 3, "copper_ingot": 2}, "out": {"heat_sink": 1}},
	"motor": {"station": "fabricator", "in": {"rotor": 1, "steel": 2, "wire": 6}, "out": {"motor": 1}},
	"computer": {"station": "fabricator", "level": 3, "in": {"circuit": 4, "wire": 10, "screw": 16, "plate": 2}, "out": {"computer": 1}},
	"iron_blade": {"station": "fabricator", "in": {"iron_ingot": 4, "stone": 2}, "out": {"iron_blade": 1}},
	"plasma_drill": {"station": "fabricator", "level": 2, "in": {"iron_ingot": 6, "copper_ingot": 3, "circuit": 1, "queen_gland": 1}, "out": {"plasma_drill": 1}},
	"copper_mace": {"station": "fabricator", "level": 2, "in": {"copper_ingot": 6, "iron_ingot": 2}, "out": {"copper_mace": 1}},
	"cobalt_drill": {"station": "fabricator", "level": 3, "in": {"steel": 4, "cobalt_ore": 6, "circuit": 2, "aluminium_ingot": 4}, "out": {"cobalt_drill": 1}},
	"hide_suit": {"station": "fabricator", "in": {"hide": 6, "chitin": 3}, "out": {"hide_suit": 1}},
	"plated_suit": {"station": "fabricator", "level": 2, "in": {"plate": 10, "steel": 2, "hide": 4}, "out": {"plated_suit": 1}},
	"cobalt_suit": {"station": "fabricator", "level": 3, "in": {"cobalt_ore": 8, "steel": 6, "aluminium_ingot": 4, "circuit": 2}, "out": {"cobalt_suit": 1}},
	"titanium_ingot": {"station": "smelter", "in": {"titanium_ore": 3}, "out": {"titanium_ingot": 1}},
	"titanium_alloy": {"station": "smelter", "in": {"titanium_ingot": 2, "steel": 1}, "out": {"titanium_alloy": 1}},
	"supercomputer": {"station": "fabricator", "level": 3, "in": {"computer": 2, "heat_sink": 2, "circuit": 6, "resin": 4}, "out": {"supercomputer": 1}},
	"titanium_drill": {"station": "fabricator", "level": 3, "in": {"titanium_ingot": 6, "steel": 4, "computer": 1, "motor": 1}, "out": {"titanium_drill": 1}},
	"titanium_blade": {"station": "fabricator", "level": 3, "in": {"titanium_ingot": 5, "steel": 2, "resin": 2}, "out": {"titanium_blade": 1}},
	"titanium_suit": {"station": "fabricator", "level": 3, "in": {"titanium_ingot": 8, "biofiber": 10, "resin": 4, "heat_sink": 2}, "out": {"titanium_suit": 1}},
	"bolt_caster": {"station": "fabricator", "level": 2, "in": {"rod": 6, "copper_ingot": 4, "circuit": 2, "chitin": 3}, "out": {"bolt_caster": 1}},
	"rail_caster": {"station": "fabricator", "level": 3, "in": {"titanium_ingot": 6, "computer": 1, "heat_sink": 2, "motor": 1}, "out": {"rail_caster": 1}},
	"iron_shield": {"station": "fabricator", "in": {"iron_ingot": 6, "plate": 3, "hide": 2}, "out": {"iron_shield": 1}},
	"cobalt_shield": {"station": "fabricator", "level": 3, "in": {"cobalt_ore": 6, "steel": 3, "chitin": 2}, "out": {"cobalt_shield": 1}},
	"nickel_ingot": {"station": "smelter", "in": {"nickel_ore": 2}, "out": {"nickel_ingot": 1}},
	"iridium_ingot": {"station": "smelter", "in": {"iridium_ore": 3, "nickel_ingot": 1}, "out": {"iridium_ingot": 1}},
	"fusion_cell": {"station": "fabricator", "level": 3, "in": {"helium3": 2, "deuterium": 2, "nickel_ingot": 1}, "out": {"fusion_cell": 1}},
	# Tier 5: iridium from the belt, and a core from the Bloom Mother (the shield's from the Hulk).
	"iridium_drill": {"station": "fabricator", "level": 3, "in": {"iridium_ingot": 6, "bloom_core": 1, "computer": 2, "motor": 1}, "out": {"iridium_drill": 1}},
	"iridium_blade": {"station": "fabricator", "level": 3, "in": {"iridium_ingot": 5, "bloom_core": 1, "nickel_ingot": 3}, "out": {"iridium_blade": 1}},
	"iridium_suit": {"station": "fabricator", "level": 3, "in": {"iridium_ingot": 8, "bloom_core": 1, "biofiber": 6, "nickel_ingot": 4}, "out": {"iridium_suit": 1}},
	"iridium_shield": {"station": "fabricator", "level": 3, "in": {"iridium_ingot": 6, "hulk_core": 1, "nickel_ingot": 2}, "out": {"iridium_shield": 1}},
	"titanium_shield": {"station": "fabricator", "level": 3, "in": {"titanium_ingot": 6, "biofiber": 3, "resin": 2}, "out": {"titanium_shield": 1}},
	"heater_coil": {"station": "fabricator", "level": 2, "in": {"copper_ingot": 4, "wire": 4, "circuit": 1}, "out": {"heater_coil": 1}},
	"spore_filter": {"station": "fabricator", "in": {"biofiber": 4, "resin": 2, "plate": 2}, "out": {"spore_filter": 1}},
	"air_recycler": {"station": "fabricator", "level": 2, "in": {"aluminium_ingot": 4, "circuit": 3, "plate": 2}, "out": {"air_recycler": 1}},
	"jump_jet": {"station": "fabricator", "level": 3, "in": {"titanium_ingot": 3, "motor": 1, "hydrogen_cell": 2}, "out": {"jump_jet": 1}},
	"iron_bolt": {"station": "fabricator", "in": {"rod": 1}, "out": {"iron_bolt": 4}},
	"titanium_bolt": {"station": "fabricator", "in": {"titanium_ingot": 1, "rod": 1}, "out": {"titanium_bolt": 4}},
	"cobalt_blade": {"station": "fabricator", "level": 3, "in": {"steel": 3, "cobalt_ore": 4}, "out": {"cobalt_blade": 1}},
	# Refining (v11 J7): resin melted to plastic, sulphur and ice to acid; boards printed from both; biofuel
	# packed in plastic burns longer. By hand slowly, or by the refinery, assembler and packager.
	"plastic": {"station": "smelter", "in": {"resin": 3}, "out": {"plastic": 2}},
	"acid": {"station": "fabricator", "level": 2, "in": {"sulphur": 2, "ice": 1}, "out": {"acid": 1}},
	"board": {"station": "fabricator", "level": 2, "in": {"plastic": 2, "wire": 4, "acid": 1}, "out": {"board": 1}},
	"packaged_fuel": {"station": "fabricator", "level": 2, "in": {"biofuel": 2, "plastic": 1}, "out": {"packaged_fuel": 1}},
}


## Whether a recipe can be made right now: its station is in reach and its inputs are held.
static func can_make(id: String, inv: Dictionary, stations_near: Array) -> bool:
	var r: Dictionary = DEFS[id]
	var placed: bool = r.station == "suit" or (stations_near.has(r.station) and level(stations_near) >= int(r.get("level", 1)))
	return placed and Inventory.can_afford(inv, r.in)


## The fabricator's level with `stations_near` in reach: 1 plus each kind of extension.
static func level(stations_near: Array) -> int:
	var n := 1
	for e in EXTENSIONS:
		if stations_near.has(e):
			n += 1
	return n


## The inventory after making a recipe once, or null if it can't be made.
static func make(id: String, inv: Dictionary, stations_near: Array) -> Variant:
	if not can_make(id, inv, stations_near):
		return null
	return Inventory.merge(Inventory.pay(inv, DEFS[id].in), DEFS[id].out)
