## The pilot: an armoured suit built from primitives on a joint hierarchy, and a procedural animator for it,
## ported from v7's pilot.ts. The model faces +z; the player turns the rig's root to face where it goes.
class_name PilotRig
extends Node3D

enum Loop { IDLE, MOVE, RUN }

const HIP_HEIGHT := 0.96
const THIGH := 0.42
const SHIN := 0.42
const UPPER_ARM := 0.29
const FOREARM := 0.27

var loop := Loop.IDLE
## Playback rate of the gait (1 = the clip's own pace).
var speed := 1.0
## Airborne: legs tuck, arms rise.
var airborne := false
## The rig's turning rate, eased (radians per second); the body leans into turns.
var turning := 0.0
## Guard raised: forearms up across the chest.
var blocking := false
var _guard := 0.0
## Where held tools attach (right hand).
var tool_socket := Node3D.new()

var _j := {}
var _gait := 0.0
var _phase := 0.0
var _time := 0.0
var _air := 0.0
## The one-shot swing in progress: 0 … 1 through it, or -1 when none.
var _swing := -1.0
## 1 on touching down after a fall, easing to 0: knees give and the body dips.
var _land := 0.0
var _was_airborne := false
## The shell's colour shows the suit worn.
const SUIT_COLORS := {"": Color(0.82, 0.84, 0.86), "hide_suit": Color(0.55, 0.42, 0.3), "plated_suit": Color(0.52, 0.56, 0.62), "cobalt_suit": Color(0.2, 0.32, 0.62)}
var _shell: ShaderMaterial
var _suit := ""
const SWING_SECONDS := 0.55


## Knocked back by a blow: a quick flinch of the torso and head.
func flinch() -> void:
	var tween := create_tween()
	tween.tween_property(_j["Torso"] as Node3D, "rotation:x", -0.35, 0.06)
	tween.tween_property(_j["Torso"] as Node3D, "rotation:x", 0.0, 0.25)


## Swing the held tool: wind up over the shoulder, then cut down and across.
## Show `suit` (a Gear suit id, or "" for none).
func wear(suit: String) -> void:
	if suit == _suit or _shell == null:
		return
	_suit = suit
	_shell.set_shader_parameter("base_color", SUIT_COLORS[suit])
	_shell.set_shader_parameter("metal", 0.5 if suit in ["plated_suit", "cobalt_suit"] else 0.1)


func swing() -> void:
	_swing = 0.0


func _ready() -> void:
	# The shell is plated and scuffed like what you build; it's this pilot's own, recoloured by the suit.
	var shell := Hull.material(SUIT_COLORS[""], 0.18, 0.1, 0.45, 0.3).duplicate() as ShaderMaterial
	_shell = shell
	var under := Surface.material(Surface.Pattern.FABRIC, Color(0.16, 0.17, 0.2), 0.75)
	var dark := Hull.material(Color(0.17, 0.18, 0.21), 0.2, 0.6, 0.45, 0.4)
	var accent := _mat(Color(0.95, 0.55, 0.15), 0.5, 0.0)
	var visor := _mat(Color(0.06, 0.22, 0.25), 0.05, 0.3)
	visor.emission_enabled = true
	visor.emission = Color(0.3, 1.0, 0.8)
	visor.emission_energy_multiplier = 0.6
	var lights := _mat(Color(0.3, 1.0, 0.8), 0.5, 0.0)
	lights.emission_enabled = true
	lights.emission = Color(0.3, 1.0, 0.8)
	lights.emission_energy_multiplier = 2.0

	var body := _joint("Body", self, Vector3(0, HIP_HEIGHT, 0))
	_add(body, _sphere(0.15, Vector3(1.15, 0.8, 0.9)), under, Vector3(0, 0.02, 0))
	# A utility belt with a buckle.
	_add(body, _cylinder(0.165, 0.165, 0.06), dark, Vector3(0, 0.1, 0))
	_add(body, _box(Vector3(0.08, 0.06, 0.03)), accent, Vector3(0, 0.1, 0.16))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var thigh := _joint("UpperLeg" + side, body, Vector3(s * 0.1, -0.02, 0))
		_limb(thigh, under, THIGH, 0.075)
		# Plates over the thigh and a guard on the knee.
		_add(thigh, _cylinder(0.088, 0.08, THIGH * 0.55), shell, Vector3(0, -THIGH * 0.4, 0.005))
		_add(thigh, _sphere(0.07), shell, Vector3(0, -THIGH, 0.03))
		var shin := _joint("LowerLeg" + side, thigh, Vector3(0, -THIGH, 0))
		_limb(shin, under, SHIN, 0.065)
		_add(shin, _box(Vector3(0.1, SHIN * 0.55, 0.05)), shell, Vector3(0, -SHIN * 0.42, 0.05))
		# Armoured boot, toe forward.
		_add(shin, _box(Vector3(0.13, 0.11, 0.26)), dark, Vector3(0, -SHIN - 0.02, 0.05))
		_add(shin, _box(Vector3(0.12, 0.05, 0.08)), accent, Vector3(0, -SHIN + 0.07, 0.09))
	var abdomen := _joint("Abdomen", body, Vector3(0, 0.1, 0))
	_add(abdomen, _cylinder(0.13, 0.14, 0.18), under, Vector3(0, 0.08, 0))
	var chest := _joint("Torso", abdomen, Vector3(0, 0.18, 0))
	_add(chest, _sphere(0.2, Vector3(1.1, 1.1, 0.8)), shell, Vector3(0, 0.16, 0.01))
	_add(chest, _box(Vector3(0.2, 0.12, 0.04)), accent, Vector3(0, 0.2, 0.15))
	# Life-support pack on the back, with tank lights.
	_add(chest, _box(Vector3(0.32, 0.4, 0.16)), dark, Vector3(0, 0.16, -0.2))
	for x: float in [-0.09, 0.09]:
		_add(chest, _cylinder(0.05, 0.05, 0.34), shell, Vector3(x, 0.16, -0.3))
	_add(chest, _box(Vector3(0.22, 0.03, 0.02)), lights, Vector3(0, 0.3, -0.29))
	# The helmet's seal ring at the neck.
	_add(chest, _cylinder(0.12, 0.13, 0.05), dark, Vector3(0, 0.34, 0))
	var head := _joint("Head", chest, Vector3(0, 0.36, 0))
	_add(head, _sphere(0.15), shell, Vector3(0, 0.06, 0))
	_add(head, _sphere(0.135, Vector3(1.0, 0.75, 1.0)), visor, Vector3(0, 0.05, 0.035))
	_add(head, _cylinder(0.012, 0.012, 0.16), dark, Vector3(0.11, 0.18, -0.05))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var shoulder := _joint("Shoulder" + side, chest, Vector3(s * 0.25, 0.26, 0))
		_add(shoulder, _sphere(0.1, Vector3(1.25, 0.8, 1.1)), shell, Vector3(s * 0.02, 0.02, 0))
		_limb(shoulder, shell, UPPER_ARM, 0.055)
		var elbow := _joint("Elbow" + side, shoulder, Vector3(0, -UPPER_ARM, 0))
		_limb(elbow, under, FOREARM, 0.05)
		# A guard on the forearm, and a gloved hand.
		_add(elbow, _cylinder(0.062, 0.056, FOREARM * 0.55), shell, Vector3(0, -FOREARM * 0.45, 0))
		_add(elbow, _box(Vector3(0.08, 0.1, 0.07)), dark, Vector3(0, -FOREARM - 0.04, 0))
		if side == "R":
			# The socket turns what is held from pointing down the arm to pointing ahead, slightly raised.
			tool_socket.position = Vector3(0, -FOREARM - 0.04, 0)
			tool_socket.rotation.x = PI / 2 - 0.25
			elbow.add_child(tool_socket)


func _process(delta: float) -> void:
	_time += delta
	var target := 1.0 if loop == Loop.RUN else 0.6 if loop == Loop.MOVE else 0.0
	_gait += (target - _gait) * minf(1.0, delta * 8.0)
	_air += ((1.0 if airborne else 0.0) - _air) * minf(1.0, delta * 10.0)
	_phase = fmod(_phase + delta * (0.85 + 0.75 * _gait) * maxf(0.6, speed), 1.0)
	if _was_airborne and not airborne and _air > 0.5:
		_land = 1.0
	_was_airborne = airborne
	_land = maxf(0.0, _land - delta * 4.0)
	_pose()
	if _land > 0.0:
		var l := sin(_land * PI * 0.5)
		(_j["Body"] as Node3D).position.y -= 0.14 * l
		for side: String in ["L", "R"]:
			_blend("UpperLeg" + side, Vector3(-0.55, 0, 0), l)
			_blend("LowerLeg" + side, Vector3(1.0, 0, 0), l)
		_blend("Torso", Vector3(0.3, 0, 0), l)
	_guard += ((1.0 if blocking else 0.0) - _guard) * minf(1.0, delta * 14.0)
	if _guard > 0.01:
		_blend("ShoulderR", Vector3(-1.3, -0.5, -0.3), _guard)
		_blend("ElbowR", Vector3(-1.4, 0, 0), _guard)
		_blend("ShoulderL", Vector3(-1.2, 0.6, 0.3), _guard)
		_blend("ElbowL", Vector3(-1.5, 0, 0), _guard)
		_blend("Torso", Vector3(0.15, 0, 0), _guard)
	if _swing >= 0.0:
		_swing += delta / SWING_SECONDS
		if _swing >= 1.0:
			_swing = -1.0
		else:
			_pose_swing(_swing)


## Walking and running: legs swing, knees fold as each leg passes under, arms counter-swing. Standing: a
## slow weight shift and the head looks about. In the air the legs tuck.
func _pose() -> void:
	var g := _gait
	var c := _phase * TAU
	var breath := sin(_time * 1.7)
	var stride := 0.35 + 0.35 * g
	for side: String in ["L", "R"]:
		var s := 0.0 if side == "L" else PI
		var leg := sin(c + s) * stride * g
		var knee := (0.1 + 0.9 * maxf(0.0, cos(c + s))) * g * (0.7 + 0.5 * g)
		var side_sign := 1.0 if side == "L" else -1.0
		_rot("UpperLeg" + side, Vector3(-leg - _air * (0.7 if side == "L" else 0.3), 0, 0))
		_rot("LowerLeg" + side, Vector3(knee + _air * (1.1 if side == "L" else 0.5), 0, 0))
		var arm := -sin(c + s) * stride * 0.8 * g
		_rot("Shoulder" + side, Vector3(arm - _air * 0.5, 0, side_sign * (0.08 + 0.04 * breath * (1.0 - g) + _air * 0.35)))
		_rot("Elbow" + side, Vector3(-(0.2 + 0.9 * g), 0, 0))
	(_j["Body"] as Node3D).position.y = HIP_HEIGHT + 0.03 * g - absf(sin(c)) * 0.035 * g
	_rot("Torso", Vector3(0.06 * g + 0.15 * g * g + breath * 0.015 * (1.0 - g), sin(c) * 0.12 * g, 0))
	_rot("Abdomen", Vector3(0, -sin(c) * 0.06 * g, 0))
	var lean := -clampf(turning * 0.06, -0.22, 0.22) * g
	_rot("Body", Vector3(0, 0, sin(_time * 0.6) * 0.015 * (1.0 - g) + lean))
	var glance := (sin(_time * 0.23) + sin(_time * 0.37 + 1.3)) * 0.35
	_rot("Head", Vector3(sin(_time * 0.31) * 0.05 * (1.0 - g), glance * (1.0 - g), 0))


## Laid over the loop pose, eased in over the first fifth and out over the last: the body coils back with
## the arm raised, then the cut snaps through (fast, then slowing) as the weight goes onto the front foot.
func _pose_swing(k: float) -> void:
	var w := minf(1.0, minf(k * 5.0, (1.0 - k) * 4.0))
	var x := 0.0 if k < 0.3 else minf(1.0, (k - 0.3) / 0.3)
	var cut := 1.0 - pow(1.0 - x, 3.0)
	var coil := minf(1.0, k / 0.3)
	var arm := Vector3(lerpf(-2.7, -0.2, cut), lerpf(0.35, -0.6, cut), lerpf(-0.45, 0.25, cut))
	_blend("ShoulderR", arm, w)
	_blend("ElbowR", Vector3(lerpf(-1.3, -0.15, cut), 0, 0), w)
	_blend("ShoulderL", Vector3(lerpf(-0.6, 0.3, cut), 0, lerpf(0.4, 0.2, cut)), w * 0.8)
	_blend("Torso", Vector3(lerpf(0.05, 0.3, cut), lerpf(0.55 * coil, -0.5, cut), 0), w)
	_blend("Abdomen", Vector3(0, lerpf(0.25 * coil, -0.25, cut), 0), w)
	# The front foot steps in as the blow lands; the back knee gives.
	_blend("UpperLegL", Vector3(-0.45 * cut, 0, 0), w)
	_blend("LowerLegL", Vector3(0.3 * cut, 0, 0), w)
	_blend("LowerLegR", Vector3(0.45 * cut, 0, 0), w)
	(_j["Body"] as Node3D).position.y -= 0.06 * cut * w


func _blend(joint: String, euler: Vector3, w: float) -> void:
	var j := _j[joint] as Node3D
	j.rotation = j.rotation.lerp(euler, w)


func _rot(joint: String, euler: Vector3) -> void:
	(_j[joint] as Node3D).rotation = euler


func _joint(joint_name: String, parent: Node3D, at: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = joint_name
	j.position = at
	j.rotation_order = EULER_ORDER_XYZ
	parent.add_child(j)
	_j[joint_name] = j
	return j


func _add(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	parent.add_child(m)
	return m


## A limb hanging down from its joint.
func _limb(parent: Node3D, material: Material, length: float, radius: float) -> void:
	_add(parent, _cylinder(radius, radius * 0.9, length), material, Vector3(0, -length * 0.5, 0))


func _sphere(radius: float, squash := Vector3.ONE) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius * squash.x
	m.height = radius * 2.0 * squash.y
	m.radial_segments = 16
	m.rings = 10
	return m


func _cylinder(top: float, bottom: float, height: float) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 12
	m.rings = 1
	return m


func _box(size: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
