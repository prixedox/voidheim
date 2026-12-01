## v12 T2: cheap rules every new node in the world follows, set once as it enters the tree instead of in
## each of the dozens of places that make lights and particles. Point lights (base lamps, machine glows,
## creature eyes, wreck beacons, ship lamps) fade out with distance from the camera, by graphics quality,
## so a big base or a crowded factory doesn't light hundreds of omnis at once; particle emitters far from
## the camera stop being drawn. A light or emitter that already set its own fade or range keeps it.
class_name PerfTuning
extends Node

## quality -> [metres a point light starts fading, metres over which it fades out]
const LIGHT_FADE := {"low": [35.0, 10.0], "medium": [60.0, 15.0], "high": [100.0, 20.0]}
## quality -> metres past which particle emitters aren't drawn
const PARTICLE_RANGE := {"low": 90.0, "medium": 150.0, "high": 220.0}

var quality := "medium"


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


## Set the quality and apply it to everything already in the tree.
func set_quality(q: String) -> void:
	quality = q if LIGHT_FADE.has(q) else "medium"
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		_tune_light(n as Light3D, true)
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if n is GPUParticles3D or n is CPUParticles3D:
			_tune_particles(n as GeometryInstance3D, true)


func _on_node_added(n: Node) -> void:
	if n is Light3D:
		_tune_light(n as Light3D, false)
	elif n is GPUParticles3D or n is CPUParticles3D:
		_tune_particles(n as GeometryInstance3D, false)


func _tune_light(l: Light3D, again: bool) -> void:
	if l is DirectionalLight3D:
		return
	if l.distance_fade_enabled and not l.has_meta("perf_fade"):
		return
	if not again and l.has_meta("perf_fade"):
		return
	var f: Array = LIGHT_FADE[quality]
	l.distance_fade_enabled = true
	l.distance_fade_begin = f[0]
	l.distance_fade_length = f[1]
	l.distance_fade_shadow = f[0]
	l.set_meta("perf_fade", true)


func _tune_particles(p: GeometryInstance3D, again: bool) -> void:
	if p.visibility_range_end > 0.0 and not p.has_meta("perf_range"):
		return
	if not again and p.has_meta("perf_range"):
		return
	p.visibility_range_end = PARTICLE_RANGE[quality]
	p.set_meta("perf_range", true)


## Counts for the frame-time overlay: point lights in the tree and how many of them are lit and visible.
static func light_counts(root: Node) -> Vector2i:
	var all := 0
	var lit := 0
	for n in root.find_children("*", "Light3D", true, false):
		if n is DirectionalLight3D:
			continue
		all += 1
		if (n as Light3D).is_visible_in_tree() and (n as Light3D).light_energy > 0.01:
			lit += 1
	return Vector2i(all, lit)
