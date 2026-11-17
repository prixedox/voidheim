## One meteor on its way down: a glowing ring on the ground where it will land, brightening as it nears,
## and the rock itself streaking in from high up. Emits `landed` at impact and frees itself.
class_name MeteorStrike
extends Node3D

signal landed(at: Vector3)

## Where in the sky it comes from, relative to where it lands (m).
const FROM := Vector3(-28, 70, 12)

var _left := 0.0
var _lead := 0.0
var _rock := MeshInstance3D.new()
var _decal := Decal.new()


## A meteor landing at `at` (set as this node's position) in `lead` seconds, ringed `radius` wide.
func setup(lead: float, radius: float) -> void:
	_left = lead
	_lead = lead
	# A decal, so the ring lies on slopes and rocks rather than cutting through them.
	var marks := Gradient.new()
	marks.offsets = PackedFloat32Array([0.0, 0.86, 0.9, 0.97, 0.98])
	marks.colors = PackedColorArray([Color(1, 0.3, 0.08, 0.25), Color(1, 0.3, 0.08, 0.35), Color(1, 0.6, 0.2, 1), Color(1, 0.6, 0.2, 1), Color(1, 0.6, 0.2, 0)])
	# Emission ignores alpha, so its copy fades to black outside the ring instead.
	var glow_marks := Gradient.new()
	glow_marks.offsets = marks.offsets
	glow_marks.colors = PackedColorArray([Color(0.25, 0.06, 0.02), Color(0.35, 0.08, 0.02), Color(1, 0.6, 0.2), Color(1, 0.6, 0.2), Color(0, 0, 0)])
	_decal.texture_albedo = _radial(marks)
	_decal.texture_emission = _radial(glow_marks)
	_decal.emission_energy = 2.0
	# Shallow, so it paints the ground and not the legs of whoever stands in it.
	_decal.size = Vector3(radius * 2.0, 1.2, radius * 2.0)
	_decal.modulate = Color(1, 1, 1, 0.5)
	add_child(_decal)
	var ball := SphereMesh.new()
	ball.radius = 0.4
	ball.height = 0.8
	var hot := StandardMaterial3D.new()
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.6, 0.25)
	hot.emission_energy_multiplier = 6.0
	hot.albedo_color = Color(0.3, 0.15, 0.1)
	_rock.mesh = ball
	_rock.material_override = hot
	add_child(_rock)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.25)
	glow.light_energy = 3.0
	glow.omni_range = 14.0
	_rock.add_child(glow)
	var trail := CPUParticles3D.new()
	trail.amount = 60
	trail.lifetime = 0.6
	trail.local_coords = false
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_max = 0.6
	trail.scale_amount_min = 0.4
	trail.scale_amount_max = 1.0
	trail.color = Color(1.0, 0.6, 0.3, 0.6)
	var puff := SphereMesh.new()
	puff.radius = 0.35
	puff.height = 0.7
	var puff_m := StandardMaterial3D.new()
	puff_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_m.vertex_color_use_as_albedo = true
	puff.material = puff_m
	trail.mesh = puff
	_rock.add_child(trail)
	_place_rock()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		landed.emit(global_position)
		queue_free()
		return
	var near := 1.0 - _left / _lead
	# The ring brightens and quickens its pulse as the rock comes in.
	_decal.modulate.a = 0.5 + 0.5 * near * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.001 * (6.0 + 14.0 * near)))
	_place_rock()


func _place_rock() -> void:
	_rock.position = FROM * (_left / _lead)


func _radial(g: Gradient) -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex
