extends TestCase


func test_every_card_has_a_still() -> void:
	for i in range(1, Terraform.STAGES.size()):
		var id := StageMoments.card_id("outhold", String(Terraform.STAGES[i][0]))
		var path := StageMoments.still(id)
		check(path.ends_with("/%s.jpg" % Terraform.STAGES[i][0]), "%s's still: %s" % [id, path])
		check(ResourceLoader.exists(path), "%s has no still (run tools/cards.sh)" % id)
	for kind: String in ["log_wreck", "log_probe", "log_vault"]:
		check(ResourceLoader.exists(StageMoments.STILLS % kind), "no %s still" % kind)


func test_holder_writing_gets_its_place() -> void:
	check(StageMoments.still(HolderLogs.LOGS.keys()[0]).ends_with("log_wreck.jpg"), "a log's still isn't a wreck")
	check(StageMoments.still(HolderLogs.NOTES.keys()[0]).ends_with("log_probe.jpg"), "a note's still isn't a probe")
	check(StageMoments.still(HolderLogs.RECORDS.keys()[0]).ends_with("log_vault.jpg"), "a record's still isn't a vault")
	check(StageMoments.still("d03").ends_with("/haze.jpg"), "a stage's diary page doesn't show the stage")
	check(StageMoments.still("d08").ends_with("/log_wreck.jpg"), "a log's diary page doesn't show the wreck")


func test_the_logs_page_shows_them() -> void:
	var page := LogPanel._logs(PackedStringArray(["stage:outhold:haze", HolderLogs.LOGS.keys()[0]]))
	check(page.contains("[img=") and page.contains("haze.jpg") and page.contains("log_wreck.jpg"), "the Logs page shows no stills")


func test_every_diary_page_has_a_still() -> void:
	# v14 Y3: every page of the pilot's diary shows a still above it (tools/diary_stills.sh).
	for id: String in Story.DIARY:
		var path := StageMoments.still(id)
		check(path != "" and ResourceLoader.exists(path), "diary page %s has no still (%s)" % [id, path])
	var page := LogPanel._logs(PackedStringArray(["d01"]))
	check(page.contains("diary_start.jpg"), "the Logs page shows no still over the diary")


func test_plant_stages_plant_in_view() -> void:
	# v14 Z3: the plant stages' stills plant three spots ahead, spread across the view, 15 to 45 m out.
	for card: String in ["moss", "grass", "trees"]:
		check(StageMoments.PLANTED_CARDS.has(card), "%s's still plants nothing" % card)
	var at := Vector2(0, 0)
	var spots := StageMoments.planting(at, Vector2(100, 0))
	check(spots.size() == 3, "%d spots planted" % spots.size())
	for s: Vector2 in spots:
		check(s.x > 15.0 and s.distance_to(at) < 45.0, "a spot at %s is out of view" % s)
	check(spots[1].y * spots[2].y < 0.0, "the spots aren't spread to both sides")
	for s: Vector2 in StageMoments.planting(at, Vector2(100, 0), StageMoments.TREES_NEAR):
		check(s.distance_to(at) > 60.0, "a tree spreader at %s grows trees round the camera" % s)
