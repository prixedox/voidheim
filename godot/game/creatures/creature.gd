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
var _body_pivot := Node3D.new()
var _flash: StandardMaterial3D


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
	var shell := StandardMaterial3D.new()
	var tone: Color = {"crawler": Color(0.42, 0.33, 0.27), "stalker": Color(0.3, 0.32, 0.4), "night_crawler": Color(0.16, 0.14, 0.2), "queen": Color(0.45, 0.16, 0.2), "grazer": Color(0.62, 0.55, 0.38), "ember_crawler": Color(0.55, 0.2, 0.1), "magma_stalker": Color(0.3, 0.12, 0.08), "ember_titan": Color(0.4, 0.1, 0.05), "ice_crawler": Color(0.7, 0.8, 0.9), "frost_stalker": Color(0.45, 0.55, 0.7), "rime_wyrm": Color(0.6, 0.7, 0.85)}[kind]
	shell.albedo_color = tone
	shell.roughness = 0.45
	shell.metallic = 0.15
	_flash = StandardMaterial3D.new()
	_flash.albedo_color = tone.lightened(0.2)
	_flash.emission_enabled = true
	_flash.emission = Color(1.0, 0.35, 0.15)
	_flash.emission_energy_multiplier = 0.0
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(1.0, 0.8, 0.2) if kind != "night_crawler" else Color(0.6, 0.3, 1.0)
	eye.emission_enabled = true
	eye.emission = eye.albedo_color
	eye.emission_energy_multiplier = 2.0
	var long := 1.6 if kind == "stalker" else 1.0
	_part(_ellipsoid(0.45 * size, 0.28 * size, 0.6 * size * long), shell, Vector3(0, 0.55 * size, -0.15 * size))
	_part(_ellipsoid(0.32 * size, 0.24 * size, 0.32 * size), _flash, Vector3(0, 0.6 * size, 0.45 * size * long))
	for s: float in [-1.0, 1.0]:
		_part(_ellipsoid(0.05 * size, 0.05 * size, 0.05 * size), eye, Vector3(s * 0.13 * size, 0.7 * size, 0.72 * size * long))
		# Mandibles, or a stalker's scythes.
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = 0.05 * size
		m.height = (0.9 if kind == "stalker" else 0.35) * size
		var mand := _part(m, shell, Vector3(s * 0.15 * size, 0.5 * size, 0.75 * size * long))
		mand.rotation = Vector3(PI / 2 - 0.3, 0, s * 0.4)
	var pairs := 2 if kind == "stalker" else 3
	for i in pairs:
		for s: float in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(s * 0.35 * size, 0.55 * size, (0.3 - i * 0.35) * size * long)
			_body_pivot.add_child(hip)
			var leg := CylinderMesh.new()
			leg.top_radius = 0.05 * size
			leg.bottom_radius = 0.02 * size
			leg.height = 0.9 * size
			var seg := MeshInstance3D.new()
			seg.mesh = leg
			seg.material_override = shell
			seg.position = Vector3(s * 0.3 * size, -0.2 * size, 0)
			seg.rotation.z = s * 1.0
			hip.add_child(seg)
			_legs.append(hip)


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
			_flash.emission_energy_multiplier = _state_time / float(def.windup) * 3.0
			if _state_time >= float(def.windup):
				_flash.emission_energy_multiplier = 0.0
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
			_body_pivot.rotation.z = minf(PI * 0.9, _body_pivot.rotation.z + delta * 5.0)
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
		_flash.emission_energy_multiplier = 0.0


func _face(dir: Vector3, rate: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, rate))


## Legs step in alternating tripods; the body bobs, and rears up through a wind-up.
func _animate(delta: float, speed: float) -> void:
	_phase += delta * (2.0 + speed * 2.2)
	for i in _legs.size():
		var swing := sin(_phase * TAU * 0.5 + (PI if i % 2 == 0 else 0.0) + (i / 2) * 0.6)
		_legs[i].rotation = Vector3(0, swing * 0.45 * minf(1.0, speed), maxf(0.0, swing) * 0.3 * minf(1.0, speed))
	var rear := 0.0
	if state == State.WINDUP:
		rear = -0.5 * _state_time / float(def.windup)
	elif state == State.RECOVER and _state_time < 0.2:
		rear = 0.35
	elif state == State.STAGGER:
		rear = sin(_state_time * 20.0) * 0.15
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, rear, minf(1.0, delta * 12.0))
	_body_pivot.position.y = absf(sin(_phase * PI)) * 0.04 * minf(1.0, speed)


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
