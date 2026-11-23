## Blood and ichor spattered on the ground where creatures are struck and fall, fading over half a minute.
## A fixed pool of decals, the oldest reused first, like Tracks.
class_name Splats
extends Node3D

const FADE := 25.0
const POOL := 48

var _decals: Array[Decal] = []
var _ages: PackedFloat32Array = []
var _next := 0
var _blot := _blot_texture()


func _ready() -> void:
	for i in POOL:
		var d := Decal.new()
		d.visible = false
		d.cull_mask = 1
		d.texture_albedo = _blot
		add_child(d)
		_decals.append(d)
		_ages.append(FADE)


## How strongly a splat `age` seconds old shows (1 fresh, 0 gone).
static func strength(age: float) -> float:
	return clampf(1.0 - age / FADE, 0.0, 1.0)


## A splat of `color` `size` metres across at ground point `at`, turned by `turn` radians so repeats differ.
func splat(at: Vector3, color: Color, size: float, turn: float) -> void:
	var d := _decals[_next]
	d.size = Vector3(size, 0.6, size)
	d.global_transform = Transform3D(Basis(Vector3.UP, turn), at)
	d.modulate = color
	d.visible = true
	_ages[_next] = 0.0
	_next = (_next + 1) % POOL


## How many splats show now.
func showing() -> int:
	return _decals.filter(func(d: Decal) -> bool: return d.visible).size()


func _process(delta: float) -> void:
	for i in POOL:
		if not _decals[i].visible:
			continue
		_ages[i] += delta
		var s := strength(_ages[i])
		_decals[i].visible = s > 0.0
		_decals[i].modulate.a = s


## A wet blot: a ragged round pool with drops flung round it, darker at the middle.
static func _blot_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.12
	var drops: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.55, 0.9)
		drops.append(Vector3(cos(a) * r, sin(a) * r, rng.randf_range(0.05, 0.11)))
	for y in 64:
		for x in 64:
			var u := (x + 0.5) / 32.0 - 1.0
			var v := (y + 0.5) / 32.0 - 1.0
			var edge := 0.45 + 0.15 * noise.get_noise_2d(x, y)
			var d := Vector2(u, v).length()
			var alpha := 1.0 - smoothstep(edge - 0.06, edge, d)
			for drop in drops:
				alpha = maxf(alpha, 1.0 - smoothstep(drop.z * 0.7, drop.z, Vector2(u - drop.x, v - drop.y).length()))
			var shade := 0.75 + 0.25 * smoothstep(0.0, edge, d)
			img.set_pixel(x, y, Color(shade, shade, shade, alpha * 0.9))
	return ImageTexture.create_from_image(img)
