## The player: a suited pilot that walks, runs and jumps on the moon, seen over the shoulder. The camera
## orbits with the mouse and a spring arm pulls it in front of anything between it and you.
class_name Player
extends CharacterBody3D

const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.5
const JUMP_VELOCITY := 6.5
const GRAVITY := 18.0
## How fast the body turns to face where it goes (per second).
const TURN_RATE := 12.0
const CAMERA_DISTANCE := 6.5
const MOUSE_SENSITIVITY := 0.0025
## Past this weight, stamina drains even at rest.
const CARRY_LIMIT := 300.0

var rig := PilotRig.new()
var vitals := Vitals.new()
var inventory := {}
## Whether the air here can be breathed (set by the world each frame).
var breathable := false
var camera := Camera3D.new()
## Yaw and pitch of the view, in radians.
var view_yaw := 0.0
var view_pitch := -0.3
var _yaw_pivot := Node3D.new()
var _pitch_pivot := Node3D.new()
var _arm := SpringArm3D.new()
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
	_arm.margin = 0.3
	_arm.add_excluded_object(get_rid())
	_pitch_pivot.add_child(_arm)
	_arm.add_child(camera)
	camera.fov = 65.0
	camera.far = 6000.0
	camera.current = true
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		view_yaw -= motion.relative.x * MOUSE_SENSITIVITY
		view_pitch = clampf(view_pitch - motion.relative.y * MOUSE_SENSITIVITY, -1.2, 0.6)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Sprinting needs stamina; once spent, you walk until some comes back.
	var sprinting := Input.is_action_pressed("sprint") and input.y < 0.0 and vitals.stamina > 1.0
	vitals = vitals.step({"dt": delta, "breathable": breathable, "sprinting": sprinting, "encumbered": Inventory.total_weight(inventory) > CARRY_LIMIT})
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	# Movement is relative to where the camera looks.
	var move := Vector3(input.x, 0, input.y).rotated(Vector3.UP, view_yaw) * speed
	velocity.x = move.x
	velocity.z = move.z
	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	var moving := input.length() > 0.1
	var turned := 0.0
	if moving:
		var target := atan2(move.x, move.z)
		var before := _facing
		_facing = lerp_angle(_facing, target, minf(1.0, delta * TURN_RATE))
		turned = angle_difference(before, _facing)
	rig.rotation.y = _facing
	rig.loop = PilotRig.Loop.RUN if moving and sprinting else PilotRig.Loop.MOVE if moving else PilotRig.Loop.IDLE
	rig.speed = Vector2(velocity.x, velocity.z).length() / (SPRINT_SPEED if sprinting else WALK_SPEED)
	rig.airborne = not is_on_floor()
	rig.turning += ((turned / delta if delta > 0.0 else 0.0) - rig.turning) * 0.15


func _process(_delta: float) -> void:
	_yaw_pivot.global_position = global_position + Vector3(0, 1.6, 0)
	_yaw_pivot.rotation.y = view_yaw
	_pitch_pivot.rotation.x = view_pitch
