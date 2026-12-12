extends TestCase
## I8's kinds: borers, spitters, pack hounds and a thief, spread over every world's regions.

const NEW := ["dune_borer", "rag_scuttler", "slag_spitter", "cinder_hound", "rime_howler", "frost_borer", "spore_spitter", "hulk_sentry"]


func test_every_world_gets_new_kinds_in_its_regions() -> void:
	check(Creatures.DEFS.size() >= 26, "only %d creature kinds" % Creatures.DEFS.size())
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		var regions := {}
		for region: int in TerrainGen.Region.values():
			for kind: String in Creatures.for_region(region, false, body):
				if NEW.has(kind):
					regions[region] = true
		check(regions.size() >= 2, "%s has I8 kinds in only %d regions" % [body, regions.size()])


func test_every_kind_has_a_body_to_wear() -> void:
	for kind: String in Creatures.DEFS:
		check(Creatures.shape(kind) in ["crawler", "stalker", "glider", "grazer", "queen", "titan", "wyrm"], "%s wears %s" % [kind, Creatures.shape(kind)])
		check(Creature.TONES.has(kind), "%s has no tone" % kind)
	for kind: String in ["dune_borer", "frost_borer", "rag_scuttler", "slag_spitter", "spore_spitter", "hulk_sentry"]:
		check(Creatures.shape(kind) == "crawler", "%s isn't built as a crawler" % kind)
		if not Creatures.DEFS[kind].get("passive", false):
			# Spitters gurgle and borers grind (v11 feel round); other crawlers chitter.
			var want := "windup_spitter" if Creatures.DEFS[kind].has("spit") else "windup_borer" if Creatures.DEFS[kind].get("burrower", false) else "windup_crawler"
			check(Creatures.windup_sound(kind) == want, "%s winds up with %s, not %s" % [kind, Creatures.windup_sound(kind), want])
	for kind: String in ["cinder_hound", "rime_howler"]:
		check(Creatures.shape(kind) == "stalker", "%s isn't built as a stalker" % kind)
	# The old kinds keep their bodies.
	check(Creatures.shape("crawler") == "crawler" and Creatures.shape("vine_stalker") == "stalker" and Creatures.shape("canopy_glider") == "glider", "old bodies moved")
	check(Creatures.shape("ember_titan") == "titan" and Creatures.shape("rime_wyrm") == "wyrm" and Creatures.shape("bloom_mother") == "queen", "boss bodies moved")


func test_a_borer_always_tunnels_but_not_from_underfoot() -> void:
	for roll: float in [0.0, 0.5, 0.99]:
		check(Creatures.burrows("dune_borer", Creatures.BORER_MIN_DIST + 1.0, roll), "a borer didn't burrow on roll %.2f" % roll)
	check(not Creatures.burrows("dune_borer", Creatures.BORER_MIN_DIST - 1.0, 0.0), "a borer burrowed from underfoot")
	check(not Creatures.burrows("slag_spitter", 20.0, 0.0), "a spitter burrowed")


func test_a_tunneller_surfaces_well_inside_its_strike() -> void:
	# v14 PT10: it came up at 1.2 of its reach, a tenth of a metre inside its strike's 1.25; a pilot's blows as
	# it heaved up knocked it out of reach, and a borer never once hurt a pilot who stood and fought it.
	for kind: String in Creatures.DEFS:
		var def: Dictionary = Creatures.DEFS[kind]
		if not (def.get("burrower", false) or Creatures.is_crawler(kind)):
			continue
		var up := float(def.reach) * Creatures.SURFACE_REACH
		check(Creatures.surfaces(def, up - 0.01) and not Creatures.surfaces(def, up + 0.01), "%s surfaces at the wrong distance" % kind)
		# Three blows of a starting drill (10) knock it back as it heaves up, and it still reaches.
		var shoved := 3.0 * pow(VoidCombat.knockback(10.0, float(def.size)), 2.0) / 60.0
		check(Creatures.strike_lands(def, Vector3(0, 0, up + shoved + 0.1), Vector3.BACK), "%s surfaces too far off to strike after a few blows (%.2f m)" % [kind, up + shoved])


func test_packs_hunt_together_and_the_rest_alone() -> void:
	for roll: float in [0.0, 0.5, 0.99]:
		var day := Creatures.band_size("cinder_hound", false, roll)
		check(day >= Creatures.PACK_SIZE.x and day <= Creatures.PACK_SIZE.y, "a hound pack of %d by day" % day)
		check(Creatures.band_size("rime_howler", true, roll) == day + 1, "no bigger pack at night")
		for kind: String in ["dune_borer", "slag_spitter", "hulk_sentry", "rag_scuttler"]:
			check(Creatures.band_size(kind, true, roll) == 1, "%s comes in a band" % kind)


func test_a_glob_lands_where_you_stood_and_a_step_dodges_it() -> void:
	var d: Dictionary = Creatures.DEFS.slag_spitter
	check(Creatures.spit_reaches(d, float(d.spit.range) - 0.5) and not Creatures.spit_reaches(d, float(d.spit.range) + 0.5), "spit range")
	check(not Creatures.spit_reaches(Creatures.DEFS.crawler, 3.0), "a crawler spits")
	var from := Vector3(0, 1, 0)
	var to := Vector3(0, 0, 12)
	check(Creatures.glob_at(from, to, 0.0).is_equal_approx(from) and Creatures.glob_at(from, to, 1.0).is_equal_approx(to), "a glob doesn't fly mouth to mark")
	check(Creatures.glob_at(from, to, 0.5).y > 2.0, "a glob flies flat: %s" % Creatures.glob_at(from, to, 0.5))
	# Fair: from its full range a glob is in the air long enough to step out of its splash.
	var flight := Creatures.glob_time(d, from, Vector3(0, 0, float(d.spit.range)))
	check(flight >= 0.6, "a glob from range lands in %.2f s" % flight)
	check(Creatures.glob_hits(d, to, to + Vector3(0.5, 1.0, 0)), "a glob misses who stays put")
	check(not Creatures.glob_hits(d, to, to + Vector3(float(d.spit.splash) + 0.3, 0, 0)), "a glob hits who stepped aside")
	for kind: String in Creatures.DEFS:
		if Creatures.DEFS[kind].has("spit"):
			check(float(Creatures.DEFS[kind].windup) >= 0.8, "%s throws after only %s s" % [kind, Creatures.DEFS[kind].windup])


func test_a_thief_takes_the_biggest_stack_and_never_fights() -> void:
	check(Creatures.steal({"iron_ore": 4, "copper_ore": 9, "stone": 2}) == {"copper_ore": 9}, "didn't take the biggest stack")
	check(Creatures.steal({"stone": 5, "ice": 5}) == {"ice": 5}, "a tie isn't settled by name")
	check(Creatures.steal({}).is_empty(), "stole from an empty pack")
	var d: Dictionary = Creatures.DEFS.rag_scuttler
	check(d.get("thief", false) and d.get("passive", false) and float(d.damage) == 0.0, "the scuttler fights: %s" % [d])
	check(Creatures.windup_sound("rag_scuttler") == "", "the scuttler winds up")


## v11 more creatures: every world gets a kind of a family it lacked, worn on a body already modelled.
func test_each_world_gets_a_family_it_lacked() -> void:
	check(Creatures.DEFS.size() >= 32, "only %d creature kinds" % Creatures.DEFS.size())
	var want := {"dust_kite": ["outhold", "flies"], "grit_spitter": ["outhold", "spit"], "ash_kite": ["cinder", "flies"],
		"snow_lurker": ["rime", "lurk"], "thorn_hound": ["verdance", "pack"], "drift_borer": ["shard_belt", "burrower"]}
	for kind: String in want:
		var d: Dictionary = Creatures.DEFS[kind]
		check(d.get("body", "outhold") == want[kind][0], "%s lives on %s" % [kind, d.get("body", "outhold")])
		check(d.has(want[kind][1]), "%s lacks %s" % [kind, want[kind][1]])
		check(Creature.TONES.has(kind) and Creature.EYES.has(kind), "%s has no tone or eyes" % kind)
		var found := false
		for region: int in TerrainGen.Region.values():
			found = found or Creatures.for_region(region, false, want[kind][0]).has(kind)
		check(found, "%s spawns nowhere" % kind)
		for item: String in d.drops:
			check(Items.DEFS.has(item), "%s drops unknown %s" % [kind, item])
	check(Creatures.shape("dust_kite") == "glider" and Creatures.shape("snow_lurker") == "stalker" and Creatures.shape("drift_borer") == "crawler", "new kinds wear the wrong bodies")
	# Vaults keep their hand-to-hand guards only: the flyers, spitter, lurker and borer stay out.
	check(not Creatures.vault_guards("outhold").has("dust_kite") and not Creatures.vault_guards("outhold").has("grit_spitter"), "an Outhold flyer or spitter guards a vault")
	check(not Creatures.vault_guards("rime").has("snow_lurker") and not Creatures.vault_guards("shard_belt").has("drift_borer"), "a lurker or borer guards a vault")
	check(Creatures.vault_guards("verdance").has("thorn_hound"), "the thorn hound doesn't guard Verdance's vaults")


## Field notes name the creatures I8 and the new families brought, each on its own world, so a reader
## learns what each does before meeting it.
func test_field_notes_name_the_creatures() -> void:
	for kind: String in ["dune_borer", "rag_scuttler", "slag_spitter", "cinder_hound", "rime_howler", "frost_borer", "spore_spitter", "hulk_sentry", "dust_kite", "grit_spitter", "ash_kite", "snow_lurker", "thorn_hound", "drift_borer"]:
		var def: Dictionary = Creatures.DEFS[kind]
		var named := false
		for id: String in HolderLogs.NOTES:
			var note: Array = HolderLogs.NOTES[id]
			if String(note[2]).contains(String(def.name)) and note[0] == def.get("body", "outhold"):
				named = true
		check(named, "no field note on %s names the %s" % [def.get("body", "outhold"), def.name])


func test_walls_keep_out_a_creature_outside() -> void:
	# v14 PT18: a spitter outside a farm room threw its globs over the roof and wore a pilot inside down to death.
	check(Creatures.walled_off(true, false), "a creature outside reached prey in a sealed room")
	check(not Creatures.walled_off(true, true), "a creature in the room with you couldn't reach you")
	check(not Creatures.walled_off(false, false) and not Creatures.walled_off(false, true), "prey in the open was out of reach")
