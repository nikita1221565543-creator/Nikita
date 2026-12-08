class_name WorldBuilder

const ROAD_W := 16.0

static func build(root: Node3D) -> void:
	_environment(root)
	_ground(root)
	_city(root)
	_highway(root)
	_desert(root)
	_marks(root)

static func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

static func _environment(root: Node3D) -> void:
	var wenv := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.42, 0.76)
	sky_mat.sky_horizon_color = Color(0.71, 0.78, 0.86)
	sky_mat.ground_horizon_color = Color(0.71, 0.76, 0.8)
	sky_mat.ground_bottom_color = Color(0.3, 0.29, 0.28)
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.73, 0.78, 0.87)
	env.fog_density = 0.0018
	wenv.environment = env
	root.add_child(wenv)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	root.add_child(sun)

static func _ground(root: Node3D) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400, 2400)
	ground.mesh = plane
	ground.material_override = _mat(Color(0.16, 0.21, 0.13))
	ground.position = Vector3(0, 0, -300)
	root.add_child(ground)
	var sand := MeshInstance3D.new()
	var sand_plane := PlaneMesh.new()
	sand_plane.size = Vector2(300, 500)
	sand.mesh = sand_plane
	sand.material_override = _mat(Color(0.78, 0.65, 0.45))
	sand.position = Vector3(0, 0.015, -660)
	root.add_child(sand)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(2400, 2, 2400)
	shape.shape = ground_box
	shape.position = Vector3(0, -0.97, -300)
	body.add_child(shape)
	root.add_child(body)

static func _city(root: Node3D) -> void:
	var road := MeshInstance3D.new()
	var road_plane := PlaneMesh.new()
	road_plane.size = Vector2(ROAD_W, 340)
	road.mesh = road_plane
	road.material_override = _mat(Color(0.13, 0.13, 0.145))
	road.position = Vector3(0, 0.03, -90)
	root.add_child(road)
	var walk_body := StaticBody3D.new()
	root.add_child(walk_body)
	for side in [-1.0, 1.0]:
		var walk := MeshInstance3D.new()
		var walk_box := BoxMesh.new()
		walk_box.size = Vector3(5.0, 0.14, 340)
		walk.mesh = walk_box
		walk.material_override = _mat(Color(0.56, 0.56, 0.57))
		walk.position = Vector3(side * (ROAD_W / 2.0 + 2.5), 0.07, -90)
		root.add_child(walk)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(5.0, 0.14, 340)
		cs.shape = bs
		cs.position = walk.position
		walk_body.add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var collider_body := StaticBody3D.new()
	root.add_child(collider_body)
	var palette := [
		Color(0.55, 0.5, 0.46), Color(0.4, 0.44, 0.5), Color(0.62, 0.58, 0.52),
		Color(0.45, 0.38, 0.34), Color(0.35, 0.42, 0.45), Color(0.58, 0.46, 0.4),
	]
	for row in 15:
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.15:
				continue
			var w := rng.randf_range(8.0, 14.0)
			var d := rng.randf_range(10.0, 16.0)
			var h := rng.randf_range(8.0, 46.0)
			var z := 40.0 - row * 20.0 + rng.randf_range(-3.0, 3.0)
			var x: float = side * (ROAD_W / 2.0 + 6.0 + w / 2.0 + rng.randf_range(0.0, 7.0))
			var b := Basis.IDENTITY.scaled(Vector3(w, h, d))
			transforms.append(Transform3D(b, Vector3(x, h / 2.0, z)))
			colors.append(palette[rng.randi() % palette.size()])
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(w, h, d)
			cs.shape = bs
			cs.position = Vector3(x, h / 2.0, z)
			collider_body.add_child(cs)
	root.add_child(_multimesh(BoxMesh.new(), _mat(Color.WHITE, 0.85, 0.1), transforms, colors, true))
	var pole_tr: Array[Transform3D] = []
	var head_tr: Array[Transform3D] = []
	for i in 14:
		var side2 := 1.0 if i % 2 == 0 else -1.0
		var z2 := 36.0 - i * 24.0
		var px := side2 * (ROAD_W / 2.0 + 1.0)
		pole_tr.append(Transform3D(Basis.IDENTITY, Vector3(px, 2.75, z2)))
		head_tr.append(Transform3D(Basis.IDENTITY, Vector3(px - side2 * 0.9, 5.45, z2)))
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 5.5
	root.add_child(_multimesh(pole_mesh, _mat(Color(0.3, 0.31, 0.33), 0.6, 0.7), pole_tr, [], false))
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.55, 0.14, 0.25)
	root.add_child(_multimesh(head_mesh, _light(Color(1.0, 0.9, 0.65), 3.0), head_tr, [], false))
	var lamp_body := StaticBody3D.new()
	root.add_child(lamp_body)
	for i in 14:
		var side3 := 1.0 if i % 2 == 0 else -1.0
		var z3 := 36.0 - i * 24.0
		var cs2 := CollisionShape3D.new()
		var bs2 := BoxShape3D.new()
		bs2.size = Vector3(0.25, 5.5, 0.25)
		cs2.shape = bs2
		cs2.position = Vector3(side3 * (ROAD_W / 2.0 + 1.0), 2.75, z3)
		lamp_body.add_child(cs2)
	var trunk_tr: Array[Transform3D] = []
	var leaf_tr: Array[Transform3D] = []
	for i in 24:
		var side4 := 1.0 if i % 2 == 0 else -1.0
		var z4 := 42.0 - i * 12.0 + rng.randf_range(-3.0, 3.0)
		var x4 := side4 * (ROAD_W / 2.0 + 9.0 + rng.randf_range(0.0, 22.0))
		var s := rng.randf_range(0.8, 1.5)
		trunk_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x4, 0.9 * s, z4)))
		leaf_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x4, 2.3 * s, z4)))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.14
	trunk_mesh.bottom_radius = 0.2
	trunk_mesh.height = 1.8
	root.add_child(_multimesh(trunk_mesh, _mat(Color(0.36, 0.25, 0.16)), trunk_tr, [], false))
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.5
	leaf_mesh.height = 3.0
	root.add_child(_multimesh(leaf_mesh, _mat(Color(0.2, 0.42, 0.16)), leaf_tr, [], false))

static func _highway(root: Node3D) -> void:
	var road := MeshInstance3D.new()
	var road_plane := PlaneMesh.new()
	road_plane.size = Vector2(ROAD_W, 220)
	road.mesh = road_plane
	road.material_override = _mat(Color(0.15, 0.15, 0.16))
	road.position = Vector3(0, 0.03, -360)
	root.add_child(road)
	var rail_body := StaticBody3D.new()
	root.add_child(rail_body)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_box := BoxMesh.new()
		rail_box.size = Vector3(0.18, 0.55, 220)
		rail.mesh = rail_box
		rail.material_override = _mat(Color(0.62, 0.63, 0.65), 0.5, 0.8)
		rail.position = Vector3(side * (ROAD_W / 2.0 + 0.6), 0.3, -360)
		root.add_child(rail)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.18, 0.55, 220)
		cs.shape = bs
		cs.position = rail.position
		rail_body.add_child(cs)
	var pole_tr: Array[Transform3D] = []
	for i in 8:
		var side2 := 1.0 if i % 2 == 0 else -1.0
		pole_tr.append(Transform3D(Basis.IDENTITY, Vector3(side2 * (ROAD_W / 2.0 + 1.4), 2.75, -270.0 - i * 26.0)))
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 5.5
	root.add_child(_multimesh(pole_mesh, _mat(Color(0.3, 0.31, 0.33), 0.6, 0.7), pole_tr, [], false))

static func _desert(root: Node3D) -> void:
	var road := MeshInstance3D.new()
	var road_plane := PlaneMesh.new()
	road_plane.size = Vector2(14.0, 420)
	road.mesh = road_plane
	road.material_override = _mat(Color(0.36, 0.33, 0.28))
	road.position = Vector3(0, 0.03, -670)
	root.add_child(road)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.025
	for side in [-1.0, 1.0]:
		_dunes_patch(root, noise, side * (12.0 + 63.0), -660.0, side)
	var cacti_tr: Array[Transform3D] = []
	for i in 40:
		var z := rng.randf_range(-470.0, -860.0)
		var x := rng.randf_range(-95.0, 95.0)
		if absf(x) < 11.0:
			continue
		var s := rng.randf_range(0.7, 1.6)
		cacti_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x, 1.4 * s, z)))
	var cactus := CylinderMesh.new()
	cactus.top_radius = 0.22
	cactus.bottom_radius = 0.3
	cactus.height = 2.8
	root.add_child(_multimesh(cactus, _mat(Color(0.24, 0.48, 0.22)), cacti_tr, [], false))
	var rock_tr: Array[Transform3D] = []
	var rock_body := StaticBody3D.new()
	root.add_child(rock_body)
	for i in 30:
		var z := rng.randf_range(-470.0, -870.0)
		var x := rng.randf_range(-100.0, 100.0)
		if absf(x) < 10.0:
			continue
		var s := rng.randf_range(0.4, 2.6)
		var b := Basis.IDENTITY.scaled(Vector3(s, s * 0.6, s))
		rock_tr.append(Transform3D(b, Vector3(x, s * 0.35, z)))
		if s > 1.6:
			var cs := CollisionShape3D.new()
			var ss := SphereShape3D.new()
			ss.radius = s * 0.8
			cs.shape = ss
			cs.position = Vector3(x, s * 0.35, z)
			rock_body.add_child(cs)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 2.0
	root.add_child(_multimesh(rock_mesh, _mat(Color(0.47, 0.42, 0.36)), rock_tr, [], false))

static func _dunes_patch(root: Node3D, noise: FastNoiseLite, cx: float, cz: float, side: float) -> void:
	var n_x := 44
	var n_z := 60
	var size_x := 126.0
	var size_z := 180.0
	var x0 := cx - size_x / 2.0 * side
	var verts := PackedVector3Array()
	var heights := {}
	for ix in n_x + 1:
		for iz in n_z + 1:
			var x := x0 + side * size_x * float(ix) / float(n_x)
			var z := cz - size_z / 2.0 + size_z * float(iz) / float(n_z)
			var h := maxf(0.0, noise.get_noise_2d(x, z) * 3.2 - 0.25)
			heights[Vector2i(ix, iz)] = h
			verts.append(Vector3(x, h, z))
	var indices := PackedInt32Array()
	for ix in n_x:
		for iz in n_z:
			var a := ix * (n_z + 1) + iz
			var b := a + 1
			var c := a + (n_z + 1)
			var d := c + 1
			indices.append_array([a, c, d, a, d, b])
	var normals := _smooth_normals(verts, indices)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in indices.size():
		var vi := indices[i]
		st.set_normal(normals[vi])
		st.add_vertex(verts[vi])
	var mesh := st.commit()
	mesh.surface_set_material(0, _mat(Color(0.8, 0.67, 0.47)))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	root.add_child(body)

static func _marks(root: Node3D) -> void:
	var dash_tr: Array[Transform3D] = []
	var z := 44.0
	while z > -856.0:
		dash_tr.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, z)))
		z -= 8.0
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.18, 0.012, 2.4)
	root.add_child(_multimesh(dash_mesh, _mat(Color(0.9, 0.88, 0.8)), dash_tr, [], false))
	var cross_tr: Array[Transform3D] = []
	for cz in [-20.0, -120.0]:
		for i in 9:
			cross_tr.append(Transform3D(Basis.IDENTITY, Vector3(-6.4 + i * 1.6, 0.045, cz)))
	var cross_mesh := BoxMesh.new()
	cross_mesh.size = Vector3(0.7, 0.012, 2.4)
	root.add_child(_multimesh(cross_mesh, _mat(Color(0.92, 0.92, 0.9)), cross_tr, [], false))

static func _light(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func _multimesh(mesh: Mesh, mat: Material, transforms: Array[Transform3D], colors: Array[Color], use_colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if use_colors:
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if use_colors:
			mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if use_colors:
			var m2 := sm.duplicate() as StandardMaterial3D
			m2.vertex_color_use_as_albedo = true
			mi.material_override = m2
		else:
			mi.material_override = mat
	else:
		mi.material_override = mat
	return mi

static func _smooth_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if n.length_squared() > 0.000001:
			n = n.normalized()
			normals[a] += n
			normals[b] += n
			normals[c] += n
	for i in normals.size():
		if normals[i].length_squared() < 0.000001:
			normals[i] = Vector3.UP
		else:
			normals[i] = normals[i].normalized()
	return normals
