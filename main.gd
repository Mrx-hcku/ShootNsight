extends Node3D
# shootSight: duniya (terrain, ped, ghar, paani, pahad), enemies, pickups sab yahin banta hai

const PlayerS = preload("res://player.gd")
const EnemyS = preload("res://enemy.gd")
const HudS = preload("res://hud.gd")
const Sfx = preload("res://sfx.gd")
const CharUtil = preload("res://char_util.gd")
const Settings = preload("res://settings.gd")
const City = preload("res://city.gd")

const GRID := 151
const CELL := 2.0

const TERRAIN_SHADER := """
shader_type spatial;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = texture(detail, wpos.xz * 0.012).r;
	float b = texture(detail, wpos.xz * 0.09).r;
	float c = texture(detail, wpos.xz * 0.5).r;
	float d = texture(detail, wpos.xz * 2.5).r;
	float shade = 0.55 + 0.6 * a + 0.35 * (b - 0.5) + 0.22 * (c - 0.5) + 0.12 * (d - 0.5);
	vec3 col = COLOR.rgb * shade;
	col = mix(col, col * vec3(1.15, 1.05, 0.8), smoothstep(0.55, 0.8, b));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""

const WATER_SHADER := """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 uv = UV * 150.0;
	float n1 = texture(noise_tex, uv * 0.35 + vec2(TIME * 0.015, TIME * 0.01)).r;
	float n2 = texture(noise_tex, uv * 0.9 - vec2(TIME * 0.02, TIME * 0.025)).r;
	float w = (n1 + n2) * 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 deep = vec3(0.03, 0.18, 0.34);
	vec3 shallow = vec3(0.10, 0.42, 0.52);
	ALBEDO = mix(deep, shallow, w);
	ALPHA = clamp(mix(0.72, 0.95, fres), 0.0, 1.0);
	ROUGHNESS = 0.06;
	METALLIC = 0.15;
	SPECULAR = 0.9;
}
"""

var noise := FastNoiseLite.new()
var detail_tex: ImageTexture
var cover_points: Array = []
var player = null
var hud = null
var slots: Array = []
var tick := 0.0
var camps: Array = []
var sun: DirectionalLight3D = null
var env: Environment = null
var grass_mi: MultiMeshInstance3D = null
var grass_total := 0
var dust: GPUParticles3D = null
var fps_t := 0.0
var fps_n := 0
var auto_wait := 6.0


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
	_make_detail_texture()
	_build_terrain()
	_build_water()
	_build_far_world()
	City.build(self)
	_build_trees()
	_build_rocks_bushes()
	_build_grass()
	_build_camps()
	_build_tentacle()

	hud = HudS.new()
	add_child(hud)
	player = PlayerS.new()
	player.hud = hud
	player.position = Vector3(0, height_at(0, 12) + 1.5, 12)
	add_child(player)
	hud.bind(player)
	_add_dust(player)

	_make_slots()
	_spawn_pickups()
	hud.show_message("Pahadi qile ke Boss ko maaro!", 4.0)
	_update_info()
	Sfx.music(self, "music", -8.0)
	Settings.load_settings()
	Settings.apply(self)
	if Settings.first_run:
		hud.open_settings(true)
	if CharUtil.knife_count > 0 and CharUtil.knife_count < 3:
		hud.show_message("Knife file me alag knives nahi mili (%d)" % CharUtil.knife_count, 6.0)


# ---------------- duniya ----------------

func height_at(x: float, z: float) -> float:
	var h: float = noise.get_noise_2d(x, z) * 16.0
	var d := Vector2(x, z).length()
	h = lerpf(h, 0.5, smoothstep(55.0, 25.0, d))
	h += 14.0 * exp(-pow(Vector2(x - 100.0, z + 100.0).length() / 38.0, 2.0))
	h -= 12.0 * exp(-pow(Vector2(x, z - 95.0).length() / 28.0, 2.0))
	# kinaron par zameen paani me utarti hai (tapu jaisa)
	var edge := smoothstep(115.0, 150.0, maxf(absf(x), absf(z)))
	h = lerpf(h, -2.8, edge)
	# city ke neeche zameen bilkul sapaat
	h = lerpf(h, 0.5, smoothstep(78.0, 66.0, maxf(absf(x), absf(z))))
	return h


func _setup_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.10, 0.34, 0.72)
	mat.sky_horizon_color = Color(0.58, 0.80, 0.90)
	mat.sky_curve = 0.14
	mat.ground_horizon_color = Color(0.58, 0.80, 0.90)
	mat.ground_bottom_color = Color(0.45, 0.36, 0.28)
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# door ke pahad neeli dhund me ghul jaate hain (depth ka asli raaz)
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.78, 0.88)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -40, 0)
	sun.light_color = Color(1.0, 0.85, 0.62)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)


func _make_detail_texture() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.03
	n.fractal_octaves = 4
	n.seed = 7
	var img := n.get_seamless_image(256, 256, false, false, 0.1, true)
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	detail_tex = ImageTexture.create_from_image(img)


func _terrain_color(h: float, ny: float, x: float, z: float) -> Color:
	var v := noise.get_noise_2d(x * 2.3, z * 2.3)
	var patch := noise.get_noise_2d(x * 0.7 + 50.0, z * 0.7)
	if h < -0.9:
		return Color(0.62, 0.52, 0.40)
	if h < 0.3:
		return Color(0.52, 0.40, 0.28).lerp(Color(0.62, 0.52, 0.40), clampf((0.3 - h) / 1.2, 0.0, 1.0))
	if ny < 0.80:
		return Color(0.42, 0.37, 0.34).lerp(Color(0.55, 0.40, 0.30), clampf(v + 0.5, 0.0, 1.0))
	if h > 19.0:
		return Color(0.62, 0.56, 0.50)
	var dirt := Color(0.68, 0.44, 0.26).lerp(Color(0.58, 0.36, 0.22), clampf(v * 0.8 + 0.5, 0.0, 1.0))
	return dirt.lerp(Color(0.50, 0.48, 0.24), clampf(patch * 1.6 + 0.35, 0.0, 0.8))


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
	var sh := Shader.new()
	sh.code = TERRAIN_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("detail", detail_tex)
	mi.material_override = sm
	add_child(mi)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surf", "dirt")
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position.y = -1.5
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("noise_tex", detail_tex)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# door ke pahad (3 layer): paas wale garam rang ke, door wale fog me neele
func _build_far_world() -> void:
	var skirt := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	skirt.mesh = pm
	skirt.position.y = -6.0
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.50, 0.38, 0.28)
	sm.roughness = 1.0
	skirt.material_override = sm
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skirt)

	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var layers := [
		{"n": 18, "r0": 205.0, "r1": 245.0, "col": Color(0.56, 0.42, 0.34), "h0": 55.0, "h1": 110.0, "w": 1.0},
		{"n": 22, "r0": 290.0, "r1": 340.0, "col": Color(0.46, 0.46, 0.54), "h0": 90.0, "h1": 170.0, "w": 1.5},
		{"n": 24, "r0": 400.0, "r1": 470.0, "col": Color(0.40, 0.52, 0.68), "h0": 120.0, "h1": 220.0, "w": 2.2},
	]
	for L in layers:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = L["col"]
		mm.roughness = 1.0
		var n: int = L["n"]
		for i in n:
			var a := i * TAU / float(n) + rng.randf_range(-0.1, 0.1)
			var r := rng.randf_range(L["r0"], L["r1"])
			var cm := CylinderMesh.new()
			var w: float = L["w"]
			cm.top_radius = rng.randf_range(0.0, 6.0) * w
			cm.bottom_radius = rng.randf_range(45.0, 75.0) * w
			cm.height = rng.randf_range(L["h0"], L["h1"])
			cm.radial_segments = 7
			cm.rings = 1
			var m := MeshInstance3D.new()
			m.mesh = cm
			m.material_override = mm
			m.position = Vector3(cos(a) * r, cm.height * 0.5 - 6.0, sin(a) * r)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)


func _add_box(pos: Vector3, size: Vector3, color: Color, rot_y: float = 0.0, surf: String = "wood") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = rot_y
	body.set_meta("surf", surf)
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


func _child_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)


func _build_village() -> void:
	for k in 6:
		var ang := k * TAU / 6.0 + 0.3
		var r := 16.0 + 5.0 * (k % 2)
		var x := cos(ang) * r
		var z := sin(ang) * r
		var h := height_at(x, z)
		var body := _add_box(Vector3(x, h + 1.6, z), Vector3(6, 3.2, 6), Color(0.78, 0.70, 0.56), ang)
		_child_box(body, Vector3(0, -1.35, 0), Vector3(6.2, 0.5, 6.2), Color(0.45, 0.43, 0.40))
		_child_box(body, Vector3(0, -0.4, 3.03), Vector3(1.2, 2.2, 0.12), Color(0.30, 0.18, 0.10))
		for sx in [-1.9, 1.9]:
			_child_box(body, Vector3(sx, 0.3, 3.03), Vector3(0.9, 0.9, 0.12), Color(0.25, 0.40, 0.55))
		var roof := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(7.0, 1.9, 7.0)
		roof.mesh = pr
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.55, 0.20, 0.15)
		rm.roughness = 0.8
		roof.material_override = rm
		roof.position = Vector3(0, 2.55, 0)
		body.add_child(roof)
		for c in [Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]:
			cover_points.append(Vector3(x, h, z) + (c as Vector3).rotated(Vector3.UP, ang))


func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var pts: Array = []
	var tries := 0
	while pts.size() < 120 and tries < 3000:
		tries += 1
		var x := rng.randf_range(-140.0, 140.0)
		var z := rng.randf_range(-140.0, 140.0)
		var h := height_at(x, z)
		if h < 0.2 or h > 20.0 or City.inside(x, z):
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
	var crown_a := CylinderMesh.new()
	crown_a.top_radius = 0.0
	crown_a.bottom_radius = 2.1
	crown_a.height = 3.4
	crown_a.radial_segments = 7
	crown_a.rings = 1
	var crown_b := CylinderMesh.new()
	crown_b.top_radius = 0.0
	crown_b.bottom_radius = 1.5
	crown_b.height = 3.0
	crown_b.radial_segments = 7
	crown_b.rings = 1

	var m_trunk := MultiMesh.new()
	m_trunk.transform_format = MultiMesh.TRANSFORM_3D
	m_trunk.mesh = trunk
	m_trunk.instance_count = pts.size()
	var m_a := MultiMesh.new()
	m_a.transform_format = MultiMesh.TRANSFORM_3D
	m_a.use_colors = true
	m_a.mesh = crown_a
	m_a.instance_count = pts.size()
	var m_b := MultiMesh.new()
	m_b.transform_format = MultiMesh.TRANSFORM_3D
	m_b.use_colors = true
	m_b.mesh = crown_b
	m_b.instance_count = pts.size()

	for i in pts.size():
		var p: Vector3 = pts[i]
		var s := rng.randf_range(0.8, 1.5)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		m_trunk.set_instance_transform(i, Transform3D(basis, p + Vector3(0, 1.5 * s, 0)))
		m_a.set_instance_transform(i, Transform3D(basis, p + Vector3(0, 3.3 * s, 0)))
		m_b.set_instance_transform(i, Transform3D(basis, p + Vector3(0, 4.9 * s, 0)))
		var col := Color(0.28, 0.32, 0.12).lerp(Color(0.52, 0.44, 0.18), rng.randf())
		m_a.set_instance_color(i, col)
		m_b.set_instance_color(i, col.lightened(0.08))
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surf", "wood")
		body.position = p + Vector3(0, 1.5 * s, 0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4 * s
		cyl.height = 3.0 * s
		cs.shape = cyl
		body.add_child(cs)
		add_child(body)
		cover_points.append(p)

	var mi_t := MultiMeshInstance3D.new()
	mi_t.multimesh = m_trunk
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.30, 0.20, 0.13)
	mt.roughness = 1.0
	mi_t.material_override = mt
	add_child(mi_t)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.vertex_color_use_as_albedo = true
	crown_mat.roughness = 1.0
	var mi_a := MultiMeshInstance3D.new()
	mi_a.multimesh = m_a
	mi_a.material_override = crown_mat
	add_child(mi_a)
	var mi_b := MultiMeshInstance3D.new()
	mi_b.multimesh = m_b
	mi_b.material_override = crown_mat
	add_child(mi_b)


func _build_rocks_bushes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var rocks: Array = []
	var bushes: Array = []
	var tries := 0
	while (rocks.size() < 90 or bushes.size() < 160) and tries < 4000:
		tries += 1
		var x := rng.randf_range(-140.0, 140.0)
		var z := rng.randf_range(-140.0, 140.0)
		var h := height_at(x, z)
		if h < 0.3 or City.inside(x, z):
			continue
		if rocks.size() < 90 and rng.randf() < 0.4:
			rocks.append(Vector3(x, h, z))
		elif bushes.size() < 160:
			bushes.append(Vector3(x, h, z))

	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var rock_mesh := _make_rock_mesh()
	var m_rock := MultiMesh.new()
	m_rock.transform_format = MultiMesh.TRANSFORM_3D
	m_rock.use_colors = true
	m_rock.mesh = rock_mesh
	m_rock.instance_count = rocks.size()
	for i in rocks.size():
		var p: Vector3 = rocks[i]
		var sx := rng.randf_range(0.6, 1.7)
		var sy := rng.randf_range(0.45, 1.0)
		var sz := rng.randf_range(0.6, 1.7)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sx, sy, sz))
		m_rock.set_instance_transform(i, Transform3D(basis, p + Vector3(0, sy * 0.5, 0)))
		m_rock.set_instance_color(i, Color(0.52, 0.38, 0.30).lerp(Color(0.46, 0.44, 0.44), rng.randf()))
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surf", "stone")
		body.position = p + Vector3(0, sy * 0.5, 0)
		var cs := CollisionShape3D.new()
		var ss := SphereShape3D.new()
		ss.radius = 0.8 * minf(sx, sz)
		cs.shape = ss
		body.add_child(cs)
		add_child(body)
		cover_points.append(p)
	var mi_r := MultiMeshInstance3D.new()
	mi_r.multimesh = m_rock
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.roughness = 1.0
	mi_r.material_override = rm
	add_child(mi_r)
	_build_boulders(rock_mesh, rng)

	var m_bush := MultiMesh.new()
	m_bush.transform_format = MultiMesh.TRANSFORM_3D
	m_bush.use_colors = true
	m_bush.mesh = sm
	m_bush.instance_count = bushes.size()
	for i in bushes.size():
		var p: Vector3 = bushes[i]
		var s := rng.randf_range(0.5, 0.9)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.2, s * 0.8, s * 1.2))
		m_bush.set_instance_transform(i, Transform3D(basis, p + Vector3(0, s * 0.45, 0)))
		m_bush.set_instance_color(i, Color(0.30, 0.30, 0.12).lerp(Color(0.50, 0.42, 0.18), rng.randf()))
	var mi_b := MultiMeshInstance3D.new()
	mi_b.multimesh = m_bush
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.roughness = 1.0
	mi_b.material_override = bm
	add_child(mi_b)


func _make_grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var base_c := Color(0.34, 0.26, 0.10)
	var tip_c := Color(0.72, 0.62, 0.30)
	for k in 5:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var off := Vector3(rng.randf_range(-0.22, 0.22), 0.0, rng.randf_range(-0.22, 0.22))
		var hgt := rng.randf_range(0.35, 0.75)
		var lean := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
		var l := off - dir * 0.04
		var r := off + dir * 0.04
		var t := off + Vector3(0, hgt, 0) + lean
		# dono taraf se dikhne ke liye do baar (ulta bhi)
		for tri in [[l, r, t], [r, l, t]]:
			var cols := [base_c, base_c, tip_c]
			for v in 3:
				st.set_normal(Vector3.UP)
				st.set_color(cols[v])
				st.add_vertex(tri[v])
	return st.commit()


func _build_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var pts: Array = []
	var tries := 0
	while pts.size() < 4500 and tries < 12000:
		tries += 1
		var x := rng.randf_range(-140.0, 140.0)
		var z := rng.randf_range(-140.0, 140.0)
		var h := height_at(x, z)
		if h < 0.4 or h > 18.0 or City.inside(x, z):
			continue
		pts.append(Vector3(x, h, z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _make_grass_mesh()
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rng.randf_range(0.8, 1.7)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(basis, pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 80.0
	grass_mi = mi
	grass_total = pts.size()
	add_child(mi)


# faceted (flat-shaded) rock mesh: sphere ko noise se tod-mod ke
func _make_rock_mesh() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 7
	sm.rings = 4
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rn := FastNoiseLite.new()
	rn.seed = 77
	rn.frequency = 1.4
	var moved := PackedVector3Array()
	for v in verts:
		moved.append(v * (1.0 + 0.35 * rn.get_noise_3d(v.x, v.y, v.z)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in idx.size():
		st.add_vertex(moved[idx[k]])
	st.generate_normals()
	return st.commit()


# bade patthar / cliffs (Baldur's Gate jaisi rocky feel)
func _build_boulders(rock_mesh: Mesh, rng: RandomNumberGenerator) -> void:
	var pts: Array = []
	var tries := 0
	while pts.size() < 28 and tries < 2000:
		tries += 1
		var x := rng.randf_range(-140.0, 140.0)
		var z := rng.randf_range(-140.0, 140.0)
		var h := height_at(x, z)
		if City.inside(x, z):
			continue
		if h < 0.5 or Vector2(x, z).length() < 34.0:
			continue
		pts.append(Vector3(x, h, z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = rock_mesh
	mm.instance_count = pts.size()
	for i in pts.size():
		var p: Vector3 = pts[i]
		var sx := rng.randf_range(3.0, 7.0)
		var sy := rng.randf_range(3.5, 9.0)
		var sz := rng.randf_range(3.0, 7.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sx, sy, sz))
		mm.set_instance_transform(i, Transform3D(basis, p + Vector3(0, sy * 0.35, 0)))
		mm.set_instance_color(i, Color(0.62, 0.42, 0.30).lerp(Color(0.50, 0.46, 0.44), rng.randf()))
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surf", "stone")
		body.position = p + Vector3(0, sy * 0.35, 0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.8 * minf(sx, sz)
		cyl.height = sy * 1.4
		cs.shape = cyl
		body.add_child(cs)
		add_child(body)
		cover_points.append(p)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	add_child(mi)


# giant tentacle arch: tube (bezier) + suckers, collision ke saath
func _build_tentacle() -> void:
	var a := Vector3(-24, 0, -40)
	var b := Vector3(24, 0, -36)
	var p0 := Vector3(a.x, height_at(a.x, a.z) - 4.0, a.z)
	var p3 := Vector3(b.x, height_at(b.x, b.z) - 4.0, b.z)
	var p1 := p0 + Vector3(-6, 50, -4)
	var p2 := p3 + Vector3(-4, 40, 6)
	var seg := 44
	var ring := 12
	var centre := (p0 + p3) * 0.5
	var pts: Array = []
	var tans: Array = []
	for i in seg + 1:
		var t := float(i) / seg
		var u := 1.0 - t
		var pt := u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3
		var tn := (3.0 * u * u * (p1 - p0) + 6.0 * u * t * (p2 - p1) + 3.0 * t * t * (p3 - p2)).normalized()
		pts.append(pt)
		tans.append(tn)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings_v: Array = []
	var top_c := Color(0.32, 0.42, 0.54)
	var low_c := Color(0.72, 0.74, 0.78)
	var inward: Array = []
	var radii: Array = []
	for i in seg + 1:
		var t := float(i) / seg
		var tn: Vector3 = tans[i]
		var inw: Vector3 = (centre - (pts[i] as Vector3))
		inw = (inw - tn * inw.dot(tn)).normalized()
		var side := tn.cross(inw).normalized()
		inward.append(inw)
		var r := lerpf(5.2, 1.7, t) * (1.0 + 0.06 * sin(t * 40.0))
		radii.append(r)
		var row: Array = []
		for j in ring:
			var ang := j * TAU / ring
			var dir := inw * cos(ang) + side * sin(ang)
			var col := top_c.lerp(low_c, clampf(dir.dot(inw) * 0.5 + 0.5, 0.0, 1.0))
			row.append([(pts[i] as Vector3) + dir * r, dir, col])
		rings_v.append(row)
	for i in seg:
		for j in ring:
			var j2 := (j + 1) % ring
			var v00: Array = rings_v[i][j]
			var v01: Array = rings_v[i][j2]
			var v10: Array = rings_v[i + 1][j]
			var v11: Array = rings_v[i + 1][j2]
			for tri in [[v00, v10, v01], [v01, v10, v11]]:
				for v in tri:
					st.set_color(v[2])
					st.set_normal(v[1])
					st.add_vertex(v[0])
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.65
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surf", "stone")
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

	# suckers: neeche (inward) ki taraf 2 row
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.3
	disc.radial_segments = 10
	disc.rings = 1
	var core := CylinderMesh.new()
	core.top_radius = 0.55
	core.bottom_radius = 0.55
	core.height = 0.45
	core.radial_segments = 10
	core.rings = 1
	var m_d := MultiMesh.new()
	m_d.transform_format = MultiMesh.TRANSFORM_3D
	m_d.mesh = disc
	var m_c := MultiMesh.new()
	m_c.transform_format = MultiMesh.TRANSFORM_3D
	m_c.mesh = core
	var xf_d: Array = []
	for i in range(1, seg, 1):
		var tn: Vector3 = tans[i]
		var inw: Vector3 = inward[i]
		var side := tn.cross(inw).normalized()
		var r: float = radii[i]
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = sgn_v
			var dir: Vector3 = (inw * cos(0.55) + side * sin(0.55) * sgn).normalized()
			var pos := (pts[i] as Vector3) + dir * (r * 0.98)
			var sr := r * 0.42
			var yb := dir
			var xb := tn.cross(yb).normalized()
			var zb := xb.cross(yb).normalized()
			var bs := Basis(xb * sr, yb, zb * sr)
			xf_d.append(Transform3D(bs, pos))
	m_d.instance_count = xf_d.size()
	m_c.instance_count = xf_d.size()
	for k in xf_d.size():
		m_d.set_instance_transform(k, xf_d[k])
		m_c.set_instance_transform(k, xf_d[k])
	var mi_d := MultiMeshInstance3D.new()
	mi_d.multimesh = m_d
	var md := StandardMaterial3D.new()
	md.albedo_color = Color(0.85, 0.86, 0.88)
	md.roughness = 0.5
	mi_d.material_override = md
	mi_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi_d)
	var mi_c := MultiMeshInstance3D.new()
	mi_c.multimesh = m_c
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.25, 0.28, 0.34)
	mc.roughness = 0.8
	mi_c.material_override = mc
	mi_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi_c)


# player ke aas-paas udti dhool/raakh
func _add_dust(target: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.amount = 160
	p.lifetime = 9.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 30, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28, 8, 28)
	pm.direction = Vector3(1, 0.1, 0.3)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -0.05, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(0.95, 0.82, 0.62, 0.7)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = qm
	p.draw_pass_1 = q
	p.position = Vector3(0, 4, 0)
	dust = p
	target.add_child(p)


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
			_add_box(Vector3(p.x, h + 0.6, p.y), Vector3(1.4, 1.2, 1.4), Color(0.45, 0.40, 0.25), randf() * TAU)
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
		player.heal(150.0)
		hud.show_message("+150 health", 1.2)
	elif kind == "ammo":
		player.add_ammo(30)
		hud.show_message("+30 goli", 1.2)
	else:
		player.add_grenades(2)
		hud.show_message("+2 bomb", 1.2)
	Sfx.play2d(self, "pickup")
	area.queue_free()


func _process(delta: float) -> void:
	_auto_quality(delta)
	tick += delta
	if tick >= 1.0:
		tick = 0.0
		_stream_enemies()


# FPS gir jaye to graphics khud ek level kam kar deta hai (Settings me AUTO on ho tab)
func _auto_quality(delta: float) -> void:
	if not Settings.auto_q or Settings.quality == 0 or hud == null:
		return
	auto_wait -= delta
	if auto_wait > 0.0:
		return
	fps_t += delta
	fps_n += 1
	if fps_t >= 4.0:
		var fps := float(fps_n) / fps_t
		fps_t = 0.0
		fps_n = 0
		if fps < float(Settings.fps_cap) * 0.65:
			Settings.quality -= 1
			Settings.save_settings()
			Settings.apply(self)
			hud.show_message("Lag dikha: graphics %s kiye" % Settings.NAMES[Settings.quality], 3.0)
			auto_wait = 3.0
