extends Node
# Rifle ko dono haath se pakadne ke liye 2-bone arm IK.
# Animation ke BAAD chalta hai (process_priority bada), isliye animation haathon ko overwrite nahi karti.

# har ungli ke 3 joints ka curl (radian)
const CURL := [[0.9, 1.1, 0.8], [1.0, 1.2, 0.9], [1.1, 1.2, 0.9], [1.2, 1.2, 0.9]]

var skel: Skeleton3D
var holder: Node3D
var weight := 0.0  # 0 = sirf animation, 1 = poora IK
# player.gd har frame ye do value bhejta hai (nishana upar/neeche, aur AIM/READY pose). Na hon to player.gd me error aata hai.
var aim_pitch := 0.0
var aim_k := 1.0
var chains: Array = []


func _init() -> void:
	process_priority = 100


func _find_bone(suffix: String) -> int:
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).ends_with(suffix):
			return i
	return -1


func setup(sk: Skeleton3D, h: Node3D, tgt_r: Node3D, tgt_l: Node3D) -> bool:
	skel = sk
	holder = h
	chains.clear()
	for side in ["Right", "Left"]:
		var u := _find_bone(side + "Arm")
		var f := _find_bone(side + "ForeArm")
		var hd := _find_bone(side + "Hand")
		if u < 0 or f < 0 or hd < 0:
			return false
		var s := 1.0 if side == "Right" else -1.0
		var t: Node3D = tgt_r if side == "Right" else tgt_l
		# pole = kohni kis taraf mudegi (holder space: neeche, thoda bahar, thoda peeche)
		var right: bool = side == "Right"
		var fingers: Array = []
		var all_f: Array = []
		for fn in ["Index", "Middle", "Ring", "Pinky"]:
			var js: Array = []
			for k in [1, 2, 3]:
				var fb := _find_bone(side + "Hand" + fn + str(k))
				if fb >= 0:
					js.append(fb)
					all_f.append(fb)
			fingers.append(js)
		var thumb: Array = []
		for k in [1, 2, 3]:
			var tb := _find_bone(side + "HandThumb" + str(k))
			if tb >= 0:
				thumb.append(tb)
				all_f.append(tb)
		# hand ka desired frame (gun-local): fd = ungliyan kis taraf, nd = hatheli kis taraf
		# right = pistol grip (hatheli gun ki taraf, ungliyan lipti hui)
		# left = foregrip neeche se (hatheli upar)
		var fd := Vector3(-0.5, -0.2, -1.0) if right else Vector3(0.4, 0.1, -1.0)
		var nd := Vector3(-1.0, 0.3, 0.0) if right else Vector3(0.0, 1.0, 0.1)
		chains.append({
			"u": u, "f": f, "h": hd, "t": t, "pole": Vector3(0.5 * s, -1.0, 0.6),
			"right": right, "mid": _find_bone(side + "HandMiddle1"),
			"thumb": thumb[0] if thumb.size() > 0 else -1,
			"fingers": fingers, "thumbj": thumb, "all_f": all_f,
			"fd": fd, "nd": nd, "mult": 1.0 if right else 0.85,
		})
	return true


func _process(_delta: float) -> void:
	if skel == null or holder == null or weight < 0.01:
		return
	for c in chains:
		var t: Node3D = c["t"]
		if is_instance_valid(t):
			_solve(c, t.global_position)
			_grip(c, t)


func _arc(a: Vector3, b: Vector3) -> Quaternion:
	var d := a.dot(b)
	if d > 0.99999:
		return Quaternion.IDENTITY
	if d < -0.99999:
		var perp := a.cross(Vector3.UP)
		if perp.length() < 0.001:
			perp = a.cross(Vector3.RIGHT)
		return Quaternion(perp.normalized(), PI)
	var axis := a.cross(b).normalized()
	return Quaternion(axis, acos(clampf(d, -1.0, 1.0)))


func _parent_q(bone: int) -> Quaternion:
	var p := skel.get_bone_parent(bone)
	if p < 0:
		return Quaternion.IDENTITY
	return skel.get_bone_global_pose(p).basis.orthonormalized().get_rotation_quaternion()


func _solve(c: Dictionary, world_t: Vector3) -> void:
	var u: int = c["u"]
	var f: int = c["f"]
	var h: int = c["h"]
	var inv := skel.global_transform.affine_inverse()
	var target: Vector3 = inv * world_t

	var gu := skel.get_bone_global_pose(u)
	var sh := gu.origin
	var el := skel.get_bone_global_pose(f).origin
	var wr := skel.get_bone_global_pose(h).origin
	var l1 := sh.distance_to(el)
	var l2 := el.distance_to(wr)
	if l1 < 0.0001 or l2 < 0.0001:
		return

	var to_t := target - sh
	if to_t.length() < 0.0001:
		return
	var d := clampf(to_t.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dirv := to_t.normalized()
	var pole_w: Vector3 = holder.global_transform.basis * (c["pole"] as Vector3)
	var pole_l: Vector3 = inv.basis * pole_w
	var pv := pole_l - dirv * pole_l.dot(dirv)
	if pv.length() < 0.0001:
		pv = Vector3.DOWN
	pv = pv.normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var hh := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var new_el := sh + dirv * a + pv * hh
	var goal := sh + dirv * d

	# upper arm ko kohni ki nayi jagah ki taraf ghumao
	var q1 := _arc((el - sh).normalized(), (new_el - sh).normalized())
	var up_g := q1 * gu.basis.orthonormalized().get_rotation_quaternion()
	var up_local := _parent_q(u).inverse() * up_g
	var cur_u := skel.get_bone_pose_rotation(u)
	skel.set_bone_pose_rotation(u, cur_u.slerp(up_local, weight))

	# forearm ko haath (wrist) ko target par pahunchane ke liye ghumao
	var gf := skel.get_bone_global_pose(f)
	var el2 := gf.origin
	var wr2 := skel.get_bone_global_pose(h).origin
	var cur_dir := wr2 - el2
	var new_dir := goal - el2
	if cur_dir.length() < 0.0001 or new_dir.length() < 0.0001:
		return
	var q2 := _arc(cur_dir.normalized(), new_dir.normalized())
	var fo_g := q2 * gf.basis.orthonormalized().get_rotation_quaternion()
	var fo_local := _parent_q(f).inverse() * fo_g
	var cur_f := skel.get_bone_pose_rotation(f)
	skel.set_bone_pose_rotation(f, cur_f.slerp(fo_local, weight))


# hatheli ke do vectors (ungliyan, hatheli ki taraf) -> orthonormal frame
func _frame(f: Vector3, n: Vector3) -> Basis:
	var x := f.normalized()
	var z := x.cross(n)
	if z.length() < 0.0001:
		z = x.cross(Vector3.UP)
	z = z.normalized()
	var y := z.cross(x)
	return Basis(x, y, z)


# hatheli ki measured direction: ungliyan (middle1 - hand) aur hatheli ka normal (thumb se, chirality ke saath)
func _hand_vectors(c: Dictionary) -> Array:
	var hd: int = c["h"]
	var ho := skel.get_bone_global_pose(hd).origin
	var fdir := (skel.get_bone_global_pose(c["mid"]).origin - ho).normalized()
	var tdir := skel.get_bone_global_pose(c["thumb"]).origin - ho
	tdir = (tdir - fdir * tdir.dot(fdir)).normalized()
	var nrm := tdir.cross(fdir) if c["right"] else fdir.cross(tdir)
	return [fdir, nrm.normalized()]


func _grip(c: Dictionary, tgt: Node3D) -> void:
	var hd: int = c["h"]
	if c["mid"] < 0 or c["thumb"] < 0:
		return
	# 1) ungliyan pehle rest pose par (animation ka asar hatao, taaki curl har frame jama na ho)
	for fb in c["all_f"]:
		var rq := skel.get_bone_rest(fb).basis.orthonormalized().get_rotation_quaternion()
		skel.set_bone_pose_rotation(fb, skel.get_bone_pose_rotation(fb).slerp(rq, weight))

	# 2) hand ko gun ke hisaab se ghumao
	var inv := skel.global_transform.affine_inverse()
	var gb: Basis = tgt.global_transform.basis
	var fd_l: Vector3 = (inv.basis * (gb * (c["fd"] as Vector3))).normalized()
	var nd_l: Vector3 = (inv.basis * (gb * (c["nd"] as Vector3))).normalized()
	var m := _hand_vectors(c)
	var b_m := _frame(m[0], m[1])
	var b_d := _frame(fd_l, nd_l)
	var rot := (b_d * b_m.transposed()).orthonormalized().get_rotation_quaternion()
	var hq := skel.get_bone_global_pose(hd).basis.orthonormalized().get_rotation_quaternion()
	var h_local := _parent_q(hd).inverse() * (rot * hq)
	skel.set_bone_pose_rotation(hd, skel.get_bone_pose_rotation(hd).slerp(h_local, weight))

	# 3) ungliyan gun ke ird-gird lapeto (curl axis = ungliyan x hatheli ka normal)
	var m2 := _hand_vectors(c)
	var axis: Vector3 = (m2[0] as Vector3).cross(m2[1] as Vector3)
	if axis.length() < 0.0001:
		return
	axis = axis.normalized()
	var mult: float = c["mult"]
	var fingers: Array = c["fingers"]
	for fi in fingers.size():
		var js: Array = fingers[fi]
		for j in js.size():
			_curl_bone(js[j], axis, CURL[fi][j] * mult * weight)
	var thumb: Array = c["thumbj"]
	for j in range(1, thumb.size()):
		_curl_bone(thumb[j], axis, 0.4 * weight)


func _curl_bone(b: int, axis: Vector3, ang: float) -> void:
	var gq := skel.get_bone_global_pose(b).basis.orthonormalized().get_rotation_quaternion()
	var q := Quaternion(axis, ang) * gq
	skel.set_bone_pose_rotation(b, _parent_q(b).inverse() * q)
