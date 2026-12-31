extends RefCounted
# gang adda ki detail: gandi deewarein, jaali, latakte lamp, pooch-taachh kamra

const I = preload("res://interior.gd")

# code se bani gandagi: daag wala rang + ubhaar (koi image file nahi)
static func grime(key: String, dark: Color, light: Color, scale: float) -> void:
	var m := I._mat(key, Color.WHITE)
	if m.albedo_texture != null:
		return
	var n := FastNoiseLite.new()
	n.frequency = 0.012
	n.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.set_color(0, dark)
	ramp.set_color(1, light)
	ramp.add_point(0.55, dark.lerp(light, 0.75))
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.color_ramp = ramp
	var bump := NoiseTexture2D.new()
	bump.width = 256
	bump.height = 256
	bump.seamless = true
	bump.as_normal_map = true
	bump.noise = n
	m.albedo_color = Color.WHITE
	m.albedo_texture = t
	m.normal_enabled = true
	m.normal_texture = bump
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.95

static func _bulb(body: Node3D, b: Dictionary, p: Vector3, col: Color, reach: float, shadow := false) -> void:
	I._b(body, b, "black", p + Vector3(0, 0.55, 0), Vector3(0.025, 0.9, 0.025), false)
	I._b(body, b, "~black", p + Vector3(0, 0.12, 0), Vector3(0.55, 0.18, 0.55), false)
	I._b(body, b, "lamp", p, Vector3(0.14, 0.1, 0.14), false)
	var l := OmniLight3D.new()
	l.position = p - Vector3(0, 0.15, 0)
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 18.0
	l.shadow_enabled = shadow
	l.distance_fade_shadow = 12.0
	body.add_child(l)

static func decorate(body: StaticBody3D, b: Dictionary, y: float, rng: RandomNumberGenerator) -> void:
	I._mat("black", Color(0.05, 0.05, 0.05))
	I._mat("paper", Color(0.72, 0.68, 0.52))
	I._mat("sack", Color(0.45, 0.36, 0.20))
	I._mat("rust", Color(0.32, 0.14, 0.07))
	I._mat("blood", Color(0.22, 0.01, 0.01))
	I._mat("red", Color(0.9, 0.05, 0.03), true)
	I._mat("screen", Color(0.35, 0.65, 0.75), true)
	# meeting table: naksha, kaagaz, laptop
	I._b(body, b, "paper", Vector3(-3.7, y + 0.53, 3.0), Vector3(1.4, 0.01, 0.8), false)
	for k in 8:
		I._b(body, b, "paper", Vector3(rng.randf_range(-4.8, -2.6), y + 0.54, rng.randf_range(2.6, 3.4)), Vector3(0.22, 0.01, 0.3), false)
	I._b(body, b, "screen", Vector3(-4.4, y + 0.72, 2.8), Vector3(0.45, 0.3, 0.04), false)
	_bulb(body, b, Vector3(-3.7, y + 2.5, 3.0), Color(1.0, 0.75, 0.4), 8.0, true)
	# jaali wala hathiyar store
	for k in 26:
		var x := -8.7 + k * 0.24
		if x < -6.4 or x > -5.0:
			I._b(body, b, "black", Vector3(x, y + 1.35, -2.0), Vector3(0.025, 2.7, 0.025), false)
	for h in [0.1, 0.9, 1.8, 2.7]:
		I._b(body, b, "black", Vector3(-7.6, y + h, -2.0), Vector3(2.3, 0.05, 0.05), false)
		I._b(body, b, "black", Vector3(-3.8, y + h, -2.0), Vector3(2.5, 0.05, 0.05), false)
	for side in [[-7.6, 2.3], [-3.8, 2.5]]: # jaali thos hai
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(side[1], 2.7, 0.08)
		cs.shape = sh
		cs.position = Vector3(side[0], y + 1.35, -2.0)
		body.add_child(cs)
	_bulb(body, b, Vector3(-5.6, y + 2.5, -4.2), Color(0.95, 0.85, 0.6), 6.0)
	# pooch-taachh kamra: zanjeer, daag, takhte wala darwaza
	for k in 14:
		I._b(body, b, "rust", Vector3(4.2 + k * 0.24, y + 3.0 - sin(k / 13.0 * PI) * 0.6, -6.6), Vector3(0.16, 0.07, 0.05), false, (k % 2) * 0.8)
	for k in 9:
		I._b(body, b, "blood", Vector3(rng.randf_range(4.5, 7.2), y + 0.012 + k * 0.001, rng.randf_range(-5.0, -3.0)), Vector3(rng.randf_range(0.15, 0.7), 0.01, rng.randf_range(0.1, 0.5)), false)
	I._b(body, b, "rust", Vector3(7.3, y + 1.15, -6.72), Vector3(1.3, 2.3, 0.08), false)
	for h in [0.8, 1.4]:
		I._b(body, b, "wood", Vector3(7.3, y + h, -6.66), Vector3(1.7, 0.16, 0.05), false, 0.15 - h * 0.2)
	_bulb(body, b, Vector3(5.8, y + 2.2, -4.0), Color(1.0, 0.85, 0.55), 5.0, true)
	# salakhon wali khidkiyan, notice board, pipe, taar
	for wz in [1.8, 4.6]:
		I._b(body, b, "glass", Vector3(-8.73, y + 1.9, wz), Vector3(0.03, 1.4, 1.5), false)
		for k in 7:
			I._b(body, b, "black", Vector3(-8.68, y + 1.9, wz - 0.72 + k * 0.24), Vector3(0.05, 1.5, 0.04), false)
	I._b(body, b, "wood", Vector3(8.72, y + 1.8, 3.0), Vector3(0.05, 1.3, 2.2), false)
	for k in 10:
		I._b(body, b, "paper", Vector3(8.68, y + 1.8 + rng.randf_range(-0.45, 0.45), 3.0 + rng.randf_range(-0.9, 0.9)), Vector3(0.02, 0.35, 0.27), false)
	for h in [3.3, 3.5]:
		I._b(body, b, "rust", Vector3(0, y + h, 0.14), Vector3(17.4, 0.07, 0.07), false)
	I._b(body, b, "red", Vector3(-8.65, y + 2.9, 3.2), Vector3(0.15, 0.2, 0.15), false)
	# boriyan, vending machine, kachra
	for k in 7:
		I._b(body, b, "sack", Vector3(7.6 - (k % 4) * 0.2, y + 0.15 + int(k / 4) * 0.28, 5.6 - (k % 4) * 0.55), Vector3(0.9, 0.28, 0.52))
	I._b(body, b, "black", Vector3(-8.3, y + 1.0, 0.7), Vector3(0.8, 2.0, 1.0))
	I._b(body, b, "screen", Vector3(-7.88, y + 1.2, 0.6), Vector3(0.02, 1.2, 0.6), false)
	for k in 45:
		I._b(body, b, "paper" if k % 3 == 0 else "black", Vector3(rng.randf_range(-8.4, 8.4), y + 0.015, rng.randf_range(0.4, 6.4)), Vector3(rng.randf_range(0.05, 0.2), 0.012, rng.randf_range(0.04, 0.16)), false)
	for g in [["D-GANG", Vector3(-8.7, 2.4, 0.2), PI * 0.5], ["KHATRA", Vector3(4.0, 2.0, -0.1), PI]]:
		I._text(body, g[0], g[1] + Vector3(0, y, 0), g[2], 0.5, 25.0)

static func _spray(body: Node3D, t: String, p: Vector3, yaw: float, size: float, col: Color, tilt: float) -> void:
	I._text(body, t, p, yaw, size, 30.0)
	var l := body.get_child(body.get_child_count() - 1) as Label3D
	l.modulate = col
	l.outline_modulate = col.darkened(0.7)
	l.rotation.z = tilt
	l.shaded = true

# sirf neeche ki floor: tasveer jaisa layout aur toot-phoot
static func extra(body: StaticBody3D, b: Dictionary, y: float, rng: RandomNumberGenerator, wall: String) -> void:
	I._mat("brick", Color(0.36, 0.15, 0.09))
	I._mat("army", Color(0.20, 0.23, 0.11))
	I._mat("leaf", Color(0.10, 0.25, 0.12))
	# aage daayen: entry office, beech me chauda darwaza
	for seg in [[0.08, 2.0], [4.6, 6.75]]:
		I._b(body, b, wall, Vector3(2.6, y + 1.75, (seg[0] + seg[1]) * 0.5), Vector3(0.2, 3.5, seg[1] - seg[0]))
	I._b(body, b, wall, Vector3(2.6, y + 3.1, 3.3), Vector3(0.2, 0.8, 2.6))
	I._b(body, b, "wood", Vector3(5.6, y + 0.45, 2.2), Vector3(2.2, 0.9, 0.9))
	for k in 3:
		I._b(body, b, "black", Vector3(4.9 + k * 0.7, y + 1.2, 2.3), Vector3(0.6, 0.42, 0.06), false)
		I._b(body, b, "screen", Vector3(4.9 + k * 0.7, y + 1.2, 2.26), Vector3(0.52, 0.34, 0.02), false)
	# tooti deewar: plaster udh kar eent, aur daraarein
	for spot in [Vector3(-8.72, 2.6, 5.8), Vector3(-5.0, 2.4, -6.72), Vector3(8.72, 1.0, -4.5), Vector3(2.48, 1.2, 5.8), Vector3(-7.6, 1.0, 6.72)]:
		var side := absf(spot.x) > 8.0 or absf(spot.x - 2.48) < 0.1
		for row in 6:
			for k in rng.randi_range(1, 5):
				var off := k * 0.27 + (row % 2) * 0.13 - 0.6
				var at: Vector3 = spot + Vector3(0.0 if side else off, y - row * 0.13, off if side else 0.0)
				I._b(body, b, "brick", at, Vector3(0.04, 0.11, 0.25) if side else Vector3(0.25, 0.11, 0.04), false)
	for start in [Vector2(-7.0, 3.4), Vector2(-3.4, 3.0), Vector2(3.6, 3.2), Vector2(6.8, 2.8)]:
		var p: Vector2 = start
		for k in 9:
			var a := rng.randf_range(-1.3, 0.2)
			I._b(body, b, "black", Vector3(p.x, y + p.y, -6.73), Vector3(0.26, 0.018, 0.01), false, a)
			p += Vector2(cos(a), sin(a)) * 0.23
	# malba
	for c in [Vector2(-8.2, 5.9), Vector2(8.2, -5.8), Vector2(2.3, 6.2)]:
		for k in 18:
			var s := rng.randf_range(0.06, 0.24)
			I._b(body, b, "brick" if k % 3 == 0 else wall, Vector3(c.x + rng.randf_range(-0.5, 0.5), y + s * 0.3, c.y + rng.randf_range(-0.5, 0.5)), Vector3(s, s * 0.6, s), false, rng.randf_range(-0.6, 0.6))
	# graffiti
	_spray(body, "DHOKA = MAUT", Vector3(-8.7, y + 2.3, 3.2), PI * 0.5, 0.42, Color(0.75, 0.08, 0.05), 0.08)
	_spray(body, "RAJA BHAI", Vector3(-4.5, y + 2.2, -0.1), PI, 0.55, Color(0.9, 0.75, 0.1), -0.12)
	_spray(body, "D-13", Vector3(8.7, y + 2.4, -2.0), -PI * 0.5, 0.8, Color(0.7, 0.2, 0.6), 0.18)
	_spray(body, "BHAAG JAO", Vector3(5.4, y + 2.5, -6.72), 0.0, 0.34, Color(0.6, 0.02, 0.02), -0.05)
	# meeting table aur kone ka baareek saamaan
	for k in 14:
		var p := Vector3(rng.randf_range(-4.9, -2.5), y + 0.6, rng.randf_range(2.65, 3.35))
		I._b(body, b, "~leaf" if k < 6 else "~rust", p, Vector3(0.09, 0.2, 0.09) if k < 6 else Vector3(0.14, 0.04, 0.14), false)
	I._b(body, b, "army", Vector3(-3.0, y + 0.66, 3.0), Vector3(0.7, 0.28, 0.35), false)
	for k in 12: # peti
		var at := Vector3(-8.2 + (k % 3) * 0.75, y + 0.18 + int(k / 6) * 0.34, -2.8 - int((k % 6) / 3) * 0.6)
		I._b(body, b, "army", at, Vector3(0.68, 0.32, 0.48))
		I._b(body, b, "black", at + Vector3(0, 0, 0.245), Vector3(0.1, 0.2, 0.01), false)
	for k in 12: # radiator
		I._b(body, b, "black", Vector3(-8.64, y + 0.6, 1.3 + k * 0.09), Vector3(0.12, 0.7, 0.05), false)
