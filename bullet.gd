extends Node3D
# Goli: tracer dikhta hai, har frame ray se hit check hota hai

const Fx = preload("res://fx.gd")

var shooter: Node = null
var vel := Vector3.ZERO
var dmg := 10.0
var mask := 5
var life := 2.5
var start_pos := Vector3.ZERO
var color := Color(1.0, 0.85, 0.3)


func setup(s: Node, pos: Vector3, v: Vector3, d: float, m: int, c: Color = Color(1.0, 0.85, 0.3)) -> void:
	shooter = s
	start_pos = pos
	vel = v
	dmg = d
	mask = m
	color = c


func _ready() -> void:
	global_position = start_pos
	var up := Vector3.UP
	if absf(vel.normalized().y) > 0.98:
		up = Vector3.RIGHT
	if vel.length() > 0.01:
		look_at(start_pos + vel, up)
	add_child(Fx.bullet_visual(color))


func _physics_process(delta: float) -> void:
	var from := global_position
	var to := from + vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	if is_instance_valid(shooter) and shooter is CollisionObject3D:
		q.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col = hit["collider"]
		var surf := "spark"
		if col != null:
			if col.has_method("take_damage"):
				col.take_damage(dmg, from)
				surf = "flesh"
			elif col.has_meta("surf"):
				surf = String(col.get_meta("surf"))
		if surf == "flesh":
			Fx.flesh_hit(get_tree().current_scene, hit["position"], vel)
		else:
			Fx.impact(get_tree().current_scene, hit["position"], surf)
		queue_free()
		return
	global_position = to
	life -= delta
	if life <= 0.0:
		queue_free()
