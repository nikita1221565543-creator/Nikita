extends Node3D

const RED = Color(0.75,0.15,0.12)
const BLUE = Color(0.15,0.35,0.8)
var world: Node3D
var hud: CanvasLayer
var P: CharacterBody3D
var cam: Camera3D
var info: Label
var map: Control
var btns = {}
var touches = {}
var sol = []
var drones = []
var nades = []
var flags = []
var snd = {}
var mode = 0
var playing = false
var hp = 100.0
var mag = 30
var res = 210
var gr = 4
var cd = 0.0
var rl = 0.0
var yaw = 0.0
var pitch = 0.0
var joy = Vector2.ZERO
var down = 0.0
var crouch = false
var art = 3.0
var fpv_t = 30.0
var wave = 0
var my_drone: Node3D
var battery = 0.0
var map_zoom = 1.0
var map_off = Vector2.ZERO

func _ready():
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	Input.emulate_touch_from_mouse = true
	snd = {"shot": make_snd(0.18, 0.5), "boom": make_snd(1.4, 0.06)}
	var we = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55,0.6,0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5,0.52,0.55)
	env.fog_enabled = true
	env.fog_light_color = env.background_color
	env.fog_density = 0.006
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45,35,0)
	sun.shadow_enabled = true
	add_child(sun)
	hud = CanvasLayer.new()
	add_child(hud)
	menu("СВО ИГРА")

func make_snd(len_s, smooth) -> AudioStreamWAV:
	var n = int(22050 * len_s)
	var data = PackedByteArray()
	data.resize(n * 2)
	var v = 0.0
	for i in n:
		v = lerpf(v, randf_range(-1, 1), smooth)
		var env = pow(1.0 - float(i) / n, 3) * minf(1.0, i / 40.0)
		data.encode_s16(i * 2, int(clampf(v * env * 2.0, -1, 1) * 24000))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = data
	return w

func play(k, pos):
	var a = AudioStreamPlayer3D.new()
	a.stream = snd[k]
	a.unit_size = 14
	world.add_child(a)
	a.position = pos
	a.finished.connect(a.queue_free)
	a.play()

# ---------- интерфейс ----------
func clear_ui():
	for c in hud.get_children():
		c.queue_free()
	btns.clear()
	touches.clear()
	joy = Vector2.ZERO
	map = null

func label(text, pos, size = 22) -> Label:
	var l = Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	hud.add_child(l)
	return l

func btn(id, text, pos, size = Vector2(130,70)):
	var r = ColorRect.new()
	r.color = Color(0,0,0,0.45)
	r.position = pos
	r.size = size
	hud.add_child(r)
	label(text, pos + Vector2(10, size.y / 2 - 14), 20)
	btns[id] = Rect2(pos, size)

func menu(title):
	playing = false
	clear_ui()
	var s = get_viewport().get_visible_rect().size
	label(title, Vector2(s.x / 2 - 180, 60), 42)
	var names = ["МИССИЯ 1 — ЗАХВАТ", "МИССИЯ 2 — ГОСТОМЕЛЬ", "ПЕСОЧНИЦА"]
	for i in 3:
		btn("m%d" % (i + 1), names[i], Vector2(s.x / 2 - 180, 160 + i * 100), Vector2(360,80))

func game_ui():
	clear_ui()
	var s = get_viewport().get_visible_rect().size
	info = label("", Vector2(20,15))
	label("+", s / 2 - Vector2(8,18), 30)
	btn("fire", "ОГОНЬ", s - Vector2(170,190), Vector2(150,100))
	btn("jump", "ПРЫЖОК", s - Vector2(170,80))
	btn("crouch", "ПРИСЕСТЬ", s - Vector2(310,80))
	btn("reload", "ЗАРЯДИТЬ", s - Vector2(450,80))
	btn("nade", "ГРАНАТА", s - Vector2(310,160))
	btn("drone", "FPV-ДРОН", Vector2(s.x - 150, 15))
	btn("map", "КАРТА", Vector2(s.x - 290, 15))
	btn("heal", "МЕДИК", Vector2(s.x - 150, 95))
	btn("pow", "ПЛЕН", Vector2(s.x - 150, 175))
	btn("menu", "МЕНЮ", Vector2(s.x - 430, 15))

# ---------- мир ----------
func mat(c) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func box(pos, size, color, solid = false, parent = null) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat(color)
	m.position = pos
	(parent if parent else world).add_child(m)
	if solid:
		var body = StaticBody3D.new()
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		m.add_child(body)
	return m

func house(x, z):
	box(Vector3(x,7.5,z), Vector3(10,15,22), Color(0.62,0.58,0.52), true)
	box(Vector3(x,15.2,z), Vector3(10.6,0.4,22.6), Color(0.25,0.25,0.26))
	for side in [-5.05, 5.05]:
		for f in 5:
			for k in 6:
				var burnt = randf() < 0.2
				box(Vector3(x + side, 1.9 + f * 2.9, z - 9 + k * 3.6), Vector3(0.12,1.5,1.4), Color(0.04,0.03,0.03) if burnt else Color(0.2,0.3,0.4))
			box(Vector3(x + side, 0.9 + f * 2.9, z), Vector3(0.2,0.15,22), Color(0.45,0.42,0.38))

func flag(pos):
	box(pos + Vector3(0,2,0), Vector3(0.12,4,0.12), Color.GRAY)
	var cloth = box(pos + Vector3(0.7,3.5,0), Vector3(1.3,0.8,0.05), BLUE)
	flags.append({"pos": pos, "cloth": cloth, "prog": 0.0, "red": false})

func start(m):
	if world:
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	mode = m
	playing = true
	hp = 100.0
	mag = 30
	res = 210
	gr = 4
	yaw = 0.0
	pitch = 0.0
	down = 0.0
	wave = 0
	fpv_t = 40.0
	my_drone = null
	crouch = false
	sol.clear()
	drones.clear()
	nades.clear()
	flags.clear()
	box(Vector3(0,-0.5,-30), Vector3(200,1,240), Color(0.24,0.27,0.17), true)
	if m == 2:
		# Гостомель: схема (полоса, перрон, ангар, вышка)
		box(Vector3(-30,0.02,-30), Vector3(22,0.04,220), Color(0.18,0.18,0.19))
		for i in 20:
			box(Vector3(-30,0.06,70 - i * 11), Vector3(0.6,0.02,5), Color.WHITE)
		box(Vector3(5,0.03,-60), Vector3(48,0.04,60), Color(0.35,0.35,0.34))
		for x in [-14, 24]:
			box(Vector3(x,7,-92), Vector3(2,14,26), Color(0.5,0.53,0.55), true)
		box(Vector3(5,14.5,-92), Vector3(40,1,26), Color(0.4,0.42,0.45), true)
		box(Vector3(5,7,-105), Vector3(40,14,1), Color(0.45,0.48,0.5), true)
		box(Vector3(42,10,-40), Vector3(5,20,5), Color(0.65,0.65,0.62), true)
		box(Vector3(42,21,-40), Vector3(8,3,8), Color(0.2,0.35,0.45), true)
		flag(Vector3(5,0,-55))
		flag(Vector3(5,0,-85))
	else:
		for z in [-5, -40, -75, -110]:
			house(-32, z)
			house(32, z)
		flag(Vector3(0,0,-45))
		flag(Vector3(0,0,-95))
	for i in 40:
		box(Vector3(randf_range(-18,18),0.5,randf_range(-100,10)), Vector3(randf_range(1,3),1,0.8), Color(0.4,0.34,0.24), true)
	for i in 60:
		var x = randf_range(55,90) * (1 if i % 2 else -1)
		var z = randf_range(-130,60)
		box(Vector3(x,1.5,z), Vector3(0.5,3,0.5), Color(0.25,0.17,0.1))
		box(Vector3(x,4,z), Vector3(3,3,3), Color(0.15,0.28,0.12))
	P = CharacterBody3D.new()
	P.collision_layer = 4
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	P.add_child(cs)
	world.add_child(P)
	P.position = Vector3(0,0.1,15)
	cam = Camera3D.new()
	cam.far = 400
	cam.fov = 72
	world.add_child(cam)
	cam.current = true
	for i in 4:
		soldier("A", Vector3(-6 + i * 4, 0, 12))
	for f in flags:
		for i in 5:
			soldier("E", f.pos + Vector3(randf_range(-10,10),0,randf_range(-8,4)))
	game_ui()

func soldier(team, pos):
	var n = Node3D.new()
	world.add_child(n)
	n.position = pos
	var u = Color(0.25,0.3,0.18) if team == "A" else Color(0.35,0.33,0.22)
	for x in [-0.15, 0.15]:
		box(Vector3(x,0.4,0), Vector3(0.22,0.8,0.25), u, false, n)
		box(Vector3(x * 2.4,1.15,0), Vector3(0.16,0.65,0.18), u, false, n).name = "arm%d" % (1 if x < 0 else 2)
	box(Vector3(0,1.15,0), Vector3(0.55,0.7,0.32), u.darkened(0.25), false, n)
	box(Vector3(0,1.67,0), Vector3(0.28,0.3,0.28), Color(0.7,0.52,0.4), false, n)
	box(Vector3(0,1.86,0), Vector3(0.36,0.16,0.36), u.darkened(0.4), false, n)
	box(Vector3(0,1.2,0), Vector3(0.57,0.12,0.34), RED if team == "A" else BLUE, false, n)
	box(Vector3(0.2,1.2,-0.45), Vector3(0.08,0.12,0.9), Color(0.06,0.06,0.06), false, n).name = "gun"
	sol.append({"n": n, "team": team, "hp": 100.0, "cd": randf_range(1,3), "st": "fight"})

# ---------- бой ----------
func burst(pos, color, n, speed, size, life = 0.8, grav = -9.0):
	var p = CPUParticles3D.new()
	var q = BoxMesh.new()
	q.size = Vector3.ONE * size
	var m = mat(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	p.amount = n
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	p.spread = 180
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector3(0,grav,0)
	world.add_child(p)
	p.position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.2).timeout.connect(p.queue_free)

func clear_line(a, b) -> bool:
	var q = PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func hurt(s, dmg, dir):
	s.hp -= dmg
	burst(s.n.position + Vector3(0,1.2,0), Color(0.4,0,0), 14, 4, 0.07)
	if s.hp <= 0:
		kill(s, dir)
	elif s.hp < 40 and s.st == "fight":
		if s.team == "E" and randf() < 0.5:
			s.st = "sur"
			s.n.get_node("gun").visible = false
			for a in ["arm1", "arm2"]:
				s.n.get_node(a).position.y = 1.75
		else:
			s.st = "wnd"
			s.n.scale.y = 0.6

func kill(s, dir):
	sol.erase(s)
	var body = RigidBody3D.new()
	body.collision_layer = 2
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	body.add_child(cs)
	world.add_child(body)
	body.position = s.n.position + Vector3(0,0.95,0)
	s.n.reparent(body)
	s.n.position = Vector3(0,-0.95,0)
	body.apply_impulse(dir * 4 + Vector3(0,2,0), Vector3(0,0.5,0))
	body.angular_velocity = Vector3(randf_range(-3,3),0,randf_range(-3,3))
	get_tree().create_timer(12).timeout.connect(body.queue_free)

func boom(pos, r = 7.0):
	play("boom", pos)
	burst(pos, Color(1,0.5,0.05), 50, 9, 0.35, 0.5, 0)
	burst(pos, Color(0.12,0.11,0.1), 40, 4, 0.7, 2.5, 1.5)
	burst(pos, Color(0.3,0.22,0.12), 30, 12, 0.15)
	for s in sol.duplicate():
		var d = s.n.position.distance_to(pos)
		if d < r:
			hurt(s, 180 * (1 - d / r) + 20, (s.n.position - pos).normalized())
	var dp = P.position.distance_to(pos)
	if dp < r * 1.4:
		hp -= maxf(0, 70 * (1 - dp / r))
		var push = (P.position - pos).normalized() * 12
		P.velocity = Vector3(push.x, 6, push.z)
		down = 2.2

func shoot():
	if cd > 0 or rl > 0 or down > 0:
		return
	if mag <= 0:
		reload()
		return
	mag -= 1
	cd = 0.11
	var o = cam.global_position
	var d = -cam.global_transform.basis.z
	play("shot", o + d)
	pitch += 0.006
	var best = null
	var bt = 150.0
	for s in sol:
		if s.st == "pow":
			continue
		for h in [1.15, 1.7]:
			var c = s.n.position + Vector3(0, h * s.n.scale.y, 0)
			var t = (c - o).dot(d)
			if t > 0 and t < bt and (o + d * t).distance_to(c) < 0.35 and clear_line(o, c):
				best = s
				bt = t
	if best:
		hurt(best, 34, d)

func reload():
	if rl <= 0 and mag < 30 and res > 0:
		rl = 1.8

func action(id):
	if id.begins_with("m") and id.length() == 2:
		start(int(id.substr(1)))
		return
	match id:
		"menu": menu("ПАУЗА")
		"reload": reload()
		"jump":
			if P.is_on_floor() and down <= 0:
				P.velocity.y = 5.5
		"crouch": crouch = not crouch
		"nade":
			if gr > 0 and not my_drone:
				gr -= 1
				var m = box(cam.position, Vector3.ONE * 0.18, Color(0.1,0.2,0.1))
				nades.append({"n": m, "v": -cam.global_transform.basis.z * 16 + Vector3(0,4,0), "t": 2.2})
		"drone":
			if not my_drone:
				my_drone = make_drone(P.position + Vector3(0,3,0))
				battery = 25.0
		"heal":
			for s in sol:
				if s.team == "A" and s.n.position.distance_to(P.position) < 4:
					s.hp = 100.0
					s.st = "fight"
					s.n.scale.y = 1
					return
			hp = minf(100, hp + 25)
		"pow":
			for s in sol:
				if s.st == "sur" and s.n.position.distance_to(P.position) < 4:
					s.st = "pow"
		"map": open_map()

# ---------- карта ----------
func open_map():
	clear_ui()
	map = Control.new()
	map.draw.connect(draw_map)
	hud.add_child(map)
	map_zoom = 1.0
	map_off = Vector2.ZERO
	btn("close", "ЗАКРЫТЬ", Vector2(20,20))
	label("Красный — Россия   Синий — Украина   Серый — нейтрально", Vector2(180,40))

func m2s(p) -> Vector2:
	return get_viewport().get_visible_rect().size / 2 + map_off + Vector2(p.x, p.z + 35) * 3 * map_zoom

func area(x, z, w, h, c):
	var a = m2s(Vector3(x,0,z))
	map.draw_rect(Rect2(a, Vector2(w,h) * 3 * map_zoom), c)

func draw_map():
	map.draw_rect(Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size), Color(0.08,0.1,0.08))
	area(-60,-25,120,55, Color(RED,0.5))
	area(-60,-70,120,45, Color(RED if flags[0].red else BLUE,0.5))
	area(-60,-125,120,55, Color(RED if flags[1].red else BLUE,0.5))
	area(-60,30,120,25, Color(0.5,0.5,0.5,0.5))
	if mode == 2:
		area(-41,-140,22,220, Color(0.15,0.15,0.15))
		area(-15,-105,40,26, Color(0.7,0.7,0.7))
	map.draw_circle(m2s(P.position), 7, Color.YELLOW)

# ---------- касания ----------
func _input(e):
	if e is InputEventScreenTouch:
		if not e.pressed:
			if touches.has(e.index) and touches[e.index] == "joy":
				joy = Vector2.ZERO
			touches.erase(e.index)
			return
		for id in btns:
			if btns[id].has_point(e.position):
				touches[e.index] = id
				if id == "close":
					game_ui()
				else:
					action(id)
				return
		if playing:
			var left = e.position.x < get_viewport().get_visible_rect().size.x * 0.4
			touches[e.index] = "joy" if left else "look"
			if left:
				touches["origin"] = e.position
	elif e is InputEventScreenDrag and touches.has(e.index):
		if map:
			var other = null
			for k in touches:
				if k is int and k != e.index:
					other = touches.get("p%d" % k)
			if other != null:
				var old = (e.position - e.relative).distance_to(other)
				map_zoom = clampf(map_zoom * e.position.distance_to(other) / maxf(old,1), 0.5, 4)
			else:
				map_off += e.relative
			touches["p%d" % e.index] = e.position
			map.queue_redraw()
		elif touches[e.index] == "joy":
			joy = ((e.position - touches["origin"]) / 80).limit_length(1)
		else:
			yaw -= e.relative.x * 0.005
			pitch = clampf(pitch - e.relative.y * 0.005, -1.3, 1.3)

# ---------- дроны ----------
func make_drone(pos) -> Node3D:
	var n = Node3D.new()
	world.add_child(n)
	n.position = pos
	box(Vector3.ZERO, Vector3(0.35,0.1,0.35), Color(0.08,0.08,0.08), false, n)
	for x in [-0.35,0.35]:
		for z in [-0.35,0.35]:
			box(Vector3(x,0.08,z), Vector3(0.35,0.01,0.04), Color.GRAY, false, n).add_to_group("rotor")
	return n

# ---------- цикл ----------
func _physics_process(dt):
	if not playing or map:
		return
	cd -= dt
	if rl > 0:
		rl -= dt
		if rl <= 0:
			var k = mini(30 - mag, res)
			mag += k
			res -= k
	for r in get_tree().get_nodes_in_group("rotor"):
		r.rotate_y(40 * dt)
	var basis_y = Basis(Vector3.UP, yaw)
	var wish = basis_y * Vector3(joy.x, 0, joy.y)
	down -= dt
	if down <= 0:
		P.velocity.x = 0.0 if my_drone else wish.x * (2.5 if crouch else 5.5)
		P.velocity.z = 0.0 if my_drone else wish.z * (2.5 if crouch else 5.5)
	P.velocity.y -= 14 * dt
	P.move_and_slide()
	var roll = clampf(down, 0, 1) * 1.4
	var eye = 0.35 if down > 0.5 else (1.05 if crouch else 1.65)
	cam.position = P.position + Vector3(0,eye,0)
	cam.rotation = Vector3(pitch, yaw, roll)
	if my_drone:
		battery -= dt
		var fwd = Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(joy.x, 0, joy.y)
		my_drone.position += fwd * 18 * dt
		my_drone.rotation.y = yaw
		cam.position = my_drone.position + Vector3(0,0.2,0)
		var hit = not clear_line(my_drone.position, my_drone.position + fwd * 0.8)
		if "fire" in touches.values() or hit or battery <= 0 or my_drone.position.y < 0.3:
			boom(my_drone.position)
			my_drone.queue_free()
			my_drone = null
			cd = 0.5
	elif "fire" in touches.values():
		shoot()
	for s in sol.duplicate():
		ai(s, dt)
	for g in nades.duplicate():
		g.t -= dt
		g.v.y -= 12 * dt
		var next = g.n.position + g.v * dt
		if next.y < 0.1 or not clear_line(g.n.position, next):
			g.v *= -0.35
		else:
			g.n.position = next
		if g.t <= 0:
			nades.erase(g)
			boom(g.n.position)
			g.n.queue_free()
	fpv_t -= dt
	if fpv_t <= 0:
		fpv_t = randf_range(45,70)
		drones.append(make_drone(P.position + Vector3(randf_range(-30,30),15,-40)))
		info.text = "FPV! В УКРЫТИЕ!"
	for d in drones.duplicate():
		d.position = d.position.move_toward(P.position + Vector3(0,1,0), 9 * dt)
		if d.position.distance_to(P.position + Vector3(0,1,0)) < 1.5:
			drones.erase(d)
			boom(d.position, 5)
			d.queue_free()
	if mode != 3:
		art -= dt
		if art <= 0:
			art = randf_range(5,9)
			var a = randf() * TAU
			boom(P.position + Vector3(cos(a),0,sin(a)) * randf_range(9,25))
		for f in flags:
			if not f.red and P.position.distance_to(f.pos) < 5:
				f.prog += dt
				if f.prog >= 6:
					f.red = true
					f.cloth.material_override = mat(RED)
		if flags.all(func(f): return f.red):
			menu("ПОЗИЦИИ ЗАХВАЧЕНЫ")
			return
	elif not sol.any(func(s): return s.team == "E" and s.st == "fight"):
		wave += 1
		for i in mini(3 + wave * 2, 10):
			soldier("E", Vector3(randf_range(-25,25),0,randf_range(-70,-35)))
	if hp <= 0:
		menu("ПОГИБ")
		return
	info.text = "HP %d   %d/%d   Гранаты %d" % [hp, mag, res, gr]
	if my_drone:
		info.text = "FPV  Батарея %d с  Высота %.1f м  (ОГОНЬ — подрыв)" % [battery, my_drone.position.y]

func ai(s, dt):
	var n = s.n
	if s.st == "pow":
		if n.position.distance_to(P.position) > 3:
			n.position = n.position.move_toward(Vector3(P.position.x,0,P.position.z), 3 * dt)
		return
	if s.st != "fight":
		return
	var target = null
	var best = 50.0
	for o in sol:
		if o.team != s.team and o.st == "fight" and n.position.distance_to(o.n.position) < best:
			best = n.position.distance_to(o.n.position)
			target = o.n.position
	if s.team == "E" and n.position.distance_to(P.position) < best:
		best = n.position.distance_to(P.position)
		target = P.position
	var goal = target if target != null else P.position
	if s.team == "A" and target == null and best > 0:
		goal = P.position
	var dist = n.position.distance_to(goal)
	if (s.team == "A" and target == null and dist > 5) or (target != null and dist > 22):
		var step = n.position.direction_to(Vector3(goal.x,0,goal.z)) * 2.6 * dt
		if clear_line(n.position + Vector3.UP * 0.6, n.position + step * 10 + Vector3.UP * 0.6):
			n.position += step
	if target == null:
		return
	n.look_at(Vector3(target.x, n.position.y, target.z))
	s.cd -= dt
	if s.cd <= 0 and clear_line(n.position + Vector3.UP * 1.5, target + Vector3.UP * 1.2):
		s.cd = randf_range(0.8,2.0)
		play("shot", n.position)
		if randf() < 0.3:
			if target == P.position:
				hp -= 7
			else:
				for o in sol:
					if o.n.position == target:
						hurt(o, 25, n.position.direction_to(target))
						break
