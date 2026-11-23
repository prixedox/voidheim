## Plays the synthesised sounds: one-shots placed in the world, and three loops (wind, rain, thruster)
## whose loudness the world sets every frame.
class_name Audio
extends Node

var _streams := {}
var _loops := {}


func _ready() -> void:
	AudioBuses.ensure()
	for name: String in VoidSynth.LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = _stream(name)
		p.bus = AudioBuses.SFX if name == "thruster" else AudioBuses.AMBIENCE
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_loops[name] = p


## A sound at a place in the world, a little different in pitch each time.
func play(name: String, at: Vector3, volume_db: float = 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(name)
	p.bus = AudioBuses.SFX
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.9, 1.1)
	p.unit_size = 6.0
	p.max_distance = 80.0
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


## Set a loop's loudness, 0 (silent) … 1.
func loop_level(name: String, level: float) -> void:
	var p: AudioStreamPlayer = _loops[name]
	# The Ambience bus already sits 6 dB down, so only the thruster takes the cut here.
	p.volume_db = linear_to_db(clampf(level, 0.0001, 1.0)) - (6.0 if p.bus == AudioBuses.SFX else 0.0)


func _stream(name: String) -> AudioStreamWAV:
	if not _streams.has(name):
		_streams[name] = Synth.to_stream(VoidSynth.make(name), VoidSynth.LOOPS.has(name))
	return _streams[name]
