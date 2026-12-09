extends Node3D

var points: Array = []
var blue_spawns: Array = []
var red_spawns: Array = []
var rng := RandomNumberGenerator.new()
var msn_origin := Vector3(0, 0, -300)
var apt_origin := Vector3(500, 0, 0)
var msn_flags: Array = []
var apt_flags: Array = []
var truck: Node3D
var heli: Node3D

func _ready() -> void:
	rng.seed = 20261208
	_ground()
	_roads()
	_perimeter()
	_bases()
	_points_setup()
	_sector_a_range()
	_sector_b_assault()
	_central_compound()
	_obstacle_course()
	_north_camp()
	_edge_deco()
	_dust()
	build_msn_area()
	build_apt_area()

func _ground() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(200, 150)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.52, 0.47, 0.37)
	m.roughness = 1.0
	var tex := _noise_tex(Color(0.56, 0.51, 0.40), Color(0.44, 0.40, 0.31), 128)
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(16, 16, 1)
	mi.material_override = m
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(200, 1, 150)
	cs.shape = shape
	cs.position = Vector3(0, -0.5, 0)
	body.add_child(cs)
	add_child(body)

func _roads() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.23, 0.23, 0.24)
	m.roughness = 0.92
	var main_road := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(200, 0.06, 11)
	main_road.mesh = bm
	main_road.material_override = m
	main_road.position = Vector3(0, 0.03, 0)
	add_child(main_road)
	for rx in [-30.0, 30.0]:
		var cross := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(11, 0.06, 80)
		cross.mesh = cm
		cross.material_override = m
		cross.position = Vector3(rx, 0.03, 0)
		add_child(cross)
	var dash := StandardMaterial3D.new()
	dash.albedo_color = Color(0.85, 0.83, 0.72)
	dash.roughness = 0.9
	for i in 14:
		var d := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(2.4, 0.02, 0.25)
		d.mesh = dm
		d.material_override = dash
		d.position = Vector3(-95.0 + i * 14.6, 0.07, 0)
		add_child(d)
	for rx in [-30.0, 30.0]:
		for i in 8:
			var d2 := MeshInstance3D.new()
			var dm2 := BoxMesh.new()
			dm2.size = Vector3(0.25, 0.02, 2.4)
			d2.mesh = dm2
			d2.material_override = dash
			d2.position = Vector3(rx, 0.07, -36.0 + i * 10.1)
			add_child(d2)

func _noise_tex(c1: Color, c2: Color, size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var n := _hash_noise(x, y)
			img.set_pixel(x, y, c1.lerp(c2, n))
	return ImageTexture.create_from_image(img)

func _hash_noise(x: int, y: int) -> float:
	var h := sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453
	return h - floor(h)

func _perimeter() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var sides := [
		[Vector3(0, 1.6, -72.5), Vector3(200, 3.2, 0.8), 0.0],
		[Vector3(0, 1.6, 72.5), Vector3(200, 3.2, 0.8), 0.0],
		[Vector3(-97.5, 1.6, 0), Vector3(0.8, 3.2, 150), 0.0],
		[Vector3(97.5, 1.6, 0), Vector3(0.8, 3.2, 150), 0.0],
	]
	for s in sides:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s[1]
		mi.mesh = bm
		mi.material_override = _concrete_mat()
		mi.position = s[0]
		add_child(mi)
		_add_box_collider(body, s[1], s[0], 0.0)
	_tower(Vector3(-92, 0, -66), body)
	_tower(Vector3(92, 0, -66), body)
	_tower(Vector3(-92, 0, 66), body)
	_tower(Vector3(92, 0, 66), body)

func _bases() -> void:
	for team in 2:
		var cx := -80.0 if team == 0 else 80.0
		var col := Color(0.2, 0.42, 0.85) if team == 0 else Color(0.85, 0.24, 0.18)
		for i in 5:
			var sp := Vector3(cx + rng.randf_range(-5, 5), 0.1, -18 + i * 9 + rng.randf_range(-2, 2))
			if team == 0:
				blue_spawns.append(sp)
			else:
				red_spawns.append(sp)
		var pad := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(13, 0.1, 44)
		pad.mesh = pm
		var pm_mat := StandardMaterial3D.new()
		pm_mat.albedo_color = Color(col.r * 0.5, col.g * 0.5, col.b * 0.5)
		pm_mat.roughness = 0.95
		pad.material_override = pm_mat
		pad.position = Vector3(cx, 0.05, 0)
		add_child(pad)
		var body := StaticBody3D.new()
		add_child(body)
		var flag := _prop("flag", 2.4)
		flag.position = Vector3(cx + (5.0 if team == 0 else -5.0), 0, 14)
		add_child(flag)
		var tent := _prop("building-k", 5.4)
		tent.position = Vector3(cx, 0, -26)
		add_child(tent)
		_add_box_collider(body, Vector3(5.9, 3.5, 4.1), tent.position + Vector3(0, 1.75, 0), 0.0)
		for i in 3:
			var crate := _prop("crate", 1.6)
			crate.position = Vector3(cx + rng.randf_range(-5, 5), 0.4, 18 + i * 2.5)
			add_child(crate)
			_add_box_collider(body, Vector3(0.8, 0.8, 0.8), crate.position, 0.0)
		for i in 4:
			var bag := _prop("box-large", 4.0)
			bag.position = Vector3(cx - 6.0 + i * 4.0, 0.5, (20.0 if team == 0 else -20.0))
			add_child(bag)
			_add_box_collider(body, Vector3(1.0, 1.0, 2.0), bag.position, 0.0)

func _points_setup() -> void:
	points = [
		{"name": "A", "pos": Vector3(-30, 0, 0), "radius": 10.0, "owner_team": -1, "progress": 0.5, "contested": false, "hold_blue": 0.0, "hold_red": 0.0},
		{"name": "B", "pos": Vector3(30, 0, 0), "radius": 10.0, "owner_team": -1, "progress": 0.5, "contested": false, "hold_blue": 0.0, "hold_red": 0.0},
	]
	for p in points:
		var zone := Area3D.new()
		zone.monitoring = false
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = p["radius"]
		sh.height = 6.0
		cs.shape = sh
		cs.position = Vector3(0, 3, 0)
		zone.add_child(cs)
		zone.position = p["pos"]
		add_child(zone)
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = p["radius"]
		rm.bottom_radius = p["radius"]
		rm.height = 0.12
		rm.radial_segments = 40
		ring.mesh = rm
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.9, 0.85, 0.3, 0.35)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rmat
		ring.position = p["pos"] + Vector3(0, 0.08, 0)
		add_child(ring)
		var flag := _prop("flag", 2.2)
		flag.position = p["pos"] + Vector3(p["radius"] - 1.2, 0, p["radius"] - 1.2)
		add_child(flag)

func _sector_a_range() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for i in 4:
		var bench_x := -38.0 + i * 5.2
		var top := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(3.4, 0.14, 1.0)
		top.mesh = tm
		top.material_override = _concrete_mat()
		top.position = Vector3(bench_x, 1.05, -7.0)
		add_child(top)
		_add_box_collider(body, Vector3(3.4, 1.1, 1.0), top.position, 0.0)
		for s in 2:
			var leg := _prop("crate", 1.4)
			leg.position = Vector3(bench_x - 1.3 + s * 2.6, 0.35, -7.0)
			add_child(leg)
			_add_box_collider(body, Vector3(0.7, 0.7, 0.7), leg.position, 0.0)
	for row in 3:
		var tz := 7.0 + row * 7.0
		for i in 5:
			var tx := -38.0 + i * 4.4
			var post := _prop("column-low", 3.0)
			post.position = Vector3(tx, 0, tz)
			add_child(post)
			_add_box_collider(body, Vector3(0.6, 1.6, 0.6), post.position + Vector3(0, 0.8, 0), 0.0)
			var tgt := _prop("target-a-round" if (i + row) % 2 == 0 else "target-b-round", 1.6)
			tgt.position = Vector3(tx, 1.9, tz)
			tgt.rotation.y = PI / 2.0
			add_child(tgt)
	for side in 2:
		var bx := -44.0 if side == 0 else -16.0
		for i in 5:
			var b := _prop("wall-low", 2.4)
			b.position = Vector3(bx, 0.6, -10.0 + i * 5.0)
			b.rotation.y = PI / 2.0
			add_child(b)
			_add_box_collider(body, Vector3(2.4, 1.2, 0.5), b.position, PI / 2.0)
	_tower(Vector3(-45, 0, 22), body)

func _sector_b_assault() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var blocks := [Vector3(24, 0, -6), Vector3(33, 0, -8), Vector3(38, 0, 2), Vector3(24, 0, 7), Vector3(30, 0, 12), Vector3(37, 0, 18), Vector3(23, 0, 18)]
	for i in blocks.size():
		var pos: Vector3 = blocks[i]
		var levels := 2 if i % 3 != 2 else 1
		for lvl in levels:
			var cube := _prop("shape-cube", 1.8)
			cube.position = pos + Vector3(0, 0.9 + lvl * 1.8, 0)
			cube.rotation.y = 0.12 * i
			add_child(cube)
			_add_box_collider(body, Vector3(1.8, 1.8, 1.8), pos + Vector3(0, 0.9 + lvl * 1.8, 0), cube.rotation.y)
	for hut in [Vector3(27, 0, -14), Vector3(36, 0, -2)]:
		for side in 3:
			var p := _prop("metal-panel", 4.0)
			var offset := Vector3(-1.0, 1.0, 0) if side == 0 else (Vector3(1.0, 1.0, 0) if side == 1 else Vector3(0, 1.0, -1.0))
			p.position = hut + offset
			if side < 2:
				p.rotation.y = PI / 2.0
			add_child(p)
			if side < 2:
				_add_box_collider(body, Vector3(0.2, 2.0, 2.0), p.position, 0.0)
			else:
				_add_box_collider(body, Vector3(2.0, 2.0, 0.2), p.position, 0.0)
	for i in 4:
		var bag := _prop("box-large", 4.0)
		var ang := i * PI / 2.0 + 0.4
		bag.position = Vector3(30.0 + cos(ang) * 8.5, 0.5, sin(ang) * 8.5)
		bag.rotation.y = -ang
		add_child(bag)
		_add_box_collider(body, Vector3(1.0, 1.0, 2.0), bag.position, -ang)
	_tower(Vector3(45, 0, -16), body)

func _central_compound() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var b := _prop("building-a", 5.0)
	b.position = Vector3(0, 0, -28)
	add_child(b)
	_add_box_collider(body, Vector3(10.4, 7.4, 6.2), b.position + Vector3(0, 3.7, 0), 0.0)
	b = _prop("building-f", 4.5)
	b.position = Vector3(-20, 0, -34)
	b.rotation.y = PI * 0.5
	add_child(b)
	_add_box_collider(body, Vector3(5.8, 8.6, 8.1), b.position + Vector3(0, 4.3, 0), PI / 2.0)
	b = _prop("building-k", 4.5)
	b.position = Vector3(22, 0, -34)
	add_child(b)
	_add_box_collider(body, Vector3(5.9, 3.5, 4.1), b.position + Vector3(0, 1.75, 0), 0.0)
	b = _prop("building-p", 5.0)
	b.position = Vector3(0, 0, 32)
	b.rotation.y = PI
	add_child(b)
	_add_box_collider(body, Vector3(8.4, 3.6, 5.0), b.position + Vector3(0, 1.8, 0), PI)
	for i in 2:
		var ch := _prop("chimney-medium", 4.0)
		ch.position = Vector3(-9 - i * 4.0, 0, -28)
		add_child(ch)
		_add_box_collider(body, Vector3(1.8, 7.7, 1.8), ch.position + Vector3(0, 3.85, 0), 0.0)
	for i in 3:
		var tank := _prop("detail-tank", 4.0)
		tank.position = Vector3(-6.0 + i * 6.0, 0, 46)
		add_child(tank)
		_add_box_collider(body, Vector3(3.4, 1.7, 2.1), tank.position + Vector3(0, 0.85, 0), 0.0)
		var drum := _prop("barrel", 3.0)
		drum.position = Vector3(-9.0 + i * 6.0, 0.51, 42)
		add_child(drum)
		_add_box_collider(body, Vector3(0.72, 1.0, 0.72), drum.position, 0.0)

func _obstacle_course() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for i in 7:
		var x := -54.0 + i * 18.0
		if absf(x) < 8.0:
			continue
		for lvl in 3:
			var tire := _prop("shape-hollow-cylinder", 0.5)
			tire.position = Vector3(x, 0.25 + lvl * 0.5, 40)
			add_child(tire)
		_add_box_collider(body, Vector3(1.0, 1.5, 1.0), Vector3(x, 0.75, 40), 0.0)
	for i in 5:
		var x2 := -48.0 + i * 24.0
		if absf(x2) < 8.0:
			continue
		var pipe := _prop("shape-cylinder", 1.6)
		pipe.position = Vector3(x2, 0.55, 48)
		pipe.rotation = Vector3(0, 0, PI / 2.0)
		add_child(pipe)
		_add_box_collider(body, Vector3(2.0, 1.1, 1.6), Vector3(x2, 0.55, 48), 0.0)
	for i in 4:
		var x3 := -40.0 + i * 26.0
		var beam := MeshInstance3D.new()
		var bmm := BoxMesh.new()
		bmm.size = Vector3(7.0, 0.16, 0.5)
		beam.mesh = bmm
		beam.material_override = _concrete_mat()
		beam.position = Vector3(x3, 0.62, 32)
		add_child(beam)
		_add_box_collider(body, Vector3(7.0, 0.7, 0.5), Vector3(x3, 0.31, 32), 0.0)
		for s in 2:
			var sup := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.4, 0.55, 0.5)
			sup.mesh = sm
			sup.material_override = _concrete_mat()
			sup.position = Vector3(x3 - 2.8 + s * 5.6, 0.28, 32)
			add_child(sup)
	for i in 6:
		var x4 := -50.0 + i * 20.0
		if absf(x4 - 30.0) < 6.0 or absf(x4 + 30.0) < 6.0:
			continue
		var wall_v := _prop("wall-low", 2.4)
		wall_v.position = Vector3(x4, 0.6, 56)
		wall_v.rotation.y = PI / 2.0
		add_child(wall_v)
		_add_box_collider(body, Vector3(2.4, 1.2, 0.5), wall_v.position, PI / 2.0)

func _north_camp() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for i in 2:
		var tent := _prop("building-k", 5.0)
		tent.position = Vector3(-16.0 + i * 32.0, 0, -56)
		add_child(tent)
		_add_box_collider(body, Vector3(5.9, 3.5, 4.1), tent.position + Vector3(0, 1.75, 0), 0.0)
	for i in 12:
		var fence := _prop("fence-fortified", 6.0)
		fence.position = Vector3(-48.0 + i * 8.3, 1.55, -62)
		add_child(fence)
		_add_box_collider(body, Vector3(3.0, 3.1, 0.3), fence.position, 0.0)
	for i in 5:
		var bag := _prop("box-large", 4.0)
		bag.position = Vector3(-20.0 + i * 10.0, 0.5, -48)
		if absf(bag.position.x) < 6.0:
			continue
		add_child(bag)
		_add_box_collider(body, Vector3(1.0, 1.0, 2.0), bag.position, 0.0)
	var flag := _prop("flag", 2.0)
	flag.position = Vector3(0, 0, -52)
	add_child(flag)

func _edge_deco() -> void:
	for i in 10:
		var x := rng.randf_range(-92, 92)
		var z := rng.randf_range(-66, 66)
		if absf(z) < 9.0:
			continue
		if absf(x) > 70.0 and absf(z) < 26.0:
			continue
		var rock := _prop("rock-flat", rng.randf_range(1.0, 2.2))
		rock.position = Vector3(x, 0.1, z)
		rock.rotation.y = rng.randf() * PI * 2.0
		add_child(rock)
	for i in 6:
		var block := _prop("shape-cube", 1.6)
		block.position = Vector3(rng.randf_range(-88, 88), 0.8, rng.randf_range(-64, 64))
		if absf(block.position.z) < 12.0:
			continue
		add_child(block)

func _dust() -> void:
	for i in 2:
		var p := CPUParticles3D.new()
		p.amount = 40
		p.lifetime = 9.0
		p.preprocess = 6.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(55, 5, 35)
		p.direction = Vector3(1, 0, 0.3)
		p.spread = 180.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.8
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.0
		var qm := QuadMesh.new()
		qm.size = Vector2(0.09, 0.09)
		var dm := StandardMaterial3D.new()
		dm.albedo_color = Color(0.75, 0.68, 0.55, 0.16)
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qm.material = dm
		p.mesh = qm
		p.position = Vector3(-40.0 + i * 80.0, 5.0, 0)
		add_child(p)

func _tower(pos: Vector3, body: StaticBody3D) -> void:
	for cx in 2:
		for cz in 2:
			var post := _prop("column", 4.5)
			post.position = pos + Vector3(-2.1 + cx * 4.2, 0, -2.1 + cz * 4.2)
			add_child(post)
			_add_box_collider(body, Vector3(0.9, 4.5, 0.9), post.position + Vector3(0, 2.25, 0), 0.0)
	var floor_mi := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(5.2, 0.3, 5.2)
	floor_mi.mesh = fm
	floor_mi.material_override = _concrete_mat()
	floor_mi.position = pos + Vector3(0, 4.65, 0)
	add_child(floor_mi)
	_add_box_collider(body, Vector3(5.2, 0.3, 5.2), floor_mi.position, 0.0)
	for r in 3:
		var rail := _prop("wall-low", 2.0)
		var roff := Vector3(0, 5.35, -2.5) if r == 0 else (Vector3(-2.5, 5.35, 0) if r == 1 else Vector3(2.5, 5.35, 0))
		rail.position = pos + roff
		if r == 0:
			rail.rotation.y = PI / 2.0
		add_child(rail)
		_add_box_collider(body, Vector3(2.0, 1.0, 0.4) if r == 0 else Vector3(0.4, 1.0, 2.0), rail.position, 0.0)
	var ramp := _prop("stairs", 4.0)
	ramp.position = pos + Vector3(-1.5, 0, 3.4)
	add_child(ramp)
	_add_box_collider(body, Vector3(3.0, 3.6, 2.2), pos + Vector3(-1.5, 1.8, 3.4), 0.0)

func _prop(name: String, scale_f: float) -> Node3D:
	var path := "res://models/props/%s.glb" % name
	var ps: PackedScene = load(path)
	var node: Node3D = ps.instantiate()
	node.scale = Vector3.ONE * scale_f
	return node

func _concrete_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.58, 0.57, 0.54)
	m.roughness = 0.95
	return m

func _add_box_collider(body: StaticBody3D, size: Vector3, pos: Vector3, yaw: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	if absf(yaw) > 0.01:
		cs.rotation.y = yaw
	body.add_child(cs)

func pick_spawn(team: int) -> Vector3:
	var arr: Array = blue_spawns if team == 0 else red_spawns
	return arr[randi() % arr.size()]

func _area_ground(off: Vector3, w: float, d: float, tint: Color) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(w, d)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 1.0
	var tex := _noise_tex(Color(0.56, 0.51, 0.40), Color(0.44, 0.40, 0.31), 128)
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(24, 24, 1)
	mi.material_override = m
	mi.position = off
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, 1, d)
	cs.shape = shape
	cs.position = off + Vector3(0, -0.5, 0)
	body.add_child(cs)
	add_child(body)

func _area_walls(off: Vector3, w: float, d: float) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	_add_box_collider(body, Vector3(w, 20, 2), off + Vector3(0, 10, -d / 2), 0.0)
	_add_box_collider(body, Vector3(w, 20, 2), off + Vector3(0, 10, d / 2), 0.0)
	_add_box_collider(body, Vector3(2, 20, d), off + Vector3(-w / 2, 10, 0), 0.0)
	_add_box_collider(body, Vector3(2, 20, d), off + Vector3(w / 2, 10, 0), 0.0)

func _box(off: Vector3, size: Vector3, col: Color, rough := 0.9, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	mi.material_override = m
	mi.position = off
	add_child(mi)
	return mi

func _col_box(off: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	_add_box_collider(body, size, off, 0.0)

func _flag(off: Vector3, store: Array) -> void:
	var pole := _box(off + Vector3(0, 4.5, 0), Vector3(0.18, 9.0, 0.18), Color(0.5, 0.5, 0.5), 0.5, 0.6)
	_col_box(off + Vector3(0, 4.5, 0), Vector3(0.5, 9.0, 0.5))
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 7.4
	tor.outer_radius = 8.0
	ring.mesh = tor
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1, 1, 1, 0.22)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.position = off + Vector3(0, 0.05, 0)
	add_child(ring)
	var flag := _box(off + Vector3(1.1, 7.6, 0), Vector3(2.0, 1.3, 0.06), Color(0.15, 0.34, 0.72))
	store.append({"pos": off, "flag": flag, "ring": ring, "owner_team": 1})

func _trench(off: Vector3, length: float) -> void:
	var n := int(length / 2.6)
	for i in n:
		var x: float = off.x - length / 2.0 + i * 2.6
		var b1 := _box(Vector3(x, 0.25, off.z + 1.9), Vector3(1.7, 0.95, 1.1), Color(0.29, 0.25, 0.17))
		b1.rotation.y = randf_range(-0.08, 0.08)
		var b2 := _box(Vector3(x, 0.2, off.z - 1.9), Vector3(1.7, 0.8, 1.0), Color(0.27, 0.23, 0.16))
		b2.rotation.y = randf_range(-0.08, 0.08)
		if i % 2 == 0:
			_box(Vector3(x - 0.5, 0.55, off.z + 1.9), Vector3(0.6, 0.3, 0.4), Color(0.55, 0.51, 0.38))
			_box(Vector3(x + 0.5, 0.55, off.z + 1.9), Vector3(0.6, 0.3, 0.4), Color(0.55, 0.51, 0.38))
		_col_box(Vector3(x, 0.45, off.z + 1.9), Vector3(1.7, 0.9, 1.1))
		_col_box(Vector3(x, 0.4, off.z - 1.9), Vector3(1.7, 0.8, 1.0))
	var floor_mi := _box(off + Vector3(0, 0.02, 0), Vector3(length, 0.04, 3.4), Color(0.17, 0.15, 0.11))
	floor_mi.position.y = off.y + 0.02

func _house(off: Vector3, w: float, d: float, h: float, col: Color) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var wall_m := StandardMaterial3D.new()
	wall_m.albedo_color = col
	wall_m.roughness = 0.95
	var win_m := StandardMaterial3D.new()
	win_m.albedo_color = Color(0.06, 0.08, 0.1)
	win_m.roughness = 0.3
	win_m.metallic = 0.4
	for side in 2:
		var sx: float = -1.0 if side == 0 else 1.0
		var wx := MeshInstance3D.new()
		var wbm := BoxMesh.new()
		wbm.size = Vector3(0.3, h, d)
		wx.mesh = wbm
		wx.material_override = wall_m
		wx.position = off + Vector3(sx * (w / 2.0 - 0.15), h / 2.0, 0)
		add_child(wx)
		_add_box_collider(body, Vector3(0.3, h, d), wx.position, 0.0)
		for wy in int(h / 1.9):
			for k in 2:
				var win := MeshInstance3D.new()
				var wnm := BoxMesh.new()
				wnm.size = Vector3(0.08, 0.9, 1.2)
				win.mesh = wnm
				win.material_override = win_m
				win.position = off + Vector3(sx * (w / 2.0 + 0.02), 1.35 + wy * 1.9, -d / 4.0 + k * d / 2.0)
				add_child(win)
	for side in 2:
		var sz: float = -1.0 if side == 0 else 1.0
		var back := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(w, h, 0.3)
		back.mesh = bbm
		back.material_override = wall_m
		back.position = off + Vector3(0, h / 2.0, sz * (d / 2.0 - 0.15))
		add_child(back)
		_add_box_collider(body, Vector3(w, h, 0.3), back.position, 0.0)
	var roof := _box(off + Vector3(0, h + 0.15, 0), Vector3(w + 0.8, 0.3, d + 0.8), Color(0.3, 0.26, 0.2))
	roof.rotation.y = 0.0
	_add_box_collider(body, Vector3(w + 0.8, 0.3, d + 0.8), roof.position, 0.0)

func _bunker(off: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.43, 0.4)
	m.roughness = 0.95
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 2.2, 5)
	base.mesh = bm
	base.material_override = m
	base.position = off + Vector3(0, 1.1, 0)
	add_child(base)
	_add_box_collider(body, Vector3(6, 2.2, 5), base.position, 0.0)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(6.8, 0.4, 5.8)
	slab.mesh = sm
	slab.material_override = m
	slab.position = off + Vector3(0, 2.4, 0)
	add_child(slab)
	_add_box_collider(body, Vector3(6.8, 0.4, 5.8), slab.position, 0.0)
	var mound := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 3.4
	mm.height = 1.6
	mound.mesh = mm
	var mm2 := StandardMaterial3D.new()
	mm2.albedo_color = Color(0.36, 0.34, 0.24)
	mm2.roughness = 1.0
	mound.material_override = mm2
	mound.position = off + Vector3(0, 2.6, 0)
	add_child(mound)

func build_msn_area() -> void:
	var o := msn_origin
	_area_ground(o, 130, 300, Color(0.5, 0.46, 0.35))
	_area_walls(o, 130, 300)
	var road := _box(o + Vector3(0, 0.03, 0), Vector3(6.5, 0.06, 260), Color(0.22, 0.22, 0.22), 0.95)
	road.position.y = o.y + 0.03
	_trench(o + Vector3(0, 0, -24), 26.0)
	_trench(o + Vector3(-8, 0, -62), 32.0)
	_trench(o + Vector3(10, 0, -118), 32.0)
	_house(o + Vector3(-34, 0, -8), 8.0, 6.0, 2.9, Color(0.72, 0.68, 0.58))
	_house(o + Vector3(34, 0, -12), 8.0, 6.0, 2.9, Color(0.68, 0.62, 0.5))
	_house(o + Vector3(-37, 0, -90), 10.0, 8.0, 5.2, Color(0.66, 0.62, 0.55))
	_bunker(o + Vector3(-22, 0, -34))
	_bunker(o + Vector3(22, 0, -40))
	_bunker(o + Vector3(-26, 0, -72))
	_bunker(o + Vector3(14, 0, -76))
	_bunker(o + Vector3(-14, 0, -130))
	_bunker(o + Vector3(30, 0, -124))
	for i in 26:
		_tree(o + Vector3(randf_range(-60, 60), 0, randf_range(-145, 145)))
	_msn_flag(o + Vector3(-8, 0, -67))
	_msn_flag(o + Vector3(10, 0, -123))
	truck = make_truck()
	truck.position = o + Vector3(0, 0, 74)
	add_child(truck)

func _msn_flag(off: Vector3) -> void:
	_flag(off, msn_flags)

func _tree(off: Vector3) -> void:
	var trunk := _box(off + Vector3(0, 1.6, 0), Vector3(0.4, 3.2, 0.4), Color(0.3, 0.22, 0.14))
	_col_box(off + Vector3(0, 1.6, 0), Vector3(0.5, 3.2, 0.5))
	var crown := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 2.2
	cm.height = 4.5
	crown.mesh = cm
	var cm2 := StandardMaterial3D.new()
	cm2.albedo_color = Color(0.22, 0.3, 0.14)
	cm2.roughness = 1.0
	crown.material_override = cm2
	crown.position = off + Vector3(0, 5.0, 0)
	add_child(crown)

func build_apt_area() -> void:
	var o := apt_origin
	_area_ground(o, 180, 420, Color(0.46, 0.44, 0.34))
	_area_walls(o, 180, 420)
	var rw := _box(o + Vector3(0, 0.03, -40), Vector3(30, 0.06, 200), Color(0.24, 0.24, 0.23), 0.95)
	rw.position.y = o.y + 0.03
	for i in 10:
		_box(o + Vector3(0, 0.05, -130 + i * 20), Vector3(0.5, 0.02, 8), Color(0.85, 0.85, 0.8))
	var apron := _box(o + Vector3(-40, 0.03, -60), Vector3(56, 0.06, 80), Color(0.55, 0.55, 0.53), 0.95)
	apron.position.y = o.y + 0.03
	var apron2 := _box(o + Vector3(0, 0.03, 205), Vector3(100, 0.06, 50), Color(0.55, 0.55, 0.53), 0.95)
	apron2.position.y = o.y + 0.03
	heli = make_heli()
	heli.position = o + Vector3(-14, 0, 196)
	add_child(heli)
	_house(o + Vector3(36, 0, -34), 30.0, 10.0, 3.2, Color(0.72, 0.7, 0.62))
	_house(o + Vector3(-38, 0, -50), 24.0, 14.0, 5.5, Color(0.66, 0.62, 0.55))
	_house(o + Vector3(-36, 0, -96), 20.0, 12.0, 5.5, Color(0.7, 0.66, 0.58))
	_col_box(o + Vector3(22, 8, -64), Vector3(5, 16, 5))
	_box(o + Vector3(22, 17.3, -64), Vector3(7, 2.6, 7), Color(0.3, 0.4, 0.55), 0.4, 0.7)
	for p in [[-28.0, 228.0], [-12.0, 228.0], [30.0, 230.0]]:
		_house(o + Vector3(p[0], 0, p[1]), 6.0, 4.0, 2.6, Color(0.6, 0.58, 0.5))
	_apt_flag(o + Vector3(36, 0, -26))
	_apt_flag(o + Vector3(22, 0, -58))
	_apt_flag(o + Vector3(-38, 0, -40))

func _apt_flag(off: Vector3) -> void:
	_flag(off, apt_flags)

func make_truck() -> Node3D:
	var g := Node3D.new()
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color(0.31, 0.35, 0.23)
	olive.roughness = 0.6
	olive.metallic = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.13, 0.14, 0.12)
	dark.roughness = 0.7
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.35, 0.45)
	glass.roughness = 0.1
	glass.metallic = 0.8
	var canvas := StandardMaterial3D.new()
	canvas.albedo_color = Color(0.4, 0.38, 0.28)
	canvas.roughness = 0.95
	var add := func(size: Vector3, pos: Vector3, mat: StandardMaterial3D):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		g.add_child(mi)
	add.call(Vector3(2.5, 0.3, 6.4), Vector3(0, 0.75, 0.1), olive)
	add.call(Vector3(2.4, 1.6, 1.8), Vector3(0, 1.7, -2.1), olive)
	add.call(Vector3(2.2, 0.9, 0.08), Vector3(0, 2.0, -3.0), glass)
	add.call(Vector3(2.5, 2.3, 0.1), Vector3(0, 2.0, -1.7), olive)
	add.call(Vector3(0.1, 1.6, 5.2), Vector3(-1.25, 1.7, 0.95), olive)
	add.call(Vector3(0.1, 1.6, 5.2), Vector3(1.25, 1.7, 0.95), olive)
	add.call(Vector3(2.6, 0.1, 5.5), Vector3(0, 3.1, 0.95), canvas)
	add.call(Vector3(2.4, 1.4, 0.1), Vector3(0, 1.6, 3.55), olive)
	for z in [-3.2, 0.5, 2.7]:
		for sx in [-1.25, 1.25]:
			var w := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			wm.top_radius = 0.55
			wm.bottom_radius = 0.55
			wm.height = 0.4
			w.mesh = wm
			w.material_override = dark
			w.rotation.z = PI / 2.0
			w.position = Vector3(sx, 0.55, z)
			g.add_child(w)
	var body := StaticBody3D.new()
	g.add_child(body)
	_add_box_collider(body, Vector3(2.6, 2.2, 7.0), Vector3(0, 1.4, 0.3), 0.0)
	return g

func make_heli() -> Node3D:
	var g := Node3D.new()
	var body_m := StandardMaterial3D.new()
	body_m.albedo_color = Color(0.35, 0.38, 0.27)
	body_m.roughness = 0.6
	body_m.metallic = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.13, 0.14, 0.12)
	dark.roughness = 0.7
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.35, 0.45)
	glass.roughness = 0.1
	glass.metallic = 0.8
	var add := func(size: Vector3, pos: Vector3, mat: StandardMaterial3D):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		g.add_child(mi)
	add.call(Vector3(2.5, 2.0, 5.2), Vector3(0, 1.9, 0.4), body_m)
	add.call(Vector3(2.2, 0.9, 0.08), Vector3(0, 2.1, -2.2), glass)
	add.call(Vector3(2.5, 2.0, 0.1), Vector3(0, 1.9, -1.7), body_m)
	add.call(Vector3(0.5, 0.6, 5.5), Vector3(0, 2.2, 4.5), body_m)
	add.call(Vector3(0.1, 1.2, 0.8), Vector3(0, 2.9, 7.2), body_m)
	for sx in [-1.1, 1.1]:
		add.call(Vector3(0.1, 0.1, 5.6), Vector3(sx, 0.15, 0.7), dark)
		add.call(Vector3(0.08, 0.8, 0.08), Vector3(sx, 0.55, -0.8), dark)
		add.call(Vector3(0.08, 0.8, 0.08), Vector3(sx, 0.55, 2.4), dark)
	var rotor := Node3D.new()
	rotor.position = Vector3(0, 3.3, 0.4)
	g.add_child(rotor)
	for i in 2:
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(9.0, 0.06, 0.4)
		blade.mesh = bm
		blade.material_override = dark
		blade.rotation.y = PI / 2.0 * i
		rotor.add_child(blade)
	g.set_meta("rotor", rotor)
	var body := StaticBody3D.new()
	g.add_child(body)
	_add_box_collider(body, Vector3(2.6, 2.4, 6.0), Vector3(0, 1.9, 0.6), 0.0)
	return g

func make_tank(team: int) -> Node3D:
	var g := Node3D.new()
	var hull_m := StandardMaterial3D.new()
	hull_m.albedo_color = Color(0.32, 0.37, 0.24) if team == 0 else Color(0.36, 0.36, 0.29)
	hull_m.roughness = 0.7
	hull_m.metallic = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.11, 0.12, 0.1)
	dark.roughness = 0.9
	var add := func(size: Vector3, pos: Vector3, mat: StandardMaterial3D, parent: Node3D) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		parent.add_child(mi)
		return mi
	add.call(Vector3(3.2, 0.9, 6.2), Vector3(0, 1.05, 0), hull_m, g)
	add.call(Vector3(0.6, 0.9, 6.6), Vector3(-1.6, 0.55, 0), dark, g)
	add.call(Vector3(0.6, 0.9, 6.6), Vector3(1.6, 0.55, 0), dark, g)
	var turret := Node3D.new()
	turret.position = Vector3(0, 1.9, 0.3)
	g.add_child(turret)
	add.call(Vector3(2.1, 0.8, 2.6), Vector3(0, 0, 0), hull_m, turret)
	var band_col := Color(0.95, 0.95, 0.92) if team == 0 else Color(0.2, 0.35, 0.95)
	add.call(Vector3(0.5, 0.2, 0.5), Vector3(0, 0.5, 0), StandardMaterial3D.new(), turret).material_override.albedo_color = band_col
	add.call(Vector3(0.24, 0.24, 4.2), Vector3(0, 0.1, 3.3), dark, turret)
	g.set_meta("turret", turret)
	var body := StaticBody3D.new()
	g.add_child(body)
	_add_box_collider(body, Vector3(3.4, 2.0, 6.6), Vector3(0, 1.0, 0), 0.0)
	return g
