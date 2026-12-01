## Every item: its name and carry weight. Inventories hold counts by item id. Pure.
class_name Items
extends RefCounted

## id -> [display name, weight per unit]
const DEFS := {
	# Raw, from the starting moon.
	"stone": ["Basalt Stone", 1.0],
	# What ship blocks break into, and the welder that mends them.
	"scrap_metal": ["Scrap Metal", 2.0],
	"welder": ["Welder", 3.0],
	"ice": ["Water Ice", 1.0],
	"iron_ore": ["Iron Ore", 2.0],
	"copper_ore": ["Copper Ore", 2.0],
	"silica": ["Silica Sand", 1.0],
	"sulphur": ["Sulphur", 1.0],
	"meteor_iron": ["Meteoric Iron", 3.0],
	"cobalt_ore": ["Cobalt Ore", 2.0],
	"frost_crystal": ["Frost Crystal", 0.5],
	# From the other bodies: each is found on one world only.
	"uranium_ore": ["Uranium Ore", 3.0],
	"aluminium_ore": ["Aluminium Ore", 2.0],
	"deuterium": ["Deuterium Ice", 1.0],
	"aluminium_ingot": ["Aluminium Ingot", 1.0],
	"fuel_rod": ["Fuel Rod", 2.0],
	"ember_heart": ["Ember Heart", 3.0],
	"wyrm_scale": ["Wyrm Scale", 3.0],
	"bloom_core": ["Bloom Core", 3.0],
	"hulk_core": ["Hulk Core", 5.0],
	"nickel_ore": ["Nickel Ore", 2.0],
	"nickel_ingot": ["Nickel Ingot", 1.2],
	"iridium_ore": ["Iridium Ore", 3.0],
	"iridium_ingot": ["Iridium Ingot", 2.0],
	"helium3": ["Helium-3", 0.3],
	"fusion_cell": ["Fusion Cell", 1.0],
	"titanium_ore": ["Titanium Ore", 2.5],
	"titanium_ingot": ["Titanium Ingot", 1.5],
	"titanium_alloy": ["Titanium Alloy", 1.8],
	"supercomputer": ["Supercomputer", 3.0],
	"resin": ["Amber Resin", 0.5],
	"biofiber": ["Biofibre", 0.3],
	# Specimens no longer drop (bosses wake by terraforming now); kept so saves holding them still load and sell.
	"trophy_ember": ["Ember Crawler Specimen", 1.0],
	"trophy_ice": ["Ice Crawler Specimen", 1.0],
	# Refined.
	"iron_ingot": ["Iron Ingot", 2.0],
	"copper_ingot": ["Copper Ingot", 2.0],
	"glass": ["Glass", 1.0],
	"steel": ["Steel Bar", 2.0],
	# Parts.
	"plate": ["Iron Plate", 1.0],
	"wire": ["Copper Wire", 0.2],
	"circuit": ["Circuit", 0.3],
	"hydrogen_cell": ["Hydrogen Cell", 1.0],
	"suit_patch": ["Suit Patch", 0.2],
	# Factory parts, Satisfactory's chain: rods and screws from ingots, then rotors, frames and heat sinks,
	# then motors and computers from those.
	"rod": ["Iron Rod", 0.5],
	"screw": ["Screws", 0.1],
	"rotor": ["Rotor", 2.0],
	"frame": ["Modular Frame", 4.0],
	"heat_sink": ["Heat Sink", 1.5],
	"motor": ["Motor", 3.0],
	"computer": ["Computer", 1.0],
	# Refined from Verdance's resin and sulphur (the refinery), and what they make (v11 J7).
	"plastic": ["Plastic", 0.4],
	"acid": ["Sulphuric Acid", 1.0],
	"board": ["Printed Board", 0.4],
	"packaged_fuel": ["Packaged Fuel", 1.2],
	# The late-game chain (v11 J8): salvage from the Holders' vaults and wrecks, the blender's and
	# converter's chemistry, tier-4 and tier-5 parts, the accelerator's exotic goods and the encoder's
	# Holder tech, all feeding the Beacon, milestones 9 and 10, the fission plant and the late habitats.
	"holder_relic": ["Holder Relic", 1.5],
	"coolant": ["Coolant Pack", 1.0],
	"polymer": ["Polymer Sheet", 0.5],
	"carbon_fibre": ["Carbon Fibre", 0.3],
	"nutrient_gel": ["Nutrient Gel", 0.8],
	"rare_earth": ["Rare Earth Concentrate", 1.5],
	"plutonium": ["Plutonium Pellet", 2.0],
	"cobalt_steel": ["Cobalt Steel", 2.0],
	"alclad": ["Alclad Sheet", 0.8],
	"silicon": ["Silicon Wafer", 0.2],
	"superconductor": ["Superconductor", 0.6],
	"magnet": ["Rare-Earth Magnet", 1.0],
	"stator": ["Stator", 2.5],
	"composite_plate": ["Composite Plate", 1.5],
	"cooling_system": ["Cooling System", 3.0],
	"heavy_frame": ["Heavy Modular Frame", 8.0],
	"turbo_motor": ["Turbo Motor", 5.0],
	"radio_module": ["Radio Control Unit", 2.0],
	"plutonium_rod": ["Plutonium Fuel Rod", 3.0],
	"exotic_matter": ["Exotic Matter", 0.5],
	"antimatter_cell": ["Antimatter Cell", 1.5],
	"plasma_lens": ["Plasma Lens", 2.0],
	"holder_cipher": ["Holder Cipher", 0.2],
	"quantum_chip": ["Quantum Chip", 0.3],
	"holder_core": ["Holder Core", 4.0],
	# Late consumers (v11 J10): parts made from boards, plastic, alloys and supercomputers for the tier-6
	# gear, the late suit modules and the late ship blocks.
	"insulated_cable": ["Insulated Cable", 0.3],
	"servo": ["Servo", 2.0],
	"sensor": ["Sensor Array", 1.0],
	"capacitor": ["Capacitor Bank", 1.5],
	"ballistic_plate": ["Ballistic Plate", 3.0],
	"ai_core": ["AI Core", 3.5],
	"plasma_nozzle": ["Plasma Nozzle", 4.0],
	# v11 Length: the packager's goods in bulk for the last two milestone tiers.
	"control_unit": ["Control Unit", 2.5],
	"hull_casing": ["Hull Casing", 5.0],
	# Stations you place (carried as kits until placed).
	"fabricator_kit": ["Fabricator Kit", 5.0],
	"smelter_kit": ["Smelter Kit", 8.0],
	"tool_rack_kit": ["Tool Rack Kit", 6.0],
	"lathe_kit": ["Lathe Kit", 9.0],
	# Gear.
	"hand_drill": ["Hand Drill", 2.0],
	"plasma_drill": ["Plasma Drill", 3.0],
	"cobalt_drill": ["Cobalt Drill", 3.0],
	"iron_blade": ["Iron Blade", 2.0],
	"copper_mace": ["Copper Mace", 3.0],
	"cobalt_blade": ["Cobalt Blade", 2.0],
	"hide_suit": ["Hide Suit", 4.0],
	"plated_suit": ["Plated Suit", 8.0],
	"cobalt_suit": ["Cobalt Suit", 10.0],
	"titanium_drill": ["Titanium Drill", 3.0],
	"titanium_blade": ["Titanium Blade", 2.0],
	"titanium_suit": ["Titanium Suit", 9.0],
	"iridium_drill": ["Iridium Drill", 4.0],
	"iridium_blade": ["Iridium Blade", 3.5],
	"iridium_suit": ["Iridium Suit", 10.0],
	"iridium_shield": ["Iridium Shield", 6.5],
	"composite_drill": ["Composite Drill", 3.5],
	"composite_blade": ["Carbon Blade", 2.0],
	"composite_suit": ["Composite Suit", 7.0],
	"composite_shield": ["Composite Shield", 5.0],
	"plasma_caster": ["Plasma Caster", 4.0],
	"shock_bolt": ["Shock Bolt", 0.1],
	"thermal_regulator": ["Thermal Regulator", 2.0],
	"rebreather": ["Rebreather", 1.5],
	"hazmat_filter": ["Hazmat Filter", 1.0],
	"bolt_caster": ["Bolt Caster", 3.0],
	"biofuel": ["Biofuel", 1.0],
	"spent_rod": ["Spent Fuel Rod", 4.0],
	"heater_coil": ["Heater Coil", 1.5],
	"spore_filter": ["Spore Filter", 1.0],
	"air_recycler": ["Air Recycler", 2.0],
	"jump_jet": ["Jump Jet", 2.5],
	"iron_shield": ["Iron Shield", 6.0],
	"cobalt_shield": ["Cobalt Shield", 7.0],
	"titanium_shield": ["Titanium Shield", 6.0],
	"rail_caster": ["Rail Caster", 4.0],
	"iron_bolt": ["Iron Bolt", 0.1],
	"titanium_bolt": ["Titanium Bolt", 0.1],
	"credits": ["Credits", 0.0],
	# Life.
	"ration": ["Crawler Ration", 0.3],
	"oxygen_canister": ["Oxygen Canister", 1.0],
	"hide": ["Crawler Hide", 1.0],
	"chitin": ["Chitin", 0.5],
	"crawler_meat": ["Crawler Meat", 0.5],
	"fish": ["Lake Fish", 0.4],
	"fish_fillet": ["Grilled Fish", 0.3],
	"ember_skewer": ["Ember Skewer", 0.4],
	"frost_broth": ["Frost Broth", 0.5],
	"trophy_crawler": ["Crawler Specimen", 1.0],
	"queen_gland": ["Rift Queen Gland", 3.0],
	# Crops and their seeds (see Farm).
	"lichen": ["Lichen", 0.2],
	"lichen_spores": ["Lichen Spores", 0.05],
	"glow_tuber": ["Glow Tuber", 0.4],
	"tuber_eye": ["Tuber Eye", 0.05],
	"frost_bean": ["Frost Bean", 0.1],
	"frost_bean_seed": ["Frost Bean Seed", 0.05],
	"sun_melon": ["Sun Melon", 1.5],
	"melon_seed": ["Melon Seed", 0.05],
	# Cooked at a galley (see Food).
	"lichen_bread": ["Lichen Bread", 0.3],
	"tuber_mash": ["Tuber Mash", 0.4],
	"bean_stew": ["Bean Stew", 0.5],
	"melon_slices": ["Melon Slices", 0.4],
	"lichen_roast": ["Lichen Roast", 0.5],
	"fish_pie": ["Fish Pie", 0.6],
	"spiced_skewer": ["Spiced Skewer", 0.4],
	"frost_salad": ["Frost Salad", 0.3],
	"hearty_broth": ["Hearty Broth", 0.6],
	"melon_tart": ["Melon Tart", 0.5],
	"chitin_crisps": ["Chitin Crisps", 0.2],
	"trail_mix": ["Trail Mix", 0.2],
	"ember_chili": ["Ember Chili", 0.5],
	"verdant_wrap": ["Verdant Wrap", 0.4],
	"frost_jerky": ["Frost Jerky", 0.2],
	"drift_porridge": ["Drift Porridge", 0.5],
	"outhold_feast": ["Outhold Feast", 1.2],
	"galley_kit": ["Galley Kit", 7.0],
	# Stims, brewed at a galley (see Stims).
	"cold_ward": ["Cold Ward", 0.3],
	"deep_breath": ["Deep Breath", 0.3],
	"steady": ["Steady", 0.3],
	"mend": ["Mend", 0.3],
}


static func exists(id: String) -> bool:
	return DEFS.has(id)


static func display_name(id: String) -> String:
	return DEFS[id][0]


static func weight(id: String) -> float:
	return DEFS[id][1]


## The shapes items ride belts as.
const BELT_SHAPES := ["ingot", "plate", "chunk"]


## The shape item `id` rides a belt as: "ingot" for refined bars, "plate" for flat parts, else "chunk".
static func belt_shape(id: String) -> String:
	if id.ends_with("_ingot") or id in ["steel", "fuel_rod", "spent_rod", "rod", "cobalt_steel", "superconductor", "plutonium_rod", "insulated_cable"]:
		return "ingot"
	if id in ["plate", "glass", "circuit", "hide", "heat_sink", "computer", "frame", "plastic", "board", "polymer", "alclad", "silicon", "composite_plate", "holder_cipher", "quantum_chip", "ballistic_plate", "capacitor"]:
		return "plate"
	return "chunk"
