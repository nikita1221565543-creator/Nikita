extends "res://road_v8.gd"
# ROAD PHYSICS 2.0 (v9) — надстройка над v8

var cam_mode := 0
var cam_pos := Vector3.ZERO
var yaw := 0.6
var pitch := 0.35
var gfx := 1
var temp := 75.0
var pull := 0.0
var steer_clean := 0.0
var skid := 0.0
var sq := 0.0
var debris: Array = []
var crack: StandardMaterial3D

# ---------- модель ----------
func build_car() -> void:
	super()
	var black := mat(Color(0.03, 0.03, 0.035), 0.2, 0.6)
	var chrome := mat(Color(0.85, 0.86, 0.9), 1.0, 0.15)
	var paint := mat(Color(0.62, 0.02, 0.03), 0.65, 0.22)
	for i in 4:
		panel(car, Vector3(0.95, 0.025, 0.04), Vector3(0, 0.37 + i * 0.055, 2.09), chrome)
	panel(car, Vector3(0.5, 0.13, 0.02), Vector3(0, 0.22, -2.23), mat(Color.WHITE))
	for x in [-0.97, 0.97]:
		for z in [0.18, -0.72]:
			panel(car, Vector3(0.04, 0.05, 0.2), Vector3(x, 0.63, z), chrome)
	for x in [-0.35, 0.35]:
		box(car, Vector3(0.6, 0.02, 0.025), Vector3(x, 0.8, 0.53), black, Vector3(0, 0, 0.12))
	var tread := BoxMesh.new()
	tread.size = Vector3(0.33, 0.035, 0.08)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tread
	mm.instance_count = 16
	for i in 16:
		var a := i * TAU / 16.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, cos(a), sin(a)) * 0.415))
	for q in wheels:
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = black
		q.t.add_child(n)
		var p: Vector3 = q.pos
		var x := signf(p.x) * 0.97
		box(car, Vector3(0.1, 0.07, 0.6), Vector3(x, 0.66, p.z), paint)
		for e in [-1.0, 1.0]:
			box(car, Vector3(0.1, 0.07, 0.34), Vector3(x, 0.53, p.z + e * 0.4), paint, Vector3(e * 0.75, 0, 0))

# ---------- повреждения ----------
func fly(n: Node3D, size: Vector3, mass: float) -> void:
	super(n, size, mass)
	debris.append(get_child(get_child_count() - 1))

func crash(dv: Vector3) -> void:
	if crack == null:
		var nse := FastNoiseLite.new()
		nse.noise_type = FastNoiseLite.TYPE_CELLULAR
		nse.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		nse.frequency = 0.03
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.12])
		gr.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(0.4, 0.55, 0.65, 0.35)])
		var tx := NoiseTexture2D.new()
		tx.noise = nse
		tx.color_ramp = gr
		crack = mat(Color(1, 1, 1, 0.99))
		crack.albedo_texture = tx
		crack.uv1_triplanar = true
	var at := car.to_global(Vector3(0, 0.6, 0) - (car.global_transform.basis.inverse() * dv).normalized() * 2.0)
	var saved: Array = []
	if dv.length() < 9.0:
		for d in parts:
			var m: StandardMaterial3D = d.n.material_override
			if d.kind == "g" and m != crack and m.albedo_color.a < 1.0 and d.n.global_position.distance_to(at) < 2.8:
				d.n.material_override = crack
				d.kind = "c"
				saved.append(d)
	super(dv)
	for d in saved:
		d.kind = "g"
	for q in wheels:
		if q.hp > 0.0 and q.hp < 0.65 and not q.get("flat", false):
			q["flat"] = true
			q.w.wheel_radius = 0.34
			q.t.rotation.z = signf(q.pos.x) * 0.16
			pull += signf(q.pos.x) * 0.07

func repair() -> void:
	var p := car.global_position
	var f := car.global_transform.basis.z
	for n in debris:
		if is_instance_valid(n):
			n.queue_free()
	debris.clear()
	remove_child(car)
	car.queue_free()
	parts.clear()
	wheels.clear()
	build_car()
	car.position = p + Vector3.UP * 1.2
	car.rotation.y = atan2(f.x, f.z)
	motor = 1.0
	temp = 75.0
	pull = 0.0
	steer_clean = 0.0
	hood_dmg = 0.0
	hood_a = 0.0
	hood_open = false
	prev_v = Vector3.ZERO
	cool = 0.6
	slow = 0.0

# ---------- интерфейс ----------
func add_btn(key: String, r: Rect2) -> void:
	var c := ColorRect.new()
	c.color = Color(0.05, 0.08, 0.12, 0.55)
	c.position = r.position
	c.size = r.size
	info.get_parent().add_child(c)
	var l := Label.new()
	l.text = key
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", int(r.size.x * 0.18))
	c.add_child(l)
	btns[key] = r

func ui() -> void:
	super()
	var s := get_viewport().get_visible_rect().size
	var u := s.y * 0.2
	var names := ["КАМЕРА", "ГРАФИКА", "FPS"]
	for i in 3:
		add_btn(names[i], Rect2(s.x - u * (3.5 + i * 1.15), u * 0.15, u, u * 0.5))
	add_btn("РУЧНИК", Rect2(s.x - u * 2.35, s.y - u * 1.95, u, u * 0.65))
	set_gfx()
	Engine.max_fps = 60

func set_gfx() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][gfx]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][gfx]
	for c in get_children():
		if c is DirectionalLight3D:
			c.shadow_enabled = gfx > 0
		if c is WorldEnvironment:
			c.environment.glow_enabled = gfx == 2

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed and not btns.is_empty():
		if btns["РЕМОНТ"].has_point(ev.position):
			repair()
			return
		if btns["КАМЕРА"].has_point(ev.position):
			cam_mode = (cam_mode + 1) % 4
		if btns["ГРАФИКА"].has_point(ev.position):
			gfx = (gfx + 1) % 3
			set_gfx()
		if btns["FPS"].has_point(ev.position):
			Engine.max_fps = 30 if Engine.max_fps == 60 else 60
	if ev is InputEventScreenDrag and cam_mode == 3:
		yaw -= ev.relative.x * 0.008
		pitch = clampf(pitch + ev.relative.y * 0.005, 0.05, 1.3)
	super(ev)

# ---------- физика ----------
func _physics_process(dt: float) -> void:
	car.steering = steer_clean
	super(dt)
	steer_clean = car.steering
	car.steering = steer_clean + pull
	var v := car.linear_velocity
	var hand := held("РУЧНИК") or Input.is_action_pressed("ui_accept")
	for q in wheels:
		if q.hp <= 0.0:
			continue
		var rear: bool = q.pos.z < 0.0
		var w: VehicleWheel3D = q.w
		w.wheel_friction_slip = 0.9 if hand and rear else (1.4 if q.get("flat", false) else 3.0)
		if hand and rear:
			w.engine_force = 0.0
			w.brake = 25.0
	skid = clampf((absf(v.dot(car.global_transform.basis.x)) - 2.0) / 6.0, 0.0, 1.0)
	if hand and v.length() > 4.0:
		skid = maxf(skid, 0.6)
	temp = move_toward(temp, 75.0 + rpm * 0.006 + (1.0 - motor) * 90.0, dt * 3.0)
	if temp > 125.0:
		motor = maxf(motor - dt * 0.01, 0.25)
	if motor <= 0.26:
		car.engine_force = 0.0
		rpm = 0.0

# ---------- камера и HUD ----------
func _process(dt: float) -> void:
	super(dt)
	var real := dt / maxf(Engine.time_scale, 0.01)
	var speed := car.linear_velocity.length()
	var b := car.global_transform.basis
	var f := Vector3(b.z.x, 0, b.z.z).normalized()
	var at := car.global_position + Vector3(0, 0.9, 0)
	var dist: float = [7.0, 4.8, 12.0, 6.0][cam_mode]
	var want := at - f * dist + Vector3.UP * dist * 0.33
	if cam_mode == 3:
		want = at + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	elif hood_open and speed < 1.0:
		want = car.to_global(Vector3(1.4, 2.4, 3.4))
	if cam_pos == Vector3.ZERO:
		cam_pos = want
	cam_pos = cam_pos.lerp(want, minf(real * 5.0, 1.0))
	var rq := PhysicsRayQueryParameters3D.create(at, cam_pos, 0xFFFFFFFF, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(rq)
	cam.global_position = cam_pos if hit.is_empty() else hit.position.lerp(at, 0.08)
	cam.look_at(at)
	cam.rotate_object_local(Vector3.FORWARD, clampf(car.steering * speed * 0.004, -0.08, 0.08))
	cam.fov = 68.0 + minf(speed * 0.3, 14.0)
	var wh := ""
	for q in wheels:
		wh += "✖ " if q.hp <= 0.0 else ("▲ " if q.get("flat", false) else "● ")
	var state := "ЗАГЛОХ" if motor <= 0.26 else ("ПЕРЕГРЕВ" if temp > 125.0 else "%d%%" % int(motor * 100.0))
	info.text = "%d км/ч  %d об/мин\nмотор %s  %d°C\nколёса %s" % [int(speed * 3.6), int(rpm), state, int(temp), wh]

# ---------- звук ----------
func sound() -> void:
	if pb == null:
		return
	var vol := 0.16 if rpm > 100.0 else 0.0
	for i in pb.get_frames_available():
		ph = fmod(ph + rpm / 60.0 / 22050.0, 1.0)
		var a := ph * TAU
		var s := tanh((sin(a * 2.0) + sin(a * 4.0) * 0.5 + sin(a) * 0.4) * 1.5) * vol
		s += (randf() * 2.0 - 1.0) * boom * 0.6 + sin(a * 1.5) * boom * 0.3
		sq = fmod(sq + (850.0 + randf() * 250.0) / 22050.0, 1.0)
		s += sin(sq * TAU) * skid * 0.14
		boom *= 0.9994
		pb.push_frame(Vector2.ONE * clampf(s, -1.0, 1.0))
