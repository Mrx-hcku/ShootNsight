extends RefCounted
# HOTEL ROYAL: lobby, restaurant, 4 floor kamre, lift, seedhi

const I = preload("res://interior.gd")
const Door = preload("res://door.gd")
const Lift = preload("res://lift.gd")
const H := 3.2

static func _light(body: Node3D, pos: Vector3, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = 1.1
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 18.0
	l.distance_fade_length = 6.0
	body.add_child(l)

static func build(main: Node3D, body: StaticBody3D, wall: Material) -> void:
	I._mat("wood", Color(0.33, 0.19, 0.09))
	I._mat("white", Color(0.90, 0.89, 0.85))
	I._mat("lamp", Color(1.0, 0.82, 0.5), true)
	I._mat("glass", Color(0.55, 0.72, 0.85), true)
	I._mat("rug", Color(0.45, 0.04, 0.06))
	I._mat("leaf", Color(0.12, 0.36, 0.10))
	I._mat("cloth0", Color(0.16, 0.28, 0.42))
	I._mat("cloth1", Color(0.45, 0.10, 0.12))
	I._mat("cloth2", Color(0.18, 0.34, 0.20))
	I._mat("cloth3", Color(0.28, 0.18, 0.35))
	I._mat("cream", Color(0.90, 0.84, 0.70))
	I._mat("tile", Color(0.55, 0.75, 0.78)).roughness = 0.15
	I._mat("marble", Color(0.82, 0.80, 0.76)).roughness = 0.2
	var gold := I._mat("gold", Color(0.83, 0.64, 0.22))
	gold.metallic = 0.9
	gold.roughness = 0.3
	var b := {}
	for f in 6:
		var y := f * H
		var mid := y + H * 0.5
		for sx in [-1.0, 1.0]:
			I._b(body, b, "out", Vector3(sx * 8.9, mid, 0), Vector3(0.2, H, 14))
			I._b(body, b, "cream", Vector3(sx * 8.77, mid, 0), Vector3(0.04, H, 13.5), false)
		I._b(body, b, "out", Vector3(0, mid, -6.9), Vector3(17.6, H, 0.2))
		I._b(body, b, "cream", Vector3(0, mid, -6.77), Vector3(17.5, H, 0.04), false)
		# lift ki deewar
		for z in [-4.05, -1.95]:
			I._b(body, b, "gold", Vector3(-7.75, mid, z), Vector3(2.0, H, 0.1))
		if f == 0:
			for sx in [-1.0, 1.0]:
				I._b(body, b, "out", Vector3(sx * 5.15, mid, 6.9), Vector3(7.3, H, 0.2))
				for z in [-0.5, 3.5]:
					I._b(body, b, "~marble", Vector3(sx * 3.0, mid, z), Vector3(0.6, H, 0.6))
				I._m(body, b, "chair_lucy_sofa_long", "cloth0", Vector3(sx * 6.0, 0, 3.5), -sx * PI * 0.5)
				I._m(body, b, "table_coffee", "wood", Vector3(sx * 4.7, 0, 3.5), 0.0)
				I._b(body, b, "~leaf", Vector3(sx * 2.4, 0.6, 6.2), Vector3(0.7, 1.2, 0.7), false)
				_light(body, Vector3(sx * 4.0, 2.6, 1.0), 9.0)
			I._b(body, b, "out", Vector3(0, 2.95, 6.9), Vector3(3.0, 0.5, 0.2))
			I._b(body, b, "rug", Vector3(0, 0.06, 2.5), Vector3(2.0, 0.02, 9.0), false)
			I._b(body, b, "wood", Vector3(4.5, 0.55, -3.5), Vector3(4.0, 1.1, 0.8))
			I._b(body, b, "marble", Vector3(4.5, 1.14, -3.5), Vector3(4.3, 0.08, 1.0), false)
			I._text(body, "RECEPTION", Vector3(4.5, 2.4, -6.7), 0.0, 0.45, 30.0)
			I._text(body, "LIFT", Vector3(-6.65, 2.6, -3.0), PI * 0.5, 0.35, 20.0)
		else:
			I._b(body, b, "out", Vector3(0, mid, 6.9), Vector3(17.6, H, 0.2))
			I._b(body, b, "cream", Vector3(0, mid, 6.77), Vector3(17.5, H, 0.04), false)
			# farsh: lift aur seedhi ki jagah khuli
			I._b(body, b, "marble", Vector3(0, y - 0.08, 2.375), Vector3(17.5, 0.16, 8.75))
			I._b(body, b, "marble", Vector3(1.0, y - 0.08, -3.0), Vector3(15.5, 0.16, 2.0))
			I._b(body, b, "marble", Vector3(0, y - 0.08, -4.675), Vector3(17.5, 0.16, 1.35))
			I._b(body, b, "marble", Vector3(2.85, y - 0.08, -6.05), Vector3(11.8, 0.16, 1.4))
			I._b(body, b, "marble", Vector3(-8.3, y - 0.08, -6.05), Vector3(0.9, 0.16, 1.4))
		if f == 1:
			I._text(body, "RESTAURANT", Vector3(1.0, 2.4 + y, -6.7), 0.0, 0.5, 30.0)
			for tx in [-4.5, 0.0, 4.5]:
				for tz in [0.0, 4.0]:
					I._m(body, b, "table_coffee_large", "white", Vector3(tx, y + 0.25, tz), 0.0)
					I._b(body, b, "~gold", Vector3(tx, y + 0.13, tz), Vector3(0.3, 0.26, 0.3), false)
					for s in [-1.0, 1.0]:
						for dx in [-0.5, 0.5]:
							I._m(body, b, "chair_vince", "cloth1", Vector3(tx + dx, y, tz + s * 0.95), 0.0 if s < 0 else PI)
					I._m(body, b, "beverage_wine", "leaf", Vector3(tx, y + 0.75, tz), 0.0, false)
			I._b(body, b, "wood", Vector3(4.0, y + 0.55, -4.6), Vector3(5.0, 1.1, 0.7))
			for k in 9:
				I._m(body, b, "beverage_champagne", "gold", Vector3(2.0 + k * 0.5, y + 1.1, -4.6), 0.0, false)
			for sx in [-4.0, 4.0]:
				_light(body, Vector3(sx, y + 2.6, 1.5), 8.0)
		elif f > 1:
			I._b(body, b, "rug", Vector3(0, y + 0.035, 0), Vector3(17.0, 0.02, 1.2), false)
			for sx in [-4.4, 4.4]:
				_light(body, Vector3(sx, y + 2.8, 0.0), 7.0)
			var n := 1
			for r in [[-6.5625, 4.375, 1.0], [-2.1875, 4.375, 1.0], [2.1875, 4.375, 1.0], [6.5625, 4.375, 1.0], [0.575, 5.45, -1.0], [6.025, 5.45, -1.0]]:
				_room(body, b, y, r[0], r[1], r[2], (n + f) % 4, f * 100 + n)
				if f == 5 and n > 4:
					main.slots.append({"pos": body.transform * Vector3(r[0], y + 0.05, r[2] * 3.5), "role": "rusher", "node": null, "dead": false})
				n += 1
		if f < 5:
			I._b(body, b, "wood", Vector3(-5.45, y + H * 0.5 - 0.09, -6.05), Vector3(sqrt(4.8 * 4.8 + H * H), 0.15, 1.4), true, atan2(H, 4.8))
			for k in 12:
				I._b(body, b, "rug", Vector3(-7.65 + k * 0.4, y + (k + 0.5) * H / 12.0, -6.05), Vector3(0.4, 0.06, 1.3), false)
	I._b(body, b, "marble", Vector3(0, 6 * H + 0.1, 0), Vector3(18, 0.2, 14))
	I._text(body, "HOTEL ROYAL", Vector3(0, 3.9, 7.1), 0.0, 1.3, 120.0)
	I._text(body, "5 STAR", Vector3(0, 2.95, 7.1), 0.0, 0.42, 60.0)
	I._flush(body, b, wall)
	# lift
	var lift := Lift.new()
	lift.sync_to_physics = false
	lift.position = Vector3(-7.75, -0.02, -3.0)
	lift.base = -0.02
	var size := Vector3(1.9, 0.12, 1.95)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	lift.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = gold
	mi.mesh = bm
	lift.add_child(mi)
	body.add_child(lift)

# s = 1 aage wali taraf, -1 peeche wali; kind 0 deluxe, 1 twin, 2 suite, 3 business
static func _room(body: StaticBody3D, b: Dictionary, y: float, cx: float, w: float, s: float, kind: int, num: int) -> void:
	var mid := y + H * 0.5 - 0.08
	var side := (w - 1.2) * 0.5
	var cl := "cloth%d" % kind
	for e in [-1.0, 1.0]:
		I._b(body, b, "cream", Vector3(cx + e * (0.6 + side * 0.5), mid, s), Vector3(side, H - 0.16, 0.14))
		I._b(body, b, "gold", Vector3(cx + e * 0.65, y + 1.18, s), Vector3(0.1, 2.35, 0.2), false)
	I._b(body, b, "cream", Vector3(cx, y + 2.7, s), Vector3(1.2, 0.75, 0.14))
	I._b(body, b, "cream", Vector3(cx - w * 0.5, mid, s * 3.9), Vector3(0.14, H - 0.16, 5.8))
	Door.make(body, Vector3(cx, y, s), 1.2, "room_door.glb", 1.7 * -s)
	I._text(body, str(num), Vector3(cx + 1.05, y + 1.75, s * 0.9), PI if s > 0 else 0.0, 0.28, 20.0)
	I._window(body, b, cx, y + 1.7, s * 6.73, -s)
	# bathroom: darwaze ke baayen kone me
	var left := cx - w * 0.5
	var bw := w * 0.5 - 0.65
	var bx := left + bw * 0.5
	I._b(body, b, "tile", Vector3(cx - 0.65, mid, s * 1.95), Vector3(0.1, H - 0.16, 1.9))
	var jamb := (bw - 0.9) * 0.5
	for e in [-1.0, 1.0]:
		I._b(body, b, "tile", Vector3(bx + e * (0.45 + jamb * 0.5), mid, s * 2.9), Vector3(jamb, H - 0.16, 0.1))
	I._b(body, b, "tile", Vector3(bx, y + 2.65, s * 2.9), Vector3(0.9, 0.75, 0.1))
	Door.make(body, Vector3(bx, y, s * 2.9), 0.9, "bathroom_door.glb", -1.7 * -s)
	I._b(body, b, "tile", Vector3(bx, y + 0.04, s * 1.95), Vector3(bw, 0.02, 1.85), false)
	I._b(body, b, "~white", Vector3(left + 0.35, y + 0.22, s * 1.5), Vector3(0.45, 0.44, 0.5))
	I._b(body, b, "white", Vector3(left + 0.14, y + 0.65, s * 1.5), Vector3(0.14, 0.45, 0.45), false)
	I._b(body, b, "white", Vector3(left + 0.25, y + 0.85, s * 2.35), Vector3(0.35, 0.15, 0.55))
	I._b(body, b, "glass", Vector3(left + 0.09, y + 1.5, s * 2.35), Vector3(0.03, 0.7, 0.5), false)
	I._b(body, b, cl, Vector3(cx + 0.2, y + 0.035, s * 4.2), Vector3(2.4, 0.02, 2.4), false)
	I._b(body, b, "~lamp", Vector3(cx, y + 2.95, s * 3.8), Vector3(0.6, 0.12, 0.6), false)
	var yaw := PI * 0.5 * s
	var far := s * 5.65
	if kind == 1:
		for e in [-1.0, 1.0]:
			I._m(body, b, "bed_flo_single", cl, Vector3(cx + e * 0.85, y, far), yaw)
	else:
		I._m(body, b, "bed_flo_double", "rug" if kind == 2 else "white", Vector3(cx - 0.8, y, far), yaw)
		I._m(body, b, "dresser_block_base", "wood", Vector3(cx + 1.3, y, s * 6.4), 0.0)
		I._m(body, b, "lamp_desk_fermi", "lamp", Vector3(cx + 1.3, y + 1.0, s * 6.4), 0.0, false)
	var px := cx + w * 0.5 - 0.6
	if kind == 2:
		I._m(body, b, "chair_lucy_sofa", cl, Vector3(px, y, s * 3.2), -PI * 0.5)
		I._m(body, b, "table_coffee_small", "gold", Vector3(px - 0.95, y, s * 3.2), 0.0)
	elif kind == 3:
		I._m(body, b, "table_flo_drawer", "wood", Vector3(px + 0.15, y, s * 3.3), -PI * 0.5)
		I._m(body, b, "chair_bau", cl, Vector3(px - 0.55, y, s * 3.3), PI * 0.5)
	else:
		I._m(body, b, "chair_jesse_single", cl, Vector3(px, y, s * 3.2), -PI * 0.5)
