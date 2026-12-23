extends Node3D
# ROAD PHYSICS v7. Узел Node3D + этот скрипт = вся игра

var car: VehicleBody3D
var cam: Camera3D
var wheels: Array = []
var parts: Array = []
var hinge: Node3D
var fan: Node3D
var engine_node: Node3D
var fx := {}
var touches := {}
var btns := {}
var info: Label
var prev_v := Vector3.ZERO
var cool := 0.0
var slow := 0.0
var shake := 0.0
var motor := 1.0
var hood_dmg := 0.0
var hood_open := false
var hood_a := 0.0
var rpm := 900.0
var boom := 0.0
var ph := 0.0
var pb: AudioStreamGeneratorPlayback

func mat(c: Color, metal := 0.0, rough := 0.6, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func mi(parent: Node, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n

func box(p: Node, s: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return mi(p, b, m, pos, rot)

func cyl(p: Node, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return mi(p, c, m, pos, rot)

func shape(body: Node, s: Vector3, pos := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = pos
	body.add_child(cs)

# ---------- мир ----------
func solid(s: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation = rot
	add_child(b)
	box(b, s, Vector3.ZERO, m)
	shape(b, s)

func world_v7() -> void:
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.18, 0.34, 0.65)
	sm.sky_horizon_color = Color(0.95, 0.68, 0.48)
	sm.ground_horizon_color = Color(0.55, 0.45, 0.38)
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.65, 0.55)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -40, 0)
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var noise := NoiseTexture2D.new()
	noise.noise = FastNoiseLite.new()
	noise.seamless = true
	var asphalt := mat(Color(0.34, 0.33, 0.32), 0.0, 0.85)
	asphalt.albedo_texture = noise
	asphalt.uv1_triplanar = true
	asphalt.uv1_scale = Vector3.ONE * 0.15
	solid(Vector3(400, 1, 400), Vector3(0, -0.5, 0), asphalt)
	var concrete := mat(Color(0.62, 0.6, 0.56), 0.0, 0.9)
	var yellow := mat(Color(0.95, 0.7, 0.05))
	for i in 40:
		box(self, Vector3(0.18, 0.01, 2.0), Vector3(0, 0.01, i * 5.0 - 60.0), yellow)
	# краш-стена, трамплины, столбы, бочки
	solid(Vector3(14, 3, 1.5), Vector3(0, 1.5, 60), concrete)
	for i in 14:
		box(self, Vector3(0.5, 0.5, 0.05), Vector3(i - 6.5, 2.4, 59.2), yellow if i % 2 == 0 else mat(Color.BLACK))
	solid(Vector3(5, 0.3, 9), Vector3(-12, 1.0, 20), concrete, Vector3(-0.25, 0, 0))
	solid(Vector3(5, 0.3, 9), Vector3(12, 1.7, -30), concrete, Vector3(0.4, 0, 0))
	for i in 8:
		solid(Vector3(0.6, 4, 0.6), Vector3(9 if i % 2 == 0 else -9, 2, i * 11.0 - 35.0), concrete)
		solid(Vector3(2, 0.14, 0.8), Vector3(18, 0.07, i * 3.0), yellow)
	for i in 24:
		var r := RigidBody3D.new()
		r.mass = 25.0
		r.position = Vector3(-22 + (i % 6) * 1.1, 0.6, 35 + int(i / 6.0) * 1.1)
		add_child(r)
		cyl(r, 0.45, 1.1, Vector3.ZERO, mat(Color(0.75, 0.12, 0.05), 0.5, 0.45))
		shape(r, Vector3(0.8, 1.1, 0.8))

# ---------- кузов ----------
func panel_v7(p: Node3D, s: Vector3, pos: Vector3, m: Material, kind := "k") -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	b.subdivide_width = int(s.x * 10.0)
	b.subdivide_height = int(s.y * 10.0)
	b.subdivide_depth = int(s.z * 10.0)
	var arr := b.get_mesh_arrays()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var n := mi(p, am, m, pos)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	parts.append({"n": n, "arr": arr, "orig": v.duplicate(), "sz": s, "kind": kind, "hp": 14.0, "loose": false})
	return n

func build_car() -> void:
	car = VehicleBody3D.new()
	car.mass = 1200.0
	car.position = Vector3(0, 1.0, -20)
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, 0.05, 0)
	add_child(car)
	shape(car, Vector3(1.85, 0.55, 4.2), Vector3(0, 0.33, 0))
	shape(car, Vector3(1.55, 0.6, 1.5), Vector3(0, 1.05, -0.3))
	var paint := mat(Color(0.62, 0.02, 0.03), 0.65, 0.22)
	paint.clearcoat_enabled = true
	paint.clearcoat_roughness = 0.05
	var black := mat(Color(0.04, 0.04, 0.045), 0.2, 0.55)
	var glass := mat(Color(0.3, 0.45, 0.55, 0.35), 0.8, 0.05)
	var lamp := mat(Color(1.0, 0.95, 0.75), 0.0, 0.2, 2.5)
	var red := mat(Color(0.9, 0.02, 0.02), 0.2, 0.3, 1.2)
	panel(car, Vector3(1.6, 0.1, 4.0), Vector3(0, 0.08, 0), black, "f")
	panel(car, Vector3(1.9, 0.32, 0.18), Vector3(0, 0.2, 2.12), black)
	panel(car, Vector3(1.9, 0.32, 0.18), Vector3(0, 0.2, -2.12), black)
	panel(car, Vector3(1.1, 0.24, 0.06), Vector3(0, 0.46, 2.04), black)
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		panel(car, Vector3(0.14, 0.36, 1.4), Vector3(x * 0.88, 0.52, 1.36), paint, "f")
		panel(car, Vector3(0.1, 0.58, 1.4), Vector3(x * 0.9, 0.44, -0.05), paint)
		panel(car, Vector3(0.14, 0.45, 1.34), Vector3(x * 0.88, 0.48, -1.4), paint, "f")
		panel(car, Vector3(0.36, 0.18, 0.08), Vector3(x * 0.68, 0.48, 2.07), lamp, "g")
		panel(car, Vector3(0.42, 0.14, 0.08), Vector3(x * 0.64, 0.52, -2.09), red, "g")
		panel(car, Vector3(0.02, 0.56, 1.28), Vector3(x * 0.77, 1.02, -0.28), glass, "g")
		panel(car, Vector3(0.09, 0.66, 0.1), Vector3(x * 0.76, 1.03, 0.42), paint, "f")
		panel(car, Vector3(0.09, 0.66, 0.16), Vector3(x * 0.76, 1.03, -0.98), paint, "f")
		box(car, Vector3(0.22, 0.13, 0.14), Vector3(x * 1.04, 0.8, 0.5), black)
		box(car, Vector3(0.45, 0.6, 0.15), Vector3(x * 0.38, 0.55, -0.6), black)
	panel(car, Vector3(1.64, 0.1, 1.5), Vector3(0, 1.38, -0.28), paint, "f")
	panel(car, Vector3(1.48, 0.6, 0.03), Vector3(0, 1.02, 0.46), glass, "g")
	panel(car, Vector3(1.48, 0.6, 0.03), Vector3(0, 1.02, -1.02), glass, "g")
	panel(car, Vector3(1.84, 0.09, 1.08), Vector3(0, 0.73, -1.52), paint)
	panel(car, Vector3(1.78, 0.44, 0.08), Vector3(0, 0.5, -2.02), paint, "f")
	panel(car, Vector3(1.7, 0.3, 0.12), Vector3(0, 0.6, 0.62), black, "f")
	hinge = Node3D.new()
	hinge.position = Vector3(0, 0.73, 0.7)
	car.add_child(hinge)
	panel(hinge, Vector3(1.82, 0.06, 1.36), Vector3(0, 0, 0.68), paint, "h")
	build_engine()
	for i in 4:
		build_wheel(Vector3(-0.98 if i % 2 == 0 else 0.98, 0.18, 1.36 if i < 2 else -1.36), i < 2)

func build_engine() -> void:
	engine_node = Node3D.new()
	engine_node.position = Vector3(0, 0.12, 1.3)
	car.add_child(engine_node)
	var e := engine_node
	var iron := mat(Color(0.22, 0.22, 0.24), 0.8, 0.45)
	var alu := mat(Color(0.72, 0.73, 0.76), 0.9, 0.3)
	var valve := mat(Color(0.75, 0.05, 0.03), 0.6, 0.25)
	var rubber := mat(Color(0.02, 0.02, 0.02), 0.0, 0.8)
	var rust := mat(Color(0.45, 0.25, 0.14), 0.7, 0.5)
	box(e, Vector3(0.52, 0.3, 0.68), Vector3(0, 0.18, 0), iron)
	box(e, Vector3(0.42, 0.12, 0.66), Vector3(0, 0.39, 0), alu)
	box(e, Vector3(0.28, 0.09, 0.62), Vector3(0, 0.49, 0), valve)
	cyl(e, 0.05, 0.03, Vector3(0, 0.55, 0.18), rubber)
	for i in 4:
		var z := -0.24 + i * 0.16
		cyl(e, 0.045, 0.34, Vector3(-0.34, 0.42, z), alu, Vector3(0, 0, 1.2))
		cyl(e, 0.038, 0.32, Vector3(0.33, 0.27, z), rust, Vector3(0, 0, 1.0))
		cyl(e, 0.012, 0.22, Vector3(0.12, 0.55, z), rubber, Vector3(0, 0, 1.4))
		box(e, Vector3(0.09, 0.03, 0.05), Vector3(0, 0.55, z), alu)
	cyl(e, 0.09, 0.62, Vector3(-0.5, 0.45, 0), alu, Vector3(PI / 2, 0, 0))
	cyl(e, 0.17, 0.12, Vector3(-0.55, 0.45, -0.3), rubber)
	box(e, Vector3(0.26, 0.22, 0.34), Vector3(0.6, 0.3, -0.2), rubber)
	cyl(e, 0.025, 0.04, Vector3(0.6, 0.43, -0.3), valve)
	cyl(e, 0.025, 0.04, Vector3(0.6, 0.43, -0.1), alu)
	box(e, Vector3(1.1, 0.4, 0.07), Vector3(0, 0.25, 0.62), iron)
	for i in 14:
		box(e, Vector3(0.012, 0.38, 0.09), Vector3(-0.52 + i * 0.08, 0.25, 0.62), alu)
	fan = Node3D.new()
	fan.position = Vector3(0, 0.27, 0.48)
	e.add_child(fan)
	for i in 6:
		var a: float = i * TAU / 6.0
		box(fan, Vector3(0.17, 0.06, 0.015), Vector3(cos(a), sin(a), 0) * 0.1, rubber, Vector3(0.4, 0, a))
	cyl(e, 0.09, 0.05, Vector3(0, 0.12, 0.38), alu, Vector3(PI / 2, 0, 0))
	cyl(e, 0.06, 0.05, Vector3(0.2, 0.34, 0.38), iron, Vector3(PI / 2, 0, 0))
	box(e, Vector3(0.025, 0.28, 0.03), Vector3(0.13, 0.23, 0.39), rubber, Vector3(0, 0, -0.75))

func build_wheel(pos: Vector3, front: bool) -> void:
	var w := VehicleWheel3D.new()
	w.position = pos
	w.use_as_traction = true
	w.use_as_steering = front
	w.wheel_radius = 0.42
	w.wheel_rest_length = 0.28
	w.wheel_friction_slip = 3.0
	w.wheel_roll_influence = 0.4
	w.suspension_travel = 0.35
	w.suspension_stiffness = 34.0
	w.suspension_max_force = 20000.0
	w.damping_compression = 0.6
	w.damping_relaxation = 0.9
	car.add_child(w)
	var t := Node3D.new()
	w.add_child(t)
	var side := Vector3(0, 0, PI / 2)
	cyl(t, 0.42, 0.32, Vector3.ZERO, mat(Color(0.025, 0.025, 0.025), 0.0, 0.9), side)
	var alu := mat(Color(0.8, 0.81, 0.84), 1.0, 0.2)
	cyl(t, 0.28, 0.33, Vector3.ZERO, mat(Color(0.08, 0.08, 0.09), 0.7, 0.4), side)
	cyl(t, 0.07, 0.37, Vector3.ZERO, alu, side)
	for i in 5:
		box(t, Vector3(0.345, 0.5, 0.055), Vector3.ZERO, alu, Vector3(i * PI / 5.0, 0, 0))
	wheels.append({"w": w, "t": t, "hp": 1.0, "pos": pos})

# ---------- частицы ----------
func particles(key: String, size: float, m: Material, amount: int, life: float, grav: Vector3, speed: float, once: bool) -> void:
	var p := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3.ONE * size
	b.material = m
	p.mesh = b
	p.amount = amount
	p.lifetime = life
	p.gravity = grav
	p.direction = Vector3.UP
	p.spread = 80.0 if once else 20.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.one_shot = once
	p.explosiveness = 0.95 if once else 0.0
	p.emitting = false
	add_child(p)
	fx[key] = p

func burst(key: String, at: Vector3) -> void:
	var p: CPUParticles3D = fx[key]
	p.global_position = at
	p.restart()

# ---------- разрушение ----------
func dent_v7(d: Dictionary, hit: Vector3, dir: Vector3, depth: float, radius: float) -> bool:
	var n: MeshInstance3D = d.n
	var xf := car.global_transform.affine_inverse() * n.global_transform
	var inv := xf.basis.inverse()
	var arr: Array = d.arr
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var orig: PackedVector3Array = d.orig
	var touched := false
	for j in v.size():
		var p := xf * v[j]
		var dist := p.distance_to(hit)
		if dist >= radius:
			continue
		var k := pow(1.0 - dist / radius, 1.5)
		var fold := sin(p.x * 17.0 + p.y * 11.0) * sin(p.z * 13.0 + p.x * 5.0)
		var push := dir * depth * k * (1.0 + fold * 0.7) + Vector3(0, fold * depth * k * 0.5, 0)
		v[j] = orig[j] + (v[j] + inv * push - orig[j]).limit_length(0.5)
		touched = true
	if not touched:
		return false
	arr[Mesh.ARRAY_VERTEX] = v
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nr := PackedVector3Array()
	nr.resize(v.size())
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		var fn := (v[c] - v[a]).cross(v[b] - v[a])
		nr[a] += fn
		nr[b] += fn
		nr[c] += fn
	for j in nr.size():
		nr[j] = nr[j].normalized()
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TANGENT] = null
	var am: ArrayMesh = n.mesh
	am.clear_surfaces()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return true

func fly(n: Node3D, size: Vector3, mass: float) -> void:
	var rb := RigidBody3D.new()
	rb.mass = mass
	add_child(rb)
	rb.global_transform = n.global_transform
	n.reparent(rb)
	shape(rb, size)
	rb.add_collision_exception_with(car)
	rb.linear_velocity = prev_v * 0.8 + Vector3(randf_range(-2, 2), 4.0, randf_range(-2, 2))
	rb.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7))

func crash_v7(dv: Vector3) -> void:
	var power := dv.length()
	var dir := (car.global_transform.basis.inverse() * dv).normalized()
	var from := -dir
	var reach := minf(0.95 / maxf(absf(from.x), 0.01), minf(0.6 / maxf(absf(from.y), 0.01), 2.15 / maxf(absf(from.z), 0.01)))
	var hit := Vector3(0, 0.45, 0) + from * reach + Vector3(randf_range(-0.3, 0.3), 0, 0)
	var at := car.to_global(hit)
	var depth := clampf(power * 0.04, 0.08, 0.45)
	var radius := 0.8 + minf(power * 0.07, 1.0)
	cool = 0.15
	boom = clampf(power / 12.0, 0.25, 1.0)
	shake = boom * 0.5
	burst("spark", at)
	if power > 9.0:
		slow = 0.7
		burst("dust", at)
	for d in parts:
		if d.loose or not d.n.visible or not dent(d, hit, dir, depth, radius):
			continue
		var dist: float = d.n.global_position.distance_to(at)
		d.hp -= power * clampf(1.3 - dist * 0.5, 0.1, 1.0)
		if d.kind == "g" and power > 4.0 and dist < radius + 0.4:
			d.n.visible = false
			burst("glass", d.n.global_position)
		elif d.kind == "k" and d.hp <= 0.0:
			d.loose = true
			fly(d.n, d.sz, 15.0)
	if hit.z > 1.2 and absf(dir.z) > 0.4:
		hood_dmg += power
		motor = maxf(motor - power * 0.02, 0.25)
		engine_node.rotation += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * power * 0.006
		engine_node.position.z = maxf(engine_node.position.z - power * 0.008, 1.05)
		if hood_dmg > 16.0 and is_instance_valid(hinge) and hinge.get_parent() == car:
			for d in parts:
				if d.kind == "h":
					d.loose = true
			fly(hinge.get_child(0), Vector3(1.8, 0.1, 1.3), 18.0)
	for q in wheels:
		var dist: float = q.pos.distance_to(hit)
		if q.hp <= 0.0 or dist > 1.6:
			continue
		q.hp -= maxf(power - 4.0, 0.0) * 0.07 * (1.6 - dist)
		if q.hp <= 0.0:
			var copy: Node3D = q.t.duplicate()
			add_child(copy)
			copy.global_transform = q.t.global_transform
			fly(copy, Vector3(0.32, 0.8, 0.8), 25.0)
			q.t.visible = false
			q.w.wheel_radius = 0.18
			q.w.use_as_traction = false
			q.w.wheel_friction_slip = 0.8

# ---------- управление ----------
func ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var s := get_viewport().get_visible_rect().size
	var u := s.y * 0.2
	var defs := {
		"◀": Rect2(u * 0.2, s.y - u * 1.2, u, u),
		"▶": Rect2(u * 1.35, s.y - u * 1.2, u, u),
		"ТОРМОЗ": Rect2(s.x - u * 2.35, s.y - u * 1.2, u, u),
		"ГАЗ": Rect2(s.x - u * 1.2, s.y - u * 1.55, u, u * 1.35),
		"РЕМОНТ": Rect2(s.x - u * 1.2, u * 0.15, u, u * 0.5),
		"КАПОТ": Rect2(s.x - u * 2.35, u * 0.15, u, u * 0.5)}
	for key in defs:
		var c := ColorRect.new()
		c.color = Color(0, 0, 0, 0.35)
		c.position = defs[key].position
		c.size = defs[key].size
		layer.add_child(c)
		var l := Label.new()
		l.text = key
		l.size = c.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", int(u * 0.2))
		c.add_child(l)
		btns[key] = defs[key]
	info = Label.new()
	info.position = Vector2(20, 16)
	info.add_theme_font_size_override("font_size", int(u * 0.22))
	layer.add_child(info)

func _input(ev: InputEvent) -> void:
	var tap := Vector2(-1, -1)
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
			tap = ev.position
		else:
			touches.erase(ev.index)
	elif ev is InputEventScreenDrag:
		touches[ev.index] = ev.position
	if btns.is_empty():
		return
	if btns["РЕМОНТ"].has_point(tap):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
	if btns["КАПОТ"].has_point(tap):
		hood_open = not hood_open

func held(key: String) -> bool:
	for p in touches.values():
		if btns[key].has_point(p):
			return true
	return false

# ---------- цикл ----------
func _ready_v7() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_2X
	world()
	build_car()
	particles("spark", 0.05, mat(Color(1.0, 0.65, 0.15), 0.0, 0.5, 4.0), 90, 0.8, Vector3(0, -12, 0), 11.0, true)
	particles("glass", 0.06, mat(Color(0.75, 0.9, 1.0, 0.8), 0.5, 0.1), 120, 1.2, Vector3(0, -10, 0), 6.0, true)
	particles("dust", 0.35, mat(Color(0.5, 0.45, 0.4, 0.25)), 40, 1.6, Vector3(0, 0.3, 0), 4.0, true)
	particles("smoke", 0.22, mat(Color(0.12, 0.12, 0.12, 0.3)), 45, 2.2, Vector3(0, 1.2, 0), 1.0, false)
	cam = Camera3D.new()
	cam.position = Vector3(0, 4, -28)
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	ui()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.12
	var pl := AudioStreamPlayer.new()
	pl.stream = gen
	add_child(pl)
	pl.play()
	pb = pl.get_stream_playback()

func _physics_process_v7(dt: float) -> void:
	var v := car.linear_velocity
	cool -= dt
	var dv := v - prev_v
	if cool <= 0.0 and dv.length() > 2.5:
		crash(dv)
	prev_v = v
	var gas := 1.0 if held("ГАЗ") or Input.is_action_pressed("ui_up") else 0.0
	var back := held("ТОРМОЗ") or Input.is_action_pressed("ui_down")
	var turn := Input.get_axis("ui_right", "ui_left")
	if held("◀"):
		turn += 1.0
	if held("▶"):
		turn -= 1.0
	var fwd := v.dot(car.global_transform.basis.z)
	car.engine_force = gas * 2300.0 * motor
	car.brake = 0.0
	if back:
		if fwd > 1.0:
			car.brake = 45.0
		else:
			car.engine_force = -1400.0 * motor
	car.steering = move_toward(car.steering, turn * 0.55 / (1.0 + v.length() * 0.035), dt * 2.0)
	rpm = lerpf(rpm, 900.0 + gas * 2200.0 + fmod(v.length(), 11.0) * 250.0, dt * 5.0)

func _process_v7(dt: float) -> void:
	var real := dt / Engine.time_scale
	slow -= real
	Engine.time_scale = 0.3 if slow > 0.0 else 1.0
	fan.rotate_z(rpm * dt * 0.05)
	engine_node.position.x = randf_range(-1, 1) * 0.003 * (2.0 - motor)
	var smoke: CPUParticles3D = fx["smoke"]
	smoke.emitting = motor < 0.8
	smoke.global_position = car.to_global(Vector3(0, 0.8, 1.5))
	if is_instance_valid(hinge) and hinge.get_child_count() > 0:
		var goal := 1.15 if hood_open else 0.0
		if hood_dmg > 5.0:
			goal = maxf(goal, 0.12 + clampf(car.linear_velocity.length() * 0.04, 0.0, 0.8) + randf() * 0.08)
		hood_a = lerpf(hood_a, goal, real * 6.0)
		hinge.rotation.x = -hood_a
	var b := car.global_transform.basis
	var f := Vector3(b.z.x, 0, b.z.z).normalized()
	var want := car.global_position - f * 7.0 + Vector3(0, 3.0, 0)
	if hood_open and car.linear_velocity.length() < 1.0:
		want = car.to_global(Vector3(1.4, 2.4, 3.4))
	cam.global_position = cam.global_position.lerp(want, minf(real * 4.0, 1.0))
	cam.look_at(car.global_position + Vector3(0, 0.7, 0))
	cam.h_offset = randf_range(-shake, shake) * 0.4
	cam.v_offset = randf_range(-shake, shake) * 0.4
	shake = move_toward(shake, 0.0, real)
	info.text = "%d км/ч   мотор %d%%" % [int(car.linear_velocity.length() * 3.6), int(motor * 100.0)]
	sound()

func sound() -> void:
	if pb == null:
		return
	for i in pb.get_frames_available():
		ph = fmod(ph + rpm / 60.0 / 22050.0, 1.0)
		var a := ph * TAU
		var s := tanh((sin(a * 2.0) + sin(a * 4.0) * 0.5 + sin(a) * 0.4) * 1.5) * 0.16
		s += (randf() * 2.0 - 1.0) * boom * 0.6 + sin(a * 1.5) * boom * 0.3
		boom *= 0.9994
		pb.push_frame(Vector2.ONE * clampf(s, -1.0, 1.0))

# ===== v8 =====
var map_id := 0
var nz := FastNoiseLite.new()
var zones: Array = []
var wob := 0.0
var spray := 0.0

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 30)
	layer.add_child(vb)
	var names := ["ROAD PHYSICS", "ПОЛИГОН", "БЕЗДОРОЖЬЕ"]
	for i in 3:
		var b := Button.new()
		b.text = names[i]
		b.disabled = i == 0
		b.custom_minimum_size = Vector2(500, 110)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 44)
		vb.add_child(b)
		b.pressed.connect(func():
			map_id = i - 1
			layer.queue_free()
			start())

func start() -> void:
	_ready_v7()
	if map_id == 1:
		car.position = Vector3(trail_x(-430.0), height(trail_x(-430.0), -430.0) + 1.0, -430)
		cam.position = car.position + Vector3(0, 4, -8)
		particles("mud", 0.12, mat(Color(0.2, 0.11, 0.05)), 60, 0.8, Vector3(0, -12, 0), 6.0, true)
	set_process(true)
	set_physics_process(true)
	set_process_input(true)

func trail_x(z: float) -> float:
	return sin(z * 0.018) * 45.0 + sin(z * 0.047) * 14.0

func height(x: float, z: float) -> float:
	var tx := trail_x(z)
	var road := nz.get_noise_2d(tx, z) * 5.0 + nz.get_noise_2d(x * 14.0, z * 14.0) * 0.3
	var wild := nz.get_noise_2d(x, z) * 9.0 + smoothstep(60.0, 150.0, absf(x)) * 35.0
	var h := lerpf(road, wild, smoothstep(6.0, 22.0, absf(x - tx)))
	for q in zones:
		h -= 0.55 * (1.0 - smoothstep(q.y * 0.4, q.y, Vector2(x - q.x, z - q.z).length()))
	return h

func world() -> void:
	world_v7()
	if map_id == 0:
		return
	for c in get_children():
		if c is StaticBody3D or c is RigidBody3D or c is MeshInstance3D:
			c.free()
	nz.frequency = 0.012
	for i in 16:
		var z := -370.0 + i * 50.0
		zones.append(Vector3(trail_x(z), 7.0, z))
	terrain()
	var water := mat(Color(0.22, 0.17, 0.1, 0.75), 0.6, 0.05)
	var slush := mat(Color(0.13, 0.07, 0.03), 0.3, 0.15)
	for i in zones.size():
		var q: Vector3 = zones[i]
		var y := height(q.x, q.z) + 0.3
		cyl(self, q.y * 0.8, 0.04, Vector3(q.x, y, q.z), water if i % 2 == 0 else slush)
	var wood := mat(Color(0.3, 0.18, 0.09), 0.0, 0.9)
	for i in 22:
		var z := -395.0 + i * 37.0
		var x := trail_x(z)
		var b := StaticBody3D.new()
		b.position = Vector3(x, height(x, z) + 0.08, z)
		b.rotation = Vector3(0, randf_range(-0.35, 0.35), PI / 2)
		add_child(b)
		cyl(b, 0.22, 8.0, Vector3.ZERO, wood)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.22
		sh.height = 8.0
		cs.shape = sh
		b.add_child(cs)
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 2.2
	crown.height = 6.0
	crown.radial_segments = 8
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.3
	trunk.bottom_radius = 0.4
	trunk.height = 3.0
	trunk.radial_segments = 6
	var spots: Array = []
	while spots.size() < 900:
		var x := randf_range(-140, 140)
		var z := randf_range(-445, 445)
		var d := absf(x - trail_x(z))
		if d < 9.0:
			continue
		var p := Vector3(x, height(x, z), z)
		spots.append(p)
		if d < 18.0:
			var b := StaticBody3D.new()
			b.position = p + Vector3.UP * 1.5
			add_child(b)
			shape(b, Vector3(0.6, 3, 0.6))
	forest(trunk, wood, spots, 1.5)
	forest(crown, mat(Color(0.07, 0.25, 0.1), 0.0, 0.95), spots, 5.0)
	var z_end := 430.0
	var fx_end := trail_x(z_end)
	box(self, Vector3(12, 1, 0.3), Vector3(fx_end, height(fx_end, z_end) + 5.0, z_end), mat(Color(1, 0.6, 0), 0.0, 0.5, 2.0))

func forest(mesh: Mesh, m: Material, spots: Array, up: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i] + Vector3.UP * up))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	add_child(n)

func terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 3.0
	for ix in 100:
		for iz in 300:
			var x := -150.0 + ix * s
			var z := -450.0 + iz * s
			for o in [Vector2(0, 0), Vector2(s, 0), Vector2(0, s), Vector2(s, 0), Vector2(s, s), Vector2(0, s)]:
				var px: float = x + o.x
				var pz: float = z + o.y
				var dirt := 1.0 - smoothstep(4.0, 9.0, absf(px - trail_x(pz)))
				var grass := Color(0.16, 0.27, 0.09).lerp(Color(0.33, 0.3, 0.2), nz.get_noise_2d(px * 5.0, pz * 5.0) + 0.5)
				st.set_color(grass.lerp(Color(0.24, 0.14, 0.07), dirt))
				st.add_vertex(Vector3(px, height(px, pz), pz))
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var m := mat(Color.WHITE, 0.0, 0.95)
	m.vertex_color_use_as_albedo = true
	var b := StaticBody3D.new()
	add_child(b)
	mi(b, mesh, m, Vector3.ZERO)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	b.add_child(cs)

# скруглённый кузов седана
func panel(p: Node3D, s: Vector3, pos: Vector3, m: Material, kind := "k") -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	b.subdivide_width = int(s.x * 10.0)
	b.subdivide_height = int(s.y * 10.0)
	b.subdivide_depth = int(s.z * 10.0)
	var arr := b.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var base := pos + (p.position if p != car else Vector3.ZERO)
	for j in v.size():
		var q := base + v[j]
		var end := smoothstep(1.1, 2.2, absf(q.z))
		var top := maxf(q.y - 0.75, 0.0)
		q.x *= 1.0 - 0.16 * end * end - top * 0.22
		if q.y > 0.55:
			q.y -= end * end * 0.12
		if absf(q.z + 0.28) < 0.95:
			q.z -= clampf((q.z + 0.28) * 2.0, -1.0, 1.0) * top * 0.5
		v[j] = q - base
	arr[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var n := mi(p, am, m, pos)
	parts.append({"n": n, "arr": arr, "orig": v.duplicate(), "sz": s, "kind": kind, "hp": 14.0, "loose": false})
	return n

# мягкость: вмятины глубже + панели дрожат после удара
func dent(d: Dictionary, hit: Vector3, dir: Vector3, depth: float, radius: float) -> bool:
	return dent_v7(d, hit, dir, depth * 1.5, radius * 1.15)

func crash(dv: Vector3) -> void:
	wob = minf(dv.length(), 20.0)
	crash_v7(dv)

func _process(dt: float) -> void:
	_process_v7(dt)
	wob *= exp(-dt * 5.0)
	var t := Time.get_ticks_msec() * 0.04
	for i in parts.size():
		var d: Dictionary = parts[i]
		if not d.loose:
			d.n.rotation = Vector3(sin(t + i), 0, cos(t * 1.3 + i)) * wob * 0.002

func _physics_process(dt: float) -> void:
	_physics_process_v7(dt)
	var mud := false
	for q in zones:
		if Vector2(car.position.x - q.x, car.position.z - q.z).length() < q.y * 0.8:
			mud = true
	car.linear_damp = 1.6 if mud else 0.0
	spray -= dt
	if mud:
		car.engine_force *= 1.35
		if spray <= 0.0 and car.linear_velocity.length() > 2.0:
			spray = 0.2
			burst("mud", car.to_global(Vector3(0, 0.1, -1.6)))
