extends Node3D
# shootSight: duniya (terrain, ped, ghar, paani), enemies, pickups sab yahin banta hai

const PlayerS = preload("res://player.gd")
const EnemyS = preload("res://enemy.gd")
const HudS = preload("res://hud.gd")
const Sfx = preload("res://sfx.gd")
const CharUtil = preload("res://char_util.gd")

const GRID := 151
const CELL := 2.0

var noise := FastNoiseLite.new()
var cover_points: Array = []
var player = null
var hud = null
var slots: Array = []
var tick := 0.0
var camps: Array = []


func _ready() -> void:
	randomize()
	noise.seed = 1337
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.011
	noise.fractal_octaves = 3

	camps = [
		{"c": Vector2(-85, -60), "units": ["soldier", "soldier", "rusher"]},
		{"c": Vector2(0, -110), "units": ["soldier", "soldier", "soldier", "heavy", "sniper"]},
		{"c": Vector2(105, 25), "units": ["soldier", "soldier", "rusher"]},
		{"c": Vector2(-95, 65), "units": ["soldier", "soldier", "sniper"]},
		{"c": Vector2(60, 85), "units": ["soldier", "soldier"]},
		{"c": Vector2(100, -100), "units": ["boss", "soldier", "soldier"]},
	]

	_setup_environment()
	_build_terrain()
	_build_water()
	_build_village()
	_build_trees()
	_build_camps()

	hud = HudS.new()
	add_child(hud)
	player = PlayerS.new()
	player.hud = hud
	player.position = Vector3(0, height_at(0, 12) + 1.5, 12)
	add_child(player)
	hud.bind(player)

	_make_slots()
	_spawn_pickups()
	hud.show_message("Pahadi qile ke Boss ko maaro!", 4.0)
	_update_info()
	Sfx.music(self, "music", -8.0)
	if CharUtil.knife_count > 0 and CharUtil.knife_count < 3:
		hud.show_message("Knife file me alag knives nahi mili (%d)" % CharUtil.knife_count, 6.0)


# ---------------- duniya ----------------

func height_at(x: float, z: float) -> float:
	var h: float = noise.get_noise_2d(x, z) * 16.0
	var d := Vector2(x, z).length()
	h = lerpf(h, 0.5, smoothstep(55.0, 25.0, d))
	h += 14.0 * exp(-pow(Vector2(x - 100.0, z + 100.0).length() / 38.0, 2.0))
	h -= 12.0 * exp(-pow(Vector2(x, z - 95.0).length() / 28.0, 2.0))
	return h


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.25, 0.5, 0.9)
	mat.sky_horizon_color = Color(0.7, 0.82, 0.95)
	mat.ground_horizon_color = Color(0.7, 0.82, 0.95)
	mat.ground_bottom_color = Color(0.35, 0.45, 0.35)
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.92)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


func _terrain_color(h: float, ny: float, x: float, z: float) -> Color:
	var v := noise.get_noise_2d(x * 3.1, z * 3.1) * 0.06
	if h < -0.8:
		return Color(0.62, 0.55, 0.38)
	if ny < 0.8:
		return Color(0.45, 0.40, 0.33)
	if h > 20.0:
		return Color(0.5, 0.5, 0.48)
	return Color(0.27 + v, 0.55 + v, 0.20)


func _build_terrain() -> void:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var off := (GRID - 1) * CELL * 0.5
	for j in GRID:
		for i in GRID:
			var x := i * CELL - off
			var z := j * CELL - off
			var h := height_at(x, z)
			verts.append(Vector3(x, h, z))
			var hx := height_at(x + 1.0, z) - height_at(x - 1.0, z)
			var hz := height_at(x, z + 1.0) - height_at(x, z - 1.0)
			var n := Vector3(-hx, 2.0, -hz).normalized()
			norms.append(n)
			cols.append(_terrain_color(h, n.y, x, z))
	for j in GRID - 1:
		for i in GRID - 1:
			var a := j * GRID + i
			var b := a + 1
			var c := a + GRID
			var d := c + 1
			idx.append(a)
			idx.append(b)
			idx.append(c)
			idx.append(b)
			idx.append(d)
			idx.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(320, 320)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position.y = -1.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.4, 0.7, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_box(pos: Vector3, size: Vector3, color: Color, rot_y: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	mi.material_override = m
	body.add_child(mi)
	add_child(body)
	return body


func _build_village() -> void:
	for k in 6:
		var ang := k * TAU / 6.0 + 0.3
		var r := 16.0 + 5.0 * (k % 2)
		var x := cos(ang) * r
		var z := sin(ang) * r
		var h := height_at(x, z)
		_add_box(Vector3(x, h + 1.6, z), Vector3(6, 3.2, 6), Color(0.62, 0.47, 0.32), ang)
		_add_box(Vector3(x, h + 3.4, z), Vector3(6.8, 0.4, 6.8), Color(0.5, 0.2, 0.15), ang)
		for c in [Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]:
			cover_points.append(Vector3(x, h, z) + (c as Vector3).rotated(Vector3.UP, ang))


func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var pts: Array = []
	var tries := 0
	while pts.size() < 330 and tries < 3000:
		tries += 1
		var x := rng.randf_range(-140.0, 140.0)
		var z := rng.randf_range(-140.0, 140.0)
		var h := height_at(x, z)
		if h < 0.2 or h > 20.0 or Vector2(x, z).length() < 30.0:
			continue
		var p := Vector3(x, h, z)
		var ok := true
		for q in pts:
			if (q as Vector3).distance_to(p) < 4.0:
				ok = false
				break
		if ok:
			pts.append(p)

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.2
	trunk.bottom_radius = 0.3
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.8
	crown.height = 4.5
	crown.radial_segments = 7
	crown.rings = 1

	var m1 := MultiMesh.new()
	m1.transform_format = MultiMesh.TRANSFORM_3D
	m1.mesh = trunk
	m1.instance_count = pts.size()
	var m2 := MultiMesh.new()
	m2.transform_format = MultiMesh.TRANSFORM_3D
	m2.mesh = crown
	m2.instance_count = pts.size()

	for i in pts.size():
		var p: Vector3 = pts[i]
		var s := rng.randf_range(0.8, 1.5)
		var bs := Basis().scaled(Vector3(s, s, s))
		m1.set_instance_transform(i, Transform3D(bs, p + Vector3(0, 1.5 * s, 0)))
		m2.set_instance_transform(i, Transform3D(bs, p + Vector3(0, 4.0 * s, 0)))
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = p + Vector3(0, 1.5 * s, 0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4 * s
		cyl.height = 3.0 * s
		cs.shape = cyl
		body.add_child(cs)
		add_child(body)
		cover_points.append(p)

	var mi1 := MultiMeshInstance3D.new()
	mi1.multimesh = m1
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.35, 0.24, 0.14)
	mi1.material_override = mt
	add_child(mi1)
	var mi2 := MultiMeshInstance3D.new()
	mi2.multimesh = m2
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.15, 0.45, 0.17)
	mi2.material_override = mc
	add_child(mi2)


func _find_land(x: float, z: float, r: float) -> Vector2:
	for t in 40:
		var a := randf() * TAU
		var rr := r * (1.0 + t * 0.1) * randf()
		var px := x + cos(a) * rr
		var pz := z + sin(a) * rr
		if height_at(px, pz) > 0.8:
			return Vector2(px, pz)
	return Vector2(x, z)


func _build_camps() -> void:
	for camp in camps:
		var c: Vector2 = camp["c"]
		for k in 5:
			var p := _find_land(c.x, c.y, 7.0)
			var h := height_at(p.x, p.y)
			_add_box(Vector3(p.x, h + 0.6, p.y), Vector3(1.4, 1.2, 1.4), Color(0.45, 0.4, 0.25), randf() * TAU)
			cover_points.append(Vector3(p.x, h, p.y))


# ---------------- enemies ----------------

func _make_slots() -> void:
	for camp in camps:
		var c: Vector2 = camp["c"]
		for role in camp["units"]:
			var p := _find_land(c.x, c.y, 9.0)
			slots.append({
				"pos": Vector3(p.x, height_at(p.x, p.y), p.y),
				"role": role,
				"node": null,
				"dead": false,
			})


func _spawn_enemy(slot: Dictionary) -> void:
	var e = EnemyS.new()
	e.role = slot["role"]
	e.player = player
	e.main = self
	e.slot = slot
	e.home = slot["pos"]
	e.position = slot["pos"] + Vector3(0, 0.6, 0)
	add_child(e)
	e.died.connect(_on_enemy_died)
	slot["node"] = e


func _on_enemy_died(slot) -> void:
	slot["dead"] = true
	slot["node"] = null
	_update_info()
	if slot["role"] == "boss":
		hud.show_message("Boss maara gaya! Tum jeet gaye!", 0.0)
		Sfx.stop_music(get_tree())
		Sfx.play2d(self, "win")
		hud.show_restart()


func _update_info() -> void:
	var left := 0
	for s in slots:
		if not s["dead"]:
			left += 1
	hud.set_info("Dushman bache: %d" % left)


func _stream_enemies() -> void:
	if not player.alive:
		return
	var pp: Vector3 = player.global_position
	for s in slots:
		if s["dead"]:
			continue
		var sp: Vector3 = s["pos"]
		var d := Vector2(pp.x - sp.x, pp.z - sp.z).length()
		var n = s["node"]
		if n == null and d < 120.0:
			_spawn_enemy(s)
		elif n != null and is_instance_valid(n) and d > 175.0 and (n as Node3D).global_position.distance_to(pp) > 175.0:
			n.queue_free()
			s["node"] = null


# ---------------- pickups ----------------

func _spawn_pickups() -> void:
	var kinds := ["health", "ammo", "grenade"]
	var colors := {"health": Color(0.2, 1.0, 0.3), "ammo": Color(1.0, 0.85, 0.2), "grenade": Color(0.9, 0.3, 0.2)}
	var made := 0
	var tries := 0
	while made < 27 and tries < 400:
		tries += 1
		var x := randf_range(-135.0, 135.0)
		var z := randf_range(-135.0, 135.0)
		var h := height_at(x, z)
		if h < 0.8:
			continue
		var kind: String = kinds[made % 3]
		var a := Area3D.new()
		a.collision_layer = 0
		a.collision_mask = 2
		a.position = Vector3(x, h + 0.7, z)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.4, 1.4, 1.4)
		cs.shape = bs
		a.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.5, 0.5)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = colors[kind]
		m.emission_enabled = true
		m.emission = colors[kind]
		m.emission_energy_multiplier = 1.5
		mi.material_override = m
		a.add_child(mi)
		a.body_entered.connect(_on_pickup.bind(a, kind))
		add_child(a)
		made += 1


func _on_pickup(body: Node, area: Area3D, kind: String) -> void:
	if body != player:
		return
	if kind == "health":
		player.heal(40.0)
		hud.show_message("+40 health", 1.2)
	elif kind == "ammo":
		player.add_ammo(30)
		hud.show_message("+30 goli", 1.2)
	else:
		player.add_grenades(2)
		hud.show_message("+2 bomb", 1.2)
	Sfx.play2d(self, "pickup")
	area.queue_free()


func _process(delta: float) -> void:
	tick += delta
	if tick >= 1.0:
		tick = 0.0
		_stream_enemies()
