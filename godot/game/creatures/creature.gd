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
	var shell := _shell(tone, 0.4)
	var under := _shell(tone.darkened(0.45), 0.7)
	_flash = Surface.make(_pattern(), tone.lightened(0.15), 0.4, 0.1)
	_flash.set_shader_parameter("glow_color", Color(1.0, 0.35, 0.15))
	var eye := StandardMaterial3D.new()
	eye.albedo_color = EYES.get(kind, Color(1.0, 0.8, 0.2))
	eye.emission_enabled = true
	eye.emission = eye.albedo_color
	eye.emission_energy_multiplier = 2.5
	if def.get("boss", false):
		_aura(size, EYES.get(kind, Color(1.0, 0.3, 0.2)))
	if kind == "grazer":
		_build_grazer(size, shell, under, eye)
		return
	var long := 1.5 if kind.ends_with("stalker") or def.get("boss", false) else 1.0
	var y := 0.55 * size
	# Thorax, a banded abdomen trailing behind, and the head in front.
	_part(_ellipsoid(0.36 * size, 0.24 * size, 0.34 * size * long), shell, Vector3(0, y, 0.05 * size))
	for b in 3:
		var k := 1.0 - b * 0.18
		_part(_ellipsoid(0.38 * size * k, 0.26 * size * k, 0.22 * size * long), shell if b % 2 == 0 else under, Vector3(0, y + 0.02 * size, (-0.3 - b * 0.28) * size * long))
	_part(_ellipsoid(0.24 * size, 0.2 * size, 0.24 * size), _flash, Vector3(0, y + 0.06 * size, 0.42 * size * long))
	for side: float in [-1.0, 1.0]:
		_part(_ellipsoid(0.05 * size, 0.06 * size, 0.04 * size), eye, Vector3(side * 0.12 * size, y + 0.14 * size, 0.6 * size * long))
		# Mandibles, or a stalker's scythe arms.
		var reach := (0.8 if long > 1.0 else 0.3) * size
		_segment(_body_pivot, Vector3(side * 0.12 * size, y - 0.02 * size, 0.55 * size * long), Vector3(side * 0.2 * size, y + (0.25 if long > 1.0 else -0.05) * size, (0.55 * long + 0.35) * size + reach * 0.4), 0.05 * size, under)
	# Carapace ridges along the back, spikes on the big ones.
	for r in 4:
		var z := (0.2 - r * 0.3) * size * long
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = 0.06 * size
		spike.height = (0.35 if size > 1.2 else 0.14) * size
		_part(spike, under, Vector3(0, y + 0.24 * size + spike.height * 0.4, z))
	# Legs: two segments each, up to a knee and down to a planted foot.
	var pairs := 2 if long > 1.0 and not def.get("boss", false) else 3
	for i in pairs:
		for side: float in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.28 * size, y, (0.15 - i * 0.32) * size * long)
			_body_pivot.add_child(hip)
			var knee := Vector3(side * 0.42 * size, 0.28 * size, 0.05 * size * (1 - i))
			var foot := Vector3(side * 0.62 * size, -y, 0.12 * size * (1 - i))
			_segment(hip, Vector3.ZERO, knee, 0.055 * size, shell)
			_legs.append(hip)
			_knees.append(_knee(hip, knee, foot, 0.04 * size, under))


## A grazer: a deep rounded body, a long neck rising to a small head, four long legs.
func _build_grazer(size: float, hide: Material, under: Material, eye: Material) -> void:
	var y := 0.95 * size
	_part(_ellipsoid(0.42 * size, 0.38 * size, 0.7 * size), hide, Vector3(0, y, 0))
	_part(_ellipsoid(0.3 * size, 0.2 * size, 0.4 * size), under, Vector3(0, y - 0.2 * size, 0))
	_segment(_body_pivot, Vector3(0, y + 0.15 * size, 0.5 * size), Vector3(0, y + 0.75 * size, 0.85 * size), 0.12 * size, hide)
	_part(_ellipsoid(0.13 * size, 0.12 * size, 0.24 * size), _flash, Vector3(0, y + 0.8 * size, 0.98 * size))
	for side: float in [-1.0, 1.0]:
		_part(_ellipsoid(0.03 * size, 0.03 * size, 0.03 * size), eye, Vector3(side * 0.09 * size, y + 0.86 * size, 1.08 * size))
		for z: float in [0.45, -0.45]:
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.25 * size, y - 0.1 * size, z * size)
			_body_pivot.add_child(hip)
			var knee := Vector3(0, -0.45 * size, 0.06 * size)
			var foot := Vector3(0, -(y - 0.1 * size), 0)
			_segment(hip, Vector3.ZERO, knee, 0.07 * size, hide)
			_legs.append(hip)
			_knees.append(_knee(hip, knee, foot, 0.05 * size, under))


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
func _knee(hip: Node3D, knee: Vector3, foot: Vector3, radius: float, material: Material) -> Node3D:
	var joint := Node3D.new()
	joint.position = knee
	hip.add_child(joint)
	_segment(joint, Vector3.ZERO, foot - knee, radius, material)
	return joint


## A tapered limb between two points.
func _segment(parent: Node3D, from: Vector3, to: Vector3, radius: float, material: Material) -> void:
	var dir := to - from
	var m := CylinderMesh.new()
	m.top_radius = radius * 0.7
	m.bottom_radius = radius
	m.height = dir.length()
	m.radial_segments = 6
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up))
	mi.position = from + dir * 0.5
	parent.add_child(mi)


func _shell(color: Color, roughness: float) -> ShaderMaterial:
	return Surface.material(_pattern(), color, roughness, 0.1)


## Grazers are furred; everything else wears chitin.
func _pattern() -> Surface.Pattern:
	return Surface.Pattern.HIDE if kind == "grazer" else Surface.Pattern.CHITIN


const TONES := {"crawler": Color(0.42, 0.33, 0.27), "stalker": Color(0.3, 0.32, 0.4), "night_crawler": Color(0.16, 0.14, 0.2), "queen": Color(0.45, 0.16, 0.2), "grazer": Color(0.62, 0.55, 0.38), "ember_crawler": Color(0.55, 0.2, 0.1), "magma_stalker": Color(0.3, 0.12, 0.08), "ember_titan": Color(0.4, 0.1, 0.05), "ice_crawler": Color(0.7, 0.8, 0.9), "frost_stalker": Color(0.45, 0.55, 0.7), "rime_wyrm": Color(0.6, 0.7, 0.85)}
const EYES := {"night_crawler": Color(0.6, 0.3, 1.0), "ember_crawler": Color(1.0, 0.5, 0.1), "magma_stalker": Color(1.0, 0.4, 0.1), "ember_titan": Color(1.0, 0.45, 0.1), "ice_crawler": Color(0.4, 0.8, 1.0), "frost_stalker": Color(0.4, 0.8, 1.0), "rime_wyrm": Color(0.5, 0.9, 1.0), "grazer": Color(0.1, 0.1, 0.1)}


func _part(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	_body_pivot.add_child(m)
	return m


func _ellipsoid(rx: float, ry: float, rz: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 14
	m.rings = 8
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis.from_scale(Vector3(rx, ry, rz)), Vector3.ZERO))
	return st.commit()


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
