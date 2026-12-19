extends Node3D
# ROAD PHYSICS: EXTREME SIMULATOR — один файл, всё строится кодом.
# Установка: Godot 4.2+ -> новый проект -> сцена с корнем Node3D -> прикрепить этот скрипт -> Project Settings:
# Display/Window/Handheld/Orientation = Landscape; Rendering = Mobile. Сохранить сцену и сделать главной. Export -> Android.
const CARS := [
	{"n":"Седан","mass":1300.0,"f":4500.0,"sz":Vector3(1.8,0.5,4.4),"rpm":7000.0,"sp":55.0,"r":0.36},
	{"n":"Купе","mass":1100.0,"f":6000.0,"sz":Vector3(1.9,0.45,4.2),"rpm":8000.0,"sp":70.0,"r":0.36},
	{"n":"Джип","mass":2000.0,"f":6500.0,"sz":Vector3(2.0,0.7,4.6),"rpm":6000.0,"sp":40.0,"r":0.43},
	{"n":"Грузовик","mass":4500.0,"f":12000.0,"sz":Vector3(2.4,0.9,6.5),"rpm":4500.0,"sp":35.0,"r":0.5}]
const COLS := [Color(0.75,0.05,0.05),Color(0.1,0.3,0.8),Color(0.85,0.85,0.85),Color(0.08,0.08,0.08),Color(0.9,0.65,0.1)]
const RATIOS := [3.6,2.3,1.6,1.2,0.95]
const BTN := [ # имя, подпись, x, y, w, h (доли экрана)
	["left","◀",0.03,0.66,0.12,0.28],["right","▶",0.17,0.66,0.12,0.28],
	["brake","ТОРМ",0.63,0.72,0.15,0.22],["gas","ГАЗ",0.80,0.62,0.17,0.32],["hand","РУЧ",0.63,0.58,0.15,0.11],
	["cam","Кам",0.45,0.02,0.07,0.1],["reset","Сброс",0.53,0.02,0.08,0.1],["repair","Ремонт",0.62,0.02,0.09,0.1],
	["wx","Погода",0.72,0.02,0.09,0.1],["car","Авто",0.82,0.02,0.07,0.1],["col","Цвет",0.90,0.02,0.07,0.1],
	["eng","Двиг",0.45,0.13,0.07,0.1],["at","АКПП",0.53,0.13,0.08,0.1],["up","П+",0.62,0.13,0.06,0.1],
	["dn","П-",0.69,0.13,0.06,0.1],["gfx","Граф",0.76,0.13,0.07,0.1],
	["hood","Капот",0.84,0.13,0.07,0.1],["trunk","Багаж",0.92,0.13,0.07,0.1],["rim","Диски",0.45,0.24,0.07,0.1],["sus","Подв",0.53,0.24,0.07,0.1],["pwr","Мощн",0.61,0.24,0.07,0.1]]
const KEYS := {"gas":[KEY_W,KEY_UP],"brake":[KEY_S,KEY_DOWN],"left":[KEY_A,KEY_LEFT],"right":[KEY_D,KEY_RIGHT],"hand":[KEY_SPACE]}
const ACTS := ["cam","reset","repair","wx","car","col","eng","at","up","dn","gfx","hood","trunk","rim","sus","pwr"]

var car: VehicleBody3D
var cfg := {}
var ci := 0
var coli := 0
var parts := []      # [MeshInstance3D, hp, kind]  kind: B кузов, b панель, g стекло, k бампер, l фара
var wheels := []
var lights := []
var debris := []
var cam: Camera3D
var cam_mode := 0
var touches := {}
var btns := {}
var held := {}
var was := {}
var hud: Label
var rpm := 900.0
var gear := 1
var temp := 20.0
var fuel := 100.0
var dmg := 0.0
var eng := true
var auto := true
var prev_v := Vector3.ZERO
var pend_t := 0.0
var cool := 0.0
var shake := 0.0
var wx := 0
var grip := 3.0
var q := 2
var sun: DirectionalLight3D
var env: Environment
var nz := FastNoiseLite.new()
var rp: CPUParticles3D
var pb: AudioStreamGeneratorPlayback
var ph := 0.0
var crash := 0.0
var gas_s := 0.0
var hud_t := 0.0
var touch_dev := false
const SUSK := [0.6, 0.8, 1.0, 1.3, 1.6]
const PWRK := [0.8, 1.0, 1.3, 1.6]
const RIMC := [Color(0.75, 0.75, 0.78), Color(0.9, 0.7, 0.1), Color(0.05, 0.05, 0.05), Color(0.8, 0.1, 0.1), Color(0.1, 0.4, 0.9)]
var hood_o := false
var trunk_o := false
var hood_a := 0.0
var trunk_a := 0.0
var rimi := 0
var susi := 2
var pwri := 1
var skid := 0.0
var menu: Label
var gbg := []
var gnd := []

func _ready() -> void:
	touch_dev = DisplayServer.is_touchscreen_available()
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		ci = clampi(int(cf.get_value("s", "car", 0)), 0, CARS.size() - 1)
		coli = clampi(int(cf.get_value("s", "col", 0)), 0, COLS.size() - 1)
		q = clampi(int(cf.get_value("s", "q", 2)), 0, 2)
	_world()
	_ui()
	_audio()
	cam = Camera3D.new()
	cam.far = 700.0
	add_child(cam)
	cam.make_current()
	_spawn(Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)))
	_apply_q()

func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("s", "car", ci)
	cf.set_value("s", "col", coli)
	cf.set_value("s", "q", q)
	cf.save("user://save.cfg")

func _apply_q() -> void:
	sun.shadow_enabled = q > 0
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_4X][q]

# ---------------- МИР ----------------
func _mat(c: Color, metal := 0.0, rough := 0.7, emis := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emis:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.0
	return m

func _h(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	return nz.get_noise_2d(x, z) * 35.0 * smoothstep(55.0, 140.0, d) * smoothstep(9.0, 35.0, absf(x))

func _box(p: Vector3, s: Vector3, c: Color, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	m.mesh = bm
	m.material_override = _mat(c)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	b.add_child(m)
	b.add_child(cs)
	b.position = p
	b.rotation_degrees = rot
	add_child(b)
	return b

func _world() -> void:
	nz.frequency = 0.012
	nz.seed = 7
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sk := Sky.new()
	sk.sky_material = ProceduralSkyMaterial.new()
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_light_color = Color(0.6, 0.65, 0.7)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# рельеф: плоская зона в центре и вдоль дороги, холмы дальше
	var N := 97
	var cell := 4.0
	var hs := PackedFloat32Array()
	hs.resize(N * N)
	for j in N:
		for i in N:
			hs[j * N + i] = _h((i - 48) * cell, (j - 48) * cell)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in N - 1:
		for i in N - 1:
			var a := Vector3((i - 48) * cell, hs[j * N + i], (j - 48) * cell)
			var b := Vector3((i - 47) * cell, hs[j * N + i + 1], (j - 48) * cell)
			var c := Vector3((i - 48) * cell, hs[(j + 1) * N + i], (j - 47) * cell)
			var d := Vector3((i - 47) * cell, hs[(j + 1) * N + i + 1], (j - 47) * cell)
			for v in [a, b, c, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	var tm := MeshInstance3D.new()
	tm.mesh = st.commit()
	var tmat := _mat(Color(0.28, 0.4, 0.2), 0.0, 0.95)
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.material_override = tmat
	add_child(tm)
	var tb := StaticBody3D.new()
	var tc := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = N
	hm.map_depth = N
	hm.map_data = hs
	tc.shape = hm
	tc.scale = Vector3(cell, 1, cell)
	tb.add_child(tc)
	add_child(tb)
	# дорога и полигон
	var road := Color(0.12, 0.12, 0.13)
	var conc := Color(0.6, 0.6, 0.6)
	_box(Vector3(0, 0.0, 0), Vector3(10, 0.1, 380), road)
	_box(Vector3(0, 0.0, 40), Vector3(120, 0.1, 10), road)
	_box(Vector3(-4, 1.0, -60), Vector3(8, 0.3, 16), conc, Vector3(14, 0, 0))
	_box(Vector3(4, 1.0, -85), Vector3(8, 0.3, 16), conc, Vector3(14, 0, 0))
	_box(Vector3(0, 2.0, -150), Vector3(14, 4, 1), conc)
	for i in 6:
		_box(Vector3(-3 + i * 1.2, 0.5, -110), Vector3(1, 1, 1), conc)
	for i in 8:
		_box(Vector3(-3.5 + i, 2.0, -125), Vector3(0.4, 4, 0.4), Color(0.7, 0.5, 0.1))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for s in [-1.0, 1.0]:
		for k in 8:
			var hh := r.randf_range(8.0, 26.0)
			_box(Vector3(s * (24.0 + r.randf() * 6.0), hh * 0.5, 10.0 + k * 20.0), Vector3(14, hh, 16), Color(0.45 + r.randf() * 0.3, 0.45, 0.5))
	for k in 90:
		var x := r.randf_range(-190.0, 190.0)
		var z := r.randf_range(-190.0, 190.0)
		if Vector2(x, z).length() < 45.0 or absf(x) < 14.0:
			continue
		var y := _h(x, z)
		_box(Vector3(x, y + 2.5, z), Vector3(0.6, 5, 0.6), Color(0.35, 0.22, 0.1))
		var cr := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 2.2
		sm.height = 4.4
		cr.mesh = sm
		cr.material_override = _mat(Color(0.1, 0.35, 0.1))
		cr.position = Vector3(x, y + 6.0, z)
		add_child(cr)
	rp = CPUParticles3D.new()
	rp.amount = 500
	rp.lifetime = 0.8
	rp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rp.emission_box_extents = Vector3(15, 0.1, 15)
	rp.direction = Vector3(0, -1, 0)
	rp.spread = 0.0
	rp.initial_velocity_min = 25.0
	rp.initial_velocity_max = 30.0
	rp.gravity = Vector3.ZERO
	var qm := BoxMesh.new()
	qm.size = Vector3(0.02, 0.5, 0.02)
	rp.mesh = qm
	rp.emitting = false
	add_child(rp)

# ---------------- МАШИНА ----------------
func _part(sz: Vector3, pos: Vector3, col: Color, hp: float, kind: String, sub := Vector3i(1, 1, 1), metal := 0.0, emis := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	bm.subdivide_width = sub.x
	bm.subdivide_height = sub.y
	bm.subdivide_depth = sub.z
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bm.get_mesh_arrays())
	var m := MeshInstance3D.new()
	m.mesh = am
	m.position = pos
	m.material_override = _mat(col, metal, 0.35 if metal > 0.0 else 0.7, emis)
	car.add_child(m)
	parts.append([m, hp, kind])
	return m

func _spawn(t: Transform3D) -> void:
	if car:
		car.queue_free()
	for d in debris:
		if is_instance_valid(d):
			d.queue_free()
	debris.clear()
	parts.clear()
	wheels.clear()
	lights.clear()
	cfg = CARS[ci]
	dmg = 0.0
	gear = 1
	temp = 20.0
	var sz: Vector3 = cfg.sz
	var L := sz.z
	var R: float = cfg.r
	car = VehicleBody3D.new()
	car.mass = cfg.mass
	car.contact_monitor = true
	car.max_contacts_reported = 6
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, -0.45, 0)
	add_child(car)
	car.global_transform = t
	car.body_entered.connect(func(_o): pend_t = 0.15)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	car.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(sz.x * 0.88, 0.5, L * 0.42)
	cs2.shape = bs2
	cs2.position = Vector3(0, sz.y * 0.5 + 0.25, L * 0.08)
	car.add_child(cs2)
	var body = COLS[coli]
	_part(sz, Vector3.ZERO, body, 100.0, "B", Vector3i(4, 2, 10), 0.6)
	_part(Vector3(sz.x * 0.88, 0.45, L * 0.42), Vector3(0, sz.y * 0.5 + 0.22, L * 0.08), Color(0.1, 0.15, 0.2, 0.55), 25.0, "g", Vector3i(2, 1, 3))
	_part(Vector3(sz.x * 0.88, 0.06, L * 0.42), Vector3(0, sz.y * 0.5 + 0.48, L * 0.08), body, 80.0, "b", Vector3i(3, 1, 5), 0.6)
	_part(Vector3(sz.x * 0.96, 0.06, L * 0.27), Vector3(0, sz.y * 0.5 + 0.03, -L * 0.33), body, 40.0, "b", Vector3i(4, 1, 4), 0.6)
	_part(Vector3(sz.x * 0.96, 0.06, L * 0.2), Vector3(0, sz.y * 0.5 + 0.03, L * 0.4), body, 40.0, "b", Vector3i(4, 1, 3), 0.6)
	_part(Vector3(sz.x + 0.05, 0.28, 0.25), Vector3(0, -sz.y * 0.5 + 0.15, -L * 0.5 - 0.08), Color(0.15, 0.15, 0.16), 40.0, "k", Vector3i(5, 1, 1))
	_part(Vector3(sz.x + 0.05, 0.28, 0.25), Vector3(0, -sz.y * 0.5 + 0.15, L * 0.5 + 0.08), Color(0.15, 0.15, 0.16), 40.0, "k", Vector3i(5, 1, 1))
	for s in [-1.0, 1.0]:
		_part(Vector3(0.35, 0.14, 0.08), Vector3(s * sz.x * 0.34, 0.05, -L * 0.5), Color(1, 0.95, 0.7), 10.0, "l", Vector3i(1, 1, 1), 0.0, true)
		_part(Vector3(0.35, 0.12, 0.08), Vector3(s * sz.x * 0.34, 0.05, L * 0.5), Color(1, 0.05, 0.05), 10.0, "l", Vector3i(1, 1, 1), 0.0, true)
		var sl := SpotLight3D.new()
		sl.position = Vector3(s * sz.x * 0.34, 0.05, -L * 0.5 - 0.2)
		sl.spot_range = 45.0
		sl.spot_angle = 35.0
		sl.light_energy = 0.0
		car.add_child(sl)
		lights.append(sl)
	for i in 4:
		var w := VehicleWheel3D.new()
		var fr := i < 2
		var sx := 1.0 if i % 2 == 0 else -1.0
		w.position = Vector3(sx * (sz.x * 0.5 - 0.05), -0.1, (-1.0 if fr else 1.0) * L * 0.32)
		w.use_as_steering = fr
		w.use_as_traction = not fr
		w.wheel_radius = R
		w.wheel_rest_length = 0.15
		w.suspension_travel = 0.25
		w.suspension_stiffness = cfg.sp
		w.suspension_max_force = cfg.mass * 6.0
		w.damping_compression = 0.8
		w.damping_relaxation = 0.9
		w.wheel_roll_influence = 0.4
		w.wheel_friction_slip = grip
		var tire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = R
		cm.bottom_radius = R
		cm.height = 0.28
		tire.mesh = cm
		tire.rotation_degrees = Vector3(0, 0, 90)
		tire.material_override = _mat(Color(0.05, 0.05, 0.05), 0.0, 0.9)
		var rim := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = R * 0.6
		rm.bottom_radius = R * 0.6
		rm.height = 0.3
		rim.mesh = rm
		rim.rotation_degrees = Vector3(0, 0, 90)
		rim.material_override = _mat(Color(0.75, 0.75, 0.78), 0.9, 0.3)
		w.add_child(tire)
		w.add_child(rim)
		car.add_child(w)
		wheels.append(w)
	prev_v = Vector3.ZERO
	_rims()
	_tune()
	_wx()

# ---------------- ПОВРЕЖДЕНИЯ ----------------
func _hit(p: Vector3, d: Vector3, e: float) -> void:
	dmg = minf(dmg + e * 0.15, 100.0)
	shake = minf(e * 0.02, 1.0)
	crash = minf(e / 25.0, 1.0)
	for pt in parts:
		var n: MeshInstance3D = pt[0]
		if not is_instance_valid(n) or n.get_parent() != car or not n.visible:
			continue
		var dist := n.position.distance_to(p)
		if dist > 2.6:
			continue
		var k := 1.0 - dist / 2.6
		pt[1] -= e * 0.6 * k
		if pt[2] != "l" and pt[2] != "g":
			_dent(n, p - n.position, d, minf(e * 0.003 * (0.5 + k), 0.45))
		if pt[1] <= 0.0:
			if pt[2] == "g":
				n.visible = false
			elif pt[2] != "B":
				_detach(n)

func _dent(n: MeshInstance3D, lp: Vector3, d: Vector3, amt: float) -> void:
	var am: ArrayMesh = n.mesh
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(am, 0) != OK:
		return
	var r := 1.3
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var dd := v.distance_to(lp)
		if dd < r:
			mdt.set_vertex(i, v + d * amt * (1.0 - dd / r) * (1.0 + randf() * 0.3))
	am.clear_surfaces()
	mdt.commit_to_surface(am)

func _detach(n: MeshInstance3D) -> void:
	var gt := n.global_transform
	var rb := RigidBody3D.new()
	rb.mass = 25.0
	add_child(rb)
	rb.global_transform = gt
	n.reparent(rb, false)
	n.transform = Transform3D.IDENTITY
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = n.mesh.get_aabb().size.max(Vector3(0.1, 0.1, 0.1))
	cs.shape = bs
	rb.add_child(cs)
	rb.add_collision_exception_with(car)
	rb.linear_velocity = car.linear_velocity + Vector3(randf_range(-2, 2), 3, randf_range(-2, 2))
	rb.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	debris.append(rb)
	if debris.size() > 25:
		var o = debris.pop_front()
		if is_instance_valid(o):
			o.queue_free()
	crash = maxf(crash, 0.5)

# ---------------- ВВОД И UI ----------------
func _ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Label.new()
	hud.position = Vector2(16, 8)
	hud.add_theme_font_size_override("font_size", 24)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	cl.add_child(hud)
	for b in BTN:
		var c := ColorRect.new()
		c.color = Color(1, 1, 1, 0.2)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = b[1]
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 22)
		c.add_child(l)
		cl.add_child(c)
		btns[b[0]] = c
	for g in 2:
		var bgc := ColorRect.new()
		bgc.color = Color(0, 0, 0, 0.45)
		bgc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(bgc)
		var nd := ColorRect.new()
		nd.color = Color(1, 0.2, 0.1)
		nd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(nd)
		gbg.append(bgc)
		gnd.append(nd)
	menu = Label.new()
	menu.text = "ROAD PHYSICS: EXTREME SIMULATOR\nРуль слева, газ и тормоз справа.\nКапот, багажник, диски, подвеска, мощность — кнопки сверху.\n\nКоснись экрана, чтобы начать"
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_theme_font_size_override("font_size", 38)
	menu.add_theme_color_override("font_outline_color", Color.BLACK)
	menu.add_theme_constant_override("outline_size", 10)
	cl.add_child(menu)

func _input(e: InputEvent) -> void:
	if menu and menu.visible and (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey) and e.is_pressed():
		menu.visible = false
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
		else:
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position
	elif not touch_dev:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				touches[-1] = e.position
			else:
				touches.erase(-1)
		elif e is InputEventMouseMotion and touches.has(-1):
			touches[-1] = e.position

func _in(n: String) -> float:
	if held.get(n, false):
		return 1.0
	if KEYS.has(n):
		for k in KEYS[n]:
			if Input.is_key_pressed(k):
				return 1.0
	return 0.0

func _act(n: String) -> void:
	match n:
		"cam": cam_mode = (cam_mode + 1) % 4
		"reset":
			car.global_transform = Transform3D(Basis(Vector3.UP, car.rotation.y), car.global_position + Vector3(0, 1.5, 0))
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
		"repair": _spawn(Transform3D(Basis(Vector3.UP, car.rotation.y), car.global_position + Vector3(0, 1.0, 0)))
		"wx":
			wx = (wx + 1) % 4
			_wx()
		"car":
			ci = (ci + 1) % CARS.size()
			_save()
			_spawn(Transform3D(Basis(Vector3.UP, car.rotation.y), car.global_position + Vector3(0, 1.0, 0)))
		"col":
			coli = (coli + 1) % COLS.size()
			_save()
			for pt in parts:
				if pt[2] == "b" or pt[2] == "B":
					pt[0].material_override.albedo_color = COLS[coli]
		"eng": eng = not eng
		"hood": hood_o = not hood_o
		"trunk": trunk_o = not trunk_o
		"rim":
			rimi = (rimi + 1) % RIMC.size()
			_rims()
		"sus":
			susi = (susi + 1) % SUSK.size()
			_tune()
		"pwr": pwri = (pwri + 1) % PWRK.size()
		"at":
			auto = not auto
			btns["at"].get_child(0).text = "АКПП" if auto else "МКПП"
		"up": gear = mini(gear + 1, 5)
		"dn": gear = maxi(gear - 1, 1)
		"gfx":
			q = (q + 1) % 3
			_save()
			_apply_q()

func _wx() -> void:  # 0 солнце, 1 дождь, 2 туман, 3 ночь
	sun.light_energy = [1.0, 0.4, 0.6, 0.03][wx]
	env.ambient_light_energy = [1.0, 0.6, 0.6, 0.15][wx]
	env.background_energy_multiplier = [1.0, 0.5, 0.7, 0.05][wx]
	env.fog_enabled = wx == 1 or wx == 2
	env.fog_density = [0.0, 0.008, 0.03, 0.0][wx]
	rp.emitting = wx == 1
	grip = [3.0, 1.8, 2.6, 3.0][wx]
	for l in lights:
		l.light_energy = 3.0 if wx == 3 else 0.0

func _rims() -> void:
	for w in wheels:
		w.get_child(1).material_override.albedo_color = RIMC[rimi]

func _tune() -> void:
	for w in wheels:
		w.suspension_stiffness = float(cfg.sp) * SUSK[susi]

func _hinge(i: int, a: float) -> void:
	if parts.size() <= i:
		return
	var n: MeshInstance3D = parts[i][0]
	if not is_instance_valid(n) or n.get_parent() != car:
		return
	var L: float = cfg.sz.z
	var sy: float = cfg.sz.y
	var base := Vector3(0, sy * 0.5 + 0.03, -L * 0.33 if i == 3 else L * 0.4)
	var hg := Vector3(0, base.y, base.z + (L * 0.135 if i == 3 else -L * 0.1))
	var b := Basis(Vector3.RIGHT, a)
	n.basis = b
	n.position = hg + b * (base - hg)

# ---------------- ЗВУК ----------------
func _audio() -> void:
	var ap := AudioStreamPlayer.new()
	var g := AudioStreamGenerator.new()
	g.mix_rate = 22050.0
	g.buffer_length = 0.1
	ap.stream = g
	add_child(ap)
	ap.play()
	pb = ap.get_stream_playback()

func _fill() -> void:
	if pb == null:
		return
	var f := rpm / 60.0 * 2.0
	for i in pb.get_frames_available():
		ph = fmod(ph + f / 22050.0, 1.0)
		var s := 0.0
		if eng:
			s = ((ph * 2.0 - 1.0) * 0.5 + sin(ph * TAU * 2.0) * 0.25) * 0.3 * (0.4 + gas_s * 0.6)
		s += (randf() * 2.0 - 1.0) * crash * 0.6
		s += (randf() * 2.0 - 1.0) * skid * 0.1
		crash *= 0.9997
		pb.push_frame(Vector2(s, s))

# ---------------- ФИЗИКА ----------------
func _physics_process(dt: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	cool -= dt
	var gas := _in("gas")
	var brk := _in("brake")
	var hand := _in("hand") > 0.0
	var st := _in("right") - _in("left")
	var fw := -car.global_transform.basis.z
	var v := car.linear_velocity.dot(fw)
	var sp := absf(v)
	car.steering = move_toward(car.steering, -st * 0.55 / (1.0 + sp * 0.04), dt * 2.5)
	var maxr: float = cfg.rpm
	var reverse := brk > 0.0 and gas == 0.0 and v < 1.0 and eng
	var ratio: float = (RATIOS[gear - 1] if not reverse else 3.6) * 3.4
	var wr := maxf(900.0, sp / float(cfg.r) * ratio * 9.549)
	rpm = clampf(lerpf(rpm, (wr + gas * 1500.0) if eng else 0.0, 0.15), 0.0, maxr)
	if auto and not reverse:
		if rpm > maxr * 0.85 and gear < 5:
			gear += 1
		elif rpm < maxr * 0.3 and gear > 1:
			gear -= 1
	var x := rpm / maxr
	var curve := clampf(1.0 - pow((x - 0.6) / 0.75, 2.0), 0.25, 1.0)
	var pf := clampf(1.0 - dmg / 150.0, 0.3, 1.0) * (0.5 if temp > 115.0 else 1.0)
	var force := 0.0
	var bk := 0.0
	if eng and fuel > 0.0 and x < 0.98:
		if reverse:
			force = -brk * float(cfg.f) * 0.3 * pf
		else:
			force = gas * float(cfg.f) * curve * ratio / 12.0 * pf * PWRK[pwri]
	if not reverse:
		bk = brk * float(cfg.mass) * 0.04
	if hand:
		bk = maxf(bk, float(cfg.mass) * 0.03)
	car.engine_force = force
	var lat := absf(car.linear_velocity.dot(car.global_transform.basis.x))
	skid = clampf((lat - 2.0) / 6.0, 0.0, 1.0) * clampf(sp / 8.0, 0.0, 1.0)
	if hand and sp > 5.0:
		skid = 1.0
	if brk > 0.0 and not reverse and sp > 10.0:
		skid = maxf(skid, 0.4)
	if gas > 0.9 and sp < 6.0 and eng:
		skid = maxf(skid, 0.3)
	car.brake = bk
	for w in wheels:
		w.wheel_friction_slip = grip * (0.4 if (hand and not w.use_as_steering) else 1.0)
	car.apply_central_force(-car.linear_velocity * car.linear_velocity.length() * 0.6)
	gas_s = lerpf(gas_s, gas, 0.1)
	if eng:
		fuel = maxf(0.0, fuel - gas * dt * 0.04)
	temp = lerpf(temp, (85.0 + x * 25.0 + dmg * 0.4) if eng else 20.0, dt * 0.03)
	# удары: дельта скорости + направление движения -> точка вмятины
	var dv := (prev_v - car.linear_velocity).length()
	if pend_t > 0.0:
		pend_t -= dt
		if dv > 2.5 and cool <= 0.0 and prev_v.length() > 0.5:
			var ld := car.global_transform.basis.inverse() * prev_v.normalized()
			var sz: Vector3 = cfg.sz
			var tt := 1.0 / maxf(0.01, maxf(absf(ld.x) / (sz.x * 0.5), maxf(absf(ld.y) / (sz.y * 0.5), absf(ld.z) / (sz.z * 0.5))))
			_hit(ld * tt, ld, dv * dv * float(cfg.mass) * 0.5 / 1000.0)
			cool = 0.4
			pend_t = 0.0
	prev_v = car.linear_velocity
	if car.global_position.y < -60.0:
		_act("reset")
		car.global_position = Vector3(0, 2, 0)

func _process(dt: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	var vs := get_viewport().get_visible_rect().size
	for b in BTN:
		var c: ColorRect = btns[b[0]]
		c.position = Vector2(b[2] * vs.x, b[3] * vs.y)
		c.size = Vector2(b[4] * vs.x, b[5] * vs.y)
		var rc := Rect2(c.position, c.size)
		var h := false
		for t in touches.values():
			if rc.has_point(t):
				h = true
		held[b[0]] = h
		c.color = Color(1, 1, 1, 0.45 if h else 0.2)
		if h and not was.get(b[0], false) and ACTS.has(b[0]):
			_act(b[0])
		was[b[0]] = h
	var t := car.global_transform
	var L: float = cfg.sz.z
	var fwd := -t.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	match cam_mode:
		0:
			var want := t.origin - fwd * (L + 3.0) + Vector3(0, 2.8, 0)
			cam.global_position = cam.global_position.lerp(want, minf(1.0, 5.0 * dt))
			cam.look_at(t.origin + Vector3(0, 1.0, 0))
		1:
			cam.global_transform = Transform3D(t.basis, t * Vector3(0, 0.95, -L * 0.1))
		2:
			cam.global_transform = Transform3D(t.basis, t * Vector3(0, 0.2, -L * 0.5 - 0.3))
		3:
			cam.global_position = t.origin + Vector3(0, 28, 0.01)
			cam.look_at(t.origin)
	shake = maxf(0.0, shake - dt * 2.0)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.4
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.4
	rp.global_position = cam.global_position + Vector3(0, 10, 0)
	_fill()
	hood_a = lerpf(hood_a, 1.1 if hood_o else 0.0, minf(1.0, 4.0 * dt))
	trunk_a = lerpf(trunk_a, -1.0 if trunk_o else 0.0, minf(1.0, 4.0 * dt))
	_hinge(3, hood_a)
	_hinge(4, trunk_a)
	var gr := minf(vs.y * 0.13, vs.x * 0.07)
	var ks := car.linear_velocity.length() * 3.6
	for g in 2:
		var ctr := Vector2(vs.x * (0.38 + g * 0.15), vs.y * 0.83)
		gbg[g].position = ctr - Vector2(gr, gr)
		gbg[g].size = Vector2(gr, gr) * 2.0
		var nd: ColorRect = gnd[g]
		nd.size = Vector2(5, gr * 0.9)
		nd.pivot_offset = Vector2(2.5, gr * 0.9)
		nd.position = ctr - nd.pivot_offset
		var frac := (ks / 260.0) if g == 0 else (rpm / float(cfg.rpm))
		nd.rotation = deg_to_rad(-135.0 + clampf(frac, 0.0, 1.0) * 270.0)
	hud_t -= dt
	if hud_t <= 0.0:
		hud_t = 0.1
		var gs := "R" if (car.engine_force < 0.0) else str(gear)
		hud.text = "%d км/ч   %d об/мин   Передача %s\nТемп. %d°   Топливо %d%%   Повреждения %d%%   %s %s\nПодвеска x%.1f   Мощность x%.1f" % [int(car.linear_velocity.length() * 3.6), int(rpm), gs, int(temp), int(fuel), int(dmg), cfg.n, "" if eng else "(двигатель выкл)", SUSK[susi], PWRK[pwri]]
