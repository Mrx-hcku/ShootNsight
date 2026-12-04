extends CanvasLayer
# Touch controls + HUD + Settings panel. Sab kuch code se banta hai.

const Settings = preload("res://settings.gd")
const SET_ROWS := [
	["GRAPHICS", ["q0", "q1", "q2", "auto"]],
	["FPS", ["fps30", "fps60"]],
	["SENSITIVITY", ["sens-", "sensv", "sens+"]],
	["AIM ASSIST", ["aim"]],
	["AUTO FIRE", ["autofire"]],
]

const NAMES := {"fire": "FIRE", "jump": "JUMP", "reload": "RELOAD", "grenade": "BOMB", "knife": "KNIFE"}
const LAYOUT := {
	"fire": [0.88, 0.70, 74.0],
	"jump": [0.745, 0.86, 44.0],
	"reload": [0.965, 0.46, 42.0],
	"grenade": [0.865, 0.43, 42.0],
	"knife": [0.745, 0.64, 42.0],
}

var move_vec := Vector2.ZERO
var look_delta := Vector2.ZERO
var fire_held := false
var jump_pressed := false
var grenade_pressed := false
var knife_pressed := false
var reload_pressed := false

var player = null
var root: Control
var joy_idx := -1
var look_idx := -1
var joy_origin := Vector2.ZERO
var joy_r := 90.0
var btn_touch := {}
var btns := {}
var joy_base: TextureRect
var joy_knob: TextureRect
var hp_bar: ProgressBar
var hp_fill: StyleBoxFlat
var ammo_lbl: Label
var info_lbl: Label
var msg_lbl: Label
var cross: Label
var target_locked := false
var dmg_flash: ColorRect
var restart_btn: Button
var msg_t := 0.0
var msg_perm := false
var hit_t := 0.0

var settings_open := false
var first_open := false
var settings_root: Control
var set_items: Array = []
var set_map := {}
var set_rows: Array = []
var set_bg: ColorRect
var set_panel: ColorRect
var set_title: Label
var gear_node: TextureRect
var gear_c := Vector2.ZERO
var gear_r := 30.0


static func _circle(col: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.85, 1.0])
	g.colors = PackedColorArray([col, col, Color(col.r, col.g, col.b, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _tex_rect(col: Color) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _circle(col)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr)
	return tr


func _label(size_px: int, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	dmg_flash = ColorRect.new()
	dmg_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	dmg_flash.color = Color(1, 0, 0, 0)
	dmg_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dmg_flash)

	joy_base = _tex_rect(Color(1, 1, 1, 0.18))
	joy_knob = _tex_rect(Color(1, 1, 1, 0.38))

	for n in NAMES:
		var tr := _tex_rect(Color(1, 1, 1, 0.25))
		var l := Label.new()
		l.text = NAMES[n]
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.add_child(l)
		btns[n] = {"node": tr, "c": Vector2.ZERO, "r": 40.0}

	hp_bar = ProgressBar.new()
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_bar.show_percentage = false
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0, 0, 0, 0.5)
	hp_bg.set_corner_radius_all(6)
	hp_fill = StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.2, 0.8, 0.25)
	hp_fill.set_corner_radius_all(6)
	hp_bar.add_theme_stylebox_override("background", hp_bg)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	root.add_child(hp_bar)

	ammo_lbl = _label(28, HORIZONTAL_ALIGNMENT_RIGHT)
	info_lbl = _label(20)
	msg_lbl = _label(38, HORIZONTAL_ALIGNMENT_CENTER)
	msg_lbl.visible = false
	cross = _label(40, HORIZONTAL_ALIGNMENT_CENTER)
	cross.text = "+"

	restart_btn = Button.new()
	restart_btn.text = "Phir se khelo"
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.visible = false
	restart_btn.pressed.connect(func(): get_tree().reload_current_scene())
	root.add_child(restart_btn)

	_build_settings()
	get_viewport().size_changed.connect(_layout)
	_layout()


func _place_joy(c: Vector2) -> void:
	joy_origin = c
	joy_base.size = Vector2(joy_r * 2.0, joy_r * 2.0)
	joy_base.position = c - joy_base.size * 0.5
	joy_knob.size = Vector2(joy_r * 0.9, joy_r * 0.9)
	joy_knob.position = c - joy_knob.size * 0.5


func _layout() -> void:
	var sz := get_viewport().get_visible_rect().size
	var k := sz.y / 720.0
	joy_r = 90.0 * k
	if joy_idx == -1:
		_place_joy(Vector2(sz.x * 0.13, sz.y * 0.74))
	for n in LAYOUT:
		var d: Array = LAYOUT[n]
		var c := Vector2(sz.x * float(d[0]), sz.y * float(d[1]))
		var r := float(d[2]) * k
		var b: Dictionary = btns[n]
		b["c"] = c
		b["r"] = r
		var tr: TextureRect = b["node"]
		tr.size = Vector2(r * 2.0, r * 2.0)
		tr.position = c - Vector2(r, r)
	hp_bar.position = Vector2(20, 16)
	hp_bar.size = Vector2(320, 26)
	info_lbl.position = Vector2(20, 48)
	ammo_lbl.position = Vector2(sz.x - 420, 12)
	ammo_lbl.size = Vector2(400, 40)
	msg_lbl.position = Vector2(0, sz.y * 0.18)
	msg_lbl.size = Vector2(sz.x, 60)
	cross.position = Vector2(sz.x * 0.5 - 20, sz.y * 0.5 - 28)
	cross.size = Vector2(40, 50)
	cross.pivot_offset = Vector2(20, 25)
	restart_btn.position = Vector2(sz.x * 0.5 - 130, sz.y * 0.55)
	restart_btn.size = Vector2(260, 70)
	_layout_settings(sz, k)


func bind(p) -> void:
	player = p


func show_message(text: String, dur: float = 2.5) -> void:
	msg_lbl.text = text
	msg_lbl.visible = true
	msg_perm = dur <= 0.0
	msg_t = dur


func show_restart() -> void:
	restart_btn.visible = true


func hit_marker() -> void:
	hit_t = 0.15


func flash_damage() -> void:
	dmg_flash.color.a = 0.4


func set_info(t: String) -> void:
	info_lbl.text = t


func _process(delta: float) -> void:
	if player != null and is_instance_valid(player):
		hp_bar.max_value = player.max_hp
		hp_bar.value = player.hp
		if player.hp < player.max_hp * 0.35:
			hp_fill.bg_color = Color(0.9, 0.2, 0.15)
		else:
			hp_fill.bg_color = Color(0.2, 0.8, 0.25)
		ammo_lbl.text = "%d / %d    Bomb: %d" % [player.ammo, player.reserve, player.grenades]
	if msg_lbl.visible and not msg_perm:
		msg_t -= delta
		if msg_t <= 0.0:
			msg_lbl.visible = false
	if hit_t > 0.0:
		hit_t -= delta
	# dushman par nishana = red cross (target lock), thoda bada bhi
	if target_locked or hit_t > 0.0:
		cross.modulate = Color(1, 0.12, 0.12)
	else:
		cross.modulate = Color(1, 1, 1)
	cross.scale = Vector2(1.5, 1.5) if target_locked else Vector2.ONE
	dmg_flash.color.a = maxf(0.0, dmg_flash.color.a - delta * 0.9)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position, e.relative)


func _press(n: String, down: bool) -> void:
	if n == "fire":
		fire_held = down
	elif down:
		match n:
			"jump":
				jump_pressed = true
			"grenade":
				grenade_pressed = true
			"knife":
				knife_pressed = true
			"reload":
				reload_pressed = true


func _down(idx: int, pos: Vector2) -> void:
	if settings_open:
		_settings_tap(pos)
		return
	if gear_node != null and pos.distance_to(gear_c) <= gear_r * 1.4:
		open_settings(false)
		return
	if restart_btn.visible and Rect2(restart_btn.position, restart_btn.size).has_point(pos):
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	for n in btns:
		var b: Dictionary = btns[n]
		if pos.distance_to(b["c"]) <= float(b["r"]) * 1.2:
			btn_touch[idx] = n
			_press(n, true)
			return
	var sz := get_viewport().get_visible_rect().size
	if pos.x < sz.x * 0.45:
		if joy_idx == -1:
			joy_idx = idx
			_place_joy(pos)
			move_vec = Vector2.ZERO
	elif look_idx == -1:
		look_idx = idx


func _drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	if settings_open:
		return
	if idx == joy_idx:
		var v := pos - joy_origin
		if v.length() > joy_r:
			v = v.normalized() * joy_r
		joy_knob.position = joy_origin + v - joy_knob.size * 0.5
		move_vec = v / joy_r
	elif idx == look_idx:
		look_delta += rel


func _up(idx: int) -> void:
	if settings_open:
		return
	if idx == joy_idx:
		joy_idx = -1
		move_vec = Vector2.ZERO
		_layout()
	elif idx == look_idx:
		look_idx = -1
	elif btn_touch.has(idx):
		_press(btn_touch[idx], false)
		btn_touch.erase(idx)


# ---------------- Settings panel ----------------

func _make_item(act: String) -> void:
	var cr := ColorRect.new()
	cr.color = Color(1, 1, 1, 0.18)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.add_child(cr)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.add_child(l)
	var it := {"act": act, "node": cr, "lbl": l, "rect": Rect2()}
	set_items.append(it)
	set_map[act] = it


func _build_settings() -> void:
	# gear button (top-right)
	gear_node = _tex_rect(Color(1, 1, 1, 0.25))
	var gl := Label.new()
	gl.text = "SET"
	gl.set_anchors_preset(Control.PRESET_FULL_RECT)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gl.add_theme_font_size_override("font_size", 16)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_node.add_child(gl)

	settings_root = Control.new()
	settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.visible = false
	root.add_child(settings_root)
	set_bg = ColorRect.new()
	set_bg.color = Color(0, 0, 0, 0.65)
	set_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	set_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.add_child(set_bg)
	set_panel = ColorRect.new()
	set_panel.color = Color(0.07, 0.09, 0.13, 0.96)
	set_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.add_child(set_panel)
	set_title = Label.new()
	set_title.text = "SETTINGS"
	set_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_title.add_theme_font_size_override("font_size", 34)
	set_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.add_child(set_title)
	for row in SET_ROWS:
		var lbl := Label.new()
		lbl.text = row[0]
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		settings_root.add_child(lbl)
		set_rows.append({"lbl": lbl, "acts": row[1]})
		for act in row[1]:
			_make_item(act)
	_make_item("close")


func _place_item(act: String, pos: Vector2, size: Vector2) -> void:
	var it: Dictionary = set_map[act]
	var cr: ColorRect = it["node"]
	cr.position = pos
	cr.size = size
	it["rect"] = Rect2(pos, size)


func _layout_settings(sz: Vector2, k: float) -> void:
	if gear_node == null:
		return
	gear_c = Vector2(sz.x - 60.0 * k, 105.0 * k)
	gear_r = 30.0 * k
	gear_node.size = Vector2(gear_r * 2.0, gear_r * 2.0)
	gear_node.position = gear_c - Vector2(gear_r, gear_r)
	var pw := minf(sz.x * 0.9, 860.0 * k)
	var ph := 600.0 * k
	var px := (sz.x - pw) * 0.5
	var py := (sz.y - ph) * 0.5
	set_panel.position = Vector2(px, py)
	set_panel.size = Vector2(pw, ph)
	set_title.position = Vector2(px, py + 14.0 * k)
	set_title.size = Vector2(pw, 50.0 * k)
	var y := py + 90.0 * k
	for row in set_rows:
		var lbl: Label = row["lbl"]
		lbl.position = Vector2(px + 28.0 * k, y + 14.0 * k)
		lbl.size = Vector2(270.0 * k, 40.0 * k)
		var acts: Array = row["acts"]
		var n := acts.size()
		var gap := 10.0 * k
		var area := pw - 330.0 * k - 24.0 * k
		var iw := minf(170.0 * k, (area - gap * (n - 1)) / n)
		for i in n:
			_place_item(acts[i], Vector2(px + 310.0 * k + i * (iw + gap), y), Vector2(iw, 58.0 * k))
		y += 78.0 * k
	_place_item("close", Vector2(px + pw * 0.5 - 140.0 * k, py + ph - 90.0 * k), Vector2(280.0 * k, 64.0 * k))


func _item_text(act: String) -> String:
	match act:
		"q0":
			return "LOW"
		"q1":
			return "MEDIUM"
		"q2":
			return "HIGH"
		"auto":
			return "AUTO: ON" if Settings.auto_q else "AUTO: OFF"
		"fps30":
			return "30 FPS"
		"fps60":
			return "60 FPS"
		"sens-":
			return "-"
		"sens+":
			return "+"
		"sensv":
			return "%.1f" % Settings.sens
		"aim":
			return "ON" if Settings.aim_assist else "OFF"
		"autofire":
			return "ON" if Settings.auto_fire else "OFF"
		"close":
			return "KHELO" if first_open else "BAND KARO"
	return act


func _item_on(act: String) -> bool:
	match act:
		"q0":
			return Settings.quality == 0
		"q1":
			return Settings.quality == 1
		"q2":
			return Settings.quality == 2
		"auto":
			return Settings.auto_q
		"fps30":
			return Settings.fps_cap == 30
		"fps60":
			return Settings.fps_cap == 60
		"aim":
			return Settings.aim_assist
		"autofire":
			return Settings.auto_fire
	return false


func _refresh_settings() -> void:
	for it in set_items:
		var act: String = it["act"]
		(it["lbl"] as Label).text = _item_text(act)
		var cr: ColorRect = it["node"]
		if act == "close":
			cr.color = Color(0.9, 0.5, 0.1, 0.75)
		elif _item_on(act):
			cr.color = Color(0.2, 0.8, 0.3, 0.6)
		else:
			cr.color = Color(1, 1, 1, 0.18)


func open_settings(first: bool = false) -> void:
	settings_open = true
	first_open = first
	joy_idx = -1
	look_idx = -1
	fire_held = false
	move_vec = Vector2.ZERO
	btn_touch.clear()
	_refresh_settings()
	settings_root.visible = true
	get_tree().paused = true


func close_settings() -> void:
	settings_open = false
	settings_root.visible = false
	get_tree().paused = false
	Settings.save_settings()
	Settings.apply(get_tree().current_scene)
	_layout()


func _settings_tap(pos: Vector2) -> void:
	for it in set_items:
		if (it["rect"] as Rect2).has_point(pos):
			_act(it["act"])
			return


func _act(act: String) -> void:
	match act:
		"q0", "q1", "q2":
			Settings.quality = int(act.substr(1))
		"auto":
			Settings.auto_q = not Settings.auto_q
		"fps30":
			Settings.fps_cap = 30
		"fps60":
			Settings.fps_cap = 60
		"sens-":
			Settings.sens = clampf(Settings.sens - 0.1, 0.4, 2.5)
		"sens+":
			Settings.sens = clampf(Settings.sens + 0.1, 0.4, 2.5)
		"aim":
			Settings.aim_assist = not Settings.aim_assist
		"autofire":
			Settings.auto_fire = not Settings.auto_fire
		"close":
			close_settings()
			return
	Settings.save_settings()
	Settings.apply(get_tree().current_scene)
	_refresh_settings()
