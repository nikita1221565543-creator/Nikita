class_name PlayerCar
extends VehicleBody3D

signal impacted(world_pos: Vector3, strength: float)
signal damaged(value: float)
signal glass_broken
signal wrecked

const CARS := {
	"sedan": {
		"display_name": "КЛАССИК РЕД V8",
		"body_color": Color(0.8, 0.07, 0.05),
		"accent": Color(0.87, 0.87, 0.9),
		"mass": 1400.0,
		"engine_force": 5400.0,
		"brake_force": 60.0,
		"max_speed_kmh": 180.0,
		"max_steer": 0.55,
		"length": 4.6,
		"width": 1.9,
		"bottom_y": 0.24,
		"body_top": 0.74,
		"cabin_from": 0.34,
		"cabin_to": 0.74,
		"cabin_h": 0.56,
		"wheel_r": 0.34,
		"wheel_w": 0.24,
		"stiffness": 42.0,
		"travel": 0.22,
		"rest": 0.28,
		"node_y": 0.0,
		"max_susp": 15000.0,
		"damping_c": 0.7,
		"damping_r": 1.1,
		"shape_pow": 2.8,
		"sections": 24,
		"ring": 16,
		"com_y": 0.35,
		"cockpit": Vector3(0, 1.08, -0.3),
		"axles": [
			{"z": -1.48, "steer": true, "traction": false},
			{"z": 1.48, "steer": false, "traction": true},
		],
		"glass": [
			{"pos": Vector3(0, 1.03, -0.78), "rot": Vector3(-28, 0, 0), "size": Vector3(1.42, 0.55, 0.05)},
			{"pos": Vector3(0, 1.03, 0.76), "rot": Vector3(28, 0, 0), "size": Vector3(1.34, 0.5, 0.05)},
			{"pos": Vector3(-0.9, 1.0, -0.05), "rot": Vector3.ZERO, "size": Vector3(0.05, 0.42, 1.55)},
			{"pos": Vector3(0.9, 1.0, -0.05), "rot": Vector3.ZERO, "size": Vector3(0.05, 0.42, 1.55)},
		],
	},
	"truck": {
		"display_name": "FH16 750",
		"body_color": Color(0.07, 0.07, 0.08),
		"accent": Color(0.78, 0.62, 0.16),
		"mass": 6000.0,
		"engine_force": 14000.0,
		"brake_force": 240.0,
		"max_speed_kmh": 120.0,
		"max_steer": 0.45,
		"length": 6.6,
		"width": 2.5,
		"bottom_y": 0.6,
		"body_top": 1.1,
		"cabin_from": 0.56,
		"cabin_to": 0.99,
		"cabin_h": 1.7,
		"wheel_r": 0.52,
		"wheel_w": 0.36,
		"stiffness": 58.0,
		"travel": 0.3,
		"rest": 0.35,
		"node_y": 0.06,
		"max_susp": 25000.0,
		"damping_c": 0.9,
		"damping_r": 1.3,
		"shape_pow": 4.2,
		"sections": 26,
		"ring": 16,
		"com_y": 0.9,
		"cockpit": Vector3(0, 2.45, -2.2),
		"axles": [
			{"z": -2.45, "steer": true, "traction": false},
			{"z": 1.5, "steer": false, "traction": true},
			{"z": 2.7, "steer": false, "traction": true},
		],
		"glass": [
			{"pos": Vector3(0, 2.32, -3.12), "rot": Vector3(-10, 0, 0), "size": Vector3(2.25, 0.85, 0.06)},
			{"pos": Vector3(-1.18, 2.25, -2.1), "rot": Vector3.ZERO, "size": Vector3(0.06, 0.62, 1.0)},
			{"pos": Vector3(1.18, 2.25, -2.1), "rot": Vector3.ZERO, "size": Vector3(0.06, 0.62, 1.0)},
		],
	},
}

var car_id := "sedan"
var spec: Dictionary
var controls := {"gas": false, "brake": false, "left": false, "right": false}
var damage := 0.0

var _hull_mesh_instance: MeshInstance3D
var _base_verts := PackedVector3Array()
var _dents := PackedVector3Array()
var _indices := PackedInt32Array()
var _skeleton := PackedVector3Array()
var _glass_meshes: Array[MeshInstance3D] = []
var _glass_clear_mat: StandardMaterial3D
var _glass_crack_mat: StandardMaterial3D
var _glass_stage := 0
var _tail_mat: StandardMaterial3D
var _smoke: CPUParticles3D
var _shards: CPUParticles3D
var _wheels: Array = []
var _prev_vel := Vector3.ZERO
var _engine_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer
var _glass_player: AudioStreamPlayer
var _pitch := 0.6

static func create(id: String) -> PlayerCar:
	var car := PlayerCar.new()
	car.car_id = id
	return car

func _ready() -> void:
	spec = CARS[car_id]
	mass = spec["mass"]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, spec["com_y"], 0)
	linear_damp = 0.05
	angular_damp = 1.2
	contact_monitor = true
	max_contacts_reported = 6
	_build_hull_data()
	_build_body()
	_build_wheels()
	_build_details()
	_build_glass()
	_build_particles()
	_build_audio()
	_prev_vel = linear_velocity

func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func _physics_process(dt: float) -> void:
	var fwd := -global_transform.basis.z
	var f_speed := linear_velocity.dot(fwd)
	var max_ms: float = spec["max_speed_kmh"] / 3.6
	var power: float = spec["engine_force"]
	if damage > 0.7:
		power *= 0.55
	var gas: bool = controls["gas"]
	var braking: bool = controls["brake"]
	engine_force = 0.0
	brake = 0.0
	if f_speed * 3.6 < max_ms:
		if gas:
			engine_force = -power
	if braking:
		if f_speed > 1.0:
			brake = spec["brake_force"]
		elif f_speed > -max_ms * 0.4:
			engine_force = power * 0.5
		else:
			brake = spec["brake_force"]
	var steer_target: float = spec["max_steer"] * ((1.0 if controls["left"] else 0.0) - (1.0 if controls["right"] else 0.0))
	steering = lerpf(steering, steer_target, 1.0 - exp(-9.0 * dt))
	_tail_mat.emission_energy_multiplier = 4.0 if brake else 1.1
	_update_audio(dt, gas, abs(f_speed), abs(linear_velocity.dot(global_transform.basis.x)))
	_update_wheels_visual(dt)

func _update_audio(dt: float, gas: bool, f_speed: float, slip: float) -> void:
	var rpm_norm: float = clampf(f_speed / (spec["max_speed_kmh"] / 3.6), 0.0, 1.0)
	var target: float = 0.55 + rpm_norm * 0.95 + (0.3 if gas else 0.0)
	if damage >= 1.0:
		target *= 0.5
	_pitch = lerpf(_pitch, target, 1.0 - exp(-4.0 * dt))
	_engine_player.pitch_scale = clampf(_pitch, 0.4, 2.2)
	_engine_player.volume_db = -16.0 + 9.0 * clampf(_pitch - 0.55, 0.0, 1.5)
	if slip > 4.0 and f_speed > 4.0 and damage < 1.0:
		if not _skid_player.playing:
			_skid_player.play()
		_skid_player.pitch_scale = randf_range(0.9, 1.1)
	elif _skid_player.playing:
		_skid_player.stop()

func _update_wheels_visual(dt: float) -> void:
	for w in _wheels:
		var vis: Node3D = w["vis"]
		var wheel: VehicleWheel3D = w["node"]
		vis.rotate_object_local(Vector3(-1, 0, 0), wheel.get_rpm() / 60.0 * TAU * dt)

var _grace := 0.0

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_grace += state.get_step()
	var v := state.linear_velocity
	var dv := v - _prev_vel
	_prev_vel = v
	var strength := dv.length()
	if strength > 6.5 and _grace > 0.6:
		var pos := global_position
		if state.get_contact_count() > 0:
			pos = state.get_contact_local_position(0)
		_on_impact(pos, strength)

func _on_impact(world_pos: Vector3, strength: float) -> void:
	if damage >= 1.0:
		return
	var local_pos := to_local(world_pos)
	deform_at(local_pos, strength * 0.022)
	damage = clampf(damage + strength * 0.012, 0.0, 1.0)
	damaged.emit(damage)
	impacted.emit(world_pos, strength)
	_crash_player.volume_db = linear_to_db(clampf(strength / 40.0, 0.15, 1.0))
	_crash_player.play()
	if damage >= 1.0:
		_engine_player.volume_db = -30.0
		wrecked.emit()
	_update_glass_stage()
	_smoke.emitting = damage > 0.45

func deform_at(local_pos: Vector3, strength: float) -> void:
	var radius: float = clampf(0.5 + strength * 0.6, 0.5, 1.8)
	var push := (global_transform.origin - to_global(local_pos)).normalized()
	if push.length_squared() < 0.5:
		push = Vector3(0, 0.2, 1)
	var local_push := global_transform.basis.inverse() * push
	for i in _base_verts.size():
		var d := _base_verts[i] + _dents[i] - local_pos
		var dist := d.length()
		if dist < radius:
			var falloff := 1.0 - dist / radius
			var add := local_push * strength * falloff * falloff
			var total := _dents[i] + add
			if total.length() > 0.38:
				total = total.normalized() * 0.38
			_dents[i] = total
	for i in _skeleton.size():
		if _skeleton[i].distance_to(local_pos) < radius * 1.4:
			_skeleton[i] += local_push * strength * 0.35
	_rebuild_mesh()

func _top_y(t: float) -> float:
	var top: float = spec["body_top"]
	var c_from: float = spec["cabin_from"]
	var c_to: float = spec["cabin_to"]
	if t > c_from and t < c_to:
		var u := (t - c_from) / (c_to - c_from)
		top += spec["cabin_h"] * pow(sin(PI * u), 0.55 if car_id == "sedan" else 0.3)
	return top

func _bottom_y(t: float) -> float:
	return spec["bottom_y"] + 0.2 * pow(absf(t - 0.5) * 2.0, 3.0)

func _half_w(t: float) -> float:
	var hw: float = spec["width"] / 2.0
	return hw * (0.62 + 0.38 * sin(PI * clampf(t, 0.02, 0.98)))

func _build_hull_data() -> void:
	var sections: int = spec["sections"]
	var ring: int = spec["ring"]
	var n_pow: float = spec["shape_pow"]
	var verts := PackedVector3Array()
	for s in sections:
		var t := float(s) / float(sections - 1)
		var z: float = (0.5 - t) * spec["length"]
		var hw := _half_w(t)
		var yb := _bottom_y(t)
		var yt := _top_y(t)
		var cy := (yb + yt) / 2.0
		var b := (yt - yb) / 2.0
		for r in ring:
			var ang := TAU * float(r) / float(ring)
			var c := absf(cos(ang))
			var si := absf(sin(ang))
			var x := signf(cos(ang)) * hw * pow(c, 2.0 / n_pow)
			var y := cy + signf(sin(ang)) * b * pow(si, 2.0 / n_pow)
			verts.append(Vector3(x, y, z))
	for s in sections - 1:
		for r in ring:
			var r2 := (r + 1) % ring
			var a := s * ring + r
			var b2 := s * ring + r2
			var c2 := (s + 1) * ring + r
			var d := (s + 1) * ring + r2
			_indices.append_array([a, b2, d, a, d, c2])
	var cap_start := verts.size()
	var front_center := verts.size()
	verts.append(Vector3(0, (_bottom_y(0.0) + _top_y(0.0)) / 2.0, -(spec["length"] / 2.0 + 0.02)))
	var rear_center := verts.size()
	verts.append(Vector3(0, (_bottom_y(1.0) + _top_y(1.0)) / 2.0, spec["length"] / 2.0 + 0.02))
	for r in ring:
		cap_start = verts.size()
		verts.append(verts[r])
		indices_around(0, r, front_center, true)
	for r in ring:
		var base: int = (spec["sections"] - 1) * ring
		verts.append(verts[base + r])
		indices_around(base, r, rear_center, false)
	_base_verts = verts
	_dents.resize(verts.size())
	_skeleton = PackedVector3Array([
		Vector3(spec["width"] / 2.0, spec["body_top"], -spec["length"] / 2.0),
		Vector3(-spec["width"] / 2.0, spec["body_top"], -spec["length"] / 2.0),
		Vector3(spec["width"] / 2.0, spec["body_top"], spec["length"] / 2.0),
		Vector3(-spec["width"] / 2.0, spec["body_top"], spec["length"] / 2.0),
		Vector3(0, spec["body_top"] + spec["cabin_h"], -spec["length"] * 0.2),
		Vector3(0, 0, 0),
	])
	_hull_mesh_instance = MeshInstance3D.new()
	_hull_mesh_instance.name = "Hull"
	add_child(_hull_mesh_instance)
	_rebuild_mesh()

func indices_around(section_base: int, r: int, center: int, front: bool) -> void:
	var ring: int = spec["ring"]
	var r2 := (r + 1) % ring
	var a := section_base + r
	var b2 := section_base + r2
	if front:
		_indices.append_array([a, b2, center])
	else:
		_indices.append_array([b2, a, center])

func _rebuild_mesh() -> void:
	var verts := PackedVector3Array()
	verts.resize(_base_verts.size())
	for i in _base_verts.size():
		verts[i] = _base_verts[i] + _dents[i]
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, _indices.size(), 3):
		var a := _indices[i]
		var b := _indices[i + 1]
		var c := _indices[i + 2]
		var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if n.length_squared() > 0.000001:
			n = n.normalized()
			normals[a] += n
			normals[b] += n
			normals[c] += n
	for i in normals.size():
		if normals[i].length_squared() < 0.000001:
			normals[i] = Vector3.UP
		else:
			normals[i] = normals[i].normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _indices.size():
		var vi := _indices[i]
		st.set_normal(normals[vi])
		st.add_vertex(verts[vi])
	var mesh := st.commit()
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = spec["body_color"]
	body_mat.metallic = 0.65
	body_mat.roughness = 0.28
	mesh.surface_set_material(0, body_mat)
	_hull_mesh_instance.mesh = mesh

func _build_body() -> void:
	var low := CollisionShape3D.new()
	var low_box := BoxShape3D.new()
	var body_h: float = spec["body_top"] - spec["bottom_y"]
	low_box.size = Vector3(spec["width"] * 0.9, body_h, spec["length"] * 0.94)
	low.shape = low_box
	low.position = Vector3(0, spec["bottom_y"] + body_h / 2.0, 0)
	add_child(low)
	var cabin_h: float = spec["cabin_h"]
	if cabin_h > 0.1:
		var cab := CollisionShape3D.new()
		var cab_box := BoxShape3D.new()
		var cab_len: float = spec["length"] * (spec["cabin_to"] - spec["cabin_from"]) * 0.9
		cab_box.size = Vector3(spec["width"] * 0.78, cabin_h, cab_len)
		cab.shape = cab_box
		var cab_t: float = (spec["cabin_from"] + spec["cabin_to"]) / 2.0
		cab.position = Vector3(0, spec["body_top"] + cabin_h / 2.0, (0.5 - cab_t) * spec["length"])
		add_child(cab)

func _build_wheels() -> void:
	var r: float = spec["wheel_r"]
	var ww: float = spec["wheel_w"]
	var half_track: float = spec["width"] / 2.0 - ww / 2.0 + 0.03
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.09, 0.09, 0.1)
	tire_mat.roughness = 0.95
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = spec["accent"] if car_id == "truck" else Color(0.75, 0.76, 0.8)
	rim_mat.metallic = 1.0
	rim_mat.roughness = 0.25
	for axle in spec["axles"]:
		for side in [-1.0, 1.0]:
			var w := VehicleWheel3D.new()
			w.wheel_radius = r
			w.wheel_rest_length = spec["rest"]
			w.suspension_travel = spec["travel"]
			w.suspension_stiffness = spec["stiffness"]
			w.wheel_friction_slip = 3.2
			w.suspension_max_force = spec["max_susp"]
			w.damping_compression = spec["damping_c"]
			w.damping_relaxation = spec["damping_r"]
			w.wheel_roll_influence = 0.06 if car_id == "sedan" else 0.02
			w.use_as_steering = axle["steer"]
			w.use_as_traction = axle["traction"]
			w.position = Vector3(side * half_track, spec["node_y"], axle["z"])
			var vis := Node3D.new()
			var tire := MeshInstance3D.new()
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = r
			tire_mesh.bottom_radius = r
			tire_mesh.height = ww
			tire_mesh.radial_segments = 20
			tire.mesh = tire_mesh
			tire.material_override = tire_mat
			tire.rotation.z = PI / 2.0
			vis.add_child(tire)
			var rim := MeshInstance3D.new()
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = r * 0.55
			rim_mesh.bottom_radius = r * 0.55
			rim_mesh.height = ww + 0.02
			rim_mesh.radial_segments = 12
			rim.mesh = rim_mesh
			rim.material_override = rim_mat
			rim.rotation.z = PI / 2.0
			vis.add_child(rim)
			w.add_child(vis)
			add_child(w)
			_wheels.append({"node": w, "vis": vis})

func _detail_box(size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _chrome_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.86, 0.88)
	m.metallic = 1.0
	m.roughness = 0.12
	return m

func _light_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _build_details() -> void:
	var chrome := _chrome_mat()
	var w: float = spec["width"]
	var l: float = spec["length"]
	var head := _light_mat(Color(1.0, 0.98, 0.9), 3.0)
	_tail_mat = _light_mat(Color(0.9, 0.05, 0.02), 1.1)
	if car_id == "sedan":
		_detail_box(Vector3(w * 0.98, 0.16, 0.28), Vector3(0, 0.44, -l / 2.0 + 0.05), chrome)
		_detail_box(Vector3(w * 0.98, 0.16, 0.28), Vector3(0, 0.44, l / 2.0 - 0.05), chrome)
		_detail_box(Vector3(1.1, 0.22, 0.1), Vector3(0, 0.62, -l / 2.0 - 0.02), chrome)
		_detail_box(Vector3(0.28, 0.16, 0.08), Vector3(-0.72, 0.62, -l / 2.0 - 0.03), head)
		_detail_box(Vector3(0.28, 0.16, 0.08), Vector3(-0.36, 0.62, -l / 2.0 - 0.03), head)
		_detail_box(Vector3(0.28, 0.16, 0.08), Vector3(0.36, 0.62, -l / 2.0 - 0.03), head)
		_detail_box(Vector3(0.28, 0.16, 0.08), Vector3(0.72, 0.62, -l / 2.0 - 0.03), head)
		_detail_box(Vector3(0.42, 0.15, 0.08), Vector3(-0.62, 0.6, l / 2.0 + 0.01), _tail_mat)
		_detail_box(Vector3(0.42, 0.15, 0.08), Vector3(0.62, 0.6, l / 2.0 + 0.01), _tail_mat)
		_detail_box(Vector3(0.04, 0.06, l * 0.72), Vector3(-w / 2.0 + 0.01, 0.55, 0), chrome)
		_detail_box(Vector3(0.04, 0.06, l * 0.72), Vector3(w / 2.0 - 0.01, 0.55, 0), chrome)
	else:
		var gold := StandardMaterial3D.new()
		gold.albedo_color = spec["accent"]
		gold.metallic = 0.9
		gold.roughness = 0.3
		_detail_box(Vector3(w * 0.98, 0.4, 0.3), Vector3(0, 0.72, -l / 2.0 + 0.05), chrome)
		_detail_box(Vector3(2.2, 1.3, 0.12), Vector3(0, 1.62, -l / 2.0 - 0.02), chrome)
		_detail_box(Vector3(0.5, 0.28, 0.08), Vector3(-0.95, 1.12, -l / 2.0 - 0.03), head)
		_detail_box(Vector3(0.5, 0.28, 0.08), Vector3(0.95, 1.12, -l / 2.0 - 0.03), head)
		_detail_box(Vector3(0.4, 0.2, 0.08), Vector3(-0.8, 1.12, l / 2.0 + 0.01), _tail_mat)
		_detail_box(Vector3(0.4, 0.2, 0.08), Vector3(0.8, 1.12, l / 2.0 + 0.01), _tail_mat)
		_detail_box(Vector3(0.03, 0.34, 2.4), Vector3(-w / 2.0 - 0.005, 1.95, -0.9), gold)
		_detail_box(Vector3(0.03, 0.34, 2.4), Vector3(w / 2.0 + 0.005, 1.95, -0.9), gold)
		_detail_box(Vector3(0.05, 0.12, 1.1), Vector3(-w / 2.0 - 0.02, 1.35, -0.9), gold)
		_detail_box(Vector3(0.05, 0.12, 1.1), Vector3(w / 2.0 + 0.02, 1.35, -0.9), gold)

func _build_glass() -> void:
	_glass_clear_mat = StandardMaterial3D.new()
	_glass_clear_mat.albedo_color = Color(0.55, 0.7, 0.85, 0.32)
	_glass_clear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_clear_mat.metallic = 0.6
	_glass_clear_mat.roughness = 0.05
	_glass_crack_mat = _glass_clear_mat.duplicate()
	_glass_crack_mat.albedo_texture = _make_crack_texture()
	_glass_crack_mat.albedo_color = Color(0.7, 0.75, 0.8, 0.55)
	for g in spec["glass"]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = g["size"]
		mi.mesh = box
		mi.material_override = _glass_clear_mat
		mi.position = g["pos"]
		mi.rotation_degrees = g["rot"]
		add_child(mi)
		_glass_meshes.append(mi)
	_shards = CPUParticles3D.new()
	_shards.emitting = false
	_shards.one_shot = true
	_shards.amount = 20
	_shards.lifetime = 1.4
	_shards.explosiveness = 1.0
	_shards.direction = Vector3(0, 1, 0)
	_shards.spread = 70.0
	_shards.initial_velocity_min = 2.0
	_shards.initial_velocity_max = 5.0
	_shards.gravity = Vector3(0, -12, 0)
	_shards.scale_amount_min = 0.4
	_shards.scale_amount_max = 1.0
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3(0.07, 0.02, 0.07)
	_shards.mesh = shard_mesh
	var shard_mat := StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.8, 0.9, 1.0, 0.7)
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shards.material_override = shard_mat
	add_child(_shards)

func _make_crack_texture() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for k in 9:
		var ang := TAU * float(k) / 9.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector2(cos(ang), sin(ang))
		var p := Vector2(64, 64)
		for step in 46:
			p += dir * rng.randf_range(1.0, 2.4)
			dir = dir.rotated(rng.randf_range(-0.18, 0.18))
			if p.x < 0 or p.x > 127 or p.y < 0 or p.y > 127:
				break
			var a := 0.85 * (1.0 - float(step) / 46.0)
			img.set_pixel(int(p.x), int(p.y), Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _update_glass_stage() -> void:
	var stage := 0
	if damage > 0.25:
		stage = 1
	if damage > 0.45:
		stage = 2
	if damage > 0.65:
		stage = 3
	if stage == _glass_stage:
		return
	_glass_stage = stage
	if stage >= 1:
		for mi in _glass_meshes:
			if mi.visible:
				mi.material_override = _glass_crack_mat
	if stage >= 2:
		_break_glass(0)
	if stage >= 3:
		_break_glass(1)
		_break_glass(2)
		_break_glass(3)

func _break_glass(idx: int) -> void:
	if idx >= _glass_meshes.size():
		return
	var mi := _glass_meshes[idx]
	if not mi.visible:
		return
	mi.visible = false
	_shards.global_position = mi.global_position
	_shards.restart()
	_glass_player.pitch_scale = randf_range(0.85, 1.2)
	_glass_player.play()
	glass_broken.emit()

func _build_particles() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.emitting = false
	_smoke.amount = 22
	_smoke.lifetime = 2.2
	_smoke.position = Vector3(0, spec["body_top"] + 0.15, -spec["length"] * 0.32)
	_smoke.direction = Vector3(0, 1, 0)
	_smoke.spread = 25.0
	_smoke.initial_velocity_min = 1.2
	_smoke.initial_velocity_max = 2.4
	_smoke.gravity = Vector3(0, 1.5, 0)
	_smoke.scale_amount_min = 0.6
	_smoke.scale_amount_max = 1.6
	var sm := BoxMesh.new()
	sm.size = Vector3(0.3, 0.3, 0.3)
	_smoke.mesh = sm
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.15, 0.15, 0.15, 0.5)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke.material_override = smoke_mat
	add_child(_smoke)

func _build_audio() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = Sfx.engine_loop()
	_engine_player.volume_db = -16.0
	add_child(_engine_player)
	_engine_player.play()
	_skid_player = AudioStreamPlayer.new()
	_skid_player.stream = Sfx.skid_loop()
	_skid_player.volume_db = -10.0
	add_child(_skid_player)
	_crash_player = AudioStreamPlayer.new()
	_crash_player.stream = Sfx.crash()
	add_child(_crash_player)
	_glass_player = AudioStreamPlayer.new()
	_glass_player.stream = Sfx.glass()
	add_child(_glass_player)
