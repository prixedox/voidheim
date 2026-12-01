## v12 T3, the "head bob" setting off: the engine's camera carries a third of the stride's bob, and its
## easing is a constant, so this steadies the view's height from outside it, as FovTrim does the fov.
## One BobSteady runs before everything (it puts back what the last frame took off, so the engine sees its
## own camera) and one after (it eases the height and keeps the offset to undo next frame). A real climb or
## fall pulls the view along at once past STEP metres, so jumps and stairs still read.
class_name BobSteady
extends Node

## Rate (1/s) the steadied height follows the engine's.
const RATE := 3.0
## The most the view may lag the engine's height (m).
const STEP := 0.12

var player: VoidPlayer
var after := false


func _init(p: VoidPlayer, is_after: bool) -> void:
	player = p
	after = is_after
	process_priority = 1001 if is_after else -1001


func _process(delta: float) -> void:
	var cam := player.camera
	if not after:
		cam.global_position.y += player.bob_applied
		player.bob_applied = 0.0
		return
	var y := cam.global_position.y
	if player.head_bob or not is_finite(player.bob_y):
		player.bob_y = y
		return
	player.bob_y = clampf(lerpf(player.bob_y, y, 1.0 - exp(-RATE * delta)), y - STEP, y + STEP)
	player.bob_applied = y - player.bob_y
	cam.global_position.y = player.bob_y
