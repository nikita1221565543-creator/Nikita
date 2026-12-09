extends Node3D

var main: Node3D
var vel := Vector3.ZERO
var life := 30.0
var vert := 0.0
var cam: Camera3D
var model: Node3D
var props: Array = []
var hum: AudioStreamPlayer
const SPEED := 9.5

func setup() -> void:
	cam = Camera3D.new()
	cam.fov = 100.0
	cam.near = 0.03
	add_child(cam)
	cam.position = Vector3(0, 0.02, -0.22)
	cam.current = true
	_build_model()
	hum = Sfx.make_player("drone_hum", true, -8.0)
	hum.pitch_scale = 1.0
	hum.play()

func _build_model() -> void:
	model = Node3D.new()
	add_child(model)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.33, 0.3)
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
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.15, 1 | 2 | 4)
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

func _exit_tree() -> void:
	if hum != null:
		hum.queue_free()
