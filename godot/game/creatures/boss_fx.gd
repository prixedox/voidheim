## A guest's view of a boss fight's specials (v12 T5, closing S4's co-op note): the host's BossBrain
## sends each ground warning, bolt fan and phase turn (Net.send_boss_fx) and this draws them, on the same
## textures and colours. Only looks: the blows still reach a guest by Net.send_struck, as the boss's own.
class_name BossFx
extends Node3D

## The kinds of event: a ring warning, a lane warning, a fan of bolts, a phase turn.
const KINDS := ["ring", "lane", "bolts", "turn"]
## Bounds a host's word is held to (m, s): far beyond any fight's, so only nonsense is dropped.
const MAX_SIZE := 120.0
const MAX_TELEGRAPH := 10.0
const MAX_BOLTS := 24

var main: Node
var _bolts: Array[Dictionary] = []
var _marks: Array[Dictionary] = []


func _init(for_main: Node) -> void:
	main = for_main


## Whether `ev` is a well-formed event from the host.
static func valid(ev: Variant) -> bool:
	if typeof(ev) != TYPE_DICTIONARY or not KINDS.has(ev.get("k")):
		return false
	var at: Variant = ev.get("at")
	if typeof(at) != TYPE_VECTOR3 or not (at as Vector3).is_finite() or (at as Vector3).length() > 100000.0:
		return false
	if typeof(ev.get("c")) != TYPE_COLOR:
		return false
	match ev.k:
		"ring":
			return _num(ev.get("r"), 0.1, MAX_SIZE) and _num(ev.get("t"), 0.0, MAX_TELEGRAPH)
		"lane":
			var d: Variant = ev.get("dir")
			return typeof(d) == TYPE_VECTOR3 and (d as Vector3).is_finite() and (d as Vector3).length() > 0.1 \
				and _num(ev.get("len"), 0.1, MAX_SIZE) and _num(ev.get("w"), 0.1, MAX_SIZE) and _num(ev.get("t"), 0.0, MAX_TELEGRAPH)
		"bolts":
			var dirs: Variant = ev.get("dirs")
			if typeof(dirs) != TYPE_ARRAY or (dirs as Array).size() > MAX_BOLTS or not _num(ev.get("range"), 0.1, MAX_SIZE * 2.0):
				return false
			for v: Variant in dirs:
				if typeof(v) != TYPE_VECTOR3 or not (v as Vector3).is_finite():
					return false
			return true
		"turn":
			return typeof(ev.get("line")) == TYPE_STRING and (ev.line as String).length() <= 200
	return false


static func _num(v: Variant, lo: float, hi: float) -> bool:
	return (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi


## Draw `ev` (already checked by valid).
func play(ev: Dictionary) -> void:
	var c: Color = ev.c
	match ev.k:
		"ring":
			var d := Decal.new()
			d.texture_albedo = BossBrain._ring_texture()
			var r := float(ev.r)
			d.size = Vector3(r * 2.0, 10.0, r * 2.0)
			d.modulate = Color(c, 0.0)
			add_child(d)
			d.global_position = (ev.at as Vector3) + Vector3(0, 2.0, 0)
			_marks.append({"node": d, "t": 0.0, "tele": float(ev.t), "c": c})
		"lane":
			var dir := (ev.dir as Vector3).normalized()
			var d := Decal.new()
			d.texture_albedo = BossBrain._lane_texture()
			d.size = Vector3(float(ev.w), 12.0, float(ev.len))
			d.modulate = Color(c, 0.0)
			add_child(d)
			d.global_position = (ev.at as Vector3) + dir * float(ev.len) * 0.5 + Vector3(0, 2.0, 0)
			d.rotation.y = atan2(dir.x, dir.z)
			_marks.append({"node": d, "t": 0.0, "tele": float(ev.t), "c": c})
		"bolts":
			for v: Vector3 in ev.dirs:
				_bolts.append({"node": _bolt(ev.at, c), "dir": Vector3(v.x, 0, v.z).normalized(), "left": float(ev.range), "c": c})
			if main.get("audio") != null:
				main.audio.play("glob_spit", ev.at, 3.0)
		"turn":
			if str(ev.line) != "" and main.get("hud") != null:
				main.hud.message(str(ev.line))
			Effects.burst(main, (ev.at as Vector3) + Vector3(0, 1.5, 0), c, 60)
			if main.get("audio") != null:
				main.audio.play("boss_roar", (ev.at as Vector3) + Vector3(0, 2, 0), 4.0)


func _physics_process(delta: float) -> void:
	for i in range(_marks.size() - 1, -1, -1):
		var m: Dictionary = _marks[i]
		m.t = float(m.t) + delta
		var d: Decal = m.node
		var tele := maxf(float(m.tele), 0.01)
		if float(m.t) >= tele:
			d.queue_free()
			_marks.remove_at(i)
			continue
		d.modulate = Color(m.c, BossBrain.MARK_ALPHA * (0.35 + 0.65 * float(m.t) / tele) * (0.8 + 0.2 * sin(float(m.t) * 18.0)))
	for i in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		var n: Node3D = b.node
		var step := float(Bosses.SPECIALS.volley.speed) * delta
		n.global_position += (b.dir as Vector3) * step
		var tg: Variant = main.get("terrain_gen")
		if tg != null:
			n.global_position.y = maxf(n.global_position.y - delta * 1.5, tg.height(n.global_position.x, n.global_position.z) + 0.6)
		b.left = float(b.left) - step
		if float(b.left) <= 0.0:
			Effects.burst(main, n.global_position, b.c, 14)
			n.queue_free()
			_bolts.remove_at(i)


func _bolt(at: Vector3, c: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = c
	glow.emission_enabled = true
	glow.emission = c
	glow.emission_energy_multiplier = 3.0
	var m := MeshInstance3D.new()
	m.mesh = sphere
	m.material_override = glow
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = at
	return m
