extends TestCase


func test_every_world_and_moment_has_its_cue() -> void:
	for body: String in SolarSystem.BODIES:
		var c := Score.choose({"body": body})
		check(Score.CUES.has(c.cue), "%s plays unknown cue %s" % [body, c.cue])
	check(Score.choose({"body": "outhold"}).cue != Score.choose({"body": "outhold", "alive": true}).cue, "a breathing Outhold sounds as before")
	check(Score.choose({"title": true, "boss": true}).cue == "title", "the title lost to a boss")
	check(Score.choose({"ending": true, "boss": true}).cue == "ending", "the ending lost to a boss")
	check(Score.choose({"boss": true, "home": true}).cue == "boss", "a boss fight indoors played the home cue")
	check(Score.choose({"home": true, "body": "cinder"}).cue == "home", "indoors didn't play the home cue")
	var fight := Score.choose({"body": "rime", "threat": 1.0})
	check(fight.cue == "explore_rime" and fight.combat == 1.0, "a fight on Rime: %s" % [fight])


func test_threat_follows_distance() -> void:
	check(Score.threat(Score.THREAT_FAR + 1.0) == 0.0, "a far fight counted")
	check(Score.threat(Score.THREAT_NEAR) == 1.0, "a fight on you wasn't full")
	check(Score.threat(INF) == 0.0, "no fight counted")
	check(Score.threat(20.0) > Score.threat(30.0), "nearer wasn't louder")


func test_ambience_beds_belong_to_their_worlds() -> void:
	var cinder := Score.ambience("cinder", 1.0, 0.0)
	check(cinder.lava > 0.0 and cinder.ice == 0.0 and cinder.jungle == 0.0, "Cinder's beds: %s" % [cinder])
	check(Score.ambience("rime", 0.0, 0.0).ice > 0.0, "Rime's night has no ice")
	check(Score.ambience("outhold", 1.0, 1.0).birds > 0.0, "a living Outhold's day has no birds")
	check(Score.ambience("outhold", 0.0, 1.0).birds == 0.0, "birds sang at night")
	check(Score.ambience("outhold", 1.0, 0.0).birds == 0.0, "birds sang on a dead world")
	for loop: String in Score.AMBIENT_LOOPS:
		check(VoidSynth.LOOPS.has(loop), "ambient %s isn't a VoidSynth loop" % loop)


func test_cues_render_as_exact_loops() -> void:
	# The short ones only: rendering is slow. Each fills its loop and stays in range.
	for cue: String in ["combat", "explore_belt"]:
		var s := Score.make(cue)
		check(s.size() == Score.length(cue), "%s is %d samples, not %d" % [cue, s.size(), Score.length(cue)])
		var peak := 0.0
		for x in s:
			peak = maxf(peak, absf(x))
		check(peak > 0.1 and peak <= 1.0, "%s peaks at %s" % [cue, peak])


func test_volumes_round_trip_in_settings() -> void:
	var r := VoidSettings.parse("music=0.25\nsfx=0.5\nui=0\n")
	check(r.errors.is_empty() and r.settings.music == 0.25 and r.settings.sfx == 0.5 and r.settings.ui == 0.0, "parse: %s" % [r])
	check(VoidSettings.parse(VoidSettings.format(r.settings)).settings == r.settings, "round trip changed the volumes")
	check(VoidSettings.parse("music=2\n").errors.size() == 1, "a music volume over 1 was taken")
