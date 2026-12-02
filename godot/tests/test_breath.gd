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
