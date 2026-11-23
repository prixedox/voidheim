## Plays the synthesised sounds: one-shots placed in the world, and loops (wind, rain, a storm's howl, the
## thruster, the suit's breathing) whose loudness the world sets every frame.
class_name Audio
extends Node

var _streams := {}
var _loops := {}
## How many times each one-shot has played, so the checks can hear what the world did.
var heard := {}


func _ready() -> void:
	AudioBuses.ensure()
	for name: String in VoidSynth.LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = _stream(name)
		p.bus = AudioBuses.SFX if name in ["thruster", "breath"] else AudioBuses.AMBIENCE
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_loops[name] = p


## A sound at a place in the world, a little different in pitch each time.
func play(name: String, at: Vector3, volume_db: float = 0.0) -> void:
	heard[name] = int(heard.get(name, 0)) + 1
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


## An interface sound, not placed in the world: menu ticks and confirmations.
func ui(name: String) -> void:
	heard[name] = int(heard.get(name, 0)) + 1
	var p := AudioStreamPlayer.new()
	p.stream = _stream(name)
	p.bus = AudioBuses.SFX
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Set a loop's loudness, 0 (silent) … 1.
func loop_level(name: String, level: float) -> void:
	var p: AudioStreamPlayer = _loops[name]
	# The Ambience bus already sits 6 dB down, so only the thruster takes the cut here.
	p.volume_db = linear_to_db(clampf(level, 0.0001, 1.0)) - (6.0 if p.bus == AudioBuses.SFX else 0.0)


## A loop's loudness now, 0 … 1.
func loop_now(name: String) -> float:
	var p: AudioStreamPlayer = _loops[name]
	return db_to_linear(p.volume_db + (6.0 if p.bus == AudioBuses.SFX else 0.0))


## Set how fast a loop plays (1 as made): the suit's breathing quickens with effort.
func loop_rate(name: String, rate: float) -> void:
	(_loops[name] as AudioStreamPlayer).pitch_scale = rate


func _stream(name: String) -> AudioStreamWAV:
	if not _streams.has(name):
		_streams[name] = Synth.to_stream(VoidSynth.make(name), VoidSynth.LOOPS.has(name))
	return _streams[name]
