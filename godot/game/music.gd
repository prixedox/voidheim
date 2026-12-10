## Outhold's score on the Music bus (see Score): the world's cue cross-faded on two players as the moment
## changes, and the combat cue on a third, its loudness following the nearest fight. Each cue is rendered
## once per run, off the main thread, the first time it is wanted; until then the cue is silent. Headless
## runs (tests, checks) render and play nothing.
class_name OutholdMusic
extends Node

const CROSSFADE_S := 3.0
## How fast the combat layer follows the fight: quick in, slow out.
const COMBAT_IN_S := 1.0
const COMBAT_OUT_S := 4.0

## Rendered cues by name, shared by every OutholdMusic in the run; tasks still rendering by name.
static var _streams := {}
static var _tasks := {}
static var _samples := {}
static var _lock := Mutex.new()

var _players: Array[AudioStreamPlayer] = []
var _cues: Array[String] = ["", ""]
var _gains: Array[float] = [0.0, 0.0]
var _front := 0
var _combat := AudioStreamPlayer.new()
var _combat_gain := 0.0
var _combat_want := 0.0
var _held := ""
var _held_for := 0.0
var _silent := false


func _init() -> void:
	name = "OutholdMusic"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = AudioBuses.MUSIC
		add_child(p)
		_players.append(p)
	_combat.bus = AudioBuses.MUSIC
	add_child(_combat)


## What should play now: a Score.choose result {cue, combat}. A held cue (`hold`) wins while it lasts.
func want(choice: Dictionary) -> void:
	var cue: String = _held if _held != "" else String(choice.get("cue", ""))
	_combat_want = 0.0 if _held != "" else clampf(float(choice.get("combat", 0.0)), 0.0, 1.0)
	_play(cue)


## Plays `cue` for `seconds` whatever the moment asks (the ending over its epilogue).
func hold(cue: String, seconds: float) -> void:
	_held = cue
	_held_for = seconds
	_play(cue)


## The cue playing or fading in now.
func current() -> String:
	return _cues[_front]


func _play(cue: String) -> void:
	if _silent or cue == _cues[_front]:
		return
	_front = 1 - _front
	_cues[_front] = cue
	_gains[_front] = 0.0
	_players[_front].stop()


func _process(delta: float) -> void:
	if _silent:
		return
	if _held != "":
		_held_for -= delta
		if _held_for <= 0.0:
			_held = ""
	for i in 2:
		var p := _players[i]
		var want_gain := 1.0 if i == _front and _cues[i] != "" else 0.0
		_gains[i] = move_toward(_gains[i], want_gain, delta / CROSSFADE_S)
		if _cues[i] == "":
			p.stop()
			continue
		if not p.playing and (_gains[i] > 0.0 or want_gain > 0.0):
			var s := _stream(_cues[i])
			if s == null:
				continue
			p.stream = s
			p.play()
		if _gains[i] <= 0.0 and want_gain == 0.0:
			p.stop()
		else:
			# The world's cue steps back under a fight.
			var under := 1.0 - 0.6 * _combat_gain
			Audio.set_db(p, float(Score.CUES[_cues[i]].level) + linear_to_db(maxf(_gains[i] * under, 0.0001)))
	_combat_gain = move_toward(_combat_gain, _combat_want, delta / (COMBAT_IN_S if _combat_want > _combat_gain else COMBAT_OUT_S))
	if _combat_gain > 0.0:
		if not _combat.playing:
			var s := _stream("combat")
			if s != null:
				_combat.stream = s
				_combat.play()
		Audio.set_db(_combat, float(Score.CUES.combat.level) + linear_to_db(maxf(_combat_gain, 0.0001)))
	elif _combat.playing:
		_combat.stop()


## The cue's stream once rendered; null while it renders (the render starts on first asking).
static func _stream(cue: String) -> AudioStream:
	if _streams.has(cue):
		return _streams[cue]
	# v14 A2: a recorded cue needs no render.
	var rec := Score.recording(cue)
	if rec != "":
		var ogg := load(rec) as AudioStreamOggVorbis
		ogg.loop = true
		_streams[cue] = ogg
		return ogg
	if not _tasks.has(cue):
		_tasks[cue] = WorkerThreadPool.add_task(_render.bind(cue), false, "score " + cue)
		return null
	if not WorkerThreadPool.is_task_completed(_tasks[cue]):
		return null
	WorkerThreadPool.wait_for_task_completion(_tasks[cue])
	_lock.lock()
	var samples: PackedFloat32Array = _samples.get(cue, PackedFloat32Array())
	_samples.erase(cue)
	_lock.unlock()
	_streams[cue] = Synth.to_stream(samples, true)
	return _streams[cue]


static func _render(cue: String) -> void:
	var samples := Score.make(cue)
	_lock.lock()
	_samples[cue] = samples
	_lock.unlock()


## Starts rendering every cue in the background, so later changes of mood come in at once.
static func warm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for cue: String in Score.CUES:
		if Score.recording(cue) == "":
			_stream(cue)
