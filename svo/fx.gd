extends Node3D

var tracer_pool: Array = []
var hole_pool: Array = []
var hole_idx := 0
var spark_mat: StandardMaterial3D
var smoke_mat: StandardMaterial3D
var blood_mat: StandardMaterial3D
var hole_mat: StandardMaterial3D

func _ready() -> void:
	spark_mat = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.75, 0.3)
	smoke_mat = StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.albedo_color = Color(0.75, 0.73, 0.7, 0.55)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blood_mat = StandardMaterial3D.new()
	blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blood_mat.albedo_color = Color(0.55, 0.04, 0.03)
	hole_mat = StandardMaterial3D.new()
	hole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var grad := Gradient.new()
	grad.set_color(0, Color(0.05, 0.04, 0.035, 0.95))
	grad.set_color(1, Color(0.05, 0.04, 0.035, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 32
	gt.height = 32
	hole_mat.albedo_texture = gt

func _make_tracer_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.035, 0.035, 1.0)
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.3)
	m.emission_energy_multiplier = 2.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.visible = false
	add_child(mi)
	return mi

func tracer(from: Vector3, to: Vector3) -> void:
	var mi: MeshInstance3D
	if tracer_pool.size() < 24:
		mi = _make_tracer_mesh()
		tracer_pool.append(mi)
	else:
		mi = tracer_pool[0]
		tracer_pool.pop_front()
		tracer_pool.append(mi)
	var d := from.distance_to(to)
	if d < 0.5:
		return
	mi.global_position = (from + to) / 2.0
	var dir := (to - from).normalized()
	if absf(dir.y) > 0.99:
		mi.global_transform.basis = Basis(Vector3.RIGHT, 0)
	else:
		mi.global_transform.basis = Basis.looking_at(dir, Vector3.UP)
	mi.scale = Vector3(1.0, d, 1.0)
	mi.visible = true
	var tw := create_tween()
	tw.tween_interval(0.07)
	tw.tween_callback(func():
		mi.visible = false
	)

func _burst(pos: Vector3, mat: StandardMaterial3D, count: int, speed: float, life: float, gravity := Vector3(0, -9, 0), scale_amt := 0.05) -> void:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = gravity
	p.scale_amount_min = scale_amt * 0.5
	p.scale_amount_max = scale_amt
	p.mesh = BoxMesh.new()
	(p.mesh as BoxMesh).size = Vector3.ONE * 0.5
	p.material_override = mat
	add_child(p)
	p.global_position = pos
	p.emitting = true
	var t := get_tree().create_timer(life + 1.0)
	t.timeout.connect(p.queue_free)

func explosion(pos: Vector3) -> void:
	_burst(pos, spark_mat, 40, 14.0, 0.6, Vector3(0, -6, 0), 0.22)
	_burst(pos, smoke_mat, 24, 5.0, 1.4, Vector3(0, 2.0, 0), 0.5)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.light_energy = 8.0
	l.omni_range = 18.0
	add_child(l)
	l.global_position = pos
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_callback(l.queue_free)

func impact(pos: Vector3, normal: Vector3) -> void:
	var off := pos + normal * 0.03
	_burst(off, spark_mat, 10, 7.0, 0.3)
	_burst(off, smoke_mat, 6, 1.6, 0.55, Vector3(0, 1.2, 0), 0.09)
	bullet_hole(pos, normal)

func blood(pos: Vector3) -> void:
	_burst(pos, blood_mat, 12, 4.0, 0.4)

func bullet_hole(pos: Vector3, normal: Vector3) -> void:
	if hole_pool.size() < 28:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.14, 0.14)
		mi.mesh = q
		mi.material_override = hole_mat
		add_child(mi)
		hole_pool.append(mi)
	var mi: MeshInstance3D = hole_pool[hole_idx % hole_pool.size()]
	hole_idx += 1
	mi.visible = true
	var n := normal.normalized()
	if absf(n.y) > 0.99:
		mi.global_transform.basis = Basis(Vector3.RIGHT, 0) if absf(n.y) > 0.99 and n.y > 0 else Basis(Vector3.RIGHT, PI)
	else:
		mi.global_transform.basis = Basis.looking_at(-n, Vector3.UP)
	mi.global_position = pos + n * 0.012
	mi.scale = Vector3.ONE * randf_range(0.8, 1.3)

func muzzle_flash(pos: Vector3, parent: Node3D) -> Node3D:
	var holder := Node3D.new()
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.35)
	light.light_energy = 3.5
	light.omni_range = 7.0
	light.shadow_enabled = false
	holder.add_child(light)
	add_child(holder)
	holder.global_position = pos
	var p := CPUParticles3D.new()
	p.amount = 8
	p.lifetime = 0.06
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 30.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.045
	p.mesh = BoxMesh.new()
	(p.mesh as BoxMesh).size = Vector3.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.4)
	p.material_override = m
	holder.add_child(p)
	p.emitting = true
	var t := get_tree().create_timer(0.25)
	t.timeout.connect(holder.queue_free)
	return holder
