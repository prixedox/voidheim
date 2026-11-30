extends TestCase

const NetScript := preload("res://tools/net.gd")


func test_well_formed_moves_pass() -> void:
	check(NetScript.valid_move(["swing", 3, 2, 0.0, 0.0]), "a combo chop is refused")
	check(NetScript.valid_move(["dodge", 9, 0, 0.6, -0.8]), "a dodge is refused")
	check(NetScript.valid_move(["", 0, 0, 0, 0]), "no move yet is refused")


func test_malformed_moves_are_refused() -> void:
	check(not NetScript.valid_move(["teleport", 1, 0, 0.0, 0.0]), "an unknown move passes")
	check(not NetScript.valid_move(["swing", 1, 7, 0.0, 0.0]), "a combo step past the chop passes")
	check(not NetScript.valid_move(["dodge", 1, 0, 50.0, 0.0]), "a dodge 50 long passes")
	check(not NetScript.valid_move(["swing", 1, 0]), "a short move passes")
	check(not NetScript.valid_move([1, "x", 0, 0.0, 0.0]), "wrong types pass")


func test_only_shields_strap_on() -> void:
	check(NetScript.valid_shield("") and NetScript.valid_shield("cobalt_shield"), "a shield or none is refused")
	check(not NetScript.valid_shield("iron_blade") and not NetScript.valid_shield("bogus"), "a non-shield straps on")


func test_only_suits_are_worn() -> void:
	check(NetScript.valid_suit("") and NetScript.valid_suit("hide_suit") and NetScript.valid_suit("iridium_suit"), "a suit or none is refused")
	check(not NetScript.valid_suit("iron_shield") and not NetScript.valid_suit("bogus"), "a non-suit is worn")


func test_player_keys_fit_a_save() -> void:
	check(NetScript.valid_key(1) and NetScript.valid_key(NetScript.KEY_TOP - 1), "a key in range is refused")
	check(not NetScript.valid_key(0) and not NetScript.valid_key(-3) and not NetScript.valid_key(NetScript.KEY_TOP), "a key out of range passes")


func test_host_tokens_are_secret_and_checked() -> void:
	var a := NetScript.new_token()
	check(NetScript.valid_token(a), "a fresh token is refused: %s" % a)
	check(a != NetScript.new_token(), "two fresh tokens are the same")
	check(not NetScript.valid_token("") and not NetScript.valid_token(2222) and not NetScript.valid_token("zz" + a.substr(2)) and not NetScript.valid_token(a + "0"), "a malformed token passes")


func test_progress_from_the_host_is_checked() -> void:
	var ok := {"milestone": 2, "milestone_paid": {"circuit": 5}, "beacon": 1, "beacon_paid": {}}
	check(NetScript.valid_progress(ok), "well-formed progress is refused")
	check(NetScript.valid_progress({"milestone": Milestones.TIERS.size(), "milestone_paid": {}, "beacon": Beacon.PHASES.size(), "beacon_paid": {}}), "finished progress is refused")
	var bad := [
		null,
		{"milestone": 2, "milestone_paid": {"circuit": 5}, "beacon": 1},
		{"milestone": -1, "milestone_paid": {}, "beacon": 0, "beacon_paid": {}},
		{"milestone": Milestones.TIERS.size() + 1, "milestone_paid": {}, "beacon": 0, "beacon_paid": {}},
		{"milestone": 0, "milestone_paid": {}, "beacon": Beacon.PHASES.size() + 1, "beacon_paid": {}},
		{"milestone": 1.5, "milestone_paid": {}, "beacon": 0, "beacon_paid": {}},
		{"milestone": 0, "milestone_paid": {"plate": 999}, "beacon": 0, "beacon_paid": {}},
		{"milestone": 0, "milestone_paid": {"circuit": 1}, "beacon": 0, "beacon_paid": {}},
		{"milestone": 0, "milestone_paid": {"bogus": 1}, "beacon": 0, "beacon_paid": {}},
		{"milestone": 0, "milestone_paid": {}, "beacon": 0, "beacon_paid": {"steel": -4}},
		{"milestone": Milestones.TIERS.size(), "milestone_paid": {"plate": 1}, "beacon": 0, "beacon_paid": {}},
	]
	for p: Variant in bad:
		check(not NetScript.valid_progress(p), "malformed progress passes: %s" % [p])
