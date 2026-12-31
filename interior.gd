extends RefCounted
# Andar se khuli building: seedhiyan, kamre, furniture, gangster

const H := 3.2
static var mats := {}

static func _mat(key: String, col: Color, glow := false) -> StandardMaterial3D:
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.85
		if glow:
			m.emission_enabled = true
			m.emission = col
		mats[key] = m
	return mats[key]

# assets/textures/ me file ho to material par lagao
static func _skin(key: String, file: String, scale: float) -> void:
	var path := "res://assets/textures/" + file
	var m: StandardMaterial3D = mats[key]
	if m.albedo_texture == null and ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale

# khidki: chaukhat, sheesha, beech ki patti
static func _window(body: StaticBody3D, batch: Dictionary, x: float, y: float, z: float, dir: float) -> void:
	_b(body, batch, "wood", Vector3(x, y, z), Vector3(1.4, 1.3, 0.04), false)
	_b(body, batch, "glass", Vector3(x, y, z + dir * 0.03), Vector3(1.2, 1.1, 0.02), false)
	_b(body, batch, "wood", Vector3(x, y, z + dir * 0.05), Vector3(0.06, 1.1, 0.02), false)
	_b(body, batch, "wood", Vector3(x, y - 0.7, z + dir * 0.08), Vector3(1.6, 0.08, 0.18), false)

# ek box: dikhne wala hissa batch me, solid ho to collision bhi
static func _b(body: StaticBody3D, batch: Dictionary, key: String, pos: Vector3, size: Vector3, solid := true, rot := 0.0) -> void:
	var r := Basis(Vector3.BACK, rot)
	if not batch.has(key):
		batch[key] = []
	batch[key].append(Transform3D(r * Basis.from_scale(size), pos))
	if solid:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		cs.shape = s
		cs.transform = Transform3D(r, pos)
		body.add_child(cs)

const PACK := "res://assets/furniture/low_poly_furniture_pack.glb"
static var models := {}
static var pack: Node = null

# pack se ek model nikaalo: mesh, uska sudhaar (beech aur farsh par), aur size
static func _model(name: String) -> Dictionary:
	if models.has(name):
		return models[name]
	models[name] = {}
	if pack == null and ResourceLoader.exists(PACK):
		pack = (load(PACK) as PackedScene).instantiate()
	if pack == null:
		return models[name]
	var node := pack.find_child(name, true, false)
	if node == null:
		return models[name]
	var list := node.find_children("*", "MeshInstance3D", true, false)
	var mi := (node if node is MeshInstance3D else (list[0] if list.size() > 0 else null)) as MeshInstance3D
	if mi == null:
		return models[name]
	var xf := mi.transform
	var up := mi.get_parent()
	while up != null and up != pack:
		if up is Node3D:
			xf = (up as Node3D).transform * xf
		up = up.get_parent()
	var box: AABB = xf * mi.mesh.get_aabb()
	var c := box.get_center()
	xf.origin -= Vector3(c.x, box.position.y, c.z)
	models[name] = {"mesh": mi.mesh, "xf": xf, "size": box.size}
	return models[name]

static func _m(body: StaticBody3D, batch: Dictionary, name: String, mat: String, pos: Vector3, yaw: float, solid := true) -> void:
	var m := _model(name)
	if m.is_empty():
		return
	var at := Transform3D(Basis(Vector3.UP, yaw), pos)
	var key := "@" + name + "|" + mat
	if not batch.has(key):
		batch[key] = []
	batch[key].append(at * (m.xf as Transform3D))
	if solid:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = m.size
		cs.shape = s
		cs.transform = at.translated_local(Vector3(0, s.size.y * 0.5, 0))
		body.add_child(cs)

static func _room(body: StaticBody3D, batch: Dictionary, theme: int, cl: String, sx: float, cx: float, y: float, iw: float, id: float, rng: RandomNumberGenerator) -> void:
	var wx := sx * (iw - 0.45)  # bahari deewar ke paas
	var ix := sx * 0.45         # beech wali deewar ke paas
	var bz := id - 0.55         # peeche ki deewar ke paas
	if theme == 2 or theme == 4:
		_b(body, batch, "secret", Vector3(cx, y + 1.6, id - 0.03), Vector3(iw - 0.2, 3.0, 0.03), false)
	else:
		_window(body, batch, cx, y + 1.7, id - 0.02, -1.0)
		_b(body, batch, "rug" if rng.randf() < 0.5 else cl, Vector3(cx, y + 0.01, rng.randf_range(1.0, 1.6)), Vector3(rng.randf_range(1.3, 2.0), 0.02, rng.randf_range(1.1, 1.7)), false)
	var v := rng.randi() % 2
	var side := -sx * PI * 0.5  # bahari deewar se andar ki taraf muh
	if theme == 0: # ghar
		if v == 0:
			var big := rng.randf() < 0.5
			_m(body, batch, "bed_flo_double" if big else "bed_flo_single", cl, Vector3(cx if big else wx - sx * 0.1, y, id - 1.05), PI * 0.5)
			_m(body, batch, "dresser_block_base", "wood", Vector3(sx * 0.65, y, 1.0), sx * PI * 0.5)
			_m(body, batch, "lamp_desk_fermi", "lamp", Vector3(sx * 0.65, y + 1.0, 1.0), 0.0, false)
		else:
			_m(body, batch, "chair_lucy_sofa" if rng.randf() < 0.5 else "chair_jesse_sofa", cl, Vector3(cx, y, id - 0.45), PI)
			_m(body, batch, "table_coffe_bau", "wood", Vector3(cx, y, id - 1.55), 0.0)
			_m(body, batch, "chair_jesse_single", cl, Vector3(wx, y, 1.3), side)
			_m(body, batch, "shelf_iris", "wood", Vector3(sx * 0.4, y, 1.6), sx * PI * 0.5)
	elif theme == 1: # office
		_m(body, batch, "table_flo_drawer", "wood", Vector3(cx, y, id - 1.1), PI)
		_m(body, batch, "chair_vince" if v == 0 else "chair_bau", cl, Vector3(cx, y, id - 0.45), PI)
		_m(body, batch, "chair_flo", cl, Vector3(cx, y, id - 1.85), 0.0)
		_m(body, batch, "lamp_desk_fermi", "metal", Vector3(cx + 0.5, y + 0.78, id - 1.1), 0.0, false)
		_m(body, batch, "shelf_cat_tall" if v == 0 else "shelf_cat_medium", "metal", Vector3(wx + sx * 0.1, y, 1.4), side)
	elif theme == 3: # clinic
		_m(body, batch, "bed_flo_single", "white", Vector3(wx - sx * 0.1, y, id - 1.05), PI * 0.5)
		_m(body, batch, "shelf_cat_medium", "white", Vector3(wx + sx * 0.1, y, 0.8), side)
		_m(body, batch, "chair_bau", "white", Vector3(sx * 0.55, y, 1.8), sx * PI * 0.5)
		_b(body, batch, "red", Vector3(cx, y + 2.5, id - 0.07), Vector3(0.45, 0.12, 0.02), false)
		_b(body, batch, "red", Vector3(cx, y + 2.5, id - 0.07), Vector3(0.12, 0.45, 0.02), false)
	else: # godown / adda
		_m(body, batch, "shelf_cat_tall", "metal", Vector3(wx + sx * 0.1, y, 1.2), side)
		for k in rng.randi_range(1, 3):
			_m(body, batch, "barrel_yellow_closed" if rng.randf() < 0.5 else "barrel_cat_closed", "rug", Vector3(sx * 0.5, y, id - 0.45 - k * 0.0 - (k - 1) * 0.75), 0.0)
		if theme == 4:
			_m(body, batch, "table_coffee", "wood", Vector3(cx, y, 1.7), 0.0)
			_m(body, batch, "chair_jonas", cl, Vector3(cx, y, 2.55), PI)
			_m(body, batch, "chair_vince", cl, Vector3(cx - 0.85, y, 1.7), PI * 0.5)
			for k in rng.randi_range(2, 5):
				_m(body, batch, "beverage_wine", "leaf", Vector3(cx + rng.randf_range(-0.35, 0.35), y + 0.5, 1.7 + rng.randf_range(-0.35, 0.35)), 0.0, false)
			_b(body, batch, "red", Vector3(cx, y + 1.9, id - 0.07), Vector3(rng.randf_range(0.4, 1.0), 0.5, 0.02), false)
		else:
			for k in rng.randi_range(2, 4):
				var s := rng.randf_range(0.55, 0.8)
				_b(body, batch, "wood", Vector3(cx + rng.randf_range(-0.4, 0.4), y + s * 0.5, id - 0.5 - k * 0.2), Vector3(s, s, s))
	if rng.randf() < 0.3:
		_m(body, batch, "lamp_floor_studio", "metal", Vector3(wx, y, id - 2.4), side, false)
	if rng.randf() < 0.25:
		_m(body, batch, "fire_extinguishers_tall", "red", Vector3(sx * 0.3, y, 0.5), sx * PI * 0.5, false)
	# chhota saamaan: har kamre me alag
	if rng.randf() < 0.6: # gamla
		_b(body, batch, "~rug", Vector3(ix, y + 0.2, 0.0), Vector3(0.35, 0.4, 0.35), false)
		_b(body, batch, "~leaf", Vector3(ix, y + 0.65, 0.0), Vector3(0.55, 0.5, 0.55), false)
	if rng.randf() < 0.6: # tasveer
		var pz := rng.randf_range(0.8, 2.2)
		_b(body, batch, "wood", Vector3(ix - sx * 0.36, y + 1.7, pz), Vector3(0.04, 0.6, 0.85), false)
		_b(body, batch, cl, Vector3(ix - sx * 0.33, y + 1.7, pz), Vector3(0.03, 0.48, 0.72), false)
	if rng.randf() < 0.4: # pankha
		_m(body, batch, "ceiling_fan_fancy", "metal", Vector3(cx, y + 2.45, 1.4), rng.randf() * TAU, false)
	else:
		_b(body, batch, "~lamp", Vector3(cx, y + 2.9, 1.4), Vector3(0.45, 0.12, 0.45), false)

static func build(main: Node3D, body: StaticBody3D, w: float, d: float, floors: int, wall: Material, rng: RandomNumberGenerator, gang: bool) -> void:
	_mat("wood", Color(0.33, 0.19, 0.09))
	_mat("cloth", Color(0.16, 0.28, 0.42))
	_mat("white", Color(0.85, 0.85, 0.82))
	_mat("secret", Color(0.20, 0.05, 0.07))
	_mat("lamp", Color(1.0, 0.82, 0.5), true)
	_mat("red", Color(0.9, 0.05, 0.03), true)
	_mat("glass", Color(0.55, 0.72, 0.85), true)
	_mat("rug", Color(0.45, 0.12, 0.10))
	var batch := {}
	var theme := rng.randi() % 5  # 0 ghar, 1 office, 2 godown, 3 clinic, 4 adda
	var c := rng.randi() % 5
	var pl := "plaster%d" % c
	var fl := "floor%d" % c
	var cl := "cloth%d" % rng.randi_range(0, 4)
	_mat(pl, [Color(0.82,0.76,0.62), Color(0.62,0.72,0.74), Color(0.72,0.60,0.54), Color(0.86,0.86,0.82), Color(0.55,0.62,0.48)][c])
	_mat(fl, [Color(0.45,0.33,0.24), Color(0.38,0.38,0.40), Color(0.55,0.42,0.28), Color(0.62,0.64,0.62), Color(0.30,0.22,0.18)][c])
	_mat(cl, [Color(0.16,0.28,0.42), Color(0.45,0.10,0.12), Color(0.18,0.34,0.20), Color(0.55,0.38,0.12), Color(0.28,0.18,0.35)][int(cl.right(1))])
	_mat("metal", Color(0.35,0.37,0.40)).metallic = 0.8
	_mat("leaf", Color(0.12,0.36,0.10))
	_skin(pl, "wall.jpg", 0.35)
	_skin(fl, "sidewalk.jpg", 0.5)
	var hw := w * 0.5
	var hd := d * 0.5
	var iw := hw - 0.25
	var id := hd - 0.25
	var stair_z := -id + 0.7
	var hole_edge := -id + 1.4
	for f in floors:
		var y := f * H
		var mid := y + H * 0.5
		# bahari deewar + andar ka plaster
		for sx in [-1.0, 1.0]:
			_b(body, batch, "out", Vector3(sx * (hw - 0.1), mid, 0), Vector3(0.2, H, d))
			_b(body, batch, pl, Vector3(sx * (hw - 0.22), mid, 0), Vector3(0.04, H, d - 0.5), false)
		_b(body, batch, "out", Vector3(0, mid, -hd + 0.1), Vector3(w - 0.4, H, 0.2))
		_b(body, batch, pl, Vector3(0, mid, -hd + 0.22), Vector3(w - 0.5, H, 0.04), false)
		if f == 0:
			var side := hw - 0.9
			for sx in [-1.0, 1.0]:
				_b(body, batch, "out", Vector3(sx * (0.8 + side * 0.5), mid, hd - 0.1), Vector3(side, H, 0.2))
			_b(body, batch, "out", Vector3(0, 2.8, hd - 0.1), Vector3(1.6, 0.8, 0.2))
			# lobby
			_b(body, batch, "wood", Vector3(iw - 0.8, 0.55, 0.6), Vector3(0.7, 1.1, 2.0))
			_b(body, batch, "cloth", Vector3(-iw + 0.5, 0.3, 1.2), Vector3(0.8, 0.6, 2.0))
		else:
			_b(body, batch, "out", Vector3(0, mid, hd - 0.1), Vector3(w - 0.4, H, 0.2))
			_b(body, batch, pl, Vector3(0, mid, hd - 0.22), Vector3(w - 0.5, H, 0.04), false)
			# farsh (seedhi ke upar khula)
			var zf := id - hole_edge
			_b(body, batch, fl, Vector3(0, y - 0.08, hole_edge + zf * 0.5), Vector3(iw * 2.0, 0.16, zf))
			var lw := iw - 2.4
			for sx in [-1.0, 1.0]:
				_b(body, batch, fl, Vector3(sx * (2.4 + lw * 0.5), y - 0.08, stair_z), Vector3(lw, 0.16, 1.4))
			# gallery wali deewar, do darwaze
			for seg in [[-iw, -2.2], [-1.0, 1.0], [2.2, iw]]:
				_b(body, batch, pl, Vector3((seg[0] + seg[1]) * 0.5, mid - 0.1, -0.5), Vector3(seg[1] - seg[0], H - 0.2, 0.14))
			for dx in [-1.6, 1.6]:
				_b(body, batch, pl, Vector3(dx, y + 2.7, -0.5), Vector3(1.2, 0.7, 0.14))
			var zr := id + 0.5
			_b(body, batch, pl, Vector3(0, mid - 0.1, -0.5 + zr * 0.5), Vector3(0.14, H - 0.2, zr))
			# darwaze ki chaukhat
			for dx in [-2.2, -1.0, 1.0, 2.2]:
				_b(body, batch, "wood", Vector3(dx, y + 1.17, -0.5), Vector3(0.1, 2.35, 0.2), false)
			# do kamre
			for sx in [-1.0, 1.0]:
				var cx: float = sx * iw * 0.5
				_room(body, batch, theme, cl, sx, cx, y, iw, id, rng)
				if gang and main.slots.size() < 14 and rng.randf() < (0.3 if theme == 4 else 0.05) and int(body.get_meta("gang", 0)) < 1:
					body.set_meta("gang", int(body.get_meta("gang", 0)) + 1)
					var p := body.transform * Vector3(cx, y + 0.05, 1.0)
					main.slots.append({"pos": p, "role": "rusher", "node": null, "dead": false})
		# seedhi
		if f < floors - 1:
			var ang := atan2(H, 4.8)
			_b(body, batch, "wood", Vector3(0, y + H * 0.5 - 0.09, stair_z), Vector3(sqrt(4.8 * 4.8 + H * H), 0.15, 1.3), true, ang)
			for k in 12:
				_b(body, batch, fl, Vector3(-2.2 + k * 0.4, y + (k + 0.5) * H / 12.0, stair_z), Vector3(0.4, 0.06, 1.3), false)
	_b(body, batch, fl, Vector3(0, floors * H + 0.1, 0), Vector3(w, 0.2, d))
	_flush(body, batch, wall)

static func _flush(body: StaticBody3D, batch: Dictionary, wall: Material) -> void:
	var unit := BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 1
	for key in batch:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if key.begins_with("@"):
			mm.mesh = models[key.substr(1).get_slice("|", 0)].mesh
		else:
			mm.mesh = cyl if key.begins_with("~") else unit
		mm.instance_count = batch[key].size()
		for i in batch[key].size():
			mm.set_instance_transform(i, batch[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = wall if key == "out" else mats[key.get_slice("|", 1) if key.begins_with("@") else key.trim_prefix("~")]
		if key != "out":
			mi.visibility_range_end = 45.0
		body.add_child(mi)

static func _text(body: Node3D, t: String, pos: Vector3, yaw: float, size: float, far: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = Color(1.0, 0.82, 0.35)
	l.outline_size = 12
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	l.visibility_range_end = far
	body.add_child(l)

