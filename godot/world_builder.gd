class_name WorldBuilder

const ROAD_W := 16.0

static func build(root: Node3D) -> DirectionalLight3D:
	_environment(root)
	_ground(root)
	_city(root)
	_highway(root)
	_desert(root)
	_marks(root)
	return root.get_child(1) as DirectionalLight3D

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
	env.fog_density = 0.0012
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
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(2400, 2, 2400)
	shape.shape = ground_box
	shape.position = Vector3(0, -0.97, -300)
	body.add_child(shape)
	root.add_child(body)

static func _road_plane(root: Node3D, size: Vector2, pos: Vector3, color: Color, y := 0.03) -> void:
	var road := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	road.mesh = plane
	road.material_override = _mat(color)
	road.position = Vector3(pos.x, y, pos.z)
	root.add_child(road)

static func _box_collider(root: Node3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	root.add_child(cs)

static func _city(root: Node3D) -> void:
	_road_plane(root, Vector2(ROAD_W, 400), Vector3(0, 0, -60), Color(0.13, 0.13, 0.145))
	_road_plane(root, Vector2(320, 14), Vector3(0, 0, -60), Color(0.14, 0.14, 0.15), 0.025)
	_road_plane(root, Vector2(320, 14), Vector3(0, 0, -200), Color(0.14, 0.14, 0.15), 0.025)
	_road_plane(root, Vector2(14, 400), Vector3(-90, 0, -60), Color(0.14, 0.14, 0.15), 0.025)
	_road_plane(root, Vector2(14, 400), Vector3(90, 0, -60), Color(0.14, 0.14, 0.15), 0.025)
	var walk_body := StaticBody3D.new()
	root.add_child(walk_body)
	for sx in [-90.0, 0.0, 90.0]:
		for side in [-1.0, 1.0]:
			var walk := MeshInstance3D.new()
			var walk_box := BoxMesh.new()
			walk_box.size = Vector3(4.0, 0.14, 400)
			walk.mesh = walk_box
			walk.material_override = _mat(Color(0.56, 0.56, 0.57))
			var wx: float = sx + side * (9.0 if sx == 0.0 else 11.0)
			walk.position = Vector3(wx, 0.07, -60)
			root.add_child(walk)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = walk_box.size
			cs.shape = bs
			cs.position = walk.position
			walk_body.add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	var type_transforms: Array = [[], [], [], []]
	var roof_tr: Array[Transform3D] = []
	var collider_body := StaticBody3D.new()
	root.add_child(collider_body)
	for bz_i in 24:
		var z := 130.0 - bz_i * 16.0
		if absf(z + 60.0) < 13.0 or absf(z + 200.0) < 13.0:
			continue
		for bx_i in 12:
			var x := -150.0 + bx_i * 27.3 + rng.randf_range(-2.0, 2.0)
			if absf(x) < 16.0 or absf(absf(x) - 90.0) < 13.0:
				continue
			if rng.randf() < 0.3:
				continue
			var w := rng.randf_range(9.0, 15.0)
			var d := rng.randf_range(10.0, 16.0)
			var h := rng.randf_range(7.0, 44.0)
			var zz := z + rng.randf_range(-2.0, 2.0)
			var b := Basis.IDENTITY.scaled(Vector3(w, h, d))
			var kind := rng.randi() % 4
			(type_transforms[kind] as Array).append(Transform3D(b, Vector3(x, h / 2.0, zz)))
			if rng.randf() < 0.4:
				roof_tr.append(Transform3D(Basis.IDENTITY, Vector3(x + rng.randf_range(-2, 2), h + 0.6, zz + rng.randf_range(-2, 2))))
			var cs2 := CollisionShape3D.new()
			var bs2 := BoxShape3D.new()
			bs2.size = Vector3(w, h, d)
			cs2.shape = bs2
			cs2.position = Vector3(x, h / 2.0, zz)
			collider_body.add_child(cs2)
	var bmesh := BoxMesh.new()
	var tex_specs := [
		[Color(0.28, 0.33, 0.4), Color(0.4, 0.6, 0.75), 0.12],
		[Color(0.72, 0.66, 0.55), Color(0.22, 0.3, 0.38), 0.1],
		[Color(0.52, 0.32, 0.26), Color(0.28, 0.34, 0.38), 0.08],
		[Color(0.82, 0.82, 0.8), Color(0.32, 0.48, 0.58), 0.1],
	]
	for kind in 4:
		var ts: Array = type_transforms[kind]
		if ts.is_empty():
			continue
		var bmat := StandardMaterial3D.new()
		bmat.albedo_texture = _window_tex(tex_specs[kind][0], tex_specs[kind][1], tex_specs[kind][2])
		bmat.uv1_triplanar = true
		bmat.uv1_scale = Vector3(0.16, 0.16, 0.16)
		bmat.roughness = 0.75
		root.add_child(_multimesh(bmesh, bmat, ts, [], false))
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(3.0, 1.2, 2.0)
	root.add_child(_multimesh(roof_mesh, _mat(Color(0.45, 0.46, 0.48), 0.8), roof_tr, [], false))
	var pole_tr: Array[Transform3D] = []
	var head_tr: Array[Transform3D] = []
	for sx2 in [-90.0, 0.0, 90.0]:
		for i in 16:
			var side2 := 1.0 if i % 2 == 0 else -1.0
			var z2 := 122.0 - i * 24.0
			var px: float = sx2 + side2 * (9.0 if sx2 == 0.0 else 8.0)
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
	for sx3 in [-90.0, 0.0, 90.0]:
		for i in 16:
			var side3 := 1.0 if i % 2 == 0 else -1.0
			var z3 := 122.0 - i * 24.0
			var px3: float = sx3 + side3 * (9.0 if sx3 == 0.0 else 8.0)
			var cs3 := CollisionShape3D.new()
			var bs3 := BoxShape3D.new()
			bs3.size = Vector3(0.25, 5.5, 0.25)
			cs3.shape = bs3
			cs3.position = Vector3(px3, 2.75, z3)
			lamp_body.add_child(cs3)
	var trunk_tr: Array[Transform3D] = []
	var leaf_tr: Array[Transform3D] = []
	var tree_body := StaticBody3D.new()
	root.add_child(tree_body)
	for i in 56:
		var side4 := 1.0 if i % 2 == 0 else -1.0
		var z4 := 120.0 - i * 8.5 + rng.randf_range(-3.0, 3.0)
		var x4 := side4 * (rng.randf_range(18.0, 72.0) if rng.randf() < 0.6 else rng.randf_range(105.0, 145.0))
		var s := rng.randf_range(0.8, 1.5)
		trunk_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x4, 0.9 * s, z4)))
		leaf_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x4, 2.3 * s, z4)))
		var cs4 := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.28
		cyl.height = 2.6
		cs4.shape = cyl
		cs4.position = Vector3(x4, 1.3, z4)
		tree_body.add_child(cs4)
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
	_road_plane(root, Vector2(ROAD_W, 300), Vector3(0, 0, -410), Color(0.15, 0.15, 0.16))
	var rail_body := StaticBody3D.new()
	root.add_child(rail_body)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_box := BoxMesh.new()
		rail_box.size = Vector3(0.18, 0.55, 300)
		rail.mesh = rail_box
		rail.material_override = _mat(Color(0.62, 0.63, 0.65), 0.5, 0.8)
		rail.position = Vector3(side * (ROAD_W / 2.0 + 0.6), 0.3, -410)
		root.add_child(rail)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = rail_box.size
		cs.shape = bs
		cs.position = rail.position
		rail_body.add_child(cs)
	var pole_tr: Array[Transform3D] = []
	for i in 12:
		var side2 := 1.0 if i % 2 == 0 else -1.0
		pole_tr.append(Transform3D(Basis.IDENTITY, Vector3(side2 * (ROAD_W / 2.0 + 1.4), 2.75, -275.0 - i * 24.0)))
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 5.5
	root.add_child(_multimesh(pole_mesh, _mat(Color(0.3, 0.31, 0.33), 0.6, 0.7), pole_tr, [], false))

static func _desert(root: Node3D) -> void:
	_road_plane(root, Vector2(14.0, 660), Vector3(0, 0, -890), Color(0.36, 0.33, 0.28))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.025
	for side in [-1.0, 1.0]:
		_dunes_patch(root, noise, side * (12.0 + 63.0), -700.0, side)
		_dunes_patch(root, noise, side * (12.0 + 63.0), -980.0, side)
	var cacti_tr: Array[Transform3D] = []
	var cacti_body := StaticBody3D.new()
	root.add_child(cacti_body)
	for i in 90:
		var z := rng.randf_range(-480.0, -1200.0)
		var x := rng.randf_range(-200.0, 200.0)
		if absf(x) < 11.0:
			continue
		var s := rng.randf_range(0.7, 1.6)
		cacti_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x, 1.4 * s, z)))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3 * s
		cyl.height = 2.8 * s
		cs.shape = cyl
		cs.position = Vector3(x, 1.4 * s, z)
		cacti_body.add_child(cs)
	var cactus := CylinderMesh.new()
	cactus.top_radius = 0.22
	cactus.bottom_radius = 0.3
	cactus.height = 2.8
	root.add_child(_multimesh(cactus, _mat(Color(0.24, 0.48, 0.22)), cacti_tr, [], false))
	var rock_tr: Array[Transform3D] = []
	var rock_body := StaticBody3D.new()
	root.add_child(rock_body)
	for i in 60:
		var z := rng.randf_range(-480.0, -1210.0)
		var x := rng.randf_range(-210.0, 210.0)
		if absf(x) < 10.0:
			continue
		var s := rng.randf_range(0.4, 2.6)
		var b := Basis.IDENTITY.scaled(Vector3(s, s * 0.6, s))
		rock_tr.append(Transform3D(b, Vector3(x, s * 0.35, z)))
		if s > 1.2:
			var cs2 := CollisionShape3D.new()
			var ss := SphereShape3D.new()
			ss.radius = s * 0.8
			cs2.shape = ss
			cs2.position = Vector3(x, s * 0.35, z)
			rock_body.add_child(cs2)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 2.0
	root.add_child(_multimesh(rock_mesh, _mat(Color(0.47, 0.42, 0.36)), rock_tr, [], false))
	var mesa_mesh := CylinderMesh.new()
	mesa_mesh.top_radius = 14.0
	mesa_mesh.bottom_radius = 22.0
	mesa_mesh.height = 18.0
	var mesa_tr: Array[Transform3D] = []
	var mesa_body := StaticBody3D.new()
	root.add_child(mesa_body)
	for m in [[-140.0, -820.0], [155.0, -1000.0], [-165.0, -1120.0]]:
		var mx: float = m[0]
		var mz: float = m[1]
		mesa_tr.append(Transform3D(Basis.IDENTITY, Vector3(mx, 9.0, mz)))
		var cs3 := CollisionShape3D.new()
		var cyl2 := CylinderShape3D.new()
		cyl2.radius = 18.0
		cyl2.height = 18.0
		cs3.shape = cyl2
		cs3.position = Vector3(mx, 9.0, mz)
		mesa_body.add_child(cs3)
	root.add_child(_multimesh(mesa_mesh, _mat(Color(0.6, 0.44, 0.32), 0.95), mesa_tr, [], false))

static func _dunes_patch(root: Node3D, noise: FastNoiseLite, cx: float, cz: float, side: float) -> void:
	var n_x := 44
	var n_z := 60
	var size_x := 126.0
	var size_z := 200.0
	var x0 := cx - size_x / 2.0 * side
	var verts := PackedVector3Array()
	for ix in n_x + 1:
		for iz in n_z + 1:
			var x := x0 + side * size_x * float(ix) / float(n_x)
			var z := cz - size_z / 2.0 + size_z * float(iz) / float(n_z)
			var h := maxf(0.0, noise.get_noise_2d(x, z) * 3.4 - 0.25)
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

static func _window_tex(wall: Color, glass: Color, lit_chance: float) -> ImageTexture:
	var img := Image.create(96, 192, false, Image.FORMAT_RGBA8)
	img.fill(wall)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(wall.r8) * 31 + int(glass.g8)
	var lit := Color(0.95, 0.88, 0.62)
	for row in 12:
		for col in 6:
			var wx := 3 + col * 16
			var wy := 4 + row * 16
			var c := glass if rng.randf() > lit_chance else lit
			var shade := rng.randf_range(0.7, 1.2)
			for dx in 12:
				for dy in 11:
					img.set_pixel(wx + dx, wy + dy, Color(c.r * shade, c.g * shade, c.b * shade))
	return ImageTexture.create_from_image(img)

static func spawn_traffic(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var spawns := [
		[0, 3.6, -1.0, [95.0, -55.0]],
		[0, 3.6, -1.0, [-135.0, 125.0]],
		[0, -3.6, 1.0, [90.0, -140.0]],
		[0, -3.6, 1.0, [-80.0, 120.0]],
		[1, -56.5, -1.0, [110.0, -40.0]],
		[1, -63.5, 1.0, [-110.0, 30.0]],
		[0, 86.5, -1.0, [40.0, -200.0]],
		[0, -93.5, 1.0, [-160.0, 60.0]],
	]
	for s in spawns:
		var car := TrafficCar.create(rng)
		car.axis = s[0]
		car.dir = s[2]
		car.lo = -300.0 if s[0] == 0 else -150.0
		car.hi = 130.0 if s[0] == 0 else 150.0
		var lane: float = s[1]
		var spots: Array = s[3]
		var t: float = spots[rng.randi() % spots.size()]
		if s[0] == 0:
			car.position = Vector3(lane, 0.55, t)
		else:
			car.position = Vector3(t, 0.55, lane)
		root.add_child(car)

static func _marks(root: Node3D) -> void:
	var dash_tr: Array[Transform3D] = []
	var z := 130.0
	while z > -1215.0:
		if absf(z + 60.0) >= 8.0 and absf(z + 200.0) >= 8.0:
			dash_tr.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, z)))
		z -= 8.0
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.18, 0.012, 2.4)
	root.add_child(_multimesh(dash_mesh, _mat(Color(0.9, 0.88, 0.8)), dash_tr, [], false))
	var cross_tr: Array[Transform3D] = []
	for cz in [-20.0, -60.0, -120.0, -200.0]:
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

static func _multimesh(mesh: Mesh, mat: Material, transforms: Array, colors: Array, use_colors: bool) -> MultiMeshInstance3D:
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
