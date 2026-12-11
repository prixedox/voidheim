## Creatures: stats, where they live, what they drop. Each region has its own, and harder regions hold
## harder ones: the combat side of the grind. Pure.
class_name Creatures
extends RefCounted

## How long a body lies where it fell before it sinks away (s).
const CORPSE_SECONDS := 30.0

## kind -> {name, hp, damage, speed (m/s), reach (m), windup (s), cooldown (s), sight (m), stagger
## (damage that staggers), regions, night_only, drops {item: [min, max]}, size, armor (optional: plates
## that blunt every blow, see Combat.blow; light swings barely get through, heavy ones do), blood (the
## colour it bleeds), glow (optional: molten blood that glows), model (optional: the kind whose body it
## wears), burst (optional: {damage, radius}: it bursts as it dies, hurting all near), lurk (optional: it
## waits hidden in the ground until prey comes within LURK_REACH, then heaves up to strike), flies (optional:
## it glides GLIDE_HEIGHT over the ground and dives on its prey through its wind-up), burrower (optional: it
## always tunnels at prey, and dives back under after each strike to come up somewhere else), spit
## (optional: {range, speed, splash}: its strike is a glob thrown at where you stood, which lands after
## its flight and hurts whoever is within `splash` of it, so stepping aside after the wind-up dodges it),
## pack (optional: it hunts in packs of PACK_SIZE that all wake when one sees you), thief (optional: it
## never fights, flees whoever comes near, and makes for a dropped pack (Cache) to carry off its biggest
## stack, which it drops where it dies)}
const DEFS := {
	"crawler": {
		"blood": Color(0.42, 0.62, 0.08), "name": "Dust Crawler", "hp": 40.0, "damage": 10.0, "speed": 4.2, "reach": 1.7, "windup": 0.55,
		"cooldown": 1.6, "sight": 16.0, "stagger": 20.0, "size": 1.0, "night_only": false,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES],
		"drops": {"hide": [1, 2], "crawler_meat": [1, 2], "chitin": [0, 1], "trophy_crawler": [0, 1]},
	},
	"stalker": {
		"blood": Color(0.78, 0.46, 0.06), "armor": 8.0, "name": "Rift Stalker", "hp": 130.0, "damage": 24.0, "speed": 5.5, "reach": 2.3, "windup": 0.7,
		"cooldown": 2.0, "sight": 24.0, "stagger": 45.0, "size": 1.6, "night_only": false,
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"chitin": [2, 4], "hide": [1, 2]},
	},
	"night_crawler": {
		"blood": Color(0.48, 0.2, 0.7), "name": "Gloom Crawler", "hp": 70.0, "damage": 16.0, "speed": 5.0, "reach": 1.8, "windup": 0.5,
		"cooldown": 1.4, "sight": 22.0, "stagger": 30.0, "size": 0.95, "night_only": true,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"chitin": [1, 3], "crawler_meat": [1, 2]},
	},
	"ember_crawler": {
		"blood": Color(1.0, 0.42, 0.06), "glow": true, "name": "Ember Crawler", "hp": 70.0, "damage": 16.0, "speed": 4.6, "reach": 1.8, "windup": 0.5,
		"cooldown": 1.5, "sight": 18.0, "stagger": 30.0, "size": 0.9, "night_only": false, "body": "cinder",
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE],
		"drops": {"chitin": [1, 2], "sulphur": [1, 2]},
	},
	"magma_stalker": {
		"blood": Color(1.0, 0.32, 0.04), "glow": true, "armor": 12.0, "name": "Magma Stalker", "hp": 220.0, "damage": 34.0, "speed": 5.2, "reach": 2.5, "windup": 0.75,
		"cooldown": 2.0, "sight": 26.0, "stagger": 70.0, "size": 1.5, "night_only": false, "body": "cinder",
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.CRATERS],
		"drops": {"chitin": [2, 4], "copper_ore": [1, 3]},
	},
	"ice_crawler": {
		"blood": Color(0.42, 0.72, 0.88), "name": "Ice Crawler", "hp": 60.0, "damage": 14.0, "speed": 4.4, "reach": 1.8, "windup": 0.55,
		"cooldown": 1.6, "sight": 18.0, "stagger": 28.0, "size": 0.9, "night_only": false, "body": "rime",
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE],
		"drops": {"hide": [1, 2], "ice": [1, 2]},
	},
	"frost_stalker": {
		"blood": Color(0.36, 0.66, 0.92), "armor": 12.0, "name": "Frost Stalker", "hp": 200.0, "damage": 30.0, "speed": 5.6, "reach": 2.4, "windup": 0.7,
		"cooldown": 1.9, "sight": 26.0, "stagger": 60.0, "size": 1.4, "night_only": false, "body": "rime",
		"regions": [TerrainGen.Region.ICE, TerrainGen.Region.CANYONS],
		"drops": {"hide": [2, 3], "frost_crystal": [1, 2]},
	},
	"ember_titan": {
		"blood": Color(1.0, 0.38, 0.04), "glow": true, "name": "Ember Titan", "hp": 1600.0, "damage": 55.0, "speed": 3.4, "reach": 4.2, "windup": 1.1,
		"cooldown": 2.4, "sight": 50.0, "stagger": 350.0, "size": 3.6, "night_only": false, "boss": true, "body": "cinder",
		"regions": [],
		"drops": {"ember_heart": [1, 1], "uranium_ore": [4, 6]},
	},
	"rime_wyrm": {
		"blood": Color(0.48, 0.82, 1.0), "name": "Rime Wyrm", "hp": 1400.0, "damage": 50.0, "speed": 4.2, "reach": 4.0, "windup": 1.0,
		"cooldown": 2.2, "sight": 50.0, "stagger": 320.0, "size": 3.4, "night_only": false, "boss": true, "body": "rime",
		"regions": [],
		"drops": {"wyrm_scale": [1, 2], "deuterium": [4, 6]},
	},
	"bloat_crawler": {
		"blood": Color(0.55, 0.85, 0.3), "name": "Spore Bloater", "hp": 90.0, "damage": 18.0, "speed": 3.6, "reach": 1.9, "windup": 0.6,
		"cooldown": 1.7, "sight": 18.0, "stagger": 35.0, "size": 1.15, "night_only": false, "body": "verdance",
		"burst": {"damage": 22.0, "radius": 4.5},
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE, TerrainGen.Region.CANYONS],
		"drops": {"biofiber": [1, 3], "resin": [0, 1], "crawler_meat": [1, 2]},
	},
	"vine_stalker": {
		"blood": Color(0.35, 0.75, 0.55), "armor": 16.0, "name": "Vine Lurker", "hp": 300.0, "damage": 42.0, "speed": 5.4, "reach": 2.6, "windup": 0.75,
		"cooldown": 2.0, "sight": 26.0, "stagger": 90.0, "size": 1.5, "night_only": false, "body": "verdance", "lurk": true,
		"regions": [TerrainGen.Region.CRATERS, TerrainGen.Region.CANYONS, TerrainGen.Region.DUNES],
		"drops": {"biofiber": [2, 4], "chitin": [2, 3], "titanium_ore": [0, 1]},
	},
	"canopy_glider": {
		"blood": Color(0.4, 0.85, 0.7), "name": "Canopy Glider", "hp": 80.0, "damage": 24.0, "speed": 7.0, "reach": 2.2, "windup": 1.3,
		"cooldown": 1.8, "sight": 32.0, "stagger": 40.0, "size": 1.2, "night_only": false, "body": "verdance", "model": "glider", "flies": true,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS],
		"drops": {"biofiber": [1, 2], "resin": [1, 2]},
	},
	"bloom_mother": {
		"blood": Color(0.6, 0.95, 0.4), "name": "Bloom Mother", "hp": 2400.0, "damage": 62.0, "speed": 3.6, "reach": 4.0, "windup": 1.0,
		"cooldown": 2.2, "sight": 50.0, "stagger": 420.0, "size": 3.3, "night_only": false, "boss": true, "body": "verdance", "model": "queen",
		"burst": {"damage": 40.0, "radius": 8.0},
		"regions": [],
		"drops": {"bloom_core": [1, 1], "resin": [6, 10], "titanium_ore": [4, 6]},
	},
	"shard_crawler": {
		"blood": Color(0.55, 0.75, 1.0), "name": "Shard Mite", "hp": 140.0, "damage": 26.0, "speed": 4.8, "reach": 1.9, "windup": 0.55,
		"cooldown": 1.5, "sight": 22.0, "stagger": 45.0, "size": 1.05, "night_only": false, "body": "shard_belt", "armor": 8.0,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE, TerrainGen.Region.CANYONS],
		"drops": {"nickel_ore": [1, 2], "circuit": [0, 1], "chitin": [1, 2]},
	},
	"hulk_stalker": {
		"blood": Color(0.45, 0.7, 1.0), "armor": 22.0, "name": "Hulk Drone", "hp": 380.0, "damage": 48.0, "speed": 5.2, "reach": 2.6, "windup": 0.7,
		"cooldown": 1.9, "sight": 30.0, "stagger": 110.0, "size": 1.5, "night_only": false, "body": "shard_belt",
		"regions": [TerrainGen.Region.CRATERS, TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"steel": [1, 3], "computer": [0, 1], "iridium_ore": [0, 1]},
	},
	"hulk_core": {
		"blood": Color(0.5, 0.8, 1.0), "name": "Hulk Core", "hp": 3200.0, "damage": 70.0, "speed": 3.2, "reach": 4.4, "windup": 1.1,
		"cooldown": 2.3, "sight": 50.0, "stagger": 520.0, "size": 3.8, "night_only": false, "boss": true, "body": "shard_belt", "model": "titan", "armor": 20.0,
		"regions": [],
		"drops": {"hulk_core": [1, 1], "iridium_ore": [6, 10], "computer": [2, 4]},
	},
	"dune_borer": {
		"blood": Color(0.62, 0.55, 0.12), "name": "Dune Borer", "hp": 80.0, "damage": 18.0, "speed": 4.6, "reach": 1.9, "windup": 0.6,
		"cooldown": 1.6, "sight": 20.0, "stagger": 30.0, "size": 1.1, "night_only": false, "model": "crawler", "burrower": true,
		"regions": [TerrainGen.Region.DUNES, TerrainGen.Region.CRATERS],
		"drops": {"chitin": [1, 3], "silica": [0, 2]},
	},
	"rag_scuttler": {
		"blood": Color(0.5, 0.42, 0.2), "name": "Rag Scuttler", "hp": 35.0, "damage": 0.0, "speed": 6.4, "reach": 0.0, "windup": 1.0,
		"cooldown": 1.0, "sight": 14.0, "stagger": 15.0, "size": 0.7, "night_only": false, "model": "crawler", "passive": true, "thief": true,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"hide": [1, 1], "scrap_metal": [0, 2]},
	},
	"slag_spitter": {
		"blood": Color(1.0, 0.5, 0.1), "glow": true, "name": "Slag Spitter", "hp": 75.0, "damage": 20.0, "speed": 3.8, "reach": 1.8, "windup": 0.9,
		"cooldown": 2.4, "sight": 24.0, "stagger": 30.0, "size": 1.0, "night_only": false, "body": "cinder", "model": "crawler",
		"spit": {"range": 16.0, "speed": 16.0, "splash": 1.6},
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS],
		"drops": {"sulphur": [1, 3], "chitin": [0, 1]},
	},
	"cinder_hound": {
		"blood": Color(1.0, 0.36, 0.06), "glow": true, "name": "Cinder Hound", "hp": 90.0, "damage": 18.0, "speed": 6.4, "reach": 2.0, "windup": 0.55,
		"cooldown": 1.6, "sight": 26.0, "stagger": 35.0, "size": 1.0, "night_only": false, "body": "cinder", "model": "stalker", "pack": true,
		"regions": [TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE],
		"drops": {"hide": [1, 2], "copper_ore": [0, 2]},
	},
	"rime_howler": {
		"blood": Color(0.4, 0.7, 0.95), "name": "Rime Howler", "hp": 100.0, "damage": 20.0, "speed": 6.2, "reach": 2.0, "windup": 0.6,
		"cooldown": 1.7, "sight": 26.0, "stagger": 38.0, "size": 1.05, "night_only": false, "body": "rime", "model": "stalker", "pack": true,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS],
		"drops": {"hide": [2, 3], "ice": [0, 2]},
	},
	"frost_borer": {
		"blood": Color(0.45, 0.75, 0.95), "name": "Frost Borer", "hp": 95.0, "damage": 20.0, "speed": 4.6, "reach": 1.9, "windup": 0.6,
		"cooldown": 1.6, "sight": 20.0, "stagger": 34.0, "size": 1.1, "night_only": false, "body": "rime", "model": "crawler", "burrower": true,
		"regions": [TerrainGen.Region.ICE, TerrainGen.Region.CRATERS],
		"drops": {"chitin": [1, 2], "frost_crystal": [0, 1], "aluminium_ore": [0, 1]},
	},
	"spore_spitter": {
		"blood": Color(0.5, 0.9, 0.45), "name": "Spore Spitter", "hp": 85.0, "damage": 22.0, "speed": 3.8, "reach": 1.8, "windup": 0.9,
		"cooldown": 2.4, "sight": 24.0, "stagger": 32.0, "size": 1.0, "night_only": false, "body": "verdance", "model": "crawler",
		"spit": {"range": 15.0, "speed": 15.0, "splash": 1.8},
		"regions": [TerrainGen.Region.ICE, TerrainGen.Region.CRATERS, TerrainGen.Region.BASALT],
		"drops": {"resin": [1, 2], "biofiber": [0, 2]},
	},
	"hulk_sentry": {
		"blood": Color(0.5, 0.75, 1.0), "armor": 10.0, "name": "Hulk Sentry", "hp": 160.0, "damage": 28.0, "speed": 3.6, "reach": 1.8, "windup": 1.0,
		"cooldown": 2.6, "sight": 28.0, "stagger": 50.0, "size": 1.0, "night_only": false, "body": "shard_belt", "model": "crawler",
		"spit": {"range": 20.0, "speed": 24.0, "splash": 1.4},
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.DUNES, TerrainGen.Region.ICE],
		"drops": {"circuit": [1, 2], "steel": [0, 2], "nickel_ore": [0, 1], "holder_relic": [0, 1]},
	},
	# v11 more creatures: each world gets a kind of a family it lacked (Outhold a flyer and a spitter, Cinder a
	# flyer, Rime a lurker, Verdance a pack, the Belt a borer), worn on the bodies already modelled.
	"dust_kite": {
		"blood": Color(0.62, 0.5, 0.2), "name": "Dust Kite", "hp": 60.0, "damage": 18.0, "speed": 6.6, "reach": 2.1, "windup": 1.3,
		"cooldown": 1.9, "sight": 30.0, "stagger": 30.0, "size": 1.0, "night_only": false, "model": "glider", "flies": true,
		"regions": [TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES],
		"drops": {"hide": [1, 2], "chitin": [0, 1]},
	},
	"grit_spitter": {
		"blood": Color(0.6, 0.55, 0.2), "name": "Grit Spitter", "hp": 55.0, "damage": 14.0, "speed": 3.8, "reach": 1.8, "windup": 0.9,
		"cooldown": 2.4, "sight": 22.0, "stagger": 25.0, "size": 0.95, "night_only": false, "model": "crawler",
		"spit": {"range": 14.0, "speed": 14.0, "splash": 1.5},
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.BASALT],
		"drops": {"chitin": [1, 2], "silica": [0, 2]},
	},
	"ash_kite": {
		"blood": Color(1.0, 0.4, 0.06), "glow": true, "name": "Ash Kite", "hp": 85.0, "damage": 24.0, "speed": 7.2, "reach": 2.2, "windup": 1.3,
		"cooldown": 1.8, "sight": 32.0, "stagger": 38.0, "size": 1.15, "night_only": false, "body": "cinder", "model": "glider", "flies": true,
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.CRATERS],
		"drops": {"sulphur": [1, 2], "chitin": [0, 2]},
	},
	"snow_lurker": {
		"blood": Color(0.4, 0.72, 0.95), "armor": 14.0, "name": "Snow Lurker", "hp": 240.0, "damage": 36.0, "speed": 5.4, "reach": 2.5, "windup": 0.75,
		"cooldown": 2.0, "sight": 24.0, "stagger": 75.0, "size": 1.45, "night_only": false, "body": "rime", "model": "stalker", "lurk": true,
		"regions": [TerrainGen.Region.DUNES, TerrainGen.Region.BASALT],
		"drops": {"hide": [2, 3], "frost_crystal": [0, 2], "aluminium_ore": [0, 1]},
	},
	"thorn_hound": {
		"blood": Color(0.4, 0.8, 0.4), "name": "Thorn Hound", "hp": 120.0, "damage": 24.0, "speed": 6.4, "reach": 2.0, "windup": 0.55,
		"cooldown": 1.6, "sight": 26.0, "stagger": 45.0, "size": 1.05, "night_only": false, "body": "verdance", "model": "stalker", "pack": true,
		"regions": [TerrainGen.Region.ICE, TerrainGen.Region.BASALT],
		"drops": {"hide": [1, 2], "biofiber": [1, 2], "crawler_meat": [0, 1]},
	},
	"drift_borer": {
		"blood": Color(0.5, 0.72, 1.0), "armor": 8.0, "name": "Drift Borer", "hp": 150.0, "damage": 30.0, "speed": 4.8, "reach": 1.9, "windup": 0.6,
		"cooldown": 1.6, "sight": 22.0, "stagger": 50.0, "size": 1.15, "night_only": false, "body": "shard_belt", "model": "crawler", "burrower": true,
		"regions": [TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS],
		"drops": {"nickel_ore": [1, 2], "iridium_ore": [0, 1], "chitin": [1, 2]},
	},
	"grazer": {
		"blood": Color(0.55, 0.05, 0.04), "name": "Meadow Grazer", "hp": 60.0, "damage": 0.0, "speed": 5.5, "reach": 0.0, "windup": 1.0,
		"cooldown": 1.0, "sight": 12.0, "stagger": 25.0, "size": 1.4, "night_only": false, "passive": true,
		"regions": [],
		"drops": {"hide": [2, 3], "crawler_meat": [2, 3]},
	},
	"queen": {
		"blood": Color(0.5, 0.66, 0.1), "name": "Rift Queen", "hp": 900.0, "damage": 38.0, "speed": 3.8, "reach": 3.6, "windup": 1.0,
		"cooldown": 2.2, "sight": 45.0, "stagger": 220.0, "size": 3.0, "night_only": false, "boss": true,
		"regions": [],
		"drops": {"queen_gland": [1, 1], "chitin": [6, 10]},
	},
}


## The kinds that may appear in a region of a body by day or by night.
## A strike lands on what stands within its reach times STRIKE_REACH, in front of it: inside a cone whose
## half-angle has this cosine. Bosses paint exactly this area on the ground through their wind-up.
const STRIKE_REACH := 1.25
const STRIKE_CONE := 0.3
## Wind-ups at least this long (seconds), bosses' longer: time to see a strike coming and get out.
const MIN_WINDUP := 0.5
const MIN_BOSS_WINDUP := 0.9

## Feet on uneven ground (see Creature._plant_feet), per unit of size: a body sinks at most this far to
## reach its lowest foot, and a foot rises at most this far to meet its ground.
## How fast a creature ambles while wandering, as a share of its full speed.
const WANDER_PACE := 0.35


## Its wandering pace (m/s): the gait the journal's bestiary shows it walking in place at (v14 Q1).
static func wander_speed(kind: String) -> float:
	return float(DEFS[kind].speed) * WANDER_PACE


const MAX_SINK := 0.3
const MAX_RAISE := 0.45
## The steepest a body leans with the ground (radians).
const MAX_LEAN := 0.5


## How a body `size` big at `at`, facing `forward` with `right` to its right, leans with the ground that
## `height` (x, z -> y) gives: x is its pitch (positive dips the front), y its roll (positive raises the right).
static func slope_lean(height: Callable, at: Vector3, forward: Vector3, right: Vector3, size: float) -> Vector2:
	var reach := 0.6 * size
	var wide := 0.4 * size
	var front := at + forward * reach
	var back := at - forward * reach
	var r := at + right * wide
	var l := at - right * wide
	var pitch := atan2(float(height.call(back.x, back.z)) - float(height.call(front.x, front.z)), 2.0 * reach)
	var roll := atan2(float(height.call(r.x, r.z)) - float(height.call(l.x, l.z)), 2.0 * wide)
	return Vector2(clampf(pitch, -MAX_LEAN, MAX_LEAN), clampf(roll, -MAX_LEAN, MAX_LEAN))


## An upright two-part leg (thigh `upper`, shin `lower`) folded so its foot hangs `reach` below the hip,
## straight under it: x is how far the thigh swings forward, y how far the knee bends back (radians).
static func knee_fold(upper: float, lower: float, reach: float) -> Vector2:
	var d := clampf(reach, absf(upper - lower) + 0.001, upper + lower)
	var bend := acos(clampf((d * d - upper * upper - lower * lower) / (2.0 * upper * lower), -1.0, 1.0))
	return Vector2(atan2(lower * sin(bend), upper + lower * cos(bend)), bend)

## How hard a blow rocks a body: the most it tips (radians) and is shoved (per unit of size) at full power.
const RECOIL_TIP := 0.38
const RECOIL_SHOVE := 0.16
## Below this share of its health a creature limps, moving at LIMP_SPEED of its pace.
const LIMP_BELOW := 0.35
const LIMP_SPEED := 0.85


## How a body recoils from a blow from `from` (in its own frame: x to its right, y ahead, unit length) at
## `power` (0 … 1): x is the pitch (negative rears back), y the roll (negative leans to its right), z the
## shove away from the blow. A blow from the left leans it right; one from ahead rears it back.
static func recoil(from: Vector2, power: float) -> Vector3:
	return Vector3(-from.y * RECOIL_TIP * power, from.x * RECOIL_TIP * power, RECOIL_SHOVE * power)


## How hard a blow of `damage` rocks a creature of `max_hp` (0.4 … 1, more for a big share of its
## health), doubled-ish by a heavy swing (`stagger_scale` above 1).
static func recoil_power(damage: float, max_hp: float, stagger_scale: float) -> float:
	return minf(1.0, clampf(damage / maxf(max_hp, 1.0) * 5.0, 0.4, 1.0) * (1.6 if stagger_scale > 1.0 else 1.0))


## How far forward a body throws itself `t` seconds into its strike (per unit of size): a snap out to the
## full lunge in LUNGE_SNAP, then a pull back that dips just behind rest before it settles at LUNGE_END.
const LUNGE := 0.45
const LUNGE_SNAP := 0.12
const LUNGE_END := 0.45


static func lunge(t: float) -> float:
	if t <= 0.0 or t >= LUNGE_END:
		return 0.0
	if t < LUNGE_SNAP:
		return LUNGE * ease(t / LUNGE_SNAP, 0.4)
	var back := (t - LUNGE_SNAP) / (LUNGE_END - LUNGE_SNAP)
	return LUNGE * (1.0 - back) * (1.0 - back) - 0.08 * sin(back * PI)


## Whether a creature at `hp` of `max_hp` is hurt enough to limp (and still alive).
static func limping(hp: float, max_hp: float) -> bool:
	return hp > 0.0 and hp < max_hp * LIMP_BELOW


## Packs: crawlers come two or three together (more at night), grazers in herds; the rest alone. A pack
## circles its prey this far out (per unit of size) and sends one in at a time, DART_GAP seconds apart.
const CIRCLE_RADIUS := 5.0
const DART_GAP := 1.5
## Burrowing: a crawler that sees you this far off or more may dive and tunnel at you, its dust trail on
## the surface; it surfaces in a cloud of dust for EMERGE_TIME seconds before it winds up, and gives up
## tunnelling after BURROW_LIMIT.
const BURROW_CHANCE := 0.35
const BURROW_MIN_DIST := 7.0
const EMERGE_TIME := 1.2
const BURROW_LIMIT := 8.0
## A lurker heaves up when prey comes this close (m).
const LURK_REACH := 9.0


## A flyer cruises this high over the ground (m), out of a blade's reach; seeing prey it circles it this far
## out for GLIDE_CIRCLE s, dives at it through its wind-up to strike as it arrives, and climbs back up over
## CLIMB_SECONDS. More than ALOFT over the ground, a swing can't reach it: only a bolt can.
const GLIDE_HEIGHT := 9.0
const GLIDE_RADIUS := 8.0
const GLIDE_CIRCLE := 4.0
const CLIMB_SECONDS := 2.5
const ALOFT := 2.5


## How far down its dive a flyer is (0 at its height, 1 at its prey) `t` s into a wind-up of `windup` s:
## slow to tip over and fast at the end, so the dive is seen before it lands.
static func dive_share(t: float, windup: float) -> float:
	return ease(clampf(t / windup, 0.0, 1.0), 2.2)


## How far back up a flyer has climbed (0 where it struck, 1 at its height) `t` s after its strike.
static func climb_share(t: float) -> float:
	return smoothstep(0.0, CLIMB_SECONDS, t)


## The sound a `kind` makes as it winds up to strike, so you can tell what's coming by ear; "" for those
## that never strike.
static func windup_sound(kind: String) -> String:
	if DEFS[kind].get("passive", false):
		return ""
	if kind == "rime_wyrm":
		return "windup_wyrm"
	if DEFS[kind].get("boss", false):
		return "windup_boss"
	# Spitters gurgle and borers grind, so a glob or a strike from under the ground can be heard coming.
	if DEFS[kind].has("spit"):
		return "windup_spitter"
	if DEFS[kind].get("burrower", false):
		return "windup_borer"
	return "windup_crawler" if shape(kind) == "crawler" else "windup_stalker"


## The sound a `kind` makes at `event`: "spit" (a glob thrown), "splat" (a glob landed) or "dive" (going
## under the ground); "" when it makes none there. Lurkers wait under the ground quietly.
static func event_sound(kind: String, event: String) -> String:
	var def: Dictionary = DEFS[kind]
	match event:
		"spit":
			return "glob_spit" if def.has("spit") else ""
		"splat":
			return "glob_splat" if def.has("spit") else ""
		"dive":
			return "" if def.get("lurk", false) else "dig"
	return ""


## Crawlers of any colour: the kinds that hunt in packs and burrow.
static func is_crawler(kind: String) -> bool:
	return kind.ends_with("crawler")


## The body `kind` is built on (Creature._build): "crawler", "stalker", "glider", "grazer", "queen",
## "titan" or "wyrm". A kind wears its `model`'s body, or its own family's.
static func shape(kind: String) -> String:
	var d: Dictionary = DEFS[kind]
	if d.has("model"):
		return d.model
	if kind == "grazer" or kind == "queen":
		return kind
	if kind == "ember_titan":
		return "titan"
	if kind == "rime_wyrm":
		return "wyrm"
	return "stalker" if kind.ends_with("stalker") else "crawler"


## A pack hunter's pack: PACK_SIZE by day, one more at night.
const PACK_SIZE := Vector2i(3, 4)


## How many of `kind` come together, from a roll in 0..1.
static func band_size(kind: String, night: bool, roll: float) -> int:
	if DEFS[kind].get("pack", false):
		return PACK_SIZE.x + mini(int(roll * float(PACK_SIZE.y - PACK_SIZE.x + 1)), PACK_SIZE.y - PACK_SIZE.x) + (1 if night else 0)
	if is_crawler(kind):
		return 2 + int(roll * (3.0 if night else 2.0))
	if kind == "grazer":
		return 3 + int(roll * 3.0)
	if DEFS[kind].get("flies", false):
		return 2 + int(roll * 2.0)
	return 1


## On worlds of long dark nights (SolarSystem.long_night) creatures see this far by night, as a share of
## their sight, in the dark; and this far when you stand in light (a suit lamp, a floodlight).
const DARK_SIGHT := 0.55
const LIT_SIGHT := 1.35


## Creatures' sight scale by the light: by day as ever; at night on a long-night world short in the dark
## and long toward light, so lights are both safety and bait.
static func light_sight(daylight: float, lit: bool, long_night: bool) -> float:
	if not long_night:
		return 1.0
	return lerpf(LIT_SIGHT if lit else DARK_SIGHT, 1.0, daylight)


## Whether a crawler that just noticed prey `dist` away dives to tunnel at it, from a roll in 0..1. A
## burrower always does, from as near as BORER_MIN_DIST; none does on a vault's floor (on_floor).
static func burrows(kind: String, dist: float, roll: float, on_floor := false) -> bool:
	# Nothing to dig on a vault's metal floor (see dives).
	if on_floor:
		return false
	if DEFS[kind].get("burrower", false):
		return dist >= BORER_MIN_DIST
	return is_crawler(kind) and dist >= BURROW_MIN_DIST and roll < BURROW_CHANCE


## A burrower dives again after each strike, and stays under at least BORER_UNDER s, moving off sideways
## round its prey before it comes at it again; it surfaces no nearer than BORER_MIN_DIST would let it see.
const BORER_MIN_DIST := 4.0
const BORER_UNDER := 1.5
## A tunneller comes up this near its prey (share of its reach), well inside its strike's reach
## (STRIKE_REACH): it winds up from where it surfaced, so coming up at the strike's very edge let the first
## blow on it (its knockback) leave every strike short (v14 PT10). Stepping away from the dust still does.
const SURFACE_REACH := 0.8


## Whether a creature tunnelling at prey `dist` away comes up now.
static func surfaces(def: Dictionary, dist: float) -> bool:
	return dist < float(def.reach) * SURFACE_REACH


## Spitters: a glob flies in an arc this high (share of its distance) and lands where its prey stood
## when it was thrown. A spitter backs off from prey nearer than SPIT_NEAR of its range.
const SPIT_ARC := 0.25
const SPIT_NEAR := 0.35


## Whether a spitter with `def` throws at prey `dist` away.
static func spit_reaches(def: Dictionary, dist: float) -> bool:
	return def.has("spit") and dist <= float(def.spit.range)


## How long a glob from `from` takes to land at `to` (s).
static func glob_time(def: Dictionary, from: Vector3, to: Vector3) -> float:
	return maxf(0.25, from.distance_to(to) / float(def.spit.speed))


## Where a glob from `from` to `to` is at share `t` (0 … 1) of its flight: along the line, lifted in an
## arc.
static func glob_at(from: Vector3, to: Vector3, t: float) -> Vector3:
	return from.lerp(to, t) + Vector3.UP * from.distance_to(to) * SPIT_ARC * 4.0 * t * (1.0 - t)


## Whether a glob landing at `at` hits prey standing at `prey` (flat distance under its splash).
static func glob_hits(def: Dictionary, at: Vector3, prey: Vector3) -> bool:
	return Vector2(at.x - prey.x, at.z - prey.z).length() < float(def.spit.splash)


## Thieves: one smells a dropped pack this far off (m), and takes it once this near.
const THIEF_SCENT := 70.0
const THIEF_GRAB := 1.4


## What a thief carries off from a pack holding `items`: its biggest stack, whole ({} if empty). Ties go
## to the name first in order, so every copy of the world agrees.
static func steal(items: Dictionary) -> Dictionary:
	var best := ""
	for id: String in items:
		if int(items[id]) > 0 and (best == "" or int(items[id]) > int(items[best]) or (int(items[id]) == int(items[best]) and id < best)):
			best = id
	return {} if best == "" else {best: int(items[best])}


## Whether a creature goes back under the ground after a blow: a burrower does, but not one standing guard
## on a vault's metal floor (on_floor), where there is nothing to dig and, dived, it couldn't be hit.
static func dives(def: Dictionary, on_floor: bool) -> bool:
	return def.get("burrower", false) and not on_floor


## Which way (flat, unit) a pack member at `me` goes to circle `prey` at `radius`, turning the way `spin`
## says (1 anticlockwise seen from above, -1 clockwise): around, and in or out toward the ring.
static func circle_move(me: Vector3, prey: Vector3, radius: float, spin: float) -> Vector3:
	var out := Vector3(me.x - prey.x, 0.0, me.z - prey.z)
	var dist := out.length()
	if dist < 0.01:
		return Vector3.RIGHT
	out /= dist
	var around := Vector3(-out.z, 0.0, out.x) * spin
	return (around + out * clampf((radius - dist) / radius * 2.0, -1.0, 1.0)).normalized()


## v14 PT18: whether walls stand between a creature and its prey: prey inside a sealed room is out of reach
## of a creature outside it, so neither a strike through the wall nor a spitter's glob over the roof lands.
## A creature that got in with you still reaches you.
static func walled_off(prey_indoors: bool, foe_indoors: bool) -> bool:
	return prey_indoors and not foe_indoors


## Whether a strike reaches a target `to_target` away (flat) from a creature facing `forward`.
static func strike_lands(def: Dictionary, to_target: Vector3, forward: Vector3) -> bool:
	return to_target.length() < float(def.reach) * STRIKE_REACH and forward.dot(to_target.normalized()) > STRIKE_CONE


static func for_region(region: TerrainGen.Region, night: bool, body: String = "outhold") -> Array[String]:
	var out: Array[String] = []
	for kind: String in DEFS:
		var d: Dictionary = DEFS[kind]
		if d.get("body", "outhold") == body and (d.regions as Array).has(region) and (night or not d.night_only):
			out.append(kind)
	return out


## The kinds that guard a Holder vault on `body`: its walkers that fight hand to hand, by day or night
## (a vault is always dark); no bosses, flyers, burrowers, lurkers, spitters, thieves or grazers.
static func vault_guards(body: String) -> Array[String]:
	var out: Array[String] = []
	for kind: String in DEFS:
		var d: Dictionary = DEFS[kind]
		if d.get("body", "outhold") != body or (d.regions as Array).is_empty():
			continue
		if d.get("boss", false) or d.get("passive", false) or d.has("spit"):
			continue
		if ["flies", "burrower", "lurk", "thief"].any(func(f: String) -> bool: return d.get(f, false)):
			continue
		out.append(kind)
	return out


static func roll_drops(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var table: Dictionary = DEFS[kind].drops
	for item: String in table:
		var n := rng.randi_range(int(table[item][0]), int(table[item][1]))
		if n > 0:
			out[item] = n
	return out
