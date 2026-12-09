extends TestCase

## v12 T5: the co-op lobby's rules (Lobby), the settings that carry a player's name and colour, and the
## host's word on boss specials as a guest checks it (BossFx.valid).


func test_names_are_cleaned_and_capped() -> void:
	check(Lobby.clean_name("  Ada   Vex ") == "Ada Vex", "spaces weren't squeezed: '%s'" % Lobby.clean_name("  Ada   Vex "))
	check(Lobby.clean_name("[b]Boss[/b]<script>") == "bBossbscript", "markup got through: '%s'" % Lobby.clean_name("[b]Boss[/b]<script>"))
	check(Lobby.clean_name("x".repeat(40)).length() == Lobby.NAME_MAX, "a long name wasn't cut")
	check(Lobby.clean_name("Žofie") == "Žofie", "an accented name lost its letters")
	check(Lobby.clean_name("   ") == "", "a blank name kept something")
	check(Lobby.clean_name(42) == "", "a number passed as a name")
	check(Lobby.valid_name("Pilot") and not Lobby.valid_name(" Pilot") and not Lobby.valid_name(""), "valid_name is off")


func test_names_are_made_unique() -> void:
	check(Lobby.unique_name("Ada", []) == "Ada", "a free name changed")
	check(Lobby.unique_name("ada", ["Ada"]) == "ada 2", "a taken name (any case) wasn't numbered: %s" % Lobby.unique_name("ada", ["Ada"]))
	check(Lobby.unique_name("Ada", ["Ada", "Ada 2"]) == "Ada 3", "the next number was skipped")
	check(Lobby.unique_name("<<>>", []) == "Pilot", "an empty name had no stand-in")
	var taken := ["Ada"]
	for i in range(2, Lobby.SUFFIX_TRIES + 2):
		taken.append("Ada %d" % i)
	check(Lobby.unique_name("Ada", taken) == "", "a name past every try was let in")


func test_colours_addresses_and_ports() -> void:
	check(Lobby.valid_color(0) and Lobby.valid_color(Lobby.COLORS.size() - 1), "a colour in the list was refused")
	check(not Lobby.valid_color(-1) and not Lobby.valid_color(Lobby.COLORS.size()) and not Lobby.valid_color("1"), "a colour outside the list passed")
	check(Lobby.color_of(99) == Lobby.COLORS[0][1], "a bad colour didn't fall back to the first")
	for good: String in ["192.168.1.20", "localhost", "my-host.lan", "::1"]:
		check(Lobby.valid_address(good), "%s was refused" % good)
	for bad: String in ["", "a b", "host:24560", "http://x", "-..", "a..b"]:
		check(not Lobby.valid_address(bad), "%s passed as an address" % bad)
	check(Lobby.valid_port(24560) and not Lobby.valid_port(80) and not Lobby.valid_port(70000), "port bounds are off")
	check(Lobby.split_host("10.0.0.2:24560") == ["10.0.0.2", 24560], "split_host: %s" % [Lobby.split_host("10.0.0.2:24560")])
	check(Lobby.split_host("nope").is_empty() and Lobby.split_host("x:12").is_empty(), "split_host kept nonsense")


func test_recent_hosts_newest_first() -> void:
	var seen := {"a.lan:24560": 100, "b.lan:24560": 300, "bad": 999, "c.lan:24561": 200}
	check(Lobby.recent(seen) == ["b.lan:24560", "c.lan:24561", "a.lan:24560"], "recent: %s" % [Lobby.recent(seen)])
	var many := {}
	for i in 10:
		many["h%d.lan:24560" % i] = i
	check(Lobby.recent(many).size() == Lobby.RECENT_MAX, "the list grew past its cap")


func test_roster_and_ping() -> void:
	var ok := {1: {"name": "Ada", "color": 2, "ping": 0, "host": true}, 77: {"name": "Bo", "color": 0, "ping": 45, "host": false}}
	check(Lobby.valid_roster(ok), "a good roster was refused")
	check(not Lobby.valid_roster({1: {"name": "<b>", "color": 0, "ping": 0, "host": true}}), "a raw name passed in a roster")
	check(not Lobby.valid_roster({1: {"name": "Ada", "color": 50, "ping": 0, "host": true}}), "a bad colour passed in a roster")
	check(not Lobby.valid_roster("roster"), "a string passed as a roster")
	check(Lobby.ping_text(-1) == "—" and Lobby.ping_text(42) == "42 ms", "ping text is off")
	check(Lobby.ping_color(30) != Lobby.ping_color(300), "fine and bad pings look alike")


func test_settings_keep_name_and_colour() -> void:
	var r := VoidSettings.parse("name=Ada Vex\ncolor=3\n")
	check(r.errors.is_empty() and r.settings.name == "Ada Vex" and r.settings.color == 3, "name and colour didn't load: %s" % [r])
	var bad := VoidSettings.parse("name=<x>\ncolor=40\n")
	check(bad.settings.name == VoidSettings.DEFAULTS.name and bad.settings.color == VoidSettings.DEFAULTS.color, "bad values were kept")
	check(bad.errors.size() == 2, "bad values weren't reported: %s" % [bad.errors])
	var old := VoidSettings.parse("quality=low\n")
	check(old.settings.name == "Pilot" and old.settings.color == 0, "an older file didn't take the defaults")
	check(VoidSettings.parse(VoidSettings.format(r.settings)).settings == r.settings, "name and colour don't survive a round trip")


func test_boss_fx_from_the_host_are_checked() -> void:
	var c := Color(1, 0.4, 0.2)
	check(BossFx.valid({"k": "ring", "at": Vector3(1, 2, 3), "r": 6.0, "t": 1.2, "c": c}), "a ring was refused")
	check(BossFx.valid({"k": "lane", "at": Vector3.ZERO, "dir": Vector3(0, 0, 1), "len": 30.0, "w": 5.0, "t": 1.0, "c": c}), "a lane was refused")
	check(BossFx.valid({"k": "bolts", "at": Vector3.ZERO, "dirs": [Vector3(1, 0, 0), Vector3(0, 0, 1)], "range": 40.0, "c": c}), "bolts were refused")
	check(BossFx.valid({"k": "turn", "at": Vector3.ZERO, "c": c, "line": "It rages!"}), "a turn was refused")
	check(not BossFx.valid({"k": "nuke", "at": Vector3.ZERO, "c": c}), "an unknown kind passed")
	check(not BossFx.valid({"k": "ring", "at": Vector3(INF, 0, 0), "r": 6.0, "t": 1.0, "c": c}), "a ring at infinity passed")
	check(not BossFx.valid({"k": "ring", "at": Vector3.ZERO, "r": 9999.0, "t": 1.0, "c": c}), "a ring the size of a world passed")
	var dirs := []
	for i in BossFx.MAX_BOLTS + 1:
		dirs.append(Vector3(1, 0, 0))
	check(not BossFx.valid({"k": "bolts", "at": Vector3.ZERO, "dirs": dirs, "range": 40.0, "c": c}), "a flood of bolts passed")


func test_a_tag_shows_the_roster_name_and_colour() -> void:
	var t := Lobby.tag({"name": "  Vera  ", "color": 1}, 7)
	check(t.name == "Vera", "the tag reads '%s'" % t.name)
	check(t.color == Lobby.COLORS[1][1], "the tag is %s, not ice blue" % t.color)


func test_a_tag_before_the_roster_names_the_peer() -> void:
	var t := Lobby.tag({}, 7)
	check(t.name == "Player 7", "with no roster entry the tag reads '%s'" % t.name)
	check(t.color == Lobby.COLORS[0][1], "with no roster entry the tag isn't the first colour")
	check(Lobby.tag({"name": "", "color": 99}, 3).name == "Player 3", "an empty name isn't replaced")
