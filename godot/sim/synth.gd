## Sound, made from nothing: every effect is synthesised from noise, tones and envelopes, so the game's
## sound is its own. Returns mono samples in -1 … 1 at RATE. Pure (seeded noise, so the same every run).
class_name VoidSynth
extends RefCounted

const RATE := 22050


## Each effect by name: [seconds, function(t, i, rng) -> sample].
static func make(name: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	match name:
		"crickets":
			# A living world's night insects: the engine's cricket bed.
			return SoundGen.make(&"crickets", 0)
		"frogs":
			return _frogs(rng)
		"war_drums":
			# A boss fight's drums: low thumps in a driving pattern, 4 s that loop (game/creatures/boss_brain.gd).
			return _render(4.0, VoidSynth._drums, rng, 0.4)
		"boss_roar":
			# A boss turning to its next phase: a long ragged roar falling in pitch.
			return _render(1.8, func(t: float, n: float) -> float: return (n * 0.7 + sin(TAU * (95.0 - t * 30.0) * t) * 0.5 + sin(TAU * (142.0 - t * 45.0) * t) * 0.3) * _env(t, 0.15, 1.8) * (0.75 + 0.25 * sin(t * 37.0)), rng, 0.85)
		"swing":
			return _render(0.28, func(t: float, n: float) -> float: return n * _env(t, 0.03, 0.25) * 0.5 * (0.4 + 0.6 * sin(t * 18.0)), rng, 0.6)
		"hit_rock":
			return _render(0.22, func(t: float, n: float) -> float: return (n * 0.7 + sin(TAU * 160.0 * t) * 0.5) * _env(t, 0.002, 0.2), rng, 0.0)
		"break_rock":
			return _render(0.6, func(t: float, n: float) -> float: return (n * 0.8 + sin(TAU * (90.0 - t * 60.0) * t) * 0.5) * _env(t, 0.005, 0.55), rng, 0.3)
		"hit_flesh":
			return _render(0.2, func(t: float, n: float) -> float: return (sin(TAU * (120.0 - t * 200.0) * t) * 0.8 + n * 0.3) * _env(t, 0.003, 0.18), rng, 0.5)
		"hurt":
			return _render(0.35, func(t: float, n: float) -> float: return (sin(TAU * (220.0 - t * 180.0) * t) * 0.6 + n * 0.2) * _env(t, 0.01, 0.3), rng, 0.4)
		"hiss":
			return _render(0.5, func(t: float, n: float) -> float: return n * _env(t, 0.08, 0.4) * 0.6, rng, -0.4)
		"click":
			return _render(0.05, func(t: float, n: float) -> float: return sin(TAU * 1200.0 * t) * _env(t, 0.001, 0.04) * 0.4, rng, 0.0)
		"hit_plate":
			# A blow glancing off armour plates: a sharp metallic clang with a ringing tail.
			return _render(0.45, func(t: float, n: float) -> float: return (sin(TAU * 820.0 * t) * 0.5 + sin(TAU * 1370.0 * t) * 0.35 + n * 0.4 * _env(t, 0.001, 0.03)) * _env(t, 0.001, 0.4), rng, 0.0)
		"kill":
			# A creature going down: a deep body thump.
			return _render(0.5, func(t: float, n: float) -> float: return (sin(TAU * (75.0 - t * 50.0) * t) * 0.9 + n * 0.25) * _env(t, 0.004, 0.45), rng, 0.5)
		"ui_tick":
			# A menu item under the pointer: a soft, short blip.
			return _render(0.04, func(t: float, _n: float) -> float: return sin(TAU * 1850.0 * t) * _env(t, 0.001, 0.035) * 0.22, rng, 0.0)
		"ui_select":
			# A choice made: two quick rising tones, like the suit acknowledging.
			return _render(0.16, func(t: float, _n: float) -> float: return sin(TAU * (880.0 if t < 0.06 else 1320.0) * t) * _env(fmod(t, 0.06) if t < 0.12 else 0.0, 0.002, 0.05) * 0.3 * (1.0 if t < 0.12 else 0.0), rng, 0.0)
		"chime":
			# Two rising bell notes: a goal reached.
			return _render(1.2, func(t: float, _n: float) -> float: return (sin(TAU * 660.0 * t) * _env(t, 0.005, 0.6) + sin(TAU * 990.0 * t) * _env(maxf(0.0, t - 0.18), 0.005, 0.9) * (1.0 if t > 0.18 else 0.0)) * 0.35, rng, 0.0)
		"clunk":
			# A heavy latch closing: a low thud with a short metal ring.
			return _render(0.5, func(t: float, n: float) -> float: return (sin(TAU * 70.0 * t) * 0.8 + sin(TAU * 420.0 * t) * 0.25 + n * 0.3) * _env(t, 0.002, 0.4), rng, 0.3)
		"splash":
			return _render(0.6, func(t: float, n: float) -> float: return n * _env(t, 0.01, 0.5) * (0.7 + 0.3 * sin(t * 40.0)), rng, 0.55)
		"eat":
			# Three quick bites.
			return _render(0.5, func(t: float, n: float) -> float: return n * _env(fmod(t, 0.16), 0.004, 0.08) * 0.6 * (1.0 if t < 0.44 else 0.0), rng, 0.35)
		"alarm":
			# The suit's warning: a short square-ish beep that cuts through wind and combat.
			return _render(0.14, func(t: float, _n: float) -> float: return signf(sin(TAU * 880.0 * t)) * 0.35 * _env(t, 0.004, 0.12), rng, 0.0)
		"boost":
			# The suit's thrusters: a short roar of noise falling in pitch.
			return _render(0.45, func(t: float, n: float) -> float: return (n * 0.8 + sin(TAU * (140.0 - t * 160.0) * t) * 0.3) * _env(t, 0.01, 0.42), rng, 0.55)
		"charge":
			# A wound-up strike: the suit's arm servos whining up to a click.
			return _render(0.35, func(t: float, n: float) -> float: return (sin(TAU * (300.0 + t * 1400.0) * t) * 0.25 + n * 0.1) * _env(t, 0.02, 0.3) + sin(TAU * 1500.0 * t) * _env(maxf(0.0, t - 0.3), 0.001, 0.04) * (0.35 if t > 0.3 else 0.0), rng, 0.2)
		"impact":
			# A meteor striking: a deep boom and a long rumble of falling grit.
			return _render(1.4, func(t: float, n: float) -> float: return (sin(TAU * (60.0 - t * 25.0) * t) * 0.9 + n * 0.7) * _env(t, 0.003, 1.3), rng, 0.6)
		"thunder":
			# A bolt: a sharp crack, then a long rolling rumble.
			return _render(2.2, func(t: float, n: float) -> float: return n * (0.9 * _env(t, 0.001, 0.12) + 0.6 * _env(maxf(0.0, t - 0.08), 0.15, 2.0) * (0.6 + 0.4 * sin(t * 9.0))), rng, 0.75)
		"launch":
			return _render(3.0, func(t: float, n: float) -> float: return (n * 0.8 + sin(TAU * 55.0 * t) * 0.3) * _env(t, 0.4, 2.6), rng, 0.8)
		"thruster":
			return _render(1.0, func(_t: float, n: float) -> float: return n * 0.5, rng, 0.85)
		"wind":
			return _render(4.0, func(t: float, n: float) -> float: return n * (0.6 + 0.4 * sin(TAU * t / 4.0)), rng, 0.97)
		"rain":
			return _render(2.0, func(_t: float, n: float) -> float: return n * 0.45, rng, 0.2)
		"breath":
			# One slow breath through the suit's mic: a soft draw in, a longer sigh out. The world speeds it
			# up with effort by playing it faster.
			return _render(2.4, func(t: float, n: float) -> float: return n * (0.35 * _swell(t, 0.0, 0.9) + 0.5 * _swell(t, 1.0, 2.2)), rng, 0.55)
		"heartbeat":
			# v13 W1: a heart heard through the suit at low air: a low lub-dub once a second, the world
			# playing it faster as the air runs out.
			return _render(1.0, func(t: float, _n: float) -> float: return sin(TAU * 52.0 * t) * (0.9 * _env(t, 0.01, 0.12) + 0.6 * _env(maxf(t - 0.22, 0.0), 0.01, 0.12) * (1.0 if t > 0.22 else 0.0)), rng, 0.0)
		"edge":
			# v13 W4: the helmet's chime on stepping out of the air: two soft pings, falling.
			return _render(0.7, func(t: float, _n: float) -> float: return sin(TAU * 880.0 * t) * _env(t, 0.005, 0.3) * 0.35 + sin(TAU * 659.3 * t) * _env(maxf(t - 0.18, 0.0), 0.005, 0.45) * (0.4 if t > 0.18 else 0.0), rng, 0.0)
		"bloom":
			# v13 W2: air reaching out from a relay that comes alive: a soft A major chord that swells in and
			# rings away, with a breath of noise under it.
			return _render(2.4, func(t: float, n: float) -> float: return (sin(TAU * 220.0 * t) * 0.35 + sin(TAU * 277.2 * t) * 0.25 + sin(TAU * 329.6 * t) * 0.25 + sin(TAU * 440.0 * t) * 0.1 + n * 0.15) * _env(t, 0.35, 2.4), rng, 0.7)
		"flood":
			# v14 Y2: the finale's flood of colour running out to the horizon (Breath.FLOOD_SECONDS): the
			# bloom's A major chord, an added ninth and the octave coming in, gliding a little upward and
			# swelling with a rush of air as the flood spreads, loudest as it reaches the horizon, then
			# ringing away.
			return _render(Breath.FLOOD_SECONDS + 2.0, VoidSynth._flood, rng, 0.8)
		"exhale":
			# v13 W1: the long breath out on coming back into air: a soft rush that falls away.
			return _render(1.8, func(t: float, n: float) -> float: return n * _swell(t, 0.05, 1.75) * (1.0 - t / 2.2) * 0.7, rng, 0.6)
		"storm":
			# A dust storm's howl: a low roar that gusts, and a thin whistle riding over it.
			return _render(4.0, func(t: float, n: float) -> float: return n * (0.55 + 0.45 * sin(TAU * t / 4.0) * sin(TAU * t / 2.0)) + 0.08 * sin(TAU * (380.0 + 40.0 * sin(TAU * t / 4.0)) * t), rng, 0.93)
		"windup_crawler":
			# A dry chitter: clicks quickening as it gathers itself.
			return _render(0.55, func(t: float, n: float) -> float: return (sin(TAU * 2400.0 * t) * 0.5 + n) * (1.0 if fmod(t * (18.0 + 30.0 * t), 1.0) < 0.18 else 0.0) * _env(t, 0.02, 0.55) * 0.6, rng, -0.3)
		"windup_stalker":
			# A rising rasp, like a blade drawn along stone.
			return _render(0.7, func(t: float, n: float) -> float: return (sin(TAU * (500.0 + 700.0 * t) * t) * 0.35 + n * 0.5) * _env(t, 0.25, 0.7), rng, -0.5)
		"windup_boss":
			# A deep bellow that swells.
			return _render(1.1, func(t: float, n: float) -> float: return (n * 0.8 + sin(TAU * 52.0 * t) * 0.5 + sin(TAU * 78.0 * t) * 0.25) * _env(t, 0.45, 1.1), rng, 0.95)
		"windup_wyrm":
			# Ice cracking under strain, and a falling whistle.
			return _render(0.9, func(t: float, n: float) -> float: return (n * (1.0 if fmod(t * 11.0, 1.0) < 0.1 else 0.25) + sin(TAU * (1500.0 - 900.0 * t) * t) * 0.2) * _env(t, 0.1, 0.9), rng, -0.6)
		"windup_spitter":
			# A wet gurgle swelling in the gland, rising to a hiccup as the glob comes up.
			return _render(0.7, func(t: float, n: float) -> float: return (sin(TAU * (90.0 + 260.0 * t) * t) * 0.4 * (0.6 + 0.4 * sin(TAU * 17.0 * t)) + n * 0.35) * _env(t, 0.5, 0.7), rng, 0.7)
		"windup_borer":
			# An auger grinding up through grit: a buzzing growl of quick clicks over a low roar.
			return _render(0.8, func(t: float, n: float) -> float: return (n * 0.6 + signf(sin(TAU * 38.0 * t)) * 0.18 + sin(TAU * (110.0 + 90.0 * t) * t) * 0.25) * _env(t, 0.35, 0.8), rng, 0.6)
		"glob_spit":
			# The glob thrown: a short wet hawk, noise pushed through a falling throat tone.
			return _render(0.3, func(t: float, n: float) -> float: return (n * 0.7 + sin(TAU * (420.0 - 600.0 * t) * t) * 0.35) * _env(t, 0.01, 0.28), rng, 0.45)
		"glob_splat":
			# The glob landing: a smack, then a fizzing hiss as it eats at what it hit.
			return _render(0.7, func(t: float, n: float) -> float: return (sin(TAU * (140.0 - 120.0 * t) * t) * 0.6 * _env(t, 0.002, 0.12) + n * 0.5 * _env(t, 0.01, 0.7)), rng, -0.35)
		"dig":
			# A burrower diving: grit churned and poured, a falling crunch.
			return _render(0.9, func(t: float, n: float) -> float: return n * (0.5 + 0.5 * absf(sin(TAU * 7.0 * t))) * _env(t, 0.04, 0.9), rng, 0.8)
		"rumble":
			# Something heaving up through the ground.
			return _render(1.2, func(t: float, n: float) -> float: return n * _env(t, 0.6, 1.2) * 0.9, rng, 0.98)
		"alarm_air":
			# The suit's low-air warning: two quick high beeps.
			return _render(0.32, func(t: float, _n: float) -> float: return sin(TAU * 1560.0 * t) * (1.0 if t < 0.09 or (t > 0.16 and t < 0.25) else 0.0) * 0.35, rng, 0.0)
		"alarm_breach":
			# A breach: a warbling two-tone.
			return _render(0.6, func(t: float, _n: float) -> float: return sin(TAU * (900.0 if fmod(t * 8.0, 1.0) < 0.5 else 1250.0) * t) * _env(t, 0.01, 0.6) * 0.35, rng, 0.0)
		"alarm_cold":
			# Getting cold: a low falling pair of tones.
			return _render(0.65, func(t: float, _n: float) -> float: return sin(TAU * (440.0 if t < 0.3 else 330.0) * t) * (1.0 if fmod(t, 0.3) < 0.24 else 0.0) * 0.35, rng, 0.0)
		"meteor_fall":
			# A rock coming in: a whistle falling in pitch over a growing roar.
			return _render(Meteors.LEAD, func(t: float, n: float) -> float: return (sin(TAU * (1700.0 - 300.0 * t) * t) * 0.15 + n * 0.6) * (t / Meteors.LEAD) ** 2, rng, 0.85)
		# v12 audio: each world's own bed, and the interface's answers.
		"lava":
			return _lava(rng)
		"ice":
			return _ice(rng)
		"jungle":
			return _jungle(rng)
		"void":
			return _void()
		"birds":
			return _birds(rng)
		"ui_craft":
			# Something made: a soft wooden knock and a rising pair of notes.
			return _render(0.32, func(t: float, n: float) -> float: return (n * 0.5 * _env(t, 0.001, 0.03) + sin(TAU * (523.0 if t < 0.1 else 784.0) * t) * _env(fmod(t, 0.1) if t < 0.2 else 0.0, 0.003, 0.1) * 0.35 * (1.0 if t < 0.2 else 0.0)), rng, 0.6)
		"ui_error":
			# Not allowed: two low, flat buzzes.
			return _render(0.3, func(t: float, _n: float) -> float: return signf(sin(TAU * 150.0 * t)) * 0.22 * _env(fmod(t, 0.15), 0.004, 0.11), rng, 0.0)
		"ui_milestone":
			# A milestone or a Beacon phase: four notes climbing a major chord, the last held.
			return _render(1.6, func(t: float, _n: float) -> float: return _fanfare(t), rng, 0.0)
	push_error("No sound called %s" % name)
	return PackedFloat32Array()


## Four rising notes (C E G C), each a soft bell, the last ringing out.
static func _fanfare(t: float) -> float:
	var out := 0.0
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for i in notes.size():
		var at := i * 0.12
		if t >= at:
			var u := t - at
			var hz: float = notes[i]
			out += (sin(TAU * hz * u) + 0.3 * sin(TAU * hz * 2.0 * u)) * _env(u, 0.004, 1.4 if i == 3 else 0.35) * 0.22
	return out


## Cinder's ground: a deep rumble that swells and settles, with now and then a thick bubble bursting.
static func _lava(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := 8.0
	var bed := Synth.lowpass(Synth.lowpass(Synth.noise(length + 0.5, rng), 90.0), 120.0)
	for i in bed.size():
		bed[i] *= 3.0 * (0.7 + 0.3 * sin(TAU * i / (Synth.RATE * 4.0)))
	var at := rng.randf_range(0.2, 1.0)
	while at < length:
		var hz := rng.randf_range(55.0, 110.0)
		var pop := Synth.envelope(Synth.sine(Synth.glide(0.25, hz, hz * 1.8, 0.2)), 0.01, 0.08)
		bed = Synth.mix(bed, Synth.lowpass(pop, 600.0), rng.randf_range(0.3, 0.6), at)
		at += rng.randf_range(0.6, 2.2)
	return Synth.normalize(Synth.loop_seam(bed, 0.5), 0.5)


## Rime's ice: a thin high whistle of wind over the sheets, and their creaks and ticks as they shift.
static func _ice(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := 8.0
	var bed := Synth.bandpass(Synth.noise(length + 0.5, rng), 1500.0, 3200.0, 6000.0, 2.0)
	for i in bed.size():
		bed[i] *= 0.4 * (0.6 + 0.4 * sin(TAU * i / (Synth.RATE * 2.7)))
	var at := rng.randf_range(0.3, 1.5)
	while at < length:
		if rng.randf() < 0.5:
			var hz := rng.randf_range(300.0, 700.0)
			var creak := Synth.envelope(Synth.saw(Synth.glide(0.5, hz, hz * 0.7, 0.45)), 0.05, 0.2)
			bed = Synth.mix(bed, Synth.bandpass(creak, hz * 0.5, hz, hz * 4.0, 1.5), 0.35, at)
		else:
			var tick := Synth.envelope(Synth.highpass(Synth.noise(0.03, rng), 4000.0), 0.0005, 0.01)
			bed = Synth.mix(bed, tick, 0.5, at)
		at += rng.randf_range(0.8, 2.5)
	return Synth.normalize(Synth.loop_seam(bed, 0.5), 0.45)


## Verdance by day: a buzz of insects under far, warbling calls of things in the canopy.
static func _jungle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := 8.0
	var bed := Synth.bandpass(Synth.noise(length + 0.5, rng), 2500.0, 4500.0, 8000.0, 3.0)
	for i in bed.size():
		bed[i] *= 0.25 * (0.5 + 0.5 * sin(TAU * 7.0 * i / Synth.RATE))
	var at := rng.randf_range(0.0, 0.8)
	while at < length:
		var hz := rng.randf_range(700.0, 1600.0)
		var call := Synth.sine(Synth.glide(0.3, hz, hz * rng.randf_range(0.6, 1.5), 0.25))
		for i in call.size():
			call[i] *= 0.6 + 0.4 * sin(TAU * 28.0 * i / Synth.RATE)
		bed = Synth.mix(bed, Synth.envelope(call, 0.02, 0.15), rng.randf_range(0.15, 0.35), at)
		at += rng.randf_range(0.3, 1.4)
	return Synth.normalize(Synth.loop_seam(bed, 0.4), 0.4)


## The Belt's void: a low hum of two near tones beating slowly, with a faint high shimmer.
static func _void() -> PackedFloat32Array:
	var length := 8.0
	var hum := Synth.mix(Synth.sine(Synth.steady(length, 55.0)), Synth.sine(Synth.steady(length, 55.25)), 1.0)
	hum = Synth.mix(hum, Synth.sine(Synth.steady(length, 110.5)), 0.3)
	hum = Synth.mix(hum, Synth.sine(Synth.steady(length, 1760.0)), 0.02)
	return Synth.normalize(hum, 0.4)


## A living world's day: songbirds, each a run of quick chirps sweeping up or down.
static func _birds(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := 8.0
	var out := Synth.silence(length + 0.5)
	var at := rng.randf_range(0.0, 0.5)
	while at < length:
		var hz := rng.randf_range(2200.0, 4200.0)
		var up := rng.randf() < 0.5
		for c in rng.randi_range(2, 6):
			var chirp := Synth.sine(Synth.glide(0.07, hz * (0.8 if up else 1.25), hz, 0.06))
			out = Synth.mix(out, Synth.envelope(chirp, 0.004, 0.03), rng.randf_range(0.2, 0.4), at + c * 0.09)
		at += rng.randf_range(0.6, 1.8)
	return Synth.normalize(Synth.loop_seam(out, 0.4), 0.35)


## Sounds that loop seamlessly (the others play once).
const LOOPS := ["thruster", "wind", "rain", "breath", "heartbeat", "storm", "crickets", "frogs", "lava", "ice", "jungle", "void", "birds", "war_drums"]
## The loops played from recordings (CC0 field and foley recordings, cut into seamless loops by
## tools/sounds.sh; credits in godot/audio/LICENSES.md) instead of made here; the made ones stay as the
## fallback where a recording is missing.
const RECORDED := "res://audio/loops/%s.ogg"


## v14 A1: the one-shots and footsteps played from recordings (CC0, cut into mono 22 kHz takes by
## tools/shots.sh; credits in godot/audio/LICENSES.md): name -> how many takes, each a variant SoundBank
## picks among. A name missing here, or its file, stays made by the synth.
const SHOTS := "res://audio/shots/%s_%d.wav"
const SHOT_TAKES := {
	"swing": 3,
	"hit_rock": 4,
	"break_rock": 2,
	"hit_plate": 3,
	"hit_flesh": 4,
	"hurt": 2,
	"kill": 3,
	"dig": 4,
	"clunk": 2,
	"click": 3,
	"hiss": 3,
	"splash": 2,
	"eat": 3,
	"impact": 3,
	"thunder": 3,
	"rumble": 2,
	"launch": 1,
	"meteor_fall": 1,
	"boost": 4,
	"charge": 2,
	"glob_spit": 3,
	"glob_splat": 3,
	"windup_crawler": 4,
	"windup_stalker": 3,
	"windup_boss": 3,
	"windup_wyrm": 3,
	"windup_spitter": 2,
	"windup_borer": 3,
	"boss_roar": 3,
	"exhale": 1,
	"step_dirt": 6,
	"step_rock": 6,
	"step_snow": 5,
	"step_metal": 5,
	"step_water": 6,
}


## The recording of take `take` of one-shot `name` ("" when it has none).
static func take(name: String, take_no: int) -> String:
	return SHOTS % [name, take_no] if take_no < int(SHOT_TAKES.get(name, 0)) else ""


## The recording of a loop ("" for a one-shot).
static func recording(name: String) -> String:
	return RECORDED % name if name in LOOPS else ""


## Every sound there is, for the tests.
const NAMES := ["hit_plate", "kill", "ui_tick", "ui_select", "swing", "hit_rock", "break_rock", "hit_flesh", "hurt", "hiss", "click", "chime", "clunk", "splash", "eat", "alarm", "boost", "charge", "impact", "thunder", "launch", "thruster", "wind", "rain",
	"breath", "heartbeat", "exhale", "bloom", "flood", "edge", "storm", "windup_crawler", "windup_stalker", "windup_boss", "windup_wyrm", "rumble", "alarm_air", "alarm_breach", "alarm_cold", "meteor_fall", "crickets", "frogs",
	"windup_spitter", "windup_borer", "glob_spit", "glob_splat", "dig", "lava", "ice", "jungle", "void", "birds", "ui_craft", "ui_error", "ui_milestone", "war_drums", "boss_roar"]


## Frog-like callers round a lake at night, on the engine's Synth: a few voices, each a low buzzy croak
## (a saw gliding down, pulsed like a throat's trill) repeated at its own pace, over 6 s that loop.
static func _frogs(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := 6.0
	var out := Synth.silence(length + 0.3)
	for voice in 4:
		var hz := rng.randf_range(150.0, 320.0)
		var at := rng.randf_range(0.0, 1.0)
		var gain := rng.randf_range(0.5, 1.0)
		while at < length:
			var croak := Synth.saw(Synth.glide(0.22, hz * 1.15, hz, 0.15))
			var trill := rng.randf_range(22.0, 34.0)
			for i in croak.size():
				croak[i] *= 0.5 + 0.5 * sin(TAU * trill * i / Synth.RATE)
			croak = Synth.bell(Synth.bandpass(croak, hz, hz * 3.0, hz * 8.0, 1.4))
			out = Synth.mix(out, croak, gain, at)
			at += rng.randf_range(0.7, 1.6) if rng.randf() < 0.7 else 0.28
	return Synth.normalize(Synth.loop_seam(Synth.lowpass(out, 2400.0), 0.3), 0.4)


## A smooth hump from `from` to `to` seconds, 0 outside it.
static func _swell(t: float, from: float, to: float) -> float:
	return sin(PI * (t - from) / (to - from)) if t > from and t < to else 0.0


## The flood at `t` s (see make("flood")).
static func _flood(t: float, n: float) -> float:
	var rise := smoothstep(0.0, Breath.FLOOD_SECONDS - 1.0, t) * (1.0 - smoothstep(Breath.FLOOD_SECONDS, Breath.FLOOD_SECONDS + 2.0, t))
	# Each tone's phase for a pitch rising 3 % over the sound.
	var glide := t + 0.0015 * t * t
	var chord := sin(TAU * 220.0 * glide) * 0.3 + sin(TAU * 277.2 * glide) * 0.22 + sin(TAU * 329.6 * glide) * 0.22
	var high := (sin(TAU * 440.0 * glide) * 0.15 + sin(TAU * 493.9 * glide) * 0.1) * smoothstep(3.0, 9.0, t)
	var shimmer := 0.85 + 0.15 * sin(TAU * 5.0 * t)
	return ((chord + high) * shimmer + n * 0.35 * rise) * rise * 0.7


## Rise over `attack` seconds, then fall away by `length`.
## The war drums at `t` s: a deep kick on every half second, the first of each two seconds the loudest,
## and a higher tom on the off-beats.
static func _drums(t: float, n: float) -> float:
	var beat := fmod(t, 0.5)
	var accent := 1.0 if fmod(t, 2.0) < 0.5 else 0.6
	var kick := sin(TAU * (65.0 - beat * 40.0) * beat) * _env(beat, 0.003, 0.35) * accent
	var off := fmod(t + 0.25, 1.0)
	var tom := sin(TAU * 110.0 * off) * _env(off, 0.002, 0.15) * 0.35
	return kick * 0.9 + tom + n * 0.08 * _env(beat, 0.001, 0.05)


static func _env(t: float, attack: float, length: float) -> float:
	if t < attack:
		return t / attack
	return clampf(1.0 - (t - attack) / maxf(length - attack, 0.001), 0.0, 1.0) ** 2


## Samples of `fn(t, noise)` for `seconds`, the noise low-passed by `smooth` (0 white … 0.99 a rumble).
static func _render(seconds: float, fn: Callable, rng: RandomNumberGenerator, smooth: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var count := int(seconds * RATE)
	out.resize(count)
	var lp := 0.0
	var k := clampf(smooth, -0.95, 0.99)
	for i in count:
		var white := rng.randf_range(-1.0, 1.0)
		# Negative smoothing tilts toward hiss: white minus its own low-pass.
		lp = lp * absf(k) + white * (1.0 - absf(k))
		var noise := (white - lp) if k < 0.0 else lp * (1.0 + absf(k) * 3.0)
		out[i] = clampf(float(fn.call(float(i) / RATE, noise)), -1.0, 1.0)
	return out
