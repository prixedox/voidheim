## Outhold's own graphics switches for each of the engine's quality levels: how much grass and how far
## trees and grass reach, the terrain's close-up layers, floodlight shadows. The engine's GraphicsQuality
## sets the renderer's own (render scale, shadows, SSAO, SSIL) and says whether glow and volumetric fog are
## on. Low has to hold its frame rate on an Intel UHD 620. Pure.
class_name Scenery
extends RefCounted

## The levels by name, as the settings file and F2 show them, in Settings.Quality's order.
const NAMES := ["low", "medium", "high"]
const LEVELS := {
	Settings.Quality.LOW: {"grass": 0.45, "grass_radius": 45.0, "tree_radius": 110.0, "ground_detail": false, "light_shadows": false},
	Settings.Quality.MEDIUM: {"grass": 0.7, "grass_radius": 60.0, "tree_radius": 140.0, "ground_detail": true, "light_shadows": false},
	Settings.Quality.HIGH: {"grass": 1.0, "grass_radius": 75.0, "tree_radius": 170.0, "ground_detail": true, "light_shadows": true},
}


## The engine's level for the name `level` (one of NAMES).
static func quality(level: String) -> Settings.Quality:
	assert(NAMES.has(level), "no graphics level %s (have %s)" % [level, NAMES])
	return NAMES.find(level) as Settings.Quality


## Outhold's switches for the name `level`.
static func of(level: String) -> Dictionary:
	return LEVELS[quality(level)]


## The level after `level`, round to the first again.
static func next(level: String) -> String:
	return NAMES[(NAMES.find(level) + 1) % NAMES.size()]
