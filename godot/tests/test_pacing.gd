extends TestCase
## The pacing model (Pacing, docs/pacing.md) stays sane as the tables change: everything on the ladder is
## reached, in order, and no step falls outside its band. A content change that breaks pacing fails here.


func test_everything_is_reached() -> void:
	var p := Pacing.run()
	check(p.blocked.is_empty(), "the model hit bills it couldn't pay: %s" % [p.blocked])
	for g: Array in Goals.LIST:
		check(p.at("goal", g[0]) < INF and p.at("goal", g[0]) >= 0.0, "goal %s never met" % g[0])
	for i in Milestones.TIERS.size():
		check(p.at("tier", str(i + 1)) < INF, "milestone tier %d never done" % (i + 1))
	for i in Beacon.PHASES.size():
		check(p.at("phase", str(i + 1)) < INF, "Beacon phase %d never paid" % (i + 1))
	for s: Array in Terraform.STAGES.slice(1):
		check(p.at("stage", s[0]) < INF, "stage %s never reached" % s[0])
	check(p.at("goal", "beacon") == p.at("phase", str(Beacon.PHASES.size())), "the Beacon isn't lit by its last phase")


func test_steps_run_in_order() -> void:
	var p := Pacing.run()
	var last := 0.0
	var last_stage := 0.0
	for r: Dictionary in p.rows:
		if r.kind == "stage":
			check(float(r.at) >= last_stage, "stage %s reached before the one below it" % r.id)
			last_stage = float(r.at)
		elif not (r.kind == "goal" and Terraform.STAGES.any(func(s: Array) -> bool: return s[0] == r.id)):
			check(float(r.at) >= last, "%s %s done at %.2f h, before the step before it" % [r.kind, r.id, float(r.at) / 3600.0])
			last = float(r.at)
	# What the A2 retune was for: the moon breathes after the first trip, not before it, and the life
	# stages come after the air.
	check(p.at("goal", "breathable") > p.at("goal", "travel"), "the air is breathable at %.1f h, before the first trip (%.1f h)" % [p.at("goal", "breathable") / 3600.0, p.at("goal", "travel") / 3600.0])
	check(p.at("stage", "living") > p.at("goal", "breathable"), "a living world before the air")


func test_no_step_outside_its_band() -> void:
	var p := Pacing.run()
	for r: Dictionary in p.rows:
		if not Pacing.BANDS.has(r.kind) or r.after_end:
			continue
		if r.kind == "goal" and float(r.took) == 0.0:
			# Met by the planet, or by the last Beacon phase: no work of its own.
			continue
		var band: Array = Pacing.BANDS[r.kind]
		check(float(r.took) >= float(band[0]) and float(r.took) <= float(band[1]), "%s %s took %.1f min, outside %.0f-%.0f min" % [r.kind, r.id, float(r.took) / 60.0, float(band[0]) / 60.0, float(band[1]) / 60.0])
	var band: Array = Pacing.BANDS.run
	check(p.end() >= float(band[0]) and p.end() <= float(band[1]), "the run takes %.1f h" % (p.end() / 3600.0))


## The model is pure: two runs give the same rows.
func test_deterministic() -> void:
	check(Pacing.run().end() == Pacing.run().end(), "two runs differ")


## v11 pacing round: Outhold's share of the run reaches its target, and the model keeps up what the game
## asks along the way: the farm, meals and fuel, the ship drill.
func test_outhold_reaches_its_target() -> void:
	var p := Pacing.run()
	var h := float(p.by_body.get("outhold", 0.0)) / 3600.0
	check(h >= Pacing.TARGET_WORLD, "Outhold takes %.1f h, short of %.0f h" % [h, Pacing.TARGET_WORLD])
	check(p.farm and p.ship_drill, "the farm or the ship drill never came")
	check(p.upkeep > 0.0, "no meals or fuel were kept up")
	check(p.at("build", "farm") < p.at("goal", "travel"), "the farm comes after the first trip")


## The fusion heater stands before the air, not after it (it waited on Cinder's uranium and a tier-3 drill).
func test_fusion_heater_before_the_air() -> void:
	var p := Pacing.run()
	check(p.at("build", "fusion_heater") < p.at("stage", "breathable"), "the fusion heater comes after the air")
	for k: String in ["insect_hive", "fish_farm", "animal_feeder", "heater_3", "vent_3"]:
		var opened := p.at("stage", VoidBuild.PIECES[k].stage)
		check(p.at("build", k) - opened < 3.0 * 3600.0, "%s stands %.1f h after its stage" % [k, (p.at("build", k) - opened) / 3600.0])
