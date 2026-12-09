extends TestCase


func test_every_goal_has_a_play() -> void:
	for g: Array in Goals.LIST:
		check(not Arc.plan(g[0]).is_empty(), "the arc bot has no play for goal %s" % g[0])
	check(Arc.PLAN.size() == Goals.LIST.size(), "the arc plays goals that aren't on the list")


func test_what_it_builds_exists() -> void:
	for id: String in Arc.PLAN:
		for kind: String in Arc.plan(id).get("build", []):
			check(VoidBuild.PIECES.has(kind), "%s builds an unknown piece %s" % [id, kind])
	for kind: String in Arc.TERRAFORMERS:
		check(VoidBuild.PIECES.has(kind) and Terraform.MACHINES.has(kind), "%s isn't a terraforming machine" % kind)


func test_stages_are_real() -> void:
	var stages: Array = Terraform.STAGES.map(func(s: Array) -> String: return s[0])
	for id: String in Arc.PLAN:
		var st: String = Arc.plan(id).get("stage", "")
		check(st == "" or stages.has(st), "%s waits for an unknown stage %s" % [id, st])


func test_it_flies_to_every_records_world_and_ends_home() -> void:
	var worlds := Arc.record_worlds()
	check(worlds[-1] == "outhold", "the drawings run doesn't end at home")
	for id: String in HolderLogs.RECORDS:
		check(worlds.has(HolderLogs.RECORDS[id][0]), "no visit to %s for record %s" % [HolderLogs.RECORDS[id][0], id])


func test_the_ledger_adds_up() -> void:
	var l := Arc.handed({}, {"stone": 3})
	l = Arc.handed(l, {"stone": 2, "plate": 1})
	check(l == {"stone": 5, "plate": 1}, "ledger %s" % [l])


func test_off_pace_only_past_the_factor() -> void:
	# v14 P2: the bot's clock to a terraforming goal is held near the pacing model's.
	check(not Arc.off_pace(9.1, 10.75), "breathable at 10.8 h against the model's 9.1 counted off pace")
	check(Arc.off_pace(1.1, 1.1 * Arc.PACE_FACTOR + 0.1), "a stage three times slower than the model passed")
	check(Arc.off_pace(4.9, 0.0), "a stage reached at once passed")
	check(Arc.off_pace(INF, 3.0), "a stage the model never reaches passed")


func test_the_model_reaches_every_goal_the_bot_terraforms_for() -> void:
	var p := Pacing.run()
	for id: String in Arc.PLAN:
		if Arc.plan(id).do == "terraform":
			check(is_finite(p.at("goal", id)), "the pacing model never meets %s" % id)
