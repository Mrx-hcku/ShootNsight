extends Node3D
# paas aane par khulne wala darwaza; model ho to wahi, warna lakdi ka
var near := 0

static func make(parent: Node3D, pos: Vector3, width: float, file: String, swing: float) -> void:
	var d: Node3D = load("res://door.gd").new()
	d.position = pos
	parent.add_child(d)
	d.setup(width, file, swing)

var pivot: Node3D
var angle := 0.0

func setup(width: float, file: String, swing: float) -> void:
	angle = swing
	pivot = Node3D.new()
	pivot.position.x = -width * 0.5
	add_child(pivot)
	var size := Vector3(width - 0.04, 2.3, 0.08)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.position = Vector3(width * 0.5, size.y * 0.5, 0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	pivot.add_child(body)
	var path := "res://assets/doors/" + file
	if ResourceLoader.exists(path):
		_fit(body, (load(path) as PackedScene).instantiate(), size)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.36, 0.20, 0.09)
		bm.material = m
		mi.mesh = bm
		mi.visibility_range_end = 35.0
		body.add_child(mi)
	var area := Area3D.new()
	area.collision_mask = 7
	var ac := CollisionShape3D.new()
	var ab := BoxShape3D.new()
	ab.size = Vector3(width, 2.0, 2.6)
	ac.shape = ab
	ac.position.y = 1.1
	area.add_child(ac)
	add_child(area)
	area.body_entered.connect(func(b: Node3D) -> void: _count(b, 1))
	area.body_exited.connect(func(b: Node3D) -> void: _count(b, -1))

# kisi bhi size ke model ko darwaze ki jagah me fit karo
func _fit(body: Node3D, model: Node3D, size: Vector3) -> void:
	var box := AABB()
	var first := true
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := mi.transform
		var up := mi.get_parent()
		while up != model and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var b: AABB = xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var turn := Basis(Vector3.UP, PI * 0.5) if box.size.z > box.size.x else Basis()
	var b2: AABB = Transform3D(turn, Vector3.ZERO) * box
	var fit := Basis.from_scale(size / (b2.size + Vector3.ONE * 0.001))
	var holder := Node3D.new()
	holder.transform = Transform3D(fit, -(fit * b2.get_center())) * Transform3D(turn, Vector3.ZERO)
	holder.add_child(model)
	body.add_child(holder)

func _count(b: Node3D, by: int) -> void:
	if b is CharacterBody3D:
		near += by

func _physics_process(delta: float) -> void:
	var goal := angle if near > 0 else 0.0
	pivot.rotation.y = move_toward(pivot.rotation.y, goal, 3.5 * delta)
