## Plays the synthesised sounds: one-shots placed in the world, and three loops (wind, rain, thruster)
## whose loudness the world sets every frame.
class_name Audio
extends Node

var _streams := {}
var _loops := {}


func _ready() -> void:
	for name: String in VoidSynth.LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = _stream(name)
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_loops[name] = p


## A sound at a place in the world, a little different in pitch each time.
func play(name: String, at: Vector3, volume_db: float = 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(name)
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
	p.volume_db = linear_to_db(clampf(level, 0.0001, 1.0)) - 6.0


func _stream(name: String) -> AudioStreamWAV:
	if _streams.has(name):
		return _streams[name]
	var samples := VoidSynth.make(name)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(samples[i] * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = VoidSynth.RATE
	s.stereo = false
	s.data = bytes
	if VoidSynth.LOOPS.has(name):
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = samples.size()
	_streams[name] = s
	return s
