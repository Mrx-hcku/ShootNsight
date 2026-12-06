extends RefCounted
# Effects: muzzle flash, goli ke nishan, dhool, dhamaka (explosion)


static func _mat(color: Color, emit: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = emit
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _lit(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


static func _soft() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	return m


static func _alpha(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	return m


static func _free_later(root: Node, node: Node, t: float) -> void:
	root.get_tree().create_timer(t).timeout.connect(func():
		if is_instance_valid(node):
			node.queue_free())


static func radial_tex(inner: Color, outer: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.25, 1.0])
	g.colors = PackedColorArray([inner, outer])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


static func tracer_mesh(color: Color, thick: float, length: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, length)
	mi.mesh = bm
	mi.material_override = _mat(color, 3.5)
	mi.position.z = length * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# goli ka dikhne wala roop: chamakta sir + tez streak + halki lambi trail (peeche ki taraf)
static func bullet_visual(color: Color) -> Node3D:
	var root := Node3D.new()
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 8
	sm.rings = 4
	head.mesh = sm
	head.material_override = _mat(Color(1.0, 0.95, 0.7), 5.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(head)
	root.add_child(tracer_mesh(color, 0.045, 1.4))
	var trail := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.1, 4.0)
	trail.mesh = bm
	trail.material_override = _alpha(Color(color.r, color.g, color.b, 0.22))
	trail.position.z = 2.0
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trail)
	return root


static func _burst(root: Node, pos: Vector3, amount: int, life: float, vmin: float, vmax: float, grav: float, size: float, mat: Material, spread: float = 60.0, dir: Vector3 = Vector3.UP) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, grav, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size, size)
	p.mesh = bm
	p.material_override = mat
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	_free_later(root, p, life + 0.6)
	return p


static func _puff(root: Node, pos: Vector3, color: Color, amount: int, life: float, size: float, rise: float, spread: float = 40.0, vmin: float = 0.3, vmax: float = 1.2, grow: float = 2.2) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, rise, 0)
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	p.mesh = sm
	p.material_override = _soft()
	var cv := Curve.new()
	cv.max_value = grow + 1.0
	cv.add_point(Vector2(0.0, 0.5))
	cv.add_point(Vector2(1.0, grow))
	p.scale_amount_curve = cv
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([color, Color(color.r, color.g, color.b, 0.0)])
	p.color_ramp = g
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	_free_later(root, p, life + 0.6)


# goli jahan lagi wahan ka effect: dirt, wood, stone, flesh
static func impact(root: Node, pos: Vector3, kind: String) -> void:
	if kind == "dirt":
		_burst(root, pos, 7, 0.6, 1.5, 4.0, -14.0, 0.07, _lit(Color(0.35, 0.26, 0.16)), 70.0)
		_puff(root, pos, Color(0.5, 0.42, 0.3, 0.55), 3, 0.7, 0.16, 0.8)
	elif kind == "wood":
		_burst(root, pos, 7, 0.6, 1.5, 4.0, -14.0, 0.05, _lit(Color(0.62, 0.46, 0.26)), 80.0)
	elif kind == "stone":
		_burst(root, pos, 6, 0.4, 2.0, 5.0, -12.0, 0.04, _mat(Color(1.0, 0.85, 0.3)), 80.0)
		_puff(root, pos, Color(0.6, 0.6, 0.6, 0.5), 3, 0.6, 0.14, 0.6)
	elif kind == "flesh":
		_burst(root, pos, 8, 0.5, 2.0, 5.0, -12.0, 0.05, _lit(Color(0.55, 0.02, 0.02)), 90.0)
	else:
		_burst(root, pos, 6, 0.35, 2.0, 5.0, -12.0, 0.04, _mat(Color(1.0, 0.85, 0.3)), 80.0)


# goli dushman ko lagi: khoon ki chheente (goli ki disha me), laal dhua, chhota flash
static func flesh_hit(root: Node, pos: Vector3, dir: Vector3) -> void:
	var d := dir.normalized()
	_burst(root, pos, 14, 0.55, 2.5, 6.5, -12.0, 0.06, _lit(Color(0.6, 0.02, 0.02)), 40.0, d)
	_burst(root, pos, 6, 0.4, 1.0, 3.0, -12.0, 0.05, _lit(Color(0.5, 0.0, 0.0)), 90.0, -d)
	_puff(root, pos, Color(0.65, 0.05, 0.05, 0.6), 4, 0.5, 0.12, 0.3, 50.0, 0.3, 1.0, 2.5)
	_ball(root, pos, Color(1.0, 0.45, 0.3, 0.85), 0.08, 0.4, 0.08, 0.14)


static func spark(root: Node, pos: Vector3, _color: Color = Color(1.0, 0.85, 0.3)) -> void:
	impact(root, pos, "spark")


# dir = goli ki disha (flash aage ki taraf lamba dikhta hai, khokha bahar girta hai)
static func muzzle_flash(root: Node, pos: Vector3, with_light: bool = true, dir: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	mi.mesh = sm
	mi.material_override = _mat(Color(1.0, 0.82, 0.35), 3.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos
	var has_dir := dir.length() > 0.01
	if has_dir:
		var up := Vector3.UP
		if absf(dir.normalized().y) > 0.98:
			up = Vector3.RIGHT
		mi.look_at(pos + dir, up)
	mi.scale = Vector3(1.0, 1.0, 3.0)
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
	if has_dir:
		var nd := dir.normalized()
		_puff(root, pos + nd * 0.25, Color(0.8, 0.8, 0.8, 0.35), 2, 0.5, 0.07, 0.4, 30.0, 0.2, 0.6, 2.5)
		if with_light:
			var right := nd.cross(Vector3.UP).normalized()
			var brass := StandardMaterial3D.new()
			brass.albedo_color = Color(0.85, 0.65, 0.2)
			brass.metallic = 0.8
			brass.roughness = 0.3
			var p := CPUParticles3D.new()
			p.one_shot = true
			p.amount = 1
			p.lifetime = 0.7
			p.explosiveness = 1.0
			p.direction = (right + Vector3.UP * 0.9).normalized()
			p.spread = 10.0
			p.initial_velocity_min = 2.5
			p.initial_velocity_max = 3.5
			p.gravity = Vector3(0, -14.0, 0)
			var bm := BoxMesh.new()
			bm.size = Vector3(0.015, 0.015, 0.05)
			p.mesh = bm
			p.material_override = brass
			root.add_child(p)
			p.global_position = pos - nd * 0.15
			p.emitting = true
			_free_later(root, p, 1.2)


static func _ball(root: Node, pos: Vector3, color: Color, start_s: float, end_s: float, grow_t: float, fade_t: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	var m := _alpha(color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * start_s
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * end_s, grow_t).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, fade_t)
	tw.chain().tween_callback(mi.queue_free)


static func _ring(root: Node, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.88
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var m := _alpha(Color(1.0, 0.85, 0.6, 0.6))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.6, 1.0, 0.6)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(11.0, 1.0, 11.0), 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)


const EMBER_FIREBALL := "res://addons/ember_vfx_3d_lite/effects/explosion_fireball.tscn"


# Ember VFX 3D Lite ka Fireball (flash + aag + shockwave + dhua). Pack na ho ya fail ho to false -> purana effect chalega
static func _ember_explosion(root: Node, pos: Vector3) -> bool:
	if not ResourceLoader.exists(EMBER_FIREBALL):
		return false
	var packed := load(EMBER_FIREBALL) as PackedScene
	if packed == null:
		return false
	var fx := packed.instantiate()
	if fx == null or not fx.has_method("play"):
		if fx != null:
			fx.queue_free()
		return false
	fx.set("autoplay", false)
	fx.set("one_shot", true)
	root.add_child(fx)
	(fx as Node3D).global_position = pos
	fx.call("play")
	return true


static func explosion(root: Node, pos: Vector3) -> void:
	if _ember_explosion(root, pos):
		# mitti/patthar aur zameen ki dhool saath me (Ember me ye nahi hai)
		_burst(root, pos + Vector3(0, 0.5, 0), 40, 1.4, 6.0, 16.0, -22.0, 0.14, _lit(Color(0.25, 0.17, 0.1)), 55.0)
		_puff(root, pos + Vector3(0, 0.3, 0), Color(0.45, 0.38, 0.28, 0.6), 18, 1.6, 0.6, -0.5, 88.0, 4.0, 9.0, 2.5)
		return
	# 1) roshni ka jhatka
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 14.0
	light.omni_range = 26.0
	root.add_child(light)
	light.global_position = pos + Vector3(0, 1.0, 0)
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.45)
	lt.tween_callback(light.queue_free)

	# 2) aag ka gola + safed garam core + shockwave ring
	_ball(root, pos + Vector3(0, 0.8, 0), Color(1.0, 0.55, 0.12, 0.9), 0.4, 4.2, 0.35, 0.5)
	_ball(root, pos + Vector3(0, 0.8, 0), Color(1.0, 0.95, 0.8, 0.95), 0.3, 2.2, 0.18, 0.2)
	_ring(root, pos + Vector3(0, 0.15, 0))

	# 3) mitti/patthar udna, chingari, dhua, dhool
	_burst(root, pos + Vector3(0, 0.5, 0), 40, 1.4, 6.0, 16.0, -22.0, 0.14, _lit(Color(0.25, 0.17, 0.1)), 55.0)
	_burst(root, pos + Vector3(0, 0.5, 0), 28, 1.0, 5.0, 13.0, -14.0, 0.07, _mat(Color(1.0, 0.55, 0.1), 3.0), 70.0)
	_puff(root, pos + Vector3(0, 0.8, 0), Color(0.18, 0.18, 0.18, 0.85), 16, 3.0, 0.7, 0.5, 35.0, 1.2, 3.5, 3.0)
	_puff(root, pos + Vector3(0, 0.3, 0), Color(0.45, 0.38, 0.28, 0.6), 18, 1.6, 0.6, -0.5, 88.0, 4.0, 9.0, 2.5)


# phatte ki jagah: bada jala hua dag (zameen ki dhalaan ke hisaab se) + der tak uthta dhua aur chingariyan
static func scorch(root: Node, pos: Vector3) -> void:
	lingering(root, pos)
	var r3 := root as Node3D
	if r3 == null:
		return
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.5, 0), pos + Vector3(0, -4.0, 0), 1)
	var hit := r3.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = hit["normal"]
	var tilt := Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, randf() * TAU)
	# 2 parat: bahar halki rakh, andar gehra kala dag
	var layers := [[8.0, Color(0.06, 0.05, 0.04, 0.45), 0.04], [4.6, Color(0.01, 0.01, 0.01, 0.88), 0.07]]
	for L in layers:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.orientation = PlaneMesh.FACE_Y
		var sz: float = L[0]
		quad.size = Vector2(sz, sz)
		mi.mesh = quad
		var col: Color = L[1]
		var m := _alpha(Color(1, 1, 1, 1))
		m.albedo_texture = radial_tex(col, Color(col.r, col.g, col.b, 0.0))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var lift: float = L[2]
		mi.global_transform = Transform3D(tilt, (hit["position"] as Vector3) + n * lift)
		var tw := mi.create_tween()
		tw.tween_interval(25.0)
		tw.tween_property(m, "albedo_color:a", 0.0, 8.0)
		tw.tween_callback(mi.queue_free)


# phatne ke baad kuch der tak dhua uthta rahe aur chingariyan udti rahein
static func lingering(root: Node, pos: Vector3, duration: float = 7.0) -> void:
	var smoke := CPUParticles3D.new()
	smoke.amount = 16
	smoke.lifetime = 3.5
	smoke.one_shot = false
	smoke.explosiveness = 0.0
	smoke.direction = Vector3.UP
	smoke.spread = 18.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 1.8
	smoke.gravity = Vector3(0, 0.5, 0)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 8
	sm.rings = 4
	smoke.mesh = sm
	smoke.material_override = _soft()
	var cv := Curve.new()
	cv.max_value = 4.0
	cv.add_point(Vector2(0.0, 0.6))
	cv.add_point(Vector2(1.0, 3.2))
	smoke.scale_amount_curve = cv
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	g.colors = PackedColorArray([Color(0.15, 0.14, 0.13, 0.0), Color(0.15, 0.14, 0.13, 0.5), Color(0.2, 0.19, 0.18, 0.0)])
	smoke.color_ramp = g
	root.add_child(smoke)
	smoke.global_position = pos + Vector3(0, 0.3, 0)
	smoke.emitting = true
	var t1 := smoke.create_tween()
	t1.tween_interval(duration)
	t1.tween_callback(func(): smoke.emitting = false)
	t1.tween_interval(smoke.lifetime + 0.5)
	t1.tween_callback(smoke.queue_free)

	var emb := CPUParticles3D.new()
	emb.amount = 10
	emb.lifetime = 1.6
	emb.one_shot = false
	emb.explosiveness = 0.0
	emb.direction = Vector3.UP
	emb.spread = 25.0
	emb.initial_velocity_min = 1.5
	emb.initial_velocity_max = 3.5
	emb.gravity = Vector3(0, -2.0, 0)
	emb.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emb.emission_sphere_radius = 1.5
	var em := SphereMesh.new()
	em.radius = 0.04
	em.height = 0.08
	em.radial_segments = 6
	em.rings = 3
	emb.mesh = em
	emb.material_override = _mat(Color(1.0, 0.5, 0.1), 3.0)
	var g2 := Gradient.new()
	g2.offsets = PackedFloat32Array([0.0, 1.0])
	g2.colors = PackedColorArray([Color(1, 0.7, 0.3, 1.0), Color(1, 0.3, 0.05, 0.0)])
	emb.color_ramp = g2
	root.add_child(emb)
	emb.global_position = pos + Vector3(0, 0.2, 0)
	emb.emitting = true
	var t2 := emb.create_tween()
	t2.tween_interval(minf(duration, 3.5))
	t2.tween_callback(func(): emb.emitting = false)
	t2.tween_interval(emb.lifetime + 0.3)
	t2.tween_callback(emb.queue_free)
