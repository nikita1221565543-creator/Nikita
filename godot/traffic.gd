class_name TrafficCar
extends RigidBody3D

const MODELS := [
	"res://models/taxi.glb",
	"res://models/police-car.glb",
	"res://models/suv.glb",
	"res://models/minivan.glb",
	"res://models/pickup-truck.glb",
	"res://models/compact-car.glb",
	"res://models/delivery-van.glb",
]

var dir := 1.0
var speed := 10.0
var lo := -300.0
var hi := 130.0
var axis := 0

var _wheel_meshes: Array = []
var _wheel_spin := 0.0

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
	var holder := Node3D.new()
	c.add_child(holder)
	var scene: PackedScene = load(MODELS[rng.randi() % MODELS.size()])
	var inst: Node3D = scene.instantiate()
	holder.add_child(inst)
	_collect_wheels(inst, c._wheel_meshes)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.5, 4.6)
	cs.shape = shape
	cs.position = Vector3(0, 0.75, 0)
	c.add_child(cs)
	return c

static func _collect_wheels(node: Node, out: Array) -> void:
	for ch in node.get_children():
		if ch is MeshInstance3D and "_wheel_" in String(ch.name):
			out.append(ch)
		_collect_wheels(ch, out)

func _physics_process(dt: float) -> void:
	var v := Vector3.ZERO
	if axis == 0:
		v.z = dir * speed
		rotation.y = PI if dir < 0.0 else 0.0
	else:
		v.x = dir * speed
		rotation.y = PI / 2.0 if dir > 0.0 else -PI / 2.0
	linear_velocity = v
	position.y = 0.02
	_wheel_spin += speed / 0.33 * dt
	var spin := _wheel_spin * (1.0 if dir > 0.0 else -1.0)
	for wm in _wheel_meshes:
		(wm as MeshInstance3D).rotation.x = spin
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
