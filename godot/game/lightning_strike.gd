## One lightning bolt on its way: a crackling blue ring where it will fall, then the bolt itself, a
## jagged white line from the clouds, gone in a blink. Emits `landed` at the strike and frees itself soon
## after.
class_name LightningStrike
extends Node3D

signal landed(at: Vector3)

const SKY := 70.0
const FLASH := 0.25

var _left := 0.0
var _lead := 0.0
var _decal := Decal.new()
var _bolt := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _struck := false


## A bolt falling at this node's position in `lead` seconds, ringed `radius` wide.
func setup(lead: float, radius: float) -> void:
	_left = lead
	_lead = lead
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 0.9, 0.97, 0.98])
	g.colors = PackedColorArray([Color(0.5, 0.7, 1.0, 0.3), Color(0.5, 0.7, 1.0, 0.35), Color(0.8, 0.9, 1.0, 1), Color(0.8, 0.9, 1.0, 1), Color(0, 0, 0, 0)])
	var glow := Gradient.new()
	glow.offsets = g.offsets
	glow.colors = PackedColorArray([Color(0.1, 0.15, 0.3), Color(0.12, 0.18, 0.35), Color(0.8, 0.9, 1.0), Color(0.8, 0.9, 1.0), Color(0, 0, 0)])
	_decal.texture_albedo = _radial(g)
	_decal.texture_emission = _radial(glow)
	_decal.emission_energy = 3.0
	_decal.size = Vector3(radius * 2.0, 1.2, radius * 2.0)
	add_child(_decal)
	_bolt.mesh = _bolt_mesh()
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.9, 0.95, 1.0)
	# A bolt cuts through rain and haze alike.
	white.disable_fog = true
	_bolt.material_override = white
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)
	_light.light_color = Color(0.75, 0.85, 1.0)
	_light.light_energy = 12.0
	_light.omni_range = 40.0
	_light.position.y = 6.0
	_light.visible = false
	add_child(_light)


func _process(delta: float) -> void:
	_left -= delta
	if not _struck:
		# The ring crackles: a jittering brightness, quickening as the bolt nears.
		_decal.modulate.a = 0.5 + 0.5 * randf() * (1.0 - _left / _lead)
		if _left <= 0.0:
			_struck = true
			_decal.visible = false
			_bolt.visible = true
			_light.visible = true
			landed.emit(global_position)
	elif _left <= -FLASH:
		queue_free()


## A jagged column of thin boxes from the ground up into the clouds.
func _bolt_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := Vector3.ZERO
	var steps := 14
	for i in steps:
		var q := Vector3(randf_range(-1.6, 1.6), SKY * (i + 1) / steps, randf_range(-1.6, 1.6))
		var side := (q - p).cross(Vector3.FORWARD).normalized() * 0.12
		for v: Vector3 in [p - side, p + side, q + side, p - side, q + side, q - side]:
			st.add_vertex(v)
		var depth := (q - p).cross(Vector3.RIGHT).normalized() * 0.12
		for v: Vector3 in [p - depth, p + depth, q + depth, p - depth, q + depth, q - depth]:
			st.add_vertex(v)
		p = q
	return st.commit()


func _radial(g: Gradient) -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex
