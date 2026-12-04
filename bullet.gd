extends Node3D
# Goli: tracer dikhta hai, har frame ray se hit check hota hai

const Fx = preload("res://fx.gd")
const Sfx = preload("res://sfx.gd")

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
				var dmg_now := dmg
				var head := false
				var is_enemy: bool = (col is Node) and (col as Node).is_in_group("enemies")
				if is_enemy and col is Node3D:
					var sc := 1.0
					var sv = col.get("scl")
					if sv != null:
						sc = float(sv)
					var rel_y: float = float(hit["position"].y) - (col as Node3D).global_position.y
					head = rel_y > 1.45 * sc
					if head:
						dmg_now *= 2.0
				col.take_damage(dmg_now, from)
				surf = "flesh"
				if is_enemy:
					_damage_number(hit["position"], dmg_now, head)
					Sfx.play2d(get_tree().current_scene, "hit", -4.0)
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


# dushman par damage ka number (headshot par laal aur bada)
func _damage_number(pos: Vector3, amount: float, head: bool) -> void:
	var l := Label3D.new()
	l.text = ("HEAD %d" % int(amount)) if head else ("%d" % int(amount))
	l.font_size = 48
	var dist := 10.0
	var camn := get_viewport().get_camera_3d()
	if camn != null:
		dist = camn.global_position.distance_to(pos)
	l.pixel_size = 0.0045 * clampf(dist / 8.0, 1.0, 5.0) * (1.4 if head else 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1.0, 0.25, 0.15) if head else Color(1.0, 0.92, 0.3)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.9)
	get_tree().current_scene.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.2, 0.2), 0.3, randf_range(-0.2, 0.2))
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.3, 0.75)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)
