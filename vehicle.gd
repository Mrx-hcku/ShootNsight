extends CharacterBody3D
# Gaadi (jeep) - arcade driving, GTA jaisa chalana. Phone par halka aur seedha chalta hai.
# Model: assets/vehicles/jeep.glb (nahi ho to box wali jeep dikhegi, taaki pehle chala ke test ho sake)

const CharUtil = preload("res://char_util.gd")
const Sfx = preload("res://sfx.gd")

const MODEL_PATHS := ["res://assets/vehicles/jeep.glb", "res://assets/vehicles/jeep.gltf", "res://assets/vehicles/jeep.fbx"]
const MODEL_LEN := 4.0      # gaadi ki lambai (meter). Model is size me khud fit ho jata hai
const MODEL_FLIP := false   # gaadi ka muh ulta dikhe (peeche se aage chale) to true karo
const MAX_FWD := 24.0       # lagbhag 86 km/h
const MAX_REV := 8.0
const ACCEL := 14.0
# jeep.glb ko naapkar nikale gaye numbers (gaadi ke apne naap me: x = baayen(-)/daayen(+), y = upar, z = aage(-)/peeche(+)):
#   steering wheel ka centre (-0.40, 1.43, 0.09), driver seat ki gaddi upar se y=1.02, floor y=0.58, pedal y=0.72, pahiye ki dhuri z=-1.34 aur z=+1.10
# DRIVER_HIPS = baithe hue driver ki kamar (hips) kahan rahe. Mixamo ke car_drive pose me haath steering par aur pair floor/pedal par isi se aate hain.
const DRIVER_HIPS := Vector3(-0.42, 1.14, 0.25)
# purane 'kood ke baithna' (animation files na hone par) ke liye: driver ke pair ka floor wala point
const SEAT_LOCAL := Vector3(-0.42, 0.50, 0.25)

var has_driver := false
var speed := 0.0
var heading := 0.0
var in_throttle := 0.0
var in_steer := 0.0
var in_brake := false
var vis: Node3D
var engine: AudioStreamPlayer3D = null
var hit_cd := {}
const WATER_Y := -1.5       # pani ki satah (main.gd me pani yahi unchai par hai). Gaadi pani ke upar chalti hai
var sunk := false           # purani script ke liye (ab use nahi hota)
# driver ke haath/pair kahan rakhne hain (seat se): steering wheel ka centre aur pedal ki jagah. Galat dikhe to yahan badlo
const HAND_R_POS := Vector3(-0.20, 1.56, -0.04)   # steering wheel par daayen haath (10-2 baje ki pakad)
const HAND_L_POS := Vector3(-0.60, 1.56, -0.04)
const FOOT_R_POS := Vector3(-0.35, 0.72, -0.30)   # pedal
const FOOT_L_POS := Vector3(-0.58, 0.64, -0.20)
var hand_r: Marker3D
var hand_l: Marker3D
var foot_r: Marker3D
var foot_l: Marker3D


func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = 1
	collision_mask = 1 | 128   # 128 = pani ki satah (sirf gaadi ke liye)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.9
	set_meta("surf", "stone")
	heading = rotation.y
	vis = Node3D.new()
	add_child(vis)
	var dims := _build_visual()
	hand_r = _marker(HAND_R_POS)
	hand_l = _marker(HAND_L_POS)
	foot_r = _marker(FOOT_R_POS)
	foot_l = _marker(FOOT_L_POS)
	# body ka box zameen se thoda upar, aur pahiyon ki jagah 2 gole: dhalaan par gaadi pahiyon par tikti hai, box ke kone par nahi
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 0.7, dims.z * 0.92)
	cs.shape = bs
	cs.position = Vector3(0, 0.75, 0)
	add_child(cs)
	for wz in [-1.34, 1.10]:
		var cw := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.46
		cw.shape = sp
		cw.position = Vector3(0, 0.46, wz)
		add_child(cw)
	# pani ki satah par chalne ke liye dikhai na dene wali zameen (sirf gaadi isse takrati hai)
	if get_tree().get_nodes_in_group("water_floor").is_empty():
		var wf := StaticBody3D.new()
		wf.add_to_group("water_floor")
		wf.collision_layer = 128
		wf.collision_mask = 0
		wf.position = Vector3(0, WATER_Y - 1.0, 0)
		var wcs := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(900, 2, 900)
		wcs.shape = wb
		wf.add_child(wcs)
		get_parent().add_child.call_deferred(wf)
	var st := Sfx.get_stream("engine")
	if st != null:
		engine = AudioStreamPlayer3D.new()
		engine.stream = st
		engine.max_distance = 70.0
		engine.unit_size = 8.0
		add_child(engine)
		engine.finished.connect(engine.play)


# model dhundho, size aur disha khud theek karo. Return = (chaudai, unchai, lambai)
func _build_visual() -> Vector3:
	var scn = null
	for p in MODEL_PATHS:
		if ResourceLoader.exists(p):
			scn = load(p)
			break
	if scn != null:
		var g: Node3D = scn.instantiate()
		_strip_flat(g)
		_fix_materials(g)
		var orient := Node3D.new()
		vis.add_child(orient)
		orient.add_child(g)
		var box := CharUtil.model_aabb(g)
		if box.size.length() > 0.001:
			var sz := box.size
			var len_on_x := sz.x > sz.z
			var longest := maxf(sz.x, sz.z)
			var s := MODEL_LEN / maxf(longest, 0.001)
			g.scale = Vector3.ONE * s
			g.position = -box.get_center() * s
			var yaw := PI * 0.5 if len_on_x else 0.0
			if MODEL_FLIP:
				yaw += PI
			orient.rotation.y = yaw
			orient.position.y = sz.y * s * 0.5
			var width := (sz.z if len_on_x else sz.x) * s
			return Vector3(width, sz.y * s, MODEL_LEN)
	return _placeholder()


func _placeholder() -> Vector3:
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.7, 3.8)
	body.mesh = bm
	body.position = Vector3(0, 0.85, 0)
	var m1 := StandardMaterial3D.new()
	m1.albedo_color = Color(0.32, 0.38, 0.22)
	m1.roughness = 0.8
	body.material_override = m1
	vis.add_child(body)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.6, 0.7, 1.7)
	cab.mesh = cm
	cab.position = Vector3(0, 1.5, 0.35)
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.22, 0.27, 0.16)
	m2.roughness = 0.8
	cab.material_override = m2
	vis.add_child(cab)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.08, 0.08, 0.08)
	for wx in [-0.95, 0.95]:
		for wz in [-1.25, 1.25]:
			var w := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.38
			cyl.bottom_radius = 0.38
			cyl.height = 0.35
			w.mesh = cyl
			w.rotation.z = PI * 0.5
			w.position = Vector3(wx, 0.38, wz)
			w.material_override = wm
			vis.add_child(w)
	return Vector3(1.9, 1.9, 3.8)


# player yahan se control deta hai
func drive_input(throttle: float, steer_in: float, brake_on: bool) -> void:
	in_throttle = clampf(throttle, -1.0, 1.0)
	in_steer = clampf(steer_in, -1.0, 1.0)
	in_brake = brake_on


func set_driver(on: bool) -> void:
	has_driver = on
	if not on:
		in_throttle = 0.0
		in_steer = 0.0
		in_brake = false
	if engine != null:
		if on:
			engine.play()
		else:
			engine.stop()


# driver gaadi ke dikhne wale hisse (jo dhalaan par jhukta hai) ke saath chipka rahe, isliye vis ke hisaab se
# baithe driver ki kamar (hips) ki jagah, gaadi ke saath jhukti hui
func hips_global() -> Vector3:
	return vis.global_transform * DRIVER_HIPS


func seat_global() -> Vector3:
	return vis.global_transform * SEAT_LOCAL


func _marker(p: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.position = p
	vis.add_child(m)
	return m


func _physics_process(delta: float) -> void:
	if has_driver:
		if in_throttle > 0.05:
			var up_a := ACCEL * in_throttle
			if speed < 0.0:
				up_a *= 2.0
			speed += up_a * delta
		elif in_throttle < -0.05:
			var dn_a := ACCEL * -in_throttle
			if speed > 0.0:
				dn_a *= 2.2
			speed -= dn_a * delta
		else:
			speed = move_toward(speed, 0.0, 5.0 * delta)
		if in_brake:
			speed = move_toward(speed, 0.0, 30.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 14.0 * delta)
	# pani me gaadi bahut dheemi ho jati hai
	var in_water := global_position.y < WATER_Y + 0.3
	var top := MAX_FWD * 0.7 if in_water else MAX_FWD
	speed = clampf(speed, -MAX_REV, top)

	# mudna: speed ke saath, tez speed par thoda kam
	var sp_k := clampf(absf(speed) / 6.0, 0.0, 1.0)
	var steer_rate := 1.8 * sp_k * (1.0 - 0.5 * clampf(absf(speed) / MAX_FWD, 0.0, 1.0))
	var dirsign := 1.0 if speed >= 0.0 else -1.0
	heading -= in_steer * steer_rate * dirsign * delta
	rotation.y = heading

	var fwd := -Basis(Vector3.UP, heading).z
	var vy := velocity.y
	velocity = fwd * speed
	velocity.y = vy - 24.0 * delta
	move_and_slide()

	# dewar/ped se takrane par speed kam
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < 0.5:
			var real := Vector3(velocity.x, 0.0, velocity.z).dot(fwd)
			speed = lerpf(speed, real, 0.6)
			break

	# 4 pahiyon ke neeche zameen/pani dhundho: gaadi usi ke hisaab se jhukti aur uthti hai (hawa me latakti nahi)
	var gb := global_transform.basis
	var space := get_world_3d().direct_space_state
	var pts: Array = []
	for woff in [Vector3(-0.8, 0, -1.34), Vector3(0.8, 0, -1.34), Vector3(-0.8, 0, 1.10), Vector3(0.8, 0, 1.10)]:
		var o: Vector3 = global_position + gb * woff
		var rq := PhysicsRayQueryParameters3D.create(o + Vector3(0, 1.2, 0), o + Vector3(0, -2.5, 0), 1 | 128)
		rq.exclude = [get_rid()]
		var rh := space.intersect_ray(rq)
		if rh.is_empty():
			break
		pts.append(rh["position"])
	if pts.size() == 4:
		var p0: Vector3 = pts[0]
		var p1: Vector3 = pts[1]
		var p2: Vector3 = pts[2]
		var p3: Vector3 = pts[3]
		var fwd_v := ((p0 + p1) - (p2 + p3)) * 0.5
		var right_v := ((p1 + p3) - (p0 + p2)) * 0.5
		var nrm := right_v.cross(fwd_v).normalized()
		if nrm.y < 0.3:
			nrm = Vector3.UP
		var n_local := gb.inverse() * nrm
		var target := Basis(Quaternion(Vector3.UP, n_local.normalized()))
		vis.basis = vis.basis.slerp(target, minf(1.0, 10.0 * delta))
		var dy := clampf((p0.y + p1.y + p2.y + p3.y) * 0.25 - global_position.y, -0.5, 0.4)
		vis.position.y = lerpf(vis.position.y, dy, minf(1.0, 10.0 * delta))

	if engine != null and engine.playing:
		engine.pitch_scale = 0.7 + absf(speed) / MAX_FWD * 1.1

	# dushman ko kuchalna (GTA jaisa)
	if has_driver and speed > 7.0:
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e):
				continue
			var rel: Vector3 = (e as Node3D).global_position - global_position
			rel.y = 0.0
			if rel.length() < 2.6 and rel.normalized().dot(fwd) > 0.2:
				var id: int = e.get_instance_id()
				var now := Time.get_ticks_msec()
				if now - int(hit_cd.get(id, 0)) > 600:
					hit_cd[id] = now
					e.take_damage(speed * 4.0, global_position)


# Sketchfab models me aksar zameen ki gol plate bhi hoti hai. Patli aur gaadi se chaudi mesh hata dete hain.
func _strip_flat(root: Node3D) -> void:
	var all := CharUtil.model_aabb(root)
	var span := maxf(all.size.x, all.size.z)
	if span < 0.001:
		return
	var stack: Array = [root]
	var kill: Array = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n != root:
			var b: AABB = CharUtil.rel_xform(n, root) * (n as MeshInstance3D).get_aabb()
			if b.size.y < 0.04 * span and b.size.x > 0.95 * all.size.x and b.size.z > 0.95 * all.size.z:
				kill.append(n)
	for n in kill:
		(n as Node).get_parent().remove_child(n)
		(n as Node).free()


# model aar-paar na dikhe: dono taraf se dikhne wale (double-sided) aur opaque materials
func _fix_materials(root: Node) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m is BaseMaterial3D:
					var d := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
					d.cull_mode = BaseMaterial3D.CULL_DISABLED
					d.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					mi.set_surface_override_material(i, d)
