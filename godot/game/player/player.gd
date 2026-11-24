## The player: a suited pilot that walks, runs and jumps on the moon, seen over the shoulder. The camera
## orbits with the mouse and a spring arm pulls it in front of anything between it and you.
class_name VoidPlayer
extends CharacterBody3D

## How fast the body turns to face where it goes (per second).
const TURN_RATE := 12.0
## The view frames you as Come Up's FollowCamera does; that class can't be used whole, since Outhold's
## camera also locks on and chases ships.
const CAMERA_DISTANCE := FollowCamera.ARM_LENGTH
const MOUSE_SENSITIVITY := FollowCamera.MOUSE_RADIANS_PER_PIXEL
const PITCH_MIN := deg_to_rad(FollowCamera.PITCH_MIN_DEG)
const PITCH_MAX := deg_to_rad(FollowCamera.PITCH_MAX_DEG)
## Past this jump in one frame (a respawn, a teleport) the view snaps instead of trailing.
const CAMERA_SNAP := 5.0
## Past this weight, stamina drains even at rest.
const CARRY_LIMIT := 300.0
const SWING_STAMINA := 6.0
## How much a raised guard soaks per blow.
const BLOCK_POWER := 12.0

var rig := PilotRig.new()
## This body's gravity relative to Outhold's.
var gravity_scale := 1.0
## Where the water stands here (set by the world); deeper than chest height, you swim.
var water_level := -INF
const SWIM_DEPTH := 1.2
const SWIM_SPEED := 2.6
## The tallest ledge (metres) the pilot walks up without jumping: a floor slab, a rock lip.
const STEP_HEIGHT := 0.3
var _swimming := false
## Mouse sensitivity from settings (1 = the default feel).
var sensitivity := 1.0
var vitals := Vitals.new()
var inventory := {}
## Whether the air here can be breathed (set by the world each frame).
var breathable := false
## The thermal strain here (set by the world each frame, see Cold): reserve lost per second outside,
## whether shelter or a heater restores it, and what it regains by itself.
var chill := 0.0
## Whether an oxygen relay is refilling the suit (set by the world each frame).
var refill := false
var warm := false
var ease := 0.0
## Waking weakened from a fall (see Hardship), and how hard blows land in this world.
var trauma := Hardship.none()
## How worn your drills and weapons are (see Gear.condition).
var condition := {}
var damage_scale := 1.0
## Seconds left putting a patch on, or 0; you move slowly and can't swing meanwhile.
var patching := 0.0
const PATCH_SECONDS := 1.5
var _rng := RandomNumberGenerator.new()
## Running this frame (air and stamina drain faster).
var sprinting := false
## Seconds until the tool can swing again.
var _swing_cooldown := 0.0
## The light combo: the step the last swing played (-1 for none) and how long ago it started.
var _combo_step := -1
## The last move other players' copies of you should show: its name ("swing", "hold", "heavy", "cancel",
## "dodge", "patch"), a count that changes with every move so a lost update can't replay or drop one, and
## the combo step or the dodge's direction it needs.
var move := {"name": "", "n": 0, "step": 0, "dir": Vector3.ZERO}
var _since_swing := INF
## The creature locked onto, or null: the camera keeps turning to it and you face it, strafing as you
## move. It lets go when the creature dies or gets past Combat.LOCK_BREAK.
var lock_target: Creature = null
## Seconds the strike has been held down, or -1 when it isn't: released early it is a light swing, held
## past Combat.HEAVY_HOLD a heavy one.
var _charging := -1.0
## The drill in hand (the best one carried, or "") and its model.
var _drill := ""
var _drill_model: MeshInstance3D = null

## A swing lands on something: the world decides what (set by Main).
signal swung(from: Vector3, direction: Vector3, heavy: bool, step: int)
## A held strike is wound up: let go for a heavy swing.
signal charged
signal died
signal swing_started
## A boost dodge fired (for its flame and sound).
signal dodged
## Hit the ground hard enough to hurt.
signal landed_hard(damage: float)
## The suit cracked: `level` cracks now.
signal breached(level: int)
## A patch went on: the suit is whole again.
signal patched

## Seconds since the guard went up, or -1 when it's down; a blow inside the parry window is parried.
var _guard_up := -1.0
## Seconds into the current dodge, or -1 when not dodging; and which way it skids (world, flat).
var _dodge_time := -1.0
var _dodge_dir := Vector3.ZERO
var dead := false
## In build mode the mouse places pieces instead of swinging.
var building := false
## The ship you're flying, or null.
var piloting: ShipBody = null
## Physics frames left before a pilot who just stepped out of a ship turns solid again (see leave_ship).
var _ghost_frames := 0
const GHOST_FRAMES := 3
## How far the camera sits behind a ship you fly (metres).
const SHIP_CAMERA_DISTANCE := 16.0
## The meals you're on: {food id: seconds left} (see Food).
var meals := {}
var camera := Camera3D.new()
## Camera shake left (0 … 1); see shake().
var _shake := 0.0
## Yaw and pitch of the view, in radians.
var view_yaw := 0.0
var view_pitch := -0.3
var _yaw_pivot := Node3D.new()
var _pitch_pivot := Node3D.new()
var _arm := SpringArm3D.new()
var _shake_time := 0.0
## A landed blow's punch on the view: a nudge sideways along it (m) and a quick zoom in (degrees), both
## springing back.
var _nudge := 0.0
## The view's angle before the punch: widening with speed.
var _base_fov := FollowCamera.FOV_DEG
var _fov_kick := 0.0
var _facing := 0.0


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	add_child(rig)
	# The view rig follows the body without inheriting its turns.
	_yaw_pivot.top_level = true
	add_child(_yaw_pivot)
	_yaw_pivot.add_child(_pitch_pivot)
	_arm.spring_length = CAMERA_DISTANCE
	_arm.margin = FollowCamera.ARM_MARGIN
	_arm.add_excluded_object(get_rid())
	_pitch_pivot.add_child(_arm)
	_arm.add_child(camera)
	camera.fov = FollowCamera.FOV_DEG
	camera.far = 6000.0
	camera.current = true
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not building:
		if _can_swing():
			_charging = 0.0
	elif event.is_action_released("use") and _charging >= 0.0:
		if _charging >= VoidCombat.HEAVY_HOLD:
			_try_heavy()
		else:
			_try_swing()
		_charging = -1.0
	elif event.is_action_pressed("dodge") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not building:
		_cancel_charge()
		try_dodge()
	elif event.is_action_pressed("block"):
		_cancel_charge()
		_guard_up = 0.0
	elif event.is_action_released("block"):
		_guard_up = -1.0
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and piloting != null:
		# Flying, the mouse steers the ship: pitch and yaw rates, eased back to zero each frame.
		var m := event as InputEventMouseMotion
		piloting.turn_input = (piloting.turn_input + Vector2(-m.relative.y, -m.relative.x) * 0.02).limit_length(1.0)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		if lock_target == null:
			view_yaw -= motion.relative.x * MOUSE_SENSITIVITY * sensitivity
		view_pitch = clampf(view_pitch - motion.relative.y * MOUSE_SENSITIVITY * sensitivity, PITCH_MIN, PITCH_MAX)


func _physics_process(delta: float) -> void:
	if _ghost_frames > 0:
		_ghost_frames -= 1
		if _ghost_frames == 0:
			(get_child(0) as CollisionShape3D).disabled = false
	if piloting != null:
		_fly()
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Sprinting needs stamina; once spent, you walk until some comes back.
	sprinting = Input.is_action_pressed("sprint") and input != Vector2.ZERO and vitals.stamina > 1.0
	var gait := FootMotor.Gait.SPRINT if sprinting else FootMotor.Gait.WALK if Input.is_action_pressed("walk") else FootMotor.Gait.RUN
	meals = Food.step(meals, delta)
	var fed := Food.bonus(meals)
	trauma = Hardship.step(trauma, delta)
	var weak := Hardship.max_scale(trauma)
	vitals.max_health = (100.0 + float(fed.health)) * weak
	vitals.max_stamina = (100.0 + float(fed.stamina)) * weak
	vitals = vitals.step({"dt": delta, "breathable": breathable, "sprinting": sprinting, "encumbered": Inventory.total_weight(inventory) > CARRY_LIMIT, "health_regen": float(fed.regen), "refill": refill, "chill": chill, "warm": warm, "ease": ease})
	# Once afloat you stay afloat until the water is shallow enough to stand in.
	var depth := water_level - global_position.y
	_swimming = depth > SWIM_DEPTH or (_swimming and depth > SWIM_DEPTH * 0.6)
	var swimming := _swimming
	var speed := SWIM_SPEED if swimming else FootMotor.speed(gait) * (0.5 if blocking() or patching > 0.0 else 1.0)
	if patching > 0.0:
		patching -= delta
		if patching <= 0.0:
			patching = 0.0
			vitals.breach = 0
			patched.emit()
	if dead:
		input = Vector2.ZERO
	# Movement is relative to where the camera looks.
	var wish := Vector3(input.x, 0, input.y).rotated(Vector3.UP, view_yaw)
	var move := wish * speed
	if _dodge_time >= 0.0:
		# A dodge skids on regardless of the sticks until it's spent.
		_dodge_time += delta
		move = _dodge_dir * (VoidCombat.DODGE_DISTANCE / VoidCombat.DODGE_SECONDS)
		input = Vector2.ZERO
		velocity.x = move.x
		velocity.z = move.z
		if _dodge_time >= VoidCombat.DODGE_SECONDS:
			_dodge_time = -1.0
			# The skid ends at running pace, not coasting on at dodge speed.
			var carried := Vector3(velocity.x, 0, velocity.z).limit_length(speed)
			velocity.x = carried.x
			velocity.z = carried.z
	else:
		var flat := FootMotor.planar(Vector3(velocity.x, 0, velocity.z), wish, speed, 1.0 if is_on_floor() or swimming else FootMotor.AIR_CONTROL, delta)
		velocity.x = flat.x
		velocity.z = flat.z
	if swimming:
		# Afloat: drift up to float at the surface, Space rises faster, Shift dives.
		var float_to := water_level - SWIM_DEPTH * 1.15
		var rise := clampf((float_to - global_position.y) * 2.0, -2.0, 4.0)
		if Input.is_action_pressed("jump"):
			rise = 2.5
		elif Input.is_action_pressed("sprint"):
			rise = -2.0
		velocity.y = lerpf(velocity.y, rise, minf(1.0, delta * 4.0))
	elif is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = FootMotor.JUMP_SPEED
	else:
		velocity.y -= FootMotor.GRAVITY * gravity_scale * delta
	var falling := -velocity.y if not is_on_floor() and not swimming else 0.0
	StepUp.apply(self, delta, 0.35, STEP_HEIGHT)
	move_and_slide()
	if falling > 0.0 and is_on_floor():
		_land(falling)

	var moving := input.length() > 0.1
	if charged_up() or lock_target != null:
		# Wound up or locked on, you keep facing where you'll strike, strafing if you move.
		_facing = lerp_angle(_facing, view_yaw + PI, minf(1.0, delta * TURN_RATE))
	elif moving:
		# Face where the body is going, not where the stick points: a reversal plants, then turns.
		var flat := Vector3(velocity.x, 0, velocity.z)
		var go := flat if flat.length() >= FootMotor.PIVOT_SPEED else move
		var target := atan2(go.x, go.z)
		_facing = lerp_angle(_facing, target, minf(1.0, delta * TURN_RATE))
	rig.rotation.y = _facing
	rig.loop = PilotRig.Loop.RUN if moving and sprinting else PilotRig.Loop.MOVE if moving else PilotRig.Loop.IDLE
	rig.speed = Vector2(velocity.x, velocity.z).length()
	rig.airborne = not is_on_floor() and not swimming
	rig.vertical_speed = velocity.y
	rig.wear(Gear.best(inventory, "suit"))
	_hold(Gear.best(inventory, "drill"))


## Eat the best food you carry that you aren't already eating; returns its id, or "" if none fits.
func eat() -> String:
	var id := Food.pick(inventory, meals)
	if id == "":
		return ""
	inventory = Inventory.pay(inventory, {id: 1})
	meals = Food.eat(meals, id)
	return id


## A blow you land along `along` (world) at `amount` (0 … 1): the view nudges with it and zooms in a touch.
func punch(along: Vector3, amount: float) -> void:
	_nudge = along.dot(camera.global_basis.x) * 0.12 * amount
	_fov_kick = 5.0 * amount


## Shake the view by `amount` (0 … 1): a hit taken or landed, a hard landing.
func shake(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))


## Touched down at `speed` m/s: a hard landing hurts (armour doesn't help; your legs take it).
func _land(speed: float) -> void:
	var hurt := VoidCombat.fall_damage(speed) * damage_scale
	if hurt <= 0.0 or dead:
		return
	vitals.health = maxf(0.0, vitals.health - hurt)
	if speed >= VoidCombat.FALL_BREACH:
		_crack()
	rig.flinch(rig.front())
	shake(0.5 + hurt / 60.0)
	landed_hard.emit(hurt)
	if vitals.health <= 0.0:
		dead = true
		died.emit()


func _crack() -> void:
	if dead or vitals.breach >= Vitals.BREACH_MAX:
		return
	vitals.breach += 1
	breached.emit(vitals.breach)


## Start sealing the suit's cracks with a Suit Patch; false (and nothing used) if it's whole or you have
## none.
func start_patch() -> bool:
	if dead or patching > 0.0 or vitals.breach == 0 or Inventory.count(inventory, "suit_patch") == 0:
		return false
	inventory = Inventory.pay(inventory, {"suit_patch": 1})
	patching = PATCH_SECONDS
	rig.patch(PATCH_SECONDS)
	_moved("patch", 0, Vector3.ZERO)
	return true


## Fire the suit's boost: skid out of trouble the way you steer, or back. Needs footing, stamina and a
## breath of air; it cuts short a swing.
func try_dodge() -> bool:
	if dead or _dodge_time >= 0.0 or not is_on_floor() or _swimming or piloting != null:
		return false
	var spent := vitals.spend_stamina(VoidCombat.DODGE_STAMINA)
	if spent == null or spent.oxygen < VoidCombat.DODGE_AIR:
		return false
	vitals = spent
	vitals.oxygen -= VoidCombat.DODGE_AIR
	var steer := VoidCombat.dodge_direction(Input.get_vector("move_left", "move_right", "move_forward", "move_back"))
	_dodge_dir = Vector3(steer.x, 0, steer.y).rotated(Vector3.UP, view_yaw)
	_dodge_time = 0.0
	# Skidding forward or aside you turn into it; skidding back you keep facing the danger.
	if steer.y < 0.5:
		_facing = atan2(_dodge_dir.x, _dodge_dir.z)
	rig.dash(_dodge_dir, VoidCombat.DODGE_SECONDS)
	_moved("dodge", 0, _dodge_dir)
	dodged.emit()
	return true


func dodging() -> bool:
	return VoidCombat.dodge_guards(_dodge_time)


## Whether the guard is up (held block).
func blocking() -> bool:
	return _guard_up >= 0.0 and not dead


## A creature's strike from `from` (where it stands) reaches you: block, parry or take it. Returns the
## outcome.
func receive_hit(raw: float, from: Vector3) -> VoidCombat.Outcome:
	var result := VoidCombat.incoming(raw * damage_scale, {
		"blocking": blocking(), "parrying": blocking() and _guard_up <= VoidCombat.PARRY_WINDOW, "dodging": dodging(),
		"stamina": vitals.stamina, "block_power": BLOCK_POWER, "armor": Gear.armor(inventory),
	})
	vitals.stamina = maxf(0.0, vitals.stamina - float(result.stamina_cost))
	vitals.health = maxf(0.0, vitals.health - float(result.damage))
	if result.outcome == VoidCombat.Outcome.PARRIED:
		rig.deflect()
	elif result.outcome == VoidCombat.Outcome.GUARD_BREAK:
		rig.guard_break()
	if float(result.damage) > 0.0:
		if result.outcome != VoidCombat.Outcome.GUARD_BREAK:
			rig.flinch(from)
		shake(0.35 + float(result.damage) / 40.0)
		if _rng.randf() < VoidCombat.breach_chance(float(result.damage)):
			_crack()
	if vitals.health <= 0.0 and not dead:
		dead = true
		died.emit()
	return result.outcome


## A meteor's blast reaches you: no guard stops it and it always cracks the suit, but a boost dodge in
## time skids you clear, and the suit's armour takes its bite.
func take_impact(raw: float) -> void:
	if dead or dodging() or raw <= 0.0:
		return
	var hurt := VoidCombat.apply_armor(raw * damage_scale, Gear.armor(inventory))
	vitals.health = maxf(0.0, vitals.health - hurt)
	rig.stagger()
	shake(0.8)
	_crack()
	if vitals.health <= 0.0:
		dead = true
		died.emit()


## A lightning bolt: no guard or armour stops it (the suit is metal), but a boost dodge in time does.
func take_shock(raw: float) -> void:
	if dead or dodging() or raw <= 0.0:
		return
	vitals.health = maxf(0.0, vitals.health - raw * damage_scale)
	rig.stagger()
	shake(0.9)
	if vitals.health <= 0.0:
		dead = true
		died.emit()


func _can_swing() -> bool:
	return _swing_cooldown <= 0.0 and not blocking() and not dead and patching <= 0.0


## A light swing: quick and cheap.
func _try_swing() -> void:
	if not _can_swing():
		return
	var spent := vitals.spend_stamina(SWING_STAMINA)
	if spent == null:
		return
	vitals = spent
	var step := VoidCombat.combo_next(_combo_step, _since_swing)
	_combo_step = step
	_since_swing = 0.0
	_swing_cooldown = VoidCombat.COMBO_COOLDOWN[step]
	# Face where the camera looks, so the blow goes where you aim.
	_facing = view_yaw + PI
	var contact := rig.swing(step)
	_moved("swing", step, Vector3.ZERO)
	swing_started.emit()
	# The blow lands when the tool does in the clip.
	await get_tree().create_timer(contact).timeout
	swung.emit(camera.global_position, -camera.global_basis.z, false, step)


## A heavy swing from a wound-up strike: slower and costlier, it hits harder and staggers.
func _try_heavy() -> void:
	if not _can_swing():
		rig.release_charge()
		_moved("cancel", 0, Vector3.ZERO)
		return
	var spent := vitals.spend_stamina(VoidCombat.HEAVY_STAMINA)
	if spent == null:
		rig.release_charge()
		_moved("cancel", 0, Vector3.ZERO)
		return
	vitals = spent
	_swing_cooldown = VoidCombat.HEAVY_COOLDOWN
	_combo_step = -1
	_facing = view_yaw + PI
	var contact := rig.heavy_swing()
	_moved("heavy", 0, Vector3.ZERO)
	swing_started.emit()
	await get_tree().create_timer(contact).timeout
	swung.emit(camera.global_position, -camera.global_basis.z, true, 0)


## Let go of a strike being wound up without swinging (a guard, a dodge, a fall).
func _cancel_charge() -> void:
	if _charging >= VoidCombat.HEAVY_HOLD:
		rig.release_charge()
		_moved("cancel", 0, Vector3.ZERO)
	_charging = -1.0


## Whether the lock on `lock_target` still holds.
func _lock_holds() -> bool:
	return is_instance_valid(lock_target) and lock_target.state != Creature.State.DEAD and not dead and piloting == null \
		and lock_target.global_position.distance_to(global_position) <= VoidCombat.LOCK_BREAK


func _moved(name: String, step: int, dir: Vector3) -> void:
	move = {"name": name, "n": int(move.n) + 1, "step": step, "dir": dir}


## Whether a held strike is wound up for a heavy swing.
func charged_up() -> bool:
	return _charging >= VoidCombat.HEAVY_HOLD


## The drills modelled in Blender (tools/blender/drills.py, art/drills.glb) by item id, loaded once.
static var _drill_meshes := {}


## Show drill `id` in hand (none for ""), swapping models only when it changes. Each drill is modelled as
## the hand holds it: its grip at the origin, its bit along +z and its top +y.
func _hold(id: String) -> void:
	if id == _drill:
		return
	_drill = id
	if _drill_model != null:
		_drill_model.queue_free()
		_drill_model = null
	if id == "":
		return
	if _drill_meshes.is_empty():
		var scene := (preload("res://art/drills.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_drill_meshes[String(mi.name)] = mi.mesh
		scene.free()
	assert(_drill_meshes.has(id), "drills.glb has no %s (has %s)" % [id, _drill_meshes.keys()])
	_drill_model = MeshInstance3D.new()
	_drill_model.mesh = _drill_meshes[id]
	rig.tool_socket.add_child(_drill_model)


## In the cockpit: keys ask the ship for thrust along its axes; you ride along, out of sight.
func _fly() -> void:
	var m := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var up := (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("sprint") else 0.0)
	piloting.move_input = Vector3(m.x, up, m.y)
	piloting.turn_input *= 0.85
	global_position = piloting.global_position
	velocity = Vector3.ZERO


## Light or put out the suit lamp; lit, it costs air (Vitals.LAMP_DRAIN).
func set_lamp(on: bool) -> void:
	rig.lamp.visible = on
	vitals.lamp = on


## Whether the suit lamp is lit.
func lamp_on() -> bool:
	return rig.lamp.visible


## Take the controls of a ship, or let go of them.
func board(ship: ShipBody) -> void:
	_ghost_frames = 0
	piloting = ship
	ship.piloted = true
	rig.visible = false
	(get_child(0) as CollisionShape3D).disabled = true
	_arm.spring_length = SHIP_CAMERA_DISTANCE
	_arm.add_excluded_object(ship.get_rid())


func leave_ship() -> void:
	var ship := piloting
	ship.piloted = false
	ship.move_input = Vector3.ZERO
	ship.turn_input = Vector2.ZERO
	piloting = null
	rig.visible = true
	_arm.spring_length = CAMERA_DISTANCE
	_arm.remove_excluded_object(ship.get_rid())
	# Step out beside the ship, clear of its widest block, and become solid only once the physics server
	# has the move (_physics_process): it takes the jump a frame or two late, and a solid capsule jumping
	# out of the hull is swept through it and flings the ship away.
	global_position = ship.global_position + ship.global_basis.x * ship.ship.exit_x() + Vector3(0, 1.0, 0)
	velocity = Vector3.ZERO
	_ghost_frames = GHOST_FRAMES


func _process(delta: float) -> void:
	_swing_cooldown -= delta
	_since_swing += delta
	if _charging >= 0.0:
		if dead or patching > 0.0 or building:
			_cancel_charge()
		else:
			var was := _charging
			_charging += delta
			if was < VoidCombat.HEAVY_HOLD and _charging >= VoidCombat.HEAVY_HOLD:
				rig.charge()
				_moved("hold", 0, Vector3.ZERO)
				charged.emit()
	# The right stick looks about (or steers the ship you fly), like the mouse.
	var stick := Controls.look(delta) * sensitivity
	if stick != Vector2.ZERO:
		if piloting != null:
			piloting.turn_input = (piloting.turn_input + Vector2(-stick.y, -stick.x) * 2.0).limit_length(1.0)
		else:
			if lock_target == null:
				view_yaw -= stick.x
			view_pitch = clampf(view_pitch - stick.y, PITCH_MIN, PITCH_MAX)
	if lock_target != null and not _lock_holds():
		lock_target = null
	if lock_target != null:
		view_yaw = lerp_angle(view_yaw, VoidCombat.yaw_toward(global_position, lock_target.global_position), minf(1.0, delta * 8.0))
	if _guard_up >= 0.0:
		_guard_up += delta
	rig.blocking = blocking()
	var goal := global_position + Vector3.UP * FollowCamera.TARGET_HEIGHT
	if piloting != null:
		# Chase camera: behind and above the ship, turning with it.
		goal = piloting.global_position + Vector3(0, Ship.BLOCK, 0)
		view_yaw = lerp_angle(view_yaw, piloting.global_rotation.y, minf(1.0, delta * 4.0))
	var was := _yaw_pivot.global_position
	if was.distance_to(goal) > CAMERA_SNAP:
		_yaw_pivot.global_position = goal
		was = goal
	else:
		_yaw_pivot.global_position = was.lerp(goal, 1.0 - exp(-FollowCamera.FOLLOW_RATE * delta))
	_yaw_pivot.rotation.y = view_yaw
	_pitch_pivot.rotation.x = view_pitch
	var moved := (_yaw_pivot.global_position - was).length() / delta
	_base_fov = lerpf(_base_fov, FollowCamera.fov_for_speed(moved), 1.0 - exp(-FollowCamera.FOV_RATE * delta))
	# FollowCamera's shake: two detuned sines per axis, the offset growing with the square of what's left.
	_shake = maxf(0.0, _shake - FollowCamera.SHAKE_DECAY * delta)
	_shake_time += delta
	var k := _shake * _shake * FollowCamera.SHAKE_METRES
	_nudge = lerpf(_nudge, 0.0, 1.0 - exp(-12.0 * delta))
	_fov_kick = lerpf(_fov_kick, 0.0, 1.0 - exp(-10.0 * delta))
	camera.fov = _base_fov - _fov_kick
	camera.h_offset = k * (sin(_shake_time * 37.0) + 0.5 * sin(_shake_time * 61.0)) + _nudge
	camera.v_offset = k * (sin(_shake_time * 43.0 + 1.3) + 0.5 * sin(_shake_time * 71.0))
