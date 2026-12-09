## The pilot: the pioneer engineer's suited model (tools/blender/pilot_scan.py --engine, exported to
## art/pilot_body.glb) on the shared engine's skeleton, moved by the engine's BodyMesh so it walks, runs,
## jumps, lands, flinches, falls and gets up with the same motion capture and poses as Come Up's people.
## The rig faces +z; the player turns its root to face where it goes.
class_name PilotRig
extends Node3D

enum Loop { IDLE, MOVE, RUN }

## Which gait the player is in; the step sounds and co-op state read it.
var loop := Loop.IDLE
## Ground speed (m/s); the gait cycle and stride follow it.
var speed := 0.0
## Airborne: the jump and fall poses.
var airborne := false
## Rising (+) or falling (-) speed in the air (m/s): the take-off and drop poses follow it.
var vertical_speed := 0.0
## Guard raised: the engine's fists guard.
var blocking := false
## Adrift in zero-g (ZeroG): the body hangs loose in a slow sway instead of the engine's jump and fall poses.
var floating := false
## Drift along where the pilot faces (m/s, + ahead) while floating: the body leans into it.
var drift_ahead := 0.0
## Where held tools attach (right hand).
var tool_socket := Node3D.new()
## Where a shield straps on (left forearm), and the shield shown there.
var _shield_socket := BoneAttachment3D.new()
var _shield := ""
var _shield_model: MeshInstance3D = null
## The suit lamp on the chest, shining ahead and a little down; no shadows, for the frame time.
var lamp := SpotLight3D.new()
## How far the suit lamp reaches (m).
const LAMP_RANGE := 20.0

## The suit's light panels (the "Shell" material) are tinted by the suit worn; no suit leaves the texture as painted.
const SUIT_COLORS := {"": Color(1, 1, 1), "hide_suit": Color(0.55, 0.42, 0.3), "plated_suit": Color(0.52, 0.56, 0.62), "cobalt_suit": Color(0.2, 0.32, 0.62), "titanium_suit": Color(0.68, 0.7, 0.72), "iridium_suit": Color(0.3, 0.33, 0.4), "composite_suit": Color(0.14, 0.15, 0.16)}

var _body: BodyMesh
## Between the rig and the body: the sleeper's breath and roll and the floater's sway turn the body here,
## since the engine's body places itself on the bed (its own position and pitch).
var _pose := Node3D.new()
## How long the body has lain (s), for when it turns over; how long it has floated, for its sway.
var _lying := 0.0
var _clock := 0.0
var _shell: StandardMaterial3D
## How many of the body's surfaces wear an accent (the visor and stripes, v13 Y4).
var accents := 0
## v14 N2: the stripe accents' own materials, repainted in a co-op player's colour (paint), and the name
## over another player's head (name_tag; none on your own pilot).
var _stripes: Array[StandardMaterial3D] = []
var tag: Label3D = null
## How high over the feet the name floats (m), clear of the helmet.
const TAG_HEIGHT := 2.25
var _suit := ""
## Holding the drawn-back pose of a wound-up strike.
var _charged := false
## A hand gesture the engine has no clip for (PilotMoves: "build", "weld", "pickup"), and how far in (s).
var _gesture := ""
var _gesture_t := 0.0
var _gesture_frozen := false


func _ready() -> void:
	# After the body has posed itself each frame, so the gestures' arms bend over its pose (pose_arm).
	process_priority = 1
	BodyMesh.use_people([preload("res://art/pilot_body.glb")])
	_body = BodyMesh.build(0)
	# use_people is engine-wide; nothing else in Outhold builds a person, but leave it as found.
	BodyMesh.use_people([])
	# The engine's people face -z.
	_body.rotation.y = PI
	# Feet planted on layer 1, where the ground, floors and rocks are; its rays start inside the pilot's
	# own capsule, and a ray doesn't hit the shape it starts in.
	_body.ground_mask = 1
	add_child(_pose)
	_pose.add_child(_body)
	# The hard suit gets its own copy of the shell material, so wear() recolours this pilot alone.
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat and mat.resource_name == "Shell":
				_shell = (mat as StandardMaterial3D).duplicate()
				mi.set_surface_override_material(i, _shell)
	assert(_shell != null, "pilot_body.glb has no Shell material")
	# v13 Y4: the visor and the stripes in their accents (PilotLook), so the pilot reads first in a frame.
	accents = 0
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat and PilotLook.PARTS.has(mat.resource_name):
				var look := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				look.albedo_color = PilotLook.PARTS[mat.resource_name]
				if mat.resource_name == "Visor":
					look.emission_enabled = true
					look.emission = PilotLook.VISOR
					look.emission_energy_multiplier = PilotLook.VISOR_GLOW
				mi.set_surface_override_material(i, look)
				accents += 1
				if mat.resource_name == "Stripe":
					_stripes.append(look)
	# Held like a pistol: a tool's origin (a drill's grip) in the hand, its +z (the bit) pointing on out
	# along the hand (the hand bone's -y) and its +y (its top) over the back of it.
	tool_socket.position = Vector3(0, -0.08, 0)
	tool_socket.rotation.x = PI / 2 + 0.25
	_body.right_hand().add_child(tool_socket)
	_shield_socket.bone_name = BodyParts.BONE_NAMES[BodyParts.Bone.L_FOREARM]
	_body.skeleton.add_child(_shield_socket)
	lamp.position = Vector3(0, 1.35, 0.25)
	# A spot shines down its -z; the rig faces +z.
	lamp.rotation = Vector3(-0.2, PI, 0)
	lamp.spot_range = LAMP_RANGE
	lamp.spot_angle = 30.0
	lamp.spot_attenuation = 0.6
	lamp.light_energy = 5.0
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.visible = false
	add_child(lamp)


## Hit from `from` (world): the body jolts away from it, to the side or forward for a blow from behind.
func flinch(from: Vector3) -> void:
	_body.flinch(from)


## A point just in front of the pilot's chest, for jolts that come from no one side (a hard landing).
func front() -> Vector3:
	return _body.to_global(Vector3(0, 1.2, -1.0))


## Light swing number `step` of the combo (0 swing, 1 back-swing, 2 overhead chop). Returns when it lands
## (seconds from now).
func swing(step: int = 0) -> float:
	_body.strike(&"bat", step)
	return _body.strike_contact_s()


## Wind up a heavy strike: the tool drawn up behind the head in both hands, held there.
func charge() -> void:
	_charged = true
	_body.hold_heavy()


## Bring a wound-up strike down in a two-handed chop. Returns when it lands (seconds from now).
func heavy_swing() -> float:
	_charged = false
	_body.release_heavy()
	return _body.strike_contact_s()


## Let a wound-up strike go without swinging.
func release_charge() -> void:
	_charged = false
	_body.cancel_heavy()


## A parry: the guard snaps out into the blow and back.
func deflect() -> void:
	_body.deflect()


## The guard beaten: it drops and the pilot stumbles back.
func guard_break() -> void:
	_body.guard_break()


## Rocked by a heavy hit: dazed for a moment on soft knees.
func stagger() -> void:
	_body.stagger()


## Fallen: the body crumples face down to the ground.
func collapse() -> void:
	_body.fall()


## Back on your feet at once, as after waking at the pod.
func rise() -> void:
	_body.rise()


## The boost dodge: a low sidestep or lunge into the skid toward `world_dir`, over `seconds`.
func dash(world_dir: Vector3, seconds: float) -> void:
	_charged = false
	_body.dodge(world_dir, seconds)


## Sealing a breach: the hands go to the left forearm for `seconds`; the legs keep walking.
func patch(seconds: float) -> void:
	_body.patch(seconds)


## An everyday action for `seconds`: "eat", "drink", "work" (hands busy at a station) or "kneel"
## (planting, picking); or a hand gesture of PilotMoves ("build", "weld", "pickup"), which keeps its own length.
func act(name: String, seconds: float) -> void:
	if PilotMoves.has(name):
		_gesture = name
		_gesture_t = 0.0
		return
	match name:
		"eat":
			_body.eat(seconds)
		"drink":
			_body.drink(seconds)
		"work":
			_body.work(seconds)
		"kneel":
			_body.kneel(seconds)
		_:
			push_error("PilotRig.act: no action %s" % name)


## For capture shots: gesture `name` held still at `t` seconds in.
func freeze_gesture(name: String, t: float) -> void:
	_gesture = name
	_gesture_t = t
	_gesture_frozen = true


## The everyday action or gesture playing ("eat", "drink", "work", "kneel", "build", "weld", "pickup"), or "".
func acting() -> String:
	return _gesture if _gesture != "" else String(_body.action())


## "sit" on a seat behind the feet, "lie" on a bed under the hips, or "" to get up; held until changed.
func settle(how: String) -> void:
	match how:
		"sit":
			_body.sit()
		"lie":
			_body.lie()
		_:
			_body.stand()


## "sit" or "lie" while shown sitting or lying (getting up included), "" on your feet.
func resting() -> String:
	return String(_body.resting())


## Show `suit` (a Gear suit id, or "" for none).
## Strap shield `id` to the left forearm (none for ""), swapping models only when it changes. A shield is
## modelled with the forearm along its y and its face along +x (tools/blender/arms.py).
func strap(id: String) -> void:
	if id == _shield:
		return
	_shield = id
	if _shield_model != null:
		_shield_model.queue_free()
		_shield_model = null
	if id == "":
		return
	var scene := (preload("res://art/arms.glb") as PackedScene).instantiate()
	var found := scene.find_child(id, true, false) as MeshInstance3D
	if found == null:
		# A shield with no model yet (iridium) straps on unseen rather than failing.
		scene.free()
		return
	_shield_model = MeshInstance3D.new()
	_shield_model.mesh = found.mesh
	scene.free()
	# Out on the back of the forearm, a little down it, face turned outward from the body.
	_shield_model.position = Vector3(-0.07, -0.13, 0)
	_shield_model.rotation.y = PI
	_shield_socket.add_child(_shield_model)


func shield_shown() -> String:
	return _shield


func suit_shown() -> String:
	return _suit


func wear(suit: String) -> void:
	if suit == _suit or _shell == null:
		return
	_suit = suit
	_shell.albedo_color = SUIT_COLORS[suit]
	_shell.metallic = 0.5 if suit in ["plated_suit", "cobalt_suit", "titanium_suit", "iridium_suit", "composite_suit"] else 0.15


## v14 V3: acts that take both the hand and the mouth: the held tool is put away for them, so eating reads
## as eating, not as looking at the drill.
const HANDS_FREE := ["eat", "drink"]


func _process(delta: float) -> void:
	_clock += delta
	tool_socket.visible = not HANDS_FREE.has(acting())
	_body.set_speed(0.0 if airborne or floating else speed)
	# Afloat the body hangs loose (see _sway) rather than jumping or falling forever.
	_body.airborne = airborne and not floating
	_body.vertical_speed = vertical_speed
	_body.held = &"bat" if _charged or blocking else &"fists"
	_body.set_guard(blocking)
	if _gesture != "":
		_gesture_t += 0.0 if _gesture_frozen else delta
		if _gesture_t >= PilotMoves.seconds(_gesture) or resting() != "" or _body.is_down():
			_gesture = ""
	_sway(delta)
	if _gesture != "":
		_pose_gesture()


## Bends the arms to the gesture's hand targets (PilotMoves.hand, from the shoulder in arm lengths), blended
## over the engine's pose by the gesture's weight. The engine's people face -z, so ahead is -z here.
func _pose_gesture() -> void:
	var w := PilotMoves.weight(_gesture, _gesture_t)
	if w <= 0.0:
		return
	var sk := _body.skeleton
	for side: int in [1, -1]:
		var target: Variant = PilotMoves.hand(_gesture, side, _gesture_t)
		if target == null:
			continue
		var arm: Array = BodyMesh.ARMS[1 if side > 0 else 0]
		var shoulder := sk.get_bone_global_pose(arm[0]).origin
		var elbow := sk.get_bone_global_pose(arm[1]).origin
		var wrist := sk.get_bone_global_pose(arm[2])
		var length := shoulder.distance_to(elbow) + elbow.distance_to(wrist.origin)
		var out := signf(shoulder.x) if absf(shoulder.x) > 0.01 else float(side)
		var t: Vector3 = target
		var goal := shoulder + Vector3(t.x * out, t.y, -t.z) * length
		_body.pose_arm(side, Transform3D(wrist.basis, wrist.origin.lerp(goal, w)), Vector3(out, -1.0, 0.4))


## The sleeper breathes and now and then turns over, rolled about its length (the rig's z) at the bed's
## height; the floater leans into its drift and sways, about its hips. Eased in and out, so getting up or
## landing never snaps.
func _sway(delta: float) -> void:
	_lying = _lying + delta if resting() == "lie" else 0.0
	var lie_w := smoothstep(0.0, 1.5, _lying)
	var bed := BodyMesh.LIE_HEIGHT + 0.12
	var pose := Transform3D.IDENTITY
	if lie_w > 0.0:
		var roll := IdleMotion.sleep_roll(_lying, get_instance_id()) * lie_w
		var swell := 1.0 + IdleMotion.BREATH_SWELL * IdleMotion.breath(_lying) * lie_w
		var about := Transform3D(Basis(Vector3.BACK, roll).scaled(Vector3(1.0, swell, 1.0)), Vector3.ZERO)
		pose = Transform3D(Basis.IDENTITY, Vector3(0, bed, 0)) * about * Transform3D(Basis.IDENTITY, Vector3(0, -bed, 0))
	elif floating:
		var f := IdleMotion.float_pose(_clock, drift_ahead)
		var hips := Vector3(0, 1.0, 0)
		var turn := Basis(Vector3.RIGHT, float(f.pitch)) * Basis(Vector3.BACK, float(f.roll))
		pose = Transform3D(Basis.IDENTITY, hips) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hips)
	if _gesture != "":
		# A stoop: the hips sink and the body pitches forward about them.
		var s := PilotMoves.stoop(_gesture, _gesture_t)
		var hips := Vector3(0, 1.0 - s.x, 0)
		pose = pose * Transform3D(Basis.IDENTITY, hips) * Transform3D(Basis(Vector3.RIGHT, s.y), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -Vector3(0, 1.0, 0))
	# Eased toward the goal so floating's start and end, and lying's, blend.
	_pose.transform = _pose.transform.interpolate_with(pose, minf(1.0, delta * 6.0))


## v14 N2: the stripes in `color` (a co-op player's colour, Lobby.color_of) in place of PilotLook.STRIPE.
func paint(color: Color) -> void:
	for m in _stripes:
		m.albedo_color = PilotLook.stripe_of(color)


## The stripes' colour now.
func stripe() -> Color:
	return _stripes[0].albedo_color if not _stripes.is_empty() else PilotLook.STRIPE


## v14 N2: `text` over the head in `color`, always facing you and readable through walls at any distance;
## "" takes it away.
func name_tag(text: String, color: Color) -> void:
	if text == "":
		if tag != null:
			tag.queue_free()
			tag = null
		return
	if tag == null:
		tag = Label3D.new()
		tag.name = "NameTag"
		tag.position = Vector3(0, TAG_HEIGHT, 0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.fixed_size = true
		tag.pixel_size = 0.0016
		tag.font = SuitTheme.face(700, 1)
		tag.font_size = 30
		tag.outline_size = 8
		tag.outline_modulate = Color(0, 0, 0, 0.8)
		tag.render_priority = 20
		tag.outline_render_priority = 19
		add_child(tag)
	tag.text = text
	tag.modulate = PilotLook.stripe_of(color)
