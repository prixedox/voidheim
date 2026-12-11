## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_night
## Playtest round: a night out. A new pilot (the start's pack) stands by the pod at dusk and waits
## there through the night at 8x speed: health, oxygen, heat and what came at it every game minute, and
## what killed it if anything, to /tmp/outhold-playtest/night.txt. 5 m from the pod, in its air: the cold and
## the creatures, not the air running out (300 m out, the air is gone in two game minutes, as designed).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var out := PackedStringArray()
	var sky: Node = main.get("sky")
	var pod: Vector3 = (main.get("pod") as Node3D).global_position
	for far: float in [5.0]:
		sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.78
		var at := Vector2(pod.x + far, pod.z)
		player.global_position = Vector3(at.x, gen.height(at.x, at.y) + 0.3, at.y)
		player.velocity = Vector3.ZERO
		player.vitals = Vitals.new()
		for i in 120:
			await tree.process_frame
		out.append("== %d m from the pod, from %.2f of the day" % [far, fmod(sky.time, SkyCycle.DAY_SECONDS) / SkyCycle.DAY_SECONDS])
		Engine.time_scale = 8.0
		var t_end: float = sky.time + SkyCycle.DAY_SECONDS * 0.5
		var next := 0.0
		var died := ""
		while sky.time < t_end:
			await tree.process_frame
			if sky.time >= next:
				next = sky.time + 60.0
				var near := 0
				for c: Creature in (main.get("creatures") as Array):
					if is_instance_valid(c) and c.global_position.distance_to(player.global_position) < 30.0:
						near += 1
				out.append("  %.2f day  hp %3.0f  o2 %3.0f  heat %5.1f  creatures near %d" % [fmod(sky.time, SkyCycle.DAY_SECONDS) / SkyCycle.DAY_SECONDS, player.vitals.health, player.vitals.oxygen, player.vitals.heat, near])
			if player.dead:
				died = "dead at %.2f of the day: hp %.0f o2 %.0f heat %.1f" % [fmod(sky.time, SkyCycle.DAY_SECONDS) / SkyCycle.DAY_SECONDS, player.vitals.health, player.vitals.oxygen, player.vitals.heat]
				break
		Engine.time_scale = 1.0
		out.append("  " + (died if died != "" else "alive at dawn"))
		if player.dead:
			for i in 600:
				await tree.process_frame
				if not player.dead:
					break
	print("night ", "\n night ".join(out))
	var f := FileAccess.open("/tmp/outhold-playtest/night.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""
