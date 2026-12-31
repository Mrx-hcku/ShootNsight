extends RefCounted
# bade themed building: 18 x 14, 2 floor. Aage bada hall, peeche 2 kamre + seedhi

const I = preload("res://interior.gd")
const Adda = preload("res://adda.gd")
const H := 3.8
# 0 ghar, 1 office, 2 hospital, 3 thana, 4 godown, 5 gang adda
const WALL := [Color(0.85,0.79,0.64), Color(0.76,0.75,0.70), Color(0.78,0.86,0.82), Color(0.80,0.72,0.48), Color(0.45,0.47,0.48), Color(0.36,0.37,0.33)]
const FLOOR := [Color(0.66,0.50,0.30), Color(0.22,0.27,0.33), Color(0.55,0.66,0.68), Color(0.48,0.42,0.34), Color(0.33,0.32,0.30), Color(0.20,0.19,0.18)]
# [model, x, z, yaw (quarter turn)]
const HALL := [
	[["chair_lucy_sofa",-4,1.4,0],["chair_jesse_single",-6,3,1],["chair_jesse_single",-2,3,3],["table_coffe_bau",-4,3,0],["shelf_iris",-8.4,4,1],["table_coffee_large",5,3.5,0],["chair_vince",4,3.5,1],["chair_vince",6,3.5,3]],
	[["table_flo_drawer",-5,2,0],["chair_vince",-5,1.2,0],["table_flo_drawer",-2,2,0],["chair_vince",-2,1.2,0],["table_flo_drawer",2,2,0],["chair_bau",2,1.2,0],["table_flo_drawer",5,2,0],["chair_bau",5,1.2,0],["shelf_cat_tall",-8.4,4,1],["shelf_cat_tall",8.4,4,3]],
	[["bed_flo_single",3,2,1],["bed_flo_single",5.2,2,1],["bed_flo_single",7.4,2,1],["table_flo_drawer",-5,3,0],["chair_vince",-5,2.2,0],["chair_bau",-8.3,4,1],["chair_bau",-8.3,5.2,1]],
	[["table_flo_drawer",-5,2.5,0],["table_flo_drawer",-3.4,2.5,0],["chair_vince",-4.2,1.6,0],["chair_bau",4,3,3],["chair_bau",4,4.2,3],["shelf_cat_tall",-8.4,3,1]],
	[["shelf_cat_tall",-7,1.5,0],["shelf_cat_tall",-5.5,1.5,0],["shelf_cat_tall",-4,1.5,0],["shelf_cat_tall",4,1.5,0],["shelf_cat_tall",5.5,1.5,0],["shelf_cat_tall",7,1.5,0],["barrel_cat_closed",-8,5,0],["barrel_yellow_closed",-7,5.4,0],["barrel_cat_closed",8,5,0]],
	[["table_coffee_large",-4.3,3,0],["table_coffee_large",-3.1,3,0],["chair_jonas",-4.3,1.8,0],["chair_vince",-3.1,1.8,0],["chair_jonas",-4.3,4.2,2],["chair_vince",-3.1,4.2,2],["chair_bau",-5.6,3,1],["chair_flo",-1.8,3,3],["chair_bau",5.6,1.1,0],["barrel_cat_closed",-8,5,0],["shelf_cat_tall",-8.4,4.2,1]]]
const LEFT := [
	[["bed_flo_double",-7,-4,0],["dresser_block_base",-4,-6.4,0]],
	[["table_coffee_large",-5.8,-4,0],["chair_bau",-7,-4,1],["chair_bau",-4.6,-4,3],["chair_bau",-5.8,-5.2,0],["chair_bau",-5.8,-2.8,2]],
	[["shelf_cat_tall",-7.5,-6.4,0],["shelf_cat_tall",-5.8,-6.4,0],["shelf_cat_medium",-8.4,-3,1]],
	[["shelf_cat_tall",-7.5,-6.4,0],["shelf_cat_tall",-5.8,-6.4,0],["table_flo_drawer",-6,-3,0]],
	[["barrel_cat_closed",-8,-6,0],["barrel_cat_closed",-7,-6,0],["barrel_yellow_closed",-8,-5,0]],
	[["shelf_cat_tall",-7.5,-6.4,0],["shelf_cat_tall",-5.8,-6.4,0],["table_flo_drawer",-6,-3,0]]]
const RIGHT := [
	[["table_coffee_large",5.8,-3.5,0],["chair_vince",4.8,-3.5,1],["chair_vince",6.8,-3.5,3],["shelf_cat_medium",7.8,-6.4,0]],
	[["table_flo_drawer",5.8,-4.5,0],["chair_vince",5.8,-5.4,0],["chair_bau",5.8,-3,2],["chair_jesse_sofa",8,-2.5,3]],
	[["bed_flo_single",5.8,-4,1],["shelf_cat_medium",8.4,-2.5,3],["chair_bau",4,-6,0]],
	[["table_flo_drawer",5.8,-4.5,0],["chair_vince",5.8,-5.4,0],["chair_bau",5.8,-3,2],["shelf_iris",8.4,-4,3]],
	[["table_flo_drawer",6,-4.5,0],["chair_vince",6,-5.4,0],["shelf_cat_medium",8.4,-3,3]],
	[["chair_jonas",5.8,-4,0],["barrel_cat_closed",8,-6,0]]]

static func _items(body: StaticBody3D, b: Dictionary, list: Array, y: float) -> void:
	for it in list:
		var m: String = it[0]
		var mat := "wood"
		if m.begins_with("chair") or m.begins_with("bed"):
			mat = "cloth0"
		elif m.begins_with("shelf") or m.begins_with("barrel"):
			mat = "metal"
		I._m(body, b, m, mat, Vector3(it[1], y, it[2]), it[3] * PI * 0.5)

static func build(main: Node3D, body: StaticBody3D, wall: Material, theme: int) -> void:
	var w := "w%d" % theme
	var fl := "f%d" % theme
	I._mat(w, WALL[theme])
	I._mat(fl, FLOOR[theme])
	I._mat("wood", Color(0.33, 0.19, 0.09))
	I._mat("cloth0", Color(0.30, 0.18, 0.11))
	I._mat("metal", Color(0.30, 0.33, 0.34))
	I._mat("glass", Color(0.55, 0.72, 0.85), true)
	I._mat("lamp", Color(1.0, 0.9, 0.7), true)
	I._mat("rug", Color(0.45, 0.08, 0.08))
	I._mat("white", Color(0.88, 0.88, 0.84))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(body.position.x * 13.0 + body.position.z)
	if theme == 5:
		Adda.grime(w, Color(0.10, 0.11, 0.08), Color(0.48, 0.47, 0.38), 0.3)
		Adda.grime(fl, Color(0.07, 0.07, 0.06), Color(0.32, 0.30, 0.26), 0.25)
	I._text(body, ["GHAR", "OFFICE", "HOSPITAL", "THANA", "GODOWN", "ADDA"][theme], Vector3(0, 3.4, 7.05), 0.0, 0.6, 70.0)
	var b := {}
	for f in 2:
		var y := f * H
		var mid := y + H * 0.5
		for sx in [-1.0, 1.0]:
			I._b(body, b, "out", Vector3(sx * 8.9, mid, 0), Vector3(0.2, H, 14))
			I._b(body, b, w, Vector3(sx * 8.77, mid, 0), Vector3(0.04, H, 13.5), false)
		I._b(body, b, "out", Vector3(0, mid, -6.9), Vector3(17.6, H, 0.2))
		I._b(body, b, w, Vector3(0, mid, -6.77), Vector3(17.5, H, 0.04), false)
		if f == 0:
			for sx in [-1.0, 1.0]:
				I._b(body, b, "out", Vector3(sx * 5.25, mid, 6.9), Vector3(7.1, H, 0.2))
				I._b(body, b, w, Vector3(sx * 5.25, mid, 6.77), Vector3(7.0, H, 0.04), false)
			I._b(body, b, "out", Vector3(0, 3.4, 6.9), Vector3(3.4, 0.8, 0.2))
			I._b(body, b, fl, Vector3(0, 0.05, 0), Vector3(17.5, 0.06, 13.5), false)
		else:
			I._b(body, b, "out", Vector3(0, mid, 6.9), Vector3(17.6, H, 0.2))
			I._b(body, b, w, Vector3(0, mid, 6.77), Vector3(17.5, H, 0.04), false)
			# farsh, seedhi ke upar khula
			I._b(body, b, fl, Vector3(0, y - 0.08, 3.375), Vector3(17.5, 0.16, 6.75))
			I._b(body, b, fl, Vector3(-5.6, y - 0.08, -3.375), Vector3(6.3, 0.16, 6.75))
			I._b(body, b, fl, Vector3(4.35, y - 0.08, -3.375), Vector3(8.8, 0.16, 6.75))
			I._b(body, b, fl, Vector3(-1.25, y - 0.08, -5.95), Vector3(2.4, 0.16, 1.6))
			for sx in [-6.0, -2.0, 2.0, 6.0]:
				I._window(body, b, sx, y + 2.0, 6.73, -1.0)
		# peeche ke kamron ki deewar, 2.6 m chaude darwaze
		for sx in [-1.0, 1.0]:
			for seg in [[2.5, 4.2], [6.8, 8.75]]:
				I._b(body, b, w, Vector3(sx * (seg[0] + seg[1]) * 0.5, mid - 0.1, 0), Vector3(seg[1] - seg[0], H - 0.2, 0.16))
			I._b(body, b, w, Vector3(sx * 5.5, y + 3.25, 0), Vector3(2.6, 0.9, 0.16))
			I._b(body, b, w, Vector3(sx * 2.5, mid - 0.1, -3.4), Vector3(0.16, H - 0.2, 6.8))
			I._b(body, b, "lamp", Vector3(sx * 5.0, y + H - 0.25, 3.0), Vector3(1.6, 0.08, 0.3), false)
			var l := OmniLight3D.new()
			l.position = Vector3(sx * 4.5, y + 3.0, 0.8)
			l.omni_range = 10.0
			l.light_color = Color(1.0, 0.9, 0.75)
			l.distance_fade_enabled = true
			l.distance_fade_begin = 20.0
			if theme != 5:
				body.add_child(l)
			else:
				l.free()
		_items(body, b, HALL[theme], y + 0.08)
		_items(body, b, LEFT[theme], y + 0.08)
		_items(body, b, RIGHT[theme], y + 0.08)
		if theme == 5:
			Adda.decorate(body, b, y + 0.08, rng)
			if f == 0:
				Adda.extra(body, b, y + 0.08, rng, w)
		if theme == 0:
			I._b(body, b, "rug", Vector3(-4.0, y + 0.11, 3.0), Vector3(5.0, 0.02, 3.6), false)
		if theme == 3: # lockup: salakhen
			for k in 22:
				var bx := 2.7 + k * 0.28
				if k < 8 or k > 12:
					I._b(body, b, "metal", Vector3(bx, y + 1.3, 5.0), Vector3(0.07, 2.6, 0.07))
			I._b(body, b, "metal", Vector3(5.7, y + 2.6, 5.0), Vector3(6.1, 0.1, 0.1), false)
		if theme == 4 or theme == 5: # dabbe
			for p in [Vector2(-3, 5.6), Vector2(3.5, 5.4), Vector2(7.8, 3.5), Vector2(-7.8, -1.2)]:
				I._b(body, b, "wood", Vector3(p.x, y + 0.5, p.y), Vector3(1.0, 1.0, 1.0))
		if (theme == 4 or theme == 5) and main.slots.size() < 16:
			main.slots.append({"pos": body.transform * Vector3(4.0, y + 0.1, -2.5), "role": "rusher", "node": null, "dead": false})
	# chaudi seedhi (aage se peeche upar)
	var len_ := sqrt(5.0 * 5.0 + H * H)
	var ang := atan2(H, 5.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.2, 0.15, len_)
	cs.shape = sh
	cs.transform = Transform3D(Basis(Vector3.RIGHT, ang), Vector3(-1.25, H * 0.5 - 0.09, -2.65))
	body.add_child(cs)
	for k in 16:
		I._b(body, b, "wood", Vector3(-1.25, (k + 0.5) * H / 16.0 - 0.05, -0.15 - (k + 0.5) * 5.0 / 16.0), Vector3(2.2, 0.12, 0.34), false)
	I._b(body, b, "out", Vector3(0, 2 * H + 0.1, 0), Vector3(18, 0.2, 14))
	I._flush(body, b, wall)
