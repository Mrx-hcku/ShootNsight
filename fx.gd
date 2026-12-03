extends RefCounted
# Chhote effects: muzzle flash, sparks, explosion

static func _mat(color: Color, emit: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = emit
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func tracer_mesh(color: Color, thick: float, length: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, length)
	mi.mesh = bm
	mi.material_override = _mat(color, 3.0)
	mi.position.z = length * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func muzzle_flash(root: Node, pos: Vector3, with_light: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	mi.mesh = sm
	mi.material_override = _mat(Color(1.0, 0.85, 0.3), 3.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos
	var light: OmniLight3D = null
	if with_light:
		light = OmniLight3D.new()
		light.light_color = Color(1.0, 0.8, 0.4)
		light.light_energy = 3.0
		light.omni_range = 6.0
		root.add_child(light)
		light.global_position = pos
	root.get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(mi):
			mi.queue_free()
		if is_instance_valid(light):
			light.queue_free())


static func spark(root: Node, pos: Vector3, color: Color = Color(1.0, 0.85, 0.3)) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 8
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 0.05)
	p.mesh = bm
	p.material_override = _mat(color)
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	root.get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())


static func explosion(root: Node, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 36
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -6, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	p.mesh = sm
	p.material_override = _mat(Color(1.0, 0.5, 0.1), 2.5)
	root.add_child(p)
	p.global_position = pos
	p.emitting = true

	var ball := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 1.0
	bs.height = 2.0
	ball.mesh = bs
	var bm := _mat(Color(1.0, 0.6, 0.15, 0.7), 2.0)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material_override = bm
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ball)
	ball.global_position = pos
	ball.scale = Vector3.ONE * 0.3
	var tw := ball.create_tween()
	tw.tween_property(ball, "scale", Vector3.ONE * 5.0, 0.25)
	tw.tween_callback(ball.queue_free)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 6.0
	light.omni_range = 14.0
	root.add_child(light)
	light.global_position = pos
	root.get_tree().create_timer(0.15).timeout.connect(func():
		if is_instance_valid(light):
			light.queue_free())
	root.get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())
