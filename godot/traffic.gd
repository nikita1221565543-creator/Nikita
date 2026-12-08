class_name TrafficCar
extends RigidBody3D

const PALETTE := [
	Color(0.85, 0.85, 0.87),
	Color(0.6, 0.62, 0.66),
	Color(0.2, 0.32, 0.55),
	Color(0.75, 0.12, 0.1),
	Color(0.9, 0.75, 0.15),
	Color(0.12, 0.12, 0.14),
]

var dir := 1.0
var speed := 10.0
var lo := -300.0
var hi := 130.0
var axis := 0

static func create(rng: RandomNumberGenerator) -> TrafficCar:
	var c := TrafficCar.new()
	c.mass = 1300.0
	c.gravity_scale = 0.0
	c.linear_damp = 0.0
	c.axis_lock_angular_x = true
	c.axis_lock_angular_y = true
	c.axis_lock_angular_z = true
	c.contact_monitor = true
	c.max_contacts_reported = 2
	c.speed = rng.randf_range(7.0, 13.0)
	c.dir = -1.0 if rng.randf() < 0.5 else 1.0
	var color: Color = PALETTE[rng.randi() % PALETTE.size()]
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = color
	body_mat.metallic = 0.4
	body_mat.roughness = 0.4
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.09)
	dark.roughness = 0.6
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.78, 0.52, 4.1)
	body.mesh = body_mesh
	body.material_override = body_mat
	body.position = Vector3(0, 0.56, 0)
	c.add_child(body)
	var cab := MeshInstance3D.new()
	var cab_mesh := BoxMesh.new()
	cab_mesh.size = Vector3(1.64, 0.46, 2.0)
	cab.mesh = cab_mesh
	cab.material_override = body_mat
	cab.position = Vector3(0, 1.02, 0.25)
	c.add_child(cab)
	var glass := MeshInstance3D.new()
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(1.5, 0.34, 1.7)
	glass.mesh = glass_mesh
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.2, 0.3, 0.38, 0.85)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.material_override = glass_mat
	glass.position = Vector3(0, 1.1, 0.25)
	c.add_child(glass)
	for wx in [-0.82, 0.82]:
		for wz in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.32
			wheel_mesh.bottom_radius = 0.32
			wheel_mesh.height = 0.22
			wheel.mesh = wheel_mesh
			wheel.material_override = dark
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(wx, 0.32, wz)
			c.add_child(wheel)
	var tail := MeshInstance3D.new()
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(1.5, 0.1, 0.04)
	tail.mesh = tail_mesh
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.9, 0.1, 0.05)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(0.9, 0.1, 0.05)
	tail_mat.emission_energy_multiplier = 2.0
	tail.mesh = tail_mesh
	tail.material_override = tail_mat
	tail.position = Vector3(0, 0.62, 2.07)
	c.add_child(tail)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.25, 4.15)
	cs.shape = shape
	cs.position = Vector3(0, 0.62, 0)
	c.add_child(cs)
	return c

func _physics_process(_dt: float) -> void:
	var v := Vector3.ZERO
	if axis == 0:
		v.z = dir * speed
		rotation.y = 0.0 if dir < 0.0 else PI
	else:
		v.x = dir * speed
		rotation.y = -PI / 2.0 if dir > 0.0 else PI / 2.0
	linear_velocity = v
	position.y = 0.55
	if axis == 0:
		if position.z > hi:
			position.z = lo
		elif position.z < lo:
			position.z = hi
	else:
		if position.x > hi:
			position.x = lo
		elif position.x < lo:
			position.x = hi
