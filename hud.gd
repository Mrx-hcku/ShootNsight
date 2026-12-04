extends CanvasLayer
# Touch controls + HUD. Sab kuch code se banta hai.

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
	if idx == joy_idx:
		var v := pos - joy_origin
		if v.length() > joy_r:
			v = v.normalized() * joy_r
		joy_knob.position = joy_origin + v - joy_knob.size * 0.5
		move_vec = v / joy_r
	elif idx == look_idx:
		look_delta += rel


func _up(idx: int) -> void:
	if idx == joy_idx:
		joy_idx = -1
		move_vec = Vector2.ZERO
		_layout()
	elif idx == look_idx:
		look_idx = -1
	elif btn_touch.has(idx):
		_press(btn_touch[idx], false)
		btn_touch.erase(idx)
