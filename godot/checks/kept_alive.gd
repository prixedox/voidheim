## Keeping a finished world alive, in the real game: the planet panel counts the days kept, and a dust
## storm on a world kept long enough clogs a solar panel offline and says so.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var save: SaveData = main.get("save")
	var sky: SkyCycle = main.get("sky")
	var base: Base = main.get("base")
	var planet: Dictionary = main.get("planet")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# A storm window late enough that the world has been kept 30 days (pressure at its ceiling) and the
	# seed has it wear a machine.
	var w := floori((SkyCycle.DAY_SECONDS * 40.0) / VoidWeather.WINDOW)
	while not VoidWeather.storm_window(save.world_seed, w, planet) or VoidWeather.storm_window(save.world_seed, w - 1, planet) or not Pressure.storm_wears(save.world_seed, w, Pressure.MAX):
		w += 1
	save.goal = Goals.LIST.size()
	save.kept_since = w * VoidWeather.WINDOW - SkyCycle.DAY_SECONDS * 30.0
	base.place("fac:30:30", "solar_panel", 0.0, {"dir": 0})
	sky.time = w * VoidWeather.WINDOW - 5.0
	await tree.create_timer(1.5).timeout
	var panel_text: String = (main.get("hud") as Hud).get("_planet").text
	if not panel_text.contains("Kept alive: day 30"):
		return "the planet panel doesn't count the days kept: %s" % panel_text
	if base.is_offline("fac:30:30"):
		return "the panel went offline before the storm"
	sky.time = (w + 0.5) * VoidWeather.WINDOW
	await tree.create_timer(0.5).timeout
	if not base.is_offline("fac:30:30"):
		return "a storm on a world kept 30 days didn't clog the only solar panel"
	var said: String = ((main.get("hud") as Hud).get("_message") as Label).text
	if not said.contains("storm clogged"):
		return "the clogged panel went unannounced (message: %s)" % said
	return ""
