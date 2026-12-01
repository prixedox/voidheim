## The field of view setting on top of the engine's camera, which eases camera.fov to its own 70 degrees
## each frame: one FovTrim runs before everything (it takes the setting's offset off) and one after
## everything (it puts it back), in both process and physics frames, so the engine only ever sees its own fov.
class_name FovTrim
extends Node

var player: VoidPlayer
var adding := false


func _init(p: VoidPlayer, add: bool) -> void:
	player = p
	adding = add
	process_priority = 1000 if add else -1000
	process_physics_priority = 1000 if add else -1000


func _process(_delta: float) -> void:
	_trim()


func _physics_process(_delta: float) -> void:
	_trim()


func _trim() -> void:
	if adding:
		player.camera.fov += player.fov_offset
		player.fov_applied = player.fov_offset
	else:
		player.camera.fov -= player.fov_applied
		player.fov_applied = 0.0
