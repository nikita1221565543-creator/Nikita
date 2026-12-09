extends Node3D

var points: Array = []
var blue_spawns: Array = []
var red_spawns: Array = []
var rng := RandomNumberGenerator.new()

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
