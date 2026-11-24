## Boot prints and tyre tracks pressed into dust and snow, fading over a minute. A fixed pool of decals,
## the oldest reused first, so a long walk costs nothing more than a short one.
class_name Tracks
extends Node3D

const FADE := 60.0
const POOL := 120
const BOOT_SIZE := Vector2(0.18, 0.34)
const TYRE_SIZE := Vector2(0.32, 0.6)

var _decals: Array[Decal] = []
var _ages: PackedFloat32Array = []
var _next := 0
var _boot := _cached("boot_print", _sole)
var _tyre := _cached("tyre_print", _tread)


func _ready() -> void:
	for i in POOL:
		var d := Decal.new()
		d.visible = false
		d.cull_mask = 1
		add_child(d)
		_decals.append(d)
		_ages.append(FADE)


## How strongly a print `age` seconds old shows (1 fresh, 0 gone).
static func strength(age: float) -> float:
	return clampf(1.0 - age / FADE, 0.0, 1.0)


## A boot print at ground point `at`, the foot pointing `heading` (radians about up, 0 = +z).
func boot(at: Vector3, heading: float) -> void:
	_press(at, heading, BOOT_SIZE, _boot)


## A short stretch of tyre track at ground point `at`, rolling along `heading`.
func tyre(at: Vector3, heading: float) -> void:
	_press(at, heading, TYRE_SIZE, _tyre)


## How many prints show now.
func showing() -> int:
	return _decals.filter(func(d: Decal) -> bool: return d.visible).size()


func _press(at: Vector3, heading: float, size: Vector2, texture: Texture2D) -> void:
	var d := _decals[_next]
	d.texture_albedo = texture
	d.size = Vector3(size.x, 0.4, size.y)
	d.global_transform = Transform3D(Basis(Vector3.UP, heading), at)
	d.modulate.a = 1.0
	d.visible = true
	_ages[_next] = 0.0
	_next = (_next + 1) % POOL


func _process(delta: float) -> void:
	for i in POOL:
		if not _decals[i].visible:
			continue
		_ages[i] += delta
		var s := strength(_ages[i])
		_decals[i].visible = s > 0.0
		_decals[i].modulate.a = s


## A print drawn through the engine's TexCache (registering again redraws it, once per world).
static func _cached(kind: StringName, make: Callable) -> ImageTexture:
	TexCache.register(kind, make)
	return TexCache.texture(kind, 0)


## A boot sole: a rounded toe and heel, darker where the cleats bite. Every boot is the same; `_seed` is
## TexCache's.
static func _sole(_seed: int) -> Image:
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			var u := (x + 0.5) / 32.0 * 2.0 - 1.0
			var v := (y + 0.5) / 64.0
			# Toe wider than heel, a waist between them.
			var half := 0.95 if v < 0.55 else 0.75
			if v > 0.5 and v < 0.62:
				half = 0.6
			var edge := absf(u) / half
			var ends := minf(v, 1.0 - v) * 8.0
			var inside := edge < 1.0 and ends > 0.0 and edge * edge + maxf(0.0, 1.0 - ends) ** 2 < 1.0
			var cleat := 1.0 if int(y / 5) % 2 == 0 else 0.7
			img.set_pixel(x, y, Color(0.07, 0.06, 0.05, 0.85 * cleat) if inside else Color(0, 0, 0, 0))
	return img


## A tyre's tread: dark bars across, soft at the sides.
static func _tread(_seed: int) -> Image:
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			var side := 1.0 - absf((x + 0.5) / 16.0 - 1.0)
			var bar := 1.0 if int(y / 6) % 2 == 0 else 0.55
			img.set_pixel(x, y, Color(0.07, 0.06, 0.05, clampf(side * 3.0, 0.0, 1.0) * 0.75 * bar))
	return img
