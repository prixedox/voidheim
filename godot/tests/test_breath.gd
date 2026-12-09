extends TestCase


func test_colour_lives_where_the_air_is() -> void:
	var spots: Array[Vector2] = [Vector2(100, 0)]
	var far := Vector2(500, 500)
	var dead := Breath.colour_at(Vector2(300, 0), spots, far, Breath.SUIT_RADIUS, 0.0)
	check(is_equal_approx(dead, Breath.DEAD_COLOUR), "the dead ground away from air has %.2f colour" % dead)
	check(is_equal_approx(Breath.colour_at(Vector2(102, 0), spots, far, Breath.SUIT_RADIUS, 0.0), 1.0), "the ground by a relay isn't in full colour")
	var edge := Breath.colour_at(Vector2(100 + Breath.SPOT_RADIUS * 0.85, 0), spots, far, Breath.SUIT_RADIUS, 0.0)
	check(edge > Breath.DEAD_COLOUR and edge < 1.0, "the colour doesn't fade at the air's edge: %.2f" % edge)
	check(Breath.SPOT_RADIUS > Expedition.RELAY_REACH, "colour stops short of where a relay refills you")


func test_your_bubble_shrinks_with_your_air() -> void:
	check(Breath.suit_radius(1.0) == Breath.SUIT_RADIUS and Breath.suit_radius(0.0) == Breath.SUIT_EMPTY, "the bubble's ends")
	check(Breath.suit_radius(0.5) < Breath.suit_radius(0.9), "less air, the same bubble")
	var none: Array[Vector2] = []
	var me := Vector2.ZERO
	var full := Breath.colour_at(Vector2(2.0, 0), none, me, Breath.suit_radius(1.0), 0.0)
	var low := Breath.colour_at(Vector2(2.0, 0), none, me, Breath.suit_radius(0.1), 0.0)
	check(full == 1.0 and low < 0.5, "2 m away: %.2f colour with a full suit, %.2f nearly empty" % [full, low])


func test_terraforming_gives_the_world_its_colour() -> void:
	check(Breath.world_colour({}) < 0.05, "a dead world starts with colour %.2f" % Breath.world_colour({}))
	var mid := {"heat": 20000.0, "pressure": 20000.0, "oxygen": 20000.0}
	check(Breath.world_colour(mid) > Breath.world_colour({}) and Breath.world_colour(mid) < 1.0, "a part-terraformed world: %.2f" % Breath.world_colour(mid))
	var none: Array[Vector2] = []
	check(Breath.colour_at(Vector2(900, 900), none, Vector2.ZERO, 1.0, 1.0) == 1.0, "a breathable world is grey away from air")


func test_the_nearest_spots_are_packed() -> void:
	var spots: Array[Vector2] = []
	for i in Breath.MAX_SPOTS + 6:
		spots.append(Vector2(i * 10.0, 0))
	var packed := Breath.pack(spots, Vector2(1000, 0))
	check(packed.size() == Breath.MAX_SPOTS, "packed %d spots" % packed.size())
	check(packed[0].x == (Breath.MAX_SPOTS + 5) * 10.0, "the nearest spot isn't first: %s" % packed[0])
	check(packed[0].z == Breath.SPOT_RADIUS, "a spot's radius isn't packed")
	var few := Breath.pack([Vector2(1, 2)] as Array[Vector2], Vector2.ZERO)
	check(few.size() == Breath.MAX_SPOTS and few[1] == Vector4.ZERO, "the rest aren't zeros")


func test_the_body_fears_the_air_running_out() -> void:
	check(Breath.fear(INF) == 0.0 and Breath.fear(Breath.FEAR_FROM + 1.0) == 0.0, "afraid with air to spare")
	check(Breath.fear(Breath.FEAR_FULL) == 1.0 and Breath.fear(0.0) == 1.0, "calm with the air gone")
	check(Breath.fear(20.0) > Breath.fear(40.0), "less air, less fear")
	check(Breath.breath_rate(0.0, 1.0) > Breath.breath_rate(0.0, 0.0) + 0.5, "breathing calm at the end of the air")
	check(Breath.breath_level(0.0, 1.0) > Breath.breath_level(0.0, 0.0), "breathing quiet at the end of the air")
	check(Breath.heart_level(0.0) == 0.0 and Breath.heart_level(0.2) == 0.0, "a heartbeat with plenty of air")
	check(Breath.heart_level(1.0) > 0.5 and Breath.heart_rate(1.0) > Breath.heart_rate(0.4), "no pounding heart at the end")
	var at_low := Breath.fear(Vitals.AIR_LOW)
	check(Breath.heart_level(at_low) > 0.0, "no heartbeat yet at the low-air alarm (%.2f fear)" % at_low)


func test_relief_comes_after_a_trip_out() -> void:
	check(not Breath.relief(1.0), "an exhale for stepping out of the door and back")
	check(Breath.relief(Breath.RELIEF_AFTER), "no exhale coming home from a trip")
	check(VoidSynth.LOOPS.has("heartbeat") and VoidSynth.NAMES.has("exhale") and VoidSynth.NAMES.has("heartbeat"), "the sounds aren't made")
	check(VoidSynth.make("heartbeat").size() == VoidSynth.RATE and VoidSynth.make("exhale").size() > VoidSynth.RATE, "the sounds' lengths")


func test_a_relay_blooms_out() -> void:
	check(Breath.bloom_radius(0.0) == 0.0, "colour already out the moment a relay comes alive")
	var half := Breath.bloom_radius(Breath.BLOOM_SECONDS * 0.5)
	check(half > Breath.SPOT_RADIUS * 0.5 and half < Breath.SPOT_RADIUS, "half way the colour reaches %.1f m" % half)
	check(Breath.bloom_radius(Breath.BLOOM_SECONDS) == Breath.SPOT_RADIUS and Breath.bloom_radius(INF) == Breath.SPOT_RADIUS, "the bloom doesn't end full")
	check(Breath.BLOOM_SECONDS >= 1.0 and Breath.BLOOM_SECONDS <= 2.5, "a bloom too quick or slow to watch")
	var packed := Breath.pack_sized([Vector3(5, 0, 3.0), Vector3(1, 0, 9.0)] as Array[Vector3], Vector2.ZERO)
	check(packed[0] == Vector4(1, 0, 9.0, 0) and packed[1].z == 3.0, "sized spots packed nearest first with their reach: %s" % [packed.slice(0, 2)])
	check(VoidSynth.NAMES.has("bloom") and VoidSynth.make("bloom").size() > VoidSynth.RATE * 2, "no bloom chord")


func test_home_settles_in_and_out() -> void:
	var h := 0.0
	for i in 10:
		h = Breath.home_step(h, true, 0.1)
	check(h > 0.5 and h < 1.0, "a second indoors gives home %.2f" % h)
	h = Breath.home_step(h, true, Breath.HOME_IN)
	check(h == 1.0, "home never full")
	h = Breath.home_step(h, false, Breath.HOME_OUT)
	check(h == 0.0, "stepping out doesn't end home in %.1f s" % Breath.HOME_OUT)
	check(Breath.HOME_OUT < Breath.HOME_IN, "stepping out is slower than settling in")
	check(Breath.home_wind(0.8, 0.0) == 0.8 and Breath.home_wind(0.8, 1.0) < 0.2, "the walls don't shut out the wind")
	check(Breath.HOME_HUD_FADE < 0.7, "the vitals fade unreadable at home")


func test_the_edge_of_the_air() -> void:
	var spots: Array[Vector3] = [Vector3(0, 0, Breath.SPOT_RADIUS), Vector3(100, 0, 4.0)]
	check(Breath.inside_air(Vector2(10, 0), spots), "10 m from the pod isn't in its air")
	check(not Breath.inside_air(Vector2(Breath.SPOT_RADIUS + 1.0, 0), spots), "past the line is still in the air")
	check(Breath.inside_air(Vector2(102, 0), spots) and not Breath.inside_air(Vector2(106, 0), spots), "a blooming spot's reach isn't its own")
	check(not Breath.inside_air(Vector2.ZERO, [] as Array[Vector3]), "air with no spots")
	check(VoidSynth.NAMES.has("edge") and Access.caption("edge") != "", "no edge chime, or no caption for it")


func test_the_world_in_colour() -> void:
	var none: Array[Vector3] = []
	check(Breath.colour_share(none, 0.0, 1000.0) == 0.0, "a dead world with no air is in colour")
	var pod: Array[Vector3] = [Vector3(0, 0, Breath.SPOT_RADIUS)]
	var one := Breath.colour_share(pod, 0.0, 1000.0)
	check(one > 0.0 and one < 0.01, "the pod's air alone colours %.4f of the world" % one)
	check(Breath.colour_share(pod, 1.0, 1000.0) == 1.0, "a breathable world isn't all in colour")
	check(Breath.colour_share(pod, 0.5, 1000.0) > 0.5, "air spots add nothing to a half-coloured world")
	check(Breath.share_text(0.0) == "0 % IN COLOUR" and Breath.share_text(0.12) == "12 % IN COLOUR" and Breath.share_text(0.0026) == "0.26 % IN COLOUR", "share text: %s" % Breath.share_text(0.0026))


func test_the_flood_swells_as_it_spreads() -> void:
	# v14 Y2: the flood's own sound lasts the flood, and is louder late (reaching the horizon) than early.
	var s := VoidSynth.make("flood")
	check(s.size() >= int(Breath.FLOOD_SECONDS * VoidSynth.RATE), "the flood's sound ends before the flood")
	check(_loudness(s, 7.0, 9.0) > 2.0 * _loudness(s, 0.5, 2.5), "the flood's sound doesn't swell")
	check(Access.caption("flood") != "", "the flood's sound has no caption")


func _loudness(s: PackedFloat32Array, from: float, to: float) -> float:
	var sum := 0.0
	for i in range(int(from * VoidSynth.RATE), int(to * VoidSynth.RATE)):
		sum += s[i] * s[i]
	return sqrt(sum / ((to - from) * VoidSynth.RATE))
