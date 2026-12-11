extends TestCase


func test_every_stage_has_a_line() -> void:
	for i in range(1, Terraform.STAGES.size()):
		var id: String = Terraform.STAGES[i][0]
		check(String(StageMoments.LINES.get(id, "")) != "", "ORRA has nothing to say at %s" % id)
	check(StageMoments.LINES.size() == Terraform.STAGES.size() - 1, "lines for stages that don't exist")


## v14 PT12: the stage's tip says what it opens (a message alone was replaced by the diary page at once).
func test_tip_says_what_opens() -> void:
	for i in range(1, Terraform.STAGES.size()):
		var s: Array = Terraform.STAGES[i]
		var tip := StageMoments.tip(s[0])
		check(tip.contains(String(StageMoments.LINES[s[0]])), "the %s tip lost ORRA's line" % s[0])
		check(tip.contains(String(s[3])), "the %s tip doesn't say what opens: %s" % [s[0], tip])
	check(StageMoments.tip("blue_sky").contains("Algae generators can be built"), "blue sky's tip doesn't open the algae generator")


func test_cards_come_due_in_order_once() -> void:
	var none := PackedStringArray()
	check(StageMoments.due("outhold", {}, none).is_empty(), "a dead moon has stage cards")
	var lakes := {"heat": 20000.0, "pressure": 20000.0, "oxygen": 10000.0}
	var reached := Terraform.stage_index(lakes)
	var due := StageMoments.due("outhold", lakes, none)
	check(due.size() == reached, "%d cards for %d stages reached" % [due.size(), reached])
	check(due[0] == "stage:outhold:haze", "the first card isn't the haze: %s" % due[0])
	var logs := PackedStringArray(due)
	check(StageMoments.due("outhold", lakes, logs).is_empty(), "cards come due twice")
	check(StageMoments.due("cinder", lakes, logs).size() == reached, "another world's cards counted as this one's")


func test_a_card_reads_well() -> void:
	var c := StageMoments.card("stage:outhold:blue_sky")
	check(c[0] == "Outhold: Blue Sky", "card title: %s" % c[0])
	check(c[1].contains("ORRA") and c[1].contains("sky"), "card text: %s" % c[1])
	check(StageMoments.is_card("stage:outhold:rain") and not StageMoments.is_card("h01"), "cards told from logs")
	check(Story.holder_count(PackedStringArray(["stage:outhold:rain"])) == 0, "a stage card counted as a Holder log")


func test_a_save_with_cards_loads() -> void:
	var s := SaveData.new()
	s.logs = PackedStringArray(["stage:outhold:haze", "stage:outhold:blue_sky"])
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.error == "", "a save with stage cards won't load: %s" % back.error)
	check(not StageMoments.known("stage:nowhere:haze") and not StageMoments.known("stage:outhold:dead"), "unknown cards pass")


func test_a_shore_looks_out_over_the_lakes() -> void:
	# v14 U3: the Lakes stage seen from by the pod showed dry ground; the shot stands on the nearest shore.
	var gen := TerrainGen.new(7, "outhold")
	var level := float(Terraform.atmosphere({"heat": 32000.0, "pressure": 32000.0, "oxygen": 16000.0, "biomass": 0.0}).water_level)
	var at := StageMoments.shore(gen, level)
	check(at != Vector3.ZERO, "no shore on the Lakes stage's water")
	check(at.y > level and at.y < level + 2.0, "the shore stands %.1f m over the water" % (at.y - level))
	check(gen.height(at.x * 1.06, at.z * 1.06) < level - 1.0, "no water off the shore")
	check(StageMoments.shore(gen, -INF) == Vector3.ZERO, "a shore on a dry world")
