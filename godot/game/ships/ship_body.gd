## A ship in the world: its blocks as one rigid body. Mass and centre of mass come from the blocks;
## gravity is the moon's. Piloted, it flies Space Engineers-style: you ask for thrust along its axes and
## for turns; thrusters push within what they can make, gyroscopes turn within their torque, and the
## inertial dampeners cancel any drift you aren't asking for. Out of reach of the ground's collision it
## holds still rather than fall through.
class_name ShipBody
extends RigidBody3D

## Turning rates the mouse asks for, at most (radians per second).
const TURN_RATE := 1.2
## How hard the dampeners pull drift to zero (per second).
const DAMPING := 3.0
## Cockpits come with a small gyro of their own, so a ship can always turn a little (N·m).
const COCKPIT_TORQUE := 120000.0

var ship := Ship.new()
## Its number in this world, the same for every player (given by the host).
var sid := 0
## A guest's copy: the host flies it; this one only goes where the host says.
var remote := false
## Who flies it (peer id), 0 for nobody.
var pilot_peer := 0
## The pilot's asks this frame: move (-1 … 1 on x right, y up, z back) and turn (pitch, yaw rates).
var move_input := Vector3.ZERO
var turn_input := Vector2.ZERO
var piloted := false
## This body's gravity for ships (m/s²).
var gravity := Ship.MOON_GRAVITY
## Hydrogen aboard.
var h2 := 0.0
## Damage taken per block (cells missing here are whole).
var wear := {}
## Impacts harder than this (change in speed, m/s) break blocks where they hit.
const CRASH_SPEED := 9.0

## A block broke off; the world splits the ship if it no longer holds together.
signal block_destroyed(ship_body: ShipBody, cell: Vector3i)
## Air density 0 … 1 where it flies (set by the world).
var air := 0.0
var _parts: Array[Node] = []
var _flames: Array[Node3D] = []


func _ready() -> void:
	gravity_scale = gravity / float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 8
	if remote:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	linear_damp = 0.0
	angular_damp = 0.4
	_rebuild()


func add_block(cell: Vector3i, kind: String, dir: int) -> void:
	ship.add(cell, kind, dir)
	_rebuild()


## Take a block off; returns what it cost.
func remove_block(cell: Vector3i) -> Dictionary:
	var kind: String = ship.blocks[cell].kind
	ship.blocks.erase(cell)
	_rebuild()
	return Ship.BLOCKS[kind].cost


## The block a world point on this ship's surface belongs to, nudged `inward` metres into the hull.
func cell_at(point: Vector3, normal: Vector3, inward: float) -> Vector3i:
	var local := to_local(point - normal * inward)
	return Vector3i((local / Ship.BLOCK).round())


## A guest's copy: rebuild from the host's block list.
func set_blocks(blocks: Array) -> void:
	ship.blocks.clear()
	wear.clear()
	for b: Array in blocks:
		ship.add(Vector3i(b[0], b[1], b[2]), b[3], b[4])
	_rebuild()


## The blocks as the save and the network carry them: [[x, y, z, kind, dir]].
func block_list() -> Array:
	var out := []
	for c: Vector3i in ship.blocks:
		out.append([c.x, c.y, c.z, ship.blocks[c].kind, ship.blocks[c].dir])
	return out


## Wear a block down; at zero it's gone. Returns true if it broke.
func damage(cell: Vector3i, amount: float) -> bool:
	if not ship.blocks.has(cell):
		return false
	var left := Ship.block_hp(ship.blocks[cell].kind) - float(wear.get(cell, 0.0)) - amount
	if left > 0.0:
		wear[cell] = float(wear.get(cell, 0.0)) + amount
		return false
	wear.erase(cell)
	ship.blocks.erase(cell)
	_rebuild()
	block_destroyed.emit(self, cell)
	return true


## Hard contacts break the block nearest where they hit, more the harder the hit.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	for i in state.get_contact_count():
		var dv := state.get_contact_impulse(i).length() / maxf(mass, 1.0)
		if dv < CRASH_SPEED:
			continue
		# Despite its name, this is the contact point in world space.
		var at := to_local(state.get_contact_local_position(i))
		var nearest := Vector3i.ZERO
		var best := INF
		for c: Vector3i in ship.blocks:
			var d := (Vector3(c) * Ship.BLOCK).distance_to(at)
			if d < best:
				best = d
				nearest = c
		damage.call_deferred(nearest, (dv - CRASH_SPEED) * 40.0)


func _rebuild() -> void:
	for n in _parts:
		n.queue_free()
	_parts.clear()
	_flames.clear()
	for cell: Vector3i in ship.blocks:
		var b: Dictionary = ship.blocks[cell]
		var shape := BoxShape3D.new()
		shape.size = Vector3.ONE * Ship.BLOCK
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(cell) * Ship.BLOCK
		add_child(col)
		var look := ShipLook.block(b.kind, int(b.dir))
		look.position = col.position
		add_child(look)
		_parts.append(col)
		_parts.append(look)
		var flame := look.get_node_or_null("Flame") as Node3D
		if flame:
			flame.set_meta("dir", int(b.dir))
			_flames.append(flame)
	mass = maxf(1.0, ship.mass())
	center_of_mass = ship.centre_of_mass()


func _physics_process(delta: float) -> void:
	for f in _flames:
		f.visible = false
	if remote or not piloted or ship.blocks.is_empty():
		return
	var g := Vector3(0, -gravity, 0)
	var basis_now := global_basis.orthonormalized()
	var v_local := basis_now.inverse() * linear_velocity
	var g_local := basis_now.inverse() * g
	var fuelled := h2 > 0.0
	var thrust := ship.thrust(air, fuelled)
	var want := Vector3.ZERO
	var fired := [false, false, false, false, false, false]
	for axis in 3:
		var input: float = move_input[axis]
		# Asked to move: full thrust that way. Not asked: dampeners stop the drift and hold against gravity.
		var accel := 0.0
		if absf(input) > 0.05:
			accel = signf(input) * 1000.0
		else:
			accel = -v_local[axis] * DAMPING - g_local[axis]
		var force := accel * mass
		var plus := thrust[axis * 2]
		var minus := thrust[axis * 2 + 1]
		force = clampf(force, -minus, plus)
		want[axis] = force
		if force > 1.0:
			fired[axis * 2] = true
		elif force < -1.0:
			fired[axis * 2 + 1] = true
	apply_central_force(basis_now * want)
	# Hydrogen burns in proportion to how hard the hydrogen thrusters push.
	if fuelled and ship.h2_burn() > 0.0:
		var share := 0.0
		for axis in 3:
			var cap: float = thrust[axis * 2] if want[axis] > 0.0 else thrust[axis * 2 + 1]
			if cap > 0.0:
				share = maxf(share, absf(want[axis]) / cap)
		h2 = maxf(0.0, h2 - ship.h2_burn() * share * delta)
	# Turning: the mouse sets pitch and yaw rates; with the mouse still, pitch and roll level the ship to
	# the horizon, so a lander hovers flat and lifts straight.
	var w_local := basis_now.inverse() * angular_velocity
	var up_local := basis_now.inverse() * Vector3.UP
	var pitch := turn_input.x * TURN_RATE if absf(turn_input.x) > 0.05 else up_local.z * 1.5
	var target := Vector3(pitch, turn_input.y * TURN_RATE, -up_local.x * 1.5)
	var torque_max := ship.torque() + (COCKPIT_TORQUE if ship.has_cockpit() else 0.0)
	var t := (target - w_local) * mass * 6.0
	t = t.limit_length(torque_max)
	apply_torque(basis_now * t)
	for f in _flames:
		# A nozzle pointing along axis d fires when the ship is pushed the other way.
		var push := Ship.AXES.find(-Ship.AXES[int(f.get_meta("dir"))])
		f.visible = fired[push]
