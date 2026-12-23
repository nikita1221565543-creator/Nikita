extends Node3D
# DESTRUCTION ENGINE — Godot 4.x, один файл

const S := 0.25
const CH := 8
# цвет, прочность, шум звука (больше = звонче)
const MATS := [null,
	[Color(0.55,0.36,0.19), 60.0, 0.25],  # 1 дерево
	[Color(0.62,0.61,0.58), 130.0, 0.12], # 2 бетон
	[Color(0.63,0.27,0.18), 85.0, 0.18],  # 3 кирпич
	[Color(0.6,0.8,0.9,0.35), 10.0, 0.95],# 4 стекло
	[Color(0.36,0.42,0.47), 200.0, 0.6]]  # 5 металл
const DIRS := [Vector3i(1,0,0),Vector3i(-1,0,0),Vector3i(0,1,0),Vector3i(0,-1,0),Vector3i(0,0,1),Vector3i(0,0,-1)]
const US := [Vector3(0,1,0),Vector3(0,0,1),Vector3(0,0,1),Vector3(1,0,0),Vector3(1,0,0),Vector3(0,1,0)]
const VS := [Vector3(0,0,1),Vector3(0,1,0),Vector3(1,0,0),Vector3(0,0,1),Vector3(0,1,0),Vector3(1,0,0)]
const TOOLS := ["КУВАЛДА","ДЕМОНТАЖ","ЗАРЯД"]

class Grid:
	var origin: Vector3
	var size: Vector3i
	var mat := PackedByteArray()
	var hp := PackedFloat32Array()
	var chunks := {}
	var dirty := {}
	func idx(p: Vector3i) -> int:
		return p.x + size.x * (p.y + size.y * p.z)
	func get_m(p: Vector3i) -> int:
		if p.x < 0 or p.y < 0 or p.z < 0 or p.x >= size.x or p.y >= size.y or p.z >= size.z:
			return 0
		return mat[idx(p)]
	func mark(p: Vector3i):
		dirty[p / CH] = true
		for d in DIRS:
			var n: Vector3i = p + d
			if get_m(n) > 0:
				dirty[n / CH] = true

var grids := []
var debris := []
var props := []
var opaque: StandardMaterial3D
var glass: StandardMaterial3D
var sounds := []
var sun: DirectionalLight3D
var player: CharacterBody3D
var cap: CollisionShape3D
var cam: Camera3D
var hand: Node3D
var label: Label
var tool := 0
var cool := 0.0
var yaw := 0.0
var pitch := 0.0
var touch := false
var buttons := {}
var held := {}
var joy_id := -1
var joy_start := Vector2.ZERO
var joy := Vector2.ZERO
var look_id := -1
var bob := 0.0
var quality := 1
var max_debris := 110

func _ready():
	touch = DisplayServer.is_touchscreen_available()
	opaque = make_mat(false)
	glass = make_mat(true)
	for i in range(1, 6):
		sounds.append(make_sound(MATS[i][2], i >= 4))
	build_env()
	build_house(Vector3(-10,0,-12), Vector3i(28,13,22), 3)
	build_house(Vector3(2,0,-15), Vector3i(36,15,28), 2)
	build_house(Vector3(4,0,2), Vector3i(22,12,20), 1)
	build_house(Vector3(-12,0,3), Vector3i(24,12,18), 5)
	for i in 14:
		make_crate(Vector3(randf_range(-3,2), 0.4, randf_range(-8,4)))
	for p in [Vector3(-8,0,-10), Vector3(5,0,-12), Vector3(8,0,-10)]:
		make_table(p)
	build_player()
	build_hud()
	if not touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func make_mat(is_glass: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.1 if is_glass else 0.85
	if is_glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		var n := NoiseTexture2D.new()
		n.noise = FastNoiseLite.new()
		n.noise.frequency = 0.08
		n.seamless = true
		var g := Gradient.new()
		g.set_color(0, Color(0.7,0.7,0.7))
		g.set_color(1, Color.WHITE)
		n.color_ramp = g
		m.albedo_texture = n
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	return m

func make_sound(bright: float, ring: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(17640)
	var low := 0.0
	for i in 8820:
		var t := i / 22050.0
		low = lerpf(low, randf_range(-1,1), bright)
		var v := low * exp(-t * 14.0)
		if ring:
			v = v * 0.6 + sin(t * TAU * (900.0 + bright * 2000.0)) * exp(-t * 18.0) * 0.3
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = data
	return w

func play(m: int, pos: Vector3):
	var a := AudioStreamPlayer3D.new()
	a.stream = sounds[m - 1]
	a.pitch_scale = randf_range(0.8, 1.15)
	a.unit_size = 8.0
	add_child(a)
	a.global_position = pos
	a.finished.connect(a.queue_free)
	a.play()

func later(time: float, action: Callable):
	var t := Timer.new()
	t.one_shot = true
	add_child(t)
	t.timeout.connect(func():
		action.call()
		t.queue_free())
	t.start(time)

func box(parent: Node, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mesh.material = m
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func collider(parent: Node, size: Vector3, pos: Vector3):
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = pos
	parent.add_child(c)

func build_env():
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.008
	env.fog_light_color = Color(0.65,0.7,0.75)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var ground := StaticBody3D.new()
	add_child(ground)
	box(ground, Vector3(70,1,70), Vector3(0,-0.5,0), Color(0.22,0.23,0.23))
	collider(ground, Vector3(70,1,70), Vector3(0,-0.5,0))
	for i in range(-6, 7):
		box(self, Vector3(0.15,0.01,1.6), Vector3(-0.5,0.006,i * 4.0), Color(0.85,0.75,0.3))
		for x in [-18.0, 18.0]:
			var post := StaticBody3D.new()
			post.position = Vector3(x, 0, i * 3.0)
			add_child(post)
			box(post, Vector3(0.15,1.6,0.15), Vector3(0,0.8,0), Color(0.3,0.3,0.32))
			box(post, Vector3(0.05,0.1,3.0), Vector3(0,1.3,0), Color(0.3,0.3,0.32))
			collider(post, Vector3(0.2,1.6,3.0), Vector3(0,0.8,0))

func build_house(origin: Vector3, size: Vector3i, wall: int):
	var g := Grid.new()
	g.origin = origin
	g.size = size
	g.mat.resize(size.x * size.y * size.z)
	g.hp.resize(g.mat.size())
	var mid := size.x / 2
	for x in size.x:
		for y in size.y:
			for z in size.z:
				var ex := x == 0 or x == size.x - 1
				var ez := z == 0 or z == size.z - 1
				var m := 0
				if y == size.y - 1:
					m = 2
				elif ex and ez:
					m = 5
				elif ex or ez:
					m = wall
					var a := z if ex else x
					if y >= 4 and y <= 7 and a % 9 >= 3 and a % 9 <= 6:
						m = 4
				elif x == mid:
					m = 1
				# двери: вход и проход в перегородке
				if y < 9 and ((z == size.z - 1 and x >= 4 and x < 9) or (x == mid and z >= 5 and z < 10)):
					m = 0
				var i := g.idx(Vector3i(x,y,z))
				g.mat[i] = m
				if m > 0:
					g.hp[i] = MATS[m][1]
					g.dirty[Vector3i(x,y,z) / CH] = true
	grids.append(g)
	rebuild(g)

func rebuild(g: Grid):
	for key in g.dirty:
		if not g.chunks.has(key):
			var body := StaticBody3D.new()
			body.position = g.origin
			body.set_meta("grid", g)
			add_child(body)
			var mi := MeshInstance3D.new()
			body.add_child(mi)
			var cs := CollisionShape3D.new()
			body.add_child(cs)
			g.chunks[key] = [mi, cs]
		var st := [SurfaceTool.new(), SurfaceTool.new()]
		var count := [0, 0]
		for t in st:
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var from: Vector3i = key * CH
		for x in range(from.x, mini(from.x + CH, g.size.x)):
			for y in range(from.y, mini(from.y + CH, g.size.y)):
				for z in range(from.z, mini(from.z + CH, g.size.z)):
					var p := Vector3i(x,y,z)
					var m := g.get_m(p)
					if m == 0:
						continue
					var s := 1 if m == 4 else 0
					var col: Color = MATS[m][0]
					var shade := 0.93 + 0.07 * float((x * 7 + y * 13 + z * 5) % 3)
					if m == 3:
						shade = 0.8 + 0.1 * float(((x + z + y % 2 * 1) / 2 + y * 3) % 4)
					shade *= 0.45 + 0.55 * clampf(g.hp[g.idx(p)] / MATS[m][1], 0.0, 1.0)
					col = Color(col.r * shade, col.g * shade, col.b * shade, col.a)
					for f in 6:
						var n := g.get_m(p + DIRS[f])
						if n > 0 and (n != 4 or m == 4):
							continue
						var c := (Vector3(p) + Vector3(DIRS[f]).max(Vector3.ZERO)) * S
						var u: Vector3 = US[f] * S
						var v: Vector3 = VS[f] * S
						st[s].set_normal(Vector3(DIRS[f]))
						st[s].set_color(col)
						for q in [c, c+u+v, c+u, c, c+v, c+u+v]:
							st[s].add_vertex(q)
						count[s] += 1
		var mesh := ArrayMesh.new()
		for s in 2:
			if count[s] > 0:
				st[s].set_material(glass if s == 1 else opaque)
				st[s].commit(mesh)
		g.chunks[key][0].mesh = mesh
		var shape: ConcavePolygonShape3D = null
		if count[0] + count[1] > 0:
			shape = ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(mesh.get_faces())
		g.chunks[key][1].shape = shape
	g.dirty.clear()

func damage_grid(g: Grid, at: Vector3, radius: float, power: float):
	var c := (at - g.origin) / S
	var r := radius / S
	var lo := Vector3i((c - Vector3.ONE * r).floor()).max(Vector3i.ZERO)
	var hi := Vector3i((c + Vector3.ONE * r).ceil()).min(g.size - Vector3i.ONE)
	var broken := 0
	var last := 0
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var p := Vector3i(x,y,z)
				var m := g.get_m(p)
				var d := (Vector3(p) + Vector3.ONE * 0.5).distance_to(c)
				if m == 0 or d > r:
					continue
				var i := g.idx(p)
				g.hp[i] -= power * (1.2 - d / r) * randf_range(0.7, 1.3)
				g.mark(p)
				last = m
				if g.hp[i] <= 0:
					g.mat[i] = 0
					broken += 1
					if broken % 3 == 1:
						var wp := g.origin + (Vector3(p) + Vector3.ONE * 0.5) * S
						spawn_debris(wp, m, (wp - at).normalized() * 2.0)
	if last > 0:
		play(last, at)
		dust(at, MATS[last][0])
	if broken > 0:
		collapse(g)
	rebuild(g)

func collapse(g: Grid):
	var seen := PackedByteArray()
	seen.resize(g.mat.size())
	var stack: Array[Vector3i] = []
	for x in g.size.x:
		for z in g.size.z:
			var p := Vector3i(x,0,z)
			if g.get_m(p) > 0:
				seen[g.idx(p)] = 1
				stack.append(p)
	while not stack.is_empty():
		var p: Vector3i = stack.pop_back()
		for d in DIRS:
			var n: Vector3i = p + d
			if g.get_m(n) > 0 and seen[g.idx(n)] == 0:
				seen[g.idx(n)] = 1
				stack.append(n)
	var fallen := 0
	for x in g.size.x:
		for y in g.size.y:
			for z in g.size.z:
				var p := Vector3i(x,y,z)
				var i := g.idx(p)
				if g.mat[i] > 0 and seen[i] == 0:
					if fallen % 7 == 0 and fallen < 300:
						spawn_debris(g.origin + Vector3(p) * S, g.mat[i], Vector3.DOWN, 2.0)
					g.mark(p)
					g.mat[i] = 0
					fallen += 1
	if fallen > 20:
		play(2, g.origin + Vector3(g.size) * S * 0.5)

func spawn_debris(pos: Vector3, m: int, vel: Vector3, scale_up := 1.0):
	while debris.size() >= max_debris:
		debris.pop_front().queue_free()
	var b := RigidBody3D.new()
	var size := Vector3(randf_range(0.6,1.3), randf_range(0.5,1.0), randf_range(0.6,1.3)) * S * scale_up
	if m == 1:
		size *= Vector3(0.5, 0.5, 2.0)
	if m == 4:
		size.y = 0.03
	b.mass = maxf(0.1, size.x * size.y * size.z * (80.0 if m == 5 else 30.0))
	b.collision_layer = 2
	b.collision_mask = 7
	add_child(b)
	b.position = pos
	box(b, size, Vector3.ZERO, MATS[m][0])
	collider(b, size, Vector3.ZERO)
	b.linear_velocity = vel + Vector3(randf(), randf(), randf()) - Vector3.ONE * 0.5
	b.angular_velocity = Vector3(randf_range(-4,4), randf_range(-4,4), randf_range(-4,4))
	debris.append(b)

func dust(pos: Vector3, color: Color):
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 20
	p.lifetime = 1.0
	p.spread = 180.0
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0,-1.5,0)
	p.color = Color(color.r, color.g, color.b, 0.55)
	add_child(p)
	p.global_position = pos
	p.emitting = true
	later(1.5, p.queue_free)

func make_prop(pos: Vector3, parts: Array, m: int):
	var b := RigidBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 15
	b.mass = 6.0
	add_child(b)
	b.position = pos
	for part in parts:
		box(b, part[0], part[1], MATS[m][0].darkened(randf() * 0.2))
		collider(b, part[0], part[1])
	b.set_meta("prop", [MATS[m][1], m, parts])
	props.append(b)

func make_crate(pos: Vector3):
	make_prop(pos, [[Vector3.ONE * 0.6, Vector3.ZERO]], 1)

func make_table(pos: Vector3):
	var parts := [[Vector3(1.4,0.08,0.8), Vector3(0,0.75,0)]]
	for x in [-0.6, 0.6]:
		for z in [-0.3, 0.3]:
			parts.append([Vector3(0.08,0.72,0.08), Vector3(x,0.36,z)])
	make_prop(pos, parts, 1)

func damage_prop(b: RigidBody3D, at: Vector3, power: float):
	var info: Array = b.get_meta("prop")
	info[0] -= power
	b.apply_impulse((b.global_position - at).normalized() * power * 0.15, at - b.global_position)
	play(info[1], at)
	if info[0] <= 0:
		for part in info[2]:
			for k in 2:
				spawn_debris(b.to_global(part[1]), info[1], Vector3.UP * 2.0)
		props.erase(b)
		b.queue_free()

func build_player():
	player = CharacterBody3D.new()
	player.collision_layer = 8
	player.collision_mask = 5
	add_child(player)
	player.position = Vector3(0, 0.1, 9)
	cap = CollisionShape3D.new()
	cap.shape = CapsuleShape3D.new()
	cap.shape.radius = 0.3
	cap.shape.height = 1.8
	cap.position.y = 0.9
	player.add_child(cap)
	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.fov = 75
	cam.near = 0.05
	player.add_child(cam)
	cam.make_current()
	hand = Node3D.new()
	cam.add_child(hand)
	show_tool()

func show_tool():
	for c in hand.get_children():
		c.queue_free()
	hand.position = Vector3(0.35,-0.35,-0.6)
	var dark := Color(0.2,0.2,0.22)
	if tool == 0:
		box(hand, Vector3(0.04,0.55,0.04), Vector3.ZERO, Color(0.5,0.3,0.15))
		box(hand, Vector3(0.14,0.13,0.28), Vector3(0,0.3,0), dark)
	elif tool == 1:
		box(hand, Vector3(0.12,0.16,0.3), Vector3.ZERO, Color(0.9,0.6,0.1))
		box(hand, Vector3(0.03,0.03,0.35), Vector3(0,0,-0.3), dark)
	else:
		box(hand, Vector3(0.14,0.14,0.14), Vector3.ZERO, Color(0.8,0.15,0.1))
		box(hand, Vector3(0.04,0.06,0.04), Vector3(0,0.1,0), dark)
	if label:
		label.text = "%d · %s" % [tool + 1, TOOLS[tool]]

func build_hud():
	var layer := CanvasLayer.new()
	add_child(layer)
	var view := get_viewport().get_visible_rect().size
	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 32)
	cross.position = view / 2 - Vector2(9, 22)
	layer.add_child(cross)
	label = Label.new()
	label.position = Vector2(20, 16)
	label.add_theme_font_size_override("font_size", 26)
	layer.add_child(label)
	show_tool()
	if not touch:
		return
	var b := view.y * 0.15
	var list := {
		"УДАР": Vector2(view.x - b * 1.4, view.y - b * 1.5),
		"ПРЫЖОК": Vector2(view.x - b * 2.6, view.y - b * 1.2),
		"СЕСТЬ": Vector2(view.x - b * 1.2, view.y - b * 2.7),
		"СМЕНА": Vector2(view.x - b * 1.2, b * 0.2),
		"ЗАНОВО": Vector2(view.x - b * 2.4, b * 0.2),
		"КАЧЕСТВО": Vector2(view.x - b * 3.6, b * 0.2)}
	for key in list:
		var l := Label.new()
		l.text = key
		l.position = list[key]
		l.size = Vector2(b, b)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0,0,0,0.4)
		sb.set_corner_radius_all(int(b / 2))
		l.add_theme_stylebox_override("normal", sb)
		layer.add_child(l)
		buttons[key] = Rect2(list[key], Vector2(b, b))

func press(key: String):
	if key == "СМЕНА":
		tool = (tool + 1) % 3
		show_tool()
	elif key == "ЗАНОВО":
		get_tree().reload_current_scene()
	elif key == "КАЧЕСТВО":
		quality = (quality + 1) % 3
		sun.shadow_enabled = quality > 0
		get_viewport().scaling_3d_scale = [0.6, 0.85, 1.0][quality]
		max_debris = [50, 110, 200][quality]
		label.text = "Качество: " + ["низкое", "среднее", "высокое"][quality]

func turn(rel: Vector2, k: float):
	yaw -= rel.x * k
	pitch = clampf(pitch - rel.y * k, -1.5, 1.5)

func _unhandled_input(e):
	if e is InputEventScreenTouch:
		if e.pressed:
			for key in buttons:
				if buttons[key].has_point(e.position):
					held[e.index] = key
					press(key)
					return
			if e.position.x < get_viewport().get_visible_rect().size.x * 0.45:
				joy_id = e.index
				joy_start = e.position
			else:
				look_id = e.index
		else:
			held.erase(e.index)
			if e.index == joy_id:
				joy_id = -1
				joy = Vector2.ZERO
			if e.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			joy = ((e.position - joy_start) / 90.0).limit_length(1.0)
		elif e.index == look_id:
			turn(e.relative, 0.005)
	elif not touch:
		if e is InputEventMouseMotion:
			turn(e.relative, 0.0025)
		elif e is InputEventMouseButton and e.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e is InputEventKey and e.pressed and not e.echo:
			if e.keycode >= KEY_1 and e.keycode <= KEY_3:
				tool = e.keycode - KEY_1
				show_tool()
			elif e.keycode == KEY_R:
				press("ЗАНОВО")
			elif e.keycode == KEY_Q:
				press("КАЧЕСТВО")
			elif e.keycode == KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func use_tool():
	cool = [0.55, 0.15, 1.0][tool]
	var tw := create_tween()
	tw.tween_property(hand, "rotation:x", -1.1 if tool == 0 else -0.2, 0.1)
	tw.tween_property(hand, "rotation:x", 0.0, 0.2)
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * (8.0 if tool == 2 else 3.2), 7)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var at: Vector3 = hit.position - hit.normal * 0.08
	var obj: Object = hit.collider
	if tool == 2:
		var c := box(self, Vector3.ONE * 0.18, hit.position + hit.normal * 0.09, Color(0.9,0.1,0.05))
		later(1.5, func():
			explode(c.position)
			c.queue_free())
		return
	var radius: float = [0.55, 0.3][tool]
	var power: float = [75.0, 90.0][tool]
	if obj.has_meta("grid"):
		damage_grid(obj.get_meta("grid"), at, radius, power)
	elif obj.has_meta("prop"):
		damage_prop(obj, at, power * 0.5)
	elif obj is RigidBody3D:
		obj.apply_central_impulse(-cam.global_basis.z * 2.0)

func explode(at: Vector3):
	for g in grids:
		var far: Vector3 = g.origin + Vector3(g.size) * S
		if at.distance_to(at.clamp(g.origin, far)) < 1.8:
			damage_grid(g, at, 1.8, 260.0)
	for p in props.duplicate():
		if p.global_position.distance_to(at) < 3.0:
			damage_prop(p, at, 90.0)
	for b in debris + props:
		var d: Vector3 = b.global_position - at
		if d.length() < 4.0 and not b.is_queued_for_deletion():
			b.sleeping = false
			b.apply_central_impulse((d.normalized() + Vector3.UP * 0.4) * b.mass * (4.0 - d.length()) * 2.5)
	dust(at, Color(1.0,0.6,0.2))
	dust(at, Color(0.25,0.25,0.25))
	play(2, at)
	var light := OmniLight3D.new()
	light.light_color = Color(1,0.6,0.2)
	light.light_energy = 6.0
	light.omni_range = 8.0
	add_child(light)
	light.position = at
	later(0.12, light.queue_free)

func _physics_process(dt):
	cool -= dt
	var keys := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	var move := (keys + joy).limit_length(1.0)
	var down := held.values()
	var crouch := Input.is_physical_key_pressed(KEY_CTRL) or "СЕСТЬ" in down
	if crouch:
		cap.shape.height = 1.1
		cap.position.y = 0.55
	elif cap.shape.height < 1.8 and not player.test_move(player.global_transform, Vector3.UP * 0.7):
		cap.shape.height = 1.8
		cap.position.y = 0.9
	player.rotation.y = yaw
	cam.rotation.x = pitch
	var dir := player.global_basis * Vector3(move.x, 0, move.y)
	var speed := 2.0 if cap.shape.height < 1.8 else 4.2
	player.velocity.x = dir.x * speed
	player.velocity.z = dir.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 12.0 * dt
	elif Input.is_physical_key_pressed(KEY_SPACE) or "ПРЫЖОК" in down:
		player.velocity.y = 4.5
	# подъём на ступеньку (край пролома)
	if player.is_on_floor() and move.length() > 0.1 and player.test_move(player.global_transform, dir * 0.15):
		var up := player.global_transform
		up.origin.y += 0.3
		if not player.test_move(up, dir * 0.15):
			player.position.y += 0.28
	player.move_and_slide()
	for i in player.get_slide_collision_count():
		var other := player.get_slide_collision(i).get_collider()
		if other is RigidBody3D:
			other.apply_central_impulse(dir * 0.6)
	bob += dt * 9.0 * move.length()
	cam.position.y = (0.95 if cap.shape.height < 1.8 else 1.6) + sin(bob) * 0.025
	var mouse := not touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if cool <= 0 and (mouse or "УДАР" in down):
		use_tool()
