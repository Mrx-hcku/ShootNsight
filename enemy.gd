extends CharacterBody3D
# Dushman AI: patrol, alert, chase, attack, cover, flank, grenade

const CharUtil = preload("res://char_util.gd")
const Fx = preload("res://fx.gd")
const Sfx = preload("res://sfx.gd")
const BulletS = preload("res://bullet.gd")
const GrenadeS = preload("res://grenade.gd")

signal died(slot)

enum S { PATROL, ALERT, CHASE, ATTACK, COVER, FLANK, DEAD }

var role := "soldier"
var slot = null
var player = null
var main = null
var home := Vector3.ZERO

var hp := 60.0
var max_hp := 60.0
var state: int = S.PATROL
var scl := 1.0
var spd_walk := 1.8
var spd_run := 4.6
var vis_range := 50.0
var fire_range := 32.0
var dmg := 6.0
var spread := 0.03
var burst_size := 3
var burst_gap := 1.5
var can_nade := true
var bullet_color := Color(1.0, 0.8, 0.3)

var holder: Node3D
var ap: AnimationPlayer
var gun: Node3D
var knife_node: Node3D = null
var melee_dmg := 15.0

var want_dir := Vector3.ZERO
var want_speed := 0.0
var face_pos := Vector3.ZERO
var has_face := false

var wp := Vector3.ZERO
var state_t := 0.0
var think_t := 0.0
var lost_t := 0.0
var can_see := false
var last_seen := Vector3.ZERO
var shot_cd := 1.0
var burst_left := 0
var grenade_cd := 8.0
var strafe_dir := 1.0
var strafe_t := 0.0
var cover_pos := Vector3.ZERO
var cover_wait := 0.0
var cover_cd := 0.0
var use_flank := false
var flank_pos := Vector3.ZERO
var lock_t := 0.0
var lock_anim := ""
var cur_anim := ""
var moving := 0.0
var path := PackedVector3Array()
var path_t := 0.0


func _ready() -> void:
	# role ke hisaab se stats
	if role == "rusher":
		hp = 50.0
		spd_run = 6.2
		can_nade = false
		dmg = 12.0
		melee_dmg = 18.0
	elif role == "sniper":
		hp = 40.0
		vis_range = 85.0
		fire_range = 70.0
		dmg = 14.0
		spread = 0.006
		burst_size = 1
		burst_gap = 2.5
		can_nade = false
	elif role == "heavy":
		hp = 160.0
		scl = 1.2
		spd_run = 3.4
		dmg = 7.0
		spread = 0.04
	elif role == "boss":
		hp = 600.0
		scl = 1.35
		spd_run = 4.2
		dmg = 10.0
		spread = 0.02
		burst_size = 4
		burst_gap = 1.2
		vis_range = 70.0
		fire_range = 45.0
		bullet_color = Color(1.0, 0.2, 0.2)
	max_hp = hp

	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(55.0)

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35 * scl
	cap.height = 1.8 * scl
	cs.shape = cap
	cs.position.y = 0.9 * scl
	add_child(cs)

	var path := "res://assets/characters/enemy_soldier.fbx"
	if role == "boss":
		path = "res://assets/characters/boss.fbx"
	var b := CharUtil.build(path, 1.8 * scl)
	holder = b["holder"]
	ap = b["ap"]
	add_child(holder)
	if role != "boss":
		gun = CharUtil.add_gun(holder, 0.95 * scl, Vector3(0.2 * scl, 1.25 * scl, -0.3 * scl))
	var kidx := 2
	if role == "soldier" and randf() < 0.5:
		kidx = 5
	elif role == "heavy":
		kidx = 1
	elif role == "sniper":
		kidx = 0
	elif role == "rusher":
		kidx = 6
	elif role == "boss":
		kidx = 4
	knife_node = CharUtil.add_knife(holder, kidx, 0.35 * scl)
	_show_knife(false)
	holder.rotation.y = randf() * TAU
	wp = global_position
	state_t = randf() * 3.0


func hear(pos: Vector3) -> void:
	if state == S.PATROL and global_position.distance_to(pos) < 60.0:
		alert_to(pos)


func alert_to(pos: Vector3) -> void:
	if state == S.PATROL:
		state = S.ALERT
		last_seen = pos
		state_t = 0.0


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _perceive() -> void:
	can_see = false
	if player == null or not player.alive:
		return
	var eye := global_position + Vector3(0, 1.6 * scl, 0)
	var tgt: Vector3 = player.global_position + Vector3(0, 1.2, 0)
	var to := tgt - eye
	var dist := to.length()
	if dist < vis_range:
		var flat := Vector3(to.x, 0, to.z)
		var fwd := -holder.global_transform.basis.z
		var engaged := state == S.CHASE or state == S.ATTACK or state == S.COVER or state == S.FLANK
		if engaged or dist < 8.0 or fwd.angle_to(flat) < deg_to_rad(80.0):
			var q := PhysicsRayQueryParameters3D.create(eye, tgt, 1)
			can_see = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if can_see:
		last_seen = player.global_position
		lost_t = 0.0
		if state == S.PATROL or state == S.ALERT:
			_spot()
	else:
		lost_t += 0.2


func _spot() -> void:
	# squad ko batao, ek ko flank pe bhejo
	var mates: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and is_instance_valid(e) and (e as Node3D).global_position.distance_to(global_position) < 35.0:
			e.alert_to(player.global_position)
			if e.role == "soldier":
				mates.append(e)
	if mates.size() > 0 and role == "soldier":
		var pick = mates[randi() % mates.size()]
		pick.use_flank = true
	_engage()


func _engage() -> void:
	state_t = 0.0
	if role == "rusher":
		state = S.CHASE
	elif role == "sniper":
		state = S.ATTACK
	elif use_flank:
		use_flank = false
		_start_flank()
	elif hp < max_hp * 0.4 and _find_cover():
		state = S.COVER
	else:
		state = S.ATTACK


func _start_flank() -> void:
	var away: Vector3 = global_position - player.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.FORWARD
	away = away.normalized()
	var side := 1.0 if randf() < 0.5 else -1.0
	flank_pos = player.global_position + away.rotated(Vector3.UP, side * 1.2) * 18.0
	flank_pos.x = clampf(flank_pos.x, -145.0, 145.0)
	flank_pos.z = clampf(flank_pos.z, -145.0, 145.0)
	state = S.FLANK
	state_t = 0.0


func _find_cover() -> bool:
	if main == null or player == null or cover_cd > 0.0:
		return false
	var best := 999.0
	var found := false
	for cp in main.cover_points:
		var c: Vector3 = cp
		var away: Vector3 = c - player.global_position
		away.y = 0.0
		if away.length() < 0.1:
			continue
		var hide: Vector3 = c + away.normalized() * 1.4
		var d := _flat_dist(global_position, hide)
		if d < 30.0 and d < best:
			best = d
			cover_pos = hide
			found = true
	if found:
		cover_wait = 0.0
	return found


func _move_to(pos: Vector3, speed: float) -> void:
	var d := pos - global_position
	d.y = 0.0
	if d.length() < 0.3:
		return
	var step := _nav_step(pos)
	if step != Vector3.ZERO:
		want_dir = step  # raasta darwaze se ghoom kar
	else:
		want_dir = _avoid(d.normalized())
	want_speed = speed


# navmesh par ho to agle mod ki disha, warna ZERO
func _nav_step(pos: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.ZERO
	if path_t <= 0.0:
		path_t = 0.4
		path = PackedVector3Array()
		var near := NavigationServer3D.map_get_closest_point(map, global_position)
		if _flat_dist(near, global_position) < 0.9 and absf(near.y - global_position.y) < 1.2:
			path = NavigationServer3D.map_get_path(map, global_position, pos, true)
	if path.size() == 0 or _flat_dist(path[path.size() - 1], global_position) < 0.8:
		return Vector3.ZERO
	for p in path:
		if _flat_dist(p, global_position) > 0.5:
			var to: Vector3 = p - global_position
			to.y = 0.0
			return to.normalized()
	return Vector3.ZERO


func _avoid(d: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var o := global_position + Vector3(0, 1.1, 0)
	for ang in [0.0, 0.9, -0.9, 1.7, -1.7]:
		var dd := d.rotated(Vector3.UP, float(ang))
		var q := PhysicsRayQueryParameters3D.create(o, o + dd * 1.4, 1)
		if space.intersect_ray(q).is_empty():
			return dd
	return d


func _face(pos: Vector3) -> void:
	face_pos = pos
	has_face = true


func _physics_process(delta: float) -> void:
	if state == S.DEAD:
		velocity.y -= 22.0 * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if player == null:
		return

	lock_t -= delta
	path_t -= delta
	shot_cd -= delta
	grenade_cd -= delta
	cover_cd -= delta
	state_t += delta
	think_t -= delta
	want_dir = Vector3.ZERO
	want_speed = 0.0
	has_face = false
	if think_t <= 0.0:
		think_t = 0.2
		_perceive()

	var pp: Vector3 = player.global_position
	var dist := _flat_dist(global_position, pp)

	if state == S.PATROL:
		if wp == Vector3.ZERO or _flat_dist(wp, global_position) < 1.5 or state_t > 8.0:
			var a := randf() * TAU
			wp = home + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 12.0)
			state_t = 0.0
		_move_to(wp, spd_walk)
	elif state == S.ALERT:
		_move_to(last_seen, spd_run)
		if _flat_dist(global_position, last_seen) < 2.5 or state_t > 10.0:
			state = S.PATROL
			state_t = 0.0
			wp = Vector3.ZERO
	elif state == S.CHASE:
		_move_to(last_seen, spd_run)
		if role == "rusher":
			if dist < 1.9:
				_face(pp)
				want_speed = 0.0
				if shot_cd <= 0.0 and lock_t <= 0.0 and player.alive:
					_melee()
		elif can_see and dist < fire_range * 0.8:
			state = S.ATTACK
			state_t = 0.0
		if lost_t > 6.0:
			state = S.ALERT
			state_t = 0.0
	elif state == S.ATTACK:
		_face(pp)
		strafe_t -= delta
		if strafe_t <= 0.0:
			strafe_t = randf_range(1.0, 2.5)
			strafe_dir = 1.0 if randf() < 0.5 else -1.0
		var to_p := Vector3(pp.x - global_position.x, 0, pp.z - global_position.z).normalized()
		if dist > fire_range * 0.8:
			_move_to(pp, spd_run)
		elif role == "sniper":
			if dist < 25.0:
				want_dir = _avoid(-to_p)
				want_speed = spd_run
		elif dist < 9.0:
			want_dir = _avoid(-to_p)
			want_speed = spd_walk
		else:
			want_dir = _avoid(to_p.rotated(Vector3.UP, PI * 0.5 * strafe_dir))
			want_speed = spd_walk
		if not can_see and lost_t > 2.5:
			state = S.CHASE
			state_t = 0.0
		# burst fire (bahut paas ho to knife)
		if dist < 2.3 and shot_cd <= 0.0 and lock_t <= 0.0:
			_melee()
		elif (can_see or lost_t < 1.0) and shot_cd <= 0.0 and lock_t <= 0.0:
			if burst_left <= 0:
				burst_left = burst_size
			_shoot()
			burst_left -= 1
			shot_cd = 0.14 if burst_left > 0 else randf_range(burst_gap, burst_gap + 1.0)
		# grenade
		if can_nade and grenade_cd <= 0.0 and dist > 9.0 and dist < 26.0 and (not can_see or player.speed_now < 1.0):
			_throw_grenade()
			grenade_cd = randf_range(10.0, 16.0)
		# kam health -> cover
		if hp < max_hp * 0.35 and (role == "soldier" or role == "heavy") and _find_cover():
			state = S.COVER
			state_t = 0.0
	elif state == S.COVER:
		_face(pp)
		if _flat_dist(global_position, cover_pos) > 1.0:
			_move_to(cover_pos, spd_run)
		else:
			cover_wait += delta
			if cover_wait > 2.5:
				cover_cd = 8.0
				state = S.ATTACK
				state_t = 0.0
	elif state == S.FLANK:
		_move_to(flank_pos, spd_run)
		if _flat_dist(global_position, flank_pos) < 3.0 or state_t > 7.0 or (can_see and dist < fire_range * 0.6):
			state = S.ATTACK
			state_t = 0.0

	_apply_motion(delta)
	_update_anim()


func _apply_motion(delta: float) -> void:
	var v := want_dir * want_speed
	velocity.x = lerpf(velocity.x, v.x, minf(1.0, 10.0 * delta))
	velocity.z = lerpf(velocity.z, v.z, minf(1.0, 10.0 * delta))
	velocity.y -= 22.0 * delta
	move_and_slide()
	moving = Vector2(velocity.x, velocity.z).length()
	var d := Vector3.ZERO
	if has_face:
		d = face_pos - global_position
	elif moving > 0.3:
		d = Vector3(velocity.x, 0, velocity.z)
	d.y = 0.0
	if d.length() > 0.01:
		holder.rotation.y = lerp_angle(holder.rotation.y, atan2(-d.x, -d.z), minf(1.0, 10.0 * delta))


func _play(n: String) -> void:
	if ap == null or n == cur_anim:
		return
	if ap.has_animation(n):
		ap.play(n, 0.15)
		cur_anim = n


func _update_anim() -> void:
	if lock_t > 0.0:
		_play(lock_anim)
	elif moving > 3.3:
		_play("run")
	elif moving > 0.5:
		_play("walk")
	elif state == S.ATTACK and can_see and role != "rusher":
		_play("fire")
	else:
		_play("idle")


func muzzle_pos() -> Vector3:
	if gun != null:
		return gun.get_node("Muzzle").global_position
	var fwd := -holder.global_transform.basis.z
	return global_position + Vector3(0, 1.5 * scl, 0) + fwd * 0.7


func _shoot() -> void:
	var m := muzzle_pos()
	var tgt: Vector3 = player.global_position + Vector3(0, 1.1, 0)
	var dist := m.distance_to(tgt)
	var d := (tgt - m).normalized()
	var sp := spread + dist * 0.0015
	d += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * sp
	d = d.normalized()
	var b = BulletS.new()
	b.setup(self, m, d * 55.0, dmg, 3, bullet_color)
	var scene := get_tree().current_scene
	scene.add_child(b)
	Fx.muzzle_flash(scene, m, false, d)
	Sfx.play3d(scene, "enemy_fire", m, -2.0, "fire")


func _throw_grenade() -> void:
	lock_t = 0.9
	lock_anim = "throw"
	await get_tree().create_timer(0.45).timeout
	if state == S.DEAD or not is_instance_valid(player):
		return
	var start := global_position + Vector3(0, 1.6 * scl, 0)
	var flat: Vector3 = player.global_position - global_position
	flat.y = 0.0
	var D: float = flat.length()
	var dir: Vector3 = (flat.normalized() + Vector3.UP).normalized()
	var g = GrenadeS.new()
	g.setup(self, start, dir * sqrt(D * 9.8) * 1.05)
	get_tree().current_scene.add_child(g)


func take_damage(amount: float, from_pos: Vector3) -> void:
	if state == S.DEAD:
		return
	hp -= amount
	if main != null and main.hud != null:
		main.hud.hit_marker()
	if state == S.PATROL or state == S.ALERT:
		last_seen = from_pos
		_engage()
	if hp <= 0.0:
		_die()
	elif role != "boss" and lock_t <= 0.0:
		lock_t = 0.3
		lock_anim = "hit"


func _die() -> void:
	state = S.DEAD
	remove_from_group("enemies")
	collision_layer = 0
	cur_anim = ""
	_play("death")
	died.emit(slot)
	Sfx.play3d(get_tree().current_scene, "enemy_death", global_position)
	await get_tree().create_timer(6.0).timeout
	if is_instance_valid(self):
		queue_free()


func _show_knife(on: bool) -> void:
	if knife_node == null:
		return
	if role == "rusher" or role == "boss":
		on = true
	knife_node.visible = on


func _melee() -> void:
	shot_cd = 1.0
	lock_t = 0.6
	lock_anim = "knife"
	_show_knife(true)
	Sfx.play3d(get_tree().current_scene, "knife", global_position)
	await get_tree().create_timer(0.3).timeout
	if state != S.DEAD and is_instance_valid(player) and player.alive and _flat_dist(global_position, player.global_position) < 2.8:
		player.take_damage(melee_dmg, global_position)
	await get_tree().create_timer(0.4).timeout
	if state != S.DEAD:
		_show_knife(false)


func _process(_delta: float) -> void:
	if gun == null:
		return
	var gp := 0.0
	if state == S.ATTACK and is_instance_valid(player):
		var m := muzzle_pos()
		var tgt: Vector3 = player.global_position + Vector3(0, 1.1, 0)
		var fd := Vector2(tgt.x - m.x, tgt.z - m.z).length()
		gp = clampf(atan2(tgt.y - m.y, maxf(fd, 0.5)), -0.6, 0.6)
	CharUtil.update_gun(gun, gp)
	var knife_on := knife_node != null and knife_node.visible
	var throwing := lock_t > 0.0 and lock_anim == "throw"
	gun.visible = role != "rusher" and not knife_on and not throwing
