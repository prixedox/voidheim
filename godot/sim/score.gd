## Outhold's score, made from nothing like its sounds: every cue is written here as a key, a chord a bar
## and a few layers (a string-machine pad, a bass, an arpeggio, a plucked tune, drums), and rendered by the
## engine's Synth and MusicGen voices into a loop that repeats without a seam. Which cue fits the moment
## (`choose`) and how loud each world's ambient beds run (`ambience`) are decided here too. Pure.
class_name Score
extends RefCounted

## Scales as semitones above the root.
const AEOLIAN := [0, 2, 3, 5, 7, 8, 10]
const DORIAN := [0, 2, 3, 5, 7, 9, 10]
const PHRYGIAN := [0, 1, 3, 5, 7, 8, 10]
const LYDIAN := [0, 2, 4, 6, 7, 9, 11]
const MIXOLYDIAN := [0, 2, 4, 5, 7, 9, 10]
const IONIAN := [0, 2, 4, 5, 7, 9, 11]

## Every cue: tempo (bpm), root (MIDI), scale, prog (the chord's scale degree each bar, 0-based),
## pad {gain, cutoff, attack}, bass ("long", "pulse", "drone" or ""), arp {step (beats), pattern (degrees
## above the chord's root), octave, gain} or {}, tune {notes (a bar), octave, gain, damp} or {}, drums
## ("", "soft", "drive"), echo (seconds of the tune's echo, 0 for none), level (dB the player sets it at).
const CUES := {
	# The title: slow D dorian, the pod's crash still ringing.
	"title": {"tempo": 70.0, "root": 50, "scale": DORIAN, "prog": [0, 6, 3, 4, 0, 5, 3, 4],
		"pad": {"gain": 0.6, "cutoff": 1100.0, "attack": 1.2}, "bass": "long", "arp": {},
		"tune": {"notes": 3, "octave": 2, "gain": 0.4, "damp": 0.9985}, "drums": "", "echo": 0.6, "level": -7.0},
	# Outhold before it breathes: a thin A minor, wide and lonely.
	"explore_outhold": {"tempo": 60.0, "root": 45, "scale": AEOLIAN, "prog": [0, 0, 5, 5, 3, 3, 4, 4],
		"pad": {"gain": 0.5, "cutoff": 900.0, "attack": 2.5}, "bass": "drone", "arp": {},
		"tune": {"notes": 2, "octave": 2, "gain": 0.3, "damp": 0.999}, "drums": "", "echo": 0.75, "level": -12.0},
	# Outhold breathing: the same land in A major, with a walking arpeggio.
	"explore_alive": {"tempo": 75.0, "root": 45, "scale": IONIAN, "prog": [0, 4, 5, 3, 0, 4, 3, 4],
		"pad": {"gain": 0.5, "cutoff": 1400.0, "attack": 1.2}, "bass": "long",
		"arp": {"step": 0.5, "pattern": [0, 2, 4, 7, 4, 2, 0, 4], "octave": 1, "gain": 0.16},
		"tune": {"notes": 3, "octave": 2, "gain": 0.32, "damp": 0.9985}, "drums": "", "echo": 0.4, "level": -12.0},
	# Cinder: E phrygian, low and heavy, a slow pulse like magma.
	"explore_cinder": {"tempo": 56.0, "root": 40, "scale": PHRYGIAN, "prog": [0, 1, 0, 1, 0, 6, 5, 1],
		"pad": {"gain": 0.6, "cutoff": 650.0, "attack": 2.0}, "bass": "pulse", "arp": {},
		"tune": {"notes": 1, "octave": 1, "gain": 0.28, "damp": 0.998}, "drums": "", "echo": 0.9, "level": -12.0},
	# Rime: C lydian, bright and glassy, bells high over a cold pad.
	"explore_rime": {"tempo": 54.0, "root": 48, "scale": LYDIAN, "prog": [0, 1, 0, 1, 4, 3, 1, 0],
		"pad": {"gain": 0.45, "cutoff": 1800.0, "attack": 3.0}, "bass": "",
		"arp": {"step": 1.0, "pattern": [7, 9, 11, 14], "octave": 1, "gain": 0.14},
		"tune": {"notes": 2, "octave": 3, "gain": 0.25, "damp": 0.9992}, "drums": "", "echo": 1.1, "level": -12.0},
	# Verdance: G mixolydian, busy and green, plucked sixteenths.
	"explore_verdance": {"tempo": 88.0, "root": 43, "scale": MIXOLYDIAN, "prog": [0, 6, 3, 0, 0, 6, 4, 3],
		"pad": {"gain": 0.4, "cutoff": 1500.0, "attack": 0.8}, "bass": "long",
		"arp": {"step": 0.25, "pattern": [0, 4, 7, 9, 7, 4, 2, 4], "octave": 1, "gain": 0.12},
		"tune": {"notes": 4, "octave": 2, "gain": 0.3, "damp": 0.997}, "drums": "soft", "echo": 0.3, "level": -12.0},
	# The Belt: B flat minor, almost nothing: a hum and a far echo.
	"explore_belt": {"tempo": 48.0, "root": 46, "scale": AEOLIAN, "prog": [0, 0, 3, 3, 5, 5, 6, 6],
		"pad": {"gain": 0.55, "cutoff": 700.0, "attack": 4.0}, "bass": "drone", "arp": {},
		"tune": {"notes": 1, "octave": 2, "gain": 0.22, "damp": 0.9995}, "drums": "", "echo": 1.4, "level": -13.0},
	# Home: inside a sealed room or the pod, F major and warm.
	"home": {"tempo": 66.0, "root": 41, "scale": IONIAN, "prog": [0, 5, 3, 4, 0, 5, 1, 4],
		"pad": {"gain": 0.55, "cutoff": 1200.0, "attack": 1.0}, "bass": "long", "arp": {},
		"tune": {"notes": 3, "octave": 2, "gain": 0.34, "damp": 0.9985}, "drums": "", "echo": 0.5, "level": -11.0},
	# A fight: D minor, driven eighths and drums; laid over the world's cue by how close the danger is.
	"combat": {"tempo": 120.0, "root": 38, "scale": AEOLIAN, "prog": [0, 0, 5, 6, 0, 0, 3, 4],
		"pad": {"gain": 0.25, "cutoff": 700.0, "attack": 0.3}, "bass": "pulse",
		"arp": {"step": 0.5, "pattern": [0, 7, 3, 7, 0, 7, 5, 7], "octave": 2, "gain": 0.1},
		"tune": {}, "drums": "drive", "echo": 0.0, "level": -10.0},
	# A boss: C minor, faster and harder, with a brass-like stab each bar.
	"boss": {"tempo": 132.0, "root": 36, "scale": PHRYGIAN, "prog": [0, 1, 0, 1, 5, 6, 5, 1],
		"pad": {"gain": 0.5, "cutoff": 900.0, "attack": 0.1}, "bass": "pulse",
		"arp": {"step": 0.25, "pattern": [0, 3, 7, 3, 12, 7, 3, 7], "octave": 2, "gain": 0.09},
		"tune": {"notes": 2, "octave": 2, "gain": 0.3, "damp": 0.997}, "drums": "drive", "echo": 0.0, "level": -8.0},
	# The ending: D major, slow, everything swelling.
	"ending": {"tempo": 62.0, "root": 50, "scale": IONIAN, "prog": [0, 4, 5, 3, 0, 4, 3, 0],
		"pad": {"gain": 0.65, "cutoff": 1600.0, "attack": 1.5}, "bass": "long",
		"arp": {"step": 0.5, "pattern": [0, 4, 7, 11, 14, 11, 7, 4], "octave": 1, "gain": 0.12},
		"tune": {"notes": 3, "octave": 2, "gain": 0.4, "damp": 0.999}, "drums": "", "echo": 0.6, "level": -6.0},
}
const BARS := 8
const SEED := 2026
## How close a fighting creature must be before the combat layer comes in, and where it is full.
const THREAT_FAR := 36.0
const THREAT_NEAR := 8.0
## Each world's own ambient bed (VoidSynth loops), as loud as it runs by day / by night.
const BEDS := {
	"outhold": {},
	"cinder": {"lava": [0.7, 0.8]},
	"rime": {"ice": [0.55, 0.7]},
	"verdance": {"jungle": [0.7, 0.4]},
	"shard_belt": {"void": [0.6, 0.6]},
	"ring_station": {"void": [0.4, 0.4]},
}
const AMBIENT_LOOPS := ["lava", "ice", "jungle", "void", "birds"]


## The cue that fits now and how loud the combat layer runs, 0 … 1. `s`: {title, ending, body, alive,
## boss, home, threat}: on the title screen; the ending playing; the world's body id; Outhold breathing;
## a boss awake and fighting near; inside a sealed room or the pod; the nearest fight's threat, 0 … 1.
static func choose(s: Dictionary) -> Dictionary:
	if s.get("title", false):
		return {"cue": "title", "combat": 0.0}
	if s.get("ending", false):
		return {"cue": "ending", "combat": 0.0}
	if s.get("boss", false):
		return {"cue": "boss", "combat": 0.0}
	var threat := clampf(float(s.get("threat", 0.0)), 0.0, 1.0)
	if s.get("home", false):
		return {"cue": "home", "combat": threat * 0.5}
	var body := String(s.get("body", "outhold"))
	var cue := "explore_outhold"
	match body:
		"outhold":
			cue = "explore_alive" if s.get("alive", false) else "explore_outhold"
		"cinder", "rime", "verdance":
			cue = "explore_" + body
		"shard_belt", "ring_station":
			cue = "explore_belt"
	return {"cue": cue, "combat": threat}


## How threatening a fighting creature `distance` metres away is, 0 (out of reach) … 1 (on you).
static func threat(distance: float) -> float:
	return clampf((THREAT_FAR - distance) / (THREAT_FAR - THREAT_NEAR), 0.0, 1.0)


## Every ambient bed's level for a body: its own bed by `daylight` (0 night … 1 day), and on a living
## world (`life` 0 … 1, the terraform's progress to life) birdsong by day. Beds not listed are 0.
static func ambience(body: String, daylight: float, life: float) -> Dictionary:
	var out := {}
	for loop: String in AMBIENT_LOOPS:
		out[loop] = 0.0
	var beds: Dictionary = BEDS.get(body, {})
	for loop: String in beds:
		out[loop] = lerpf(float(beds[loop][1]), float(beds[loop][0]), clampf(daylight, 0.0, 1.0))
	out["birds"] = clampf(life, 0.0, 1.0) * clampf(daylight * 1.5 - 0.3, 0.0, 1.0) * 0.6
	return out


static func beat_frames(cue: String) -> int:
	return int(Synth.RATE * 60.0 / float(CUES[cue].tempo))


## Samples in one pass of a cue's loop.
static func length(cue: String) -> int:
	return beat_frames(cue) * 4 * BARS


## The MIDI note of scale degree `d` (0-based, any octave) in a cue.
static func note(cue: String, d: int) -> int:
	var def: Dictionary = CUES[cue]
	var scale: Array = def.scale
	var octave := floori(float(d) / scale.size())
	return int(def.root) + int(scale[posmod(d, scale.size())]) + 12 * octave


## The chord on degree `d`: root, third and fifth of the scale, a seventh above for colour.
static func chord(cue: String, d: int) -> Array:
	return [note(cue, d), note(cue, d + 2), note(cue, d + 4), note(cue, d + 6)]


## v14 A2: a cue played from a recording (CC0 music cut into a seamless loop by tools/music.sh, credits in
## godot/audio/LICENSES.md) when its file is there; a cue without one is still rendered by make().
const RECORDINGS := "res://audio/music/%s.ogg"


## The recording of `cue` ("" when it has none and is rendered).
static func recording(cue: String) -> String:
	var path := RECORDINGS % cue
	return path if CUES.has(cue) and ResourceLoader.exists(path) else ""


## A cue rendered: mono samples in -1 … 1 at Synth.RATE, a loop that repeats without a seam. Slow (a few
## seconds): the game renders each once, off the main thread.
static func make(cue: String) -> PackedFloat32Array:
	if not CUES.has(cue):
		push_error("Score.make: no cue '%s'" % cue)
		return PackedFloat32Array()
	var def: Dictionary = CUES[cue]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + hash(cue)
	var beat := beat_frames(cue)
	var beat_s := float(beat) / Synth.RATE
	var out := PackedFloat32Array()
	out.resize(length(cue))
	var made := {}
	var prog: Array = def.prog
	for bar in BARS:
		var d: int = prog[bar % prog.size()]
		var start := bar * beat * 4
		# The pad: the chord an octave up, held over the bar and ringing into the next.
		var pad: Dictionary = def.pad
		var voicing := (chord(cue, d) as Array).map(func(m: int) -> int: return m + 12)
		var pkey := "pad%s" % [voicing]
		if not made.has(pkey):
			made[pkey] = MusicGen._pad(voicing, beat_s * 4.0 + 1.0, float(pad.attack), 1.0, float(pad.cutoff))
		MusicGen._wrap_add(out, made[pkey], float(pad.gain), start)
		_bass(out, def, cue, d, start, beat, beat_s, made)
		_arp(out, def, cue, d, start, beat, beat_s, made, rng)
		_tune(out, def, cue, d, start, beat, beat_s, made, rng)
		_drums(out, def, bar, start, beat, made, rng)
	return Synth.normalize(out, 0.8)


static func _bass(out: PackedFloat32Array, def: Dictionary, cue: String, d: int, start: int, beat: int, beat_s: float, made: Dictionary) -> void:
	var root := note(cue, d) - 12
	match String(def.bass):
		"long":
			for half in 2:
				var m := root + (7 if half == 1 else 0)
				if not made.has("bass%d" % m):
					made["bass%d" % m] = MusicGen._bass(MusicGen.hz(m), beat_s * 2.2, 0.9)
				MusicGen._wrap_add(out, made["bass%d" % m], 0.35, start + half * 2 * beat)
		"pulse":
			if not made.has("pulse%d" % root):
				made["pulse%d" % root] = MusicGen._pulse(MusicGen.hz(root), beat_s * 0.5)
			for e in 8:
				MusicGen._wrap_add(out, made["pulse%d" % root], 0.45 if e % 2 == 0 else 0.3, start + e * beat / 2)
		"drone":
			if not made.has("drone%d" % root):
				made["drone%d" % root] = MusicGen._pad([root, root + 7], beat_s * 4.0 + 1.0, 1.0, 1.0, 400.0)
			MusicGen._wrap_add(out, made["drone%d" % root], 0.4, start)


static func _arp(out: PackedFloat32Array, def: Dictionary, cue: String, d: int, start: int, beat: int, beat_s: float, made: Dictionary, rng: RandomNumberGenerator) -> void:
	var arp: Dictionary = def.arp
	if arp.is_empty():
		return
	var pattern: Array = arp.pattern
	var steps := int(4.0 / float(arp.step))
	for i in steps:
		var m := note(cue, d + int(pattern[i % pattern.size()])) + 12 * int(arp.octave)
		var key := "arp%d" % m
		if not made.has(key):
			made[key] = MusicGen._pluck(MusicGen.hz(m), beat_s * 1.5, 0.996, rng)
		MusicGen._wrap_add(out, made[key], float(arp.gain) * (1.0 if i % 4 == 0 else 0.75), start + int(i * float(arp.step) * beat))


## The tune: a few plucked notes a bar on the chord's tones (now and then a step between), at seeded
## places on the eighth grid, echoing.
static func _tune(out: PackedFloat32Array, def: Dictionary, cue: String, d: int, start: int, beat: int, beat_s: float, made: Dictionary, rng: RandomNumberGenerator) -> void:
	var tune: Dictionary = def.tune
	if tune.is_empty():
		return
	var slots := []
	for i in int(tune.notes):
		var at := rng.randi_range(0, 7)
		if not slots.has(at):
			slots.append(at)
	for at: int in slots:
		var step: int = [0, 2, 4, 7][rng.randi_range(0, 3)] + (1 if rng.randf() < 0.2 else 0)
		var m := note(cue, d + step) + 12 * int(tune.octave)
		var key := "tune%d" % m
		if not made.has(key):
			var pluck := MusicGen._pluck(MusicGen.hz(m), 3.0, float(tune.damp), rng)
			made[key] = Synth.echo(pluck, float(def.echo), 0.4, 0.35) if float(def.echo) > 0.0 else pluck
		MusicGen._wrap_add(out, made[key], float(tune.gain), start + at * beat / 2)


static func _drums(out: PackedFloat32Array, def: Dictionary, bar: int, start: int, beat: int, made: Dictionary, rng: RandomNumberGenerator) -> void:
	if String(def.drums) == "":
		return
	if not made.has("kick"):
		made["kick"] = MusicGen._kick(rng)
		made["hat"] = Synth.envelope(Synth.highpass(Synth.noise(0.07, rng), 5500.0), 0.0005, 0.02)
		made["snare"] = Synth.mix(Synth.envelope(Synth.bandpass(Synth.noise(0.25, rng), 800.0, 1800.0, 6000.0, 1.0), 0.001, 0.09), Synth.envelope(Synth.sine(Synth.glide(0.2, 220.0, 160.0, 0.05)), 0.001, 0.06), 0.5)
	var eighth := beat / 2
	if String(def.drums) == "soft":
		MusicGen._wrap_add(out, made.kick, 0.4, start)
		MusicGen._wrap_add(out, made.kick, 0.3, start + beat * 2 + eighth)
		for e in 8:
			if e % 2 == 1:
				MusicGen._wrap_add(out, made.hat, 0.08, start + e * eighth)
		return
	# Drive: four on the floor, a snare on two and four, sixteenth hats, a fill every fourth bar.
	for b in 4:
		MusicGen._wrap_add(out, made.kick, 0.75, start + b * beat)
		if b % 2 == 1:
			MusicGen._wrap_add(out, made.snare, 0.45, start + b * beat)
	for s in 16:
		MusicGen._wrap_add(out, made.hat, 0.12 if s % 4 == 2 else 0.06, start + s * beat / 4)
	if bar % 4 == 3:
		for s in 4:
			MusicGen._wrap_add(out, made.snare, 0.25 + 0.08 * s, start + 3 * beat + s * beat / 4)
