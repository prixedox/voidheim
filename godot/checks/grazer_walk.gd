## Grazers walk in the real game: a walking grazer's legs swing from its hips, back and forth as drawn,
## and a grazer standing to graze holds its legs still.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var fauna: Fauna = main.get("fauna")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.set("planet", {"heat": 6000000.0, "pressure": 6000000.0, "oxygen": 4000000.0, "biomass": 5000000.0})
	await tree.create_timer(3.0).timeout
	if fauna.grazers.size() < 2:
		return "only %d grazers in a living world" % fauna.grazers.size()
	if (fauna.get("_leg_views") as Array).size() != 4:
		return "a grazer has %d legs drawn" % (fauna.get("_leg_views") as Array).size()
	# Hold the first grazer walking and the second grazing, and watch their front left legs.
	var walking: Dictionary = fauna.grazers[0]
	var grazing: Dictionary = fauna.grazers[1]
	var low := INF
	var high := -INF
	var still := 0.0
	for i in 150:
		walking.rest = 0.0
		grazing.rest = 5.0
		await tree.process_frame
		var a := _swing(walking)
		low = minf(low, a)
		high = maxf(high, a)
		if i > 100:
			still = maxf(still, absf(_swing(grazing)))
	if high - low < Fauna.SWING:
		return "a walking grazer's leg swings only %.2f rad (%.2f … %.2f)" % [high - low, low, high]
	if still > 0.05:
		return "a grazing grazer's leg still swings %.2f rad" % still
	return ""



## How far a grazer's front left leg is swung from its hip as last drawn (radians), 0 if never.
func _swing(g: Dictionary) -> float:
	return float((g.get("legs", [0.0]) as Variant)[0])
