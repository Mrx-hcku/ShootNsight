extends RigidBody3D
# Grenade: phenko, 2.4 sec baad phatta hai

const Fx = preload("res://fx.gd")
const Sfx = preload("res://sfx.gd")
const CharUtil = preload("res://char_util.gd")

var shooter: Node = null
var start_pos := Vector3.ZERO
var start_vel := Vector3.ZERO
var fuse := 2.4
var radius := 7.0
var dmg := 130.0


func setup(s: Node, pos: Vector3, v: Vector3) -> void:
	shooter = s
	start_pos = pos
	start_vel = v


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	mass = 0.5
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.3
	pm.friction = 0.9
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.12
	cs.shape = sh
	add_child(cs)

	var visual: Node3D = null
	var path := "res://assets/weapons/grenade.glb"
	if ResourceLoader.exists(path):
		var scn = load(path)
		if scn != null:
			visual = scn.instantiate()
			add_child(visual)
			var box := CharUtil.model_aabb(visual)
			if box.size.length() > 0.0001:
				var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
				var s := 0.18 / maxf(longest, 0.001)
				visual.scale = Vector3.ONE * s
				visual.position = -box.get_center() * s
	if visual == null:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.1
		sm.height = 0.2
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.3, 0.15)
		mi.material_override = m
		add_child(mi)

	global_position = start_pos
	linear_velocity = start_vel
	await get_tree().create_timer(fuse).timeout
	if is_inside_tree():
		_explode()


func _explode() -> void:
	var scene := get_tree().current_scene
	Fx.explosion(scene, global_position)
	Fx.scorch(scene, global_position)
	for pl in get_tree().get_nodes_in_group("player"):
		var pd: float = (pl as Node3D).global_position.distance_to(global_position)
		if pd < 35.0 and pl.has_method("add_shake"):
			pl.add_shake(clampf(1.0 - pd / 35.0, 0.0, 1.0) * 1.4)
	Sfx.play3d(scene, "explosion", global_position, 3.0, "", 120.0)
	var from_player := is_instance_valid(shooter) and shooter.is_in_group("player")
	var targets: Array = []
	if from_player:
		targets.append_array(get_tree().get_nodes_in_group("enemies"))
	targets.append_array(get_tree().get_nodes_in_group("player"))
	for t in targets:
		if not is_instance_valid(t):
			continue
		var d: float = (t as Node3D).global_position.distance_to(global_position)
		if d < radius:
			var k := 1.0 - d / radius
			if t.is_in_group("player") and from_player:
				k *= 0.5
			t.take_damage(dmg * k, global_position)
	queue_free()
