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

var hud = null
var hp := 500.0
var max_hp := 500.0
var ammo := 30
var reserve := 90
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
	var mdl := holder.get_node_or_null("Model") as Node3D
	if mdl != null:
		var sk := CharUtil.find_skeleton(mdl)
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
			var need := 30 - ammo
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
	var want_fire: bool = hud.fire_held or Input.is_key_pressed(KEY_J) or (Settings.auto_fire and hud.target_locked and reload_t <= 0.0)
	if want_fire and fire_cd <= 0.0 and reload_t <= 0.0 and lock_t <= 0.0:
		if ammo > 0:
			shoot()
		else:
			start_reload()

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
	if reload_t > 0.0 or ammo >= 30 or reserve <= 0:
		return
	reload_t = 1.8
	Sfx.play2d(get_tree().current_scene, "reload")


func shoot() -> void:
	ammo -= 1
	fire_cd = 0.12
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
	d += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.004
	d = d.normalized()
	var b = BulletS.new()
	b.setup(self, muzzle, d * 90.0, 60.0, 5)
	var scene := get_tree().current_scene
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


func _process(delta: float) -> void:
	if spring_arm != null:
		spring_arm.spring_length = lerpf(spring_arm.spring_length, 7.5 if driving != null else 3.4, minf(1.0, 4.0 * delta))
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


func _driving_ui(on: bool) -> void:
	if hud != null and hud.has_method("set_driving_ui"):
		hud.set_driving_ui(on)


func _input(event: InputEvent) -> void:
	if use_btn != null and use_btn.visible and event is InputEventScreenTouch and event.pressed:
		if use_btn.get_global_rect().grow(16.0).has_point(event.position):
			use_flag = true


func _vehicle_logic(delta: float) -> void:
	if driving == null:
		near_vehicle = null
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
	# gaadi me hain: seat par rakho, gaadi ki disha me muh
	var sit := ap != null and ap.has_animation("car_drive")
	global_position = driving.seat_global()
	velocity = Vector3.ZERO
	var f: Vector3 = -driving.global_transform.basis.z
	holder.rotation.y = atan2(-f.x, -f.z)
	if exiting:
		driving.drive_input(0.0, 0.0, true)
		cam_pivot.rotation = Vector3(pitch, yaw, 0)
		return
	_set_use_button(true, "UTRO")
	if use_flag:
		use_flag = false
		_exit_vehicle()
		return
	var mv: Vector2 = hud.move_vec
	var kb := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if kb.length() > 0.1:
		mv = kb
	var braking: bool = hud.fire_held or Input.is_key_pressed(KEY_SPACE)
	driving.drive_input(-mv.y, mv.x, braking)
	if sit:
		if enter_t > 0.0:
			enter_t -= delta
		else:
			var parked := absf(driving.speed) < 0.6 and ap.has_animation("car_idle")
			play_anim("car_idle" if parked else "car_drive")
	# camera dheere se gaadi ke peeche aa jata hai (swipe karo to apni marzi se ghumao)
	if driving.speed > 4.0 and look_buf.length() < 1.0:
		yaw = lerp_angle(yaw, atan2(-f.x, -f.z), minf(1.0, 1.4 * delta))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)


func _enter_vehicle(v) -> void:
	driving = v
	exiting = false
	collision_layer = 0
	collision_mask = 0
	_driving_ui(true)
	v.set_driver(true)
	if spring_arm != null:
		spring_arm.add_excluded_object(v.get_rid())
	# baithne ki animation ho to character dikhega, nahi to chhup jayega
	var sit := ap != null and ap.has_animation("car_drive")
	holder.visible = sit
	if sit:
		if gun != null:
			gun.visible = false
		if knife_node != null:
			knife_node.visible = false
		if arm_ik != null:
			arm_ik.weight = 0.0
		cur_anim = ""
		enter_t = 0.0
		if ap.has_animation("car_enter"):
			play_anim("car_enter")
			enter_t = ap.get_animation("car_enter").length
	hud.show_message("Joystick se chalao, BRAKE = rukna, UTRO = nikalna", 3.0)


func _exit_vehicle() -> void:
	if exiting:
		return
	var v = driving
	if ap != null and holder.visible and ap.has_animation("car_exit"):
		exiting = true
		cur_anim = ""
		play_anim("car_exit")
		await get_tree().create_timer(minf(ap.get_animation("car_exit").length, 1.2)).timeout
		exiting = false
	driving = null
	collision_layer = 2
	collision_mask = 1
	holder.visible = true
	cur_anim = ""
	_driving_ui(false)
	hud.fire_held = false
	if is_instance_valid(v):
		v.set_driver(false)
		if spring_arm != null:
			spring_arm.remove_excluded_object(v.get_rid())
		var side: Vector3 = -v.global_transform.basis.x
		var pos: Vector3 = v.global_position + side * 2.6 + Vector3(0, 2.0, 0)
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 4, 0), pos + Vector3(0, -10, 0), 1)
		q.exclude = [v.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pos = hit["position"] + Vector3(0, 0.2, 0)
		global_position = pos
	velocity = Vector3.ZERO
