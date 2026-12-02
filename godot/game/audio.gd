## Outhold's sounds on the shared engine: VoidSynth's sounds are registered with SoundBank (made once,
## shared) and played as one-shots through an Sfx of its own (pooled, positional, limited per sound);
## footsteps are the engine's, by what's underfoot (setup_footing). The loops (wind, rain, a storm's howl,
## the thruster, the suit's breathing) stay here: the world sets their loudness and rate every frame,
## which Sfx doesn't do.
class_name Audio
extends Node

## How Outhold's one-shots carry: heard out to 80 m, full within 6, a few of each at once.
const PROFILE := {"range": 80.0, "unit": 6.0, "db": 0.0, "limit": 4}

var _loops := {}
var _sfx := Sfx.new()
## How many times each one-shot has played, so the checks can hear what the world did; footsteps count
## as "step".
var heard := {}

static var _registered := false

## v12 T3: a sound worth a caption played (see Access.CAPTIONS); the HUD shows it when captions are on.
signal captioned(text: String)
## Loops captioned and still loud (Access.loop_edge), so a steady storm captions once.
var _loud := {}


func _ready() -> void:
	AudioBuses.ensure()
	register()
	add_child(_sfx)
	for name: String in VoidSynth.LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = SoundBank.stream(name)
		p.bus = AudioBuses.SFX if name in ["thruster", "breath", "heartbeat"] else AudioBuses.AMBIENCE
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_loops[name] = p


## Every VoidSynth sound into SoundBank, and the one-shots' carry into Sfx. Once per run.
static func register() -> void:
	if _registered:
		return
	_registered = true
	for name: String in VoidSynth.NAMES:
		# VoidSynth renders one take of each, so the seed SoundBank passes goes unused.
		SoundBank.register(name, func(_seed: int) -> PackedFloat32Array: return VoidSynth.make(name), 1, name in VoidSynth.LOOPS)
		if not name in VoidSynth.LOOPS:
			Sfx.register(name, PROFILE)


## Every volume in the settings onto its bus: master, music, the world's sounds (effects and ambience
## together, the ambience kept its 6 dB under) and the interface.
static func apply_volumes(s: Dictionary) -> void:
	AudioBuses.ensure()
	AudioBuses.set_master_volume(float(s.get("volume", VoidSettings.DEFAULTS.volume)))
	AudioBuses.set_music_volume(float(s.get("music", VoidSettings.DEFAULTS.music)))
	var sfx := float(s.get("sfx", VoidSettings.DEFAULTS.sfx))
	for bus: StringName in [AudioBuses.SFX, AudioBuses.AMBIENCE, AudioBuses.UI]:
		var level := float(s.get("ui", VoidSettings.DEFAULTS.ui)) if bus == AudioBuses.UI else sfx
		var i := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(level, 0.0001)) - (6.0 if bus == AudioBuses.AMBIENCE else 0.0))
		AudioServer.set_bus_mute(i, level <= 0.0)


## `footing_at(point) -> &"dirt", &"rock", &"snow", &"metal" or &"water"`: what a foot at a point stands on.
func setup_footing(footing_at: Callable) -> void:
	_sfx.setup(footing_at)


## A sound at a place in the world, a little different in pitch each time.
func play(name: String, at: Vector3, volume_db: float = 0.0) -> void:
	heard[name] = int(heard.get(name, 0)) + 1
	_sfx.play(name, at, volume_db)
	var c := Access.caption(name)
	if c != "":
		captioned.emit(c)


## A footstep at `at` (the feet), sounding of whatever is underfoot.
func footstep(at: Vector3) -> void:
	heard["step"] = int(heard.get("step", 0)) + 1
	_sfx.step(at, 0.0)


## The sounds playing now, one entry per voice; read by checks.
func sounding() -> Array[StringName]:
	return _sfx.sounding()


## An interface sound, not placed in the world: menu ticks and confirmations.
func ui(name: String) -> void:
	heard[name] = int(heard.get(name, 0)) + 1
	_sfx.play_ui(name)


## Set a loop's loudness, 0 (silent) … 1.
func loop_level(name: String, level: float) -> void:
	var p: AudioStreamPlayer = _loops[name]
	if Access.LOOP_CAPTIONS.has(name):
		var edge := Access.loop_edge(name, level, bool(_loud.get(name, false)))
		_loud[name] = edge.on
		if edge.show:
			captioned.emit(Access.LOOP_CAPTIONS[name])
	# The Ambience bus already sits 6 dB down, so only the thruster takes the cut here.
	p.volume_db = linear_to_db(clampf(level, 0.0001, 1.0)) - (6.0 if p.bus == AudioBuses.SFX else 0.0)


## A loop's loudness now, 0 … 1.
func loop_now(name: String) -> float:
	var p: AudioStreamPlayer = _loops[name]
	return db_to_linear(p.volume_db + (6.0 if p.bus == AudioBuses.SFX else 0.0))


## Set how fast a loop plays (1 as made): the suit's breathing quickens with effort.
func loop_rate(name: String, rate: float) -> void:
	(_loops[name] as AudioStreamPlayer).pitch_scale = rate
