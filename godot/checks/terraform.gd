## Terraforming in the real game: the vent is locked on a dead moon; unpowered heaters do nothing and the
## power hint says why; powered heaters raise the index; stages are
## reached in order and open the vent; the sky turns blue and the water rises as the planet comes alive.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if Terraform.ti(main.get("planet")) != 0.0:
		return "a new world's planet isn't dead: %s" % [main.get("planet")]
	player.inventory = {"hand_drill": 1, "iron_ore": 5, "stone": 50, "iron_ingot": 30, "copper_ingot": 10, "plate": 10, "sulphur": 10}
	main.call("_on_craft", "fabricator_kit")
	main.call("_on_place", "fabricator_kit")
	main.set("build_mode", true)
	main.set("_build_kind", "vent")
	player.view_pitch = -1.0
	# The view settles on physics steps (FollowCamera), which headless drawn frames can outrun.
	for f in 10:
		await tree.physics_frame
	if main.call("place_aimed"):
		return "built a vent on a dead moon"
	var why: String = (main.get("hud") as Hud).get("_message").text
	if not why.contains("opens at"):
		return "vent refused for the wrong reason: %s" % why
	var y := 0.0
	for i in 4:
		base.place("device:%d:%d" % [20 + i * 2, 20], "heater", y)
	# Unpowered, the heaters do nothing.
	for f in 5:
		await tree.process_frame
	if float(main.get("power_share")) > 0.0:
		return "heaters had power with no source"
	# v14 PT12: and the game says why, once.
	var save: SaveData = main.get("save")
	if not save.told.has("machine_power"):
		return "unpowered heaters stood idle without the power hint (told %s)" % [save.told]
	var sky: SkyCycle = main.get("sky")
	sky.time = SkyCycle.DAY_SECONDS * 0.5
	for i in 6:
		base.place("fac:%d:22" % (20 + i), "solar_panel", y, {"dir": 0})
	for f in 5:
		await tree.process_frame
	if float(main.get("power_share")) < 1.0:
		return "six panels at noon don't power four heaters: share %s" % main.get("power_share")
	var water_before: float = (main.get("water") as Node3D).position.y
	# Four heaters for 2.4 hours of game time, in big steps.
	for i in 24:
		main.call("_update_planet", 360.0)
	var planet: Dictionary = main.get("planet")
	if not Terraform.reached(planet, "blue_sky"):
		return "four heaters for 2.4 h didn't reach blue sky: TI %s" % Terraform.ti(planet)
	if not main.call("place_aimed"):
		return "vent not placed after the haze stage (TI %s): %s" % [Terraform.ti(planet), (main.get("hud") as Hud).get("_message").text]
	for i in 200:
		main.call("_update_planet", 3600.0)
	planet = main.get("planet")
	var water_after: float = (main.get("water") as Node3D).position.y
	if water_after <= water_before:
		return "water did not rise: %s → %s at TI %s" % [water_before, water_after, Terraform.ti(planet)]
	return ""
