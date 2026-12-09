extends TestCase


func test_the_accents_keep_their_colour_in_the_grey() -> void:
	for part: String in PilotLook.PARTS:
		check(PilotLook.accent(PilotLook.PARTS[part]) > 0.99, "%s keeps its colour outside air" % part)


func test_the_pale_shell_does_not() -> void:
	check(PilotLook.accent(Color(0.85, 0.82, 0.78)) < 0.01, "the shell greys")
	check(PilotLook.accent(PilotRig.SUIT_COLORS[""]) < 0.01, "the bare suit greys")


func test_the_visor_is_air_and_the_stripes_signal() -> void:
	check(PilotLook.VISOR.g > PilotLook.VISOR.r and PilotLook.VISOR.g > PilotLook.VISOR.b, "mint is green-led")
	check(PilotLook.STRIPE.r > PilotLook.STRIPE.g and PilotLook.STRIPE.g > PilotLook.STRIPE.b, "orange is red-led")


func test_every_player_colour_keeps_its_colour_on_the_stripes() -> void:
	# v14 N2: outside, the grey pass keeps only strong accents; a player's stripes must stay theirs.
	for entry: Array in Lobby.COLORS:
		var c: Color = entry[1]
		var worn := PilotLook.stripe_of(c)
		if c.s < 0.1:
			check(worn == c, "%s (a grey) was tinted to %s" % [entry[0], worn])
			continue
		check(PilotLook.accent(worn) > 0.9, "%s on the stripes keeps only %.2f of its colour outside" % [entry[0], PilotLook.accent(worn)])
		check(absf(worn.h - c.h) < 0.01, "%s changed hue on the stripes" % entry[0])
