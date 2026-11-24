## Graphics presets. Low has to hold its frame rate on an Intel UHD 620; High is the full look. Pure.
class_name Quality
extends RefCounted

const ORDER := ["low", "medium", "high"]
## preset -> {scale (3D render scale), shadows, shadow_distance (m), grass (share of grass and shrubs),
## grass_radius (m), tree_radius (m), ssao (contact shadows), glow (bloom on lights and the sun),
## ssil (light bounced off nearby surfaces), soft_shadows (shadows blur with distance from what casts them),
## volumetric (fog that lights scatter in), ground_detail (the
## terrain's close-up layers), light_shadows (floodlights cast shadows: costly on the UHD 620)}
const PRESETS := {
	"low": {"scale": 0.7, "shadows": false, "shadow_distance": 0.0, "grass": 0.45, "grass_radius": 45.0, "tree_radius": 110.0, "ssao": false, "glow": false, "ssil": false, "soft_shadows": false, "volumetric": false, "ground_detail": false, "light_shadows": false},
	"medium": {"scale": 0.85, "shadows": true, "shadow_distance": 90.0, "grass": 0.7, "grass_radius": 60.0, "tree_radius": 140.0, "ssao": true, "glow": false, "ssil": false, "soft_shadows": false, "volumetric": false, "ground_detail": true, "light_shadows": false},
	"high": {"scale": 1.0, "shadows": true, "shadow_distance": 140.0, "grass": 1.0, "grass_radius": 75.0, "tree_radius": 170.0, "ssao": true, "glow": true, "ssil": true, "soft_shadows": true, "volumetric": true, "ground_detail": true, "light_shadows": true},
}


static func next(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]
