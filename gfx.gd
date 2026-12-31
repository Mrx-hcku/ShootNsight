extends RefCounted
# Godot ke advance feature: glow, color correction, reflection, decal, occlusion

static var stain: GradientTexture2D

static func screen(main: Node3D) -> void:
	var e: Environment = main.env
	if e == null:
		return
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.05

# thos deewar ke peeche ki cheezein draw nahi hongi
static func _occluder(body: Node3D, pos: Vector3, size: Vector3) -> void:
	var o := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size
	o.occluder = box
	o.position = pos
	body.add_child(o)

static func _probe(body: Node3D, pos: Vector3, size: Vector3) -> void:
	var p := ReflectionProbe.new()
	p.position = pos
	p.size = size
	p.interior = true
	p.box_projection = true
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.max_distance = 25.0
	body.add_child(p)

static func _decal(body: Node3D, pos: Vector3, size: float, col: Color, on_wall: Vector3) -> void:
	if stain == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.6, Color(1, 1, 1, 0.7))
		stain = GradientTexture2D.new()
		stain.gradient = g
		stain.fill = GradientTexture2D.FILL_RADIAL
		stain.fill_from = Vector2(0.5, 0.5)
		stain.fill_to = Vector2(1.0, 0.5)
	var d := Decal.new()
	d.texture_albedo = stain
	d.modulate = col
	d.size = Vector3(size, 0.4, size * 0.7)
	d.position = pos
	if on_wall != Vector3.ZERO:
		d.quaternion = Quaternion(Vector3.UP, on_wall)
	d.distance_fade_enabled = true
	d.distance_fade_begin = 20.0
	body.add_child(d)

static func building(body: Node3D, theme: int) -> void:
	for sx in [-8.9, 8.9]:
		_occluder(body, Vector3(sx, 3.8, 0), Vector3(0.15, 7.4, 13.6))
	_occluder(body, Vector3(0, 3.8, -6.9), Vector3(17.4, 7.4, 0.15))
	if theme == 2: # hospital ka chamakdaar farsh
		_probe(body, Vector3(0, 1.9, 0), Vector3(17.8, 3.8, 13.8))
	if theme == 5:
		var blood := Color(0.25, 0.0, 0.0)
		var dirt := Color(0.04, 0.035, 0.02)
		_decal(body, Vector3(5.8, 0.15, -3.6), 2.0, blood, Vector3.ZERO)
		_decal(body, Vector3(4.6, 0.15, -2.2), 0.9, blood, Vector3.ZERO)
		_decal(body, Vector3(6.4, 1.8, -6.74), 1.4, blood, Vector3.BACK)
		for p in [Vector3(-6, 0.15, 4.5), Vector3(-2, 0.15, 1.2), Vector3(5, 0.15, 4.5), Vector3(-5, 0.15, -5)]:
			_decal(body, p, 2.8, dirt, Vector3.ZERO)
		_decal(body, Vector3(-8.74, 1.0, 2.6), 2.5, dirt, Vector3.RIGHT)

static func hotel(body: Node3D) -> void:
	_probe(body, Vector3(0, 1.6, 0), Vector3(17.8, 3.2, 13.8))
