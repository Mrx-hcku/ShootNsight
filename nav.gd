extends RefCounted
# building ke andar ka raasta (navmesh), game shuru hote hi background me banta hai

static var count := 0

static func add(main: Node3D, body: StaticBody3D, area: Vector3) -> void:
	body.collision_layer = 1 | 128  # 128 = navmesh ke liye pehchaan
	# zameen ka collider, warna ground floor par raasta nahi banega
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(area.x, 0.2, area.z)
	cs.shape = sh
	cs.position.y = -0.11
	body.add_child(cs)
	var group := "nav%d" % body.get_instance_id()
	body.add_to_group(group)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = group
	nm.geometry_collision_mask = 128
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 45.0
	nm.filter_baking_aabb = AABB(body.position - Vector3(area.x * 0.5, 0.5, area.z * 0.5), area)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	main.add_child(region)
	# ek saath nahi, baari-baari se taaki shuru me game na atke
	count = count % 8 + 1
	main.get_tree().create_timer(1.0 + count * 0.8).timeout.connect(region.bake_navigation_mesh)
