## The pilot: the pioneer engineer, a generated textured model rigged and animated in Blender
## (tools/blender/pilot_scan.py, exported to art/pilot.glb), played from its clips — idle, walk, run, jump, block and a one-shot swing — blended
## as the player moves. The model faces +z; the player turns the rig's root to face where it goes.
class_name PilotRig
extends Node3D

enum Loop { IDLE, MOVE, RUN }

var loop := Loop.IDLE
## Playback rate of the gait (1 = the clip's own pace).
var speed := 1.0
## Airborne: the jump pose.
var airborne := false
## The rig's turning rate, eased (radians per second); the body leans into turns.
var turning := 0.0
## Guard raised: the block pose.
var blocking := false
## Where held tools attach (right hand).
var tool_socket := Node3D.new()

## The suit's light panels (the "Shell" material) are tinted by the suit worn; no suit leaves the texture as painted.
const SUIT_COLORS := {"": Color(1, 1, 1), "hide_suit": Color(0.55, 0.42, 0.3), "plated_suit": Color(0.52, 0.56, 0.62), "cobalt_suit": Color(0.2, 0.32, 0.62)}
## The swing clip's length; while it plays the locomotion waits.
const SWING_SECONDS := 0.55
## In the swing clip: where the tool is drawn back furthest (a wound-up strike holds here) and where it
## connects (Player.SWING_IMPACT at full speed).
const CHARGE_POSE := 5.0 / 30.0
const CLIP_IMPACT := 0.3
## The boost dodge's clip length.
const DASH_SECONDS := 0.4
## Crossfade between clips (seconds).
const BLEND := 0.18

var _model: Node3D
var _anim: AnimationPlayer
var _shell: StandardMaterial3D
var _suit := ""
## Time left in the swing, or 0.
var _swinging := 0.0
## Holding the drawn-back pose of a wound-up strike.
var _charged := false
## Time left in the dodge's skid, or 0.
var _dashing := 0.0
## 1 when hit, easing to 0: the body jerks back.
var _flinch := 0.0
## 1 on touching down after a fall, easing to 0: the body dips.
var _land := 0.0
var _was_airborne := false
## 0 standing … 1 lying collapsed; eased toward where it's headed.
var _down := 0.0
var _down_to := 0.0


func _ready() -> void:
	_model = (preload("res://art/pilot.glb") as PackedScene).instantiate()
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip: String in ["Idle", "Walk", "Run", "Jump", "Block"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play("Idle")
	# The hard suit gets its own copy of the shell material, so wear() recolours this pilot alone.
	var body := _model.find_child("Pilot", true, false) as MeshInstance3D
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name == "Shell":
			_shell = (body.mesh.surface_get_material(i) as StandardMaterial3D).duplicate()
			body.set_surface_override_material(i, _shell)
	assert(_shell != null, "pilot.glb has no Shell material")
	# Tools ride the right hand.
	var hand := BoneAttachment3D.new()
	hand.bone_name = "Hand.R"
	(_model.find_child("Skeleton3D", true, false) as Skeleton3D).add_child(hand)
	tool_socket.position = Vector3(0, 0.08, 0)
	# Held like a pistol: a tool's origin (a drill's grip) in the hand, its +z (the bit) pointing on out
	# along the hand and its +y (its top) over the back of it.
	tool_socket.rotation.x = -PI / 2 - 0.25
	hand.add_child(tool_socket)


func flinch() -> void:
	_flinch = 1.0


func swing() -> void:
	_swinging = SWING_SECONDS
	_anim.play("Swing", 0.06)


## Wind up a heavy strike: draw the tool back and hold it there.
func charge() -> void:
	_charged = true
	_swinging = SWING_SECONDS
	# No crossfade: paused halfway through one, the body would freeze half in the old clip.
	_anim.play("Swing", 0.0)
	_anim.seek(CHARGE_POSE, true)
	_anim.pause()


## Bring a wound-up strike down so it connects `impact` seconds from now.
func heavy_swing(impact: float) -> void:
	_charged = false
	var speed := (CLIP_IMPACT - CHARGE_POSE) / impact
	_swinging = (SWING_SECONDS - CHARGE_POSE) / speed
	_anim.play("Swing", -1, speed)


## Let a wound-up strike go without swinging.
func release_charge() -> void:
	_charged = false
	_swinging = 0.0


## Fallen: the body crumples forward to the ground.
func collapse() -> void:
	_down_to = 1.0


## Back on your feet after a fall.
func rise() -> void:
	_down_to = 0.0


## The boost dodge: a low skid; it cuts a swing short.
func dash() -> void:
	_charged = false
	_swinging = 0.0
	_dashing = DASH_SECONDS
	_anim.play("Dash", 0.05)


## Show `suit` (a Gear suit id, or "" for none).
func wear(suit: String) -> void:
	if suit == _suit or _shell == null:
		return
	_suit = suit
	_shell.albedo_color = SUIT_COLORS[suit]
	_shell.metallic = 0.5 if suit in ["plated_suit", "cobalt_suit"] else 0.15


func _process(delta: float) -> void:
	if _anim == null:
		return
	if _was_airborne and not airborne:
		_land = 1.0
	_was_airborne = airborne
	_swinging = SWING_SECONDS if _charged else maxf(0.0, _swinging - delta)
	_dashing = maxf(0.0, _dashing - delta)
	if _swinging <= 0.0 and _dashing <= 0.0:
		var clip := "Jump" if airborne else "Block" if blocking else "Run" if loop == Loop.RUN else "Walk" if loop == Loop.MOVE else "Idle"
		if _anim.current_animation != clip:
			_anim.play(clip, BLEND)
		_anim.speed_scale = clampf(speed, 0.6, 1.6) if clip in ["Walk", "Run"] else 1.0
	else:
		_anim.speed_scale = 1.0
	# Laid over the clips: a jerk back when hit, a dip on landing, a lean into turns.
	_flinch = maxf(0.0, _flinch - delta * 5.0)
	_land = maxf(0.0, _land - delta * 4.0)
	# Collapsing pitches the whole body forward about the feet onto the ground; rising is slower.
	_down = move_toward(_down, _down_to, delta * (2.2 if _down_to > _down else 1.2))
	var fall := ease(_down, 2.0)
	_model.rotation.x = -0.25 * _flinch * _flinch + fall * PI * 0.47
	_model.rotation.z = -clampf(turning * 0.05, -0.18, 0.18) * (1.0 if loop != Loop.IDLE else 0.0)
	_model.position.y = -0.12 * sin(_land * PI * 0.5) + fall * 0.15
