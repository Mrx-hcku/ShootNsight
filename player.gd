extends CharacterBody3D
# Player: third person, touch controls, gun / grenade / knife

const CharUtil = preload("res://char_util.gd")
const Fx = preload("res://fx.gd")
const Sfx = preload("res://sfx.gd")
const BulletS = preload("res://bullet.gd")
const GrenadeS = preload("res://grenade.gd")
const ArmIK = preload("res://arm_ik.gd")
const Settings = preload("res://settings.gd")
const VehicleS = preload("res://vehicle.gd")

# abhi ke liye sirf ek rifle (weapons.gd aane tak)
class WeaponDB:
	const RIFLE := {"id": "rifle", "name": "Rifle", "mag": 30, "reserve": 90, "reload": 1.8, "rate": 0.12, "auto": true, "pellets": 1, "spread": 0.012, "damage": 25.0}
	static func start_id() -> String:
		return "rifle"
	static func get_weapon(_id: String) -> Dictionary:
		return RIFLE
	static func fallback() -> Dictionary:
		return RIFLE
	static func all() -> Array:
		return [RIFLE]

# Mixamo ke car_enter / car_drive / car_exit asli tareeke se chalte hain (neeche ke setup se jeep ke hisaab se fit hote hain).
# Teeno me se koi file na ho to chhota 'kood ke baithna' chalega.
const ANIM_SPEED := 1.4       # baithne/utarne ka animation itna tez (1.0 = asli speed, 5 sec lambi hai)
const DRIVE_IK := false       # true = driver ke haath/pair steering aur pedal par IK se bithao (vehicle.gd ke WHEEL_OFF/FOOT_OFF se)

var hud = null
var hp := 500.0
var max_hp := 500.0
var ammo := 30
var reserve := 90
var weapon_id := ""
var weapon: Dictionary = {}
var inv: Dictionary = {}          # id -> {"ammo": int, "reserve": int}  (jo guns khareedi hain)
var fire_was := false
var shop_open := false
var slot_layer: CanvasLayer = null
var slot_btns: Array = []         # [id, Button]
var grenades := 3
var alive := true

var yaw := 0.0
var pitch := -0.15
var cam_pivot: Node3D
var cam: Camera3D
var holder: Node3D
var ap: AnimationPlayer
var gun: Node3D
var arm_ik = null
var knife_node: Node3D = null

var fire_cd := 0.0
var reload_t := 0.0
var lock_t := 0.0
var lock_anim := ""
var face_cam_t := 0.0
var cur_anim := ""
var speed_now := 0.0
var spawn_pos := Vector3.ZERO
var last_hurt_ms := 0
var shake := 0.0
var look_buf := Vector2.ZERO
var recoil := 0.0
var recoil_yaw := 0.0
var lock_tick := 0.0
var locked_node: Node3D = null
var shooting_t := 0.0
var aim_k := 0.0
var driving = null
var spring_arm: SpringArm3D = null
var near_vehicle = null
var use_layer: CanvasLayer = null
var use_btn: Button = null
var use_flag := false
var drive_layer: CanvasLayer = null
var drive_btns := {}
var drive_touch := {}
var steer_val := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(55.0)
	spawn_pos = global_position

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	var b := CharUtil.build("res://assets/characters/player.fbx", 1.8)
	holder = b["holder"]
	ap = b["ap"]
	add_child(holder)
	gun = CharUtil.add_gun(holder, 0.82, Vector3(0.2, 1.25, -0.3))
	knife_node = CharUtil.add_knife(holder, 3, 0.35)
	weapon_id = WeaponDB.start_id()
	weapon = WeaponDB.get_weapon(weapon_id)
	if weapon.is_empty():
		weapon = WeaponDB.fallback()
		weapon_id = String(weapon["id"])
	inv[weapon_id] = {"ammo": ammo, "reserve": reserve}
	_make_slots()
	var mdl := holder.get_node_or_null("Model") as Node3D
	if mdl != null:
		var sk := CharUtil.find_skeleton(mdl)
		skel_ref = sk
		if sk != null:
			hips_bone = CharUtil.bone_by_suffix(sk, "Hips")
			lleg_bone = CharUtil.bone_by_suffix(sk, "LeftUpLeg")
			rleg_bone = CharUtil.bone_by_suffix(sk, "RightUpLeg")
		if sk != null:
			var ik = ArmIK.new()
			holder.add_child(ik)
			if ik.setup(sk, holder, gun.get_node("GripR"), gun.get_node("GripL")):
				arm_ik = ik
			else:
				ik.queue_free()

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.6, 0)
	add_child(cam_pivot)
	var shoulder := Node3D.new()
	shoulder.position = Vector3(0.6, 0, 0)
	cam_pivot.add_child(shoulder)
	var arm := SpringArm3D.new()
	arm.spring_length = 3.4
	var ball := SphereShape3D.new()
	ball.radius = 0.25
	arm.shape = ball  # camera deewar ke paar na jaye
	arm.collision_mask = 1
	arm.margin = 0.3
	var ss := SphereShape3D.new()
	ss.radius = 0.2
	arm.shape = ss
	shoulder.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.current = true
	arm.add_child(cam)
	spring_arm = arm
	call_deferred("_spawn_start_jeep")
	_make_use_button()
	_make_drive_ui()


func get_aim_point() -> Vector3:
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z) * 150.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 5)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return to
	return hit["position"]


func play_anim(n: String) -> void:
	if ap == null or n == cur_anim:
		return
	if ap.has_animation(n):
		ap.play(n, 0.15)
		cur_anim = n


func _physics_process(delta: float) -> void:
	if hud == null:
		return
	if not alive:
		velocity.y -= 22.0 * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	# camera look
	var look: Vector2 = hud.look_delta
	hud.look_delta = Vector2.ZERO
	# look smoothing: jitter kam, poori movement baad me bhi lag jati hai (kuch nahi khota)
	look_buf += look
	var look_take := look_buf * 0.65
	look_buf -= look_take
	var sens := 0.005 * Settings.sens
	if Settings.aim_assist and hud.target_locked:
		sens *= 0.55  # dushman par nishana ho to camera thoda dheema (aim assist)
	yaw -= look_take.x * sens
	pitch = clampf(pitch - look_take.y * sens, -1.1, 0.7)
	# recoil: goli chalne par upar jhatka, band karte hi wapas seedha
	shooting_t -= delta
	var rec_speed := 0.04 if shooting_t > 0.0 else 0.6
	recoil = move_toward(recoil, 0.0, delta * rec_speed)
	recoil_yaw = move_toward(recoil_yaw, 0.0, delta * rec_speed)
	cam_pivot.rotation = Vector3(pitch + recoil, yaw + recoil_yaw, 0)
	cam.fov = lerpf(cam.fov, 66.0 if shooting_t > 0.0 else 70.0, minf(1.0, 10.0 * delta))

	# gaadi: paas ho to GAADI button, baithe ho to chalao
	_vehicle_logic(delta)
	if driving != null:
		return

	# movement
	var mv: Vector2 = hud.move_vec
	var kb := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if kb.length() > 0.1:
		mv = kb
	var mag := minf(mv.length(), 1.0)
	var dir := Vector3.ZERO
	var spd := 0.0
	if mag > 0.12:
		dir = Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y).normalized()
		spd = 3.2 if mag < 0.7 else 6.5
	velocity.x = lerpf(velocity.x, dir.x * spd, minf(1.0, 12.0 * delta))
	velocity.z = lerpf(velocity.z, dir.z * spd, minf(1.0, 12.0 * delta))
	velocity.y -= 22.0 * delta
	var jump: bool = hud.jump_pressed or Input.is_key_pressed(KEY_SPACE)
	hud.jump_pressed = false
	if jump and is_on_floor():
		velocity.y = 7.0
	move_and_slide()
	speed_now = Vector2(velocity.x, velocity.z).length()
	global_position.x = clampf(global_position.x, -148.0, 148.0)
	global_position.z = clampf(global_position.z, -148.0, 148.0)
	if global_position.y < -40.0:
		global_position = spawn_pos
		velocity = Vector3.ZERO

	_update_lock(delta)

	# timers
	fire_cd -= delta
	lock_t -= delta
	face_cam_t -= delta
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			var need := int(weapon["mag"]) - ammo
			var take := mini(need, reserve)
			ammo += take
			reserve -= take

	# actions
	if hud.reload_pressed:
		hud.reload_pressed = false
		start_reload()
	if hud.grenade_pressed:
		hud.grenade_pressed = false
		if grenades > 0 and lock_t <= 0.0 and reload_t <= 0.0:
			throw_grenade()
	if hud.knife_pressed:
		hud.knife_pressed = false
		if lock_t <= 0.0:
			stab()
	var manual_fire: bool = hud.fire_held or Input.is_key_pressed(KEY_J)
	var want_fire: bool = manual_fire or (Settings.auto_fire and hud.target_locked and reload_t <= 0.0)
	# semi-auto guns (pistol, shotgun...): har goli ke liye button dobara dabana padta hai
	var trigger_ok: bool = bool(weapon["auto"]) or not manual_fire or not fire_was
	if want_fire and trigger_ok and fire_cd <= 0.0 and reload_t <= 0.0 and lock_t <= 0.0:
		if ammo > 0:
			shoot()
		else:
			start_reload()
	fire_was = manual_fire

	# facing
	var face_dir := Vector3.ZERO
	if face_cam_t > 0.0:
		face_dir = Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	elif dir != Vector3.ZERO:
		face_dir = dir
	if face_dir != Vector3.ZERO:
		var target := atan2(-face_dir.x, -face_dir.z)
		holder.rotation.y = lerp_angle(holder.rotation.y, target, minf(1.0, 12.0 * delta))

	# animation
	if lock_t > 0.0:
		play_anim(lock_anim)
	elif reload_t > 0.0:
		play_anim("reload")
	elif face_cam_t > 0.0 and speed_now < 1.0:
		play_anim("fire")
	elif speed_now > 4.5:
		play_anim("run")
	elif speed_now > 0.5:
		play_anim("walk")
	else:
		play_anim("idle")


# crosshair ke saamne dushman ho to target lock (HUD me red cross). 5 ray = mobile par aasaan lock
# 20 baar/sec check hota hai (har frame nahi), taaki phone lag na kare
func _update_lock(delta: float) -> void:
	lock_tick -= delta
	if lock_tick > 0.0:
		return
	lock_tick = 0.05
	var b := cam.global_transform.basis
	var from := cam.global_position
	var found: Node3D = null
	for o in [Vector2(0, 0), Vector2(0.025, 0), Vector2(-0.025, 0), Vector2(0, 0.03), Vector2(0, -0.03)]:
		var d: Vector3 = (-b.z + b.x * o.x + b.y * o.y).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 120.0, 5)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var col = hit["collider"]
			if col is Node3D and (col as Node).is_in_group("enemies"):
				found = col as Node3D
				break
	locked_node = found
	hud.target_locked = found != null


func start_reload() -> void:
	if reload_t > 0.0 or ammo >= int(weapon["mag"]) or reserve <= 0:
		return
	reload_t = float(weapon["reload"])
	Sfx.play2d(get_tree().current_scene, "reload")


func shoot() -> void:
	ammo -= 1
	fire_cd = float(weapon["rate"])
	face_cam_t = 1.3
	shooting_t = 0.25
	var aim := get_aim_point()
	if Settings.aim_assist and is_instance_valid(locked_node):
		var target_chest := locked_node.global_position + Vector3(0, 1.2, 0)
		aim = aim.lerp(target_chest, 0.7)
	var muzzle: Vector3 = gun.get_node("Muzzle").global_position
	var d := aim - muzzle
	if d.length() < 1.5:
		d = -cam.global_transform.basis.z * 10.0
	d = d.normalized()
	var scene := get_tree().current_scene
	var pellets := int(weapon["pellets"])
	var spread := float(weapon["spread"])
	var dmg := float(weapon["damage"])
	for pi in pellets:
		var dd := (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * maxf(spread, 0.004)).normalized()
		var b = BulletS.new()
		b.setup(self, muzzle, dd * 90.0, dmg, 5)
		scene.add_child(b)
	Fx.muzzle_flash(scene, muzzle, true, d)
	Sfx.play2d(scene, "fire", -3.0)
	recoil = minf(recoil + 0.011, 0.14)
	recoil_yaw = clampf(recoil_yaw + randf_range(-0.004, 0.004), -0.03, 0.03)
	add_shake(0.03)
	get_tree().call_group("enemies", "hear", muzzle)


func throw_grenade() -> void:
	grenades -= 1
	Sfx.play2d(get_tree().current_scene, "throw")
	lock_t = 0.9
	lock_anim = "throw"
	face_cam_t = 0.9
	await get_tree().create_timer(0.45).timeout
	if not alive:
		return
	var aim := get_aim_point()
	var start := global_position + Vector3(0, 1.5, 0) + Basis(Vector3.UP, yaw) * Vector3(0.3, 0, -0.6)
	var dir := ((aim - start).normalized() + Vector3.UP * 0.35).normalized()
	var g = GrenadeS.new()
	g.setup(self, start, dir * 15.0)
	get_tree().current_scene.add_child(g)


func stab() -> void:
	lock_t = 0.7
	lock_anim = "knife"
	Sfx.play2d(get_tree().current_scene, "knife")
	_show_knife(true)
	face_cam_t = 0.7
	await get_tree().create_timer(0.3).timeout
	if not alive:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and (e as Node3D).global_position.distance_to(global_position) < 2.4:
			e.take_damage(70.0, global_position)
	await get_tree().create_timer(0.45).timeout
	_show_knife(false)


func take_damage(amount: float, _from_pos: Vector3) -> void:
	if not alive:
		return
	hp -= amount * 0.5
	if hud != null:
		hud.flash_damage()
	var now := Time.get_ticks_msec()
	if hp > 0.0 and now - last_hurt_ms > 400:
		last_hurt_ms = now
		Sfx.play2d(get_tree().current_scene, "hurt")
	if hp <= 0.0:
		hp = 0.0
		alive = false
		Sfx.stop_music(get_tree())
		Sfx.play2d(get_tree().current_scene, "player_death")
		cur_anim = ""
		play_anim("death")
		if hud != null:
			hud.show_message("Tum maare gaye!", 0.0)
			hud.show_restart()


func heal(n: float) -> void:
	hp = minf(max_hp, hp + n)


# ---------------- weapons (shop se khareedi hui guns) ----------------
func give_weapon(id: String) -> void:
	if inv.has(id):
		return
	var e: Dictionary = WeaponDB.get_weapon(id)
	if e.is_empty():
		return
	inv[id] = {"ammo": int(e["mag"]), "reserve": int(e["reserve"])}
	_refresh_slots()


func add_weapon_ammo(id: String, n: int) -> void:
	if id == weapon_id:
		reserve += n
	elif inv.has(id):
		inv[id]["reserve"] = int(inv[id]["reserve"]) + n


func equip(id: String) -> void:
	if not inv.has(id) or id == weapon_id:
		return
	inv[weapon_id] = {"ammo": ammo, "reserve": reserve}
	weapon_id = id
	weapon = WeaponDB.get_weapon(id)
	ammo = int(inv[id]["ammo"])
	reserve = int(inv[id]["reserve"])
	reload_t = 0.0
	fire_cd = 0.25
	_refresh_slots()


# neeche beech me khareedi hui guns ke chhote button (Free Fire jaisa weapon slot). Ek hi gun ho to nahi dikhte
func _make_slots() -> void:
	slot_layer = CanvasLayer.new()
	slot_layer.layer = 17
	add_child(slot_layer)
	_refresh_slots()


func _refresh_slots() -> void:
	for pair in slot_btns:
		(pair[1] as Button).queue_free()
	slot_btns.clear()
	if slot_layer == null:
		return
	var ids: Array = []
	for e in WeaponDB.all():
		if inv.has(e["id"]):
			ids.append(e["id"])
	if ids.size() < 2:
		return
	var w := 150.0
	var gap := 10.0
	var total := ids.size() * w + (ids.size() - 1) * gap
	for i in ids.size():
		var id: String = ids[i]
		var b := Button.new()
		b.text = String(WeaponDB.get_weapon(id).get("name", id)).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_theme_font_size_override("font_size", 22)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.15, 0.6, 0.25, 0.85) if id == weapon_id else Color(0.1, 0.1, 0.14, 0.7)
		sb.set_corner_radius_all(12)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.anchor_left = 0.5
		b.anchor_right = 0.5
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.offset_left = -total * 0.5 + i * (w + gap)
		b.offset_right = b.offset_left + w
		b.offset_top = -84.0
		b.offset_bottom = -26.0
		slot_layer.add_child(b)
		slot_btns.append([id, b])


func add_ammo(n: int) -> void:
	reserve += n


func add_grenades(n: int) -> void:
	grenades += n


func _show_knife(on: bool) -> void:
	if knife_node == null:
		return
	knife_node.visible = on


func add_shake(a: float) -> void:
	shake = maxf(shake, a)


# sar ke upar chhat hai to andar hain
func _indoor() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), global_position + Vector3(0, 5.0, 0), 1, [get_rid()])
	var inside := not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	# andar body chaudi, taaki bandook deewar me na ghuse
	for c in get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D:
			c.shape.radius = 0.55 if inside else float(c.get_meta("r", c.shape.radius))
			if not inside:
				c.set_meta("r", c.shape.radius)
	return inside

func _process(delta: float) -> void:
	if spring_arm != null:
		spring_arm.spring_length = lerpf(spring_arm.spring_length, 7.5 if driving != null else (1.8 if _indoor() else 3.4), minf(1.0, 4.0 * delta))
	if gun != null and driving == null:
		# AIM pose: goli chalate waqt ya dushman par nishana ho to kunda kandhe par; warna READY (seene ke saamne)
		var want_aim := 1.0 if (face_cam_t > 0.0 or shooting_t > 0.0 or hud.target_locked) else 0.0
		aim_k = move_toward(aim_k, want_aim, delta * 6.0)
		var aim_p := clampf(pitch + recoil, -0.7, 0.7)
		var gp := aim_p * aim_k
		var chest := false
		if arm_ik != null:
			var want := 1.0 if (alive and reload_t <= 0.0 and lock_t <= 0.0) else 0.0
			arm_ik.weight = move_toward(arm_ik.weight, want, delta * 10.0)
			arm_ik.aim_pitch = aim_p
			arm_ik.aim_k = aim_k
			chest = arm_ik.weight > 0.5
		CharUtil.update_gun(gun, gp, chest, aim_k)
		var knife_on := knife_node != null and knife_node.visible
		var throwing := lock_t > 0.0 and lock_anim == "throw"
		gun.visible = not knife_on and not throwing
	if cam != null:
		if shake > 0.001:
			cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.12
			cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.12
			shake = maxf(0.0, shake - delta * 2.0)
		else:
			cam.h_offset = 0.0
			cam.v_offset = 0.0


# ---------------- gaadi ----------------

# game shuru hote hi jeep player ke paas (daayen-aage) khadi hoti hai. Pehle se koi gaadi ho to nayi nahi banti.
func _spawn_start_jeep() -> void:
	if not get_tree().get_nodes_in_group("vehicles").is_empty():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	var base := global_position + Vector3(4.5, 0.0, -3.5)
	var pos := base + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(base + Vector3(0, 6.0, 0), base + Vector3(0, -20.0, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		pos = hit["position"] + Vector3(0, 0.6, 0)
	var v := CharacterBody3D.new()
	v.set_script(VehicleS)
	v.rotation.y = 0.6
	get_parent().add_child(v)
	v.global_position = pos


var exiting := false
var enter_t := 0.0
var car_state := ""           # "", "enter", "blend", "drive", "exit"
var ca_t := 0.0
var ca_len := 0.0
var ca_anim_len := 1.0
var ca_D := Vector3.ZERO
var ca_E0 := Vector3.ZERO
var ca_E1 := Vector3.ZERO
var ca_delta := 0.0
var ca_off := Vector3.ZERO
var ca_y0 := 0.0
var ca_y1 := 0.0
var lleg_bone := -1
var real_drive := false
var rleg_bone := -1
var enter_from := Vector3.ZERO
var enter_hop := false
var sit_frozen := false
var enter_len := 0.0
var enter_comp := false
var enter_end_rel := Vector3.ZERO
var skel_ref: Skeleton3D = null
var hips_bone := -1


# GAADI/UTRO button: HUD par nirbhar nahi, player khud banata hai (isliye hamesha dikhega)
func _make_use_button() -> void:
	use_layer = CanvasLayer.new()
	use_layer.layer = 20
	add_child(use_layer)
	use_btn = Button.new()
	use_btn.text = "GAADI"
	use_btn.focus_mode = Control.FOCUS_NONE
	use_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	use_btn.anchor_left = 1.0
	use_btn.anchor_right = 1.0
	use_btn.offset_left = -270.0
	use_btn.offset_right = -130.0
	use_btn.offset_top = 150.0
	use_btn.offset_bottom = 215.0
	use_btn.add_theme_font_size_override("font_size", 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.6, 0.2, 0.8)
	sb.set_corner_radius_all(14)
	use_btn.add_theme_stylebox_override("normal", sb)
	use_btn.add_theme_stylebox_override("hover", sb)
	use_btn.add_theme_stylebox_override("pressed", sb)
	use_btn.visible = false
	use_layer.add_child(use_btn)


func _set_use_button(on: bool, text: String) -> void:
	if use_btn == null:
		return
	use_btn.visible = on
	use_btn.text = text
	if not on:
		use_flag = false


# GTA/mobile racing jaisa control: baayen taraf < > (steering), daayen taraf GAS aur BRAKE
func _make_drive_ui() -> void:
	drive_layer = CanvasLayer.new()
	drive_layer.layer = 19
	drive_layer.visible = false
	add_child(drive_layer)
	_drive_btn("left", "<", true, -1, Color(0.2, 0.2, 0.25, 0.75), 50.0, 210.0)
	_drive_btn("right", ">", true, -1, Color(0.2, 0.2, 0.25, 0.75), 240.0, 400.0)
	_drive_btn("brake", "BRAKE", false, 1, Color(0.8, 0.15, 0.15, 0.78), -470.0, -300.0)
	_drive_btn("gas", "GAS", false, 1, Color(0.15, 0.65, 0.2, 0.8), -270.0, -80.0)


func _drive_btn(key: String, text: String, from_left: bool, _unused: int, col: Color, x0: float, x1: float) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := 0.0 if from_left else 1.0
	b.anchor_left = a
	b.anchor_right = a
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = x0
	b.offset_right = x1
	b.offset_top = -280.0
	b.offset_bottom = -110.0
	b.add_theme_font_size_override("font_size", 40 if text.length() == 1 else 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(24)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	drive_layer.add_child(b)
	drive_btns[key] = b


func _driving_ui(on: bool) -> void:
	if drive_layer != null:
		drive_layer.visible = on
	if not on:
		drive_touch.clear()
		steer_val = 0.0
	if hud != null and hud.has_method("set_driving_ui"):
		hud.set_driving_ui(on)


func _drive_held(key: String) -> bool:
	return drive_touch.values().has(key)


func _drive_hit(pos: Vector2) -> String:
	for k in drive_btns:
		var b: Button = drive_btns[k]
		if b.get_global_rect().grow(18.0).has_point(pos):
			return String(k)
	return ""


func _input(event: InputEvent) -> void:
	if slot_layer != null and slot_layer.visible and event is InputEventScreenTouch and event.pressed:
		for pair in slot_btns:
			var sbtn: Button = pair[1]
			if sbtn.get_global_rect().grow(6.0).has_point(event.position):
				equip(String(pair[0]))
				return
	if use_btn != null and use_btn.visible and event is InputEventScreenTouch and event.pressed:
		if use_btn.get_global_rect().grow(16.0).has_point(event.position):
			use_flag = true
	if drive_layer != null and drive_layer.visible:
		if event is InputEventScreenTouch:
			if event.pressed:
				var k := _drive_hit(event.position)
				if k != "":
					drive_touch[event.index] = k
			else:
				drive_touch.erase(event.index)
		elif event is InputEventScreenDrag:
			var k2 := _drive_hit(event.position)
			if k2 != "":
				drive_touch[event.index] = k2
			else:
				drive_touch.erase(event.index)


func _vehicle_logic(delta: float) -> void:
	if slot_layer != null:
		slot_layer.visible = driving == null and not shop_open and alive
	if driving == null:
		near_vehicle = null
		if drive_layer != null and drive_layer.visible:
			_driving_ui(false)
		if holder.rotation.x != 0.0 or holder.rotation.z != 0.0:
			holder.rotation.x = 0.0
			holder.rotation.z = 0.0
		var best := 4.5
		for v in get_tree().get_nodes_in_group("vehicles"):
			var d: float = (v as Node3D).global_position.distance_to(global_position)
			if d < best:
				best = d
				near_vehicle = v
		_set_use_button(near_vehicle != null, "GAADI")
		if use_flag:
			use_flag = false
			if near_vehicle != null:
				_enter_vehicle(near_vehicle)
		return
	# baithne / utarne ka animation chal raha ho to wahi sab sambhalta hai
	if _car_anim_step(delta):
		return
	# gaadi me hain: seat par rakho, gaadi ki disha me muh
	var sit := ap != null and (ap.has_animation("car_idle") or ap.has_animation("car_drive"))
	global_position = driving.seat_global()
	if real_drive and car_state == "drive":
		global_position = driving.hips_global() - driving.vis.global_transform.basis.orthonormalized() * ca_D
	if enter_hop and enter_t > 0.0 and enter_len > 0.0:
		var eh := smoothstep(0.0, 1.0, 1.0 - enter_t / enter_len)
		global_position = enter_from.lerp(driving.seat_global(), eh) + Vector3(0, sin(eh * PI) * 0.45, 0)
	# baithne ke animation me character darwaze (baayen) se seat tak aaye, hips ka khisakna sahi ho
	if enter_comp and enter_t > 0.0 and enter_len > 0.0:
		var e := smoothstep(0.0, 1.0, 1.0 - enter_t / enter_len)
		var left: Vector3 = -driving.global_transform.basis.x
		left.y = 0.0
		global_position += left.normalized() * 0.9 * (1.0 - e) + (enter_end_rel - _hips_rel())
	velocity = Vector3.ZERO
	var f: Vector3 = -driving.global_transform.basis.z
	holder.rotation.y = atan2(-f.x, -f.z)
	# driver gaadi ke saath jhukta hai (dhalaan par seedha khada nahi rehta), isliye uski body gaadi ke dikhne wale hisse ke jaisi
	holder.global_transform = Transform3D(driving.vis.global_transform.basis.orthonormalized(), holder.global_position)
	if DRIVE_IK and arm_ik != null and sit:
		arm_ik.weight = move_toward(arm_ik.weight, 1.0, 4.0 * delta)
		arm_ik.leg_weight = move_toward(arm_ik.leg_weight, 1.0, 4.0 * delta)
	if exiting:
		driving.drive_input(0.0, 0.0, true)
		cam_pivot.rotation = Vector3(pitch, yaw, 0)
		return
	_set_use_button(true, "UTRO")
	if use_flag:
		use_flag = false
		_exit_vehicle()
		return
	# GTA jaisa: GAS = aage, BRAKE = rukna (ruk jaye to peeche), < > = mudna
	var gas := _drive_held("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brk := _drive_held("brake") or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SPACE)
	var st_t := 0.0
	if _drive_held("right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		st_t += 1.0
	if _drive_held("left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		st_t -= 1.0
	steer_val = move_toward(steer_val, st_t, 5.0 * delta)
	var thr := 0.0
	var brake_on := false
	if gas:
		thr = 1.0
	elif brk:
		if driving.speed > 0.8:
			brake_on = true
		else:
			thr = -1.0
	driving.drive_input(thr, steer_val, brake_on)
	if sit:
		if enter_t > 0.0:
			enter_t -= delta
		if not sit_frozen:
			_freeze_sit_pose()
	# camera dheere se gaadi ke peeche aa jata hai (swipe karo to apni marzi se ghumao)
	if driving.speed > 4.0 and look_buf.length() < 1.0:
		yaw = lerp_angle(yaw, atan2(-f.x, -f.z), minf(1.0, 1.4 * delta))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)


# hips ki jagah (player ke origin se, sirf zameen par) - baithne ke animation ka khisakna naapne ke liye
func _hips_rel() -> Vector3:
	if skel_ref == null or hips_bone < 0:
		return Vector3.ZERO
	var w: Vector3 = skel_ref.global_transform * skel_ref.get_bone_global_pose(hips_bone).origin
	var r := w - global_position
	r.y = 0.0
	return r


func _real_anims_ok() -> bool:
	if ap == null or skel_ref == null or hips_bone < 0 or lleg_bone < 0 or rleg_bone < 0:
		return false
	return ap.has_animation("car_enter") and ap.has_animation("car_drive") and ap.has_animation("car_exit")


# animation ke ek pal par: [hips ki jagah (holder ke hisaab se), character ka muh kis disha me (yaw)]
func _measure_pose(anim_name: String, t: float) -> Array:
	ap.play(anim_name, 0.0)
	ap.seek(t, true)
	var hw: Vector3 = skel_ref.global_transform * skel_ref.get_bone_global_pose(hips_bone).origin
	var lw: Vector3 = skel_ref.global_transform * skel_ref.get_bone_global_pose(lleg_bone).origin
	var rw: Vector3 = skel_ref.global_transform * skel_ref.get_bone_global_pose(rleg_bone).origin
	var hl: Vector3 = holder.global_transform.affine_inverse() * hw
	var lat: Vector3 = holder.global_transform.basis.inverse() * (lw - rw)
	lat.y = 0.0
	var fwd := lat.cross(Vector3.UP)
	return [hl, atan2(fwd.x, fwd.z)]


func _ground_y(p: Vector3, excl: RID, fallback: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p + Vector3(0, -8.0, 0), 1)
	q.exclude = [excl]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return fallback
	return h["position"].y


func _enter_vehicle(v) -> void:
	driving = v
	exiting = false
	car_state = ""
	real_drive = false
	collision_layer = 0
	collision_mask = 0
	_driving_ui(true)
	v.set_driver(true)
	if spring_arm != null:
		spring_arm.add_excluded_object(v.get_rid())
	# baithne ki animation ho to character dikhega, nahi to chhup jayega
	var sit := ap != null and (ap.has_animation("car_idle") or ap.has_animation("car_drive"))
	holder.visible = sit
	sit_frozen = false
	enter_hop = false
	enter_comp = false
	enter_t = 0.0
	if sit:
		if gun != null:
			gun.visible = false
		if knife_node != null:
			knife_node.visible = false
		cur_anim = ""
		enter_from = global_position
		if arm_ik != null:
			arm_ik.weight = 0.0
			arm_ik.leg_weight = 0.0
			if DRIVE_IK:
				arm_ik.use_vehicle(v)
		if _real_anims_ok():
			_start_real_enter(v)
		else:
			# animation files poori na ho: chhota 'kood ke baithna'
			enter_len = 0.5
			enter_t = 0.5
			enter_hop = true
			_freeze_sit_pose()
	hud.show_message("GAS = chalao, BRAKE = rukna, UTRO = nikalna", 3.0)


# car_enter ko jeep ke hisaab se fit karo: animation ka aakhri pal = car_drive wala baithne ka pose, usi seat par
func _start_real_enter(v) -> void:
	var anim_len: float = ap.get_animation("car_enter").length
	var d := _measure_pose("car_drive", 0.0)
	var e1 := _measure_pose("car_enter", anim_len)
	var e0 := _measure_pose("car_enter", 0.0)
	ca_D = d[0]
	ca_E0 = e0[0]
	ca_E1 = e1[0]
	ca_delta = float(d[1]) - float(e1[1])
	var vb: Basis = v.vis.global_transform.basis.orthonormalized()
	var rh := vb * Basis(Vector3.UP, ca_delta)
	var pos0: Vector3 = v.hips_global() - rh * ca_E1
	var start_w := pos0 + rh * ca_E0
	ca_off = Vector3(enter_from.x - start_w.x, 0.0, enter_from.z - start_w.z)
	ca_y0 = enter_from.y
	ca_anim_len = anim_len
	ca_len = anim_len / ANIM_SPEED
	ca_t = 0.0
	car_state = "enter"
	real_drive = true
	ap.speed_scale = ANIM_SPEED
	ap.play("car_enter", 0.0)
	cur_anim = "car_enter"


# car_exit ko jeep ke hisaab se fit karo: animation seat se shuru hoke jeep ke baayen taraf zameen par khatam hota hai
func _start_real_exit(v) -> void:
	var anim_len: float = ap.get_animation("car_exit").length
	var d := _measure_pose("car_drive", 0.0)
	var x0 := _measure_pose("car_exit", 0.0)
	var x1 := _measure_pose("car_exit", anim_len)
	ca_D = d[0]
	ca_E0 = x0[0]
	ca_E1 = x1[0]
	ca_delta = float(d[1]) - float(x0[1])
	var vb: Basis = v.vis.global_transform.basis.orthonormalized()
	var rx := vb * Basis(Vector3.UP, ca_delta)
	var pos0: Vector3 = v.hips_global() - rx * ca_E0
	var end_w := pos0 + rx * ca_E1
	ca_y1 = _ground_y(end_w, v.get_rid(), v.global_position.y)
	ca_anim_len = anim_len
	ca_len = anim_len / ANIM_SPEED
	ca_t = 0.0
	car_state = "exit"
	_set_use_button(false, "")
	ap.speed_scale = ANIM_SPEED
	ap.play("car_exit", 0.0)
	cur_anim = "car_exit"


# enter / blend / exit ke dauran har frame. true = abhi animation chal rahi hai (baaki control band)
func _car_anim_step(delta: float) -> bool:
	if car_state == "" or car_state == "drive":
		return false
	var v = driving
	var vb: Basis = v.vis.global_transform.basis.orthonormalized()
	v.drive_input(0.0, 0.0, true)
	cam_pivot.rotation = Vector3(pitch, yaw, 0)
	velocity = Vector3.ZERO
	ca_t += delta
	var h_star: Vector3 = v.hips_global()
	var drive_o: Vector3 = h_star - vb * ca_D
	var p := clampf(ap.current_animation_position / ca_anim_len, 0.0, 1.0)
	if car_state == "enter":
		var rh := vb * Basis(Vector3.UP, ca_delta)
		var pos: Vector3 = h_star - rh * ca_E1
		# zameen se jeep ke floor tak uthna: animation ke 'pair chadhane' wale hisse me
		pos.y = lerpf(ca_y0, pos.y, smoothstep(0.45, 0.68, p))
		var k := 1.0 - smoothstep(0.0, 1.0, ca_t / 0.35)
		global_position = pos + ca_off * k
		holder.global_transform = Transform3D(rh, global_position)
		if p >= 0.995 or ca_t >= ca_len + 0.4:
			car_state = "blend"
			ca_t = 0.0
			ap.speed_scale = 1.0
			ap.play("car_drive", 0.3)
			cur_anim = "car_drive"
		return true
	if car_state == "blend":
		var f := smoothstep(0.0, 1.0, ca_t / 0.35)
		var rh_end := vb * Basis(Vector3.UP, ca_delta)
		var pos_end: Vector3 = h_star - rh_end * ca_E1
		var rb := vb * Basis(Vector3.UP, ca_delta * (1.0 - f))
		global_position = pos_end.lerp(drive_o, f)
		holder.global_transform = Transform3D(rb, global_position)
		if ca_t >= 0.35:
			car_state = "drive"
			ap.pause()
			sit_frozen = true
		return true
	if car_state == "exit":
		var rx := vb * Basis(Vector3.UP, ca_delta)
		var pos3: Vector3 = h_star - rx * ca_E0
		pos3.y = lerpf(pos3.y, ca_y1, smoothstep(0.33, 0.52, p))
		global_position = pos3
		holder.global_transform = Transform3D(rx, global_position)
		if p >= 0.995 or ca_t >= ca_len + 0.4:
			var hw: Vector3 = pos3 + rx * ca_E1
			_complete_exit(Vector3(hw.x, ca_y1, hw.z), rx.get_euler().y)
		return true
	return false


# baithe hue pose ko ek frame par rok do (sirf purane 'kood ke baithna' wale raste me)
func _freeze_sit_pose() -> void:
	if ap == null:
		return
	var nm := "car_idle" if ap.has_animation("car_idle") else "car_drive"
	if not ap.has_animation(nm):
		return
	ap.play(nm, 0.0)
	ap.seek(0.0, true)
	ap.pause()
	cur_anim = nm
	sit_frozen = true


func _exit_vehicle() -> void:
	if driving == null or car_state == "exit" or car_state == "enter" or car_state == "blend":
		return
	var v = driving
	if car_state == "drive" and _real_anims_ok() and holder.visible:
		_start_real_exit(v)
		return
	# animation na ho to seedha jeep ke baayen taraf zameen par
	var pos: Vector3 = global_position
	if is_instance_valid(v):
		var side: Vector3 = -v.global_transform.basis.x
		pos = v.global_position + side * 2.6 + Vector3(0, 2.0, 0)
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 4, 0), pos + Vector3(0, -10, 0), 1)
		q.exclude = [v.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pos = hit["position"] + Vector3(0, 0.2, 0)
	_complete_exit(pos, holder.rotation.y)


# bahar aane ka aakhri kaam (animation ke baad ya seedha): control wapas player ko
func _complete_exit(end_pos: Vector3, face_yaw: float) -> void:
	var v = driving
	driving = null
	_driving_ui(false)  # sabse pehle, taaki buttons kabhi atke nahi
	car_state = ""
	real_drive = false
	exiting = false
	collision_layer = 2
	collision_mask = 1
	holder.visible = true
	holder.rotation = Vector3(0.0, face_yaw, 0.0)
	global_position = end_pos + Vector3(0, 0.1, 0)
	sit_frozen = false
	enter_hop = false
	enter_comp = false
	if arm_ik != null:
		if arm_ik.has_method("use_gun"):
			arm_ik.use_gun()
		arm_ik.weight = 0.0
	if ap != null:
		ap.speed_scale = 1.0
		if ap.has_animation("idle"):
			ap.play("idle", 0.0)
			cur_anim = "idle"
		else:
			cur_anim = ""
	else:
		cur_anim = ""
	_driving_ui(false)
	hud.fire_held = false
	if is_instance_valid(v):
		v.set_driver(false)
		if spring_arm != null:
			spring_arm.remove_excluded_object(v.get_rid())
	velocity = Vector3.ZERO
