extends Node3D

var points: Array = []
var blue_spawns: Array = []
var red_spawns: Array = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 20261208
	_ground()
	_perimeter()
	_bases()
	_points_setup()
	_center_compound()
	_cover_fields()
	_deco()
	_static_props()

func _ground() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(200, 150)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.40, 0.34)
	m.roughness = 1.0
	var tex := _noise_tex(Color(0.47, 0.44, 0.37), Color(0.38, 0.36, 0.30), 128)
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(14, 14, 1)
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
	var m := _concrete_mat()
	var body := StaticBody3D.new()
	add_child(body)
	for side in 4:
		var horizontal := side < 2
		var sign_s := 1.0 if side % 2 == 0 else -1.0
		for i in 20:
			var t := -95.0 + i * 10.0 + 5.0
			var wall := _prop("wall", 3.0)
			var x: float = t if horizontal else sign_s * 97.0
			var z: float = sign_s * 72.0 if horizontal else t * 0.75
			wall.position = Vector3(x, 1.5, z)
			if not horizontal:
				wall.rotation.y = PI / 2.0
			add_child(wall)
			_add_box_collider(body, Vector3(10.0, 3.0, 0.6), wall.position, wall.rotation.y)

func _bases() -> void:
	for team in 2:
		var cx := -78.0 if team == 0 else 78.0
		var col := Color(0.2, 0.42, 0.85) if team == 0 else Color(0.85, 0.24, 0.18)
		for i in 5:
			var sp := Vector3(cx + rng.randf_range(-6, 6), 0.1, -20 + i * 10 + rng.randf_range(-3, 3))
			if team == 0:
				blue_spawns.append(sp)
			else:
				red_spawns.append(sp)
		var pad := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(14, 0.1, 46)
		pad.mesh = pm
		var pm_mat := StandardMaterial3D.new()
		pm_mat.albedo_color = Color(col.r * 0.55, col.g * 0.55, col.b * 0.55)
		pm_mat.roughness = 0.95
		pad.material_override = pm_mat
		pad.position = Vector3(cx, 0.05, 0)
		add_child(pad)
		for i in 3:
			var tank := _prop("detail-tank", 1.0)
			tank.position = Vector3(cx + (i - 1) * 5.0, 0, (20.0 + i * 2.5) if team == 0 else (-20.0 - i * 2.5))
			add_child(tank)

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

func _center_compound() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var b := _prop("building-a", 2.0)
	b.position = Vector3(0, 0, -26)
	add_child(b)
	_add_box_collider(body, Vector3(14, 12, 12), b.position, 0.0)
	b = _prop("building-f", 1.6)
	b.position = Vector3(-22, 0, -30)
	b.rotation.y = PI * 0.5
	add_child(b)
	_add_box_collider(body, Vector3(12, 10, 12), b.position, PI / 2.0)
	b = _prop("building-k", 1.7)
	b.position = Vector3(24, 0, -28)
	b.rotation.y = -PI * 0.5
	add_child(b)
	_add_box_collider(body, Vector3(12, 10, 12), b.position, PI / 2.0)
	b = _prop("building-p", 1.5)
	b.position = Vector3(0, 0, 30)
	b.rotation.y = PI
	add_child(b)
	_add_box_collider(body, Vector3(12, 9, 12), b.position, PI)
	for i in 2:
		var ch := _prop("chimney-medium", 1.0)
		ch.position = Vector3(-8 - i * 4.0, 0, -26)
		add_child(ch)
		_add_box_collider(body, Vector3(2.2, 14, 2.2), ch.position, 0.0)
	_tower(Vector3(-44, 0, 26), body)
	_tower(Vector3(44, 0, 26), body)

func _tower(pos: Vector3, body: StaticBody3D) -> void:
	for lvl in 3:
		var w := _prop("wall", 3.0)
		w.position = pos + Vector3(0, 1.5 + lvl * 3.0, -2.4)
		w.rotation.y = PI * 0.5
		add_child(w)
		_add_box_collider(body, Vector3(0.6, 3.0, 10.0), w.position, PI / 2.0)
	for i in 2:
		var w2 := _prop("wall-low", 3.0)
		w2.position = pos + Vector3(-4.8 + i * 9.6, 1.5, 2.4)
		w2.rotation.y = PI * 0.5
		add_child(w2)
		_add_box_collider(body, Vector3(0.6, 3.0, 10.0), w2.position, PI / 2.0)
	var floor_mi := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(9.6, 0.3, 5.4)
	floor_mi.mesh = fm
	floor_mi.material_override = _concrete_mat()
	floor_mi.position = pos + Vector3(0, 4.65, 0)
	add_child(floor_mi)
	_add_box_collider(body, Vector3(9.6, 0.3, 5.4), floor_mi.position, 0.0)
	var ramp := _prop("stairs", 4.0)
	ramp.position = pos + Vector3(-2.2, 0, 4.8)
	add_child(ramp)

func _cover_fields() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for i in 26:
		var x := rng.randf_range(-70, 70)
		var z := rng.randf_range(-60, 60)
		if absf(z) < 8.0 and absf(x) < 60.0:
			continue
		var kind := rng.randi() % 5
		var node: Node3D
		var size: Vector3
		if kind == 0:
			node = _prop("crate", 1.6)
			size = Vector3(0.8, 0.8, 0.8)
		elif kind == 1:
			node = _prop("box-large", 1.2)
			size = Vector3(1.0, 0.7, 1.0)
		elif kind == 2:
			node = _prop("barrel", 1.1)
			size = Vector3(0.55, 0.9, 0.55)
		elif kind == 3:
			node = _prop("wall-low", 2.4)
			size = Vector3(0.5, 1.5, 7.2)
		else:
			node = _prop("metal-panel", 1.8)
			size = Vector3(1.4, 2.2, 0.16)
		node.position = Vector3(x, size.y / 2.0, z)
		node.rotation.y = rng.randf() * PI
		add_child(node)
		var sz := size
		if kind == 3:
			_add_box_collider(body, Vector3(7.2, 1.5, 0.5), node.position, node.rotation.y)
		elif kind == 4:
			_add_box_collider(body, Vector3(1.4, 2.2, 0.16), node.position, node.rotation.y)
		else:
			_add_box_collider(body, sz * 2.0, node.position, node.rotation.y)

func _deco() -> void:
	for i in 10:
		var x := rng.randf_range(-90, 90)
		var z := rng.randf_range(-65, 65)
		if Vector2(x, z).length() < 30:
			continue
		var rock := _prop("rock-flat", rng.randf_range(0.8, 2.0))
		rock.position = Vector3(x, 0.1, z)
		rock.rotation.y = rng.randf() * PI * 2.0
		add_child(rock)
	for i in 6:
		var tree := _prop("tree-trunk", rng.randf_range(1.2, 2.0))
		tree.position = Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-65, 65))
		add_child(tree)

func _static_props() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var spots := [Vector3(-12, 0, 12), Vector3(12, 0, 12), Vector3(-12, 0, -12), Vector3(12, 0, -12), Vector3(-40, 0, 0), Vector3(40, 0, 0)]
	for i in spots.size():
		var s: Vector3 = spots[i]
		var stack := _prop("shape-cube" if i % 2 == 0 else "shape-cylinder", rng.randf_range(1.4, 2.2))
		stack.position = s + Vector3(0, 1.2, 0)
		stack.rotation.y = rng.randf() * PI
		add_child(stack)
		_add_box_collider(body, Vector3(2.0, 2.4, 2.0), stack.position, 0.0)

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
