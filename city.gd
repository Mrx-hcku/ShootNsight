extends RefCounted
# Realistic city: sab kuch code/shader se, koi bahari texture nahi

const Interior = preload("res://interior.gd")
const Hotel = preload("res://hotel.gd")
const HALF := 66.0
const ROADS := [-62.0, -31.0, 0.0, 31.0, 62.0]

const GROUND := """
shader_type spatial;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D sidewalk_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sidewalk_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform bool has_road = false;
uniform bool has_road_n = false;
uniform bool has_sidewalk = false;
uniform bool has_sidewalk_n = false;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float road_dist(float v) { return abs(mod(v + 15.5, 31.0) - 15.5); }
void fragment() {
	float dx = road_dist(w.x);
	float dz = road_dist(w.z);
	float n = texture(grime, w.xz * 0.23).r;
	float big = texture(grime, w.xz * 0.031).r;
	vec3 c;
	float rough;
	if (min(dx, dz) < 5.0) {
		c = vec3(0.075, 0.077, 0.082) * (0.7 + n * 0.6);
		if (has_road) c = texture(road_tex, w.xz / 4.0).rgb * mix(0.75, 1.15, big);
		else c *= mix(0.75, 1.15, big);
		if (has_road_n) { NORMAL_MAP = texture(road_n, w.xz / 4.0).rgb; }
		rough = mix(0.55, 0.95, big);
		bool cross_x = dz > 5.2;
		bool cross_z = dx > 5.2;
		if (cross_x && dx < 0.09 && fract(w.z / 4.0) < 0.55) c = vec3(0.62, 0.48, 0.08);
		if (cross_z && dz < 0.09 && fract(w.x / 4.0) < 0.55) c = vec3(0.62, 0.48, 0.08);
		if (cross_x && abs(dx - 4.5) < 0.08) c = vec3(0.5) * (0.6 + n * 0.5);
		if (cross_z && abs(dz - 4.5) < 0.08) c = vec3(0.5) * (0.6 + n * 0.5);
		if (dx < 4.6 && dz > 5.4 && dz < 7.4 && fract(w.x / 0.9) < 0.5) c = vec3(0.55) * (0.6 + n * 0.5);
		if (dz < 4.6 && dx > 5.4 && dx < 7.4 && fract(w.z / 0.9) < 0.5) c = vec3(0.55) * (0.6 + n * 0.5);
	} else {
		vec2 tile = fract(w.xz / 0.6);
		float gap = step(0.04, tile.x) * step(0.04, tile.y);
		c = vec3(0.30, 0.28, 0.26) * (0.65 + n * 0.55) * mix(0.55, 1.0, gap);
		if (has_sidewalk) c = texture(sidewalk_tex, w.xz / 2.0).rgb;
		if (has_sidewalk_n) { NORMAL_MAP = texture(sidewalk_n, w.xz / 2.0).rgb; }
		if (min(dx, dz) < 5.3) c = vec3(0.45, 0.44, 0.42) * (0.7 + n * 0.4);
		rough = 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
}
"""

const FACADE := """
shader_type spatial;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform vec3 wall : source_color;
uniform sampler2D wall_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool has_wall = false;
uniform float bay = 1.9;
varying vec3 w;
varying vec3 n;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float u = abs(n.x) > 0.5 ? w.z : w.x;
	float y = w.y - 0.5;
	float d = texture(grime, vec2(u, y) * 0.19).r;
	float streak = texture(grime, vec2(u * 0.4, y * 0.03)).r;
	vec3 c = wall * (0.72 + d * 0.45) * mix(0.8, 1.08, streak);
	if (has_wall) {
		float l = dot(texture(wall_tex, vec2(u, -y) / 3.0).rgb, vec3(0.333));
		c = wall * clamp(l * 2.2, 0.35, 1.5) * mix(0.8, 1.08, streak);
	}
	float rough = 0.92;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	if (abs(n.y) > 0.5) {
		c = vec3(0.16, 0.15, 0.14) * (0.6 + d * 0.8);
	} else {
		vec2 cell = vec2(floor(u / bay), floor(y / 3.2));
		vec2 f = vec2(fract(u / bay), fract(y / 3.2));
		float r = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		if (y < 3.2) {
			if (f.x > 0.08 && f.x < 0.92 && y > 0.25 && y < 2.4) {
				c = vec3(0.04, 0.055, 0.065); rough = 0.08; metal = 0.6;
				if (fract(u / bay * 2.0) < 0.05) { c = vec3(0.1); metal = 0.2; }
			}
		} else if (f.x > 0.2 && f.x < 0.8 && f.y > 0.25 && f.y < 0.8) {
			c = mix(vec3(0.03, 0.05, 0.07), vec3(0.16, 0.2, 0.23), r * 0.6 + f.y * 0.3);
			rough = 0.07; metal = 0.65;
			if (r > 0.82) { c = vec3(0.45, 0.38, 0.28); metal = 0.0; rough = 0.6; }
			if (r > 0.94) glow = vec3(0.5, 0.34, 0.16);
			if (abs(f.x - 0.5) < 0.015 || f.y > 0.76) { c = vec3(0.12); metal = 0.3; rough = 0.5; }
		} else if (f.x > 0.16 && f.x < 0.84 && f.y > 0.18 && f.y < 0.25) {
			c = wall * 1.25;
		} else if (f.y < 0.06) {
			c = wall * 0.6;
		} else if (f.x > 0.25 && f.x < 0.75 && f.y < 0.18) {
			c *= mix(0.75, 1.0, d);
		}
		c *= mix(0.55, 1.0, smoothstep(0.0, 1.8, y));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow;
}
"""


static func inside(x: float, z: float) -> bool:
	return maxf(absf(x), absf(z)) < HALF + 2.0


static func _shader_mat(code: String, grime: Texture2D) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("grime", grime)
	return m


# assets/textures/ me file ho to lagao, warna code wala look
static func _tex(m: ShaderMaterial, param: String, flag: String, file: String) -> void:
	var path := "res://assets/textures/" + file
	if ResourceLoader.exists(path):
		m.set_shader_parameter(param, load(path))
		m.set_shader_parameter(flag, true)


static func _flat(color: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


static func _many(parent: Node3D, mesh: Mesh, mat: Material, list: Array, far: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = far
	parent.add_child(mi)


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func build(main: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF * 2.0, HALF * 2.0)
	ground.mesh = plane
	ground.position.y = 0.53
	var gm := _shader_mat(GROUND, main.detail_tex)
	_tex(gm, "road_tex", "has_road", "road.jpg")
	_tex(gm, "road_n", "has_road_n", "road_n.jpg")
	_tex(gm, "sidewalk_tex", "has_sidewalk", "sidewalk.jpg")
	_tex(gm, "sidewalk_n", "has_sidewalk_n", "sidewalk_n.jpg")
	ground.material_override = gm
	main.add_child(ground)

	var walls: Array = []
	for col in [Color(0.55, 0.43, 0.33), Color(0.62, 0.60, 0.55), Color(0.42, 0.20, 0.15),
			Color(0.35, 0.38, 0.40), Color(0.66, 0.52, 0.34), Color(0.30, 0.36, 0.33)]:
		var m := _shader_mat(FACADE, main.detail_tex)
		m.set_shader_parameter("wall", col)
		m.set_shader_parameter("bay", rng.randf_range(1.6, 2.3))
		_tex(m, "wall_tex", "has_wall", "wall.jpg")
		walls.append(m)

	var ac: Array = []
	var tanks: Array = []
	var ledges: Array = []
	var awnings: Array = []

	for bx in 4:
		for bz in 4:
			if bx == 2 and bz == 2: # is block me hotel
				var hb := StaticBody3D.new()
				hb.collision_layer = 1
				hb.collision_mask = 0
				hb.position = Vector3(ROADS[bx] + 15.5, 0.5, ROADS[bz] + 15.5)
				hb.rotation.y = -PI * 0.5  # darwaza spawn wali sadak ki taraf
				hb.set_meta("surf", "stone")
				main.add_child(hb)
				Hotel.build(main, hb, walls[1])
				continue
			for lot in 4:
				var x: float = ROADS[bx] + 11.75 + 7.5 * (lot % 2)
				var z: float = ROADS[bz] + 11.75 + 7.5 * (lot / 2)
				var floors := rng.randi_range(2, 6)
				var h := floors * 3.2 + 0.5
				var size := Vector3(rng.randf_range(6.6, 7.4), h, rng.randf_range(6.6, 7.4))

				var body := StaticBody3D.new()
				body.collision_layer = 1
				body.collision_mask = 0
				body.position = Vector3(x, 0.5, z)
				if lot < 2:
					body.rotation.y = PI  # darwaza sadak ki taraf
				body.set_meta("surf", "stone")
				main.add_child(body)
				Interior.build(main, body, size.x, size.z, floors, walls[rng.randi() % walls.size()], rng, (bx + bz + lot) % 3 == 0)

				var top := 0.5 + h
				ledges.append(Transform3D(Basis.from_scale(Vector3(size.x + 0.3, 1.0, size.z + 0.3)), Vector3(x, top, z)))
				if rng.randf() < 0.6:
					tanks.append(Transform3D(Basis(), Vector3(x + 1.5, top + 0.85, z - 1.5)))
				var side_x := -1.0 if lot % 2 == 0 else 1.0
				for k in rng.randi_range(1, floors):
					ac.append(Transform3D(Basis(), Vector3(x + side_x * (size.x * 0.5 + 0.2),
							0.5 + 3.2 * k + 0.7, z + rng.randf_range(-2.0, 2.0))))
				awnings.append(Transform3D(Basis(Vector3.FORWARD, side_x * 0.25),
						Vector3(x + side_x * (size.x * 0.5 + 0.55), 3.2, z)))
				main.cover_points.append(Vector3(x + side_x * (size.x * 0.5 + 0.9), 0.5, z + size.z * 0.5 + 0.9))

	_many(main, _box(Vector3(1, 0.35, 1)), _flat(Color(0.40, 0.38, 0.35), 0.9), ledges, 0.0)
	_many(main, _box(Vector3(0.4, 0.55, 0.85)), _flat(Color(0.72, 0.72, 0.70), 0.5, 0.3), ac, 60.0)
	_many(main, _box(Vector3(1.1, 0.08, 4.6)), _flat(Color(0.32, 0.07, 0.05), 0.85), awnings, 80.0)
	var tank := CylinderMesh.new()
	tank.top_radius = 0.7
	tank.bottom_radius = 0.75
	tank.height = 1.5
	tank.radial_segments = 10
	_many(main, tank, _flat(Color(0.03, 0.03, 0.035), 0.55), tanks, 120.0)

	var poles: Array = []
	var lamps: Array = []
	for rx in ROADS:
		for k in 8:
			var z := -54.0 + k * 15.5
			poles.append(Transform3D(Basis(), Vector3(rx + 5.8, 3.5, z)))
			lamps.append(Transform3D(Basis(), Vector3(rx + 5.1, 6.45, z)))
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.11
	pole.height = 6.0
	pole.radial_segments = 8
	_many(main, pole, _flat(Color(0.09, 0.10, 0.11), 0.45, 0.8), poles, 100.0)
	# khambon ko thos banao
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.set_meta("surf", "stone")
	for t in poles:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.18
		sh.height = 6.0
		cs.shape = sh
		cs.position = (t as Transform3D).origin
		solid.add_child(cs)
	main.add_child(solid)
	_many(main, _box(Vector3(1.5, 0.14, 0.3)), _flat(Color(0.2, 0.2, 0.2), 0.4, 0.6), lamps, 100.0)

	_lighting(main)


static func _lighting(main: Node3D) -> void:
	var e: Environment = main.env
	var sky := e.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color(0.23, 0.38, 0.60)
	sky.sky_horizon_color = Color(0.72, 0.74, 0.74)
	sky.ground_horizon_color = Color(0.62, 0.61, 0.58)
	sky.ground_bottom_color = Color(0.22, 0.20, 0.18)
	e.ambient_light_energy = 0.85
	e.tonemap_exposure = 1.05
	e.fog_light_color = Color(0.68, 0.70, 0.71)
	e.fog_density = 0.0028
	e.adjustment_saturation = 0.95
	e.adjustment_contrast = 1.08
	main.sun.rotation_degrees = Vector3(-38, -52, 0)
	main.sun.light_color = Color(1.0, 0.91, 0.79)
	main.sun.light_energy = 1.5
