extends "res://road.gd"
# v4: бездорожье, грязь, вода, мягкий кузов на точках, новые машины. road.gd — твой v3 без изменений.

const OX := 3000.0   # центр второй карты
const ON := 129
const OC := 1.5
const CH := 16
const WL := -1.1     # уровень воды
const VARS := [
	{"n":"Багги","base":1,"mass":800.0,"f":4500.0,"r":0.5,"sp":45.0},
	{"n":"Пикап 4x4","base":2,"mass":2300.0,"f":8500.0,"r":0.52,"sp":42.0},
	{"n":"Монстр","base":2,"mass":3200.0,"f":12000.0,"r":0.8,"sp":38.0},
	{"n":"Вездеход","base":3,"mass":5500.0,"f":19000.0,"r":0.72,"sp":38.0}]

# Мягкий каркас: 5x4x9 = 180 точек, соединены пружинами, мнут вершины кузова
class Soft:
	const NX := 5
	const NY := 4
	const NZ := 9
	var body: Node3D
	var mn: Vector3
	var cell: Vector3
	var off := PackedVector3Array()
	var vel := PackedVector3Array()
	var pl := PackedVector3Array()   # остаточная вмятина
	var nb := []
	var meshes := []
	var awake := false

	func _init(b: Node3D, lo: Vector3, size: Vector3) -> void:
		body = b
		mn = lo
		cell = size / Vector3(NX - 1, NY - 1, NZ - 1)
		off.resize(NX * NY * NZ)
		vel.resize(off.size())
		pl.resize(off.size())
		for z in NZ:
			for y in NY:
				for x in NX:
					var k := x + NX * (y + NY * z)
					var l := PackedInt32Array()
					if x > 0: l.append(k - 1)
					if x < NX - 1: l.append(k + 1)
					if y > 0: l.append(k - NX)
					if y < NY - 1: l.append(k + NX)
					if z > 0: l.append(k - NX * NY)
					if z < NZ - 1: l.append(k + NX * NY)
					nb.append(l)

	func node_pos(k: int) -> Vector3:
		return mn + cell * Vector3(k % NX, (k / NX) % NY, k / (NX * NY))

	func bind(mi: MeshInstance3D) -> void:
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var base: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ids := PackedInt32Array()
		var fr := PackedVector3Array()
		for v in base:
			var g := ((mi.position + v - mn) / cell).clamp(Vector3.ZERO, Vector3(NX - 1.001, NY - 1.001, NZ - 1.001))
			var i := Vector3i(g)
			ids.append(i.x + NX * (i.y + NY * i.z))
			fr.append(g - Vector3(i))
		meshes.append([mi, arr, base, ids, fr])

	func hit(p: Vector3, d: Vector3, s: float) -> void:
		for k in off.size():
			var f := 1.0 - node_pos(k).distance_to(p) / 1.5
			if f > 0.0:
				vel[k] -= d * s * 7.0 * f
				pl[k] = (pl[k] - d * s * f * 0.4).limit_length(0.45)
		awake = true

	func step(dt: float, acc: Vector3) -> bool:
		if not awake and acc.length() < 4.0:
			return false
		acc = acc.limit_length(30.0)
		for k in off.size():
			var a := (pl[k] - off[k]) * 90.0 - vel[k] * 7.0 - acc * 0.15 * float((k / NX) % NY)
			for n in nb[k]:
				a += (off[n] - off[k]) * 20.0
			vel[k] += a * dt
		var e := 0.0
		for k in off.size():
			off[k] = (off[k] + vel[k] * dt).limit_length(0.55)
			e += vel[k].length_squared()
		awake = e > 0.02
		for m in meshes:
			_apply(m)
		return true

	func _apply(m: Array) -> void:
		if not is_instance_valid(m[0]) or m[0].get_parent() != body:
			return
		var arr: Array = m[1]
		var v: PackedVector3Array = m[2].duplicate()
		var ids: PackedInt32Array = m[3]
		var fr: PackedVector3Array = m[4]
		var dz := NX * NY
		for j in v.size():
			var k := ids[j]
			var f := fr[j]
			var a := off[k].lerp(off[k + 1], f.x).lerp(off[k + NX].lerp(off[k + NX + 1], f.x), f.y)
			k += dz
			var b := off[k].lerp(off[k + 1], f.x).lerp(off[k + NX].lerp(off[k + NX + 1], f.x), f.y)
			v[j] += a.lerp(b, f.z)
		var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var nn := PackedVector3Array()
		nn.resize(v.size())
		for t in range(0, ind.size(), 3):
			var fn := (v[ind[t]] - v[ind[t + 2]]).cross(v[ind[t]] - v[ind[t + 1]])
			for c in 3:
				nn[ind[t + c]] += fn
		for j in nn.size():
			nn[j] = nn[j].normalized()
		var out := arr.duplicate()
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = nn
		var am: ArrayMesh = m[0].mesh
		am.clear_surfaces()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)

var o_on := false
var vi := -1
var soft: Soft
var bots := []      # {b, s, prev, drive}
var wrecks := []
var o_h := PackedFloat32Array()
var o_base := PackedFloat32Array()
var o_mud := PackedFloat32Array()
var o_col := PackedFloat32Array()
var o_chunks := {}
var o_dirty := {}
var o_shape: HeightMapShape3D
var o_mat: StandardMaterial3D
var o_water: ShaderMaterial
var o_spray := []
var o_pts: MultiMeshInstance3D
var show_pts := false
var o_prev := Vector3.ZERO
var o_t := 0.0
var o_ct := 0.0
var o_changed := false

func _ready() -> void:
	super()
	_off_build()
	var cl := CanvasLayer.new()
	add_child(cl)
	for d in [["КАРТА", 0.69, _switch], ["ТОЧКИ", 0.79, _toggle_pts]]:
		var bt := Button.new()
		bt.text = d[0]
		bt.focus_mode = Control.FOCUS_NONE
		bt.anchor_left = d[1]
		bt.anchor_right = d[1] + 0.09
		bt.anchor_top = 0.24
		bt.anchor_bottom = 0.34
		bt.pressed.connect(d[2])
		cl.add_child(bt)

func _apply_q() -> void:
	super()
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X if q > 0 and ascale > 0.75 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 2 else Viewport.SCREEN_SPACE_AA_DISABLED

# ---------- машины ----------
func _spawn(t: Transform3D) -> void:
	super(t)
	if vi >= 4:
		var d: Dictionary = VARS[vi - 4]
		cfg = cfg.duplicate()
		for key in ["n", "mass", "f", "r", "sp"]:
			cfg[key] = d[key]
		car.mass = cfg.mass
		var wm := _wheel_mesh(cfg.r)
		for w in wheels:
			w.wheel_radius = cfg.r
			w.wheel_rest_length = 0.25
			w.suspension_max_force = car.mass * 6.0
			w.get_child(0).mesh = wm
		var s: Vector3 = cfg.sz
		var top: float = s.y * 0.5 + cfg.ch + 0.2
		var black := _cmat(Color(0.05, 0.05, 0.05))
		for x in [-0.48, 0.48]:
			_dbox(Vector3(0.09, 0.09, s.z * 0.5), Vector3(x * s.x, top, 0), black)
			for z in [-0.2, 0.2]:
				_dbox(Vector3(0.09, cfg.ch + 0.2, 0.09), Vector3(x * s.x, top - (cfg.ch + 0.2) * 0.5, z * s.z), black)
		_tune()
	for w in wheels:
		w.suspension_travel = 0.4
		if vi >= 4 or cfg.k == "j":
			w.use_as_traction = true
	var sz: Vector3 = cfg.sz
	soft = Soft.new(car, Vector3(-sz.x * 0.5 - 0.2, -sz.y * 0.5 - 0.2, -sz.z * 0.5 - 0.3), Vector3(sz.x + 0.4, sz.y + cfg.ch + 0.5, sz.z + 0.6))
	for p in parts:
		soft.bind(p[0])
	o_prev = Vector3.ZERO
	_make_pts()

func _act(n: String) -> void:
	if n == "car":
		vi = ((vi if vi >= 0 else ci) + 1) % 8
		ci = vi if vi < 4 else int(VARS[vi - 4].base)
		_save()
		_spawn(Transform3D(Basis(Vector3.UP, car.rotation.y), car.global_position + Vector3(0, 1.2, 0)))
	else:
		super(n)

func _dent(_n: MeshInstance3D, lp: Vector3, d: Vector3, amt: float) -> void:
	soft.hit(_n.transform * lp, d, amt)

func _toggle_pts() -> void:
	show_pts = not show_pts
	_make_pts()

func _make_pts() -> void:
	if is_instance_valid(o_pts):
		o_pts.queue_free()
	if not show_pts:
		return
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 4
	sm.rings = 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = soft.off.size()
	o_pts = MultiMeshInstance3D.new()
	o_pts.multimesh = mm
	var m := _mat(Color(0.2, 1.0, 0.3), 0.0, 1.0, true)
	m.no_depth_test = true
	o_pts.material_override = m
	car.add_child(o_pts)
	_move_pts()

func _move_pts() -> void:
	if not show_pts or not is_instance_valid(o_pts):
		return
	for k in soft.off.size():
		o_pts.multimesh.set_instance_transform(k, Transform3D(Basis.IDENTITY, soft.node_pos(k) + soft.off[k]))

func _bot(xf: Transform3D, kind: int, col: Color, drive: float) -> Dictionary:
	var d: Array = [[1.8, 0.5, 4.4, 0.36, 1300.0], [2.0, 0.7, 4.6, 0.55, 2100.0], [2.4, 0.9, 6.0, 0.65, 4000.0], [1.7, 0.45, 3.4, 0.5, 800.0]][kind]
	var w: float = d[0] * 0.5
	var hh: float = d[1] * 0.5
	var L: float = d[2]
	var b := VehicleBody3D.new()
	b.mass = d[4]
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = Vector3(0, -0.4, 0)
	add_child(b)
	b.global_transform = xf
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(d[0], d[1], L)
	cs.shape = box
	b.add_child(cs)
	var s := Soft.new(b, Vector3(-w - 0.2, -hh - 0.2, -L * 0.5 - 0.3), Vector3(d[0] + 0.4, d[1] + 1.0, L + 0.6))
	var hull := [[-L * 0.5, w * 0.8, -hh, hh - 0.05], [-L * 0.3, w, -hh, hh], [L * 0.3, w, -hh, hh], [L * 0.5, w * 0.85, -hh, hh - 0.05]]
	var cab := [[-L * 0.15, w * 0.9, hh - 0.03, hh + 0.05], [0.0, w * 0.9, hh - 0.03, hh + 0.6], [L * 0.2, w * 0.9, hh - 0.03, hh + 0.6], [L * 0.3, w * 0.9, hh - 0.03, hh + 0.05]]
	for pair in [[_loft(hull, 0.14, 3), _mat(col, 0.6, 0.35)], [_loft(cab, 0.25, 2), _mat(Color(0.08, 0.12, 0.16), 0.4, 0.1)]]:
		s.bind(_mi(pair[0], pair[1], Vector3.ZERO, b))
	var wm := _wheel_mesh(d[3])
	for i in 4:
		var wh := VehicleWheel3D.new()
		wh.position = Vector3((1.0 if i % 2 == 0 else -1.0) * w, -0.1, (-1.0 if i < 2 else 1.0) * L * 0.32)
		wh.wheel_radius = d[3]
		wh.suspension_travel = 0.4
		wh.suspension_stiffness = 40.0
		wh.suspension_max_force = b.mass * 6.0
		wh.damping_compression = 0.8
		wh.damping_relaxation = 0.9
		wh.use_as_traction = true
		wh.use_as_steering = i < 2
		var tire := _mi(wm, null, Vector3.ZERO, wh)
		tire.rotation_degrees.z = 90.0
		b.add_child(wh)
	return {"b": b, "s": s, "prev": Vector3.ZERO, "drive": drive}

# трафик в городе: при ударе превращается в мягкую физическую машину
func _on_hit(o: Node) -> void:
	if o.has_meta("ti"):
		pend_t = 0.15
		call_deferred("_wreck", int(o.get_meta("ti")))
	else:
		super(o)

func _wreck(i: int) -> void:
	var c: Dictionary = trf[i]
	if c.hold > 1.0e8 or not is_instance_valid(c.body):
		return
	var xf: Transform3D = c.body.global_transform
	c.body.queue_free()
	c.hold = 1.0e9
	c.p = Vector2(1.0e5, 1.0e5)
	trf_mm[c.kind].set_instance_transform(c.mi, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	var w := _bot(xf, 2 if c.kind == 1 else 0, TCOLS[i % TCOLS.size()], 0.0)
	w.b.linear_velocity = -xf.basis.z * float(c.v)
	wrecks.append(w)
	if wrecks.size() > 4:
		wrecks.pop_front().b.queue_free()

# ---------- бездорожье ----------
func _idx(x: float, z: float) -> int:
	var i := clampi(roundi((x - OX) / OC) + 64, 0, ON - 1)
	var j := clampi(roundi(z / OC) + 64, 0, ON - 1)
	return j * ON + i

func _off_build() -> void:
	var n1 := FastNoiseLite.new()
	n1.seed = 4
	n1.frequency = 0.022
	var n2 := FastNoiseLite.new()
	n2.seed = 9
	n2.frequency = 0.13
	var n3 := FastNoiseLite.new()
	n3.seed = 17
	n3.frequency = 0.035
	o_h.resize(ON * ON)
	o_mud.resize(ON * ON)
	o_col.resize(ON * ON)
	for j in ON:
		for i in ON:
			var x := (i - 64) * OC
			var z := (j - 64) * OC
			var k := j * ON + i
			var h := n1.get_noise_2d(x, z) * 6.0 + n2.get_noise_2d(x, z) * 0.6
			h -= smoothstep(0.2, 0.5, n3.get_noise_2d(x, z)) * 2.2
			h += smoothstep(75.0, 96.0, maxf(absf(x), absf(z))) * 14.0
			o_h[k] = h
			o_col[k] = h / OC
			o_mud[k] = smoothstep(-0.15, 0.2, n3.get_noise_2d(x + 300.0, z))
	o_base = o_h.duplicate()
	o_mat = _mat(Color.WHITE, 0.0, 0.85)
	o_mat.vertex_color_use_as_albedo = true
	o_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.as_normal_map = true
	nt.noise = n2
	o_mat.normal_enabled = true
	o_mat.normal_texture = nt
	o_mat.uv1_triplanar = true
	o_mat.uv1_scale = Vector3(0.2, 0.2, 0.2)
	for cz in 8:
		for cx in 8:
			var key := Vector2i(cx, cz)
			o_chunks[key] = _mi(ArrayMesh.new(), o_mat, Vector3.ZERO, self, false)
			_chunk(key)
	var body := StaticBody3D.new()
	body.position.x = OX
	var cs := CollisionShape3D.new()
	o_shape = HeightMapShape3D.new()
	o_shape.map_width = ON
	o_shape.map_depth = ON
	o_shape.map_data = o_col
	cs.shape = o_shape
	cs.scale = Vector3(OC, OC, OC)
	body.add_child(cs)
	add_child(body)
	# камни и ёлки
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var rocks := []
	var pines := []
	var sb := StaticBody3D.new()
	add_child(sb)
	for i in 160:
		var p := Vector3(OX + r.randf_range(-70, 70), 0, r.randf_range(-70, 35))
		p.y = o_h[_idx(p.x, p.z)]
		var s := r.randf_range(0.25, 0.9)
		rocks.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s, s)), p))
		var sh := SphereShape3D.new()
		sh.radius = s * 0.9
		var c := CollisionShape3D.new()
		c.shape = sh
		c.position = p
		sb.add_child(c)
	for i in 260:
		var a := r.randf() * TAU
		var p := Vector3(OX + cos(a) * r.randf_range(72, 94), 0, sin(a) * r.randf_range(72, 94))
		p.y = o_h[_idx(p.x, p.z)] + 3.0
		pines.append(Transform3D(Basis.IDENTITY, p))
	var rm := SphereMesh.new()
	rm.radial_segments = 7
	rm.rings = 4
	rm.radius = 1.0
	rm.height = 1.7
	var pm := CylinderMesh.new()
	pm.top_radius = 0.0
	pm.bottom_radius = 2.0
	pm.height = 7.0
	pm.radial_segments = 8
	for mmi in [_mm(rm, _cmat(Color(0.36, 0.34, 0.32)), rocks), _mm(pm, _cmat(Color(0.06, 0.22, 0.1)), pines)]:
		mmi.custom_aabb = AABB(Vector3(OX - 110, -20, -110), Vector3(220, 80, 220))
	# вода
	var sdr := Shader.new()
	sdr.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 car; uniform float power;
void vertex(){
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec2 r=w.xz-car.xz; float d=max(length(r),0.1);
	float a=d*2.5-TIME*7.0; float k=power*exp(-d*0.3);
	VERTEX.y+=sin(w.x*1.3+TIME*1.7)*0.02+sin(w.z*1.7+TIME*2.1)*0.02+sin(a)*0.15*k;
	vec2 g=vec2(cos(w.x*1.3+TIME*1.7),cos(w.z*1.7+TIME*2.1))*0.06+r/d*cos(a)*0.4*k;
	NORMAL=normalize(vec3(-g.x,1.0,-g.y));
}
void fragment(){
	float f=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	ALBEDO=mix(vec3(0.12,0.13,0.08),vec3(0.35,0.5,0.6),f);
	ALPHA=0.72+0.25*f; ROUGHNESS=0.06; METALLIC=0.3;
}"""
	o_water = ShaderMaterial.new()
	o_water.shader = sdr
	var wp := PlaneMesh.new()
	wp.size = Vector2(192, 192)
	wp.subdivide_width = 150
	wp.subdivide_depth = 150
	_mi(wp, o_water, Vector3(OX, WL, 0), self, false)
	for col in [Color(0.22, 0.14, 0.07), Color(0.7, 0.8, 0.9)]:
		var p := CPUParticles3D.new()
		p.amount = 60
		p.lifetime = 0.7
		p.direction = Vector3(0, 1, 0.6)
		p.spread = 35.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 7.0
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 0.09, 0.09)
		bm.material = _cmat(col)
		p.mesh = bm
		p.emitting = false
		add_child(p)
		o_spray.append(p)

func _chunk(key: Vector2i) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ind := PackedInt32Array()
	for b in CH + 1:
		for a in CH + 1:
			var i := key.x * CH + a
			var j := key.y * CH + b
			var k := j * ON + i
			var h := o_h[k]
			v.append(Vector3(OX + (i - 64) * OC, h, (j - 64) * OC))
			n.append(Vector3(o_h[j * ON + maxi(i - 1, 0)] - o_h[j * ON + mini(i + 1, ON - 1)], 2.0 * OC, o_h[maxi(j - 1, 0) * ON + i] - o_h[mini(j + 1, ON - 1) * ON + i]).normalized())
			var col := Color(0.24, 0.33, 0.14).lerp(Color(0.27, 0.17, 0.09), o_mud[k])
			col = col.darkened(clampf((o_base[k] - h) * 1.2 + (WL + 0.5 - h) * 0.4, 0.0, 0.6))
			c.append(col)
	for b in CH:
		for a in CH:
			var p := b * (CH + 1) + a
			ind.append_array(PackedInt32Array([p, p + 1, p + CH + 1, p + 1, p + CH + 2, p + CH + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ind
	var am: ArrayMesh = o_chunks[key].mesh
	am.clear_surfaces()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

# колёса месят грязь; возвращает [грязь 0..1, вода 0..1]
func _wheels_mud(b: VehicleBody3D, dt: float, gas: float, base_grip: float) -> Vector2:
	var res := Vector2.ZERO
	for w in b.get_children():
		if not (w is VehicleWheel3D) or not w.is_in_contact():
			continue
		var p: Vector3 = w.global_position
		var k := _idx(p.x, p.z)
		var m := o_mud[k]
		res.x += m * 0.25
		if o_h[k] < WL:
			res.y += 0.25
		w.wheel_friction_slip = lerpf(base_grip, 0.75, m)
		if m > 0.2 and (b.linear_velocity.length() > 0.5 or gas > 0.0):
			var nh := maxf(o_h[k] - dt * m * (0.04 + gas * 0.2), o_base[k] - 0.5)
			if nh < o_h[k]:
				o_h[k] = nh
				o_col[k] = nh / OC
				o_changed = true
				for dx in [-1, 0]:
					for dz in [-1, 0]:
						o_dirty[Vector2i(clampi((k % ON + dx) / CH, 0, 7), clampi((k / ON + dz) / CH, 0, 7))] = true
	b.apply_central_force(-b.linear_velocity * b.mass * (res.x * 0.8 + res.y * 1.3))
	return res

func _switch() -> void:
	o_on = not o_on
	var p := Vector3(2.5, 1.2, 60)
	if o_on:
		p = Vector3(OX, o_h[_idx(OX, 70.0)] + 2.5, 70)
		if bots.is_empty():
			for i in 4:
				var x := OX - 18.0 + i * 12.0
				bots.append(_bot(Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(x, o_h[_idx(x, 48.0)] + 2.5, 48)), i, TCOLS[i + 3], 1.0 if i % 2 == 0 else 0.0))
	mapc.visible = not o_on
	_spawn(Transform3D(Basis.IDENTITY, p))
	cam.global_position = p + Vector3(0, 3, 8)

func _physics_process(dt: float) -> void:
	super(dt)
	if soft == null or not is_instance_valid(car):
		return
	var gas := _in("gas")
	var mw := Vector2.ZERO
	if o_on:
		mw = _wheels_mud(car, dt, gas, grip)
		o_water.set_shader_parameter("car", car.global_position)
		var wet := car.global_position.y - 1.2 < WL
		o_water.set_shader_parameter("power", clampf(car.linear_velocity.length() / 6.0, 0.0, 1.0) if wet else 0.0)
	for i in 2:
		var p: CPUParticles3D = o_spray[i]
		p.global_position = car.global_position + car.global_transform.basis.z * cfg.sz.z * 0.4 - Vector3(0, 0.5, 0)
		p.emitting = o_on and (mw.x if i == 0 else mw.y) > 0.2 and (car.linear_velocity.length() > 1.5 or gas > 0.0)
	for d in bots:
		var b: VehicleBody3D = d.b
		if o_on:
			b.engine_force = -b.mass * 2.0 * d.drive if b.linear_velocity.length() < 5.0 else 0.0
			b.steering = 0.25 * d.drive
			_wheels_mud(b, dt, d.drive * 0.5, 2.5)
	o_t += dt
	if o_t >= 0.033:
		var acc := (car.linear_velocity - o_prev) / o_t
		o_prev = car.linear_velocity
		if soft.step(minf(o_t, 0.034), car.global_transform.basis.inverse() * acc):
			_move_pts()
		for d in bots + wrecks:
			var b: VehicleBody3D = d.b
			var s: Soft = d.s
			var prev: Vector3 = d.prev
			var dv := (prev - b.linear_velocity).length()
			if dv > 2.0:
				var ld := b.global_transform.basis.inverse() * prev.normalized()
				s.hit(ld * 2.0, ld, minf(dv * 0.07, 0.45))
			s.step(minf(o_t, 0.034), b.global_transform.basis.inverse() * (b.linear_velocity - prev) / o_t)
			d.prev = b.linear_velocity
		o_t = 0.0
	o_ct += dt
	if o_ct >= 0.25:
		o_ct = 0.0
		for key in o_dirty:
			_chunk(key)
		o_dirty.clear()
		if o_changed:
			o_shape.map_data = o_col
			o_changed = false
