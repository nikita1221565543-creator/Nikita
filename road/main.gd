extends Node3D
# ROAD PHYSICS: EXTREME SIMULATOR v3 — один файл, всё строится кодом.
# Установка: Godot 4.2+ -> новый проект -> сцена с корнем Node3D -> прикрепить этот скрипт ->
# Project Settings: Display/Window/Handheld/Orientation = Landscape; Rendering/Renderer = Mobile.
# Сохранить сцену и сделать главной. Export -> Android.
# v3: ИСПРАВЛЕН ГАЗ. VehicleBody3D тянет вперёд к +Z, а перед нашей машины это -Z, поэтому знак силы инвертирован (DRIVE_SIGN).
# Новая карта: город 860x860 м (сетка 7x7 улиц), светофоры, 26 машин трафика, 480 пешеходов, полигон с трамплинами,
# холмы за городом, мини-карта. Анти-лаг: здания/деревья/люди/трафик — MultiMesh (десяток draw call вместо тысяч),
# рельеф строится одним массивом, трафик без физики (кинематика), пешеходы обновляются только рядом с игроком.

const DRIVE_SIGN := -1.0   # если вдруг поедет назад — поставь 1.0
const CARS := [
	{"n":"Седан","mass":1300.0,"f":4500.0,"sz":Vector3(1.8,0.5,4.4),"rpm":7000.0,"sp":55.0,"r":0.36,
	"cf":-0.14,"cr":0.27,"ch":0.48,"rk":1.1,"bx":0.5,"h0":-0.465,"h1":-0.195,"t0":0.30,"t1":0.50,"k":"s"},
	{"n":"Купе","mass":1100.0,"f":6000.0,"sz":Vector3(1.9,0.45,4.2),"rpm":8000.0,"sp":70.0,"r":0.36,
	"cf":-0.10,"cr":0.28,"ch":0.40,"rk":1.5,"bx":0.55,"h0":-0.47,"h1":-0.14,"t0":0.30,"t1":0.50,"k":"c"},
	{"n":"Джип","mass":2000.0,"f":6500.0,"sz":Vector3(2.0,0.7,4.6),"rpm":6000.0,"sp":40.0,"r":0.43,
	"cf":-0.20,"cr":0.34,"ch":0.62,"rk":0.45,"bx":0.3,"h0":-0.47,"h1":-0.22,"t0":0.36,"t1":0.50,"k":"j"},
	{"n":"Грузовик","mass":4500.0,"f":12000.0,"sz":Vector3(2.4,0.9,6.5),"rpm":4500.0,"sp":35.0,"r":0.5,
	"cf":-0.42,"cr":-0.12,"ch":0.85,"rk":0.3,"bx":0.18,"h0":-0.50,"h1":-0.43,"t0":-0.06,"t1":0.49,"k":"t"}]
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
const SUSK := [0.6, 0.8, 1.0, 1.3, 1.6]
const PWRK := [0.8, 1.0, 1.3, 1.6]
const RIMC := [Color(0.75, 0.75, 0.78), Color(0.9, 0.7, 0.1), Color(0.05, 0.05, 0.05), Color(0.8, 0.1, 0.1), Color(0.1, 0.4, 0.9)]
const TINTS := [Color(1.0, 0.96, 0.88), Color(0.95, 0.76, 0.66), Color(0.8, 0.85, 0.92), Color(0.86, 0.92, 0.82), Color(0.92, 0.86, 0.7)]
const TCOLS := [Color(0.9, 0.9, 0.9), Color(0.55, 0.57, 0.6), Color(0.08, 0.08, 0.09), Color(0.7, 0.08, 0.08), Color(0.1, 0.25, 0.65),
	Color(0.78, 0.8, 0.82), Color(0.95, 0.75, 0.1), Color(0.12, 0.4, 0.2), Color(0.75, 0.68, 0.5)]
const PEDC := [Color(0.8, 0.15, 0.15), Color(0.15, 0.3, 0.75), Color(0.9, 0.9, 0.9), Color(0.15, 0.15, 0.18), Color(0.85, 0.7, 0.15),
	Color(0.2, 0.55, 0.3), Color(0.55, 0.25, 0.6), Color(0.9, 0.5, 0.1), Color(0.5, 0.5, 0.55)]
const SIGC := [Color(1.0, 0.1, 0.05), Color(0.1, 1.0, 0.25), Color(1.0, 0.8, 0.1)]  # красный, зелёный, жёлтый
const TN := 129        # узлов рельефа по стороне
const TH := 64         # половина
const TC := 12.0       # размер ячейки рельефа, м
const CR := 450.0      # радиус плоского города, дальше холмы
const MAPR := 768.0    # половина карты
const NR := 7          # улиц в каждом направлении
const RD := [-360.0, -240.0, -120.0, 0.0, 120.0, 240.0, 360.0]  # координаты осей улиц
const PARK_I := 0      # квартал-полигон (без зданий): между улицами 0-1 по X и 5-6 по Z
const PARK_J := 5
const NT := 26         # машин трафика
const NPED := 480      # пешеходов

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
var rects := {}
var hud: Label
var rpm := 900.0
var gear := 1
var temp := 20.0
var fuel := 100.0
var dmg := 0.0
var eng := true
var auto := true
var rev := false
var prev_v := Vector3.ZERO
var pend_t := 0.0
var cool := 0.0
var shake := 0.0
var wx := 0
var grip := 3.0
var q := 1
var ascale := 1.0
var fps_t := 0.0
var fps_warm := 0
var last_vs := Vector2.ZERO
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
var mcache := {}
var fmats := []
var lampmat: StandardMaterial3D
var bodymat: StandardMaterial3D
var rimmat: StandardMaterial3D
var hood_n: MeshInstance3D
var trunk_n: MeshInstance3D
var hood_base := Vector3.ZERO
var hood_hg := Vector3.ZERO
var trunk_base := Vector3.ZERO
var trunk_hg := Vector3.ZERO
var cockpit := Vector3.ZERO
var hr := RandomNumberGenerator.new()
# город
var cap_x := []
var cap_c := []
var roof_x := []
var roof_c := []
# трафик
var trf := []
var trf_mm := []
var clock := 0.0
var tick := 0
var sig_key := -1
var sig_mm: MultiMesh
var tmat_body: StandardMaterial3D
var tmat_glass: StandardMaterial3D
var tmat_wheel: StandardMaterial3D
var thead: StandardMaterial3D
var ttail: StandardMaterial3D
# пешеходы
var ped_mm: MultiMesh
var ped_node: MultiMeshInstance3D
var ped_A := PackedVector2Array()
var ped_D := PackedVector2Array()
var ped_L := PackedFloat32Array()
var ped_u := PackedFloat32Array()
var ped_s := PackedFloat32Array()
var ped_ph := PackedFloat32Array()
var ped_st := PackedInt32Array()
var ped_t := PackedFloat32Array()
var ped_p := PackedVector3Array()
var ped_v := PackedVector3Array()
var ped_acc := 0.0
# мини-карта
var mapc: Control
var map_t := 0.0

func _ready() -> void:
	Engine.max_physics_steps_per_frame = 3
	touch_dev = DisplayServer.is_touchscreen_available()
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		ci = clampi(int(cf.get_value("s", "car", 0)), 0, CARS.size() - 1)
		coli = clampi(int(cf.get_value("s", "col", 0)), 0, COLS.size() - 1)
		q = clampi(int(cf.get_value("s", "q2", 1)), 0, 2)
	hr.seed = 21
	_world()
	_ui()
	_audio()
	cam = Camera3D.new()
	cam.far = 700.0
	add_child(cam)
	cam.make_current()
	_spawn(Transform3D(Basis.IDENTITY, Vector3(2.5, 1.2, 60)))
	_apply_q()

func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("s", "car", ci)
	cf.set_value("s", "col", coli)
	cf.set_value("s", "q2", q)
	cf.save("user://save.cfg")

# Качество: 0 низкое (0.6x, без теней, без людей), 1 среднее (0.8x), 2 высокое (1.0x). MSAA выключен всегда — он главный убийца FPS на телефоне.
func _apply_q() -> void:
	var vp := get_viewport()
	var base: float = [0.6, 0.8, 1.0][q]
	vp.scaling_3d_scale = clampf(base * ascale, 0.4, 1.0)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	sun.shadow_enabled = q > 0 and ascale > 0.6
	if ped_node != null:
		ped_node.visible = q > 0

# ---------------- МАТЕРИАЛЫ / ХЕЛПЕРЫ ----------------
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

func _cmat(c: Color, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var key := "%s_%.1f_%.1f" % [c.to_html(true), metal, rough]
	if not mcache.has(key):
		mcache[key] = _mat(c, metal, rough)
	return mcache[key]

func _mi(m: Mesh, mat: Material, pos: Vector3, parent: Node, shadow := true) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = pos
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

# Рельеф: плоский город внутри CR, за ним холмы (всегда >= 0, чтобы не уходить под землю)
func _h(x: float, z: float) -> float:
	var m := maxf(absf(x), absf(z))
	var up := smoothstep(CR, CR + 220.0, m)
	var edge := 1.0 - smoothstep(MAPR - 90.0, MAPR, m)
	return (nz.get_noise_2d(x, z) * 0.5 + 0.5) * 60.0 * up * edge

func _box(p: Vector3, s: Vector3, c: Color, rot := Vector3.ZERO, mat: Material = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	_mi(bm, mat if mat != null else _cmat(c), Vector3.ZERO, b)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	b.add_child(cs)
	b.position = p
	b.rotation_degrees = rot
	add_child(b)
	return b

func _col(body: StaticBody3D, sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)

# MultiMesh: тысячи копий одного меша за один draw call
func _mm(mesh: Mesh, mat: Material, xf: Array, cols: Array = [], shadow := false) -> MultiMeshInstance3D:
	if xf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var use_c := not cols.is_empty()
	if use_c:
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if use_c:
			mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-900, -10, -900), Vector3(1800, 140, 1800))
	add_child(mmi)
	return mmi

# box с явными нормалями и цветом вершин (для сборки низкополигональных моделей)
func _sbox(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var hs := s * 0.5
	st.set_color(col)
	for a in 3:
		var n := Vector3.RIGHT
		var u := Vector3.UP
		var v := Vector3.BACK
		if a == 1:
			n = Vector3.UP
			u = Vector3.BACK
			v = Vector3.RIGHT
		elif a == 2:
			n = Vector3.BACK
			u = Vector3.RIGHT
			v = Vector3.UP
		for sg in [-1.0, 1.0]:
			var nn: Vector3 = n * sg
			st.set_normal(nn)
			var base := c + nn * hs.dot(n)
			var hu := hs.dot(u)
			var hv := hs.dot(v)
			var p0 := base - u * hu - v * hv
			var p1 := base + u * hu - v * hv
			var p2 := base + u * hu + v * hv
			var p3 := base - u * hu + v * hv
			_tri(st, p0, p1, p2, nn)
			_tri(st, p0, p2, p3, nn)

# ---------------- МИР ----------------
func _facades() -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 11
	var ia := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var ie := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	ia.fill(Color(0.93, 0.93, 0.93))
	ie.fill(Color(0, 0, 0))
	for cy in 4:
		for cx in 4:
			var ox := cx * 32
			var oy := cy * 32
			ia.fill_rect(Rect2i(ox, oy + 28, 32, 4), Color(0.74, 0.74, 0.74))
			ia.fill_rect(Rect2i(ox + 6, oy + 5, 20, 22), Color(0.5, 0.5, 0.52))
			ia.fill_rect(Rect2i(ox + 8, oy + 7, 16, 18), Color(0.16, 0.24, 0.33))
			if rg.randf() < 0.45:
				ie.fill_rect(Rect2i(ox + 8, oy + 7, 16, 18), Color(1.0, 0.78, 0.4))
	ia.generate_mipmaps()
	ie.generate_mipmaps()
	var ta := ImageTexture.create_from_image(ia)
	var te := ImageTexture.create_from_image(ie)
	for tint in TINTS:
		var m := StandardMaterial3D.new()
		m.albedo_texture = ta
		m.albedo_color = tint
		m.roughness = 0.85
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true   # текстура по мировым координатам -> окна не растягиваются при масштабе MultiMesh
		m.uv1_scale = Vector3(1.0 / 16.0, 1.0 / 16.0, 1.0 / 16.0)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.emission_enabled = true
		m.emission_texture = te
		m.emission_energy_multiplier = 0.0
		fmats.append(m)
	lampmat = _mat(Color(1.0, 0.85, 0.55), 0.0, 0.5, true)
	lampmat.emission_energy_multiplier = 0.0

func _road_mat() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.13, 0.13, 0.14))
	img.fill_rect(Rect2i(2, 0, 2, 64), Color(0.8, 0.8, 0.8))
	img.fill_rect(Rect2i(60, 0, 2, 64), Color(0.8, 0.8, 0.8))
	img.fill_rect(Rect2i(31, 0, 2, 28), Color(0.92, 0.8, 0.2))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.1, 0.1, 0.1)
	m.uv1_offset = Vector3(0.5, 0.5, 0.5)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _tcol(y: float) -> Color:
	return Color(0.27, 0.4, 0.2).lerp(Color(0.5, 0.47, 0.42), clampf(y / 30.0, 0.0, 1.0))

func _world() -> void:
	nz.frequency = 0.007
	nz.seed = 7
	_facades()
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sk := Sky.new()
	sk.sky_material = ProceduralSkyMaterial.new()
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_terrain()
	# бесконечная земля за краем рельефа
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	_mi(pm, _cmat(Color(0.27, 0.4, 0.2), 0.0, 0.95), Vector3(0, -0.08, 0), self, false)
	_roads()
	_city()
	_park()
	_trees()
	_lamps()
	_signals()
	rp = CPUParticles3D.new()
	rp.amount = 300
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
	var rmt := _mat(Color(0.8, 0.85, 1.0))
	rmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rp.material_override = rmt
	rp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rp.emitting = false
	add_child(rp)
	_traffic()
	_peds()

# Рельеф одним проходом по массивам (быстро грузится на телефоне)
func _terrain() -> void:
	var hs := PackedFloat32Array()
	hs.resize(TN * TN)
	for j in TN:
		for i in TN:
			hs[j * TN + i] = _h((i - TH) * TC, (j - TH) * TC)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	vs.resize(TN * TN)
	ns.resize(TN * TN)
	cs.resize(TN * TN)
	for j in TN:
		for i in TN:
			var k := j * TN + i
			var hy := hs[k]
			vs[k] = Vector3((i - TH) * TC, hy, (j - TH) * TC)
			var hl := hs[j * TN + maxi(i - 1, 0)]
			var hr2 := hs[j * TN + mini(i + 1, TN - 1)]
			var hu := hs[maxi(j - 1, 0) * TN + i]
			var hd := hs[mini(j + 1, TN - 1) * TN + i]
			ns[k] = Vector3(hl - hr2, 2.0 * TC, hu - hd).normalized()
			cs[k] = _tcol(hy)
	var idx := PackedInt32Array()
	idx.resize((TN - 1) * (TN - 1) * 6)
	var n := 0
	for j in TN - 1:
		for i in TN - 1:
			var a := j * TN + i
			var b := a + 1
			var c := a + TN
			var d := c + 1
			idx[n] = a
			idx[n + 1] = b
			idx[n + 2] = c
			idx[n + 3] = b
			idx[n + 4] = d
			idx[n + 5] = c
			n += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var tm := MeshInstance3D.new()
	tm.mesh = am
	var tmat := _mat(Color(1, 1, 1), 0.0, 0.95)
	tmat.vertex_color_use_as_albedo = true
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.material_override = tmat
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tm)
	var tb := StaticBody3D.new()
	var tc := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = TN
	hm.map_depth = TN
	hm.map_data = hs
	tc.shape = hm
	tc.scale = Vector3(TC, 1, TC)
	tb.add_child(tc)
	add_child(tb)

# дороги: 7 улиц по Z и 7 по X, перекрёстки и зебры — один draw call на всё
func _roads() -> void:
	var rmat := _road_mat()
	for i in NR:
		var c: float = RD[i]
		_box(Vector3(c, 0.0, 0.0), Vector3(10, 0.1, 820), Color.BLACK, Vector3.ZERO, rmat)
		_box(Vector3(0.0, 0.01, c), Vector3(10, 0.1, 820), Color.BLACK, Vector3(0, 90, 0), rmat)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var px := []
	var cw := []
	for i in NR:
		for j in NR:
			var xc: float = RD[i]
			var zc: float = RD[j]
			px.append(Transform3D(Basis().scaled(Vector3(10.0, 0.04, 10.0)), Vector3(xc, 0.06, zc)))
			for sd in [-1.0, 1.0]:
				for k in 5:
					var lat := (k - 2) * 1.8
					cw.append(Transform3D(Basis().scaled(Vector3(0.7, 0.03, 2.4)), Vector3(xc + lat, 0.066, zc + sd * 7.0)))
					cw.append(Transform3D(Basis().scaled(Vector3(2.4, 0.03, 0.7)), Vector3(xc + sd * 7.0, 0.066, zc + lat)))
	_mm(bm, _cmat(Color(0.13, 0.13, 0.14), 0.0, 0.9), px)
	_mm(bm, _cmat(Color(0.85, 0.85, 0.85), 0.0, 0.9), cw)

func _bld(body: StaticBody3D, walls: Array, x: float, z: float, w: float, h: float, d: float, ti: int) -> void:
	var arr: Array = walls[ti]
	arr.append(Transform3D(Basis().scaled(Vector3(w, h, d)), Vector3(x, h * 0.5, z)))
	_col(body, Vector3(w, h, d), Vector3(x, h * 0.5, z))

func _cap(x: float, z: float, w: float, h: float, d: float, tall: bool) -> void:
	cap_x.append(Transform3D(Basis().scaled(Vector3(w + 0.8, 0.9, d + 0.8)), Vector3(x, h + 0.45, z)))
	cap_c.append(Color(0.22, 0.22, 0.24))
	cap_x.append(Transform3D(Basis().scaled(Vector3(w * 0.3, 3.0, d * 0.3)), Vector3(x + w * 0.15, h + 2.4, z - d * 0.1)))
	cap_c.append(Color(0.5, 0.5, 0.52))
	if tall:
		cap_x.append(Transform3D(Basis().scaled(Vector3(0.4, 12.0, 0.4)), Vector3(x - w * 0.2, h + 6.9, z + d * 0.1)))
		cap_c.append(Color(0.75, 0.1, 0.1))

# кварталы: центр — небоскрёбы, середина — многоэтажки, окраины — дома. Всё через MultiMesh по 5 оттенкам фасадов.
func _city() -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 31
	var slabs := []
	var walls := []
	for t in fmats.size():
		walls.append([])
	var body := StaticBody3D.new()
	add_child(body)
	var rcols := [Color(0.55, 0.22, 0.15), Color(0.2, 0.2, 0.23), Color(0.35, 0.25, 0.18)]
	for bi in NR - 1:
		for bj in NR - 1:
			if bi == PARK_I and bj == PARK_J:
				continue
			var bx: float = (float(RD[bi]) + float(RD[bi + 1])) * 0.5
			var bz: float = (float(RD[bj]) + float(RD[bj + 1])) * 0.5
			slabs.append(Transform3D(Basis().scaled(Vector3(110.0, 0.15, 110.0)), Vector3(bx, 0.075, bz)))
			_col(body, Vector3(110.0, 0.15, 110.0), Vector3(bx, 0.075, bz))
			var ring := maxf(absf(bx), absf(bz))
			for lx in 2:
				for lz in 2:
					var cx := bx + (lx - 0.5) * 50.0
					var cz := bz + (lz - 0.5) * 50.0
					if ring < 100.0:
						var w := rg.randf_range(26.0, 38.0)
						var d := rg.randf_range(26.0, 38.0)
						var h := rg.randf_range(40.0, 100.0)
						_bld(body, walls, cx, cz, w, h, d, rg.randi() % fmats.size())
						_cap(cx, cz, w, h, d, true)
					elif ring < 250.0:
						var w2 := rg.randf_range(24.0, 36.0)
						var d2 := rg.randf_range(24.0, 36.0)
						var h2 := rg.randf_range(14.0, 36.0)
						_bld(body, walls, cx, cz, w2, h2, d2, rg.randi() % fmats.size())
						_cap(cx, cz, w2, h2, d2, false)
					else:
						for sx in [-13.0, 13.0]:
							var w3 := rg.randf_range(9.0, 11.5)
							var d3 := rg.randf_range(10.5, 13.0)
							var wh := rg.randf_range(3.6, 5.0)
							var hx: float = cx + sx + rg.randf_range(-2.0, 2.0)
							var hz := cz + rg.randf_range(-8.0, 8.0)
							_bld(body, walls, hx, hz, w3, wh, d3, rg.randi() % fmats.size())
							var rh := w3 * 0.34
							roof_x.append(Transform3D(Basis().scaled(Vector3(w3 + 0.8, rh, d3 + 0.8)), Vector3(hx, wh + rh * 0.5, hz)))
							roof_c.append(rcols[rg.randi() % 3])
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	for t in fmats.size():
		_mm(bm, fmats[t], walls[t], [], true)
	var cmatv := _mat(Color(1, 1, 1), 0.0, 0.9)
	cmatv.vertex_color_use_as_albedo = true
	_mm(bm, cmatv, cap_x, cap_c, true)
	var pr := PrismMesh.new()
	pr.size = Vector3.ONE
	_mm(pr, cmatv, roof_x, roof_c, true)
	_mm(bm, _cmat(Color(0.55, 0.55, 0.57), 0.0, 0.95), slabs, [], false)

# полигон: свободный квартал с трамплинами, стеной и препятствиями
func _park() -> void:
	var px: float = (float(RD[PARK_I]) + float(RD[PARK_I + 1])) * 0.5
	var pz: float = (float(RD[PARK_J]) + float(RD[PARK_J + 1])) * 0.5
	var conc := Color(0.6, 0.6, 0.6)
	_box(Vector3(px, 0.0, pz), Vector3(100, 0.1, 100), Color(0.42, 0.42, 0.45))
	_box(Vector3(px - 4, 1.0, pz + 35), Vector3(8, 0.3, 16), conc, Vector3(14, 0, 0))
	_box(Vector3(px + 4, 1.0, pz + 10), Vector3(8, 0.3, 16), conc, Vector3(14, 0, 0))
	_box(Vector3(px, 2.0, pz - 48), Vector3(14, 4, 1), conc)
	for i in 6:
		_box(Vector3(px - 3 + i * 1.2, 0.55, pz - 15), Vector3(1, 1, 1), conc)
	for i in 8:
		_box(Vector3(px - 3.5 + i, 2.0, pz - 30), Vector3(0.4, 4, 0.4), Color(0.7, 0.5, 0.1))

func _trees() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var tp := []
	# уличные деревья: по одному на сегмент с каждой стороны
	for ri in NR:
		var c: float = RD[ri]
		for k in NR - 1:
			var m: float = (float(RD[k]) + float(RD[k + 1])) * 0.5 + r.randf_range(-6.0, 6.0)
			for sd in [-1.0, 1.0]:
				tp.append(Vector3(c + sd * 6.8, 0.15, m))
				tp.append(Vector3(m, 0.15, c + sd * 6.8))
	# деревья за городом
	var added := 0
	var tries := 0
	while added < 320 and tries < 3000:
		tries += 1
		var x := r.randf_range(-750.0, 750.0)
		var z := r.randf_range(-750.0, 750.0)
		if absf(x) < 430.0 and absf(z) < 430.0:
			continue
		tp.append(Vector3(x, _h(x, z), z))
		added += 1
	var trunk_x := []
	var cone_x := []
	var ball_x := []
	var tbody := StaticBody3D.new()
	var tshape := CylinderShape3D.new()
	tshape.radius = 0.35
	tshape.height = 4.0
	for i in tp.size():
		var p: Vector3 = tp[i]
		var s := r.randf_range(0.8, 1.4)
		var bs := Basis().scaled(Vector3(s, s, s))
		trunk_x.append(Transform3D(bs, p + Vector3(0, 2.0 * s, 0)))
		if i % 2 == 0:
			cone_x.append(Transform3D(bs, p + Vector3(0, 4.2 * s, 0)))
		else:
			ball_x.append(Transform3D(bs, p + Vector3(0, 5.0 * s, 0)))
		var cs := CollisionShape3D.new()
		cs.shape = tshape
		cs.position = p + Vector3(0, 2.0, 0)
		tbody.add_child(cs)
	add_child(tbody)
	var trm := CylinderMesh.new()
	trm.top_radius = 0.22
	trm.bottom_radius = 0.3
	trm.height = 4.0
	trm.radial_segments = 6
	trm.rings = 1
	var cn := CylinderMesh.new()
	cn.top_radius = 0.0
	cn.bottom_radius = 2.2
	cn.height = 6.0
	cn.radial_segments = 8
	cn.rings = 1
	var sp := SphereMesh.new()
	sp.radius = 2.2
	sp.height = 4.4
	sp.radial_segments = 8
	sp.rings = 5
	_mm(trm, _cmat(Color(0.35, 0.22, 0.1)), trunk_x)
	_mm(cn, _cmat(Color(0.08, 0.28, 0.12)), cone_x)
	_mm(sp, _cmat(Color(0.18, 0.4, 0.14)), ball_x)

func _lamps() -> void:
	var post_x := []
	var head_x := []
	for ri in NR:
		var c: float = RD[ri]
		for k in NR - 1:
			var a: float = RD[k]
			for off in [30.0, 90.0]:
				var m: float = a + off
				for sd in [-1.0, 1.0]:
					post_x.append(Transform3D(Basis.IDENTITY, Vector3(c + sd * 6.0, 3.15, m)))
					head_x.append(Transform3D(Basis.IDENTITY, Vector3(c + sd * 5.0, 6.15, m)))
					post_x.append(Transform3D(Basis.IDENTITY, Vector3(m, 3.15, c + sd * 6.0)))
					head_x.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(m, 6.15, c + sd * 5.0)))
	var pm := BoxMesh.new()
	pm.size = Vector3(0.14, 6.0, 0.14)
	var hm := BoxMesh.new()
	hm.size = Vector3(2.0, 0.14, 0.4)
	_mm(pm, _cmat(Color(0.2, 0.2, 0.22)), post_x)
	_mm(hm, lampmat, head_x)

# светофоры: столбы + цветные «лампы», цвет меняется по фазе (_sig)
func _signals() -> void:
	var pole_x := []
	var lamp_x := []
	var cols := []
	for i in NR:
		for j in NR:
			var xc: float = RD[i]
			var zc: float = RD[j]
			for corner in [Vector2(1, 1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1)]:
				var cp: Vector2 = corner
				pole_x.append(Transform3D(Basis.IDENTITY, Vector3(xc + cp.x * 6.5, 2.4, zc + cp.y * 6.5)))
				lamp_x.append(Transform3D(Basis.IDENTITY, Vector3(xc + cp.x * 6.5, 4.9, zc + cp.y * 6.5)))
				cols.append(SIGC[0])
	var pm := BoxMesh.new()
	pm.size = Vector3(0.15, 4.5, 0.15)
	var lm := BoxMesh.new()
	lm.size = Vector3(0.5, 0.5, 0.5)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	_mm(pm, _cmat(Color(0.2, 0.2, 0.22)), pole_x)
	var mmi := _mm(lm, smat, lamp_x, cols)
	sig_mm = mmi.multimesh

# фазы светофора, цикл 26 с. ax: 1 — движение по Z, 0 — по X. Возврат: 0 красный, 1 зелёный, 2 жёлтый
func _sig(ax: int) -> int:
	var t := fposmod(clock, 26.0)
	var u := t - (0.0 if ax == 1 else 13.0)
	if u >= 0.0 and u < 10.0:
		return 2 if u > 8.4 else 1
	return 0

func _sig_vis() -> void:
	if sig_mm == null:
		return
	var sz := _sig(1)
	var sx := _sig(0)
	var key := sz * 3 + sx
	if key == sig_key:
		return
	sig_key = key
	var cz: Color = SIGC[sz]
	var cx: Color = SIGC[sx]
	for n in NR * NR * 4:
		sig_mm.set_instance_color(n, cz if (n % 4) < 2 else cx)

# ---------------- ТРАФИК (кинематика, без физики машин) ----------------
func _rof(h: Vector2) -> Vector2:  # вектор «вправо» относительно направления движения (в плоскости XZ)
	return Vector2(-h.y, h.x)

func _tr_target(c: Dictionary) -> Vector2:  # центр ближайшего впереди перекрёстка
	var ri: int = c.ri
	var cj: int = c.ci
	if int(c.ax) == 0:
		return Vector2(float(RD[cj]), float(RD[ri]))
	return Vector2(float(RD[ri]), float(RD[cj]))

func _tmats() -> void:
	tmat_body = _mat(Color(1, 1, 1), 0.5, 0.4)
	tmat_body.vertex_color_use_as_albedo = true
	tmat_glass = _mat(Color(0.06, 0.09, 0.12), 0.4, 0.15)
	tmat_wheel = _mat(Color(0.05, 0.05, 0.05), 0.0, 0.9)
	thead = _mat(Color(1, 0.95, 0.75), 0.0, 0.7, true)
	ttail = _mat(Color(1, 0.05, 0.05), 0.0, 0.7, true)

# модель машины трафика: 5 поверхностей (кузов с цветом на экземпляр, стекло, колёса, фары, стопы)
func _tmesh(kind: int) -> ArrayMesh:
	var L := 4.4 if kind == 0 else 5.2
	var w := 1.8 if kind == 0 else 2.0
	var hh := 0.25 if kind == 0 else 0.7
	var R := 0.36 if kind == 0 else 0.45
	var yc := 0.62 if kind == 0 else 1.1
	var hw := w * 0.5
	var am := ArrayMesh.new()
	var hull := [
		[-L * 0.5, hw * 0.80, -hh + 0.06, hh - 0.05],
		[-L * 0.46, hw * 0.95, -hh, hh - 0.03],
		[-L * 0.30, hw, -hh, hh],
		[L * 0.30, hw, -hh, hh],
		[L * 0.47, hw * 0.96, -hh, hh - 0.02],
		[L * 0.5, hw * 0.82, -hh + 0.06, hh - 0.06]]
	var hm := _loft(hull, 0.14, 1)
	var st := SurfaceTool.new()
	st.create_from(hm, 0)
	st.deindex()
	var gl: Array = []
	if kind == 0:
		var ch := 0.48
		var cw := hw * 0.9
		var cc := ch * 0.5
		var z0 := L * -0.14
		var z1 := L * 0.27
		var fz := z0 + ch * 1.1
		var rz := maxf(z1 - ch * 1.1 * 0.8, fz + 0.3)
		var csecs := [
			[z0, cw, hh - 0.03, hh + 0.05],
			[fz, cw, hh - 0.03, hh + ch],
			[rz, cw, hh - 0.03, hh + ch],
			[z1, cw, hh - 0.03, hh + 0.05]]
		gl = _loft(csecs, cc, 1).surface_get_arrays(0)
		_sbox(st, Vector3(0, hh + ch + 0.02, (fz + rz) * 0.5), Vector3(2.0 * (cw - cc) + 0.02, 0.05, rz - fz), Color(1, 1, 1))
	st.commit(am)
	am.surface_set_material(0, tmat_body)
	if kind == 0:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gl)
	else:
		var gs := SurfaceTool.new()
		gs.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sbox(gs, Vector3(0, hh * 0.3, -L * 0.5 + 0.03), Vector3(w * 0.7, hh * 0.6, 0.06), Color(1, 1, 1))
		_sbox(gs, Vector3(0, hh * 0.35, -0.2), Vector3(w + 0.03, hh * 0.55, L * 0.5), Color(1, 1, 1))
		gs.commit(am)
	am.surface_set_material(1, tmat_glass)
	var cm := CylinderMesh.new()
	cm.top_radius = R
	cm.bottom_radius = R
	cm.height = 0.26
	cm.radial_segments = 10
	cm.rings = 1
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			ws.append_from(cm, 0, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(sx * (hw - 0.02), R - yc, sz * L * 0.32)))
	ws.commit(am)
	am.surface_set_material(2, tmat_wheel)
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ts := SurfaceTool.new()
	ts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		_sbox(hs, Vector3(sx * hw * 0.68, hh * 0.25, -L * 0.5), Vector3(0.34, 0.13, 0.08), Color(1, 1, 1))
		_sbox(ts, Vector3(sx * hw * 0.68, hh * 0.25, L * 0.5), Vector3(0.34, 0.12, 0.08), Color(1, 1, 1))
	hs.commit(am)
	am.surface_set_material(3, thead)
	ts.commit(am)
	am.surface_set_material(4, ttail)
	return am

func _traffic() -> void:
	_tmats()
	var counts := [0, 0]
	var spawn_p := Vector2(2.5, 60.0)
	for i in NT:
		var kind := 1 if i % 4 == 3 else 0
		var c := {}
		var ok := false
		for tries in 20:
			var ri := hr.randi() % NR
			var ax := hr.randi() % 2
			var dr := 1 if hr.randi() % 2 == 0 else -1
			var cj := (hr.randi() % (NR - 1)) + (1 if dr == 1 else 0)
			var h := Vector2(float(dr), 0.0) if ax == 0 else Vector2(0.0, float(dr))
			c = {"kind": kind, "ax": ax, "dr": dr, "ri": ri, "ci": cj, "h": h, "hd": h, "p": Vector2.ZERO,
				"v": 0.0, "vmax": hr.randf_range(9.0, 15.0) * (0.85 if kind == 1 else 1.0), "turn": 0, "mode": 0, "run": false,
				"hold": 0.0, "lv": 99.0, "prog": 0.0, "y": 0.62 if kind == 0 else 1.1, "mi": 0, "body": null}
			var tc := _tr_target(c)
			var p := tc - h * hr.randf_range(26.0, 100.0) + _rof(h) * 2.5
			c.p = p
			ok = p.distance_to(spawn_p) > 40.0
			if ok:
				for o in trf:
					var op: Vector2 = o.p
					if op.distance_to(p) < 14.0:
						ok = false
						break
			if ok:
				break
		if not ok:
			continue
		c.mi = counts[kind]
		counts[kind] += 1
		c.v = float(c.vmax) * 0.7
		_tr_choose(c)
		trf.append(c)
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _tmesh(k)
		mm.instance_count = int(counts[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-900, -10, -900), Vector3(1800, 60, 1800))
		add_child(mmi)
		trf_mm.append(mm)
	for i in trf.size():
		var c: Dictionary = trf[i]
		var kind: int = c.kind
		var mm: MultiMesh = trf_mm[kind]
		mm.set_instance_color(int(c.mi), TCOLS[hr.randi() % TCOLS.size()])
		var b := AnimatableBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.8, 1.05, 4.4) if kind == 0 else Vector3(2.0, 1.6, 5.2)
		cs.shape = sh
		cs.position = Vector3(0, 0.08, 0) if kind == 0 else Vector3(0, 0.05, 0)
		b.add_child(cs)
		b.set_meta("ti", i)
		add_child(b)
		c.body = b
		_tr_apply(c)

# выбор манёвра на следующем перекрёстке: прямо 60%, вправо 30%, влево 10% (если такая дорога есть)
func _tr_choose(c: Dictionary) -> void:
	var h: Vector2 = c.h
	var ri: int = c.ri
	var cj: int = c.ci
	var dr: int = c.dr
	var rv := _rof(h)
	var rdr := int(signf(rv.x + rv.y))
	var opts := []
	if cj + dr >= 0 and cj + dr < NR:
		opts.append([0, 6.0])
	if ri + rdr >= 0 and ri + rdr < NR:
		opts.append([1, 3.0])
	if ri - rdr >= 0 and ri - rdr < NR:
		opts.append([2, 1.0])
	var tot := 0.0
	for o in opts:
		tot += float(o[1])
	var pk := hr.randf() * tot
	var turn := int(opts[opts.size() - 1][0])
	for o in opts:
		pk -= float(o[1])
		if pk <= 0.0:
			turn = int(o[0])
			break
	c.turn = turn
	if turn == 0:
		return
	var h2: Vector2 = rv if turn == 1 else -rv
	var tc := _tr_target(c)
	var xx := tc + _rof(h) * 2.5 + _rof(h2) * 2.5
	var rr := 4.0 if turn == 1 else 7.0
	var s0 := xx - h * rr
	var kc := s0 + h2 * rr
	var a0 := (s0 - kc).angle()
	var tg := Vector2(-sin(a0), cos(a0))
	c.h2 = h2
	c.S = s0
	c.K = kc
	c.E = xx + h2 * rr
	c.rr = rr
	c.ph0 = a0
	c.sgn = 1.0 if tg.dot(h) > 0.0 else -1.0
	c.prog = 0.0

# ближайшая машина/игрок впереди в моей полосе -> допустимая скорость
func _tr_lead(i: int, p: Vector2, hd: Vector2, pcar: Vector2, have: bool) -> float:
	var rh := _rof(hd)
	var best := 99.0
	for j in trf.size():
		if j == i:
			continue
		var o: Dictionary = trf[j]
		var op: Vector2 = o.p
		var rel := op - p
		var fwd := rel.dot(hd)
		if fwd > 0.5 and fwd < 45.0 and absf(rel.dot(rh)) < 2.4:
			best = minf(best, sqrt(10.0 * maxf(0.0, fwd - 7.1)))
	if have:
		var rel2 := pcar - p
		var f2 := rel2.dot(hd)
		if f2 > 0.5 and f2 < 45.0 and absf(rel2.dot(rh)) < 2.8:
			best = minf(best, sqrt(10.0 * maxf(0.0, f2 - 7.6)))
	return best

func _tr_apply(c: Dictionary) -> void:
	var p: Vector2 = c.p
	var hd: Vector2 = c.hd
	var xf := Transform3D(Basis(Vector3.UP, atan2(-hd.x, -hd.y)), Vector3(p.x, float(c.y), p.y))
	var b: AnimatableBody3D = c.body
	b.global_transform = xf
	var mm: MultiMesh = trf_mm[int(c.kind)]
	mm.set_instance_transform(int(c.mi), xf)

func _tr_step(dt: float) -> void:
	clock += dt
	tick += 1
	_sig_vis()
	var have := car != null and is_instance_valid(car)
	var pcar := Vector2.ZERO
	if have:
		pcar = Vector2(car.global_position.x, car.global_position.z)
	for i in trf.size():
		var c: Dictionary = trf[i]
		var hold: float = c.hold
		if hold > 0.0:
			c.hold = hold - dt
			c.v = 0.0
			continue
		var p: Vector2 = c.p
		var h: Vector2 = c.h
		var v: float = c.v
		var mode: int = c.mode
		var turn: int = c.turn
		var tc := _tr_target(c)
		var d := (tc - p).dot(h)
		var vt: float = c.vmax
		if mode == 0:
			if d > 7.0 and not bool(c.run) and _sig(int(c.ax)) != 1:
				var stopd := d - 10.5
				if stopd >= v * v / 12.0 - 1.0:
					vt = minf(vt, sqrt(12.0 * maxf(0.0, stopd)))
				else:
					c.run = true
			if turn != 0 and d < 35.0:
				vt = minf(vt, 7.0)
		else:
			vt = minf(vt, 6.5)
		if (tick + i) % 4 == 0:
			c.lv = _tr_lead(i, p, c.hd, pcar, have)
		vt = minf(vt, float(c.lv))
		v = move_toward(v, vt, (3.5 if vt > v else 9.0) * dt)
		c.v = v
		if mode == 0:
			p += h * v * dt
			c.p = p
			if turn == 0:
				if (tc - p).dot(h) <= 0.0:
					c.ci = int(c.ci) + int(c.dr)
					c.run = false
					_tr_choose(c)
			else:
				var s0: Vector2 = c.S
				var ov := (p - s0).dot(h)
				if ov >= 0.0:
					c.mode = 1
					c.prog = ov
		else:
			var prog := float(c.prog) + v * dt
			var rr: float = c.rr
			if prog >= rr * PI * 0.5:
				var h2: Vector2 = c.h2
				var oldri: int = c.ri
				var oldci: int = c.ci
				var ndr := int(signf(h2.x + h2.y))
				c.ax = 1 - int(c.ax)
				c.dr = ndr
				c.h = h2
				c.hd = h2
				c.ri = oldci
				c.ci = oldri + ndr
				c.mode = 0
				c.run = false
				c.p = c.E
				_tr_choose(c)
			else:
				var ang := float(c.ph0) + float(c.sgn) * prog / rr
				var kc: Vector2 = c.K
				c.p = kc + Vector2(cos(ang), sin(ang)) * rr
				c.hd = Vector2(-sin(ang), cos(ang)) * float(c.sgn)
				c.prog = prog
		_tr_apply(c)

func _on_hit(o: Node) -> void:
	pend_t = 0.15
	if o.has_meta("ti"):
		var c: Dictionary = trf[int(o.get_meta("ti"))]
		c.hold = 4.0
		c.v = 0.0

# ---------------- ПЕШЕХОДЫ ----------------
# Каждый ходит туда-сюда по своему отрезку тротуара между перекрёстками (улицы не пересекает).
# Обновляются только те, кто ближе 140 м к игроку, остальные «заморожены» — почти бесплатно.
func _peds() -> void:
	var pmat := _mat(Color(1, 1, 1), 0.0, 0.9)
	pmat.vertex_color_use_as_albedo = true
	var skin := _mat(Color(0.86, 0.68, 0.54), 0.0, 0.9)
	var wh := Color(1, 1, 1)
	var dk := Color(0.3, 0.3, 0.33)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sbox(st, Vector3(-0.11, 0.4, 0.0), Vector3(0.2, 0.8, 0.22), dk)
	_sbox(st, Vector3(0.11, 0.4, 0.0), Vector3(0.2, 0.8, 0.22), dk)
	_sbox(st, Vector3(0.0, 1.12, 0.0), Vector3(0.5, 0.64, 0.28), wh)
	_sbox(st, Vector3(-0.31, 1.1, 0.0), Vector3(0.11, 0.6, 0.13), wh)
	_sbox(st, Vector3(0.31, 1.1, 0.0), Vector3(0.11, 0.6, 0.13), wh)
	var pm := ArrayMesh.new()
	st.commit(pm)
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sbox(hs, Vector3(0.0, 1.6, 0.0), Vector3(0.22, 0.24, 0.22), wh)
	hs.commit(pm)
	pm.surface_set_material(0, pmat)
	pm.surface_set_material(1, skin)
	ped_mm = MultiMesh.new()
	ped_mm.transform_format = MultiMesh.TRANSFORM_3D
	ped_mm.use_colors = true
	ped_mm.mesh = pm
	ped_mm.instance_count = NPED
	ped_node = MultiMeshInstance3D.new()
	ped_node.multimesh = ped_mm
	ped_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ped_node.custom_aabb = AABB(Vector3(-900, -10, -900), Vector3(1800, 20, 1800))
	add_child(ped_node)
	ped_A.resize(NPED)
	ped_D.resize(NPED)
	ped_L.resize(NPED)
	ped_u.resize(NPED)
	ped_s.resize(NPED)
	ped_ph.resize(NPED)
	ped_st.resize(NPED)
	ped_t.resize(NPED)
	ped_p.resize(NPED)
	ped_v.resize(NPED)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in NPED:
		var ax := r.randi() % 2
		var ri := r.randi() % NR
		var k := r.randi() % (NR - 1)
		var sd := 1.0 if r.randi() % 2 == 0 else -1.0
		if ri == 0:
			sd = 1.0
		elif ri == NR - 1:
			sd = -1.0
		var c: float = RD[ri]
		var a0: float = float(RD[k]) + 10.0
		var ln: float = float(RD[k + 1]) - float(RD[k]) - 20.0
		var lat := c + sd * r.randf_range(7.8, 10.5)
		ped_A[i] = Vector2(lat, a0) if ax == 1 else Vector2(a0, lat)
		ped_D[i] = Vector2(0.0, 1.0) if ax == 1 else Vector2(1.0, 0.0)
		ped_L[i] = ln
		ped_u[i] = r.randf() * ln
		ped_s[i] = r.randf_range(0.9, 1.7) * (1.0 if r.randi() % 2 == 0 else -1.0)
		ped_ph[i] = r.randf() * TAU
		ped_st[i] = 0
		ped_mm.set_instance_color(i, PEDC[r.randi() % PEDC.size()])
		_ped_set(i)

func _ped_set(i: int) -> void:
	var a: Vector2 = ped_A[i]
	var d: Vector2 = ped_D[i]
	var p2 := a + d * float(ped_u[i])
	var dirv := d * signf(ped_s[i])
	var f: float = ped_ph[i]
	var bs := Basis(Vector3.UP, atan2(-dirv.x, -dirv.y)) * Basis(Vector3(0, 0, 1), sin(f) * 0.05)
	ped_mm.set_instance_transform(i, Transform3D(bs, Vector3(p2.x, 0.15 + absf(sin(f)) * 0.05, p2.y)))

func _ped_tick(dt: float) -> void:
	var cp := car.global_position
	var cv := car.linear_velocity
	var spd := cv.length()
	for i in NPED:
		var st: int = ped_st[i]
		if st == 0:
			var a: Vector2 = ped_A[i]
			var d: Vector2 = ped_D[i]
			var u: float = ped_u[i]
			var dx := a.x + d.x * u - cp.x
			var dz := a.y + d.y * u - cp.z
			var d2 := dx * dx + dz * dz
			if d2 > 19600.0:
				continue
			var ln: float = ped_L[i]
			var sp: float = ped_s[i]
			u += sp * dt
			if u < 0.0 or u > ln:
				sp = -sp
				u = clampf(u, 0.0, ln)
				ped_s[i] = sp
			ped_u[i] = u
			ped_ph[i] += dt * 7.0
			if spd > 3.0 and d2 < 6.0:
				var q3 := a + d * u
				ped_st[i] = 1
				ped_t[i] = 0.0
				ped_p[i] = Vector3(q3.x, 0.9, q3.y)
				ped_v[i] = cv * 0.9 + Vector3(randf_range(-1.5, 1.5), 3.0 + spd * 0.1, randf_range(-1.5, 1.5))
				crash = maxf(crash, 0.2)
				continue
			_ped_set(i)
		elif st == 1:
			var t: float = ped_t[i] + dt
			ped_t[i] = t
			var vv: Vector3 = ped_v[i]
			var pp: Vector3 = ped_p[i]
			vv.y -= 9.8 * dt
			pp += vv * dt
			if pp.y <= 0.2 and vv.y < 0.0:
				pp.y = 0.25
				ped_st[i] = 2
				ped_t[i] = 0.0
				ped_ph[i] = randf() * TAU
				var fyaw: float = ped_ph[i]
				ped_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, fyaw) * Basis(Vector3.RIGHT, PI * 0.5), pp))
			else:
				ped_mm.set_instance_transform(i, Transform3D(Basis(Vector3(1.0, 0.0, 0.3).normalized(), t * 9.0), pp))
			ped_v[i] = vv
			ped_p[i] = pp
		else:
			var t2: float = ped_t[i] + dt
			ped_t[i] = t2
			if t2 > 6.0:
				ped_st[i] = 0
				_ped_set(i)

# ---------------- МАШИНА ----------------
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, o: Vector3) -> void:
	if (a - c).cross(a - b).dot(o) < 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)

# Лофт: секции [z, полуширина, низ y, верх y] -> скруглённый (8-гранный) профиль вдоль Z. sub — подразбиение для вмятин.
func _loft(secs: Array, cham: float, sub: int) -> ArrayMesh:
	var ks := []
	for k in secs.size() - 1:
		var a: Array = secs[k]
		var b: Array = secs[k + 1]
		for s in sub:
			var f := float(s) / float(sub)
			ks.append([lerpf(float(a[0]), float(b[0]), f), lerpf(float(a[1]), float(b[1]), f), lerpf(float(a[2]), float(b[2]), f), lerpf(float(a[3]), float(b[3]), f)])
	ks.append(secs[secs.size() - 1])
	var rings := []
	for s in ks:
		var z: float = s[0]
		var w: float = s[1]
		var yb: float = s[2]
		var yt: float = s[3]
		var cc := minf(cham, minf(w, (yt - yb) * 0.5) * 0.9)
		rings.append([Vector3(-w + cc, yb, z), Vector3(w - cc, yb, z), Vector3(w, yb + cc, z), Vector3(w, yt - cc, z),
			Vector3(w - cc, yt, z), Vector3(-w + cc, yt, z), Vector3(-w, yt - cc, z), Vector3(-w, yb + cc, z)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rings.size() - 1:
		var r0: Array = rings[k]
		var r1: Array = rings[k + 1]
		var cy := (float(ks[k][2]) + float(ks[k][3]) + float(ks[k + 1][2]) + float(ks[k + 1][3])) * 0.25
		for j in 8:
			var j2 := (j + 1) % 8
			var pa: Vector3 = r0[j]
			var pb2: Vector3 = r0[j2]
			var pc: Vector3 = r1[j]
			var pd: Vector3 = r1[j2]
			var o := Vector3((pa.x + pb2.x + pc.x + pd.x) * 0.25, (pa.y + pb2.y + pc.y + pd.y) * 0.25 - cy, 0.0)
			_tri(st, pa, pb2, pc, o)
			_tri(st, pb2, pd, pc, o)
	var f0: Array = rings[0]
	var fc := Vector3(0, (float(ks[0][2]) + float(ks[0][3])) * 0.5, float(ks[0][0]))
	for j in 8:
		_tri(st, fc, f0[j], f0[(j + 1) % 8], Vector3(0, 0, -1))
	var l0: Array = rings[rings.size() - 1]
	var lc := Vector3(0, (float(ks[ks.size() - 1][2]) + float(ks[ks.size() - 1][3])) * 0.5, float(ks[ks.size() - 1][0]))
	for j in 8:
		_tri(st, lc, l0[j], l0[(j + 1) % 8], Vector3(0, 0, 1))
	st.generate_normals()
	st.index()
	return st.commit()

func _pm(am: ArrayMesh, pos: Vector3, mat: Material, hp: float, kind: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = am
	m.position = pos
	m.material_override = mat
	if kind == "g" or kind == "l":
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(m)
	parts.append([m, hp, kind])
	return m

func _part(sz: Vector3, pos: Vector3, mat: Material, hp: float, kind: String, sub := Vector3i(1, 1, 1)) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	bm.subdivide_width = sub.x
	bm.subdivide_height = sub.y
	bm.subdivide_depth = sub.z
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bm.get_mesh_arrays())
	return _pm(am, pos, mat, hp, kind)

func _dbox(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	_mi(bm, mat, pos, car, false)

func _wheel_mesh(R: float) -> ArrayMesh:
	var am := ArrayMesh.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R
	cm.bottom_radius = R
	cm.height = 0.28
	cm.radial_segments = 14
	cm.rings = 1
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cm.get_mesh_arrays())
	am.surface_set_material(0, _cmat(Color(0.05, 0.05, 0.05), 0.0, 0.9))
	var rm := CylinderMesh.new()
	rm.top_radius = R * 0.64
	rm.bottom_radius = R * 0.64
	rm.height = 0.30
	rm.radial_segments = 14
	rm.rings = 1
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rm.get_mesh_arrays())
	am.surface_set_material(1, rimmat)
	var dm := CylinderMesh.new()
	dm.top_radius = R * 0.4
	dm.bottom_radius = R * 0.4
	dm.height = 0.315
	dm.radial_segments = 10
	dm.rings = 1
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dm.get_mesh_arrays())
	am.surface_set_material(2, _cmat(Color(0.1, 0.1, 0.11), 0.4, 0.5))
	return am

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
	hood_o = false
	trunk_o = false
	hood_a = 0.0
	trunk_a = 0.0
	var sz: Vector3 = cfg.sz
	var L := sz.z
	var hw := sz.x * 0.5
	var hh := sz.y * 0.5
	var R: float = cfg.r
	var ch: float = cfg.ch
	var cf: float = cfg.cf
	var cr: float = cfg.cr
	car = VehicleBody3D.new()
	car.mass = cfg.mass
	car.contact_monitor = true
	car.max_contacts_reported = 6
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, -0.45, 0)
	add_child(car)
	car.global_transform = t
	car.body_entered.connect(_on_hit)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	car.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(sz.x * 0.88, ch, L * (cr - cf))
	cs2.shape = bs2
	cs2.position = Vector3(0, hh + ch * 0.5, L * (cr + cf) * 0.5)
	car.add_child(cs2)
	# материалы
	bodymat = _mat(COLS[coli], 0.6, 0.35)
	rimmat = _mat(RIMC[rimi], 0.9, 0.3)
	var dark := _cmat(Color(0.13, 0.13, 0.14), 0.0, 0.8)
	var glass := _mat(Color(0.1, 0.15, 0.2, 0.55), 0.3, 0.1)
	# кузов (нижняя часть) — лофт с заострённым носом и кормой
	var hull := [
		[-L * 0.5, hw * 0.80, -hh + 0.06, hh - 0.05],
		[-L * 0.46, hw * 0.95, -hh, hh - 0.03],
		[-L * 0.30, hw, -hh, hh],
		[L * 0.30, hw, -hh, hh],
		[L * 0.47, hw * 0.96, -hh, hh - 0.02],
		[L * 0.5, hw * 0.82, -hh + 0.06, hh - 0.06]]
	_pm(_loft(hull, 0.14, 3), Vector3.ZERO, bodymat, 100.0, "B")
	# салон: стеклянная «теплица» с наклонным лобовым и скруглённой крышей
	var cw := hw * 0.9
	var cc := ch * float(cfg.bx)
	var z0 := L * cf
	var z1 := L * cr
	var fz := z0 + ch * float(cfg.rk)
	var rz := maxf(z1 - ch * float(cfg.rk) * 0.8, fz + 0.3)
	var csecs := [
		[z0, cw, hh - 0.03, hh + 0.05],
		[fz, cw, hh - 0.03, hh + ch],
		[rz, cw, hh - 0.03, hh + ch],
		[z1, cw, hh - 0.03, hh + 0.05]]
	_pm(_loft(csecs, cc, 2), Vector3.ZERO, glass, 25.0, "g")
	_part(Vector3(2.0 * (cw - cc) + 0.02, 0.05, rz - fz), Vector3(0, hh + ch + 0.02, (fz + rz) * 0.5), bodymat, 80.0, "b", Vector3i(3, 1, 4))
	# капот и багажник (открываются)
	var hl := (float(cfg.h1) - float(cfg.h0)) * L
	var hz := (float(cfg.h1) + float(cfg.h0)) * 0.5 * L
	hood_base = Vector3(0, hh + 0.035, hz)
	hood_hg = Vector3(0, hh + 0.035, float(cfg.h1) * L)
	hood_n = _part(Vector3(sz.x * 0.92, 0.06, hl), hood_base, bodymat, 40.0, "b", Vector3i(4, 1, 4))
	var tl := (float(cfg.t1) - float(cfg.t0)) * L
	var tz := (float(cfg.t1) + float(cfg.t0)) * 0.5 * L
	trunk_base = Vector3(0, hh + 0.035, tz)
	trunk_hg = Vector3(0, hh + 0.035, float(cfg.t0) * L)
	trunk_n = _part(Vector3(sz.x * 0.92, 0.06, tl), trunk_base, bodymat, 40.0, "b", Vector3i(4, 1, 3))
	# бамперы
	_part(Vector3(sz.x * 0.98, 0.28, 0.25), Vector3(0, -hh + 0.15, -L * 0.5 - 0.06), dark, 40.0, "k", Vector3i(5, 1, 1))
	_part(Vector3(sz.x * 0.98, 0.28, 0.25), Vector3(0, -hh + 0.15, L * 0.5 + 0.06), dark, 40.0, "k", Vector3i(5, 1, 1))
	# фары и стопы + свет
	var headm := _mat(Color(1, 0.95, 0.7), 0.0, 0.7, true)
	var tailm := _mat(Color(1, 0.05, 0.05), 0.0, 0.7, true)
	for s in [-1.0, 1.0]:
		_part(Vector3(0.34, 0.13, 0.08), Vector3(s * hw * 0.68, hh * 0.25, -L * 0.5), headm, 10.0, "l")
		_part(Vector3(0.34, 0.12, 0.08), Vector3(s * hw * 0.68, hh * 0.25, L * 0.5), tailm, 10.0, "l")
		var sl := SpotLight3D.new()
		sl.position = Vector3(s * hw * 0.68, hh * 0.25, -L * 0.5 - 0.2)
		sl.spot_range = 45.0
		sl.spot_angle = 35.0
		sl.light_energy = 3.0
		sl.visible = false
		car.add_child(sl)
		lights.append(sl)
	# детали (не ломаются): решётка, зеркала, номер
	_dbox(Vector3(sz.x * 0.42, 0.1, 0.05), Vector3(0, hh * 0.1, -L * 0.5 - 0.01), dark)
	_dbox(Vector3(0.4, 0.12, 0.03), Vector3(0, -hh + 0.2, L * 0.5 + 0.2), _cmat(Color(0.9, 0.9, 0.85)))
	for s in [-1.0, 1.0]:
		_dbox(Vector3(0.2, 0.12, 0.08), Vector3(s * (hw + 0.07), hh + ch * 0.25, z0 + 0.3), bodymat)
	match String(cfg.k):
		"c":  # спойлер
			_dbox(Vector3(sz.x * 0.82, 0.05, 0.34), Vector3(0, hh + 0.4, L * 0.46), dark)
			for s in [-1.0, 1.0]:
				_dbox(Vector3(0.05, 0.3, 0.12), Vector3(s * sz.x * 0.3, hh + 0.2, L * 0.46), dark)
		"j":  # багажник на крыше и кенгурятник
			_dbox(Vector3(sz.x * 0.7, 0.05, (rz - fz) * 0.9), Vector3(0, hh + ch + 0.12, (fz + rz) * 0.5), dark)
			for s in [-1.0, 1.0]:
				_dbox(Vector3(0.04, 0.1, (rz - fz) * 0.9), Vector3(s * sz.x * 0.35, hh + ch + 0.06, (fz + rz) * 0.5), dark)
			_dbox(Vector3(sz.x * 0.8, 0.1, 0.08), Vector3(0, -hh + 0.5, -L * 0.5 - 0.22), dark)
		"t":  # борта кузова и выхлопные трубы
			for s in [-1.0, 1.0]:
				_dbox(Vector3(0.08, 0.45, (float(cfg.t1) - float(cfg.t0)) * L), Vector3(s * (hw - 0.04), hh + 0.25, tz), dark)
				var ex := CylinderMesh.new()
				ex.top_radius = 0.07
				ex.bottom_radius = 0.07
				ex.height = 1.4
				ex.radial_segments = 6
				ex.rings = 1
				_mi(ex, _cmat(Color(0.6, 0.6, 0.62), 0.8, 0.3), Vector3(s * (hw - 0.15), hh + ch * 0.7, z1 + 0.15), car, false)
			_dbox(Vector3(sz.x * 0.96, 0.45, 0.08), Vector3(0, hh + 0.25, L * 0.5 - 0.04), dark)
	# колёса: один общий меш на 4 колеса (шина + диск + «чашка»)
	var wm := _wheel_mesh(R)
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
		tire.mesh = wm
		tire.rotation_degrees = Vector3(0, 0, 90)
		tire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(tire)
		car.add_child(w)
		wheels.append(w)
	cockpit = Vector3(0, hh + ch * 0.6, L * (cf + (cr - cf) * 0.35))
	prev_v = Vector3.ZERO
	_tune()
	_wx()

# ---------------- ПОВРЕЖДЕНИЯ ----------------
func _hit(p: Vector3, d: Vector3, e: float) -> void:
	dmg = minf(dmg + e * 0.15, 100.0)
	shake = minf(e * 0.02, 1.0)
	crash = minf(e / 25.0, 1.0)
	var nd := 0
	for pt in parts:
		var n: MeshInstance3D = pt[0]
		if not is_instance_valid(n) or n.get_parent() != car or not n.visible:
			continue
		var bb := n.mesh.get_aabb()
		var lp := n.transform.affine_inverse() * p
		var dist := lp.distance_to(lp.clamp(bb.position, bb.end))
		if dist > 2.0:
			continue
		var k := 1.0 - dist / 2.0
		pt[1] -= e * 0.6 * k
		if pt[2] != "l" and pt[2] != "g" and nd < 4:
			nd += 1
			_dent(n, lp, d, minf(e * 0.003 * (0.5 + k), 0.45))
		if pt[1] <= 0.0:
			if pt[2] == "g":
				n.visible = false
			elif pt[2] != "B":
				_detach(n)

func _dent(n: MeshInstance3D, lp: Vector3, d: Vector3, amt: float) -> void:
	var am: ArrayMesh = n.mesh
	var mdt := MeshDataTool.new()
	if am.get_surface_count() == 0 or mdt.create_from_surface(am, 0) != OK:
		return
	var r := 1.3
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var dd := v.distance_to(lp)
		if dd < r:
			var hsh := 1.0 + 0.3 * sin(v.x * 12.9 + v.y * 78.2 + v.z * 37.7)
			mdt.set_vertex(i, v - d * amt * (1.0 - dd / r) * hsh)
	var nn := PackedVector3Array()
	nn.resize(mdt.get_vertex_count())
	for f in mdt.get_face_count():
		var ia := mdt.get_face_vertex(f, 0)
		var ib := mdt.get_face_vertex(f, 1)
		var ic := mdt.get_face_vertex(f, 2)
		var pa := mdt.get_vertex(ia)
		var pb2 := mdt.get_vertex(ib)
		var pc := mdt.get_vertex(ic)
		var fnr := (pa - pc).cross(pa - pb2)
		nn[ia] += fnr
		nn[ib] += fnr
		nn[ic] += fnr
	for i in nn.size():
		mdt.set_vertex_normal(i, nn[i].normalized())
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
	if debris.size() > 14:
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
	mapc = Control.new()
	mapc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mapc.draw.connect(_draw_map)
	cl.add_child(mapc)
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
	menu.text = "ROAD PHYSICS: EXTREME SIMULATOR\nРуль слева, газ и тормоз справа.\nКапот, багажник, диски, подвеска, мощность — кнопки сверху.\nГород, светофоры, трафик и люди. Полигон с трамплинами — юго-запад (см. мини-карту).\n\nКоснись экрана, чтобы начать"
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_theme_font_size_override("font_size", 34)
	menu.add_theme_color_override("font_outline_color", Color.BLACK)
	menu.add_theme_constant_override("outline_size", 10)
	cl.add_child(menu)

func _draw_map() -> void:
	var s := mapc.size.x
	var k := s / 880.0
	var o := Vector2(s, s) * 0.5
	mapc.draw_rect(Rect2(Vector2.ZERO, mapc.size), Color(0, 0, 0, 0.5))
	mapc.draw_rect(Rect2(o + Vector2(-350.0, 250.0) * k, Vector2(100.0, 100.0) * k), Color(0.3, 0.55, 0.3, 0.7))
	for i in NR:
		var cc := float(RD[i]) * k
		mapc.draw_line(Vector2(o.x + cc, 0.0), Vector2(o.x + cc, s), Color(0.75, 0.75, 0.75, 0.8), 1.5)
		mapc.draw_line(Vector2(0.0, o.y + cc), Vector2(s, o.y + cc), Color(0.75, 0.75, 0.75, 0.8), 1.5)
	for t in trf:
		var tp: Vector2 = t.p
		mapc.draw_circle(o + tp * k, 1.8, Color(1.0, 0.85, 0.2))
	if car != null and is_instance_valid(car):
		var pp := car.global_position
		var f3 := -car.global_transform.basis.z
		var fv := Vector2(f3.x, f3.z).normalized()
		var q2 := (o + Vector2(pp.x, pp.z) * k).clamp(Vector2(5, 5), Vector2(s - 5.0, s - 5.0))
		mapc.draw_colored_polygon(PackedVector2Array([q2 + fv * 8.0, q2 + fv.rotated(2.5) * 6.0, q2 + fv.rotated(-2.5) * 6.0]), Color(1.0, 0.2, 0.2))

# раскладка считается только при смене размера экрана, а не каждый кадр
func _layout(vs: Vector2) -> void:
	for b in BTN:
		var c: ColorRect = btns[b[0]]
		c.position = Vector2(b[2] * vs.x, b[3] * vs.y)
		c.size = Vector2(b[4] * vs.x, b[5] * vs.y)
		rects[b[0]] = Rect2(c.position, c.size)
	var gr := minf(vs.y * 0.13, vs.x * 0.07)
	for g in 2:
		var ctr := Vector2(vs.x * (0.38 + g * 0.15), vs.y * 0.83)
		gbg[g].position = ctr - Vector2(gr, gr)
		gbg[g].size = Vector2(gr, gr) * 2.0
		var nd: ColorRect = gnd[g]
		nd.size = Vector2(5, gr * 0.9)
		nd.pivot_offset = Vector2(2.5, gr * 0.9)
		nd.position = ctr - nd.pivot_offset
	var ms := minf(vs.y * 0.27, vs.x * 0.17)
	mapc.position = Vector2(14.0, maxf(104.0, vs.y * 0.115))
	mapc.size = Vector2(ms, ms)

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
			bodymat.albedo_color = COLS[coli]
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
			ascale = 1.0
			fps_warm = 0
			_save()
			_apply_q()

func _wx() -> void:  # 0 солнце, 1 дождь, 2 туман, 3 ночь
	sun.light_energy = [1.0, 0.4, 0.6, 0.03][wx]
	env.ambient_light_energy = [1.0, 0.6, 0.6, 0.15][wx]
	env.background_energy_multiplier = [1.0, 0.5, 0.7, 0.05][wx]
	env.fog_enabled = true
	env.fog_density = [0.0012, 0.008, 0.03, 0.0015][wx]
	env.fog_light_color = [Color(0.7, 0.78, 0.88), Color(0.5, 0.55, 0.6), Color(0.75, 0.78, 0.8), Color(0.02, 0.03, 0.06)][wx]
	rp.emitting = wx == 1
	grip = [3.0, 1.8, 2.6, 3.0][wx]
	for l in lights:
		l.visible = wx == 3
	var em: float = [0.0, 0.5, 0.3, 1.6][wx]
	for m in fmats:
		m.emission_energy_multiplier = em
	lampmat.emission_energy_multiplier = 0.0 if wx == 0 else 4.0
	thead.emission_energy_multiplier = 4.0 if wx == 3 else 0.5
	ttail.emission_energy_multiplier = 3.0 if wx == 3 else 0.8

func _rims() -> void:
	rimmat.albedo_color = RIMC[rimi]

func _tune() -> void:
	for w in wheels:
		w.suspension_stiffness = float(cfg.sp) * SUSK[susi]

func _hinge(n: MeshInstance3D, base: Vector3, hg: Vector3, a: float) -> void:
	if not is_instance_valid(n) or n.get_parent() != car:
		return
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
	var cnt := mini(pb.get_frames_available(), 1500)
	for i in cnt:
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
	_tr_step(dt)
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
	rev = reverse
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
			force = -DRIVE_SIGN * brk * float(cfg.f) * 0.3 * pf
		else:
			force = DRIVE_SIGN * gas * float(cfg.f) * curve * ratio / 12.0 * pf * PWRK[pwri]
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
		car.global_position = Vector3(2.5, 2, 60)

func _process(dt: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	var vs := get_viewport().get_visible_rect().size
	if vs != last_vs:
		last_vs = vs
		_layout(vs)
	for b in BTN:
		var nm: String = b[0]
		var rc: Rect2 = rects[nm]
		var h := false
		for t in touches.values():
			if rc.has_point(t):
				h = true
		held[nm] = h
		if h != was.get(nm, false):
			btns[nm].color = Color(1, 1, 1, 0.45 if h else 0.2)
			if h and ACTS.has(nm):
				_act(nm)
			was[nm] = h
	# авто-понижение разрешения, если FPS просел
	fps_t += dt
	if fps_t >= 2.0:
		fps_t = 0.0
		fps_warm += 1
		if fps_warm > 2 and Engine.get_frames_per_second() < 40.0 and ascale > 0.5:
			ascale = maxf(0.5, ascale - 0.1)
			_apply_q()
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
			cam.global_transform = Transform3D(t.basis, t * cockpit)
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
	_hinge(hood_n, hood_base, hood_hg, hood_a)
	_hinge(trunk_n, trunk_base, trunk_hg, trunk_a)
	var ks := car.linear_velocity.length() * 3.6
	for g in 2:
		var nd: ColorRect = gnd[g]
		var frac := (ks / 260.0) if g == 0 else (rpm / float(cfg.rpm))
		nd.rotation = deg_to_rad(-135.0 + clampf(frac, 0.0, 1.0) * 270.0)
	# пешеходы: 20 раз в секунду, только рядом с игроком
	ped_acc += dt
	if ped_acc >= 0.05:
		if ped_node != null and ped_node.visible:
			_ped_tick(ped_acc)
		ped_acc = 0.0
	map_t -= dt
	if map_t <= 0.0:
		map_t = 0.12
		mapc.queue_redraw()
	hud_t -= dt
	if hud_t <= 0.0:
		hud_t = 0.1
		var gs := "R" if rev else str(gear)
		hud.text = "%d км/ч   %d об/мин   Передача %s\nТемп. %d°   Топливо %d%%   Повреждения %d%%   %s %s\nПодвеска x%.1f   Мощность x%.1f   FPS %d" % [int(car.linear_velocity.length() * 3.6), int(rpm), gs, int(temp), int(fuel), int(dmg), cfg.n, "" if eng else "(двигатель выкл)", SUSK[susi], PWRK[pwri], Engine.get_frames_per_second()]
