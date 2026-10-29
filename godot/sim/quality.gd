## Graphics presets. Low has to hold its frame rate on an Intel UHD 620; High is the full look. Pure.
class_name Quality
extends RefCounted

const ORDER := ["low", "medium", "high"]
## preset -> {scale (3D render scale), shadows, shadow_distance (m), grass (share of grass and shrubs),
## grass_radius (m), tree_radius (m)}
const PRESETS := {
	"low": {"scale": 0.7, "shadows": false, "shadow_distance": 0.0, "grass": 0.45, "grass_radius": 45.0, "tree_radius": 110.0},
	"medium": {"scale": 0.85, "shadows": true, "shadow_distance": 90.0, "grass": 0.7, "grass_radius": 60.0, "tree_radius": 140.0},
	"high": {"scale": 1.0, "shadows": true, "shadow_distance": 140.0, "grass": 1.0, "grass_radius": 75.0, "tree_radius": 170.0},
}


static func next(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]


## A preset name read from the settings file: anything unknown is an error, reported, not guessed.
static func parse(text: String) -> Dictionary:
	var name := text.strip_edges()
	if PRESETS.has(name):
		return {"quality": name, "error": ""}
	return {"quality": "medium", "error": "unknown graphics quality '%s' in settings; using medium" % name}
