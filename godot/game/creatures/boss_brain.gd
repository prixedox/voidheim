## A boss fight's second brain (v12), beside the boss's own (Creature): it turns the boss through the
## phases of Bosses.FIGHTS as its health falls, throws its specials between its blows (each painted on the
## ground first: a ring, a wide ring round it, a lane, a fan of bolts, its small fry rising), keeps it in
## its arena, heals it when everyone has left, and drives the war drums. Runs where the boss is real (the
## host or a lone player); a special's blows reach guests as the boss's own do (Net.send_struck).
class_name BossBrain
extends Node3D

## A bolt this close (m) to a player strikes them.
const BOLT_HIT := 1.3
## How hard a ground warning glows at the end of its telegraph.
const MARK_ALPHA := 0.75

var main: Node
var boss: Creature
var kind: String
var lair: Vector3
var phase := 0
var _color: Color
var _next := 6.0
var _special := ""
var _t := 0.0
var _a := {}
var _aim := Vector3.ZERO
var _dir := Vector3.FORWARD
var _from := Vector3.ZERO
var _went := 0.0
var _struck := {}
var _mark: Decal
var _bolts: Array[Dictionary] = []
var _arena: MeshInstance3D
var _away := 0.0
var _drums := 0.0
var _rng := RandomNumberGenerator.new()


func _init(for_main: Node, for_boss: Creature, at_lair: Vector3) -> void:
	main = for_main
	boss = for_boss
	kind = for_boss.kind
	lair = at_lair
	_color = Bosses.FIGHTS[kind].color
	_rng.seed = hash([kind, for_boss.cid])


func _ready() -> void:
	# The arena: a faint wall of light round the lair while the fight is on.
	var wall := CylinderMesh.new()
	wall.top_radius = Bosses.ARENA
	wall.bottom_radius = Bosses.ARENA
	wall.height = 7.0
	wall.radial_segments = 96
	wall.cap_top = false
	wall.cap_bottom = false
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(_color, 0.07)
	_arena = MeshInstance3D.new()
	_arena.mesh = wall
	_arena.material_override = glow
	_arena.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arena.position = Vector3(lair.x, lair.y + 2.5, lair.z)
	add_child(_arena)
	_next = float(Bosses.FIGHTS[kind].phases[0].every) * 0.6


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or boss.state == Creature.State.DEAD:
		_end()
		return
	_drums = move_toward(_drums, 1.0 if boss.state != Creature.State.WANDER else 0.3, delta * 0.5)
	main.audio.loop_level("war_drums", _drums)
	main.audio.loop_rate("war_drums", 1.0 + 0.08 * phase)
	if boss.process_mode == Node.PROCESS_MODE_DISABLED:
		# Posed for a capture: held still.
		return
	_turn()
	_keep_arena(delta)
	_fly_bolts(delta)
	if _special != "":
		_run_special(delta)
	elif boss.state != Creature.State.WANDER and boss.state != Creature.State.STAGGER:
		_next -= delta
		if _next <= 0.0 and (boss.state == Creature.State.CHASE or boss.state == Creature.State.RECOVER):
			_begin(Bosses.special(kind, phase, _rng.randf()))


## The boss's health past its next phase's mark: it turns, faster and fiercer, with a roar.
func _turn() -> void:
	var p := Bosses.phase(kind, boss.hp / maxf(boss.max_hp, 1.0))
	if p <= phase:
		return
	phase = p
	boss.def = Bosses.phase_def(kind, Creatures.DEFS[kind], p)
	var line: String = Bosses.FIGHTS[kind].phases[p].line
	if line != "":
		main.hud.message(line)
	_net().send_boss_fx({"k": "turn", "at": boss.global_position, "c": _color, "line": line})
	main.audio.play("boss_roar", boss.global_position + Vector3(0, 2, 0), 4.0)
	Effects.burst(main, boss.global_position + Vector3(0, 1.5, 0), _color, 60)
	_shake_near(boss.global_position, 0.7, 40.0)
	_next = minf(_next, 1.5)


## Players in the fight: [node, peer id] (0 for this one), the dead left out.
func _players() -> Array:
	var out := []
	if not main.player.dead:
		out.append([main.player, 0])
	for id: int in main._puppets:
		var p: Node3D = main._puppets[id]
		if p.visible:
			out.append([p, id])
	return out


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## A special's blow on player `id`: this one takes it as a creature's blow, a guest is told.
func _hit(id: int, damage: float) -> void:
	if id == 0:
		main._take_blow(boss.cid, damage)
	else:
		_net().send_struck(id, boss.cid, damage)


func _shake_near(at: Vector3, amount: float, reach: float) -> void:
	var d := at.distance_to(main.player.global_position)
	if d < reach:
		main.player.shake(amount * (1.0 - d / reach))


## The boss stays in its arena; with no one in it for a while it goes home and heals.
func _keep_arena(delta: float) -> void:
	var anyone := false
	for p: Array in _players():
		if not Bosses.outside(_flat(lair), _flat((p[0] as Node3D).global_position)):
			anyone = true
	_away = 0.0 if anyone else _away + delta
	var strayed := Bosses.outside(_flat(lair), _flat(boss.global_position))
	if _special == "" and (strayed or _away > Bosses.RESET_AFTER):
		var to := lair - boss.global_position
		to.y = 0.0
		if to.length() > 3.0:
			boss.held = true
			boss.held_speed = float(boss.def.speed)
			_step(to.normalized() * float(boss.def.speed) * delta)
			boss.rotation.y = atan2(to.x, to.z)
		else:
			boss.held = false
		if _away > Bosses.RESET_AFTER:
			boss.hp = minf(boss.max_hp, boss.hp + boss.max_hp * Bosses.REGEN * delta)
	elif _special == "" and boss.held:
		boss.held = false


func _step(by: Vector3) -> void:
	var at := boss.global_position + by
	boss.global_position = Vector3(at.x, boss.ground_at(at.x, at.z), at.z)


## The nearest player in the arena, or null.
func _quarry() -> Node3D:
	var best: Node3D = null
	for p: Array in _players():
		var n: Node3D = p[0]
		if Bosses.outside(_flat(lair), _flat(n.global_position)):
			continue
		if best == null or n.global_position.distance_to(boss.global_position) < best.global_position.distance_to(boss.global_position):
			best = n
	return best


func _begin(name: String) -> void:
	var quarry := _quarry()
	if quarry == null:
		_next = 2.0
		return
	_special = name
	_a = Bosses.attack(kind, name)
	_t = 0.0
	_went = 0.0
	_struck = {}
	boss.held = true
	boss.held_speed = 0.0
	_from = boss.global_position
	_dir = quarry.global_position - boss.global_position
	_dir.y = 0.0
	_dir = _dir.normalized() if _dir.length() > 0.1 else -boss.global_basis.z
	boss.rotation.y = atan2(_dir.x, _dir.z)
	var tele := float(_a.telegraph)
	match name:
		"slam":
			_aim = quarry.global_position
			_mark = _ring(_aim, float(_a.radius))
			_net().send_boss_fx({"k": "ring", "at": _aim, "r": float(_a.radius), "t": tele, "c": _color})
		"quake":
			_aim = boss.global_position
			_mark = _ring(_aim, float(_a.radius))
			_net().send_boss_fx({"k": "ring", "at": _aim, "r": float(_a.radius), "t": tele, "c": _color})
		"charge":
			_mark = _lane(_from, _dir, float(_a.length), float(_a.width))
			_net().send_boss_fx({"k": "lane", "at": _from, "dir": _dir, "len": float(_a.length), "w": float(_a.width), "t": tele, "c": _color})
		"volley":
			_mark = _ring(boss.global_position, 2.5)
			_net().send_boss_fx({"k": "ring", "at": boss.global_position, "r": 2.5, "t": tele, "c": _color})
		"summon":
			_mark = _ring(boss.global_position, 6.0)
			_net().send_boss_fx({"k": "ring", "at": boss.global_position, "r": 6.0, "t": tele, "c": _color})
	main.audio.play("windup_boss", boss.global_position + Vector3(0, 1.5, 0), 3.0)


func _run_special(delta: float) -> void:
	_t += delta
	var tele := float(_a.telegraph)
	if _t < tele:
		if _mark != null:
			_mark.modulate = Color(_color, MARK_ALPHA * (0.35 + 0.65 * _t / tele) * (0.8 + 0.2 * sin(_t * 18.0)))
		return
	match _special:
		"slam", "quake":
			for p: Array in _players():
				if Bosses.in_ring(_flat(_aim), float(_a.radius), _flat((p[0] as Node3D).global_position)):
					_hit(p[1], float(_a.damage))
			Effects.burst(main, _aim + Vector3(0, 0.3, 0), _color, 50)
			Effects.dust(main, _aim, boss.dust_color, float(_a.radius) * 0.6)
			main.audio.play("impact", _aim, 2.0)
			_shake_near(_aim, 0.8, float(_a.radius) * 3.0)
			_finish()
		"charge":
			boss.held_speed = float(_a.speed)
			var step := float(_a.speed) * delta
			_went += step
			_step(_dir * step)
			for p: Array in _players():
				var n: Node3D = p[0]
				if not _struck.has(p[1]) and _flat(n.global_position).distance_to(_flat(boss.global_position)) < float(_a.width) * 0.5 + float(boss.def.size) * 0.4:
					_struck[p[1]] = true
					_hit(p[1], float(_a.damage))
			if int(_went / 3.0) != int((_went - step) / 3.0):
				Effects.dust(main, boss.global_position, boss.dust_color, 1.5)
			if _went >= float(_a.length) or Bosses.outside(_flat(lair), _flat(boss.global_position)):
				_shake_near(boss.global_position, 0.5, 20.0)
				_finish()
		"volley":
			var mouth := boss.global_position + Vector3(0, float(boss.def.size) * 0.7, 0)
			var dirs: Array = []
			for d: Vector2 in Bosses.fan(Vector2(_dir.x, _dir.z), int(_a.count), float(_a.spread)):
				_bolts.append({"node": _bolt(mouth), "dir": Vector3(d.x, 0, d.y), "left": float(_a.range), "damage": float(_a.damage)})
				dirs.append(Vector3(d.x, 0, d.y))
			_net().send_boss_fx({"k": "bolts", "at": mouth, "dirs": dirs, "range": float(_a.range), "c": _color})
			main.audio.play("glob_spit", mouth, 3.0)
			_finish()
		"summon":
			var minion: String = Main.MINIONS.get(kind, "")
			if minion != "":
				for i in int(_a.count):
					var a := TAU * i / float(_a.count) + _rng.randf() * 0.5
					var at := boss.global_position + Vector3(cos(a), 0, sin(a)) * 5.0
					main.spawn_creature(minion, at)
					Effects.dust(main, at, boss.dust_color, 2.0)
			main.audio.play("rumble", boss.global_position, 2.0)
			_finish()


func _finish() -> void:
	if _mark != null:
		_mark.queue_free()
		_mark = null
	_special = ""
	boss.held = false
	var every := float(Bosses.FIGHTS[kind].phases[phase].every)
	_next = every * _rng.randf_range(0.8, 1.2)


func _fly_bolts(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		var n: Node3D = b.node
		var step := float(Bosses.SPECIALS.volley.speed) * delta
		n.global_position += (b.dir as Vector3) * step
		var ground := boss.ground_at(n.global_position.x, n.global_position.z) if is_instance_valid(boss) else n.global_position.y - 1.0
		n.global_position.y = maxf(n.global_position.y - delta * 1.5, ground + 0.6)
		b.left = float(b.left) - step
		var gone := float(b.left) <= 0.0
		for p: Array in _players():
			var body: Vector3 = (p[0] as Node3D).global_position
			if not gone and _flat(body).distance_to(_flat(n.global_position)) < BOLT_HIT and absf(n.global_position.y - body.y - 0.9) < 1.6:
				_hit(p[1], float(b.damage))
				gone = true
		if gone:
			Effects.burst(main, n.global_position, _color, 14)
			n.queue_free()
			_bolts.remove_at(i)


func _bolt(at: Vector3) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = _color
	glow.emission_enabled = true
	glow.emission = _color
	glow.emission_energy_multiplier = 3.0
	var m := MeshInstance3D.new()
	m.mesh = sphere
	m.material_override = glow
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = at
	return m


## A warning ring of `radius` painted on the ground at `at`.
func _ring(at: Vector3, radius: float) -> Decal:
	var d := Decal.new()
	d.texture_albedo = BossBrain._ring_texture()
	d.size = Vector3(radius * 2.0, 10.0, radius * 2.0)
	d.modulate = Color(_color, 0.0)
	d.albedo_mix = 1.0
	add_child(d)
	d.global_position = at + Vector3(0, 2.0, 0)
	return d


## A warning lane `length` by `width` painted on the ground from `from` along `dir`.
func _lane(from: Vector3, dir: Vector3, length: float, width: float) -> Decal:
	var d := Decal.new()
	d.texture_albedo = BossBrain._lane_texture()
	d.size = Vector3(width, 12.0, length)
	d.modulate = Color(_color, 0.0)
	add_child(d)
	d.global_position = from + dir * length * 0.5 + Vector3(0, 2.0, 0)
	d.rotation.y = atan2(dir.x, dir.z)
	return d


static var _ring_tex: ImageTexture
static var _lane_tex: ImageTexture


## A ring: a bright rim round a faint fill, with a pulse band inside.
static func _ring_texture() -> ImageTexture:
	if _ring_tex != null:
		return _ring_tex
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var r := Vector2(x + 0.5 - size / 2.0, y + 0.5 - size / 2.0).length() / (size / 2.0)
			var a := 0.0
			if r <= 1.0:
				a = 0.22 + 0.78 * clampf(1.0 - absf(r - 0.94) / 0.06, 0.0, 1.0) + 0.3 * clampf(1.0 - absf(r - 0.6) / 0.04, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	_ring_tex = ImageTexture.create_from_image(img)
	return _ring_tex


## A lane: bright edges along a faint fill, with chevrons pointing down its length.
static func _lane_texture() -> ImageTexture:
	if _lane_tex != null:
		return _lane_tex
	var w := 32
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := absf((x + 0.5) / w - 0.5) * 2.0
			var a := 0.2 + 0.8 * clampf((u - 0.85) / 0.15, 0.0, 1.0)
			var chevron := fmod((y + 0.5) / h * 8.0 + u * 0.5, 1.0)
			if chevron < 0.12:
				a = maxf(a, 0.6)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_lane_tex = ImageTexture.create_from_image(img)
	return _lane_tex


## The fight is over (the boss fell or is gone): warnings, bolts, the arena and the drums go.
func _end() -> void:
	main.audio.loop_level("war_drums", 0.0)
	if is_instance_valid(boss):
		boss.held = false
	queue_free()


## The Net autoload, looked up at run time so this script also loads where autoloads don't (unit tests).
func _net() -> Node:
	return get_node("/root/Net")
