## A creature: a many-legged body built in code, walking on the height field, with a small brain —
## wander, notice you, chase, rear back to telegraph a strike, strike, recover. Blows stagger it; a
## parry stuns it; at zero health it keels over and its drops are rolled.
class_name Creature
extends CharacterBody3D

enum State { WANDER, CHASE, WINDUP, RECOVER, STAGGER, DEAD }

## Physics layer of creature bodies.
const LAYER := 4

signal died(kind: String, at: Vector3)
## A strike lands on its target; the world resolves it.
signal struck(creature: Creature, damage: float)
## It rears back to strike (the world plays its hiss).
signal telegraphed(creature: Creature)

var kind: String
var def: Dictionary
## Its number in this world, the same for every player (given by the host).
var cid := 0
## A guest's copy of the host's creature: no brain, it goes where the host says and only animates.
var puppet := false
## Who struck it last (peer id), so the kill's loot goes to them.
var last_hit_by := 0
var _puppet_speed := 0.0
var gen: TerrainGen
var target: Node3D
var hp: float
var state := State.WANDER
var _state_time := 0.0
var _stagger := 0.0
var _wander_to := Vector3.ZERO
var _phase := 0.0
var _legs: Array[Node3D] = []
## Each leg's knee, where the lower leg hangs and folds as the foot lifts.
var _knees: Array[Node3D] = []
## 1 just hit, easing to 0: the body squashes and springs back.
var _flinch := 0.0
var _body_pivot := Node3D.new()
var _flash: ShaderMaterial


func _init(creature_kind: String, terrain: TerrainGen, hunting: Node3D) -> void:
	kind = creature_kind
	def = Creatures.DEFS[kind]
	gen = terrain
	target = hunting
	hp = def.hp
	collision_layer = LAYER
	collision_mask = 1


func _ready() -> void:
	var size: float = def.size
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45 * size
	shape.height = 1.6 * size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.rotation.x = PI / 2
	col.position.y = 0.5 * size
	add_child(col)
	add_child(_body_pivot)
	_build(size)
	_wander_to = position


func _build(size: float) -> void:
	# Each one its own shade of its kind: a few steps darker or paler, a touch warmer or cooler.
	var step := posmod(hash(cid), 5) - 2
	var tone: Color = (TONES[kind] as Color).lightened(0.07 * step) if step > 0 else (TONES[kind] as Color).darkened(-0.09 * step)
	tone.h = fposmod(tone.h + step * 0.012, 1.0)
	# Crawlers' plates are dusty and dull; the rest of the bugs shine.
	var rough := 0.62 if _is_crawler() else 0.4
	var shell := _shell(tone, rough)
	var under := _shell(tone.darkened(0.45), 0.7)
	var world: String = def.get("body", "outhold")
	if world == "cinder":
		# Cinder's kind run hot: magma glows in the seams between their plates.
		under = Surface.make(_pattern(), tone.darkened(0.6), 0.7, 0.1)
		under.set_shader_parameter("glow_color", Color(1.0, 0.4, 0.08))
		under.set_shader_parameter("glow", 0.7)
	elif world == "rime":
		# Rime's are rimed: glassy, ice-pale plates over a frost-blue glow.
		shell = _shell(tone.lightened(0.1), 0.12, 0.35)
		under = Surface.make(_pattern(), tone.darkened(0.2), 0.3, 0.2)
		under.set_shader_parameter("glow_color", Color(0.35, 0.7, 1.0))
		under.set_shader_parameter("glow", 0.25)
	elif kind == "night_crawler":
		under = Surface.make(_pattern(), tone.darkened(0.4), 0.7, 0.1)
		under.set_shader_parameter("glow_color", Color(0.45, 0.2, 0.9))
		under.set_shader_parameter("glow", 0.35)
	_flash = Surface.make(_pattern(), tone.lightened(0.15), rough, 0.1)
	_flash.set_shader_parameter("glow_color", Color(1.0, 0.35, 0.15))
	var eye := StandardMaterial3D.new()
	eye.albedo_color = EYES.get(kind, Color(1.0, 0.8, 0.2))
	eye.emission_enabled = true
	eye.emission = eye.albedo_color
	eye.emission_energy_multiplier = 2.5
	if def.get("boss", false):
		_aura(size, EYES.get(kind, Color(1.0, 0.3, 0.2)))
	# Legs are modelled fat and stretched thin, so their pattern is taken coarser to stay in proportion.
	var limbs := {"Shell": Surface.material(_pattern(), tone, rough, 0.1, 0.15), "Under": Surface.material(_pattern(), tone.darkened(0.45), 0.7, 0.1, 0.15), "Eye": eye}
	if kind == "grazer":
		_build_grazer(size, shell, under, eye, limbs)
		return
	if _is_crawler():
		_build_crawler(size, shell, under, eye, limbs)
		return
	# Stalkers and bosses are long-bodied.
	var long := 1.5
	var y := 0.55 * size
	var paint := {"Shell": shell, "Under": under, "Eye": eye}
	# Thorax and banded abdomen under shell plates (with a stalker's scythes), and the head in front.
	_part("bug_body_long", paint, Vector3.ZERO, size)
	_part("bug_head", {"Shell": _flash, "Under": under, "Eye": eye}, Vector3(0, y + 0.06 * size, 0.42 * size * long), size)
	if def.get("boss", false):
		_part("boss_crown", paint, Vector3(0, y + 0.06 * size, 0.42 * size * long), size)
	# Legs: two segments each, up to a knee and down to a planted foot.
	var pairs := 3 if def.get("boss", false) else 2
	for i in pairs:
		for side: float in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.28 * size, y, (0.15 - i * 0.32) * size * long)
			_body_pivot.add_child(hip)
			var knee := Vector3(side * 0.42 * size, 0.28 * size, 0.05 * size * (1 - i))
			var foot := Vector3(side * 0.62 * size, -y, 0.12 * size * (1 - i))
			_limb(hip, Vector3.ZERO, knee, 0.055 * size, "bug_leg_upper", limbs)
			_legs.append(hip)
			_knees.append(_knee(hip, knee, foot, 0.04 * size, "bug_leg_lower", limbs))


## A crawler, after art_refs/concepts/crawler.jpeg: a low body under thick plates, a head of eyes over
## hooked mandibles, and six legs rising to a high knee and coming down on a claw.
func _build_crawler(size: float, shell: Material, under: Material, eye: Material, limbs: Dictionary) -> void:
	_part("crawler_body", {"Shell": shell, "Under": under, "Eye": eye}, Vector3.ZERO, size)
	_part("crawler_head", {"Shell": _flash, "Under": under, "Eye": eye}, Vector3(0, 0.43, 0.72) * size, size)
	for leg: Array in CRAWLER_LEGS:
		for side: float in [-1.0, 1.0]:
			var mirror := Vector3(side, 1.0, 1.0)
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.36, 0.36, leg[0]) * size
			_body_pivot.add_child(hip)
			var knee: Vector3 = leg[1] * mirror * size
			_limb(hip, Vector3.ZERO, knee, 0.08 * size, "crawler_leg_upper", limbs)
			_legs.append(hip)
			_knees.append(_knee(hip, knee, leg[2] * mirror * size, 0.08 * size, "crawler_leg_lower", limbs))


## A crawler's front, middle and rear legs at size 1: the hip's place along the body, then the knee and
## the foot from the hip on the right side (the left mirrors them). Thighs and shins come out about as
## long as they are modelled (THIGH and SHIN in tools/blender/creatures.py), so they barely stretch.
const CRAWLER_LEGS := [
	[0.38, Vector3(0.38, 0.32, 0.26), Vector3(0.62, -0.36, 0.62)],
	[0.17, Vector3(0.46, 0.32, 0.02), Vector3(0.86, -0.36, 0.04)],
	[-0.04, Vector3(0.38, 0.32, -0.28), Vector3(0.62, -0.36, -0.66)],
]


## A grazer: a deep rounded body, a long neck rising to a small head, four long legs.
func _build_grazer(size: float, hide: Material, under: Material, eye: Material, limbs: Dictionary) -> void:
	var y := 0.95 * size
	var paint := {"Shell": hide, "Under": under, "Eye": eye}
	_part("grazer_body", paint, Vector3.ZERO, size)
	_part("grazer_head", {"Shell": _flash, "Under": under, "Eye": eye}, Vector3(0, y + 0.8 * size, 0.98 * size), size)
	for side: float in [-1.0, 1.0]:
		for z: float in [0.45, -0.45]:
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.25 * size, y - 0.1 * size, z * size)
			_body_pivot.add_child(hip)
			var knee := Vector3(0, -0.45 * size, 0.06 * size)
			var foot := Vector3(0, -(y - 0.1 * size), 0)
			_limb(hip, Vector3.ZERO, knee, 0.1 * size, "grazer_leg_upper", limbs)
			_legs.append(hip)
			_knees.append(_knee(hip, knee, foot, 0.065 * size, "grazer_leg_lower", limbs))


## A boss's presence: light in its colour cast on the ground around it, and motes rising off its back.
func _aura(size: float, color: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 5.0 * size
	light.position = Vector3(0, 0.6 * size, 0)
	add_child(light)
	var motes := CPUParticles3D.new()
	motes.amount = 40
	motes.lifetime = 2.5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.6 * size
	motes.position = Vector3(0, 0.7 * size, 0)
	motes.direction = Vector3.UP
	motes.spread = 30.0
	motes.initial_velocity_min = 0.4
	motes.initial_velocity_max = 1.2
	motes.gravity = Vector3(0, 0.3, 0)
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.9))
	fade.set_color(1, Color(color, 0.0))
	motes.color_ramp = fade
	var dot := SphereMesh.new()
	dot.radius = 0.04 * size
	dot.height = 0.08 * size
	dot.radial_segments = 6
	dot.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	dot.material = m
	motes.mesh = dot
	add_child(motes)


## A knee joint at `knee` on `hip`, with the lower leg down to `foot` hanging from it.
func _knee(hip: Node3D, knee: Vector3, foot: Vector3, radius: float, mesh: String, paint: Dictionary) -> Node3D:
	var joint := Node3D.new()
	joint.position = knee
	hip.add_child(joint)
	_limb(joint, Vector3.ZERO, foot - knee, radius, mesh, paint)
	return joint


## A limb part (modelled up its y from 0 to 1, base radius 1) stretched between two points. Its x points
## out of the bend of a leg, mirrored on the left side so each left leg is its right one's mirror image.
func _limb(parent: Node3D, from: Vector3, to: Vector3, radius: float, mesh: String, paint: Dictionary) -> void:
	var dir := to - from
	var mi := _dressed(mesh, paint)
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var mirror := -1.0 if dir.x < 0.0 else 1.0
	mi.basis = Basis(side * radius * mirror, dir, side.cross(up) * radius)
	mi.position = from
	parent.add_child(mi)


func _shell(color: Color, roughness: float, metal := 0.1) -> ShaderMaterial:
	return Surface.material(_pattern(), color, roughness, metal)


## Grazers are furred, crawlers wear the plates modelled on them, and stalkers and bosses banded chitin.
func _pattern() -> Surface.Pattern:
	if kind == "grazer":
		return Surface.Pattern.HIDE
	return Surface.Pattern.PLATE if _is_crawler() else Surface.Pattern.CHITIN


## Crawlers are the short bugs: everything but grazers, stalkers and bosses.
func _is_crawler() -> bool:
	return kind != "grazer" and not (kind.ends_with("stalker") or def.get("boss", false))


const TONES := {"crawler": Color(0.58, 0.5, 0.43), "stalker": Color(0.3, 0.32, 0.4), "night_crawler": Color(0.16, 0.14, 0.2), "queen": Color(0.45, 0.16, 0.2), "grazer": Color(0.62, 0.55, 0.38), "ember_crawler": Color(0.55, 0.2, 0.1), "magma_stalker": Color(0.3, 0.12, 0.08), "ember_titan": Color(0.4, 0.1, 0.05), "ice_crawler": Color(0.7, 0.8, 0.9), "frost_stalker": Color(0.45, 0.55, 0.7), "rime_wyrm": Color(0.6, 0.7, 0.85)}
const EYES := {"crawler": Color(1.0, 0.55, 0.1), "night_crawler": Color(0.6, 0.3, 1.0), "ember_crawler": Color(1.0, 0.5, 0.1), "magma_stalker": Color(1.0, 0.4, 0.1), "ember_titan": Color(1.0, 0.45, 0.1), "ice_crawler": Color(0.4, 0.8, 1.0), "frost_stalker": Color(0.4, 0.8, 1.0), "rime_wyrm": Color(0.5, 0.9, 1.0), "grazer": Color(0.1, 0.1, 0.1)}


## The creature parts modelled in Blender (tools/blender/creatures.py), by name, loaded once.
static var _models := {}


## A body part `mesh` scaled by `size` at `at` on the body.
func _part(mesh: String, paint: Dictionary, at: Vector3, size: float) -> MeshInstance3D:
	var m := _dressed(mesh, paint)
	m.position = at
	m.scale = Vector3.ONE * size
	_body_pivot.add_child(m)
	return m


## An instance of part `mesh`, each material slot painted from `paint` (slot name -> material).
func _dressed(mesh: String, paint: Dictionary) -> MeshInstance3D:
	if _models.is_empty():
		var scene := (preload("res://art/creatures.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_models[String(mi.name)] = mi.mesh
		scene.free()
	assert(_models.has(mesh), "creatures.glb has no part %s (has %s)" % [mesh, _models.keys()])
	var m := MeshInstance3D.new()
	m.mesh = _models[mesh]
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh])
		m.set_surface_override_material(i, paint[slot])
	return m


func _physics_process(delta: float) -> void:
	if puppet:
		_animate(delta, _puppet_speed)
		return
	_state_time += delta
	_stagger = maxf(0.0, _stagger - delta * 8.0)
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var move := Vector3.ZERO
	match state:
		State.WANDER:
			if dist < float(def.sight) and not def.get("passive", false):
				_enter(State.CHASE)
			elif position.distance_to(_wander_to) < 1.0 or _state_time > 8.0:
				_wander_to = position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
				_state_time = 0.0
			else:
				move = (_wander_to - position).normalized() * float(def.speed) * 0.35
		State.CHASE:
			if def.get("passive", false):
				# Grazers don't fight: struck, they bolt away from you for a while.
				move = -to_target / maxf(dist, 0.01) * float(def.speed)
				if _state_time > 6.0:
					_enter(State.WANDER)
			elif dist > float(def.sight) * 1.8:
				_enter(State.WANDER)
			elif dist < float(def.reach):
				_enter(State.WINDUP)
				telegraphed.emit(self)
			else:
				move = to_target / dist * float(def.speed)
		State.WINDUP:
			_face(to_target, delta * 6.0)
			_flash.set_shader_parameter("glow", _state_time / float(def.windup) * 3.0)
			if _state_time >= float(def.windup):
				_flash.set_shader_parameter("glow", 0.0)
				# The strike lands if you're still in reach and in front of it.
				var forward := global_basis.z
				if dist < float(def.reach) * 1.25 and forward.dot(to_target.normalized()) > 0.3:
					struck.emit(self, float(def.damage))
				_enter(State.RECOVER)
		State.RECOVER:
			if _state_time >= float(def.cooldown):
				_enter(State.CHASE)
		State.STAGGER:
			if _state_time >= _stagger_time:
				_enter(State.CHASE)
		State.DEAD:
			# It rolls over, its legs curl in, and in the last second and a half it sinks out of sight.
			_body_pivot.rotation.z = minf(PI * 0.9, _body_pivot.rotation.z + delta * 5.0)
			var curl := minf(1.0, _state_time * 1.5)
			for i in _legs.size():
				var side := 1.0 if _legs[i].position.x > 0.0 else -1.0
				_legs[i].rotation = _legs[i].rotation.lerp(Vector3(-0.4, 0.0, -side * 0.9), curl * delta * 4.0)
				if kind != "grazer":
					_knees[i].rotation.z = lerpf(_knees[i].rotation.z, -side * 1.2, curl * delta * 4.0)
			_body_pivot.position.y = -maxf(0.0, _state_time - 2.5) * 0.8 * float(def.size)
			if _state_time > 4.0:
				queue_free()
			return
	if move.length() > 0.01:
		_face(move, delta * 8.0)
	velocity = Vector3(move.x, 0, move.z)
	move_and_slide()
	position.y = gen.height(position.x, position.z)
	_animate(delta, move.length())


var _stagger_time := 1.2


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0
	if next != State.WINDUP:
		_flash.set_shader_parameter("glow", 0.0)


func _face(dir: Vector3, rate: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, rate))


## Legs step in alternating tripods; the body bobs, and rears up through a wind-up.
func _animate(delta: float, speed: float) -> void:
	_phase += delta * (2.0 + speed * 2.2)
	var stride := minf(1.0, speed / 3.0)
	for i in _legs.size():
		# Alternate tripods: legs 0, 3, 4 with each other, 1, 2, 5 the other half-step.
		var group := 0.0 if (i % 2 == 0) == ((i / 2) % 2 == 0) else PI
		var swing := sin(_phase * TAU * 0.5 + group)
		var side := 1.0 if _legs[i].position.x > 0.0 else -1.0
		# Forward and back about the hip, and lifted (knee up) while swinging forward.
		_legs[i].rotation = Vector3(-maxf(0.0, swing) * 0.35 * stride, swing * 0.4 * stride, side * maxf(0.0, swing) * 0.25 * stride)
		# The knee folds while the foot is in the air, and straightens as it plants.
		var lift := maxf(0.0, swing) * stride
		if kind == "grazer":
			_knees[i].rotation.x = lift * 0.9
		else:
			_knees[i].rotation.z = side * lift * 0.7
	_body_pivot.rotation.z = sin(_phase * TAU * 0.5) * 0.04 * stride
	var rear := 0.0
	if state == State.WINDUP:
		rear = -0.5 * _state_time / float(def.windup)
	elif state == State.RECOVER and _state_time < 0.2:
		rear = 0.35
	elif state == State.STAGGER:
		rear = sin(_state_time * 20.0) * 0.15
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, rear, minf(1.0, delta * 12.0))
	_body_pivot.position.y = absf(sin(_phase * PI)) * 0.04 * minf(1.0, speed)
	# It draws back through the wind-up and throws its weight forward with the strike.
	var size := float(def.size)
	var reach := 0.0
	if state == State.WINDUP:
		reach = -0.18 * size * ease(_state_time / float(def.windup), 0.5)
	elif state == State.RECOVER and _state_time < 0.3:
		reach = sin(_state_time / 0.3 * PI) * 0.35 * size
	_body_pivot.position.z = lerpf(_body_pivot.position.z, reach, minf(1.0, delta * 18.0))
	_flinch = maxf(0.0, _flinch - delta * 5.0)
	var f := _flinch * _flinch
	_body_pivot.scale = Vector3(1.0 + 0.14 * f, 1.0 - 0.18 * f, 1.0 + 0.1 * f)


## A guest's copy follows what the host says this creature is doing.
func follow_host(pos: Vector3, yaw: float, host_state: int, host_hp: float, delta: float) -> void:
	var moved := Vector2(pos.x - position.x, pos.z - position.z).length()
	_puppet_speed = moved / maxf(delta, 0.001)
	position = pos if moved > 8.0 else position.lerp(pos, minf(1.0, delta * 12.0))
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 12.0))
	if host_state != state:
		_enter(host_state as State)
		if state == State.DEAD:
			collision_layer = 0
	hp = host_hp


## A blow: damage, and stagger once enough has landed quickly.
func take_hit(damage: float) -> void:
	if state == State.DEAD:
		return
	hp -= damage
	_flinch = 1.0
	if hp <= 0.0:
		_enter(State.DEAD)
		collision_layer = 0
		died.emit(kind, global_position)
		return
	_stagger += damage
	if state == State.WANDER:
		_enter(State.CHASE)
	if _stagger >= float(def.stagger):
		_stagger = 0.0
		stun(1.2)


## Knocked off balance: no strikes for a while.
func stun(seconds: float) -> void:
	if state == State.DEAD:
		return
	_stagger_time = seconds
	_enter(State.STAGGER)
