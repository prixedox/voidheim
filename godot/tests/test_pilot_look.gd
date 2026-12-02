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
