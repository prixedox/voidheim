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


func test_host_keeps_only_token_hashes() -> void:
	var t := NetScript.new_token()
	var h := NetScript.token_hash(t)
	check(h.length() == 64 and h != t, "a token's hash is not SHA-256 hex")
	check(NetScript.token_hash(t) == h, "a token hashes differently twice")
	check(NetScript.token_hash(NetScript.new_token()) != h, "two tokens share a hash")


func test_turrets_see_over_the_ground_not_through_it() -> void:
	var gen := TerrainGen.new(7, "outhold")
	var a := Vector3(0, gen.height(0, 0) + 200.0, 0)
	var b := Vector3(40, gen.height(40, 0) + 200.0, 0)
	check(gen.clear_line(a, b), "a line high above the ground is blocked")
	var under := Vector3(20, gen.height(20, 0) - 30.0, 0)
	check(not gen.clear_line(a, under + (under - a)), "a line through the ground is clear")


func test_a_guests_pack_is_bounded_by_a_body() -> void:
	check(Cache.MAX_GUEST_WEIGHT >= VoidPlayer.CARRY_LIMIT, "a guest's pack can't hold a full load")


func test_a_guest_drops_no_more_than_it_last_carried() -> void:
	var net: Node = NetScript.new()
	check(net.guest_drop(5, {"plate": 9}) == {"plate": 9}, "a guest that never said is clamped")
	net.packs[5] = {"plate": 4, "wire": 2}
	check(net.guest_drop(5, {"plate": 9, "circuit": 3}) == {"plate": 4}, "a guest drops more than it carried")
	check(net.guest_drop(5, {"plate": 4, "wire": 2}) == {"wire": 2}, "a dropped stack is dropped twice")
	net.free()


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


func test_a_floating_peer_drift_is_checked() -> void:
	# A peer's copy floats and leans into its drift only on a believable drift (Net._state).
	check(NetScript.valid_drift(0.0) and NetScript.valid_drift(-6.5), "an ordinary drift is refused")
	check(not NetScript.valid_drift(INF) and not NetScript.valid_drift(NAN), "an endless drift passes")
	check(not NetScript.valid_drift(NetScript.MAX_DRIFT + 1.0), "a drift past a jet's top speed passes")


func test_a_peer_state_says_whether_their_jet_burns() -> void:
	# v14 K1: their copy showed their lamp but never their jump jet's flame.
	var args: Array = []
	for m: Dictionary in (NetScript as Script).get_script_method_list():
		if m.name == "_state":
			args = (m.args as Array).map(func(a: Dictionary) -> String: return a.name)
	check(args.has("jet"), "a peer's state carries no jet: %s" % [args])


## v14 M1: a ship's own pilot always reaches it (the host's copy runs ahead of where the pilot says it is);
## anyone else must stand within reach.
func test_a_pilot_always_reaches_its_own_ship() -> void:
	var ship := Vector3(0, 40, 0)
	var lagging := Vector3(0, 0, 0)
	check(Ship.in_reach(ship, 7, lagging, 7), "the pilot, lagging 40 m behind, can't reach its ship")
	check(not Ship.in_reach(ship, 7, lagging, 8), "someone 40 m off reaches another's ship")
	check(not Ship.in_reach(ship, 0, lagging, 8), "someone 40 m off reaches an unflown ship")
	check(Ship.in_reach(ship, 0, Vector3(0, 35, 0), 8), "someone 5 m off can't reach a ship")
