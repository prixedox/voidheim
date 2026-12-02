extends TestCase


func test_the_key_image_is_the_splash() -> void:
	var tex := load("res://art/key_art.png") as Texture2D
	check(tex != null, "no key image (run --capture=key_art and copy it to art/key_art.png)")
	if tex != null:
		check(absf(float(tex.get_width()) / tex.get_height() - 16.0 / 9.0) < 0.01 and tex.get_width() >= 1280, "key image is %dx%d" % [tex.get_width(), tex.get_height()])
	check(ProjectSettings.get_setting("application/boot_splash/image") == "res://art/key_art.png", "the boot splash isn't the key image")


func test_the_circle_of_colour_sits_in_frame() -> void:
	check(Breath.KEY_ART_AIR > 3.0 and Breath.KEY_ART_AIR < Breath.SPOT_RADIUS, "the key image's circle: %.1f m" % Breath.KEY_ART_AIR)
