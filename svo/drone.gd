extends Node3D

var main: Node3D
var vel := Vector3.ZERO
var life := 30.0
var vert := 0.0
var cam: Camera3D
var model: Node3D
var props: Array = []
var hum: Node
const SPEED := 9.5
var enemy := false
var enemy_hp := 40.0
var target: Node3D = null
var target_scan := 0.0
var flight_speed := 17.0
var hit_body: StaticBody3D

func setup() -> void:
	_build_model()
	if enemy:
		hit_body = StaticBody3D.new()
		hit_body.collision_layer = 4
		hit_body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.3
		cs.shape = sh
		hit_body.add_child(cs)
		add_child(hit_body)
		var ap := AudioStreamPlayer3D.new()
		ap.stream = Sfx.get_stream("drone_hum", true)
		ap.volume_db = -4.0
		ap.max_distance = 90.0
		ap.unit_size = 6.0
		add_child(ap)
		ap.play()
		hum = ap
		return
	cam = Camera3D.new()
	cam.fov = 100.0
	cam.near = 0.03
	add_child(cam)
	cam.position = Vector3(0, 0.02, -0.22)
	cam.current = true
	hum = Sfx.make_player("drone_hum", true, -8.0)
	hum.pitch_scale = 1.0
	hum.play()

func take_damage(dmg: float) -> void:
	if not enemy:
		return
	enemy_hp -= dmg
	if enemy_hp <= 0.0:
		detonate()

func detonate() -> void:
	var pos := global_position
	if main != null and main.has_method("fpv_detonated"):
		main.fpv_detonated(self, pos)

func _build_model() -> void:
	model = Node3D.new()
	add_child(model)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.26, 0.22) if enemy else Color(0.32, 0.33, 0.3)
	mat.roughness = 0.7
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.08)
	dark.roughness = 0.9
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.05, 0.2)
	body.mesh = bm
	body.material_override = mat
	model.add_child(body)
	var nose := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.09, 0.05, 0.06)
	nose.mesh = nm
	nose.material_override = dark
	nose.position = Vector3(0, -0.005, -0.12)
	model.add_child(nose)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var arm := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(0.03, 0.015, 0.17)
			arm.mesh = am
			arm.material_override = mat
			arm.position = Vector3(sx * 0.09, 0.0, sz * 0.09)
			arm.rotation.y = PI / 4.0 * sx * sz
			model.add_child(arm)
			var prop := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.11
			pm.bottom_radius = 0.11
			pm.height = 0.006
			prop.mesh = pm
			prop.material_override = dark
			prop.position = Vector3(sx * 0.15, 0.02, sz * 0.15)
			model.add_child(prop)
			props.append(prop)

func _physics_process(delta: float) -> void:
	if main == null:
		return
	if enemy:
		_enemy_fly(delta)
		return
	life -= delta
	if life <= 0.0:
		main.drone_detonate()
		return
	var pitch_in := 0.0
	var yaw_in := 0.0
	var p = main.player
	if p != null and is_instance_valid(p):
		pitch_in = -p.move_vec.y
		yaw_in = p.move_vec.x
		rotation.y -= p.look_delta.x * 0.0042 * main.settings["sensitivity"]
		p.look_delta = Vector2.ZERO
	var fwd := -transform.basis.z
	var right := transform.basis.x
	var wish := fwd * pitch_in + right * yaw_in
	wish = wish.limit_length(1.0) * SPEED
	vel.x = lerpf(vel.x, wish.x, minf(1.0, 3.5 * delta))
	vel.z = lerpf(vel.z, wish.z, minf(1.0, 3.5 * delta))
	vel.y = lerpf(vel.y, vert * 5.0 - 0.35, minf(1.0, 4.0 * delta))
	var space := get_world_3d().direct_space_state
	var step := vel * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.15, 1 | 4)
	var hit = space.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"] - step.normalized() * 0.05
		main.drone_detonate()
		return
	global_position += step
	if global_position.y < 0.12:
		global_position.y = 0.12
		main.drone_detonate()
		return
	if global_position.y > 60.0:
		global_position.y = 60.0
	model.rotation.x = lerpf(model.rotation.x, clampf(vel.dot(fwd) * 0.05, -0.45, 0.45), minf(1.0, 6.0 * delta))
	model.rotation.z = lerpf(model.rotation.z, clampf(-vel.dot(right) * 0.05, -0.45, 0.45), minf(1.0, 6.0 * delta))
	for prop in props:
		prop.rotate_y(45.0 * delta)
	if hum != null:
		hum.pitch_scale = 1.0 + vel.length() / SPEED * 0.5

func _enemy_fly(delta: float) -> void:
	target_scan -= delta
	if target_scan <= 0.0:
		target_scan = 0.5
		target = main.pick_fpv_target(global_position)
	var goal := global_position + Vector3(0, 8.0, 0)
	var sp := 6.0
	if target != null and is_instance_valid(target):
		goal = target.global_position + Vector3(0, 1.1, 0)
		sp = flight_speed
	var to := goal - global_position
	var dist := to.length()
	if dist > 0.01:
		var step: Vector3 = to.normalized() * minf(dist, sp * delta)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.2, 1)
		var hit = space.intersect_ray(q)
		if not hit.is_empty():
			step = (step + Vector3.UP * 0.4).normalized() * minf(dist, sp * delta)
		global_position += step
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, 6.0 * delta))
	model.rotation.x = lerpf(model.rotation.x, clampf(sp * 0.03, -0.5, 0.5), minf(1.0, 5.0 * delta))
	for prop in props:
		prop.rotate_y(55.0 * delta)
	if target != null and is_instance_valid(target) and dist < 1.8:
		detonate()
	elif global_position.y < 0.1:
		detonate()

func _exit_tree() -> void:
	if hum != null:
		hum.queue_free()
