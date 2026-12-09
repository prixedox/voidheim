## The player: a suited pilot that walks, runs and jumps on the moon, seen over the shoulder. The camera
## orbits with the mouse and a spring arm pulls it in front of anything between it and you.
class_name VoidPlayer
extends CharacterBody3D

## How fast the body turns to face where it goes (per second).
const TURN_RATE := 12.0
## The view's arm on foot (see FollowCamera, which frames, locks on and chases ships).
const CAMERA_DISTANCE := FollowCamera.ARM_LENGTH
const PITCH_MIN := deg_to_rad(FollowCamera.PITCH_MIN_DEG)
const PITCH_MAX := deg_to_rad(FollowCamera.PITCH_MAX_DEG)
## Past this weight, stamina drains even at rest.
const CARRY_LIMIT := 300.0
const SWING_STAMINA := 6.0
## How much a raised guard soaks per blow.
const BLOCK_POWER := 12.0

var rig := PilotRig.new()
## This body's gravity relative to Outhold's.
var gravity_scale := 1.0
## On a void world (the Shard Belt), and only the void below you (set by the world each frame): off the
## ground there, you float (see ZeroG).
var void_world := false
var over_void := false
## Floating in zero-g this frame.
var floating := false
## Where the water stands here (set by the world); deeper than chest height, you swim.
var water_level := -INF
const SWIM_DEPTH := 1.2
const SWIM_SPEED := 2.6
## The tallest ledge (metres) the pilot walks up without jumping: a floor slab, a rock lip.
const STEP_HEIGHT := 0.3
var _swimming := false
## The engine's follow camera: the mouse turns it (FollowCamera reads it), the right stick through
## view_yaw and view_pitch.
var view := FollowCamera.new()
var camera: Camera3D = view.camera
## Mouse sensitivity from settings (1 = the default feel).
var sensitivity := 1.0:
	set(v):
		sensitivity = v
		view.sensitivity = v
## Up looks down, from settings.
var invert_y := false
## Field of view on foot from settings: the engine's camera eases to its own 70 degrees and its speed and
## aim kicks; FovTrim nodes take this much off before it runs and put it back after, every frame.
var fov_offset := 0.0
## What the last FovTrim added to camera.fov, taken off again by the first one next frame.
var fov_applied := 0.0
## v12 T3 accessibility, from settings: sprint and block toggled by a press instead of held; camera
## shake off; head bob off (BobSteady steadies the view's height).
var toggle_sprint := false
var toggle_block := false
var shake_on := true
var head_bob := true
## BobSteady's state: the steadied height, and what it took off the camera this frame.
var bob_y := INF
var bob_applied := 0.0
## A toggled sprint's state (Access.held).
var _sprint_on := false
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
## Gear upgraded past level 1 (see Gear.level).
var levels := {}
## Seconds of Rested left (see Rest), and the comfort it was earned at.
var rested := 0.0
## The stims running (see Stims).
var stims := {}
## The suit module fitted (see Modules), "" for none; it comes out when it leaves the pack.
var module := ""
## The jump jet has fired since you left the ground.
var _jetted := false
## Seconds the jump jet's flame still shows: set by a one-shot boost, kept up while zero-g thrust is held.
var jet_flame := 0.0
const JET_FLAME_SECONDS := 0.35
var rested_comfort := 0
var damage_scale := 1.0
## v12 T7: a Creative world's pilot (see Hardship.tune): the jet flies while Space is held, for nothing.
var creative := false
## Climb (and sink) speed of Creative flight, m/s.
const CREATIVE_LIFT := 8.0
## Creative: after flying, hang where you let go instead of falling (cleared on landing).
var _creative_hover := false
## Seconds left putting a patch on, or 0; you move slowly and can't swing meanwhile.
var patching := 0.0
const PATCH_SECONDS := 1.5
## How long each everyday action plays (s): a meal, a drink, a job at a station, planting or picking.
## The hand gestures (PilotMoves) keep their own length; listed here so moves and copies know them.
const ACT_SECONDS := {"eat": 3.2, "drink": 2.0, "work": 1.6, "kneel": 1.8, "build": 0.8, "weld": 1.0, "pickup": 1.0}
## "sit" on a chair or "lie" on a bed, held still until you move, jump or press E; "" on your feet.
var seated := ""
## Where you stood before settling, and stand again after: a spot the capsule is known to fit.
var _stood_at := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
## Running this frame (air and stamina drain faster).
var sprinting := false
## Seconds until the tool can swing again.
var _swing_cooldown := 0.0
## The light combo: the step the last swing played (-1 for none) and how long ago it started.
var _combo_step := -1
## The last move other players' copies of you should show: its name ("swing", "hold", "heavy", "cancel",
## "dodge", "patch", an everyday action from ACT_SECONDS, "sit", "lie", "stand", "hit" (dir toward the blow),
## "fall" or "rise"), a count that changes with every move so a lost update can't replay or drop one, and
## the combo step or the dodge's direction it needs.
var move := {"name": "", "n": 0, "step": 0, "dir": Vector3.ZERO}
var _since_swing := INF
## The creature locked onto, or null: the camera keeps turning to it and you face it, strafing as you
## move. It lets go when the creature dies or gets past Combat.LOCK_BREAK.
var lock_target: Creature = null:
	set(c):
		lock_target = c
		if c == null:
			view.release_lock()
		else:
			view.lock_on(c)
## Seconds the strike has been held down, or -1 when it isn't: released early it is a light swing, held
## past Combat.HEAVY_HOLD a heavy one.
var _charging := -1.0
## The drill in hand (the best one carried, or "") and its model.
var _drill := ""
var _drill_model: MeshInstance3D = null
## A caster shows in hand for this long after a shot, then the drill comes back.
const CASTER_SHOWN := 1.2
var _caster := ""
var _casting := 0.0

## A swing lands on something: the world decides what (set by Main).
signal swung(from: Vector3, direction: Vector3, heavy: bool, step: int)
## A held strike is wound up: let go for a heavy swing.
signal charged
signal died
signal swing_started
## A boost dodge fired (for its flame and sound).
signal dodged
## The jump jet fired its one-shot boost (for its flash and sound).
signal jetted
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
## What last hurt you (see Hints.DEATHS): a creature kind, "creature", "fall", "meteor", "lightning",
## "air", "breach" or "cold"; the death message names it.
var hurt_by := ""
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
## Yaw and pitch of the view, in radians (pitch kept within PITCH_MIN … PITCH_MAX).
var view_yaw: float:
	get:
		return view.yaw
	set(v):
		view.yaw = v
var view_pitch: float:
	get:
		return view.pitch
	set(v):
		view.pitch = v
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
	add_child(view)
	add_child(FovTrim.new(self, false))
	add_child(FovTrim.new(self, true))
	add_child(BobSteady.new(self, false))
	add_child(BobSteady.new(self, true))
	view.follow(self)
	view.pitch = -0.3
	camera.far = 6000.0
	camera.current = true
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50.0)


func _unhandled_input(event: InputEvent) -> void:
	# Inverted look: the camera (a child, so it saw the motion first) turned the usual way; turn it back
	# twice as far.
	if invert_y and piloting == null and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		view.pitch += 2.0 * (event as InputEventMouseMotion).relative.y * FollowCamera.MOUSE_RADIANS_PER_PIXEL * sensitivity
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
	elif event.is_action_pressed("sprint") and toggle_sprint:
		_sprint_on = Access.held(true, _sprint_on, true)
	elif event.is_action_pressed("block"):
		if toggle_block and _guard_up >= 0.0:
			_guard_up = -1.0
		else:
			_cancel_charge()
			_guard_up = 0.0
	elif event.is_action_released("block") and not toggle_block:
		_guard_up = -1.0
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and piloting != null:
		# Flying, the mouse steers the ship: pitch and yaw rates, eased back to zero each frame.
		var m := event as InputEventMouseMotion
		piloting.turn_input = (piloting.turn_input + Vector2(-m.relative.y, -m.relative.x) * 0.02).limit_length(1.0)


func _physics_process(delta: float) -> void:
	jet_flame = maxf(0.0, jet_flame - delta)
	if _ghost_frames > 0:
		_ghost_frames -= 1
		if _ghost_frames == 0:
			(get_child(0) as CollisionShape3D).disabled = false
	if piloting != null:
		_fly()
		# The cockpit is sheltered from the cold, but the suit breathes: the ship's tank tops it up (main).
		vitals = vitals.step({"dt": delta, "breathable": breathable, "refill": refill})
		if vitals.health <= 0.0 and not dead:
			hurt_by = "air"
			_die()
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Sprinting needs stamina; once spent, you walk until some comes back.
	sprinting = (_sprint_on if toggle_sprint else Input.is_action_pressed("sprint")) and input != Vector2.ZERO and vitals.stamina > 1.0
	var gait := FootMotor.Gait.SPRINT if sprinting else FootMotor.Gait.WALK if Input.is_action_pressed("walk") else FootMotor.Gait.RUN
	meals = Food.step(meals, delta)
	var fed := Food.bonus(meals)
	trauma = Hardship.step(trauma, delta)
	var weak := Hardship.max_scale(trauma)
	vitals.max_health = (100.0 + float(fed.health)) * weak
	vitals.max_stamina = (100.0 + float(fed.stamina)) * weak
	var was := vitals.health
	rested = maxf(0.0, rested - delta)
	stims = Stims.step(stims, delta)
	module = Modules.fitted(module, inventory)
	vitals.module_scale = Modules.air(module)
	vitals.max_oxygen = 100.0 * Stims.effect(stims, "air")
	vitals.oxygen = minf(vitals.oxygen, vitals.max_oxygen)
	var rest := rested > 0.0
	vitals = vitals.step({"dt": delta, "breathable": breathable, "sprinting": sprinting, "encumbered": Inventory.total_weight(inventory) > CARRY_LIMIT,
		"health_regen": float(fed.regen) + (Rest.REST_REGEN if rest else 0.0) + Stims.effect(stims, "regen"), "refill": refill, "chill": chill, "warm": warm, "ease": ease,
		"stamina_scale": (Rest.REST_STAMINA if rest else 1.0) * Stims.effect(stims, "stamina")})
	if vitals.health < was:
		hurt_by = ("breach" if vitals.breach > 0 else "air") if vitals.oxygen <= 0.0 else "cold"
	if vitals.health <= 0.0 and not dead:
		_die()
	if seated != "":
		if input.length() > 0.1 or Input.is_action_just_pressed("jump"):
			get_up()
		else:
			# Held in place on the seat or bed: no gravity, no sliding off it.
			velocity = Vector3.ZERO
			rig.loop = PilotRig.Loop.IDLE
			rig.speed = 0.0
			rig.airborne = false
			rig.floating = false
			rig.vertical_speed = 0.0
			return
	# Once afloat you stay afloat until the water is shallow enough to stand in.
	var depth := water_level - global_position.y
	_swimming = depth > SWIM_DEPTH or (_swimming and depth > SWIM_DEPTH * 0.6)
	var swimming := _swimming
	floating = ZeroG.floating(void_world, is_on_floor(), over_void) and not swimming and not dead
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
	elif floating:
		# Drifting: momentum carries on; the sticks only nudge.
		velocity = ZeroG.nudge(velocity, wish, delta)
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
		_jetted = false
		_creative_hover = false
		if Input.is_action_just_pressed("jump"):
			velocity.y = FootMotor.JUMP_SPEED
	elif floating:
		_drift(delta)
	elif void_world and Input.is_action_just_pressed("jump") and _steep(_touching()):
		# Sliding down a shard's side: push off it, out over the void.
		_push_off(_touching())
	elif creative and Hardship.creative_lift(Input.is_action_pressed("jump"), Input.is_action_pressed("sprint"), Input.is_action_pressed("sink")) != 0:
		# v12 T7, Creative: the jet flies while Space is held, for nothing; Sprint with it, or Sink (B on a
		# pad, v14 Y4) on its own, sinks instead. Let go and you hang there until you land.
		var lift := CREATIVE_LIFT * Hardship.creative_lift(Input.is_action_pressed("jump"), Input.is_action_pressed("sprint"), Input.is_action_pressed("sink"))
		velocity.y = lerpf(velocity.y, lift, minf(1.0, delta * 4.0))
		jet_flame = maxf(jet_flame, 0.1)
		_creative_hover = true
	elif creative and _creative_hover:
		velocity.y = lerpf(velocity.y, 0.0, minf(1.0, delta * 6.0))
	else:
		if Input.is_action_just_pressed("jump") and not _jetted and Modules.jets(module):
			jet()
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
	rig.floating = floating
	rig.drift_ahead = velocity.dot(rig.global_basis.z)
	rig.wear(Gear.best(inventory, "suit"))
	_casting = maxf(0.0, _casting - delta)
	_hold(_caster if _casting > 0.0 else Gear.best(inventory, "drill"))
	rig.strap(Gear.best(inventory, "shield"))


## Eat the best food you carry that you aren't already eating; returns its id, or "" if none fits.
func eat() -> String:
	var id := Food.pick(inventory, meals)
	if id == "":
		return ""
	inventory = Inventory.pay(inventory, {id: 1})
	meals = Food.eat(meals, id)
	act("eat")
	return id


## A blow you land along `along` (world) at `amount` (0 … 1): the view nudges with it and zooms in a touch.
func punch(along: Vector3, amount: float) -> void:
	view.punch(along.dot(camera.global_basis.x) * 0.12 * amount, 5.0 * amount)


## Shake the view by `amount` (0 … 1): a hit taken or landed, a hard landing.
func shake(amount: float) -> void:
	if not shake_on:
		return
	view.shake(clampf(amount, 0.0, 1.0))


## Touched down at `speed` m/s: a hard landing hurts (armour doesn't help; your legs take it).
func _land(speed: float) -> void:
	var hurt := VoidCombat.fall_damage(speed) * damage_scale
	if hurt <= 0.0 or dead:
		return
	vitals.health = maxf(0.0, vitals.health - hurt)
	hurt_by = "fall"
	if speed >= VoidCombat.FALL_BREACH:
		_crack()
	rig.flinch(rig.front())
	shake(0.5 + hurt / 60.0)
	landed_hard.emit(hurt)
	if vitals.health <= 0.0:
		_die()


func _crack() -> void:
	if dead or vitals.breach >= Vitals.BREACH_MAX:
		return
	vitals.breach += 1
	breached.emit(vitals.breach)


## Play everyday action `name` (a key of ACT_SECONDS) and show it to the other players, turned to face
## `toward` (world) if given: the planter you tend.
func act(name: String, toward := Vector3.INF) -> void:
	var to := toward - global_position
	if toward.is_finite() and Vector2(to.x, to.z).length() > 0.1:
		_facing = atan2(to.x, to.z)
		rig.rotation.y = _facing
	rig.act(name, ACT_SECONDS[name])
	_moved(name, 0, Vector3.ZERO)


## Sit ("sit") or lie ("lie") with the body at `at` (world, on the floor), facing `yaw`, until you move.
func settle(how: String, at: Vector3, yaw: float) -> void:
	if dead or piloting != null:
		return
	if seated == "":
		_stood_at = global_position
	_cancel_charge()
	seated = how
	global_position = at
	velocity = Vector3.ZERO
	_facing = yaw
	rig.rotation.y = yaw
	rig.settle(how)
	_moved(how, 0, Vector3.ZERO)


## Up from a seat or bed, back where you stood before.
func get_up() -> void:
	if seated == "":
		return
	seated = ""
	global_position = _stood_at
	velocity = Vector3.ZERO
	rig.settle("")
	_moved("stand", 0, Vector3.ZERO)


## Where to save you: where you stood if you're sitting or lying, so a reload doesn't start you in the furniture.
func standing_spot() -> Vector3:
	return _stood_at if seated != "" else position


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
	if dead or _dodge_time >= 0.0 or not is_on_floor() or _swimming or piloting != null or seated != "":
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
## `by` is the creature's kind, for the death message.
func receive_hit(raw: float, from: Vector3, by: String = "creature") -> VoidCombat.Outcome:
	var shield := Gear.block_power(inventory, levels)
	var result := VoidCombat.incoming(raw * damage_scale, {
		"blocking": blocking(), "parrying": blocking() and _guard_up <= VoidCombat.PARRY_WINDOW, "dodging": dodging(),
		"stamina": vitals.stamina, "block_power": maxf(BLOCK_POWER, shield), "armor": Gear.armor(inventory, levels),
		"stamina_scale": VoidCombat.SHIELD_STAMINA if shield > 0.0 else 1.0,
	})
	vitals.stamina = maxf(0.0, vitals.stamina - float(result.stamina_cost))
	vitals.health = maxf(0.0, vitals.health - float(result.damage))
	if float(result.damage) > 0.0:
		hurt_by = by
	if result.outcome == VoidCombat.Outcome.PARRIED:
		rig.deflect()
	elif result.outcome == VoidCombat.Outcome.GUARD_BREAK:
		rig.guard_break()
	if float(result.damage) > 0.0:
		if result.outcome != VoidCombat.Outcome.GUARD_BREAK:
			rig.flinch(from)
			# Other players' copies jolt too, away from where the blow came from.
			var away := Vector3(from.x - global_position.x, 0.0, from.z - global_position.z)
			_moved("hit", 0, away.normalized() if away.length() > 0.01 else Vector3.ZERO)
		shake(0.35 + float(result.damage) / 40.0)
		if _rng.randf() < VoidCombat.breach_chance(float(result.damage)):
			_crack()
	if vitals.health <= 0.0 and not dead:
		_die()
	return result.outcome


func _die() -> void:
	dead = true
	# Off the seat where you are; the world moves the body on from here.
	if seated != "":
		seated = ""
		rig.settle("")
	died.emit()


## A meteor's blast reaches you: no guard stops it and it always cracks the suit, but a boost dodge in
## time skids you clear, and the suit's armour takes its bite.
func take_impact(raw: float) -> void:
	if dead or dodging() or raw <= 0.0:
		return
	var hurt := VoidCombat.apply_armor(raw * damage_scale, Gear.armor(inventory, levels))
	vitals.health = maxf(0.0, vitals.health - hurt)
	hurt_by = "meteor"
	rig.stagger()
	shake(0.8)
	_crack()
	if vitals.health <= 0.0:
		_die()


## A lightning bolt: no guard or armour stops it (the suit is metal), but a boost dodge in time does.
func take_shock(raw: float) -> void:
	if dead or dodging() or raw <= 0.0:
		return
	vitals.health = maxf(0.0, vitals.health - raw * damage_scale)
	hurt_by = "lightning"
	rig.stagger()
	shake(0.9)
	if vitals.health <= 0.0:
		_die()


func _can_swing() -> bool:
	return _swing_cooldown <= 0.0 and not blocking() and not dead and patching <= 0.0 and seated == ""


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
		for glb: PackedScene in [preload("res://art/drills.glb"), preload("res://art/arms.glb")]:
			var scene := glb.instantiate()
			for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_drill_meshes[String(mi.name)] = mi.mesh
			scene.free()
	assert(_drill_meshes.has(id), "drills.glb has no %s (has %s)" % [id, _drill_meshes.keys()])
	_drill_model = MeshInstance3D.new()
	_drill_model.mesh = _drill_meshes[id]
	rig.tool_socket.add_child(_drill_model)


## The jump jet fires once in the air: a boost upward for some stamina.
func jet() -> void:
	var left := vitals.spend_stamina(Modules.JET_STAMINA)
	if left == null:
		return
	vitals = left
	_jetted = true
	velocity.y = maxf(velocity.y, 0.0) + Modules.JET_SPEED
	jet_flame = JET_FLAME_SECONDS
	jetted.emit()


## A frame afloat: Space against rock pushes off it, held with a Jump Jet fitted it thrusts where you
## look; and the faint pull of the void.
func _drift(delta: float) -> void:
	var rock := _touching()
	if Input.is_action_just_pressed("jump") and rock != Vector3.ZERO:
		_push_off(rock)
	elif Input.is_action_pressed("jump") and Modules.jets(module) and vitals.stamina > 1.0:
		velocity = ZeroG.thrust(velocity, -camera.global_basis.z, delta)
		vitals.stamina = maxf(0.0, vitals.stamina - ZeroG.JET_DRAIN * delta)
		jet_flame = maxf(jet_flame, 0.1)
	velocity.y -= ZeroG.pull(FootMotor.GRAVITY * gravity_scale, true) * delta


## Push off rock facing `normal`, the way you look, for stamina.
func _push_off(normal: Vector3) -> void:
	var left := vitals.spend_stamina(ZeroG.PUSH_STAMINA)
	if left != null:
		vitals = left
		velocity = ZeroG.push_off(normal, -camera.global_basis.z)


## A face too steep to stand on (a shard's side or underside); false for none.
func _steep(normal: Vector3) -> bool:
	return normal != Vector3.ZERO and normal.y < cos(floor_max_angle)


## The face of whatever the last move touched (a shard's side or underside), or zero for none.
func _touching() -> Vector3:
	for i in get_slide_collision_count():
		return get_slide_collision(i).get_normal()
	return Vector3.ZERO


## A caster just fired: hold it up in place of the drill for a moment.
func show_caster(id: String) -> void:
	_caster = id
	_casting = CASTER_SHOWN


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
	view.chase(ship, ship.ship.cell_size(), SHIP_CAMERA_DISTANCE * ship.ship.grows(1))


func leave_ship() -> void:
	var ship := piloting
	ship.piloted = false
	ship.move_input = Vector3.ZERO
	ship.turn_input = Vector2.ZERO
	piloting = null
	rig.visible = true
	view.stop_chase()
	view.follow(self)
	view.set_profile(FollowCamera.TARGET_HEIGHT, CAMERA_DISTANCE)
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
	if invert_y:
		stick.y = -stick.y
	if stick != Vector2.ZERO:
		if piloting != null:
			piloting.turn_input = (piloting.turn_input + Vector2(-stick.y, -stick.x) * 2.0).limit_length(1.0)
		else:
			if lock_target == null:
				view_yaw -= stick.x
			view_pitch = clampf(view_pitch - stick.y, PITCH_MIN, PITCH_MAX)
	if lock_target != null and not _lock_holds():
		lock_target = null
	if _guard_up >= 0.0:
		_guard_up += delta
	rig.blocking = blocking()
