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
## Who built it, by player key (Net.key: it outlives a session, so it's saved), 0 if unknown.
var builder := 0
## The pilot's asks this frame: move (-1 … 1 on x right, y up, z back) and turn (pitch, yaw rates).
var move_input := Vector3.ZERO
var turn_input := Vector2.ZERO
var piloted := false
## This body's gravity for ships (m/s²).
var gravity := Ship.MOON_GRAVITY
## On a void world (the Shard Belt) over the open void the ship has its own zero-g (`ZeroG.ship_floats`):
## only the faint drift pull, and no horizon to level to. The world sets both.
var void_world := false
var over_void := false
## Hydrogen aboard.
var h2 := 0.0
## Air in the tank, used only when the ship is a rover (Ship.is_rover).
var tank := Expedition.ROVER_TANK
## Damage taken per block (cells missing here are whole).
var wear := {}
## What the cargo containers carry: {item id: count}.
var hold := {}
## Seconds towards the refineries' next batch (counted by the world's authority).
var refine_timer := 0.0
## The recipe its station assemblers make from the hold ("" none), and seconds towards the next one.
var assembly := ""
var assemble_timer := 0.0
## kJ in its batteries, and the share (0 … 1) of its power draw met (`Ship.power_step`, run by the
## world's authority; guests hear both with the ship sync).
var charge := 0.0
var power_share := 1.0
## Whose kills a turret's bolts are: the pilot's, else its builder's while they're still here (in
## `present`, the peers in the game), else 0, the world's authority.
static func turret_credit(pilot: int, built_by: int, present: Array) -> int:
	if pilot != 0:
		return pilot
	return built_by if present.has(built_by) else 0


## Impacts harder than this (change in speed, m/s) break blocks where they hit.
const CRASH_SPEED := 9.0

## A block broke off; the world splits the ship if it no longer holds together.
signal block_destroyed(ship_body: ShipBody, cell: Vector3i, kind: String)
## Air density 0 … 1 where it flies (set by the world).
var air := 0.0
var _parts: Array[Node] = []
var _flames: Array[Node3D] = []
## Last physics step's fall speed, to see a landing's sudden stop (a puff of dust under the ship).
var _fall := 0.0
## Drill bits, spun while someone flies the ship.
var _bits: Array[Node3D] = []
## Turret cell -> its head, which the world aims; and seconds until each fires again.
var heads := {}
var turret_ready := {}
## Cell -> its look, to scorch as it wears.
var _looks := {}
## Scorch overlays by step of wear (1 … SCORCH_STEPS), shared by every ship.
static var _scorch: Array[Material] = []
const SCORCH_STEPS := 4

## v12, ships that look alive. Every ship body in the world, for connectors reaching for a partner.
static var _all: Array[ShipBody] = []
## Landing gear legs (folded up in flight), connector rings (turning while a partner is near), the
## cockpits' cabin lights, and the nav lights: [lens, kind] with kind "port", "starboard" or "strobe".
var _legs: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _cabins: Array[OmniLight3D] = []
var _navs: Array = []
## How far down the gear stands, 0 folded … 1 down, and the seconds until the ground is looked for again.
var _gear_down := 1.0
var _gear_want := 1.0
var _gear_timer := 0.0
## Whether a connector has a partner in reach, looked for twice a second; how fast its rings turn.
var _dock_near := false
var _dock_timer := 0.0
var _ring_spin := 0.0
## Seconds until a badly worn block next throws sparks.
var _spark_timer := 1.0
## The gear folds up above this height over the ground (m, at its own scale) and comes down below it.
const GEAR_FOLD_HEIGHT := 14.0
## Folded legs keep this much of their length, tucked under the plate.
const GEAR_TUCKED := 0.12
## A block worn past this share of its strength sparks now and then.
const SPARK_WEAR := 0.6
## Port red, starboard green and the white strobe.
const NAV_COLORS := {"port": Color(1.0, 0.15, 0.1), "starboard": Color(0.15, 1.0, 0.3), "strobe": Color(1.0, 1.0, 1.0)}


func _ready() -> void:
	_apply_gravity()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 8
	if remote:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	linear_damp = 0.0
	angular_damp = 0.4
	_all.append(self)
	_rebuild()


func _exit_tree() -> void:
	_all.erase(self)


## Whether this ship floats in its own zero-g now.
func floats() -> bool:
	return ZeroG.ship_floats(void_world, over_void)


## Set whether the ship is over the open void; its gravity follows (only on a change, as the body resets).
func set_over_void(v: bool) -> void:
	if v == over_void:
		return
	over_void = v
	_apply_gravity()


func _apply_gravity() -> void:
	gravity_scale = ZeroG.ship_gravity(gravity, void_world, over_void) / float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func add_block(cell: Vector3i, kind: String, dir: int) -> void:
	ship.add(cell, kind, dir)
	_rebuild()


## Take a block off; returns what it cost.
func remove_block(cell: Vector3i) -> Dictionary:
	var kind: String = ship.blocks[cell].kind
	ship.blocks.erase(cell)
	_rebuild()
	return ship.block_cost(kind)


## The block a world point on this ship's surface belongs to, nudged `inward` metres into the hull.
func cell_at(point: Vector3, normal: Vector3, inward: float) -> Vector3i:
	var local := to_local(point - normal * inward)
	return Vector3i((local / ship.cell_size()).round())


## Wheels: each casts down for the ground and, where it touches, holds the ship up on a spring, grips
## sideways, and drives along the ship's forward axis; on the ground, left and right steer.
## Where this ship's connectors (and a station's docking ports) are, in the world.
func connector_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for cell: Vector3i in ship.blocks:
		if ship.blocks[cell].kind in ["connector", "docking_port"]:
			out.append(global_transform * (Vector3(cell) * ship.cell_size()))
	return out


## Whether one of this ship's connectors is within reach of one of `other`'s.
func connects_to(other: ShipBody) -> bool:
	for p in connector_points():
		for q in other.connector_points():
			if p.distance_to(q) <= Ship.DOCK_REACH * maxf(ship.grows(1), other.ship.grows(1)):
				return true
	return false


## Whether a landing gear stands on something below it (ground, a floor, another ship): the ship can
## lock there.
func gear_on_ground() -> bool:
	var space := get_world_3d().direct_space_state
	for cell: Vector3i in ship.blocks:
		if ship.blocks[cell].kind != "landing_gear":
			continue
		var origin := global_transform * (Vector3(cell) * ship.cell_size())
		var q := PhysicsRayQueryParameters3D.create(origin, origin - global_transform.basis.y * Ship.GEAR_REACH * ship.grows(1))
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			return true
	return false


## Where each wheel within reach of the ground on `gen` meets it, for tyre tracks. Read from the ground's
## height, not the physics, so guests' frozen copies of a rover lay tracks too.
func wheels_down(gen: TerrainGen) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for cell in ship.wheels():
		var origin := global_transform * (Vector3(cell) * ship.cell_size())
		var ground := gen.height(origin.x, origin.z)
		if origin.y - ground <= Ship.WHEEL_REACH:
			out.append(Vector3(origin.x, ground, origin.z))
	return out


func _drive(_delta: float, basis_now: Basis) -> void:
	var wheels := ship.wheels()
	if wheels.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var down := -basis_now.y
	var share := mass / wheels.size()
	var grounded := 0
	for cell in wheels:
		var origin := global_transform * (Vector3(cell) * ship.cell_size())
		var q := PhysicsRayQueryParameters3D.create(origin, origin + down * Ship.WHEEL_REACH)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		grounded += 1
		var at: Vector3 = hit.position
		var offset := at - global_position
		var compression := Ship.WHEEL_REACH - origin.distance_to(at)
		var v := linear_velocity + angular_velocity.cross(offset)
		# Spring holding a share of the weight at half compression, damped against bouncing.
		var spring := compression * share * gravity * 2.0 / (Ship.WHEEL_REACH * 0.5) - v.dot(-down) * share * 3.0
		apply_force(-down * maxf(0.0, spring), offset)
	_grip = float(grounded) / wheels.size()
	if grounded > 0:
		# Tyres drive forward, applied at the centre: uneven grip under one wheel mustn't twist the rover.
		apply_central_force(-basis_now.z * -move_input.z * Ship.WHEEL_DRIVE * grounded)
		apply_torque(basis_now.y * -move_input.x * Ship.WHEEL_STEER * grounded)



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
	var left := ship.hp(ship.blocks[cell].kind) - float(wear.get(cell, 0.0)) - amount
	if left > 0.0:
		wear[cell] = float(wear.get(cell, 0.0)) + amount
		_show_wear(cell)
		return false
	var kind: String = ship.blocks[cell].kind
	wear.erase(cell)
	ship.blocks.erase(cell)
	_rebuild()
	block_destroyed.emit(self, cell, kind)
	return true


## Share of wheels on the ground this step (0 with none, or no wheels).
var _grip := 0.0


## Hard contacts break the block nearest where they hit, more the harder the hit. On the ground, tyres
## take out sideways slide and hold the heading unless you steer: done on the velocity itself, which stays
## stable where stiff grip forces fought each other and the drive.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _grip > 0.0 and not remote:
		var b := state.transform.basis.orthonormalized()
		var k := minf(1.0, state.step * 10.0) * _grip
		state.linear_velocity -= b.x * state.linear_velocity.dot(b.x) * k
		if absf(move_input.x) < 0.05:
			state.angular_velocity -= b.y * state.angular_velocity.dot(b.y) * k
	for i in state.get_contact_count():
		var dv := state.get_contact_impulse(i).length() / maxf(mass, 1.0)
		if dv < CRASH_SPEED:
			continue
		# Despite its name, this is the contact point in world space.
		var at := to_local(state.get_contact_local_position(i))
		var nearest := Vector3i.ZERO
		var best := INF
		for c: Vector3i in ship.blocks:
			var d := (Vector3(c) * ship.cell_size()).distance_to(at)
			if d < best:
				best = d
				nearest = c
		damage.call_deferred(nearest, (dv - CRASH_SPEED) * 40.0)


## Scorch a block's look the more it's worn: soot spreading over it in a few steps.
func _show_wear(cell: Vector3i) -> void:
	if not _looks.has(cell):
		return
	var share := float(wear.get(cell, 0.0)) / ship.hp(ship.blocks[cell].kind)
	var step := clampi(ceili(share * SCORCH_STEPS), 0, SCORCH_STEPS)
	var overlay: Material = Snowfall.rest() if step == 0 else _scorch_material(step)
	for m: Node in (_looks[cell] as Node).find_children("*", "MeshInstance3D", true, false):
		if not (m as Node3D).get_parent().name == "Flame":
			(m as MeshInstance3D).material_overlay = overlay


static func _scorch_material(step: int) -> Material:
	while _scorch.size() < SCORCH_STEPS:
		var m := ShaderMaterial.new()
		m.shader = preload("res://game/ships/scorch.gdshader")
		m.set_shader_parameter("amount", 0.15 + 0.6 * float(_scorch.size() + 1) / SCORCH_STEPS)
		_scorch.append(m)
	return _scorch[step - 1]


func _rebuild() -> void:
	for n in _parts:
		n.queue_free()
	_parts.clear()
	_flames.clear()
	_bits.clear()
	heads.clear()
	_looks.clear()
	_legs.clear()
	_rings.clear()
	_cabins.clear()
	_navs.clear()
	for cell: Vector3i in ship.blocks:
		var b: Dictionary = ship.blocks[cell]
		# Wheels have no box: the ship rides on their suspension, not on them.
		if not Ship.BLOCKS[b.kind].get("wheel", false):
			var shape := BoxShape3D.new()
			shape.size = Vector3.ONE * ship.cell_size()
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position = Vector3(cell) * ship.cell_size()
			add_child(col)
			_parts.append(col)
		var look := ShipLook.block(b.kind, int(b.dir))
		look.position = Vector3(cell) * ship.cell_size()
		look.scale = Vector3.ONE * ship.grows(1)
		add_child(look)
		_parts.append(look)
		_looks[cell] = look
		_show_wear(cell)
		var flame := look.get_node_or_null("Flame") as Node3D
		if flame:
			flame.set_meta("dir", int(b.dir))
			_flames.append(flame)
			# Smoke left hanging behind a burning nozzle while there is air to hold it.
			var trail := Effects.trail()
			trail.name = "Trail"
			flame.add_child(trail)
		var bit := look.find_child("Bit", true, false) as Node3D
		if bit:
			_bits.append(bit)
		var head := look.get_node_or_null("Head") as Node3D
		if head:
			heads[cell] = head
		var legs := look.get_node_or_null("Legs") as Node3D
		if legs:
			legs.scale = Vector3(1.0, lerpf(GEAR_TUCKED, 1.0, _gear_down), 1.0)
			_legs.append(legs)
		var rings := look.get_node_or_null("Rings") as Node3D
		if rings:
			_rings.append(rings)
		var cabin := look.get_node_or_null("Cabin") as OmniLight3D
		if cabin:
			_cabins.append(cabin)
	_add_nav_lights()
	mass = maxf(1.0, ship.mass())
	center_of_mass = ship.centre_of_mass()


func _process(delta: float) -> void:
	if pilot_peer != 0:
		for bit in _bits:
			bit.rotate_object_local(Vector3.UP, delta * 9.0 * power_share)
	_animate_gear(delta)
	_animate_connectors(delta)
	_animate_lights()
	_throw_sparks(delta)


## v12: nav lights at the ship's edges: red on its port (-x) side, green on starboard (+x), a white strobe on
## top at the back. A lone block (a dropped crate, a seed station) gets none.
func _add_nav_lights() -> void:
	if ship.blocks.size() < 2:
		return
	var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var hi := -lo
	for cell: Vector3i in ship.blocks:
		lo = Vector3i(mini(lo.x, cell.x), mini(lo.y, cell.y), mini(lo.z, cell.z))
		hi = Vector3i(maxi(hi.x, cell.x), maxi(hi.y, cell.y), maxi(hi.z, cell.z))
	var size := ship.cell_size()
	var mid := (Vector3(lo) + Vector3(hi)) * 0.5
	var spots := {
		"port": Vector3(lo.x - 0.52, mid.y, mid.z),
		"starboard": Vector3(hi.x + 0.52, mid.y, mid.z),
		"strobe": Vector3(mid.x, hi.y + 0.52, hi.z),
	}
	for kind: String in spots:
		var lens := ShipLook.nav_light(NAV_COLORS[kind])
		lens.position = spots[kind] * size
		lens.scale = Vector3.ONE * ship.grows(1)
		add_child(lens)
		_parts.append(lens)
		_navs.append([lens, kind])


## v12: the gear comes down near the ground and folds up in flight; parked or unflown it stays down.
func _animate_gear(delta: float) -> void:
	if _legs.is_empty():
		return
	_gear_timer -= delta
	if _gear_timer <= 0.0:
		_gear_timer = 0.3
		_gear_want = 1.0
		if (piloted or pilot_peer != 0) and is_inside_tree():
			var reach := GEAR_FOLD_HEIGHT * ship.grows(1)
			var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * reach)
			q.exclude = [get_rid()]
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				_gear_want = 0.0
	if is_equal_approx(_gear_down, _gear_want):
		return
	_gear_down = move_toward(_gear_down, _gear_want, delta * 0.8)
	# Eased, so the legs swing out slowly and settle.
	var s := lerpf(GEAR_TUCKED, 1.0, smoothstep(0.0, 1.0, _gear_down))
	for legs in _legs:
		legs.scale = Vector3(1.0, s, 1.0)


## v12: connector rings turn slowly while a partner's connector is near, fast once in reach to lock.
func _animate_connectors(delta: float) -> void:
	if _rings.is_empty():
		return
	_dock_timer -= delta
	if _dock_timer <= 0.0:
		_dock_timer = 0.5
		_dock_near = false
		var lock := false
		for other in _all:
			if other == self or not is_instance_valid(other) or other.connector_points().is_empty():
				continue
			if connects_to(other):
				lock = true
				break
			if global_position.distance_to(other.global_position) < 40.0:
				_dock_near = true
		if lock:
			_dock_near = true
			_ring_spin = 6.0
		else:
			_ring_spin = 1.5 if _dock_near else 0.0
	if _ring_spin <= 0.0:
		return
	for rings in _rings:
		rings.rotate_object_local(Vector3.UP, delta * _ring_spin)
		rings.rotate_object_local(Vector3.RIGHT, delta * _ring_spin * 0.37)


## v12: nav lights pulse, the strobe flashes once every 1.2 s, cabins brighten while flown.
func _animate_lights() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var strobe := fmod(t + float(sid) * 0.37, 1.2) < 0.08
	for n: Array in _navs:
		var lens := n[0] as MeshInstance3D
		var lamp := lens.get_node("Lamp") as OmniLight3D
		if n[1] == "strobe":
			lens.visible = strobe
		else:
			lamp.light_energy = 0.6 + 0.25 * sin(t * 2.0)
	var flown := piloted or pilot_peer != 0
	for cabin in _cabins:
		cabin.light_energy = (0.9 if flown else 0.2) * (0.92 + 0.08 * sin(t * 13.0))


## v12: a block worn past SPARK_WEAR throws sparks every second or two, so a damaged ship looks it.
func _throw_sparks(delta: float) -> void:
	if wear.is_empty():
		return
	_spark_timer -= delta
	if _spark_timer > 0.0:
		return
	_spark_timer = randf_range(0.8, 2.0)
	var worst := Vector3i.ZERO
	var share := 0.0
	for cell: Vector3i in wear:
		if not ship.blocks.has(cell):
			continue
		var s := float(wear[cell]) / ship.hp(ship.blocks[cell].kind)
		if s > share:
			share = s
			worst = cell
	if share < SPARK_WEAR or not is_inside_tree():
		return
	var at := global_transform * (Vector3(worst) * ship.cell_size())
	Effects.sparks(get_parent(), at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), global_basis.y)


func _physics_process(delta: float) -> void:
	for f in _flames:
		f.visible = false
		_smoke(f, false)
	_touchdown()
	if remote or not piloted or ship.blocks.is_empty():
		return
	var g := Vector3(0, -ZeroG.ship_gravity(gravity, void_world, over_void), 0)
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
	# In zero-g there is no horizon: with the mouse still the gyros only hold the ship's heading.
	var level := 0.0 if floats() else 1.5
	var pitch := turn_input.x * TURN_RATE if absf(turn_input.x) > 0.05 else up_local.z * level
	# On wheels, steering asks the gyros for the turn too, rather than having them hold the heading.
	var yaw := turn_input.y * TURN_RATE + (-move_input.x * 0.9 if _grip > 0.0 else 0.0)
	var target := Vector3(pitch, yaw, -up_local.x * level)
	var torque_max := ship.torque() + (COCKPIT_TORQUE if ship.has_cockpit() else 0.0)
	var t := (target - w_local) * mass * 6.0
	t = t.limit_length(torque_max)
	apply_torque(basis_now * t)
	_drive(delta, basis_now)
	# v12: how hard each way is pushed (0 … 1 of what its thrusters can make), for the flames' throttle.
	var throttle := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for axis in 3:
		var side := axis * 2 if want[axis] > 0.0 else axis * 2 + 1
		var cap: float = thrust[side]
		if cap > 0.0:
			throttle[side] = clampf(absf(want[axis]) / cap, 0.0, 1.0)
	# Nozzles gimbal a little into the turn asked for.
	var gimbal := target.limit_length(1.0) * 0.18
	for f in _flames:
		# A nozzle pointing along axis d fires when the ship is pushed the other way.
		var push := Ship.AXES.find(-Ship.AXES[int(f.get_meta("dir"))])
		var share: float = throttle[push]
		f.visible = fired[push]
		_smoke(f, fired[push] and air > 0.2)
		if not f.has_meta("rest"):
			f.set_meta("rest", f.basis)
		var rest: Basis = f.get_meta("rest")
		var nozzle := Vector3(Ship.AXES[int(f.get_meta("dir"))])
		var tilt := nozzle.cross(gimbal)
		f.basis = (Basis(tilt.normalized(), tilt.length()) if tilt.length() > 0.001 else Basis.IDENTITY) * rest
		# The flame grows with the throttle and its length pulses as it burns; its light follows.
		var size := 0.35 + 0.75 * share
		f.scale = Vector3(0.7 + 0.3 * share, size * randf_range(0.85, 1.15), 0.7 + 0.3 * share)
		var glow := f.get_node_or_null("Glow") as OmniLight3D
		if glow:
			glow.light_energy = 3.0 * share * randf_range(0.8, 1.0)


## A nozzle's smoke trail on or off (only switched when it changes, so the puffs already out drift on).
func _smoke(flame: Node3D, on: bool) -> void:
	var trail := flame.get_node_or_null("Trail") as CPUParticles3D
	if trail and trail.emitting != on:
		trail.emitting = on


## A ship coming down hard on something: falling at over 2.5 m/s one step and nearly stopped the next.
## Kicks up the ground's dust under it and a ring, scaled by how hard it came down.
func _touchdown() -> void:
	var fall := -linear_velocity.y
	if _fall > 2.5 and fall < 0.6 and not floats():
		var dust := Color(0.55, 0.5, 0.45)
		var main := get_parent()
		if main and main.has_method("_ground_dust"):
			dust = main.call("_ground_dust")
		var size := clampf(_fall / 4.0, 0.8, 3.0) * ship.grows(1)
		Effects.dust(get_parent(), global_position, dust, size * 1.5)
		Effects.shockwave(get_parent(), global_position - global_basis.y * ship.cell_size(), dust.lightened(0.2), size * 2.5)
	_fall = fall
