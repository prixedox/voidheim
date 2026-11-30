## A bolt in flight: a bright streak that follows Ranged.flight, testing the line it moved along each
## physics step; on a creature it lands as a ranged blow (Main), on anything else it sparks and is gone.
class_name Bolt
extends Node3D

signal landed(bolt: Bolt, collider: Object, at: Vector3)

var from := Vector3.ZERO
var dir := Vector3.FORWARD
var damage := 0.0
## The peer a kill by this bolt is credited to (0: whoever fired it here).
var by := 0
var exclude: Array[RID] = []
var _t := 0.0


func _ready() -> void:
	var streak := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.025
	m.bottom_radius = 0.025
	m.height = 0.7
	streak.mesh = m
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.75, 0.35)
	streak.material_override = glow
	streak.rotation.x = PI / 2
	add_child(streak)
	global_position = from


func _physics_process(delta: float) -> void:
	var was := Ranged.flight(from, dir, _t)
	_t += delta
	var now := Ranged.flight(from, dir, _t)
	var q := PhysicsRayQueryParameters3D.create(was, now)
	q.exclude = exclude
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		landed.emit(self, hit.collider, hit.position)
		queue_free()
		return
	if now != was:
		look_at_from_position(now, now + (now - was))
	if _t * Ranged.SPEED > Ranged.REACH:
		queue_free()
