extends RefCounted
# Settings: graphics quality, FPS, sensitivity, aim assist. user://settings.cfg me save hoti hai.

const PATH := "user://settings.cfg"
const NAMES := ["LOW", "MEDIUM", "HIGH"]

static var quality := 1
static var auto_q := true
static var fps_cap := 60
static var sens := 1.0
static var aim_assist := true
static var auto_fire := false
static var first_run := true


static func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		first_run = true
		return
	first_run = false
	quality = clampi(int(cf.get_value("gfx", "quality", 1)), 0, 2)
	auto_q = bool(cf.get_value("gfx", "auto", true))
	fps_cap = int(cf.get_value("gfx", "fps", 60))
	sens = clampf(float(cf.get_value("ctl", "sens", 1.0)), 0.4, 2.5)
	aim_assist = bool(cf.get_value("ctl", "aim_assist", true))
	auto_fire = bool(cf.get_value("ctl", "auto_fire", false))


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("gfx", "quality", quality)
	cf.set_value("gfx", "auto", auto_q)
	cf.set_value("gfx", "fps", fps_cap)
	cf.set_value("ctl", "sens", sens)
	cf.set_value("ctl", "aim_assist", aim_assist)
	cf.set_value("ctl", "auto_fire", auto_fire)
	cf.save(PATH)


# main = Main node (sun, env, grass_mi, grass_total, dust wahin se milte hain)
static func apply(m: Node) -> void:
	Engine.max_fps = fps_cap
	var vp := m.get_viewport()
	var res_scale := 1.0
	var msaa := Viewport.MSAA_DISABLED
	var shadows := true
	var shadow_dist := 60.0
	var shadow_mode := DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	var glow := false
	var grass_frac := 1.0
	var grass_range := 80.0
	var dust_ratio := 1.0
	if quality == 0:
		res_scale = 0.6
		shadows = false
		grass_frac = 0.25
		grass_range = 30.0
		dust_ratio = 0.0
	elif quality == 1:
		res_scale = 0.8
		shadow_dist = 35.0
		shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		grass_frac = 0.55
		grass_range = 50.0
		dust_ratio = 0.4
	else:
		msaa = Viewport.MSAA_2X
		glow = true
	# 3D resolution kam karne se sabse zyada FPS badhta hai (UI/buttons saaf rehte hain)
	if res_scale < 0.99:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = res_scale
	vp.msaa_3d = msaa
	if m.sun != null:
		m.sun.shadow_enabled = shadows
		m.sun.directional_shadow_max_distance = shadow_dist
		m.sun.directional_shadow_mode = shadow_mode
	if m.env != null:
		m.env.glow_enabled = glow
	if m.grass_mi != null:
		m.grass_mi.multimesh.visible_instance_count = int(float(m.grass_total) * grass_frac)
		m.grass_mi.visibility_range_end = grass_range
	if m.dust != null:
		m.dust.amount_ratio = dust_ratio
		m.dust.visible = dust_ratio > 0.0
