extends RefCounted
# Mixamo character + animation loader. Sab code se hota hai, editor me kuch set nahi karna.

const Fx = preload("res://fx.gd")
const ANIM_FILES := {
	"idle": "res://assets/animations/idle.fbx",
	"walk": "res://assets/animations/walk.fbx",
	"run": "res://assets/animations/run.fbx",
	"fire": "res://assets/animations/fire.fbx",
	"reload": "res://assets/animations/reload.fbx",
	"throw": "res://assets/animations/throw.fbx",
	"knife": "res://assets/animations/knife.fbx",
	"hit": "res://assets/animations/hit.fbx",
	"death": "res://assets/animations/death.fbx",
	"car_enter": "res://assets/animations/car_enter.fbx",
	"car_drive": "res://assets/animations/car_drive.fbx",
	"car_exit": "res://assets/animations/car_exit.fbx",
	"car_idle": "res://assets/animations/car_idle.fbx",
}
const LOOPING := ["idle", "walk", "run", "fire", "car_drive", "car_idle"]
const GUN_FLIP := true  # gun ka muh ulta dikhe to true karo
# rifle pakadne ke do pose (kandhe ki line ke beech ke point se, character ke hisaab se: x=daayen, y=upar, z=-aage)
# AIM = kunda (stock) kandhe par, Free Fire jaisa. READY = daudte/chalte waqt seene ke saamne, muh neeche
const AIM_BUTT := Vector3(0.12, -0.06, 0.0)
const READY_BUTT := Vector3(0.12, -0.22, -0.02)
const READY_PITCH := -0.35

static var _src: Dictionary = {}


static func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := find_skeleton(c)
		if r != null:
			return r
	return null


static func find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := find_ap(c)
		if r != null:
			return r
	return null


static func rel_xform(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func rel_path(root: Node, node: Node) -> String:
	var parts: Array = []
	var n: Node = node
	while n != null and n != root:
		parts.push_front(String(n.name))
		n = n.get_parent()
	return "/".join(PackedStringArray(parts))


static func bone_by_suffix(skel: Skeleton3D, suffix: String) -> int:
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).ends_with(suffix):
			return i
	return -1


static func bone_rest_pos(skel: Skeleton3D, model: Node3D, idx: int) -> Vector3:
	var t: Transform3D = rel_xform(skel, model) * skel.get_bone_global_rest(idx)
	return t.origin


static func model_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var b: AABB = rel_xform(n, root) * (n as MeshInstance3D).get_aabb()
			if first:
				out = b
				first = false
			else:
				out = out.merge(b)
	return out


static func _get_src(key: String):
	if _src.has(key):
		return _src[key]
	var path: String = ANIM_FILES[key]
	var entry = null
	if ResourceLoader.exists(path):
		var scn = load(path)
		if scn != null:
			var inst: Node = scn.instantiate()
			var sap := find_ap(inst)
			var sk := find_skeleton(inst)
			if sap != null:
				var pick := ""
				for n in sap.get_animation_list():
					if String(n) != "RESET":
						pick = String(n)
						break
				if pick != "":
					var hy := 0.0
					if sk != null:
						var hi := bone_by_suffix(sk, "Hips")
						if hi >= 0:
							hy = sk.get_bone_rest(hi).origin.y
					entry = {"anim": sap.get_animation(pick), "hip_y": hy}
			inst.free()
	_src[key] = entry
	return entry


# Character banata hai: {"holder": Node3D, "ap": AnimationPlayer ya null}
static func build(path: String, height: float) -> Dictionary:
	var holder := Node3D.new()
	var res := {"holder": holder, "ap": null}
	var scn = null
	if ResourceLoader.exists(path):
		scn = load(path)
	if scn == null:
		# file nahi mili to capsule dikhao
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.height = height
		cap.radius = 0.35
		mi.mesh = cap
		mi.position.y = height * 0.5
		holder.add_child(mi)
		return res

	var model: Node3D = scn.instantiate()
	model.name = "Model"
	holder.add_child(model)
	var skel := find_skeleton(model)

	# height ke hisaab se auto scale
	var s := 1.0
	var yoff := 0.0
	if skel != null:
		var head := bone_by_suffix(skel, "HeadTop_End")
		var toe := bone_by_suffix(skel, "LeftToe_End")
		if head >= 0 and toe >= 0:
			var hy := bone_rest_pos(skel, model, head).y
			var fy := bone_rest_pos(skel, model, toe).y
			if hy - fy > 0.0001:
				s = height / (hy - fy)
				yoff = -fy * s
	model.transform = Transform3D(Basis.from_euler(Vector3(0, PI, 0)).scaled(Vector3.ONE * s), Vector3(0, yoff, 0))

	# zameen par halki parchhai, taaki character hawa me na lage
	var blob := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2(1.5, 1.5) * (height / 1.8)
	blob.mesh = quad
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_texture = Fx.radial_tex(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0))
	blob.material_override = bmat
	blob.position.y = 0.07
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(blob)

	# animations
	var ap := AnimationPlayer.new()
	ap.name = "AP"
	holder.add_child(ap)
	ap.root_node = NodePath("../Model")
	var lib := AnimationLibrary.new()
	if skel != null:
		var skel_path := rel_path(model, skel)
		var dhi := bone_by_suffix(skel, "Hips")
		var dst_hip := 0.0
		if dhi >= 0:
			dst_hip = skel.get_bone_rest(dhi).origin.y
		for key in ANIM_FILES:
			var entry = _get_src(key)
			if entry == null:
				continue
			var anim: Animation = (entry["anim"] as Animation).duplicate()
			var ratio := 1.0
			if dst_hip > 0.0001 and float(entry["hip_y"]) > 0.0001:
				ratio = dst_hip / float(entry["hip_y"])
			var i := anim.get_track_count() - 1
			while i >= 0:
				var p := String(anim.track_get_path(i))
				var ci := p.find(":")
				var keep := false
				if ci >= 0:
					var bone := p.substr(ci + 1)
					var bidx := skel.find_bone(bone)
					if bidx < 0:
						bone = bone.replace(":", "_")
						bidx = skel.find_bone(bone)
					if bidx >= 0:
						anim.track_set_path(i, NodePath(skel_path + ":" + bone))
						keep = true
						if anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
							if bone.ends_with("Hips"):
								for k in anim.track_get_key_count(i):
									var v: Vector3 = anim.track_get_key_value(i, k)
									anim.track_set_key_value(i, k, v * ratio)
							else:
								keep = false
				if not keep:
					anim.remove_track(i)
				i -= 1
			if LOOPING.has(key):
				anim.loop_mode = Animation.LOOP_LINEAR
			else:
				anim.loop_mode = Animation.LOOP_NONE
			lib.add_animation(key, anim)
	ap.add_animation_library("", lib)
	res["ap"] = ap
	return res


# Rifle model, muzzle marker ke saath
static func add_gun(holder: Node3D, length: float, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Gun"
	pivot.position = pos
	holder.add_child(pivot)
	var path := "res://assets/weapons/rifle.glb"
	if ResourceLoader.exists(path):
		var scn = load(path)
		if scn != null:
			var g: Node3D = scn.instantiate()
			var orient := Node3D.new()
			pivot.add_child(orient)
			orient.add_child(g)
			var box := model_aabb(g)
			if box.size.length() > 0.0001:
				var sz := box.size
				var axis := 0
				if sz.y > sz[axis]:
					axis = 1
				if sz.z > sz[axis]:
					axis = 2
				var s := length / maxf(sz[axis], 0.001)
				g.scale = Vector3.ONE * s
				g.position = -box.get_center() * s
				var yaw := 0.0
				if axis == 0:
					yaw = PI * 0.5
				if GUN_FLIP:
					yaw += PI
				orient.rotation.y = yaw
	# gun ko right hand ki haddi ke saath chalao (direction hamesha character ke aage)
	var mdl := holder.get_node_or_null("Model") as Node3D
	if mdl != null:
		var sk := find_skeleton(mdl)
		if sk != null:
			var hb := bone_by_suffix(sk, "RightHand")
			if hb >= 0:
				pivot.set_meta("skel", sk)
				pivot.set_meta("bone", hb)
				pivot.set_meta("holder", holder)
				pivot.set_meta("off", Vector3(0.0, 0.05, -0.15))
				pivot.set_meta("len", length)
				pivot.set_meta("rsh", bone_by_suffix(sk, "RightArm"))
				pivot.set_meta("lsh", bone_by_suffix(sk, "LeftArm"))
				pivot.top_level = true
	var m := Marker3D.new()
	m.name = "Muzzle"
	m.position = Vector3(0, 0, -length * 0.5)
	pivot.add_child(m)
	# haath ki pakad: GripR = peeche (trigger), GripL = aage (foregrip)
	var gr := Marker3D.new()
	gr.name = "GripR"
	gr.position = Vector3(0, -0.09, length * 0.15)
	pivot.add_child(gr)
	var gl := Marker3D.new()
	gl.name = "GripL"
	gl.position = Vector3(0, -0.07, -length * 0.13)
	pivot.add_child(gl)
	return pivot


# ---------- Knife collection (7 knives ek file me) ----------
const KNIFE_FLIP := false  # knife ki nok ulti taraf ho to true karo
static var knife_count := 0


# knife.glb se sirf ek knife (index 0..6) nikalta hai
static func make_knife(index: int, length: float) -> Node3D:
	var path := "res://assets/weapons/knife.glb"
	if not ResourceLoader.exists(path):
		return null
	var scn = load(path)
	if scn == null:
		return null
	var root: Node3D = scn.instantiate()
	var container: Node = root
	while container.get_child_count() == 1:
		var only := container.get_child(0)
		if only.get_child_count() == 0:
			break
		container = only
	var pieces: Array = []
	for ch in container.get_children():
		if ch is Node3D:
			pieces.append(ch)
	knife_count = pieces.size()

	if pieces.size() >= 2:
		var centers: Array = []
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for p in pieces:
			var pb := model_aabb(p)
			var cc: Vector3 = rel_xform(p, root) * pb.get_center()
			centers.append(cc)
			mn = mn.min(cc)
			mx = mx.max(cc)
		var spread := mx - mn
		var ax := 0
		if spread.y > spread[ax]:
			ax = 1
		if spread.z > spread[ax]:
			ax = 2
		var order: Array = []
		for i in pieces.size():
			order.append(i)
		order.sort_custom(func(a, b): return centers[a][ax] < centers[b][ax])
		var groups := 7 if pieces.size() >= 7 else pieces.size()
		var g := index % groups
		var lo := int(floor(float(g) * pieces.size() / groups))
		var hi := int(floor(float(g + 1) * pieces.size() / groups))
		var keep: Array = []
		for k in range(lo, hi):
			keep.append(pieces[order[k]])
		for p in pieces:
			if not keep.has(p):
				p.get_parent().remove_child(p)
				p.free()

	var flip := Node3D.new()
	var orient := Node3D.new()
	flip.add_child(orient)
	orient.add_child(root)
	var box := model_aabb(root)
	if box.size.length() > 0.0001:
		var sz := box.size
		var axis := 0
		if sz.y > sz[axis]:
			axis = 1
		if sz.z > sz[axis]:
			axis = 2
		var s := length / maxf(sz[axis], 0.001)
		root.scale = Vector3.ONE * s
		root.position = -box.get_center() * s
		if axis == 0:
			orient.rotation.z = PI * 0.5
		elif axis == 2:
			orient.rotation.x = -PI * 0.5
	if KNIFE_FLIP:
		flip.rotation.x = PI
	return flip


# knife ko right hand ki bone se jodta hai (holder scene tree me hona chahiye)
static func add_knife(holder: Node3D, index: int, length: float = 0.35) -> Node3D:
	var model := holder.get_node_or_null("Model") as Node3D
	if model == null:
		return null
	var skel := find_skeleton(model)
	if skel == null:
		return null
	var bi := bone_by_suffix(skel, "RightHand")
	if bi < 0:
		return null
	var piece := make_knife(index, length)
	if piece == null:
		return null
	var ba := BoneAttachment3D.new()
	ba.name = "KnifeAttach"
	skel.add_child(ba)
	ba.bone_name = skel.get_bone_name(bi)
	var comp := Node3D.new()
	var gs := skel.global_transform.basis.get_scale().x
	if gs > 0.0001:
		comp.scale = Vector3.ONE / gs
	ba.add_child(comp)
	comp.add_child(piece)
	piece.position = Vector3(0, length * 0.3, 0)
	comp.visible = false
	return comp


# har frame gun ko haath ke paas laata hai. pitch = upar/neeche nishana
# aim_k: 0 = READY (rifle seene ke saamne neeche jhuki), 1 = AIM (kunda kandhe par, Free Fire jaisa)
static func update_gun(gun: Node3D, pitch: float = 0.0, chest: bool = false, aim_k: float = 1.0) -> void:
	if gun == null or not gun.has_meta("skel"):
		return
	var skel: Skeleton3D = gun.get_meta("skel")
	var holder: Node3D = gun.get_meta("holder")
	if not is_instance_valid(skel) or not is_instance_valid(holder):
		return
	var bi: int = gun.get_meta("bone")
	var off: Vector3 = gun.get_meta("off")
	var hand: Vector3 = skel.global_transform * skel.get_bone_global_pose(bi).origin
	var hbasis: Basis = holder.global_transform.basis.orthonormalized()
	hbasis = hbasis * Basis(Vector3.RIGHT, pitch)
	# chest mode: dono haath IK se pakadte hain, rifle kandhe ke paas (AIM) ya seene ke saamne (READY)
	if chest and gun.has_meta("rsh"):
		var ri: int = gun.get_meta("rsh")
		var li: int = gun.get_meta("lsh")
		if ri >= 0 and li >= 0:
			var rs: Vector3 = skel.global_transform * skel.get_bone_global_pose(ri).origin
			var ls: Vector3 = skel.global_transform * skel.get_bone_global_pose(li).origin
			var mid := (rs + ls) * 0.5
			# bone ki jagah galat nikle (gun hawa me tangi dikhe) to character ki unchai se kandhe ka andaza lo
			var expect := holder.global_position + Vector3(0, 1.42, 0)
			if mid.distance_to(expect) > 0.4:
				mid = expect
			var ln := 0.9
			if gun.has_meta("len"):
				ln = float(gun.get_meta("len"))
			var half := ln * 0.5
			var rdy_c := READY_BUTT + Vector3(0.0, sin(READY_PITCH), -cos(READY_PITCH)) * half
			var aim_c := AIM_BUTT + Vector3(0.0, 0.0, -1.0) * half
			var o := rdy_c.lerp(aim_c, aim_k)
			var extra := lerpf(READY_PITCH, 0.0, aim_k)
			var gb := hbasis * Basis(Vector3.RIGHT, extra)
			gun.global_transform = Transform3D(gb, mid + hbasis * o)
			return
	var hand_expect := holder.global_position + Vector3(0, 1.0, 0)
	if hand.distance_to(hand_expect) > 1.6:
		hand = hand_expect
	gun.global_transform = Transform3D(hbasis, hand + hbasis * off)
