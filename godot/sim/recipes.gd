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
	# v11 foods, one from each world's harvest (Cinder's sulphur, Verdance's biofibre, Rime's frost crystal,
	# the Belt's chitin) and a feast of three galley meals.
	"ember_chili": {"station": "galley", "in": {"crawler_meat": 3, "sulphur": 2, "glow_tuber": 2}, "out": {"ember_chili": 1}},
	"verdant_wrap": {"station": "galley", "in": {"biofiber": 2, "frost_bean": 3, "crawler_meat": 1}, "out": {"verdant_wrap": 1}},
	"frost_jerky": {"station": "galley", "in": {"crawler_meat": 3, "ice": 2, "frost_crystal": 1}, "out": {"frost_jerky": 2}},
	"drift_porridge": {"station": "galley", "in": {"lichen": 3, "sun_melon": 1, "chitin": 1}, "out": {"drift_porridge": 1}},
	"outhold_feast": {"station": "galley", "in": {"hearty_broth": 1, "lichen_roast": 1, "melon_slices": 1}, "out": {"outhold_feast": 1}},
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
	# The late-game chain (v11 J8), each by hand slowly or by a machine (Factory.MACHINES). The blender's
	# dry chemistry: coolant, polymer, carbon fibre, superconductor and the habitats' nutrient gel.
	# Rime's Cryo Plant (v11 world notes): the long cold does the blender's work, so coolant and
	# superconductors come cheaper there, but only from the machine (no hand station). Listed before the
	# plain recipes, so the Sink values those.
	"cryo_coolant": {"station": "cryo_plant", "in": {"ice": 4, "aluminium_ingot": 1}, "out": {"coolant": 3}},
	"cryo_superconductor": {"station": "cryo_plant", "in": {"nickel_ingot": 2, "rare_earth": 1, "ice": 2}, "out": {"superconductor": 3}},
	"cryo_cable": {"station": "cryo_plant", "in": {"wire": 6, "plastic": 1, "frost_crystal": 1}, "out": {"insulated_cable": 4}},
	"coolant": {"station": "fabricator", "level": 2, "in": {"acid": 1, "ice": 2, "aluminium_ingot": 1}, "out": {"coolant": 2}},
	"polymer": {"station": "fabricator", "level": 2, "in": {"plastic": 2, "biofiber": 2, "acid": 1}, "out": {"polymer": 2}},
	"carbon_fibre": {"station": "fabricator", "level": 3, "in": {"resin": 2, "biofiber": 4, "sulphur": 1}, "out": {"carbon_fibre": 2}},
	"superconductor": {"station": "fabricator", "level": 3, "in": {"nickel_ingot": 2, "rare_earth": 1, "coolant": 1}, "out": {"superconductor": 2}},
	"nutrient_gel": {"station": "fabricator", "level": 2, "in": {"lichen": 4, "fish": 1, "acid": 1}, "out": {"nutrient_gel": 2}},
	# The converter: surplus common ore into rare, a rare-earth concentrate from sand and rock, and
	# plutonium from the fission plant's spent rods; acid is the catalyst throughout.
	"convert_cobalt": {"station": "fabricator", "level": 3, "in": {"iron_ore": 6, "acid": 1}, "out": {"cobalt_ore": 2}},
	"convert_titanium": {"station": "fabricator", "level": 3, "in": {"aluminium_ore": 6, "acid": 1}, "out": {"titanium_ore": 2}},
	"rare_earth": {"station": "fabricator", "level": 3, "in": {"silica": 6, "stone": 4, "acid": 1}, "out": {"rare_earth": 1}},
	"plutonium": {"station": "fabricator", "level": 3, "in": {"spent_rod": 2, "acid": 2}, "out": {"plutonium": 1}},
	# Alloys (foundry), wafers (refinery).
	"cobalt_steel": {"station": "smelter", "in": {"steel": 2, "cobalt_ore": 2}, "out": {"cobalt_steel": 1}},
	"alclad": {"station": "smelter", "in": {"aluminium_ingot": 3, "copper_ingot": 1}, "out": {"alclad": 3}},
	"silicon": {"station": "fabricator", "level": 2, "in": {"silica": 3, "acid": 1}, "out": {"silicon": 2}},
	# Tier-4 parts (assembler), tier-5 parts and the plutonium rod (manufacturer).
	"magnet": {"station": "fabricator", "level": 3, "in": {"rare_earth": 1, "steel": 1}, "out": {"magnet": 2}},
	"stator": {"station": "fabricator", "level": 3, "in": {"cobalt_steel": 1, "wire": 8, "magnet": 2}, "out": {"stator": 1}},
	"composite_plate": {"station": "fabricator", "level": 3, "in": {"carbon_fibre": 4, "polymer": 2, "titanium_alloy": 1}, "out": {"composite_plate": 1}},
	"cooling_system": {"station": "fabricator", "level": 3, "in": {"heat_sink": 2, "coolant": 2, "alclad": 3}, "out": {"cooling_system": 1}},
	"heavy_frame": {"station": "fabricator", "level": 3, "in": {"frame": 4, "cobalt_steel": 4, "screw": 30, "composite_plate": 2}, "out": {"heavy_frame": 1}},
	"turbo_motor": {"station": "fabricator", "level": 3, "in": {"motor": 2, "stator": 2, "cooling_system": 1, "superconductor": 2}, "out": {"turbo_motor": 1}},
	"radio_module": {"station": "fabricator", "level": 3, "in": {"board": 4, "alclad": 4, "computer": 1, "silicon": 4}, "out": {"radio_module": 1}},
	"plutonium_rod": {"station": "fabricator", "level": 3, "in": {"plutonium": 4, "cobalt_steel": 2, "heat_sink": 1}, "out": {"plutonium_rod": 1}},
	# The particle accelerator's exotic goods.
	"exotic_matter": {"station": "fabricator", "level": 3, "in": {"helium3": 4, "superconductor": 1, "iridium_ingot": 1}, "out": {"exotic_matter": 1}},
	"antimatter_cell": {"station": "fabricator", "level": 3, "in": {"fusion_cell": 2, "magnet": 4, "exotic_matter": 1}, "out": {"antimatter_cell": 1}},
	"plasma_lens": {"station": "fabricator", "level": 3, "in": {"glass": 6, "exotic_matter": 2, "titanium_alloy": 2}, "out": {"plasma_lens": 1}},
	# The encoder's Holder tech: relics from vaults and wrecks decoded into ciphers, then quantum chips and
	# the Holder cores the Beacon's ignition takes. A Rime Wyrm's scale or an Ember Titan's heart stands in
	# for some of the work (listed first, so the Sink values the plain recipes).
	"quantum_chip_wyrm": {"station": "fabricator", "level": 3, "in": {"wyrm_scale": 1, "holder_cipher": 2, "supercomputer": 1}, "out": {"quantum_chip": 3}},
	"holder_core_ember": {"station": "fabricator", "level": 3, "in": {"ember_heart": 1, "quantum_chip": 1, "exotic_matter": 1}, "out": {"holder_core": 2}},
	"holder_cipher": {"station": "fabricator", "level": 3, "in": {"holder_relic": 1, "computer": 1}, "out": {"holder_cipher": 4}},
	"quantum_chip": {"station": "fabricator", "level": 3, "in": {"holder_cipher": 2, "supercomputer": 1, "superconductor": 2, "silicon": 2}, "out": {"quantum_chip": 1}},
	"holder_core": {"station": "fabricator", "level": 3, "in": {"quantum_chip": 2, "exotic_matter": 2, "heavy_frame": 1}, "out": {"holder_core": 1}},
	# Late consumers (v11 J10): boards, plastic, alloys and supercomputers into parts (assembler and
	# manufacturer), and those into tier-6 gear, late suit modules and late ship blocks (Ship.BLOCKS).
	"insulated_cable": {"station": "fabricator", "level": 2, "in": {"wire": 4, "plastic": 1}, "out": {"insulated_cable": 2}},
	"servo": {"station": "fabricator", "level": 3, "in": {"motor": 1, "board": 1, "rod": 4}, "out": {"servo": 1}},
	"sensor": {"station": "fabricator", "level": 3, "in": {"board": 2, "glass": 4, "silicon": 2}, "out": {"sensor": 1}},
	"capacitor": {"station": "fabricator", "level": 3, "in": {"superconductor": 2, "board": 2, "alclad": 2}, "out": {"capacitor": 1}},
	"ballistic_plate": {"station": "fabricator", "level": 3, "in": {"cobalt_steel": 2, "titanium_alloy": 1, "polymer": 2}, "out": {"ballistic_plate": 1}},
	"ai_core": {"station": "fabricator", "level": 3, "in": {"supercomputer": 1, "sensor": 1, "board": 4, "heat_sink": 2}, "out": {"ai_core": 1}},
	"plasma_nozzle": {"station": "fabricator", "level": 3, "in": {"titanium_alloy": 3, "heat_sink": 2, "cobalt_steel": 2}, "out": {"plasma_nozzle": 1}},
	# v11 Length: boards, plastic and supercomputers in bulk for milestones 12 and 13 (manufacturer).
	"control_unit": {"station": "fabricator", "level": 3, "in": {"board": 4, "supercomputer": 1, "insulated_cable": 6, "plastic": 4}, "out": {"control_unit": 1}},
	"hull_casing": {"station": "fabricator", "level": 3, "in": {"plastic": 8, "alclad": 4, "ballistic_plate": 1, "board": 1}, "out": {"hull_casing": 1}},
	"composite_drill": {"station": "fabricator", "level": 3, "in": {"composite_plate": 2, "servo": 2, "supercomputer": 1, "titanium_alloy": 4}, "out": {"composite_drill": 1}},
	"composite_blade": {"station": "fabricator", "level": 3, "in": {"carbon_fibre": 8, "cobalt_steel": 3, "titanium_alloy": 2}, "out": {"composite_blade": 1}},
	"composite_suit": {"station": "fabricator", "level": 3, "in": {"composite_plate": 4, "carbon_fibre": 8, "insulated_cable": 4, "cooling_system": 1}, "out": {"composite_suit": 1}},
	"composite_shield": {"station": "fabricator", "level": 3, "in": {"ballistic_plate": 3, "carbon_fibre": 4, "polymer": 2}, "out": {"composite_shield": 1}},
	"plasma_caster": {"station": "fabricator", "level": 3, "in": {"plasma_lens": 1, "capacitor": 2, "titanium_alloy": 4, "board": 2}, "out": {"plasma_caster": 1}},
	"shock_bolt": {"station": "fabricator", "level": 2, "in": {"cobalt_steel": 1, "insulated_cable": 1}, "out": {"shock_bolt": 4}},
	"thermal_regulator": {"station": "fabricator", "level": 3, "in": {"cooling_system": 1, "board": 2, "insulated_cable": 2}, "out": {"thermal_regulator": 1}},
	"rebreather": {"station": "fabricator", "level": 3, "in": {"polymer": 4, "sensor": 1, "capacitor": 1}, "out": {"rebreather": 1}},
	"hazmat_filter": {"station": "fabricator", "level": 3, "in": {"carbon_fibre": 4, "polymer": 2, "board": 1}, "out": {"hazmat_filter": 1}},
}


## Whether a recipe can be made right now: its station is in reach and its inputs are held.
## `cost_scale` (v12 T7, a world's tuning `costs`; see Hardship.scale_cost) scales what it takes; 0 is free.
static func can_make(id: String, inv: Dictionary, stations_near: Array, cost_scale := 1.0) -> bool:
	var r: Dictionary = DEFS[id]
	var placed: bool = r.station == "suit" or (stations_near.has(r.station) and level(stations_near) >= int(r.get("level", 1)))
	return placed and Inventory.can_afford(inv, Hardship.scale_cost(r.in, cost_scale))


## The fabricator's level with `stations_near` in reach: 1 plus each kind of extension.
static func level(stations_near: Array) -> int:
	var n := 1
	for e in EXTENSIONS:
		if stations_near.has(e):
			n += 1
	return n


## The inventory after making a recipe once, or null if it can't be made.
static func make(id: String, inv: Dictionary, stations_near: Array, cost_scale := 1.0) -> Variant:
	if not can_make(id, inv, stations_near, cost_scale):
		return null
	return Inventory.merge(Inventory.pay(inv, Hardship.scale_cost(DEFS[id].in, cost_scale)), DEFS[id].out)
