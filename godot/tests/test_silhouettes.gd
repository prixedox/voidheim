extends TestCase


func test_far_shapes_go_dark() -> void:
	check(Silhouettes.shade(10.0) == 0.0 and Silhouettes.shade(Silhouettes.NEAR) == 0.0, "a near shape is shaded")
	check(Silhouettes.shade(Silhouettes.FAR) == Silhouettes.SHADE and Silhouettes.shade(2000.0) == Silhouettes.SHADE, "a far shape isn't dark")
	var mid := Silhouettes.shade((Silhouettes.NEAR + Silhouettes.FAR) * 0.5)
	check(mid > 0.0 and mid < Silhouettes.SHADE, "in between: %.2f" % mid)


func test_a_shape_is_sighted_ahead_and_in_range() -> void:
	var eye := Vector3(0, 2, 0)
	var ahead := Vector3(0, 0, -1)
	check(Silhouettes.sighted(eye, ahead, Vector3(0, 30, -300)), "a shape dead ahead isn't sighted")
	check(Silhouettes.sighted(eye, Vector3(0, -0.3, -1), Vector3(40, 0, -300)), "looking a little down, a shape just off centre isn't sighted")
	check(not Silhouettes.sighted(eye, ahead, Vector3(0, 0, 300)), "a shape behind is sighted")
	check(not Silhouettes.sighted(eye, ahead, Vector3(300, 0, -100)), "a shape well off to the side is sighted")
	check(not Silhouettes.sighted(eye, ahead, Vector3(0, 0, -Silhouettes.SIGHT_RANGE - 10.0)), "a shape out of range is sighted")
	check(not Silhouettes.sighted(eye, ahead, Vector3(0, 0, -20)), "a shape you're at is sighted from afar")
	check(not Silhouettes.sighted(eye, Vector3(0, -1, 0), Vector3(0, 0, -300)), "looking straight down sights things")


func test_a_question_until_you_go_there() -> void:
	check(Silhouettes.label("Mesa", false) == "?" and Silhouettes.label("Mesa", true) == "Mesa", "map labels")
	check(Silhouettes.id("mesa", 120.4, -33.6) == "mesa@120,-34", "id: %s" % Silhouettes.id("mesa", 120.4, -33.6))


func test_sightings_are_saved_and_old_saves_have_none() -> void:
	var s := SaveData.new()
	s.sighted = PackedStringArray(["mesa@120,-34", "wreck@-400,900"])
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.data != null and Array((back.data as SaveData).sighted) == Array(s.sighted), "sightings lost: %s" % back.error)
	check(SaveData.WORLD_FIELDS.has("sighted"), "sightings aren't the world's")
	var d := s.to_dict()
	d.erase("sighted")
	var old: Dictionary = SaveData.parse(JSON.stringify(d))
	check(old.data != null and (old.data as SaveData).sighted.is_empty(), "an old save without sightings: %s" % old.error)
