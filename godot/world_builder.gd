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

static func _road_plane(root: Node3D, size: Vector2, pos: Vector3, color: Color, y := 0.03, yaw := 0.0) -> void:
	var road := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	road.mesh = plane
	road.material_override = _mat(color)
	road.position = Vector3(pos.x, y, pos.z)
	road.rotation.y = yaw
	root.add_child(road)

static func _box_collider(root: Node3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	root.add_child(cs)

static func _city(root: Node3D) -> void:
	var xv: Array = [-135.0, -90.0, -45.0, 0.0, 45.0, 90.0, 135.0]
	var zh: Array = [30.0, -20.0, -60.0, -100.0, -140.0, -180.0, -220.0]
	for vx in xv:
		var rw: float = 16.0 if vx == 0.0 else 14.0
		_road_plane(root, Vector2(rw, 430), Vector3(vx, 0, -65), Color(0.13, 0.13, 0.145) if vx == 0.0 else Color(0.14, 0.14, 0.15))
	for hz in zh:
		_road_plane(root, Vector2(320, 14), Vector3(0, 0, hz), Color(0.14, 0.14, 0.15), 0.025)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	_sidewalks(root, xv, zh)
	var walk_y := 0.0
	var type_transforms: Array = [[], [], [], []]
	var ledge_tr: Array[Transform3D] = []
	var balcony_slab_tr: Array[Transform3D] = []
	var balcony_rail_tr: Array[Transform3D] = []
	var ac_tr: Array[Transform3D] = []
	var roof_tr: Array[Transform3D] = []
	var trunk_tr: Array[Transform3D] = []
	var leaf_tr: Array[Transform3D] = []
	var park_tr: Array[Transform3D] = []
	var collider_body := StaticBody3D.new()
	root.add_child(collider_body)
	var x_blocks: Array = [[-210.0, -124.0]]
	for i in xv.size() - 1:
		var m1: float = 12.0 if xv[i] == 0.0 else 11.0
		var m2: float = 12.0 if xv[i + 1] == 0.0 else 11.0
		x_blocks.append([xv[i] + m1, xv[i + 1] - m2])
	x_blocks.append([146.0, 210.0])
	var z_blocks: Array = [[41.0, 165.0]]
	for i in zh.size() - 1:
		z_blocks.append([zh[i + 1] + 11.0, zh[i] - 11.0])
	z_blocks.append([-276.0, -231.0])
	for xb in x_blocks:
		var xlo: float = xb[0]
		var xhi: float = xb[1]
		if xhi - xlo < 8.0:
			continue
		for zb in z_blocks:
			var zlo: float = zb[0]
			var zhi: float = zb[1]
			if zhi - zlo < 8.0:
				continue
			var cx: float = (xlo + xhi) / 2.0
			var cz: float = (zlo + zhi) / 2.0
			if rng.randf() < 0.18:
				park_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(xhi - xlo - 2.0, 1.0, zhi - zlo - 2.0)), Vector3(cx, 0.02, cz)))
				for t in rng.randi_range(4, 7):
					var ts: float = rng.randf_range(0.9, 1.6)
					var tx: float = rng.randf_range(xlo + 2.0, xhi - 2.0)
					var tz: float = rng.randf_range(zlo + 2.0, zhi - 2.0)
					trunk_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(ts, ts, ts)), Vector3(tx, 0.9 * ts, tz)))
					leaf_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(ts, ts, ts)), Vector3(tx, 2.3 * ts, tz)))
				continue
			var cols := maxi(1, int((xhi - xlo) / 15.0))
			var rows := maxi(1, int((zhi - zlo) / 17.0))
			for gx in cols:
				for gz in rows:
					if rng.randf() < 0.22:
						continue
					var cw: float = (xhi - xlo) / float(cols)
					var cd: float = (zhi - zlo) / float(rows)
					var bw: float = minf(cw - 2.5, rng.randf_range(9.0, 14.0))
					var bd: float = minf(cd - 2.5, rng.randf_range(10.0, 15.0))
					if bw < 6.0 or bd < 6.0:
						continue
					var bx: float = xlo + cw * (float(gx) + 0.5) + rng.randf_range(-1.5, 1.5)
					var bz: float = zlo + cd * (float(gz) + 0.5) + rng.randf_range(-1.5, 1.5)
					var dist: float = Vector2(bx, bz + 60.0).length()
					var hmax: float = 12.0 + 34.0 * clampf(1.0 - dist / 300.0, 0.0, 1.0)
					var h := rng.randf_range(7.0, hmax)
					var kind := rng.randi() % 4
					(type_transforms[kind] as Array).append(Transform3D(Basis.IDENTITY.scaled(Vector3(bw, h, bd)), Vector3(bx, h / 2.0, bz)))
					var fl := 0
					var ly := 3.4
					while ly < h - 1.0:
						ledge_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(bw + 0.35, 0.16, bd + 0.35)), Vector3(bx, ly, bz)))
						ly += 3.4
						fl += 1
					if h < 26.0 and rng.randf() < 0.7:
						for b in rng.randi_range(1, 3):
							var by := 3.4 + b * 3.4
							if by > h - 1.5:
								break
							var bside := rng.randi() % 4
							var bpos: Vector3
							var out_dir: Vector3
							var brot: Basis
							if bside < 2:
								var sx: float = 1.0 if bside == 0 else -1.0
								out_dir = Vector3(sx, 0, 0)
								bpos = Vector3(bx + sx * (bw / 2.0 + 0.45), by, bz + rng.randf_range(-bd / 3.0, bd / 3.0))
								brot = Basis.IDENTITY
							else:
								var sz: float = 1.0 if bside == 2 else -1.0
								out_dir = Vector3(0, 0, sz)
								bpos = Vector3(bx + rng.randf_range(-bw / 3.0, bw / 3.0), by, bz + sz * (bd / 2.0 + 0.45))
								brot = Basis(Vector3.UP, PI / 2.0)
							balcony_slab_tr.append(Transform3D(brot, bpos))
							balcony_rail_tr.append(Transform3D(brot, bpos + out_dir * 0.38 + Vector3(0, 0.45, 0)))
					if rng.randf() < 0.55:
						for a in rng.randi_range(1, 2):
							var aside := -1.0 if rng.randf() < 0.5 else 1.0
							ac_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.65, 0.45, 0.4)), Vector3(bx + aside * (bw / 2.0 + 0.2), rng.randf_range(2.0, maxf(3.0, h - 2.0)), bz + rng.randf_range(-bd / 3.0, bd / 3.0))))
					if rng.randf() < 0.4:
						roof_tr.append(Transform3D(Basis.IDENTITY, Vector3(bx + rng.randf_range(-1.5, 1.5), h + 0.6, bz + rng.randf_range(-1.5, 1.5))))
					var cs2 := CollisionShape3D.new()
					var bs2 := BoxShape3D.new()
					bs2.size = Vector3(bw, h, bd)
					cs2.shape = bs2
					cs2.position = Vector3(bx, h / 2.0, bz)
					collider_body.add_child(cs2)
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3.ONE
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
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	root.add_child(_multimesh(unit, _mat(Color(0.5, 0.51, 0.53), 0.8), ledge_tr, [], false))
	var slab_mat := _mat(Color(0.62, 0.62, 0.63), 0.8)
	root.add_child(_multimesh(unit, slab_mat, balcony_slab_tr, [], false))
	var rail_mat := _mat(Color(0.25, 0.26, 0.28), 0.5, 0.6)
	root.add_child(_multimesh(unit, rail_mat, balcony_rail_tr, [], false))
	root.add_child(_multimesh(unit, _mat(Color(0.72, 0.72, 0.7), 0.7), ac_tr, [], false))
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(3.0, 1.2, 2.0)
	root.add_child(_multimesh(roof_mesh, _mat(Color(0.45, 0.46, 0.48), 0.8), roof_tr, [], false))
	var grass := PlaneMesh.new()
	root.add_child(_multimesh(grass, _mat(Color(0.22, 0.38, 0.16), 0.95), park_tr, [], false))
	for vx2 in [-90.0, -45.0, 0.0, 45.0, 90.0]:
		var half2: float = 8.0 if vx2 == 0.0 else 7.0
		for i in 14:
			var side2 := 1.0 if i % 2 == 0 else -1.0
			var z2 := 136.0 - i * 22.0
			if rng.randf() < 0.3:
				continue
			var ts2 := rng.randf_range(0.8, 1.4)
			var tx2: float = vx2 + side2 * (half2 + 2.6)
			trunk_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(ts2, ts2, ts2)), Vector3(tx2, 0.9 * ts2, z2)))
			leaf_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(ts2, ts2, ts2)), Vector3(tx2, 2.3 * ts2, z2)))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.14
	trunk_mesh.bottom_radius = 0.2
	trunk_mesh.height = 1.8
	root.add_child(_multimesh(trunk_mesh, _mat(Color(0.36, 0.25, 0.16)), trunk_tr, [], false))
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.5
	leaf_mesh.height = 3.0
	root.add_child(_multimesh(leaf_mesh, _mat(Color(0.2, 0.42, 0.16)), leaf_tr, [], false))
	_lamps(root)

static func _sidewalks(root: Node3D, xv: Array, zh: Array) -> void:
	var walk_tr: Array[Transform3D] = []
	var walk_body := StaticBody3D.new()
	root.add_child(walk_body)
	var edges: Array = [150.0]
	for hz in zh:
		edges.append(hz)
	edges.append(-280.0)
	for vx in xv:
		var half: float = 8.0 if vx == 0.0 else 7.0
		for side in [-1.0, 1.0]:
			for i in edges.size() - 1:
				var zhi: float = edges[i] - (7.0 if i >= 1 else 0.0)
				var zlo: float = edges[i + 1] + (7.0 if i + 1 <= edges.size() - 2 else 0.0)
				var ln := zhi - zlo
				if ln < 6.0:
					continue
				var wc: float = (zhi + zlo) / 2.0
				walk_tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.5, 0.14, ln)), Vector3(vx + side * (half + 1.75), 0.07, wc)))
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(3.5, 0.14, ln)
				cs.shape = bs
				cs.position = Vector3(vx + side * (half + 1.75), 0.07, wc)
				walk_body.add_child(cs)
	var walk_mesh := BoxMesh.new()
	walk_mesh.size = Vector3.ONE
	root.add_child(_multimesh(walk_mesh, _mat(Color(0.56, 0.56, 0.57)), walk_tr, [], false))

static func _lamps(root: Node3D) -> void:
	var pole_tr: Array[Transform3D] = []
	var head_tr: Array[Transform3D] = []
	var lamp_body := StaticBody3D.new()
	root.add_child(lamp_body)
	for sx in [-90.0, -45.0, 0.0, 45.0, 90.0]:
		var half: float = 8.0 if sx == 0.0 else 7.0
		for i in 14:
			var side := 1.0 if i % 2 == 0 else -1.0
			var z := 130.0 - i * 26.0
			var px: float = sx + side * (half + 1.2)
			pole_tr.append(Transform3D(Basis.IDENTITY, Vector3(px, 2.75, z)))
			head_tr.append(Transform3D(Basis.IDENTITY, Vector3(px - side * 0.9, 5.45, z)))
			var cs3 := CollisionShape3D.new()
			var bs3 := BoxShape3D.new()
			bs3.size = Vector3(0.25, 5.5, 0.25)
			cs3.shape = bs3
			cs3.position = Vector3(px, 2.75, z)
			lamp_body.add_child(cs3)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 5.5
	root.add_child(_multimesh(pole_mesh, _mat(Color(0.3, 0.31, 0.33), 0.6, 0.7), pole_tr, [], false))
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.55, 0.14, 0.25)
	root.add_child(_multimesh(head_mesh, _light(Color(1.0, 0.9, 0.65), 3.0), head_tr, [], false))

static func _highway(root: Node3D) -> void:
	_road_plane(root, Vector2(ROAD_W, 280), Vector3(0, 0, -420), Color(0.15, 0.15, 0.16))
	var rail_body := StaticBody3D.new()
	root.add_child(rail_body)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_box := BoxMesh.new()
		rail_box.size = Vector3(0.18, 0.55, 280)
		rail.mesh = rail_box
		rail.material_override = _mat(Color(0.62, 0.63, 0.65), 0.5, 0.8)
		rail.position = Vector3(side * (ROAD_W / 2.0 + 0.6), 0.3, -420)
		root.add_child(rail)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = rail_box.size
		cs.shape = bs
		cs.position = rail.position
		rail_body.add_child(cs)
	var pole_tr: Array[Transform3D] = []
	for i in 10:
		var side2 := 1.0 if i % 2 == 0 else -1.0
		pole_tr.append(Transform3D(Basis.IDENTITY, Vector3(side2 * (ROAD_W / 2.0 + 1.4), 2.75, -290.0 - i * 26.0)))
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 5.5
	root.add_child(_multimesh(pole_mesh, _mat(Color(0.3, 0.31, 0.33), 0.6, 0.7), pole_tr, [], false))

static func _desert(root: Node3D) -> void:
	_road_plane(root, Vector2(14.0, 660), Vector3(0, 0, -890), Color(0.36, 0.33, 0.28))
	var ang_l := atan2(-150.0, -220.0)
	var ang_r := atan2(150.0, -220.0)
	var seg_len := sqrt(150.0 * 150.0 + 220.0 * 220.0) + 14.0
	_road_plane(root, Vector2(12.0, seg_len), Vector3(-75.0, 0, -670), Color(0.36, 0.33, 0.28), 0.03, ang_l)
	_road_plane(root, Vector2(12.0, seg_len), Vector3(75.0, 0, -670), Color(0.36, 0.33, 0.28), 0.03, ang_r)
	_road_plane(root, Vector2(320, 12), Vector3(0, 0, -760), Color(0.36, 0.33, 0.28), 0.03)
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
		[0, 3.6, -1.0, [100.0, -40.0], 9.0, -280.0, 150.0],
		[0, -3.6, 1.0, [80.0, -160.0], 9.0, -280.0, 150.0],
		[0, -48.6, -1.0, [120.0, -20.0], 8.0, -280.0, 150.0],
		[0, -41.4, 1.0, [-100.0, 60.0], 8.0, -280.0, 150.0],
		[0, 48.6, -1.0, [60.0, -200.0], 10.0, -280.0, 150.0],
		[0, 41.4, 1.0, [-140.0, 100.0], 10.0, -280.0, 150.0],
		[0, 93.6, -1.0, [40.0, -120.0], 8.0, -280.0, 150.0],
		[0, -93.6, 1.0, [-60.0, 130.0], 8.0, -280.0, 150.0],
		[1, -56.5, -1.0, [120.0, -30.0], 9.0, -160.0, 160.0],
		[1, -63.5, 1.0, [-120.0, 40.0], 9.0, -160.0, 160.0],
		[1, -136.5, -1.0, [100.0, -60.0], 10.0, -160.0, 160.0],
		[1, -143.5, 1.0, [-100.0, 20.0], 10.0, -160.0, 160.0],
		[1, -16.5, -1.0, [60.0, -140.0], 8.0, -160.0, 160.0],
		[1, -23.5, 1.0, [-60.0, 100.0], 8.0, -160.0, 160.0],
	]
	for s in spawns:
		var car := TrafficCar.create(rng)
		car.axis = s[0]
		car.dir = s[2]
		car.speed = s[4]
		car.lo = s[5]
		car.hi = s[6]
		var lane: float = s[1]
		var spots: Array = s[3]
		var t: float = spots[rng.randi() % spots.size()]
		if s[0] == 0:
			car.position = Vector3(lane, 0.02, t)
		else:
			car.position = Vector3(t, 0.02, lane)
		root.add_child(car)

static func _marks(root: Node3D) -> void:
	var xv: Array = [-135.0, -90.0, -45.0, 0.0, 45.0, 90.0, 135.0]
	var zh: Array = [30.0, -20.0, -60.0, -100.0, -140.0, -180.0, -220.0]
	var dash_tr: Array[Transform3D] = []
	for vx in xv:
		var z := 145.0
		while z > -275.0:
			var near := false
			for hz in zh:
				if absf(z - hz) < 9.0:
					near = true
					break
			if not near:
				dash_tr.append(Transform3D(Basis.IDENTITY, Vector3(vx, 0.045, z)))
			z -= 8.0
	for hz in zh:
		var x := -155.0
		while x < 155.0:
			var near := false
			for vx in xv:
				if absf(x - vx) < 9.0:
					near = true
					break
			if not near:
				dash_tr.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x, 0.045, hz)))
			x += 8.0
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.18, 0.012, 2.4)
	root.add_child(_multimesh(dash_mesh, _mat(Color(0.9, 0.88, 0.8)), dash_tr, [], false))
	var desert_tr: Array[Transform3D] = []
	var z2 := -565.0
	while z2 > -1205.0:
		desert_tr.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, z2)))
		z2 -= 9.0
	var ang_l := atan2(-150.0, -220.0)
	var dir_l := Vector3(sin(ang_l), 0, cos(ang_l))
	for i in 22:
		desert_tr.append(Transform3D(Basis(Vector3.UP, ang_l), dir_l * (12.0 + i * 11.0) + Vector3(0, 0, -560.0)))
	var ang_r := atan2(150.0, -220.0)
	var dir_r := Vector3(sin(ang_r), 0, cos(ang_r))
	for i in 22:
		desert_tr.append(Transform3D(Basis(Vector3.UP, ang_r), dir_r * (12.0 + i * 11.0) + Vector3(0, 0, -560.0)))
	var x3 := -150.0
	while x3 < 150.0:
		desert_tr.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x3, 0.045, -760.0)))
		x3 += 9.0
	root.add_child(_multimesh(dash_mesh, _mat(Color(0.85, 0.8, 0.7)), desert_tr, [], false))
	var cross_tr: Array[Transform3D] = []
	for vx2 in [-45.0, 0.0, 45.0]:
		for hz in zh:
			for i in 9:
				cross_tr.append(Transform3D(Basis.IDENTITY, Vector3(vx2 - 6.4 + i * 1.6, 0.045, hz + 9.5)))
			for i in 9:
				cross_tr.append(Transform3D(Basis.IDENTITY, Vector3(vx2 - 6.4 + i * 1.6, 0.045, hz - 9.5)))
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
